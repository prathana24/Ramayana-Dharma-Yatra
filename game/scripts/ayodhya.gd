extends MapBase

var awaiting := false
var portal: Node3D
var gold := Color(0.74, 0.59, 0.28)
var npcs: Dictionary = {}
var cinematics: CinematicDirector


func _ready() -> void:
	map_title = "AYODHYA"
	objective = "Speak with Sage Vasishtha, then with King Dasharatha"
	Util.environment(self, Color(0.18, 0.48, 0.92), Color(1.0, 0.88, 0.68), 0.70, Color(1.0, 0.95, 0.86), 0.0018)
	_build()
	var sp := Vector3(0, 1, 34)
	if CampaignManager.pending_entry_tag == "from_south":
		sp = Vector3(0, 1, 56)
	CampaignManager.pending_entry_tag = ""
	setup(sp)
	add_thing(Vector3(-7, 0, 6), "Talk to Sage Vasishtha", func(): _talk("vasishtha", "Sage Vasishtha"))
	add_thing(Vector3(7, 0, 6), "Talk to Lakshmana", func(): _talk("lakshmana", "Lakshmana"))
	add_thing(Vector3(0, 0, -18), "Speak to King Dasharatha", _dilemma)

	# Additional authentic characters (via extra_things to preserve 3 core interactions)
	add_extra_thing(Vector3(-12, 0, -14), "Talk to Sita", func(): _talk("sita", "Sita"))
	add_extra_thing(Vector3(10, 0, -20), "Talk to Queen Kaikeyi", func(): _talk("kaikeyi", "Queen Kaikeyi"))
	add_extra_thing(Vector3(-14, 0, 20), "Talk to Ayodhya Citizen", func(): _talk("citizen", "Citizen of Ayodhya"))
	add_treasure_chest(Vector3(32, 0, 2), "Ayodhya Temple Vault", "ayodhya_royal_silk", 150)
	add_inscription(Vector3(-28, 0, -34), "Sarayu River Ghat Edict", "By decree of King Dasharatha, the northern road greets pilgrims along the sacred Sarayu.")
	add_border_gate(Vector3(0, 0, 66), "Cross Southern Gate into Vanavas Forest", "Vanavas", "from_north", 0.0)
	CampaignManager.discover_region("ayodhya", hud)

	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.start_music("ayodhya")

	cinematics = CinematicDirector.new()
	add_child(cinematics)
	SaveManager.save_game({"map_name": "Ayodhya", "dharma": Game.dharma, "player_hp": player.hp, "player_pos": [0.0, 1.0, 34.0]})

	hud.toast("Welcome to Ayodhya. Walk up the royal road.", 5.0)
	cinematics.play_sequence(player, [
		{"from": Vector3(-16, 14, 42), "to": Vector3(0, 9, 14), "look": Vector3(0, 5, -35), "duration": 3.5, "text": "Ayodhya — Jewel of Kosala, where Dharma guides the crown."},
		{"from": Vector3(8, 4, -8), "to": Vector3(-4, 3.5, -12), "look": Vector3(0, 2, -20), "duration": 2.8, "text": "Speak with Sage Vasishtha and Lakshmana, then attend King Dasharatha."},
	])


func _talk(id: String, display: String) -> void:
	if npcs.has(id) and npcs[id] is NpcCharacter:
		npcs[id].set_talking(true)
	hud.open_chat(id, display)


func _ayodhya_terrain_height(x: float, z: float) -> float:
	# Flat walkable palace plaza & avenue (|x| <= 46, z in [-58..66]); drops into Sarayu river basin north (z < -62)
	# and rises gently into wooded outskirts hills outside the city promenade.
	var river_dip := -2.0 * exp(-pow((z + 76.0) / 8.5, 2.0))
	var dist_edge := maxf(0.0, absf(x) - 46.0)
	var hills := clampf(dist_edge * 0.11, 0.0, 4.8) * (0.65 + 0.35 * sin(x * 0.08 + z * 0.06))
	return maxf(-2.4, hills + river_dip)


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


func _build() -> void:
	# 1. Undulating Ayodhya Heightfield Grounds + Triplanar Terrain Splatting (Avenue, Plaza, Grass & Riverbank)
	var size_m := 196.0
	var subdiv := 48
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := size_m / float(subdiv)
	var half := size_m * 0.5
	var grid: Array = []
	for iz in range(subdiv + 1):
		var row: Array[Vector3] = []
		var vz := -half + float(iz) * step
		for ix in range(subdiv + 1):
			var vx := -half + float(ix) * step
			row.append(Vector3(vx, _ayodhya_terrain_height(vx, vz), vz))
		grid.append(row)
	var col_faces := PackedVector3Array()
	for iz in range(subdiv):
		for ix in range(subdiv):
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
	var t_mi := MeshInstance3D.new()
	t_mi.mesh = st.commit()
	t_mi.material_override = TerrainMaterial.build_region_terrain("ayodhya", -0.45, 5.0)
	add_child(t_mi)
	var t_body := StaticBody3D.new()
	var t_shape := ConcavePolygonShape3D.new()
	t_shape.set_faces(col_faces)
	var t_cs := CollisionShape3D.new()
	t_cs.shape = t_shape
	t_body.add_child(t_cs)
	add_child(t_body)

	# Ceremonial Red Runner Carpet along the Royal Axis & Cobble Forecourt
	Util.box(self, Vector3(0, 0.03, 2), Vector3(11.0, 0.05, 114), Color(0.84, 0.72, 0.52), false, 0.0, PbrLibrary.cobble_road())
	Util.box(self, Vector3(0, 0.06, -18), Vector3(3.2, 0.03, 30), Color(0.68, 0.14, 0.14), false, 0.0, PbrLibrary.textile("carpet", Color(0.68, 0.14, 0.14)))

	# 2. Authentic Sculpted Royal Palace of Kosala (Replaces Primitive Box Palace)
	_spawn_prop("res://assets/environments/architecture/ayodhya_palace_facade.glb", Vector3(0.0, 0.0, -45.0), 0.0, 1.0, true)
	# Royal Throne Canopy in Forecourt for King Dasharatha's Decree
	Util.box(self, Vector3(0, 0.45, -22), Vector3(4.2, 0.9, 2.2), Color(0.86, 0.72, 0.46), true, 0.0, PbrLibrary.carved_sandstone())
	for cx in [-2.2, 2.2]:
		Util.cyl(self, Vector3(cx, 2.6, -22), 0.22, 5.2, gold, true, 0.1, 0.85, PbrLibrary.burnished_gold(0.22))
	Util.box(self, Vector3(0, 5.3, -22), Vector3(5.2, 0.35, 3.0), gold, false, 0.1, PbrLibrary.burnished_gold(0.25))

	# 3. Marble Courtyard Water Basins & Authentic Temple Mandapas + South Torana Gate
	for fx in [-13.5, 13.5]:
		Util.cyl(self, Vector3(fx, 0.38, -4), 2.8, 0.76, Color(0.95, 0.92, 0.86), true, 0.0, 1.0, PbrLibrary.ivory_marble())
		var f_water := MeshInstance3D.new()
		var f_cyl := CylinderMesh.new()
		f_cyl.top_radius = 2.35
		f_cyl.bottom_radius = 2.35
		f_cyl.height = 0.2
		f_water.mesh = f_cyl
		f_water.position = Vector3(fx, 0.72, -4)
		f_water.material_override = WaterMaterial.river_material()
		add_child(f_water)
		Util.cyl(self, Vector3(fx, 1.45, -4), 0.36, 1.8, gold, false, 0.1, 0.5, PbrLibrary.burnished_gold(0.22))

	_spawn_prop("res://assets/environments/props/ancient_gate_torana.glb", Vector3(0.0, 0.0, 65.0), 0.0, 1.15, true)

	# 4. Detailed Market Stalls + Wooden frames, Woven Awnings, Amphorae & Royal Chariot
	for side in [-1, 1]:
		for i in 3:
			var p := Vector3(side * 22.5, 0.0, 14.0 - i * 11.5)
			var yaw := -PI * 0.5 if side < 0 else PI * 0.5
			_spawn_prop("res://assets/environments/architecture/market_stall.glb", p, yaw, 1.05, true)
			_spawn_prop("res://assets/environments/lobby_props/brass_vase_01/brass_vase_01_1k.gltf", p + Vector3(-side * 2.2, 0.0, 1.4), yaw, 1.35)

	# Royal Chariot near the South Gate
	Util.box(self, Vector3(-11, 1.1, 24), Vector3(2.4, 1.2, 3.6), gold, true, 0.1, PbrLibrary.burnished_gold(0.22))
	Util.box(self, Vector3(-11, 2.5, 24), Vector3(2.2, 0.2, 3.2), Color(0.68, 0.14, 0.14), false, 0.0, PbrLibrary.textile("chariot", Color(0.68, 0.14, 0.14)))
	for wx in [-12.4, -9.6]:
		Util.cyl(self, Vector3(wx, 0.7, 24), 0.7, 0.25, Color(0.45, 0.28, 0.12), true, 0.0, 1.0, PbrLibrary.teak_wood())

	# Brass Diya Lanterns atop Bronze Posts (Poly Haven Brass Lantern GLTF + Warm Filament)
	for i in 9:
		for side in [-1, 1]:
			var p := Vector3(side * 6.0, 0, 30 - i * 6)
			Util.cyl(self, p + Vector3(0, 1.35, 0), 0.11, 2.7, Color(0.24, 0.18, 0.12), true, 0.0, 1.0, PbrLibrary.antique_bronze())
			_spawn_prop("res://assets/environments/lobby_props/brass_diya_lantern/brass_diya_lantern_1k.gltf", p + Vector3(0, 2.72, 0), float(i), 0.72)
			if i % 3 == 0:
				var pl := OmniLight3D.new()
				pl.position = p + Vector3(0, 3.05, 0)
				pl.light_color = Color(1.0, 0.72, 0.38)
				pl.light_energy = 1.45
				pl.omni_range = 10.5
				add_child(pl)

	# Temple Mandapas flanking Royal Avenue
	for pav in [Vector3(32, 0, 8), Vector3(-34, 0, 8)]:
		_spawn_prop("res://assets/environments/props/temple_mandapa.glb", pav, 0.0, 1.0, true)
	WorldStreamer.add_box_occluder(self, Vector3(0, 6, -45), Vector3(40, 14, 22))

	# 5. Multi-Layer Palace Gardens & Outskirts Flora (Botanical Leaf-Card Trees + Grass Undergrowth + Coastal Bamboo)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var banyans: Array[Transform3D] = []
	var ashokas: Array[Transform3D] = []
	var sals: Array[Transform3D] = []
	var bamboos: Array[Transform3D] = []
	var grasses: Array[Transform3D] = []
	for i in 78:
		var x := rng.randf_range(-86.0, 86.0)
		var z := rng.randf_range(-56.0, 74.0)
		if (absf(x) < 18.0 and z > -56.0) or (absf(x) > 15.0 and absf(x) < 28.0 and absf(z - 2.0) < 18.0):
			continue
		var ty := _ayodhya_terrain_height(x, z)
		var tf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.88, 1.38)), Vector3(x, ty - 0.14, z))
		if i % 3 == 0:
			banyans.append(tf)
		elif i % 3 == 1:
			ashokas.append(tf)
		else:
			sals.append(tf)
	for i in 22:
		var rx := rng.randf_range(-78.0, 78.0)
		if absf(rx) < 32.0:
			continue
		var rz := rng.randf_range(-63.5, -58.0)
		var ry := _ayodhya_terrain_height(rx, rz)
		bamboos.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.2)), Vector3(rx, ry - 0.1, rz)))
	for i in 190:
		var gx := rng.randf_range(-80.0, 80.0)
		var gz := rng.randf_range(-58.0, 68.0)
		if absf(gx) < 12.0:
			continue
		var gy := _ayodhya_terrain_height(gx, gz)
		grasses.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.9, 1.65)), Vector3(gx, gy - 0.05, gz)))

	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/banyan_tree_v2.glb", banyans, 145.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/ashoka_tree_v2.glb", ashokas, 145.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/sal_tree.glb", sals, 145.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/bamboo_clump.glb", bamboos, 125.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/grass_undergrowth.glb", grasses, 50.0, false)

	# Royal Stables Mounts (War Horse & Ceremonial Tusker) + Palace Garden Wildlife
	register_mount(MountActor.spawn_mount(self, Vector3(-20, 0, 26), MountActor.Kind.HORSE, 0.45))
	register_mount(MountActor.spawn_mount(self, Vector3(22, 0, 26), MountActor.Kind.ELEPHANT, -0.45))
	WildlifeActor.spawn_wildlife(self, Vector3(-24, 0, -8), "peacock", 5)
	WildlifeActor.spawn_wildlife(self, Vector3(24, 0, -12), "deer", 9)

	# 6. Sarayu River + Carved Stone Ghats & Moored Pilgrim River Boats along North Shore
	var sarayu := MeshInstance3D.new()
	var spm := PlaneMesh.new()
	spm.size = Vector2(240, 28)
	spm.subdivide_width = 40
	spm.subdivide_depth = 8
	sarayu.mesh = spm
	sarayu.material_override = WaterMaterial.river_material()
	sarayu.position = Vector3(0.0, -0.45, -76.0)
	add_child(sarayu)
	_spawn_prop("res://assets/environments/architecture/sarayu_ghat.glb", Vector3(-16.0, 0.2, -63.0), PI, 1.0, true)
	_spawn_prop("res://assets/environments/architecture/sarayu_ghat.glb", Vector3(16.0, 0.2, -63.0), PI, 1.0, true)
	_spawn_prop("res://assets/environments/architecture/river_boat.glb", Vector3(-11.0, -0.42, -71.0), 0.35, 1.15)
	_spawn_prop("res://assets/environments/architecture/river_boat.glb", Vector3(14.5, -0.42, -72.0), -0.42, 1.15)
	_spawn_prop("res://assets/environments/rocks/granite_cliff_formation.glb", Vector3(-68.0, -0.8, -74.0), 0.4, 1.4)
	_spawn_prop("res://assets/environments/rocks/granite_cliff_formation.glb", Vector3(68.0, -0.8, -74.0), -0.7, 1.4)

	# Genuine Rigged 3D Characters
	npcs["vasishtha"] = NpcCharacter.spawn(self, Vector3(-7, 0, 6), "res://assets/characters/sage.glb", "Sage Vasishtha", 0.5)
	npcs["lakshmana"] = NpcCharacter.spawn(self, Vector3(7, 0, 6), "res://assets/characters/lakshmana.glb", "Lakshmana", -0.5)
	npcs["dasharatha"] = NpcCharacter.spawn(self, Vector3(0, 0, -18), "res://assets/characters/king.glb", "King Dasharatha", 0.0)
	npcs["sita"] = NpcCharacter.spawn(self, Vector3(-12, 0, -14), "res://assets/characters/sita.glb", "Sita", 0.4)
	npcs["kaikeyi"] = NpcCharacter.spawn(self, Vector3(10, 0, -20), "res://assets/characters/sita.glb", "Queen Kaikeyi", -0.4)
	npcs["citizen"] = NpcCharacter.spawn(self, Vector3(-14, 0, 20), "res://assets/characters/citizen.glb", "Citizen", 0.9)
	NpcCharacter.spawn(self, Vector3(14, 0, 18), "res://assets/characters/citizen.glb", "", -0.8)
	NpcCharacter.spawn(self, Vector3(-6, 0, -26), "res://assets/characters/king.glb", "Royal Guard", 0.0, 0.96)
	NpcCharacter.spawn(self, Vector3(6, 0, -26), "res://assets/characters/king.glb", "Royal Guard", 0.0, 0.96)

	# Portal (hidden until the dilemma is decided)
	portal = Util.cyl(self, Vector3(30, 2, -10), 2.2, 4.0, Color(0.3, 1.0, 0.7), false, 2.5)
	portal.visible = false


func _dilemma() -> void:
	if awaiting or portal.visible:
		return
	awaiting = true
	hud.toast("Dasharatha is bound by his promise to Kaikeyi: Rama must leave for 14 years.\n[1] Honour your father's word     [2] Refuse and keep the throne", 60.0)


func _unhandled_input(event: InputEvent) -> void:
	if awaiting and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			_decide(true)
			return
		elif event.keycode == KEY_2:
			_decide(false)
			return
	super._unhandled_input(event)


func _decide(honour: bool) -> void:
	awaiting = false
	var audio := get_node_or_null("/root/Audio")
	if honour:
		Game.add_dharma(2)
		if audio != null:
			audio.play_sfx("dharma")
		hud.toast("Rama honours his father's word. Dharma +2", 5.0)
	else:
		Game.add_dharma(-1)
		hud.toast("Rama's path still leads to the forest, but the choice weighs on him. Dharma -1", 6.0)
	objective = "Walk the glowing path or Southern Gate to Vanavas Forest"
	portal.visible = true
	add_thing(Vector3(30, 0, -10), "Take the path to Vanavas Forest (Exile Timeline)", func():
		if streamer != null:
			streamer.traverse_to_region("Vanavas", "from_north", player, hud)
		else:
			Game.go("Vanavas")
	)
	CampaignManager.complete_mission("m_ayodhya_blessing", Game.selected_character, hud)
	Game.complete_level("Ayodhya")
	SaveManager.save_game({"map_name": "Ayodhya", "dharma": Game.dharma, "player_hp": player.hp, "completed_quests": ["ayodhya_dilemma"], "selected_character": Game.selected_character})
