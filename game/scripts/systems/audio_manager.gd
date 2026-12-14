class_name AudioManager
extends Node

const CONFIG_PATH := "user://audio_settings.cfg"
const SAMPLE_RATE := 22050

var volumes := {
	"Master": 0.85,
	"Music": 0.55,
	"Effects": 0.85,
	"Dialogue": 0.90,
}
var muted := false

var _sfx_cache: Dictionary = {}
var _music_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer
var _current_theme := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	load_settings()
	apply_volumes()
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "Effects"
	add_child(_sfx_player)


func _ensure_buses() -> void:
	for b in ["Music", "Effects", "Dialogue"]:
		if AudioServer.get_bus_index(b) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, b)


func set_volume(bus_name: String, linear: float) -> void:
	volumes[bus_name] = clampf(linear, 0.0, 1.0)
	apply_volumes()
	save_settings()


func set_muted(is_muted: bool) -> void:
	muted = is_muted
	apply_volumes()
	save_settings()


func apply_volumes() -> void:
	for bus_name in volumes.keys():
		var idx := AudioServer.get_bus_index(bus_name)
		if idx != -1:
			var v: float = 0.0 if muted else float(volumes[bus_name])
			AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
			AudioServer.set_bus_mute(idx, v <= 0.001)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "muted", muted)
	for k in volumes.keys():
		cfg.set_value("audio", k, volumes[k])
	cfg.save(CONFIG_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	muted = bool(cfg.get_value("audio", "muted", false))
	for k in volumes.keys():
		volumes[k] = clampf(float(cfg.get_value("audio", k, volumes[k])), 0.0, 1.0)


func _synth_wav(dur: float, gen: Callable, loop: bool = false) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(SAMPLE_RATE)
		var s: float = clampf(gen.call(t, dur), -1.0, 1.0)
		var v := int(s * 32767.0)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


func _get_sfx(kind: String) -> AudioStreamWAV:
	if _sfx_cache.has(kind):
		return _sfx_cache[kind]
	var wav: AudioStreamWAV
	match kind:
		"bow":
			wav = _synth_wav(0.24, func(t: float, d: float) -> float:
				var env := exp(-t * 14.0)
				return (sin(TAU * (420.0 - 180.0 * t / d) * t) * 0.5 + sin(TAU * 840.0 * t) * 0.2) * env)
		"sword":
			wav = _synth_wav(0.18, func(t: float, d: float) -> float:
				var env := sin(PI * t / d)
				return sin(TAU * (260.0 - 120.0 * t / d) * t) * 0.45 * env)
		"hit":
			wav = _synth_wav(0.16, func(t: float, _d: float) -> float:
				return sin(TAU * 110.0 * t) * exp(-t * 20.0) * 0.7)
		"dodge":
			wav = _synth_wav(0.14, func(t: float, d: float) -> float:
				return sin(TAU * (180.0 + 140.0 * t / d) * t) * exp(-t * 15.0) * 0.35)
		"block":
			wav = _synth_wav(0.15, func(t: float, _d: float) -> float:
				return (sin(TAU * 620.0 * t) + sin(TAU * 930.0 * t) * 0.5) * exp(-t * 22.0) * 0.4)
		"footstep":
			wav = _synth_wav(0.08, func(t: float, _d: float) -> float:
				return sin(TAU * 70.0 * t) * exp(-t * 32.0) * 0.25)
		"stone":
			wav = _synth_wav(0.32, func(t: float, _d: float) -> float:
				return (sin(TAU * 75.0 * t) * 0.6 + sin(TAU * 112.0 * t) * 0.25) * exp(-t * 8.0))
		"dharma", "victory":
			wav = _synth_wav(0.65, func(t: float, _d: float) -> float:
				var env := exp(-t * 3.5)
				return (sin(TAU * 261.6 * t) + sin(TAU * 329.6 * t) * 0.7 + sin(TAU * 392.0 * t) * 0.6) * 0.25 * env)
		"defeat":
			wav = _synth_wav(0.6, func(t: float, _d: float) -> float:
				return (sin(TAU * 146.8 * t) + sin(TAU * 174.6 * t) * 0.6) * exp(-t * 3.0) * 0.3)
		"ui_hover":
			wav = _synth_wav(0.06, func(t: float, _d: float) -> float:
				return sin(TAU * 780.0 * t) * exp(-t * 40.0) * 0.16)
		"hoof":
			wav = _synth_wav(0.09, func(t: float, _d: float) -> float:
				return (sin(TAU * 135.0 * t) + sin(TAU * 290.0 * t) * 0.4) * exp(-t * 36.0) * 0.36)
		"horse_neigh":
			wav = _synth_wav(0.42, func(t: float, d: float) -> float:
				var f := 540.0 + 180.0 * sin(TAU * 8.0 * t) - 180.0 * (t / d)
				return (sin(TAU * f * t) + sin(TAU * f * 1.5 * t) * 0.4) * exp(-t * 4.5) * 0.35)
		"elephant_step":
			wav = _synth_wav(0.26, func(t: float, _d: float) -> float:
				return (sin(TAU * 48.0 * t) * 0.8 + sin(TAU * 82.0 * t) * 0.35) * exp(-t * 10.0) * 0.58)
		"astra":
			wav = _synth_wav(0.45, func(t: float, d: float) -> float:
				var f := 320.0 + 520.0 * (t / d)
				return (sin(TAU * f * t) + sin(TAU * f * 2.0 * t) * 0.45) * exp(-t * 5.0) * 0.38)
		"chest", "level_up":
			wav = _synth_wav(0.55, func(t: float, _d: float) -> float:
				return (sin(TAU * 392.0 * t) + sin(TAU * 493.9 * t) * 0.7 + sin(TAU * 587.3 * t) * 0.6) * exp(-t * 4.0) * 0.28)
		_:
			wav = _synth_wav(0.18, func(t: float, _d: float) -> float:
				return sin(TAU * 587.3 * t) * exp(-t * 14.0) * 0.30)
	_sfx_cache[kind] = wav
	return wav


func play_sfx(kind: String) -> void:
	if DisplayServer.get_name() == "headless" or _sfx_player == null:
		return
	_sfx_player.stream = _get_sfx(kind)
	_sfx_player.play()


func start_music(theme: String) -> void:
	if DisplayServer.get_name() == "headless" or _music_player == null:
		return
	if _current_theme == theme and _music_player.playing:
		return
	_current_theme = theme
	var base := 130.81  # C3 calm devotional tanpura
	var pulse := 0.45
	var surf_mix := 0.0
	if theme == "vanavas":
		base = 164.81   # E3 forest bansuri drone + leaf breeze
		pulse = 0.32
		surf_mix = 0.04
	elif theme == "aerial":
		base = 220.0    # A3 soaring sky wind
		pulse = 1.65
		surf_mix = 0.08
	elif theme == "setu":
		base = 146.83   # D3 coastal shore tide bed
		surf_mix = 0.12
	elif theme == "lanka" or theme == "combat":
		base = 110.0    # A2
		pulse = 1.2
	elif theme == "boss":
		base = 98.0     # G2 dramatic
		pulse = 2.0
	var wav := _synth_wav(2.0, func(t: float, _d: float) -> float:
		var lfo := 0.72 + 0.28 * sin(TAU * pulse * t)
		var wash := sin(TAU * 43.0 * t + sin(TAU * 1.5 * t) * 4.0) * surf_mix * (0.65 + 0.35 * sin(TAU * 0.5 * t))
		return ((sin(TAU * base * t) * 0.38 + sin(TAU * base * 1.5 * t) * 0.26 + sin(TAU * base * 2.0 * t) * 0.14) * 0.17 * lfo) + wash, true)
	_music_player.stream = wav
	_music_player.play()
