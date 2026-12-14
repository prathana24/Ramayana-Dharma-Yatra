extends MapBase

var enemies: Array = []  # each: {node, hp, max, speed, dmg, reach, heads, is_boss, phase}
var projectiles: Array = []  # each: {node, vel, ttl, dmg, from_player}
var wave := 0
var wave_sizes := [4, 6, 8]
var between := 4.0
var boss_spawned := false
var hit_cd := 0.0
var boss_skill_cd := 3.5
var done := false
var rng := RandomNumberGenerator.new()
var npcs: Dictionary = {}
var cinematics: CinematicDirector


func _ready() -> void:
	map_title = "LANKA"
	objective = "Defeat the rakshasa host, then face Ravana"
	Util.environment(self, Color(0.16, 0.24, 0.44), Color(0.82, 0.56, 0.36), 0.65, Color(1.0, 0.88, 0.72), 0.0016)
	_build()
	var sp := Vector3(0, 1, 32)
	if CampaignManager.pending_entry_tag == "from_north":
		sp = Vector3(0, 1, 46)
	CampaignManager.pending_entry_tag = ""
	setup(sp)
	player.attacked.connect(_on_attacked)
	player.special_attacked.connect(_on_special_attack)
	player.died.connect(_lose)
	add_thing(Vector3(-8, 0, 28), "Speak with Vibhishana", func(): _talk("vibhishana", "Vibhishana"))
	add_extra_thing(Vector3(38, 0, 10), "Meet Mata Sita in Ashoka Vatika", func():
		_talk("sita", "Mata Sita")
		CampaignManager.complete_mission("m_hanuman_vatika", Game.selected_character, hud)
		CampaignManager.unlock_item_reward("indigo_kundala", hud)
	)
	add_border_gate(Vector3(0, 0, 56), "Cross Back Across Ram Setu", "Ram Setu", "from_south", 0.0)
	add_treasure_chest(Vector3(-40, 0, -28), "Trikuta Obsidian Treasury", "lanka_obsidian_regalia", 240)
	add_inscription(Vector3(16, 0, 34), "Citadel Rampart Tablet", "Eastern garden leads to Ashoka Vatika; central courtyard leads to Ravana's throne.")
	CampaignManager.discover_region("lanka", hud)

	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.start_music("lanka")

	cinematics = CinematicDirector.new()
	add_child(cinematics)
	SaveManager.save_game({"map_name": "Lanka", "dharma": Game.dharma, "player_hp": player.hp})

	hud.toast("Defend dharma! F/LMB = strike, RMB = aim bow, E near Vibhishana for counsel.", 6.0)
	cinematics.play_sequence(player, [
		{"from": Vector3(22, 16, 44), "to": Vector3(0, 11, 18), "look": Vector3(0, 4, -36), "duration": 3.5, "text": "Golden Lanka — Fortress of Ravana. Stand firm for Dharma."},
	])


func _talk(id: String, display: String) -> void:
	if npcs.has(id) and npcs[id] is NpcCharacter:
		npcs[id].set_talking(true)
	hud.open_chat(id, display)


func _lanka_terrain_height(x: float, z: float) -> float:
	# Level citadel & Ashoka Vatika battle plateau (|x| <= 50, |z| <= 50) at y=0.0,
	# stepping down rugged basalt island cliffs outside into the Indian Ocean.
	var r := maxf(absf(x), absf(z))
	if r <= 50.0:
		return 0.0
	var edge_t := clampf((r - 50.0) / 14.0, 0.0, 1.0)
	var cliff_wave := sin(x * 0.14 + z * 0.11) * 0.45
	return -3.2 * smoothstep(0.0, 1.0, edge_t) + cliff_wave * edge_t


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
	# 1. Surrounding Deep Indian Ocean with Animated Wave & Coastal Surf Shader
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(520, 520)
	pm.subdivide_width = 64
	pm.subdivide_depth = 64
	sea.mesh = pm
	var sea_mat := WaterMaterial.ocean_material()
	sea_mat.set_shader_parameter("shore_z", -999.0)
	sea.material_override = sea_mat
	sea.position.y = -2.0
	add_child(sea)

	# 2. Sculpted Trikuta Island Heightfield + Volcanic Basalt Splat Shader + Concave Collider
	var size_m := 142.0
	var subdiv := 44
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
			row.append(Vector3(vx, _lanka_terrain_height(vx, vz), vz))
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
	t_mi.material_override = TerrainMaterial.build_region_terrain("lanka", -2.0, 0.0)
	add_child(t_mi)
	var t_body := StaticBody3D.new()
	var t_shape := ConcavePolygonShape3D.new()
	t_shape.set_faces(col_faces)
	var t_cs := CollisionShape3D.new()
	t_cs.shape = t_shape
	t_body.add_child(t_cs)
	add_child(t_body)

	# Carved Basalt & Patterned Terracotta Arena Courtyard Plaza
	Util.box(self, Vector3(0, 0.02, 0), Vector3(44, 0.04, 44), Color(0.55, 0.44, 0.28), false, 0.0, PbrLibrary.carved_sandstone())
	Util.box(self, Vector3(0, 0.04, 0), Vector3(16, 0.03, 16), Color(0.86, 0.68, 0.52), false, 0.0, PbrLibrary.cobble_road())

	# 3. Authentic Sculpted Ravana Citadel Palace + Bastion Ramparts + Volcanic Cliff Ring
	_spawn_prop("res://assets/environments/architecture/lanka_citadel_palace.glb", Vector3(0.0, 0.0, -49.0), 0.0, 1.0, true)

	# Modular Basalt Bastion Fortress Walls around perimeter (open at South Ram Setu entrance x=0, z=+56)
	for wx in [-40.0, -24.0, 24.0, 40.0]:
		_spawn_prop("res://assets/environments/architecture/lanka_bastion_wall.glb", Vector3(wx, 0.0, 56.0), 0.0, 1.0, true)
	for wz in [-32.0, -16.0, 0.0, 16.0, 32.0, 48.0]:
		_spawn_prop("res://assets/environments/architecture/lanka_bastion_wall.glb", Vector3(-54.0, 0.0, wz), PI * 0.5, 1.0, true)
		_spawn_prop("res://assets/environments/architecture/lanka_bastion_wall.glb", Vector3(54.0, 0.0, wz), -PI * 0.5, 1.0, true)

	# Coastal Trikuta Granite Cliffs encircling island shoreline
	var cliffs: Array[Transform3D] = []
	for ci in range(20):
		var cang := TAU * float(ci) / 20.0
		if absf(sin(cang) - 1.0) < 0.08:
			continue
		var crad := 63.0 + float(ci % 3) * 2.5
		var cpos := Vector3(cos(cang) * crad, -2.2, sin(cang) * crad)
		cliffs.append(Transform3D(Basis(Vector3.UP, cang + 0.6) * Basis.from_scale(Vector3.ONE * (1.2 + float(ci % 3) * 0.25)), cpos))
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/rocks/granite_cliff_formation.glb", cliffs, 185.0, false)

	# Fire Braziers with Dark Iron Basins & Controlled Warm Flickering Firelight
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := Vector3(cos(a) * 22, 0, sin(a) * 22)
		Util.cyl(self, p + Vector3(0, 0.65, 0), 0.72, 1.3, Color(0.14, 0.11, 0.10), true, 0.0, 0.82, PbrLibrary.dark_iron())
		Util.sphere(self, p + Vector3(0, 1.48, 0), 0.26, Color(1.0, 0.52, 0.12), 2.4)
		if i % 2 == 0:
			var fl := OmniLight3D.new()
			fl.position = p + Vector3(0, 2.0, 0)
			fl.light_color = Color(1.0, 0.60, 0.22)
			fl.light_energy = 1.6
			fl.omni_range = 13.0
			add_child(fl)

	# Vibhishana & Mata Sita in Ashoka Vatika + Carved Citadel Gates & Sanctuary Pavilion
	npcs["vibhishana"] = NpcCharacter.spawn(self, Vector3(-8, 0, 28), "res://assets/characters/king.glb", "Vibhishana", 0.4)
	npcs["sita"] = NpcCharacter.spawn(self, Vector3(38, 0, 10), "res://assets/characters/sita.glb", "Mata Sita", -0.8)

	for gp in [[Vector3(0, 0, 56), 0.0], [Vector3(24, 0, 10), PI * 0.5], [Vector3(-24, 0, 10), -PI * 0.5]]:
		_spawn_prop("res://assets/environments/props/ancient_gate_torana.glb", gp[0], gp[1], 1.15, true)

	_spawn_prop("res://assets/environments/props/temple_mandapa.glb", Vector3(38, 0, 10), 0.0, 0.85, false)

	# Raised Obsidian/Bronze Vimana Landing Platform + Moored Pushpaka Vimana East of Citadel
	Util.cyl(self, Vector3(30, 1.1, -38), 6.2, 2.2, Color(0.24, 0.20, 0.22), true, 0.0, 0.95, PbrLibrary.dark_basalt())
	Util.cyl(self, Vector3(30, 2.25, -38), 5.6, 0.18, Color(0.75, 0.58, 0.24), false, 0.0, 1.0, PbrLibrary.antique_bronze())
	_spawn_prop("res://assets/vehicles/pushpaka_vimana.glb", Vector3(30, 2.45, -38), -0.45, 1.32, false)

	# Ashoka Vatika Lush Sanctuary Garden (Flowering Ashoka v2 Trees, Banyan, Bamboo, Pond & Grass Undergrowth)
	WorldStreamer.add_box_occluder(self, Vector3(0, 6, -49), Vector3(44, 12, 20))
	var pond := MeshInstance3D.new()
	var pmesh := CylinderMesh.new()
	pmesh.top_radius = 4.2
	pmesh.bottom_radius = 4.2
	pmesh.height = 0.22
	pond.mesh = pmesh
	pond.position = Vector3(33.5, 0.19, 22.0)
	pond.material_override = WaterMaterial.river_material()
	add_child(pond)
	Util.cyl(self, Vector3(33.5, 0.04, 22.0), 4.7, 0.22, Color(0.78, 0.68, 0.52), false, 0.0, 0.95, PbrLibrary.carved_sandstone())

	var ash_tfs: Array[Transform3D] = []
	var banyan_tfs: Array[Transform3D] = []
	var vatika_grass: Array[Transform3D] = []
	var vatika_bamboo: Array[Transform3D] = []
	for ai in 22:
		var ang := TAU * float(ai) / 22.0
		var rad := 8.5 + float(ai % 3) * 4.5
		var pos := Vector3(38.0 + cos(ang) * rad, -0.1, 10.0 + sin(ang) * rad)
		if pos.x > 49.0:
			continue
		var tf := Transform3D(Basis(Vector3.UP, ang) * Basis.from_scale(Vector3.ONE * (0.95 + float(ai % 3) * 0.14)), pos)
		if ai % 5 == 0:
			banyan_tfs.append(tf)
		elif ai % 4 == 0:
			vatika_bamboo.append(tf)
		else:
			ash_tfs.append(tf)
	var rng_l := RandomNumberGenerator.new()
	rng_l.seed = 909
	for gi in 85:
		var gx := rng_l.randf_range(24.0, 48.0)
		var gz := rng_l.randf_range(-6.0, 26.0)
		if Vector2(gx - 38.0, gz - 10.0).length() < 4.5 or Vector2(gx - 33.5, gz - 22.0).length() < 4.8:
			continue
		vatika_grass.append(Transform3D(Basis(Vector3.UP, rng_l.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng_l.randf_range(0.95, 1.55)), Vector3(gx, -0.05, gz)))

	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/ashoka_tree_v2.glb", ash_tfs, 145.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/banyan_tree_v2.glb", banyan_tfs, 145.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/bamboo_clump.glb", vatika_bamboo, 120.0, false)
	WorldStreamer.scatter_multimesh_props(self, "res://assets/environments/foliage/grass_undergrowth.glb", vatika_grass, 52.0, false)

	# Cavalry & War Elephant captured along outer courtyard
	register_mount(MountActor.spawn_mount(self, Vector3(-28, 0, 32), MountActor.Kind.HORSE, 0.6))
	register_mount(MountActor.spawn_mount(self, Vector3(28, 0, 34), MountActor.Kind.ELEPHANT, -0.6))
	WildlifeActor.spawn_wildlife(self, Vector3(36, 0, 22), "peacock", 17)


func _spawn(pos: Vector3, hp: float, speed: float, dmg: float, is_boss: bool, custom_kind: String = "", title_lbl: String = "") -> void:
	var heads: Array = []
	var kind := custom_kind if custom_kind != "" else ("ravana" if is_boss else ("archer" if enemies.size() % 3 == 1 else "rakshasa"))
	var ea := EnemyActor.spawn_enemy(self, pos, kind, title_lbl if title_lbl != "" else ("RAVANA" if is_boss else ""), is_boss, enemies.size() + 1)
	ea.max_hp = hp
	ea.hp = hp
	ea.move_speed = speed
	ea.attack_dmg = dmg
	ea.attack_reach = 3.2 if is_boss else (12.0 if kind == "archer" else 1.8)
	ea.hit_player.connect(func(d): player.take_damage(d))
	ea.fire_projectile.connect(func(origin: Vector3, vel: Vector3, pdmg: float, col: Color):
		var orb := Util.sphere(self, origin, 0.36, col, 2.8)
		projectiles.append({"node": orb, "vel": vel, "ttl": 3.0, "dmg": pdmg, "from_player": false})
	)
	enemies.append({
		"node": ea, "hp": hp, "max": hp, "speed": speed,
		"dmg": dmg, "reach": 3.2 if is_boss else 1.8, "heads": heads,
		"is_boss": is_boss, "phase": 1
	})


func _next_wave() -> void:
	if wave < 3:
		var base: int = wave_sizes[wave]
		var adj := 2 if player.hp > 70.0 else (-2 if player.hp < 35.0 else 0)
		var n := maxi(3, base + adj)
		wave += 1
		for i in n:
			var a := rng.randf() * TAU
			var is_commander := (wave == 3 and i == 0)
			var kind := "commander" if is_commander else ("archer" if i % 3 == 1 else "rakshasa")
			var lbl := "INDRAJIT (Commander)" if is_commander else ""
			var e_hp := 95.0 if is_commander else 30.0
			_spawn(Vector3(cos(a) * 30, 0, sin(a) * 30), e_hp, 3.4 + wave * 0.3, 12.0 if is_commander else 8.0, is_commander, kind, lbl)
		hud.toast("Wave %d: %d rakshasa warriors%s!" % [wave, n, " led by Commander Indrajit" if wave == 3 else ""], 4.0)
		var audio := get_node_or_null("/root/Audio")
		if audio != null:
			audio.start_music("combat")
		player.heal(25.0)
	elif not boss_spawned:
		boss_spawned = true
		var scdb := preload("res://scripts/systems/survival_combat_db.gd")
		var gm := get_node_or_null("/root/Game")
		var hid := str(gm.selected_character) if gm != null else "rama"
		var fil := scdb.hero_spawn_filter(hid)
		if bool(fil.get("spawn_ravana", false)):
			_spawn(Vector3(0, 0, -25), 300.0, 2.5, 15.0, true, "ravana", "RAVANA")
			hud.toast("RAVANA, Ten-Headed King of Lanka, rises!", 5.0)
		else:
			_spawn(Vector3(0, 0, -25), 220.0, 2.8, 13.0, true, "commander", "INDRAJIT, Champion of Lanka")
			hud.toast("INDRAJIT, Commander of Lanka, blocks your path!", 5.0)
		var audio := get_node_or_null("/root/Audio")
		if audio != null:
			audio.start_music("boss")
	between = 4.0


func _on_attacked() -> void:
	if done or hud.chatting:
		return
	_attack()


func _spawn_arrow() -> void:
	if player.cam == null:
		return
	var dir := -player.cam.global_transform.basis.z.normalized()
	var arr := Util.cyl(self, player.global_position + Vector3(0, 1.35, 0) + dir * 0.8, 0.05, 0.9, Color(1.0, 0.85, 0.25), false, 2.5)
	arr.look_at(arr.global_position + dir, Vector3.UP)
	arr.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	projectiles.append({"node": arr, "vel": dir * 32.0, "ttl": 1.6, "dmg": 15.0, "from_player": true})


func _attack() -> void:
	var dmg := player.get_attack_damage(16.0)
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_sfx("bow" if player.aiming else "sword")
	if player.aiming:
		_spawn_arrow()

	spawn_vfx_burst(player.position + Vector3(0, 1.0, 0), player.get_astra_color(), 4.2)

	var hit_any := false
	var dead: Array = []
	for e in enemies:
		if e.node.position.distance_to(player.position) < 5.0 + (2.0 if e.reach > 3.0 else 0.0):
			hit_any = true
			_damage_enemy(e, dmg, dead)
	if hit_any and audio != null:
		audio.play_sfx("hit")
	for e in dead:
		_kill_enemy(e)


func _on_special_attack(origin: Vector3, dir: Vector3, power: float, color: Color) -> void:
	spawn_vfx_burst(origin, color, 7.2)
	for ang in [-0.25, 0.0, 0.25]:
		var d := dir.rotated(Vector3.UP, ang)
		var arr := Util.cyl(self, origin + d * 0.9, 0.08, 1.3, color, false, 3.0)
		arr.look_at(arr.global_position + d, Vector3.UP)
		arr.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		projectiles.append({"node": arr, "vel": d * 36.0, "ttl": 1.8, "dmg": power * 0.75, "from_player": true})
	var dead: Array = []
	for e in enemies:
		if e.node.position.distance_to(origin) < 8.5:
			_damage_enemy(e, power, dead)
	for e in dead:
		_kill_enemy(e)


func _damage_enemy(e: Dictionary, amount: float, dead_list: Array) -> void:
	e.hp -= amount
	if e.hp <= 0.0:
		if not (e in dead_list):
			dead_list.append(e)
	else:
		if e.node is EnemyActor:
			(e.node as EnemyActor).hp = e.hp
			if (e.node as EnemyActor).npc_rig != null:
				(e.node as EnemyActor).npc_rig.play_action("Hit")
		elif e.node is NpcCharacter:
			e.node.play_action("Hit")
		if e.is_boss:
			var ratio: float = float(e.hp) / float(e.max)
			if ratio <= 0.33 and e.phase < 3:
				e.phase = 3
				e.speed *= 1.25
				hud.toast("Ravana enters Phase 3 — Fury of Lanka!", 3.0)
			elif ratio <= 0.66 and e.phase < 2:
				e.phase = 2
				e.speed *= 1.2
				hud.toast("Ravana enters Phase 2 — Mystic Barrage!", 3.0)


func _kill_enemy(e: Dictionary) -> void:
	if e.is_boss:
		hud.set_boss_health(0.0, 0.0)
		Game.record_boss_kill()
	else:
		Game.record_enemy_kill()
	e.node.queue_free()
	enemies.erase(e)


func tick(delta: float) -> void:
	if done:
		return
	hit_cd -= delta
	boss_skill_cd -= delta

	# Update projectiles
	var rm_proj: Array = []
	var dead_from_proj: Array = []
	for p in projectiles:
		p.ttl -= delta
		p.node.position += p.vel * delta
		if p.ttl <= 0.0:
			rm_proj.append(p)
			continue
		if p.from_player:
			for e in enemies:
				if p.node.position.distance_to(e.node.position + Vector3(0, 1.1, 0)) < (2.2 if e.is_boss else 1.3):
					_damage_enemy(e, p.dmg, dead_from_proj)
					rm_proj.append(p)
					break
		else:
			if p.node.position.distance_to(player.position + Vector3(0, 1.0, 0)) < 1.2:
				player.take_damage(p.dmg)
				rm_proj.append(p)
	for p in rm_proj:
		p.node.queue_free()
		projectiles.erase(p)
	for e in dead_from_proj:
		_kill_enemy(e)

	# Update enemies & Ravana boss (using EnemyActor multi-state AI when present!)
	var boss_hp := 0.0
	var boss_max := 0.0
	for e in enemies:
		if e.node is EnemyActor:
			var ea := e.node as EnemyActor
			ea.update_ai(delta, player.position)
			e.hp = ea.hp
			if e.is_boss:
				boss_hp = e.hp
				boss_max = e.max
			continue
		var dir: Vector3 = player.position - e.node.position
		dir.y = 0.0
		var d := dir.length()
		if d > e.reach:
			e.node.position += dir.normalized() * e.speed * delta
			if e.node is NpcCharacter:
				e.node.update_move(e.speed)
		else:
			if e.node is NpcCharacter:
				e.node.update_move(0.0)
			if hit_cd <= 0.0:
				if e.node is NpcCharacter:
					e.node.play_action("Attack")
				player.take_damage(e.dmg)
				hit_cd = 0.7
		e.node.rotation.y = atan2(dir.x, dir.z)
		if e.is_boss:
			boss_hp = e.hp
			boss_max = e.max
			if e.phase >= 2 and boss_skill_cd <= 0.0 and d > 4.0:
				boss_skill_cd = 2.8 if e.phase == 3 else 4.0
				var orb := Util.sphere(self, e.node.position + Vector3(0, 2.0, 0), 0.42, Color(1.0, 0.25, 0.1), 3.0)
				var to_p := (player.position + Vector3(0, 1.0, 0) - orb.position).normalized()
				projectiles.append({"node": orb, "vel": to_p * 16.0, "ttl": 3.0, "dmg": 10.0, "from_player": false})

	hud.set_boss_health(boss_hp, boss_max)

	if enemies.is_empty():
		if boss_spawned:
			_win()
			return
		between -= delta
		if between <= 0.0:
			_next_wave()


func _lose() -> void:
	if done:
		return
	done = true
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_sfx("defeat")
	hud.toast("You have fallen... Rama rises again.", 3.0)
	await get_tree().create_timer(3.0).timeout
	get_tree().reload_current_scene()


func _win() -> void:
	done = true
	Game.add_dharma(2 if player.hp > 50.0 else 1)
	CampaignManager.complete_mission("m_lanka_siege", Game.selected_character, hud)
	CampaignManager.unlock_item_reward("dashagriva_kireeta", hud)
	Game.complete_level("Lanka")
	Game.complete_level("lanka")
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_sfx("victory")
	SaveManager.save_game({"map_name": "Lanka", "dharma": Game.dharma, "player_hp": player.hp, "boss_defeated": true, "selected_character": Game.selected_character})
	hud.toast("Ravana falls & Mata Sita is liberated! Dharma triumphs!\nFinal dharma score: %d" % Game.dharma, 8.0)
	await get_tree().create_timer(8.0).timeout
	Game.menu()


func extra_info() -> String:
	var boss_txt := ""
	for e in enemies:
		if e.reach > 3.0:
			boss_txt = " | Ravana HP: %d" % int(maxf(e.hp, 0.0))
	return "\nHP: %d | Wave: %d/3 | Foes: %d%s" % [int(maxf(player.hp, 0.0)), wave, enemies.size(), boss_txt]
