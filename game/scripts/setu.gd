extends MapBase

const STONES := 10
const TIME_LIMIT := 180.0

var water: MeshInstance3D
var carrying: Node3D = null
var placed := 0
var t_left := TIME_LIMIT
var over := false
var place_thing := {}
var npcs: Dictionary = {}
var cinematics: CinematicDirector
var shore_enemies: Array[EnemyActor] = []
var projectiles: Array = []


func _slot_z(i: int) -> float:
	return 12.5 - 5.0 * i


func _ready() -> void:
	map_title = "RAM SETU"
	objective = "Carry stones to the bridge head and lay them across the sea"
	fall_y = -2.5
	Util.environment(self, Color(0.16, 0.42, 0.88), Color(1.0, 0.84, 0.62), 0.72, Color(1.0, 0.94, 0.82), 0.0015)
	_build()
	var sp := Vector3(0, 1, 30)
	if CampaignManager.pending_entry_tag == "from_north":
		sp = Vector3(0, 1, 38)
	elif CampaignManager.pending_entry_tag == "from_south":
		sp = Vector3(0, 1, -44)
	CampaignManager.pending_entry_tag = ""
	setup(sp)
	player.attacked.connect(_on_shore_attack)
	player.special_attacked.connect(_on_shore_special)
	add_thing(Vector3(-6, 0, 24), "Talk to Hanuman", func(): _talk("hanuman", "Hanuman"))
	add_thing(Vector3(6, 0, 24), "Talk to Nala", func(): _talk("nala", "Nala"))
	add_extra_thing(Vector3(12, 0, 28), "Talk to Sugriva", func(): _talk("sugriva", "Sugriva"))
	add_border_gate(Vector3(-18, 0, 42), "Travel North to Vanavas Forest", "Vanavas", "from_south", 0.0)
	add_treasure_chest(Vector3(21, 0, 38), "Mahendragiri Reef Vault", "vanara_vajra_guard", 180)
	add_inscription(Vector3(10, 0, 20), "Nala's Engineering Stone", "Every boulder marked by the Vanara builders rides calmly above the roaring sea.")
	CampaignManager.discover_region("coast", hud)
	CampaignManager.discover_region("ram_setu", hud)
	place_thing = add_thing(Vector3(0, 0, _slot_z(0) + 5.0), "Lay the stone", _place)

	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.start_music("setu")

	cinematics = CinematicDirector.new()
	add_child(cinematics)
	SaveManager.save_game({"map_name": "Ram Setu", "dharma": Game.dharma, "player_hp": player.hp, "bridge_placed": placed})

	hud.toast("Pick up glowing stones (E) and lay them from the shore before the tide rises!", 6.0)
	cinematics.play_sequence(player, [
		{"from": Vector3(-18, 12, 40), "to": Vector3(8, 8, 12), "look": Vector3(0, 1, -35), "duration": 3.5, "text": "Rameswaram Shore — Across the vast ocean lies golden Lanka."},
	])


func _talk(id: String, display: String) -> void:
	if npcs.has(id) and npcs[id] is NpcCharacter:
		npcs[id].set_talking(true)
	hud.open_chat(id, display)


func _make_ocean_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.02, 0.24, 0.48, 0.90);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.56, 0.72, 0.85);

void vertex() {
	float w1 = sin(VERTEX.x * 0.18 + TIME * 1.4) * 0.22;
	float w2 = cos(VERTEX.z * 0.22 - TIME * 1.1) * 0.18;
	VERTEX.y += w1 + w2;
	NORMAL = normalize(vec3(-cos(VERTEX.x * 0.18 + TIME * 1.4) * 0.04, 1.0, sin(VERTEX.z * 0.22 - TIME * 1.1) * 0.04));
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, fresnel * 0.8 + 0.2);
	ALBEDO = col;
	METALLIC = 0.25;
	ROUGHNESS = 0.08;
	SPECULAR = 0.85;
	ALPHA = mix(0.84, 0.96, fresnel);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm


func _shore_terrain_height(x: float, z: float) -> float:
	# Sloping tropical coastline around z=14..60 (flat central marshalling ground |x|<24, z=18..42),
	# rising gently along coastal dunes & Mahendragiri flanking bluffs.
	var slope_water := 1.0 - smoothstep(12.5, 19.5, z)
	var flank_hills := clampf((absf(x) - 25.0) * 0.25, 0.0, 6.2) * (0.75 + 0.25 * sin(x * 0.1 + z * 0.08))
	var dune := sin(x * 0.08) * cos(z * 0.09) * 0.65 * clampf((z - 34.0) / 14.0, 0.0, 1.0)
	return maxf(-2.6, -2.5 * slope_water + flank_hills + dune)


func _spawn_prop(path: String, pos: Vector3, yaw: float, sc: float, add_collision: bool = false) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * sc
	add_child(inst)
	if add_collision:
		var stack: Array = [inst]
		while not stack.is_empty():
			var n = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			if n is MeshInstance3D:
				(n as MeshInstance3D).create_convex_collision(true, false)
	return inst


func _build_coast_mesh(center_z: float, size_x: float, size_z: float, is_lanka_shore: bool) -> void:
	var subdiv_x := 36
	var subdiv_z := 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_x := size_x * 0.5
	var half_z := size_z * 0.5
	var grid: Array = []
	for iz in range(subdiv_z + 1):
		var row: Array[Vector3] = []
		var vz := center_z - half_z + float(iz) * (size_z / float(subdiv_z))
		for ix in range(subdiv_x + 1):
			var vx := -half_x + float(ix) * (size_x / float(subdiv_x))
			var vy := 0.0
			if is_lanka_shore:
				# Radial/elliptical island falloff dipping cleanly underwater on ALL 4 sides (no paper-plane wings!)
				var edge_f := clampf((vz + 40.0) / 8.0, 0.0, 1.0)
				var back_f := clampf((-66.0 - vz) / 8.0, 0.0, 1.0)
				var side_f := clampf((absf(vx) - 34.0) / 9.0, 0.0, 1.0)
				var falloff := maxf(maxf(edge_f, back_f), side_f)
				vy = maxf(-3.4, -3.4 * smoothstep(0.0, 1.0, falloff))
			else:
				vy = _shore_terrain_height(vx, vz)
			row.append(Vector3(vx, vy, vz))
		grid.append(row)
	var col_faces := PackedVector3Array()
	for iz in range(subdiv_z):
		for ix in range(subdiv_x):
			var p00: Vector3 = grid[iz][ix]
			var p10: Vector3 = grid[iz][ix + 1]
			var p01: Vector3 = grid[iz + 1][ix]
			var p11: Vector3 = grid[iz + 1][ix + 1]
			st.set_uv(Vector2(float(ix), float(iz)) * 0.25); st.add_vertex(p00)
			st.set_uv(Vector2(float(ix + 1), float(iz)) * 0.25); st.add_vertex(p10)
			st.set_uv(Vector2(float(ix + 1), float(iz + 1)) * 0.25); st.add_vertex(p11)
			st.set_uv(Vector2(float(ix), float(iz)) * 0.25); st.add_vertex(p00)
			st.set_uv(Vector2(float(ix + 1), float(iz + 1)) * 0.25); st.add_vertex(p11)
			st.set_uv(Vector2(float(ix), float(iz + 1)) * 0.25); st.add_vertex(p01)
			col_faces.append_array([p00, p10, p11, p00, p11, p01])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = TerrainMaterial.build_region_terrain("lanka" if is_lanka_shore else "coast", -0.8, 0.0)
	add_child(mi)
	var sb := StaticBody3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(col_faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)


func _build() -> void:
	# 1. Animated Palk Strait Ocean with Shoreline Breaking Foam + Deep Fresnels
	water = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(560, 560)
	pm.subdivide_width = 72
	pm.subdivide_depth = 72
	water.mesh = pm
	var sea_mat := WaterMaterial.ocean_material()
	sea_mat.set_shader_parameter("shore_z", 15.5)
	water.material_override = sea_mat
	water.position.y = -1.2
	add_child(water)

	# 2. Undulating Sloped Rameswaram Coastline + Opposite Lanka Basalt Shore (Replaces Flat Slabs)
	_build_coast_mesh(37.0, 96.0, 54.0, false)
	_build_coast_mesh(-57.0, 108.0, 48.0, true)

	# Coastal Granite Headlands & Coral Reef Boulders framing both shores
	var rng_rock := RandomNumberGenerator.new()
	rng_rock.seed = 19
	var boulder_tfs: Array[Transform3D] = []
	var reef_tfs: Array[Transform3D] = []
	var cliff_tfs: Array[Transform3D] = []
	for i in 30:
		var rx := rng_rock.randf_range(-38, 38)
		var rz := rng_rock.randf_range(16, 48)
		if absf(rx) < 6.5 and rz < 28.0:
			continue
		var ry := _shore_terrain_height(rx, rz)
		var r := rng_rock.randf_range(0.65, 1.55)
		if i % 5 == 0 and absf(rx) > 22.0:
			cliff_tfs.append(Transform3D(Basis(Vector3.UP, rng_rock.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng_rock.randf_range(0.9, 1.35)), Vector3(rx, ry - 0.8, rz)))
		elif i % 3 == 0:
			reef_tfs.append(Transform3D(Basis(Vector3.UP, rng_rock.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * r * 0.55), Vector3(rx, ry - 0.15, rz)))
		else:
			boulder_tfs.append(Transform3D(Basis(Vector3.UP, rng_rock.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * r), Vector3(rx, ry - 0.08, rz)))

	# Submerged & Shoreline Coral Reef Boulders framing Ram Setu Bridge Approach
	for bi in range(18):
		var bz := 13.0 - float(bi) * 3.1
		var side := -1.0 if bi % 2 == 0 else 1.0
		var bx := side * (4.2 + float(bi % 3) * 1.4)
		reef_tfs.append(Transform3D(Basis(Vector3.UP, float(bi) * 0.7) * Basis.from_scale(Vector3.ONE * rng_rock.randf_range(0.45, 0.72)), Vector3(bx, -0.75, bz)))

	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/rocks/boulder_realistic.glb", boulder_tfs, 140.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/rocks/setu_reef_boulder.glb", reef_tfs, 145.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/rocks/granite_cliff_formation.glb", cliff_tfs, 185.0, false)

	# Kishkindha Shore Sanctuary Pavilion & Mahendragiri Watch
	_spawn_prop("res://assets/environments/props/temple_mandapa.glb", Vector3(22.0, _shore_terrain_height(22.0, 34.0), 34.0), -0.35, 0.75, true)

	# Authentic Sculpted Citadel Skyline of Lanka across Palk Strait
	_spawn_prop("res://assets/environments/props/ancient_gate_torana.glb", Vector3(0.0, 0.0, -42.0), 0.0, 1.45, true)
	_spawn_prop("res://assets/environments/architecture/lanka_bastion_wall.glb", Vector3(-22.0, 0.0, -50.0), 0.0, 1.0, true)
	_spawn_prop("res://assets/environments/architecture/lanka_bastion_wall.glb", Vector3(22.0, 0.0, -50.0), 0.0, 1.0, true)
	_spawn_prop("res://assets/environments/architecture/lanka_citadel_palace.glb", Vector3(0.0, 0.0, -68.0), 0.0, 1.0, true)
	_spawn_prop("res://assets/environments/rocks/granite_cliff_formation.glb", Vector3(-34.0, -1.8, -56.0), 0.5, 1.4)
	_spawn_prop("res://assets/environments/rocks/granite_cliff_formation.glb", Vector3(34.0, -1.8, -56.0), -0.7, 1.4)

	# Coastal Coconut Palms, Dune Bamboo & Beach Grass Undergrowth (MultiMesh)
	var palm_tfs: Array[Transform3D] = []
	var beach_grass: Array[Transform3D] = []
	var beach_bamboos: Array[Transform3D] = []
	for i in 24:
		var px := -34.0 + float(i) * 3.0 + rng_rock.randf_range(-1.2, 1.2)
		var pz := rng_rock.randf_range(38.0, 52.0)
		if absf(px) < 8.0 and pz < 42.0:
			continue
		var py := _shore_terrain_height(px, pz)
		palm_tfs.append(Transform3D(Basis(Vector3.UP, rng_rock.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng_rock.randf_range(0.9, 1.32)), Vector3(px, py - 0.12, pz)))
	for i in 10:
		var bx := -28.0 + float(i) * 6.2
		var bz := rng_rock.randf_range(44.0, 50.0)
		beach_bamboos.append(Transform3D(Basis(Vector3.UP, float(i) * 0.9), Vector3(bx, _shore_terrain_height(bx, bz) - 0.1, bz)))
	for i in 140:
		var gx := rng_rock.randf_range(-34.0, 34.0)
		var gz := rng_rock.randf_range(26.0, 54.0)
		beach_grass.append(Transform3D(Basis(Vector3.UP, rng_rock.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng_rock.randf_range(0.85, 1.5)), Vector3(gx, _shore_terrain_height(gx, gz) - 0.05, gz)))

	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/coconut_palm.glb", palm_tfs, 150.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/bamboo_clump.glb", beach_bamboos, 120.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/grass_undergrowth.glb", beach_grass, 52.0, false)

	# Heavy Tusker Hauler & Coastal Scout Steed
	register_mount(MountActor.spawn_mount(self, Vector3(-14.0, 0.0, 26.0), MountActor.Kind.ELEPHANT, 0.2))
	register_mount(MountActor.spawn_mount(self, Vector3(16.0, 0.0, 24.0), MountActor.Kind.HORSE, -0.3))
	WildlifeActor.spawn_wildlife(self, Vector3(20.0, 0.0, 40.0), "monkey", 7)

	# Coastal Rakshasa Disruption Scouts near Mahendragiri bluff
	for ep in [Vector3(19.0, 0.0, 32.0), Vector3(-20.0, 0.0, 34.0)]:
		var ea := EnemyActor.spawn_enemy(self, ep, "rakshasa", "Lanka Shore Scout", false, shore_enemies.size() + 1)
		ea.hit_player.connect(func(d): player.take_damage(d))
		ea.defeated.connect(func(node_ref):
			Game.record_enemy_kill()
			if is_instance_valid(node_ref):
				node_ref.queue_free()
		)
		shore_enemies.append(ea)

	# Genuine Rigged 3D Characters
	npcs["hanuman"] = NpcCharacter.spawn(self, Vector3(-6, 0, 24), "res://assets/characters/hanuman.glb", "Hanuman", 0.35)
	npcs["nala"] = NpcCharacter.spawn(self, Vector3(6, 0, 24), "res://assets/characters/vanara.glb", "Nala", -0.35)
	npcs["sugriva"] = NpcCharacter.spawn(self, Vector3(12, 0, 28), "res://assets/characters/vanara.glb", "Sugriva", -0.6, 1.06)
	for i in 6:
		NpcCharacter.spawn(self, Vector3(-16 + i * 6.5, 0, 36), "res://assets/characters/vanara.glb", "Vanara", 0.0, 0.96)

	# Sacred sculpted boulders to carry (12 available, 10 needed — preserves things.size() contract!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var reef_ps := load("res://assets/environments/rocks/setu_reef_boulder.glb") as PackedScene
	for i in STONES + 2:
		var p := Vector3(rng.randf_range(-18, 18), 0, rng.randf_range(20, 40))
		var st := Node3D.new()
		st.position = p + Vector3(0, 0.4, 0)
		add_child(st)
		if reef_ps != null:
			var rm := reef_ps.instantiate() as Node3D
			rm.scale = Vector3.ONE * 0.35
			st.add_child(rm)
		else:
			Util.box(st, Vector3.ZERO, Vector3(2.0, 0.75, 2.0), Color(0.88, 0.55, 0.22), false, 0.2, PbrLibrary.sandstone())
		Util.cyl(st, Vector3(0, 0.42, 0), 0.45, 0.08, Color(1.0, 0.80, 0.28), false, 0.7, 0.85, PbrLibrary.burnished_gold(0.45))
		var th := {"pos": p, "text": "Pick up stone", "fn": Callable()}
		th.fn = _pick.bind(st, th)
		things.append(th)


func _pick(st: Node3D, th: Dictionary) -> void:
	if carrying != null:
		hud.toast("Lay the stone you are carrying first.", 2.0)
		return
	carrying = st
	things.erase(th)
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_sfx("ui")
	hud.toast("Stone lifted. Walk to the bridge head and press E.", 3.0)


func _place() -> void:
	if carrying == null:
		hud.toast("Pick up a stone first.", 2.0)
		return
	var bz := _slot_z(placed)
	var seg := Util.box(self, Vector3(0, -0.24, bz), Vector3(6.6, 0.65, 5.0), Color(0.8, 0.65, 0.44), true, 0.0, PbrLibrary.carved_sandstone())
	# Natural megaboulder causeway piers underneath each laid Ram Setu stone span
	var reef_ps := load("res://assets/environments/rocks/setu_reef_boulder.glb") as PackedScene
	if reef_ps != null:
		for bx in [-1.8, 1.8]:
			var rp := reef_ps.instantiate() as Node3D
			rp.position = Vector3(bx, -0.35, 0.0)
			rp.rotation.y = float(placed) * 0.9 + bx
			rp.scale = Vector3.ONE * 0.72
			seg.add_child(rp)
	carrying.queue_free()
	carrying = null
	placed += 1
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_sfx("stone")
	if placed >= STONES:
		_win()
	else:
		place_thing.pos = Vector3(0, 0, _slot_z(placed) + 5.0)


func _win() -> void:
	over = true
	things.erase(place_thing)
	Game.add_dharma(2 if t_left > TIME_LIMIT * 0.5 else 1)
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_sfx("dharma")
	objective = "Cross the bridge to Lanka"
	hud.toast("Ram Setu is complete! Cross into Lanka.", 6.0)
	add_thing(Vector3(0, 0, -38), "Enter Lanka", func():
		if streamer != null:
			streamer.traverse_to_region("Lanka", "from_north", player, hud)
		else:
			Game.go("Lanka")
	)
	CampaignManager.complete_mission("m_setu_construction", Game.selected_character, hud)
	Game.complete_level("Ram Setu")
	SaveManager.save_game({"map_name": "Ram Setu", "dharma": Game.dharma, "player_hp": player.hp, "bridge_placed": placed, "selected_character": Game.selected_character})


func _fail() -> void:
	over = true
	hud.toast("The tide has risen. Try again.", 3.0)
	await get_tree().create_timer(3.0).timeout
	get_tree().reload_current_scene()


func _on_shore_attack() -> void:
	var dmg := player.get_attack_damage(20.0)
	spawn_vfx_burst(player.global_position + Vector3(0, 1.0, 0), player.get_astra_color(), 3.2)
	for e in shore_enemies:
		if is_instance_valid(e) and e.ai_state != EnemyActor.State.DEFEATED:
			if e.global_position.distance_to(player.global_position) < 5.2:
				e.apply_damage(dmg, e.global_position - player.global_position)


func _on_shore_special(origin: Vector3, _dir: Vector3, power: float, color: Color) -> void:
	spawn_vfx_burst(origin, color, 6.0)
	for e in shore_enemies:
		if is_instance_valid(e) and e.ai_state != EnemyActor.State.DEFEATED:
			if e.global_position.distance_to(origin) < 8.5:
				e.apply_damage(power, e.global_position - origin)


func tick(delta: float) -> void:
	for e in shore_enemies:
		if is_instance_valid(e):
			e.update_ai(delta, player.global_position)
	if carrying != null:
		carrying.global_position = player.global_position + Vector3(0, 2.6, 0)
	if over:
		return
	t_left -= delta
	water.position.y = -1.2 + 0.7 * (1.0 - t_left / TIME_LIMIT)
	if t_left <= 0.0:
		_fail()


func extra_info() -> String:
	return "\nStones laid: %d/%d | Tide in: %d s%s" % [placed, STONES, int(maxf(t_left, 0.0)), " | carrying stone" if carrying != null else ""]
