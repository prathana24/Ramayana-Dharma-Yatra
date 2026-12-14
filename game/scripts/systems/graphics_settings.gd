class_name GraphicsSettings
extends Node

enum Preset { LOW, MEDIUM, HIGH, CINEMATIC }
enum Difficulty { STORY, WARRIOR, DHARMIC }

const CONFIG_PATH := "user://graphics_settings.cfg"
const PRESET_NAMES := ["LOW", "MEDIUM", "HIGH", "CINEMATIC"]
const DIFFICULTY_NAMES := ["Story", "Warrior", "Dharmic"]
const RESOLUTIONS := [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]

var current_preset: int = Preset.HIGH
var vsync_enabled: bool = true
var fullscreen: bool = false
var resolution_index: int = 2  # 1920x1080 default
var ssao_enabled: bool = true
var motion_blur_enabled: bool = false
var shadow_quality: int = 2
var texture_quality: int = 2
var mouse_sensitivity: float = 0.0028
var camera_sensitivity: float = 1.0
var invert_y: bool = false
var subtitles_enabled: bool = true
var hud_visible: bool = true
var difficulty: int = Difficulty.WARRIOR
var map_events_enabled: bool = false


func _ready() -> void:
	load_settings()
	apply_all()


func preset_name(p: int = -1) -> String:
	var idx := current_preset if p < 0 else p
	return PRESET_NAMES[clampi(idx, 0, PRESET_NAMES.size() - 1)]


func set_preset(p: int) -> void:
	current_preset = clampi(p, Preset.LOW, Preset.CINEMATIC)
	ssao_enabled = current_preset >= Preset.MEDIUM
	shadow_quality = current_preset
	apply_all()
	save_settings()


func cycle_preset() -> int:
	set_preset((current_preset + 1) % PRESET_NAMES.size())
	return current_preset


func set_vsync(enabled: bool) -> void:
	vsync_enabled = enabled
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
		)
	save_settings()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		)
	save_settings()


func set_resolution(idx: int) -> void:
	resolution_index = clampi(idx, 0, RESOLUTIONS.size() - 1)
	if DisplayServer.get_name() != "headless" and not fullscreen:
		var sz: Vector2i = RESOLUTIONS[resolution_index]
		DisplayServer.window_set_size(sz)
	save_settings()


func apply_all() -> void:
	var vp := get_viewport()
	if vp != null:
		match current_preset:
			Preset.LOW:
				vp.scaling_3d_scale = 0.75
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			Preset.MEDIUM:
				vp.scaling_3d_scale = 0.85
				vp.msaa_3d = Viewport.MSAA_2X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			Preset.HIGH:
				vp.scaling_3d_scale = 1.0
				vp.msaa_3d = Viewport.MSAA_4X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			Preset.CINEMATIC:
				vp.scaling_3d_scale = 1.0
				vp.msaa_3d = Viewport.MSAA_4X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
		)
		if fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

	match shadow_quality:
		0:
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
		1:
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
		2:
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
		_:
			RenderingServer.directional_shadow_atlas_set_size(4096, true)
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)

	if is_inside_tree() and get_tree() != null:
		var root := get_tree().current_scene
		if root != null:
			_apply_recursive(root)


func _apply_recursive(node: Node) -> void:
	if node is WorldEnvironment and node.environment != null:
		apply_to_environment(node.environment)
	for ch in node.get_children():
		_apply_recursive(ch)


func apply_to_environment(env: Environment) -> void:
	if env == null:
		return
	match current_preset:
		Preset.LOW:
			env.ssao_enabled = false
			env.ssil_enabled = false
			env.sdfgi_enabled = false
			env.volumetric_fog_enabled = false
			env.glow_enabled = true
			env.glow_bloom = 0.08
		Preset.MEDIUM:
			env.ssao_enabled = ssao_enabled
			env.ssao_radius = 1.0
			env.ssao_intensity = 1.1
			env.ssil_enabled = false
			env.sdfgi_enabled = false
			env.volumetric_fog_enabled = false
			env.glow_enabled = true
			env.glow_bloom = 0.12
		Preset.HIGH:
			env.ssao_enabled = ssao_enabled
			env.ssao_radius = 1.15
			env.ssao_intensity = 1.25
			env.ssil_enabled = false
			env.sdfgi_enabled = false
			env.volumetric_fog_enabled = false
			env.glow_enabled = true
			env.glow_bloom = 0.08
		Preset.CINEMATIC:
			env.ssao_enabled = ssao_enabled
			env.ssao_radius = 1.5
			env.ssao_intensity = 1.3
			env.ssil_enabled = true
			env.ssil_radius = 3.0
			env.ssil_intensity = 0.55
			env.sdfgi_enabled = false
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.004
			env.glow_enabled = true
			env.glow_bloom = 0.08


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "preset", current_preset)
	cfg.set_value("graphics", "vsync", vsync_enabled)
	cfg.set_value("graphics", "fullscreen", fullscreen)
	cfg.set_value("graphics", "resolution_index", resolution_index)
	cfg.set_value("graphics", "ssao_enabled", ssao_enabled)
	cfg.set_value("graphics", "motion_blur_enabled", motion_blur_enabled)
	cfg.set_value("graphics", "shadow_quality", shadow_quality)
	cfg.set_value("graphics", "texture_quality", texture_quality)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "camera_sensitivity", camera_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("gameplay", "subtitles_enabled", subtitles_enabled)
	cfg.set_value("gameplay", "hud_visible", hud_visible)
	cfg.set_value("gameplay", "difficulty", difficulty)
	cfg.set_value("gameplay", "map_events_enabled", map_events_enabled)
	cfg.save(CONFIG_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	current_preset = clampi(int(cfg.get_value("graphics", "preset", Preset.HIGH)), Preset.LOW, Preset.CINEMATIC)
	vsync_enabled = bool(cfg.get_value("graphics", "vsync", true))
	fullscreen = bool(cfg.get_value("graphics", "fullscreen", false))
	resolution_index = clampi(int(cfg.get_value("graphics", "resolution_index", 2)), 0, RESOLUTIONS.size() - 1)
	ssao_enabled = bool(cfg.get_value("graphics", "ssao_enabled", true))
	motion_blur_enabled = bool(cfg.get_value("graphics", "motion_blur_enabled", false))
	shadow_quality = clampi(int(cfg.get_value("graphics", "shadow_quality", 2)), 0, 3)
	texture_quality = clampi(int(cfg.get_value("graphics", "texture_quality", 2)), 0, 2)
	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", 0.0028)), 0.0005, 0.01)
	camera_sensitivity = clampf(float(cfg.get_value("controls", "camera_sensitivity", 1.0)), 0.3, 2.5)
	invert_y = bool(cfg.get_value("controls", "invert_y", false))
	subtitles_enabled = bool(cfg.get_value("gameplay", "subtitles_enabled", true))
	hud_visible = bool(cfg.get_value("gameplay", "hud_visible", true))
	difficulty = clampi(int(cfg.get_value("gameplay", "difficulty", Difficulty.WARRIOR)), 0, 2)
	map_events_enabled = bool(cfg.get_value("gameplay", "map_events_enabled", false))


func reset_defaults() -> void:
	current_preset = Preset.HIGH
	vsync_enabled = true
	fullscreen = false
	resolution_index = 2
	ssao_enabled = true
	motion_blur_enabled = false
	shadow_quality = 2
	texture_quality = 2
	mouse_sensitivity = 0.0028
	camera_sensitivity = 1.0
	invert_y = false
	subtitles_enabled = true
	hud_visible = true
	difficulty = Difficulty.WARRIOR
	map_events_enabled = false
	set_preset(current_preset)
	set_vsync(vsync_enabled)
	set_fullscreen(fullscreen)
	save_settings()
