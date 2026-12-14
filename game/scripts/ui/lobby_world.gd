class_name LobbyWorld
extends Node3D

## Ayodhya Palace Sarayu Terrace Courtyard 3D Lobby Scene.
## Hosts detailed ancient Indian architecture, Poly Haven CC0 props/vegetation, HDR sky, and playable character preview.

const COURTYARD_SCENE := preload("res://assets/environments/lobby/ayodhya_courtyard.glb")
const BANNER_SCENE := preload("res://assets/environments/lobby/ayodhya_banner.glb")
const SKY_HDR := preload("res://assets/environments/sky/sunflowers_puresky_2k.hdr")

var cam: Camera3D
var hero_anchor: Node3D
var hero_rig: CharacterRig
var _rim_light: DirectionalLight3D
var _showcase_spot: OmniLight3D
var flags: Array[Node3D] = []
var trees: Array[Node3D] = []
var _diya_lights: Array[OmniLight3D] = []
var _lobby_env: Environment

var preview_mode := false
var panel_open := false
var orbit_angle := 0.0
var orbit_height := 0.22
var orbit_dist := 3.45
var _target_orbit_dist := 3.45
var user_dragged := false
var _time := 0.0
var _intro_anim_cd := 0.0
var _current_hero_id := ""


func _ready() -> void:
	_setup_lighting_and_sky()
	_build_courtyard()

	cam = Camera3D.new()
	cam.fov = 50.0
	cam.position = Vector3(0.45, 1.48, 5.45)
	add_child(cam)
	cam.look_at(Vector3(0.12, 1.92, -3.5), Vector3.UP)
	cam.current = true

	hero_anchor = Node3D.new()
	hero_anchor.position = Vector3(0.25, 0.25, 0.0)
	add_child(hero_anchor)

	set_hero("rama")


func _setup_lighting_and_sky() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = SKY_HDR
	sky_mat.energy_multiplier = 0.85
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.65
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Balanced cinematic color response (avoids orange washout / blown bloom)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.05
	env.ssil_enabled = false
	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.35
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0026
	env.fog_light_color = Color(0.76, 0.83, 0.91)
	env.fog_sky_affect = 0.14

	_lobby_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Key morning sunlight from front-right-high illuminating Rama & palace colonnade clearly
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.94, 0.86)
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 75.0
	sun.shadow_bias = 0.03
	sun.position = Vector3(16.0, 22.0, 18.0)
	add_child(sun)
	sun.look_at(Vector3(0.0, 2.0, -10.0), Vector3.UP)

	# Soft cool-warm opposite rim light for crown & silhouette relief
	_rim_light = DirectionalLight3D.new()
	_rim_light.light_color = Color(0.86, 0.91, 1.0)
	_rim_light.light_energy = 0.40
	_rim_light.shadow_enabled = false
	_rim_light.position = Vector3(-14.0, 9.0, -9.0)
	add_child(_rim_light)
	_rim_light.look_at(Vector3(0.25, 1.35, 0.0), Vector3.UP)

	_showcase_spot = OmniLight3D.new()
	_showcase_spot.position = Vector3(-1.35, 2.25, 1.85)
	_showcase_spot.omni_range = 8.5
	_showcase_spot.light_energy = 0.0
	_showcase_spot.shadow_enabled = false
	add_child(_showcase_spot)


func set_hero(char_id: String, play_intro: bool = false) -> void:
	var prof := CharacterDatabase.get_character(char_id)
	_target_orbit_dist = float(prof.get("showcase_distance", 3.45))
	var accent: Color = prof.get("accent_color", Color(0.95, 0.72, 0.25))
	if _rim_light != null:
		_rim_light.light_color = Color(0.86, 0.91, 1.0).lerp(accent, 0.35)
	if _showcase_spot != null:
		_showcase_spot.light_color = Color(1.0, 0.96, 0.88).lerp(accent, 0.30)

	if _current_hero_id == char_id and hero_rig != null:
		if play_intro:
			play_showcase_intro(char_id)
		return
	_current_hero_id = char_id
	if hero_rig != null:
		hero_anchor.remove_child(hero_rig)
		hero_rig.queue_free()
		hero_rig = null
	var scene_path := CharacterDatabase.get_scene_path(char_id)
	if ResourceLoader.exists(scene_path):
		var sc_char: PackedScene = load(scene_path)
		if sc_char != null:
			hero_rig = sc_char.instantiate() as CharacterRig
			if hero_rig != null:
				hero_anchor.add_child(hero_rig)
				_apply_saved_equipment()
				if play_intro:
					call_deferred("play_showcase_intro", char_id)
				return
	var glb_path := "res://assets/characters/%s.glb" % char_id
	if not ResourceLoader.exists(glb_path):
		glb_path = "res://assets/characters/rama_realistic/rama.glb"
	var sc: PackedScene = load(glb_path)
	if sc != null:
		hero_rig = CharacterRig.new()
		hero_rig.model_scene = sc
		hero_anchor.add_child(hero_rig)
		_apply_saved_equipment()
		if play_intro:
			call_deferred("play_showcase_intro", char_id)


func _apply_saved_equipment() -> void:
	if hero_rig == null:
		return
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.get("profile") is Dictionary:
		hero_rig.apply_equipment(InventoryDatabase.get_equipped_slots(gnode.profile))


func refresh_hero_equipment(slots: Dictionary) -> void:
	if hero_rig != null:
		hero_rig.apply_equipment(slots)


func play_showcase_intro(char_id: String = "") -> void:
	var cid := _current_hero_id if char_id.is_empty() else char_id
	var prof := CharacterDatabase.get_character(cid)
	_target_orbit_dist = float(prof.get("showcase_distance", 3.45))
	orbit_angle = -0.42
	orbit_height = 0.24 if cid != "jatayu" else 0.48
	user_dragged = false
	_intro_anim_cd = 1.9
	if hero_rig != null:
		var sig := String(prof.get("showcase_anim", "BowAim"))
		if sig in ["BowAim", "FlyFlap", "Glide"]:
			hero_rig.travel(sig)
		else:
			hero_rig.trigger_action(sig)


func set_camera_angle(angle_rad: float, height_off: float = 0.22) -> void:
	user_dragged = true
	orbit_angle = angle_rad
	orbit_height = height_off


func set_preview_mode(enabled: bool) -> void:
	preview_mode = enabled
	if _showcase_spot != null:
		_showcase_spot.light_energy = 1.15 if enabled else 0.0
	if not enabled:
		orbit_angle = 0.0
		orbit_height = 0.22
		orbit_dist = 3.45
		_target_orbit_dist = 3.45
		user_dragged = false
		if hero_rig != null:
			hero_rig.travel("Idle")
	else:
		play_showcase_intro(_current_hero_id)


func set_panel_open(is_open: bool) -> void:
	panel_open = is_open


func add_orbit_drag(dx: float, dy: float) -> void:
	if not preview_mode:
		return
	user_dragged = true
	orbit_angle -= dx * 0.0085
	orbit_height = clampf(orbit_height + dy * 0.004, -0.35, 1.15)


func _spawn_gltf(path: String, pos: Vector3, rot_y: float = 0.0, sc: float = 1.0, parent: Node = self) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation.y = rot_y
	inst.scale = Vector3.ONE * sc
	parent.add_child(inst)
	return inst


func _build_courtyard() -> void:
	# 1. Detailed Ayodhya Palace & Courtyard Architecture GLB (standing dais floor exact at Y = +0.25m)
	if COURTYARD_SCENE != null:
		var palace := COURTYARD_SCENE.instantiate() as Node3D
		if palace != null:
			add_child(palace)

	# 2. Twin Suryavansha Silk Banners with GPU Vertex Cloth Wave Shader
	for spec in [
		[Vector3(-5.5, 0.0, -9.6), 0.16],
		[Vector3(6.0, 0.0, -9.6), PI - 0.16],
	]:
		if BANNER_SCENE != null:
			var b := BANNER_SCENE.instantiate() as Node3D
			if b != null:
				b.position = spec[0]
				b.rotation.y = spec[1]
				add_child(b)
				flags.append(b)
				_apply_cloth_wind_shader(b)

	# 3. Ornate Brass Vessels, Planters, and Diya Lantern Stands (Optimized Poly Haven CC0 Props)
	var vase_path := "res://assets/environments/lobby_props_opt/brass_vase_01.glb"
	for vx in [-7.25, 7.25]:
		_spawn_gltf(vase_path, Vector3(vx, 1.24, -12.6), 0.0, 1.35)

	var pot_path := "res://assets/environments/lobby_props/brass_pot_01/brass_pot_01_1k.gltf"
	for pt in [
		[Vector3(-3.35, 0.0, -5.2), 0.4, 1.85],
		[Vector3(3.85, 0.0, -5.2), -0.5, 1.85],
		[Vector3(-3.35, 0.0, -11.4), 1.1, 1.95],
		[Vector3(3.85, 0.0, -11.4), -0.9, 1.95],
	]:
		_spawn_gltf(pot_path, pt[0], pt[1], pt[2])

	var clay_pot_path := "res://assets/environments/lobby_props/planter_pot_clay/planter_pot_clay_1k.gltf"
	var fern_path := "res://assets/environments/lobby_props/fern_02/fern_02_1k.gltf"
	for pp in [
		Vector3(-9.0, 0.0, -11.4),
		Vector3(9.0, 0.0, -11.4),
		Vector3(-9.0, 0.0, -3.5),
		Vector3(9.0, 0.0, -3.5),
	]:
		_spawn_gltf(clay_pot_path, pp, 0.0, 2.2)
		_spawn_gltf(fern_path, pp + Vector3(0.0, 0.36, 0.0), pp.x * 0.5, 1.35)

	# Hanging Diya Lantern Stands flanking central courtyard dais
	var lantern_path := "res://assets/environments/lobby_props/brass_diya_lantern/brass_diya_lantern_1k.gltf"
	var bronze_mat := PbrLibrary.antique_bronze()
	for lx: float in [-3.4, 3.9]:
		var pos_base := Vector3(lx, 0.0, -3.0)
		Util.cyl(self, pos_base + Vector3(0, 0.90, 0), 0.035, 1.80, Color(0.45, 0.34, 0.19), false, 0.0, 1.0, bronze_mat)
		_spawn_gltf(pot_path, pos_base, 0.0, 1.35)
		var arm_dir: float = 1.0 if lx < 0.0 else -1.0
		var tip := pos_base + Vector3(arm_dir * 0.30, 1.78, 0.0)
		Util.box(self, pos_base + Vector3(arm_dir * 0.15, 1.79, 0.0), Vector3(0.34, 0.035, 0.035), Color(0.45, 0.34, 0.19), false, 0.0, bronze_mat)
		_spawn_gltf(lantern_path, tip - Vector3(0.12, 0.17, 0.0), 0.0, 2.35)
		Util.sphere(self, tip + Vector3(0.0, -0.45, 0.0), 0.024, Color(1.0, 0.72, 0.25), 2.8)
		var l := OmniLight3D.new()
		l.position = tip + Vector3(0.0, -0.42, 0.10)
		l.light_color = Color(1.0, 0.74, 0.42)
		l.light_energy = 1.15
		l.omni_range = 7.0
		add_child(l)
		_diya_lights.append(l)

	# 4. Authentic CC0 Courtyard & Royal Garden Vegetation (Optimized Budgets + Far Shadow Culling)
	var tree_path := "res://assets/environments/lobby_props_opt/island_tree_01.glb"
	var shrub2_path := "res://assets/environments/lobby_props_opt/shrub_02.glb"
	var shrub1_path := "res://assets/environments/lobby_props_opt/shrub_01.glb"
	var boulder_path := "res://assets/environments/lobby_props_opt/boulder_01.glb"

	# Flanking planter trees + lush side garden grove for 360-degree showcase vista
	for spec in [
		[Vector3(-11.8, 0.05, -7.8), 0.4, 1.05, true],
		[Vector3(11.8, 0.05, -7.8), -0.9, 1.08, true],
		[Vector3(-11.8, 0.05, 5.0), 1.8, 1.00, true],
		[Vector3(11.8, 0.05, 5.0), -1.4, 1.02, true],
		[Vector3(-18.5, -0.15, -3.5), 1.3, 1.38, false],
		[Vector3(18.5, -0.15, -3.5), -1.8, 1.42, false],
		[Vector3(-19.0, -0.15, 7.5), 0.6, 1.32, false],
		[Vector3(19.0, -0.15, 7.5), -0.7, 1.35, false],
		[Vector3(-23.0, -0.15, -14.5), 0.8, 1.68, false],
		[Vector3(23.0, -0.15, -14.5), -0.6, 1.65, false],
		[Vector3(-25.0, -0.15, -26.5), 2.1, 1.90, false],
		[Vector3(25.0, -0.15, -26.5), -2.2, 1.88, false],
		[Vector3(-15.5, -0.15, -34.0), 0.2, 1.82, false],
		[Vector3(15.5, -0.15, -34.0), 1.1, 1.82, false],
	]:
		var tr := _spawn_gltf(tree_path, spec[0], spec[1], spec[2])
		if tr != null:
			trees.append(tr)
			if not spec[3]:
				for mi in tr.find_children("*", "GeometryInstance3D", true, false):
					(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rng := RandomNumberGenerator.new()
	rng.seed = 108
	for side: float in [-1.0, 1.0]:
		var bx: float = side * 11.8
		for bz: float in [-10.8, -5.2, -1.6, 2.2, 6.2]:
			_spawn_gltf(shrub2_path, Vector3(bx + rng.randf_range(-0.9, 0.9), 0.04, bz), rng.randf_range(0.0, TAU), rng.randf_range(0.75, 1.05))
			_spawn_gltf(fern_path, Vector3(bx + rng.randf_range(-1.4, 1.4), 0.07, bz + 1.1), rng.randf_range(0.0, TAU), rng.randf_range(1.1, 1.6))
		_spawn_gltf(shrub1_path, Vector3(bx + 1.2 * side, 0.07, -3.2), rng.randf_range(0.0, TAU), 0.85)
		_spawn_gltf(shrub1_path, Vector3(bx + 1.1 * side, 0.07, 4.0), rng.randf_range(0.0, TAU), 0.90)
		_spawn_gltf(boulder_path, Vector3(bx - 1.1 * side, 0.02, -9.2), rng.randf_range(0.0, TAU), 0.65)
		_spawn_gltf(boulder_path, Vector3(bx + 1.2 * side, 0.02, 0.5), rng.randf_range(0.0, TAU), 0.52)

	# 5. Subtle Sunlit Pollen / Golden Incense Motes
	var dust := CPUParticles3D.new()
	dust.amount = 28
	dust.lifetime = 5.5
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(7.5, 2.8, 7.5)
	dust.position = Vector3(0.0, 2.0, -2.5)
	dust.gravity = Vector3(0, 0.05, 0)
	dust.initial_velocity_min = 0.04
	dust.initial_velocity_max = 0.16
	dust.scale_amount_min = 0.018
	dust.scale_amount_max = 0.042
	var pm := SphereMesh.new()
	pm.radius = 0.5
	pm.height = 1.0
	pm.material = Util.mat(Color(1.0, 0.86, 0.52), 1.4)
	dust.mesh = pm
	add_child(dust)


func _apply_cloth_wind_shader(banner_root: Node3D) -> void:
	var meshes: Array = banner_root.find_children("*", "MeshInstance3D", true, false)
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null or not ("Cloth" in mi.name):
			continue
		var orig := mi.mesh.surface_get_material(0) as StandardMaterial3D
		var tex: Texture2D = orig.albedo_texture if orig != null else null
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D tex_albedo : source_color;
void vertex() {
	float pin = smoothstep(0.06, 0.95, UV.y);
	float w1 = sin(TIME * 2.4 + VERTEX.x * 3.8 + VERTEX.y * 2.1) * 0.08;
	float w2 = cos(TIME * 3.6 - VERTEX.y * 4.5 + VERTEX.x * 2.4) * 0.035;
	VERTEX.z += (w1 + w2) * pin;
	VERTEX.x += sin(TIME * 2.0 + VERTEX.y * 3.0) * 0.025 * pin;
}
void fragment() {
	vec4 c = texture(tex_albedo, UV);
	ALBEDO = c.rgb;
	ROUGHNESS = 0.68;
}
"""
		var sm := ShaderMaterial.new()
		sm.shader = sh
		if tex != null:
			sm.set_shader_parameter("tex_albedo", tex)
		mi.set_surface_override_material(0, sm)


func _process(delta: float) -> void:
	_time += delta
	# Keep sunlit Ayodhya courtyard free of volumetric haze wash or excess bloom after Graphics preset swaps
	if _lobby_env != null:
		if _lobby_env.volumetric_fog_enabled:
			_lobby_env.volumetric_fog_enabled = false
		if _lobby_env.glow_bloom > 0.05:
			_lobby_env.glow_bloom = 0.035
		if _lobby_env.ssil_enabled:
			_lobby_env.ssil_enabled = false

	for i in flags.size():
		flags[i].rotation.z = sin(_time * 1.4 + i * 1.3) * 0.012
	for i in trees.size():
		trees[i].rotation.z = sin(_time * 0.85 + i * 0.7) * 0.012
	for i in _diya_lights.size():
		_diya_lights[i].light_energy = 1.0 + 0.14 * sin(_time * 5.2 + i * 2.1) + 0.06 * cos(_time * 8.7 + i)

	if _intro_anim_cd > 0.0:
		_intro_anim_cd -= delta
		if _intro_anim_cd <= 0.0 and hero_rig != null and preview_mode:
			hero_rig.travel("Idle")

	if preview_mode:
		orbit_dist = lerpf(orbit_dist, _target_orbit_dist, minf(5.5 * delta, 1.0))
		if not user_dragged:
			orbit_angle += delta * (0.28 if _intro_anim_cd > 0.0 else 0.38)
		var hero_y := 1.42 if _current_hero_id == "jatayu" else (1.34 if _current_hero_id == "ravana" else 1.24)
		var hero_c := Vector3(0.25, hero_y, 0.0)
		var cam_off := Vector3(sin(orbit_angle) * orbit_dist, orbit_height, cos(orbit_angle) * orbit_dist)
		var target_pos := hero_c + cam_off
		var fwd := Vector3(-cam_off.x, 0.0, -cam_off.z).normalized()
		var right_v := fwd.cross(Vector3.UP).normalized()
		var look_tgt := hero_c + right_v * (0.68 if panel_open else 0.0)
		cam.position = cam.position.lerp(target_pos, minf(6.5 * delta, 1.0))
		cam.look_at(look_tgt, Vector3.UP)
	else:
		var base_pos := Vector3(-0.25 if panel_open else 0.45, 1.46 if panel_open else 1.48, 5.50 if panel_open else 5.45)
		var drift := Vector3(
			base_pos.x + sin(_time * 0.30) * 0.16,
			base_pos.y + cos(_time * 0.24) * 0.05,
			base_pos.z + cos(_time * 0.20) * 0.10
		)
		var look_x := 1.02 if panel_open else 0.12
		var look_y := 1.78 if panel_open else 1.92
		cam.position = cam.position.lerp(drift, minf(3.2 * delta, 1.0))
		cam.look_at(Vector3(look_x, look_y, -3.5), Vector3.UP)
