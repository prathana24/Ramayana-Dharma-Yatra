class_name HeroStudioViewport
extends Control

## Isolated 3D Character Studio Viewport shared by Full-Page Character Selection & Inventory.
## Uses own_world_3d = true with tailored warm gold key light, rim light, stone dais,
## interactive mouse-drag turntable rotation, camera angle presets, and live equipment updates.

var svc: SubViewportContainer
var sv: SubViewport
var _world_root: Node3D
var _hero_anchor: Node3D
var hero_rig: CharacterRig
var _cam: Camera3D
var _rim_light: DirectionalLight3D

var _char_id := "rama"
var orbit_angle := -0.58
var orbit_height := 0.16
var orbit_dist := 2.48
var _target_dist := 2.48
var auto_rotate := true
var _dragging := false
var _intro_cd := 0.0
var _ring_mat: StandardMaterial3D
var _flash_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true

	svc = SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)

	sv = SubViewport.new()
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var g_node := get_node_or_null("/root/Graphics")
	var low_preset := (g_node != null and int(g_node.get("current_preset")) == 0)
	sv.msaa_3d = Viewport.MSAA_DISABLED if low_preset else Viewport.MSAA_4X
	svc.add_child(sv)

	_world_root = Node3D.new()
	sv.add_child(_world_root)
	_setup_studio_scene(not low_preset)


func _setup_studio_scene(enable_bloom: bool = true) -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#080D20")
	sky_mat.sky_horizon_color = Color("#1B244B")
	sky_mat.ground_horizon_color = Color("#121734")
	sky_mat.ground_bottom_color = Color("#060916")
	sky_mat.sun_angle_max = 18.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.58, 0.58, 0.72)
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = enable_bloom
	env.glow_intensity = 0.16
	env.glow_bloom = 0.04
	var we := WorldEnvironment.new()
	we.environment = env
	_world_root.add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.94, 0.84)
	key.light_energy = 2.15
	key.shadow_enabled = true
	key.position = Vector3(2.8, 4.8, 5.2)
	_world_root.add_child(key)
	key.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.68, 0.78, 0.96)
	fill.light_energy = 1.10
	fill.shadow_enabled = false
	fill.position = Vector3(-3.4, 2.4, 4.6)
	_world_root.add_child(fill)
	fill.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)

	_rim_light = DirectionalLight3D.new()
	_rim_light.light_color = Color(1.0, 0.78, 0.34)
	_rim_light.light_energy = 1.38
	_rim_light.shadow_enabled = false
	_rim_light.position = Vector3(-2.6, 4.2, -4.6)
	_world_root.add_child(_rim_light)
	_rim_light.look_at(Vector3(0.0, 1.1, 0.0), Vector3.UP)

	var floor_uplight := OmniLight3D.new()
	floor_uplight.light_color = Color("#FF9933")
	floor_uplight.light_energy = 0.55
	floor_uplight.omni_range = 3.2
	floor_uplight.position = Vector3(0.0, 0.25, 0.85)
	_world_root.add_child(floor_uplight)

	# Carved dark-sandstone & obsidian studio dais
	var dais := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.24
	cm.bottom_radius = 1.42
	cm.height = 0.16
	dais.mesh = cm
	dais.position = Vector3(0.0, -0.08, 0.0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.11, 0.12, 0.19)
	dmat.roughness = 0.62
	dmat.metallic = 0.18
	dais.material_override = dmat
	_world_root.add_child(dais)

	# Soft contact shadow disc beneath feet
	var sh_mesh := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.86
	pm.bottom_radius = 0.86
	pm.height = 0.004
	sh_mesh.mesh = pm
	sh_mesh.position = Vector3(0.0, 0.003, 0.0)
	var sh_mat := StandardMaterial3D.new()
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.albedo_texture = _make_radial_shadow_tex()
	sh_mesh.material_override = sh_mat
	_world_root.add_child(sh_mesh)

	# Illuminated sacred gold dais trim ring
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.18
	tm.outer_radius = 1.25
	ring.mesh = tm
	ring.position = Vector3(0.0, 0.006, 0.0)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color("#D4AF37")
	_ring_mat.metallic = 0.92
	_ring_mat.roughness = 0.20
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color("#D4AF37")
	_ring_mat.emission_energy_multiplier = 0.38
	ring.material_override = _ring_mat
	_world_root.add_child(ring)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.position = Vector3(-1.3, 1.18, 2.2)
	_world_root.add_child(_cam)
	_cam.current = true

	_hero_anchor = Node3D.new()
	_world_root.add_child(_hero_anchor)


func _make_radial_shadow_tex() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var center := Vector2(s * 0.5, s * 0.5)
	for y in range(s):
		for x in range(s):
			var d := Vector2(x, y).distance_to(center) / (s * 0.5)
			var a := clampf(1.0 - d * d, 0.0, 1.0) * 0.56
			img.set_pixel(x, y, Color(0.02, 0.03, 0.07, a))
	return ImageTexture.create_from_image(img)


func set_hero(char_id: String, play_intro: bool = true) -> void:
	_char_id = char_id
	var prof := CharacterDatabase.get_character(char_id)
	_target_dist = float(prof.get("showcase_distance", 3.15)) * 0.78
	orbit_dist = _target_dist
	var accent: Color = prof.get("accent_color", Color(0.95, 0.72, 0.25))
	if _rim_light != null:
		_rim_light.light_color = Color(0.95, 0.85, 0.65).lerp(accent, 0.45)

	if hero_rig != null:
		_hero_anchor.remove_child(hero_rig)
		hero_rig.queue_free()
		hero_rig = null

	var sp := CharacterDatabase.get_scene_path(char_id)
	if ResourceLoader.exists(sp):
		var sc: PackedScene = load(sp)
		if sc != null:
			hero_rig = sc.instantiate() as CharacterRig
	if hero_rig != null:
		_hero_anchor.add_child(hero_rig)
		var gnode := get_node_or_null("/root/Game")
		if gnode != null and gnode.get("profile") is Dictionary:
			hero_rig.apply_equipment(InventoryDatabase.get_equipped_slots(gnode.profile))
		if play_intro:
			play_intro_anim()


func apply_equipment(slots: Dictionary) -> void:
	if hero_rig != null:
		hero_rig.apply_equipment(slots)
		play_equip_flash()


func play_equip_flash() -> void:
	if _flash_tween != null and _flash_tween.is_running():
		_flash_tween.kill()
	if not is_inside_tree():
		return
	_flash_tween = create_tween().set_parallel(true)
	if _ring_mat != null:
		_ring_mat.emission_energy_multiplier = 2.4
		_flash_tween.tween_property(_ring_mat, "emission_energy_multiplier", 0.38, 0.45).set_ease(Tween.EASE_OUT)
	if _rim_light != null:
		_rim_light.light_energy = 2.6
		_flash_tween.tween_property(_rim_light, "light_energy", 1.38, 0.45).set_ease(Tween.EASE_OUT)
	if _hero_anchor != null:
		_hero_anchor.scale = Vector3(1.035, 1.035, 1.035)
		_flash_tween.tween_property(_hero_anchor, "scale", Vector3.ONE, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func play_intro_anim() -> void:
	var prof := CharacterDatabase.get_character(_char_id)
	_intro_cd = 1.9
	orbit_angle = -0.58
	orbit_height = 0.16 if _char_id != "jatayu" else 0.40
	if hero_rig != null:
		var sig := String(prof.get("showcase_anim", "BowAim"))
		if sig in ["BowAim", "FlyFlap", "Glide"]:
			hero_rig.travel(sig)
		else:
			hero_rig.trigger_action(sig)


func set_camera_angle(angle_rad: float, height_off: float = 0.18) -> void:
	auto_rotate = false
	orbit_angle = angle_rad
	orbit_height = height_off


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			if mb.pressed:
				auto_rotate = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_dist = clampf(_target_dist - 0.25, 1.8, 5.2)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_dist = clampf(_target_dist + 0.25, 1.8, 5.2)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		orbit_angle -= mm.relative.x * 0.011
		orbit_height = clampf(orbit_height + mm.relative.y * 0.005, -0.25, 1.05)


func _process(delta: float) -> void:
	if _intro_cd > 0.0:
		_intro_cd -= delta
		if _intro_cd <= 0.0 and hero_rig != null:
			hero_rig.travel("Idle")
	if auto_rotate:
		orbit_angle += delta * 0.34
	orbit_dist = lerpf(orbit_dist, _target_dist, minf(7.0 * delta, 1.0))
	if _cam != null:
		var target_y := 1.06 if _char_id != "jatayu" else 1.18
		var center := Vector3(0.0, target_y, 0.0)
		var off := Vector3(sin(orbit_angle) * orbit_dist, orbit_height, cos(orbit_angle) * orbit_dist)
		_cam.position = center + off
		_cam.look_at(center, Vector3.UP)
