class_name CinematicDirector
extends CanvasLayer

## Plays skippable story cutscenes with camera movement, letterbox bars, and subtitles.

signal finished

var _cam: Camera3D
var _top_bar: ColorRect
var _bot_bar: ColorRect
var _sub_label: Label
var _skip_btn: Button
var _playing := false
var _player: Player


func _ready() -> void:
	layer = 20
	visible = false
	_cam = Camera3D.new()
	_cam.fov = 52.0
	add_child(_cam)

	_top_bar = ColorRect.new()
	_top_bar.color = Color(0, 0, 0, 0.88)
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_bottom = 64
	add_child(_top_bar)

	_bot_bar = ColorRect.new()
	_bot_bar.color = Color(0, 0, 0, 0.88)
	_bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bot_bar.offset_top = -96
	add_child(_bot_bar)

	_sub_label = Label.new()
	_sub_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_sub_label.offset_top = -88
	_sub_label.offset_bottom = -14
	_sub_label.offset_left = 120
	_sub_label.offset_right = -180
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_label.add_theme_font_size_override("font_size", 22)
	_sub_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	add_child(_sub_label)

	_skip_btn = Button.new()
	_skip_btn.text = "Skip [Space]"
	_skip_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_btn.offset_left = -160
	_skip_btn.offset_top = -68
	_skip_btn.offset_right = -24
	_skip_btn.offset_bottom = -26
	_skip_btn.pressed.connect(stop)
	add_child(_skip_btn)


func play_sequence(player_ref: Player, shots: Array) -> void:
	if DisplayServer.get_name() == "headless" or shots.is_empty():
		finished.emit()
		return
	_player = player_ref
	if _player != null:
		_player.locked = true
	_playing = true
	visible = true
	_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	for shot in shots:
		if not _playing:
			break
		_sub_label.text = str(shot.get("text", ""))
		_cam.global_position = shot.get("from", Vector3(0, 8, 20))
		_cam.look_at(shot.get("look", Vector3.ZERO), Vector3.UP)
		var dur: float = float(shot.get("duration", 3.5))
		var to_pos: Vector3 = shot.get("to", _cam.global_position)
		var tw := create_tween()
		tw.tween_property(_cam, "global_position", to_pos, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		var elapsed := 0.0
		while elapsed < dur and _playing:
			await get_tree().process_frame
			elapsed += get_process_delta_time()
			if _playing:
				_cam.look_at(shot.get("look", Vector3.ZERO), Vector3.UP)

	stop()


func stop() -> void:
	if not _playing:
		return
	_playing = false
	visible = false
	if _player != null:
		_player.locked = false
		if _player.cam != null:
			_player.cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	finished.emit()


func _input(event: InputEvent) -> void:
	if _playing and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]:
			stop()
			get_viewport().set_input_as_handled()
