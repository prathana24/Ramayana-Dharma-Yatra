extends MapBase

## Region B: Vanavas / Dandakaranya Forest, Chitrakoot, Panchavati & Jatayu Ridge
## Features sculpted heightfield terrain, MultiMesh lush ancient forest, Godavari river & cliff waterfall,
## Wildlife herds, War Horse & Elephant mounts, Multi-State Rakshasa outposts,
## Full Sita Abduction Story Sequence with Pushpaka Vimana, and Playable Jatayu Aerial Battle!

var enemies: Array[EnemyActor] = []
var projectiles: Array = [] # {node, vel, ttl, dmg, from_player}
var npcs: Dictionary = {}
var cinematics: CinematicDirector

var vimana_node: Node3D
var golden_deer_actor: WildlifeActor
var sita_abducted := false
var aerial_battle_active := false
var aerial_complete := false
var vimana_hp := 240.0
var vimana_max_hp := 240.0
var _vimana_t := 0.0
var _vimana_bolt_cd := 1.8
var _hit_cd := 0.0
var _waterfall_spray: CPUParticles3D
var _abduction_trigger := {}


static func terrain_height(x: float, z: float) -> float:
	# Valley floor near central Panchavati & river; rising hills west/north & Jatayu Crag east (+X)
	var central_flat := smoothstep(14.0, 52.0, Vector2(x, z - 4.0).length())
	var waves := (sin(x * 0.045) * cos(z * 0.042) * 3.8 + sin(x * 0.09 + z * 0.07) * 1.4) * central_flat
	var east_crag := clampf((x - 52.0) * 0.34, 0.0, 14.0)
	var river_bed := -1.8 * exp(-pow((z + 18.0 - sin(x * 0.03) * 10.0) / 7.5, 2.0))
	return maxf(-2.2, waves + east_crag + river_bed)


func _ready() -> void:
	map_title = "VANAVAS"
	objective = "Explore Chitrakoot & Panchavati, inspect the Golden Deer, or defend the skies"
	fall_y = -12.0
	Util.environment(self, Color(0.16, 0.44, 0.72), Color(0.76, 0.86, 0.74), 0.68, Color(1.0, 0.95, 0.84), 0.0018)

	_build_environment()
	_build_story_and_camps()

	# Spawn entry depends cleanly on north/south/sky traversal tag!
	var sp := Vector3(0.0, terrain_height(0.0, 22.0) + 1.2, 22.0)
	if CampaignManager.pending_entry_tag == "from_north":
		sp = Vector3(0.0, terrain_height(0.0, -96.0) + 1.2, -96.0)
	elif CampaignManager.pending_entry_tag == "from_south":
		sp = Vector3(0.0, terrain_height(0.0, 102.0) + 1.2, 102.0)
	CampaignManager.pending_entry_tag = ""

	setup(sp)
	player.attacked.connect(_on_player_attacked)
	player.special_attacked.connect(_on_player_special)

	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.start_music("vanavas")

	cinematics = CinematicDirector.new()
	add_child(cinematics)
	CampaignManager.discover_region("vanavas", hud)
	SaveManager.save_game({"map_name": "Vanavas", "dharma": Game.dharma, "player_hp": player.hp, "entry_tag": "from_north", "selected_character": Game.selected_character})

	# Hero-specific initial staging (Ravana & Jatayu jump right into sky conflict readiness!)
	if Game.selected_character in ["jatayu", "ravana"]:
		objective = "Approach Panchavati Golden Clearing or launch Pushpaka Vimana confrontation [E]"
		cinematics.finished.connect(func(): hud.toast("Approach Golden Deer or Panchavati Hearth [E] to trigger Pushpaka Vimana!", 5.0), CONNECT_ONE_SHOT)
	else:
		cinematics.finished.connect(func(): hud.toast("Press [M] for Atlas, [E] to Mount War Horse/Elephant or speak with Sita & Sages.", 5.0), CONNECT_ONE_SHOT)

	cinematics.play_sequence(player, [
		{"from": Vector3(-28, 16, 36), "to": Vector3(6, 10, 18), "look": Vector3(0, 3, -8), "duration": 3.2, "text": "Dandakaranya Forest — Beneath the five sacred banyans of Panchavati flows the pure Godavari."},
	])


func _build_environment() -> void:
	# 1. High-Resolution Heightfield Terrain Mesh + Triplanar Biome Splatting + Concave Collision
	var size_m := 270.0
	var subdiv := 64
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := size_m / float(subdiv)
	var half := size_m * 0.5
	var verts_grid: Array = []
	for iz in range(subdiv + 1):
		var row: Array[Vector3] = []
		var vz := -half + float(iz) * step
		for ix in range(subdiv + 1):
			var vx := -half + float(ix) * step
			row.append(Vector3(vx, terrain_height(vx, vz), vz))
		verts_grid.append(row)

	var tris_for_col := PackedVector3Array()
	for iz in range(subdiv):
		for ix in range(subdiv):
			var p00: Vector3 = verts_grid[iz][ix]
			var p10: Vector3 = verts_grid[iz][ix + 1]
			var p01: Vector3 = verts_grid[iz + 1][ix]
			var p11: Vector3 = verts_grid[iz + 1][ix + 1]
			var uv00 := Vector2(float(ix), float(iz)) * 0.25
			var uv10 := Vector2(float(ix + 1), float(iz)) * 0.25
			var uv01 := Vector2(float(ix), float(iz + 1)) * 0.25
			var uv11 := Vector2(float(ix + 1), float(iz + 1)) * 0.25

			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv10); st.add_vertex(p10)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv00); st.add_vertex(p00)
			st.set_uv(uv11); st.add_vertex(p11)
			st.set_uv(uv01); st.add_vertex(p01)
			tris_for_col.append_array([p00, p10, p11, p00, p11, p01])

	st.generate_normals()
	var terrain_mesh := st.commit()
	var t_mi := MeshInstance3D.new()
	t_mi.mesh = terrain_mesh
	t_mi.material_override = TerrainMaterial.build_region_terrain("forest", -0.55, 4.2)
	add_child(t_mi)

	var t_body := StaticBody3D.new()
	var t_shape := ConcavePolygonShape3D.new()
	t_shape.set_faces(tris_for_col)
	var t_cs := CollisionShape3D.new()
	t_cs.shape = t_shape
	t_body.add_child(t_cs)
	add_child(t_body)

	# 2. Winding Godavari River Shader Ribbon + Carved Bridge + Gorge Cliffs & Waterfall
	var river := MeshInstance3D.new()
	var r_plane := PlaneMesh.new()
	r_plane.size = Vector2(270, 32)
	r_plane.subdivide_width = 48
	r_plane.subdivide_depth = 12
	river.mesh = r_plane
	river.material_override = WaterMaterial.river_material()
	river.position = Vector3(0.0, -0.55, -18.0)
	add_child(river)

	# Carved Sandstone Bridge Crossing over Godavari toward Chitrakoot North Road
	Util.box(self, Vector3(0.0, -0.1, -18.0), Vector3(8.5, 0.75, 22.0), Color(0.75, 0.65, 0.50), true, 0.0, PbrLibrary.carved_sandstone())
	for bx in [-4.0, 4.0]:
		Util.box(self, Vector3(bx, 0.55, -18.0), Vector3(0.5, 0.75, 22.0), Color(0.78, 0.66, 0.48), true, 0.0, PbrLibrary.sandstone())
		for bpz in [-27.0, -18.0, -9.0]:
			Util.cyl(self, Vector3(bx, 1.15, bpz), 0.36, 1.35, Color(0.84, 0.72, 0.54), true, 0.0, 0.85, PbrLibrary.carved_sandstone())

	# Granite Crags framing East Waterfall Gorge & cascading shader waterfall
	var wf_x := 74.0
	var wf_z := -20.0
	_spawn_prop("res://assets/environments/rocks/granite_cliff_formation.glb", Vector3(wf_x + 4.0, terrain_height(wf_x + 4.0, wf_z - 9.5) - 2.0, wf_z - 9.5), 0.5, 1.55)
	_spawn_prop("res://assets/environments/rocks/granite_cliff_formation.glb", Vector3(wf_x + 4.0, terrain_height(wf_x + 4.0, wf_z + 9.5) - 2.0, wf_z + 9.5), -0.8, 1.65)
	_spawn_prop("res://assets/environments/rocks/granite_cliff_formation.glb", Vector3(wf_x + 6.5, terrain_height(wf_x + 6.5, wf_z) - 1.5, wf_z), 1.4, 1.45)

	var base_pool_y := terrain_height(wf_x - 6.2, wf_z)
	var wf := MeshInstance3D.new()
	var wpm := QuadMesh.new()
	wpm.size = Vector2(10.5, 14.5)
	wpm.subdivide_width = 8
	wpm.subdivide_depth = 16
	wf.mesh = wpm
	wf.position = Vector3(wf_x - 2.6, base_pool_y + 6.2, wf_z)
	wf.rotation_degrees = Vector3(-10, -90, 0)
	wf.material_override = WaterMaterial.waterfall_material()
	add_child(wf)

	# Foamy Plunge Basin under East Cliff Waterfall aligned to canyon floor height
	var plunge := MeshInstance3D.new()
	var plm := CylinderMesh.new()
	plm.top_radius = 6.4
	plm.bottom_radius = 6.4
	plm.height = 0.24
	plunge.mesh = plm
	plunge.position = Vector3(wf_x - 6.2, base_pool_y + 0.14, wf_z)
	plunge.material_override = WaterMaterial.river_material()
	add_child(plunge)

	_waterfall_spray = CPUParticles3D.new()
	_waterfall_spray.amount = 44
	_waterfall_spray.lifetime = 1.7
	_waterfall_spray.position = Vector3(wf_x - 4.2, 0.3, wf_z)
	_waterfall_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_waterfall_spray.emission_box_extents = Vector3(3.0, 0.8, 5.0)
	_waterfall_spray.initial_velocity_min = 1.4
	_waterfall_spray.initial_velocity_max = 3.0
	_waterfall_spray.scale_amount_min = 0.35
	_waterfall_spray.scale_amount_max = 0.85
	var spray_mat := StandardMaterial3D.new()
	spray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spray_mat.albedo_color = Color(0.88, 0.96, 1.0, 0.36)
	spray_mat.roughness = 0.9
	var spm := SphereMesh.new()
	spm.radius = 0.5
	spm.material = spray_mat
	_waterfall_spray.mesh = spm
	add_child(_waterfall_spray)

	# 3. Authentic Architectural Landmarks & Panchavati Sacred Hearth
	_spawn_prop("res://assets/environments/props/ashram_hermitage.glb", Vector3(-6.0, terrain_height(-6.0, 4.0) - 0.1, 4.0), 0.35, 1.15) # Panchavati Ashram
	_spawn_prop("res://assets/environments/props/ashram_hermitage.glb", Vector3(-34.0, terrain_height(-34.0, -76.0) - 0.1, -76.0), -0.4, 1.0) # Chitrakoot Sage Hermitage
	_spawn_prop("res://assets/environments/props/temple_mandapa.glb", Vector3(36.0, terrain_height(36.0, -72.0) - 0.1, -72.0), 0.2, 0.95) # Forest Sun Temple
	_spawn_prop("res://assets/environments/props/ancient_gate_torana.glb", Vector3(0.0, terrain_height(0.0, -112.0) - 0.1, -112.0), 0.0, 1.0)

	# Panchavati Sacred Campfire Hearth (Crossed Teak Logs + Glowing Coals + River Stones)
	var h_pos := Vector3(-1.5, terrain_height(-1.5, 10.5), 10.5)
	Util.cyl(self, h_pos + Vector3(0, 0.08, 0), 0.78, 0.16, Color(0.32, 0.28, 0.25), true, 0.0, 1.0, PbrLibrary.volcanic_stone())
	for li in 3:
		var log_n := Util.cyl(self, h_pos + Vector3(0, 0.18, 0), 0.09, 1.05, Color(0.32, 0.20, 0.10), false, 0.0, 1.0, PbrLibrary.teak_wood())
		log_n.rotation = Vector3(0.45, float(li) * 1.05, 1.1)
	Util.cyl(self, h_pos + Vector3(0, 0.34, 0), 0.20, 0.34, Color(1.0, 0.48, 0.10), false, 2.6, 0.0)
	var hearth_pl := OmniLight3D.new()
	hearth_pl.position = h_pos + Vector3(0, 1.0, 0)
	hearth_pl.light_color = Color(1.0, 0.65, 0.28)
	hearth_pl.light_energy = 1.4
	hearth_pl.omni_range = 10.0
	add_child(hearth_pl)

	# Occlusion culling inside east hillside & large rock clusters for RTX 3050 GPU
	WorldStreamer.add_box_occluder(self, Vector3(88.0, 8.0, 0.0), Vector3(30.0, 18.0, 160.0))

	# 4. Multi-Layer Botanical Forest Ecosystem (Canopy + Midstory + Bamboo + Grass Undergrowth + Granite Outcrops)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var banyans: Array[Transform3D] = []
	var sals: Array[Transform3D] = []
	var ashokas: Array[Transform3D] = []
	var bamboos: Array[Transform3D] = []
	var cliff_outcrops: Array[Transform3D] = []
	var boulders: Array[Transform3D] = []
	var shrubs: Array[Transform3D] = []
	var grasses: Array[Transform3D] = []

	for i in range(180):
		var tx := rng.randf_range(-122.0, 114.0)
		var tz := rng.randf_range(-120.0, 118.0)
		var r_wave_z := -18.0 + sin(tx * 0.03) * 10.0
		# Preserve sightlines along central North-South road, Panchavati hearth clearing & Godavari bridge
		if absf(tx) < 10.0 or (absf(tx) < 25.0 and absf(tz - 6.0) < 20.0) or absf(tz - r_wave_z) < 9.0:
			continue
		var ty := terrain_height(tx, tz)
		if ty < -0.35:
			continue
		var sc := rng.randf_range(0.85, 1.48)
		var tf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * sc), Vector3(tx, ty - 0.18, tz))
		if i % 3 == 0:
			banyans.append(tf)
		elif i % 3 == 1:
			sals.append(tf)
		else:
			ashokas.append(tf)

	# Riverbank Bamboo Thickets & Shoreline Boulders framing Godavari River (keep east waterfall vista clear!)
	for i in range(64):
		var rx := rng.randf_range(-118.0, 108.0)
		if absf(rx) < 8.0 or (rx > 40.0 and rx < 72.0):
			continue
		var bank_sign := -1.0 if i % 2 == 0 else 1.0
		var r_mid_z := -18.0 + sin(rx * 0.03) * 10.0
		var rz := r_mid_z + bank_sign * rng.randf_range(7.8, 14.0)
		var ry := terrain_height(rx, rz)
		if ry < -0.35:
			continue
		var sc := rng.randf_range(0.75, 1.25)
		var rtf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * sc), Vector3(rx, ry - 0.12, rz))
		if i % 3 == 0:
			boulders.append(rtf)
		else:
			bamboos.append(rtf)

	# Hilltop Granite Cliffs + Scattered Mossy Boulders + Woodland Shrubs
	for i in range(88):
		var rx := rng.randf_range(-115.0, 112.0)
		var rz := rng.randf_range(-115.0, 115.0)
		if absf(rx) < 9.5 or (absf(rx) < 22.0 and absf(rz - 6.0) < 18.0):
			continue
		var ry := terrain_height(rx, rz)
		if ry < -0.25:
			continue
		var rb := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.70, 1.65))
		if i % 7 == 0 and (rx > 48.0 or ry > 2.4):
			cliff_outcrops.append(Transform3D(rb, Vector3(rx, ry - 1.2, rz)))
		elif i % 2 == 0:
			boulders.append(Transform3D(rb, Vector3(rx, ry - 0.15, rz)))
		else:
			shrubs.append(Transform3D(rb, Vector3(rx, ry - 0.08, rz)))

	# Dense Ground Undergrowth & Ferns around clearings & forest floor (visibility-culled at 54m)
	for i in range(340):
		var gx := rng.randf_range(-110.0, 108.0)
		var gz := rng.randf_range(-110.0, 110.0)
		if absf(gx) < 5.2 or absf(gz + 18.0 - sin(gx * 0.03) * 10.0) < 7.5:
			continue
		if absf(gx) < 14.0 and absf(gz - 8.0) < 12.0:
			continue
		var gy := terrain_height(gx, gz)
		if gy < -0.20:
			continue
		var gb := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.95, 1.85))
		grasses.append(Transform3D(gb, Vector3(gx, gy - 0.06, gz)))

	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/banyan_tree_v2.glb", banyans, 155.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/sal_tree.glb", sals, 155.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/ashoka_tree_v2.glb", ashokas, 145.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/bamboo_clump.glb", bamboos, 120.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/rocks/granite_cliff_formation.glb", cliff_outcrops, 175.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/rocks/boulder_realistic.glb", boulders, 125.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/lobby_props_opt/shrub_02.glb", shrubs, 85.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/grass_undergrowth.glb", grasses, 54.0, false)

	# 5. Border Portals (North -> Ayodhya, South -> Ram Setu)
	add_border_gate(Vector3(0.0, terrain_height(0.0, -110.0), -110.0), "Travel North to Ayodhya", "Ayodhya", "from_south", 0.0)
	add_border_gate(Vector3(0.0, terrain_height(0.0, 114.0), 114.0), "Travel South to Ram Setu Coast", "Ram Setu", "from_north", 0.0)


func _spawn_prop(path: String, pos: Vector3, yaw: float, sc: float) -> Node3D:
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
	return inst


func _build_story_and_camps() -> void:
	# 1. Story NPCs at Panchavati & Chitrakoot
	var sita_p := Vector3(-3.0, terrain_height(-3.0, 6.0), 6.0)
	var sage_p := Vector3(-31.0, terrain_height(-31.0, -72.0), -72.0)
	npcs["sita"] = NpcCharacter.spawn(self, sita_p, "res://assets/characters/sita.glb", "Mata Sita", 0.25)
	npcs["sage"] = NpcCharacter.spawn(self, sage_p, "res://assets/characters/sage.glb", "Sage Agastya", 0.5)

	add_thing(sita_p, "Speak with Mata Sita", func():
		if not sita_abducted:
			_trigger_sita_abduction_sequence()
		else:
			hud.toast("Jatayu fights to defend the skies!", 3.5)
	)
	add_thing(sage_p, "Speak with Sage Agastya", func():
		npcs["sage"].set_talking(true)
		hud.open_chat("vasishtha", "Sage Agastya")
	)

	# 2. Golden Deer (Maricha) + Wildlife Herds + Mounts (Horse + Elephant)
	var deer_p := Vector3(16.0, terrain_height(16.0, 14.0), 14.0)
	golden_deer_actor = WildlifeActor.spawn_wildlife(self, deer_p, "golden_deer", 11)
	_abduction_trigger = add_thing(deer_p, "Inspect Golden Deer (Sita Abduction Arc)", _trigger_sita_abduction_sequence)

	var wild_spots := [
		Vector3(-24.0, 0.0, -46.0), Vector3(22.0, 0.0, -44.0), Vector3(-34.0, 0.0, 22.0),
		Vector3(32.0, 0.0, 24.0), Vector3(-16.0, 0.0, 38.0), Vector3(24.0, 0.0, 48.0),
	]
	for i in range(wild_spots.size()):
		var wp: Vector3 = wild_spots[i]
		wp.y = terrain_height(wp.x, wp.z)
		WildlifeActor.spawn_wildlife(self, wp, "deer" if i % 2 == 0 else "peacock", 30 + i)

	var horse_p := Vector3(-16.0, terrain_height(-16.0, -82.0), -82.0)
	register_mount(MountActor.spawn_mount(self, horse_p, MountActor.Kind.HORSE, 0.4))
	var ele_p := Vector3(18.0, terrain_height(18.0, 72.0), 72.0)
	register_mount(MountActor.spawn_mount(self, ele_p, MountActor.Kind.ELEPHANT, -0.5))

	# 3. Exploreables: Treasure Chests & Stone Inscriptions
	add_treasure_chest(Vector3(36.0, terrain_height(36.0, -68.0), -68.0), "Chitrakoot Shrine Vault", "emerald_panchavati_dhoti", 160)
	add_treasure_chest(Vector3(72.0, terrain_height(72.0, -4.0), -4.0), "Jatayu Ridge Wing Relic", "vayu_feather_charm", 220)
	add_inscription(Vector3(-8.0, terrain_height(-8.0, -28.0), -28.0), "Godavari Stone Marker", "Rama, Sita and Lakshmana built their leaf-cottage beside these five sacred banyans.")

	# 4. Rakshasa Dandakaranya Outpost (SW forest clearing) with Timber Barricades & Multi-State AI!
	var camp_c := Vector3(-46.0, 0.0, 56.0)
	for ci in range(6):
		var cang := TAU * float(ci) / 6.0
		var bp := camp_c + Vector3(cos(cang) * 11.5, 0.0, sin(cang) * 11.5)
		bp.y = terrain_height(bp.x, bp.z) - 0.08
		_spawn_prop("res://assets/environments/architecture/camp_barricade.glb", bp, -cang + PI * 0.5, 1.15)
	for spec in [
		[Vector3(-42, 0, 52), "rakshasa", "Khara's Scout"],
		[Vector3(-52, 0, 62), "archer", "Maricha Lookout"],
		[Vector3(-48, 0, 48), "giant", "Dushana Guard"],
	]:
		var ep: Vector3 = spec[0]
		ep.y = terrain_height(ep.x, ep.z)
		var ea := EnemyActor.spawn_enemy(self, ep, spec[1], spec[2], false, enemies.size() + 1)
		ea.hit_player.connect(func(d): player.take_damage(d))
		ea.fire_projectile.connect(_spawn_enemy_proj)
		ea.defeated.connect(_on_enemy_defeated)
		enemies.append(ea)


func _trigger_sita_abduction_sequence() -> void:
	if sita_abducted or aerial_battle_active:
		return
	sita_abducted = true
	if things.has(_abduction_trigger):
		things.erase(_abduction_trigger)

	# 1. Spawn Pushpaka Vimana above Panchavati with Ravana & Sita seated on deck!
	vimana_node = Node3D.new()
	vimana_node.position = Vector3(0.0, 14.0, 6.0)
	add_child(vimana_node)
	var v_ps := load("res://assets/vehicles/pushpaka_vimana.glb") as PackedScene
	if v_ps != null:
		var vm := v_ps.instantiate() as Node3D
		vm.scale = Vector3.ONE * 1.45
		vimana_node.add_child(vm)
	NpcCharacter.spawn(vimana_node, Vector3(0.0, 1.35, -0.4), "res://assets/characters/ravana.glb", "RAVANA", PI, 1.05)
	NpcCharacter.spawn(vimana_node, Vector3(-0.9, 1.35, 0.6), "res://assets/characters/sita.glb", "Sita", PI, 0.95)

	if npcs.has("sita") and is_instance_valid(npcs["sita"]):
		npcs["sita"].visible = false

	spawn_vfx_burst(vimana_node.global_position, Color(1.0, 0.65, 0.2), 7.5)
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.start_music("aerial")

	await cinematics.play_sequence(player, [
		{"from": Vector3(-14, 7, 18), "to": Vector3(-6, 12, 16), "look": Vector3(0, 13, 6), "duration": 3.4, "text": "Ravana casts aside his disguise! The Pushpaka Vimana rises above Panchavati with Mata Sita!"},
		{"from": Vector3(36, 18, 22), "to": Vector3(54, 24, -10), "look": Vector3(0, 18, 6), "duration": 3.2, "text": "From Dandakaranya's high crags, ancient Jatayu spreads his golden wings to intercept the flying chariot!"},
	])

	# 2. Begin Playable Aerial Interception against Pushpaka Vimana!
	aerial_battle_active = true
	vimana_hp = vimana_max_hp
	objective = "Intercept & Strike Ravana's Pushpaka Vimana! (Space = Climb, Shift = Glide Boost, F/LMB or V = Strike)"
	hud.set_boss_health(vimana_hp, vimana_max_hp, "PUSHPAKA VIMANA (RAVANA ESCORT)")
	# Grant flight wings/astra flight uplift cleanly if playing Jatayu or high leap chase!
	if player.can_fly:
		player.flying = true
		player.position = Vector3(28.0, 19.0, 12.0)
	hud.toast("Intercept Ravana's Pushpaka Vimana above the canopy! Press F/LMB or V within range!", 6.0)


func _on_player_attacked() -> void:
	var dmg := player.get_attack_damage(20.0)
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_sfx("bow" if player.aiming else "sword")
	if player.aiming:
		_spawn_player_proj(dmg, player.get_astra_color())

	spawn_vfx_burst(player.global_position + Vector3(0, 1.1, 0), player.get_astra_color(), 3.6)

	for e in enemies:
		if is_instance_valid(e) and e.ai_state != EnemyActor.State.DEFEATED:
			if e.global_position.distance_to(player.global_position) < 5.2:
				e.apply_damage(dmg, e.global_position - player.global_position)

	if aerial_battle_active and vimana_node != null and vimana_node.global_position.distance_to(player.global_position) < 11.5:
		_damage_vimana(dmg * 1.4)


func _on_player_special(origin: Vector3, dir: Vector3, power: float, color: Color) -> void:
	spawn_vfx_burst(origin, color, 6.5)
	for ang in [-0.22, 0.0, 0.22]:
		var d := dir.rotated(Vector3.UP, ang)
		var arr := Util.cyl(self, origin + d * 1.0, 0.09, 1.4, color, false, 3.0)
		arr.look_at(arr.global_position + d, Vector3.UP)
		arr.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		projectiles.append({"node": arr, "vel": d * 36.0, "ttl": 2.0, "dmg": power * 0.85, "from_player": true})
	for e in enemies:
		if is_instance_valid(e) and e.global_position.distance_to(origin) < 8.5:
			e.apply_damage(power, e.global_position - origin)
	if aerial_battle_active and vimana_node != null and vimana_node.global_position.distance_to(origin) < 15.0:
		_damage_vimana(power * 1.2)


func _spawn_player_proj(dmg: float, col: Color) -> void:
	if player.cam == null:
		return
	var dir := -player.cam.global_transform.basis.z.normalized()
	var arr := Util.cyl(self, player.global_position + Vector3(0, 1.4, 0) + dir * 0.8, 0.06, 1.0, col, false, 2.5)
	arr.look_at(arr.global_position + dir, Vector3.UP)
	arr.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	projectiles.append({"node": arr, "vel": dir * 34.0, "ttl": 2.0, "dmg": dmg, "from_player": true})


func _spawn_enemy_proj(origin: Vector3, vel: Vector3, dmg: float, col: Color) -> void:
	var orb := Util.sphere(self, origin, 0.35, col, 2.8)
	projectiles.append({"node": orb, "vel": vel, "ttl": 3.5, "dmg": dmg, "from_player": false})


func _damage_vimana(amount: float) -> void:
	if not aerial_battle_active or aerial_complete:
		return
	vimana_hp = maxf(0.0, vimana_hp - amount)
	hud.set_boss_health(vimana_hp, vimana_max_hp, "PUSHPAKA VIMANA (RAVANA ESCORT)")
	var aud := get_node_or_null("/root/Audio")
	if aud != null:
		aud.play_sfx("hit")
	if vimana_hp <= 0.0:
		_finish_aerial_sequence()


func _finish_aerial_sequence() -> void:
	aerial_battle_active = false
	aerial_complete = true
	hud.set_boss_health(0.0, 0.0)
	if vimana_node != null:
		spawn_vfx_burst(vimana_node.global_position, Color(1.0, 0.78, 0.25), 9.0)
		var tw := create_tween()
		tw.tween_property(vimana_node, "position", Vector3(60.0, 48.0, 145.0), 4.2)

	CampaignManager.complete_mission("m_jatayu_skies", Game.selected_character, hud)
	CampaignManager.unlock_item_reward("chudamani_signet", hud)
	Game.complete_level("jatayu_flight")
	objective = "Pushpaka Vimana retreats South! Continue South across the Dandakaranya Pass toward Ram Setu"
	hud.toast("Chudamani Recovered! Ravana flees south toward Lanka — journey south to Kishkindha & Ram Setu!", 7.0)
	SaveManager.save_game({"map_name": "Vanavas", "dharma": Game.dharma, "player_hp": player.hp, "completed_quests": ["sita_abduction_aerial"], "selected_character": Game.selected_character})


func _on_enemy_defeated(ea: EnemyActor) -> void:
	Game.record_enemy_kill()
	spawn_vfx_burst(ea.global_position + Vector3(0, 1.0, 0), Color(0.95, 0.32, 0.22), 3.0)
	get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(ea):
			ea.queue_free()
	)
	if enemies.all(func(x): return not is_instance_valid(x) or x.ai_state == EnemyActor.State.DEFEATED):
		CampaignManager.complete_mission("m_lakshmana_watch", Game.selected_character, hud)


func tick(delta: float) -> void:
	# Update Multi-state Enemies
	for e in enemies:
		if is_instance_valid(e):
			e.update_ai(delta, player.global_position)

	# Update Pushpaka Vimana Flight Pattern & Defensive Maya Bolts
	if aerial_battle_active and vimana_node != null:
		_vimana_t += delta * 0.45
		var target_pos := Vector3(cos(_vimana_t) * 38.0, 21.0 + sin(_vimana_t * 2.0) * 3.5, sin(_vimana_t) * 34.0)
		var prev := vimana_node.position
		vimana_node.position = vimana_node.position.lerp(target_pos, minf(3.0 * delta, 1.0))
		var fwd := vimana_node.position - prev
		if fwd.length() > 0.02:
			vimana_node.rotation.y = lerp_angle(vimana_node.rotation.y, atan2(fwd.x, fwd.z), 4.0 * delta)
		_vimana_bolt_cd -= delta
		if _vimana_bolt_cd <= 0.0:
			_vimana_bolt_cd = 2.6
			var shoot_v := (player.global_position + Vector3(0, 1.0, 0) - vimana_node.global_position).normalized() * 20.0
			_spawn_enemy_proj(vimana_node.global_position, shoot_v, 11.0, Color(1.0, 0.32, 0.14))

	# Projectiles update
	var rm_list: Array = []
	for p in projectiles:
		p.ttl -= delta
		p.node.position += p.vel * delta
		if p.ttl <= 0.0:
			rm_list.append(p)
			continue
		if p.from_player:
			var hit_p := false
			for e in enemies:
				if is_instance_valid(e) and e.ai_state != EnemyActor.State.DEFEATED:
					if p.node.position.distance_to(e.global_position + Vector3(0, 1.1, 0)) < 1.8:
						e.apply_damage(p.dmg, p.vel)
						rm_list.append(p)
						hit_p = true
						break
			if not hit_p and aerial_battle_active and vimana_node != null and p.node.position.distance_to(vimana_node.global_position) < 6.5:
				_damage_vimana(p.dmg)
				rm_list.append(p)
		else:
			if p.node.position.distance_to(player.global_position + Vector3(0, 1.0, 0)) < 1.8:
				player.take_damage(p.dmg)
				rm_list.append(p)
	for p in rm_list:
		if is_instance_valid(p.node):
			p.node.queue_free()
		projectiles.erase(p)


func extra_info() -> String:
	var mount_txt := " | Mounted: " + player.get_mount_kind().capitalize() if player != null and player.get_mount_kind() != "" else ""
	return "\nHP: %d/%d | Active Campaign: %s%s" % [int(player.hp), int(player.max_hp), str(CampaignManager.get_active_mission().get("title", "Exile")), mount_txt]
