class_name WorldChunkBuilder
extends RefCounted

## Builds deterministic 512 m x 512 m seamless open-world chunks using WorldConfig's
## C1 heightfield, analytical boundary normals, Triplanar TerrainMaterial, WaterMaterial,
## MultiMesh botanical vegetation, milestone Indian architecture props & NavigationRegion3D.

const _WC := preload("res://scripts/systems/world_config.gd")
const _PDB := preload("res://scripts/systems/poi_database.gd")
const _RMM := preload("res://scripts/systems/region_mood_manager.gd")
const _HIDB := preload("res://scripts/systems/house_interior_db.gd")
const VERTS_PER_SIDE := 32 # 32x32 cells = 16.0 m spacing (sharp ridges/valleys, 2,048 tris/chunk)

static var _packed_cache: Dictionary = {}
static var _vis_range_scale := 1.0


static func compute_chunk_mesh_data(cx: int, cz: int) -> Dictionary:
	var origin := _WC.chunk_origin_xz(cx, cz)
	var size_m := _WC.CHUNK_SIZE
	var step := size_m / float(VERTS_PER_SIDE)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var col_faces := PackedVector3Array()
	var has_land := false
	var has_water := false
	var max_h := -999.0
	var min_h := 999.0

	var grid_pos: Array = []
	var grid_nrm: Array = []
	for iz in range(VERTS_PER_SIDE + 1):
		var row_p: Array[Vector3] = []
		var row_n: Array[Vector3] = []
		var lz := origin.y + float(iz) * step
		for ix in range(VERTS_PER_SIDE + 1):
			var lx := origin.x + float(ix) * step
			var ly := _WC.terrain_height(lx, lz)
			max_h = maxf(max_h, ly)
			min_h = minf(min_h, ly)
			if ly > _WC.OCEAN_LEVEL:
				has_land = true
			if ly < _WC.OCEAN_LEVEL + 0.25:
				has_water = true
			# Exact analytical central-difference normal -> zero seam lines between chunks!
			var h_l := _WC.terrain_height(lx - 2.0, lz)
			var h_r := _WC.terrain_height(lx + 2.0, lz)
			var h_d := _WC.terrain_height(lx, lz - 2.0)
			var h_u := _WC.terrain_height(lx, lz + 2.0)
			var n := Vector3(h_l - h_r, 4.0, h_d - h_u).normalized()
			row_p.append(Vector3(float(ix) * step, ly, float(iz) * step))
			row_n.append(n)
		grid_pos.append(row_p)
		grid_nrm.append(row_n)

	for iz in range(VERTS_PER_SIDE):
		for ix in range(VERTS_PER_SIDE):
			var p00: Vector3 = grid_pos[iz][ix]
			var p10: Vector3 = grid_pos[iz][ix + 1]
			var p01: Vector3 = grid_pos[iz + 1][ix]
			var p11: Vector3 = grid_pos[iz + 1][ix + 1]

			var n00: Vector3 = grid_nrm[iz][ix]
			var n10: Vector3 = grid_nrm[iz][ix + 1]
			var n01: Vector3 = grid_nrm[iz + 1][ix]
			var n11: Vector3 = grid_nrm[iz + 1][ix + 1]

			var uv00 := Vector2(float(ix), float(iz))
			var uv10 := Vector2(float(ix + 1), float(iz))
			var uv01 := Vector2(float(ix), float(iz + 1))
			var uv11 := Vector2(float(ix + 1), float(iz + 1))

			verts.append_array([p00, p10, p11, p00, p11, p01])
			norms.append_array([n00, n10, n11, n00, n11, n01])
			uvs.append_array([uv00, uv10, uv11, uv00, uv11, uv01])
			col_faces.append_array([p00, p10, p11, p00, p11, p01])

	var mid_x := origin.x + size_m * 0.5
	var mid_z := origin.y + size_m * 0.5
	var reg := _WC.get_region_at_logical(Vector3(mid_x, 0.0, mid_z))

	return {
		"cx": cx,
		"cz": cz,
		"origin": origin,
		"verts": verts,
		"norms": norms,
		"uvs": uvs,
		"col_faces": col_faces,
		"has_land": has_land,
		"has_water": has_water,
		"region_id": str(reg.get("id", "dandakaranya")),
		"biome": str(reg.get("biome", "dense_forest")),
		"mid_z": mid_z,
	}


static func _get_packed(path: String) -> PackedScene:
	if _packed_cache.has(path):
		return _packed_cache[path]
	if ResourceLoader.exists(path):
		var ps := load(path) as PackedScene
		_packed_cache[path] = ps
		return ps
	return null


static func _apply_vis_range(node: Node3D, max_m: float) -> void:
	if node == null:
		return
	var capped := max_m * _vis_range_scale
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.visibility_range_end = capped
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for ch in node.get_children():
		if ch is Node3D:
			_apply_vis_range(ch as Node3D, max_m)


static func _spawn_local_prop(parent: Node3D, path: String, local_pos: Vector3, yaw: float, sc: float, collider_radius: float = 0.0, vis_range: float = 340.0) -> Node3D:
	var ps := _get_packed(path)
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	inst.position = local_pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * sc
	_apply_vis_range(inst, vis_range)
	parent.add_child(inst)
	if collider_radius > 0.0:
		var sb := StaticBody3D.new()
		sb.position = local_pos + Vector3(0.0, 2.5, 0.0)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(collider_radius * 2.0, 5.0, collider_radius * 2.0)
		cs.shape = box
		sb.add_child(cs)
		parent.add_child(sb)
	return inst


static func instantiate_chunk_node(data: Dictionary, origin_offset: Vector3) -> Node3D:
	var cx: int = data["cx"]
	var cz: int = data["cz"]
	var origin: Vector2 = data["origin"]
	var size_m := _WC.CHUNK_SIZE
	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [cx, cz]
	root.position = Vector3(origin.x, 0.0, origin.y) - origin_offset

	# 1. Build Render Mesh + Concave Terrain Collider
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data["verts"]
	arrays[Mesh.ARRAY_NORMAL] = data["norms"]
	arrays[Mesh.ARRAY_TEX_UV] = data["uvs"]
	var amesh := ArrayMesh.new()
	amesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var t_mi := MeshInstance3D.new()
	t_mi.mesh = amesh
	var mat_biome := "forest"
	match str(data["biome"]):
		"royal_capital": mat_biome = "ayodhya"
		"coastal_dunes", "ocean_causeway": mat_biome = "coast"
		"volcanic_citadel": mat_biome = "lanka"
	var w_lvl := _WC.OCEAN_LEVEL if float(data["mid_z"]) >= 2500.0 else _WC.GODAVARI_WATER_LEVEL
	t_mi.material_override = TerrainMaterial.build_region_terrain(mat_biome, w_lvl, 0.0)
	root.add_child(t_mi)

	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var cshape := ConcavePolygonShape3D.new()
	cshape.set_faces(data["col_faces"])
	var t_cs := CollisionShape3D.new()
	t_cs.shape = cshape
	sb.add_child(t_cs)
	root.add_child(sb)

	# 2. Chunk NavigationRegion3D for Enemy & Follower AI across chunks (walkable slope & dry land triangles)
	if bool(data["has_land"]):
		var nav_reg := NavigationRegion3D.new()
		var nav_mesh := NavigationMesh.new()
		var v_arr: PackedVector3Array = data["verts"]
		nav_mesh.vertices = v_arr
		var tri_count := int(v_arr.size() / 3)
		for ti in range(tri_count):
			var i0 := ti * 3
			var v0 := v_arr[i0]
			var v1 := v_arr[i0 + 1]
			var v2 := v_arr[i0 + 2]
			if maxf(v0.y, maxf(v1.y, v2.y)) > _WC.OCEAN_LEVEL + 0.05:
				nav_mesh.add_polygon(PackedInt32Array([i0, i0 + 1, i0 + 2]))
		nav_reg.navigation_mesh = nav_mesh
		root.add_child(nav_reg)

	# 3. Regional Water Surfaces (Sarayu, Godavari, Palk Strait & Lanka Sea)
	if float(data["mid_z"]) >= 2560.0 and bool(data["has_water"]):
		var sea := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(size_m + 4.0, size_m + 4.0)
		pm.subdivide_width = 12
		pm.subdivide_depth = 12
		sea.mesh = pm
		sea.position = Vector3(size_m * 0.5, _WC.OCEAN_LEVEL, size_m * 0.5)
		sea.material_override = WaterMaterial.ocean_material()
		root.add_child(sea)

	if origin.y <= -7280.0 and origin.y + size_m >= -7360.0:
		var sarayu := MeshInstance3D.new()
		var spm := PlaneMesh.new()
		spm.size = Vector2(size_m + 4.0, 42.0)
		sarayu.mesh = spm
		sarayu.position = Vector3(size_m * 0.5, _WC.SARAYU_WATER_LEVEL, -7315.0 - origin.y)
		sarayu.material_override = WaterMaterial.river_material()
		root.add_child(sarayu)

	if origin.y <= -2840.0 and origin.y + size_m >= -2940.0:
		var godavari := MeshInstance3D.new()
		var gpm := PlaneMesh.new()
		gpm.size = Vector2(size_m + 4.0, 46.0)
		godavari.mesh = gpm
		godavari.position = Vector3(size_m * 0.5, _WC.GODAVARI_WATER_LEVEL, -2890.0 - origin.y)
		godavari.material_override = WaterMaterial.river_material()
		root.add_child(godavari)

	# 4. Ram Setu Walkable Megalithic Causeway Spans across Z=[3100..4100]
	if origin.y + size_m >= 3060.0 and origin.y <= 4140.0 and origin.x <= 60.0 and origin.x + size_m >= -60.0:
		var z_a := maxf(3080.0, origin.y)
		var z_b := minf(4120.0, origin.y + size_m)
		var z_cur := z_a + 10.0
		while z_cur < z_b:
			var lpos := Vector3(-origin.x, -0.3, z_cur - origin.y)
			_spawn_local_prop(root, "res://assets/environments/rocks/setu_reef_boulder.glb", lpos + Vector3(-5.0, 0.0, 0.0), z_cur * 0.1, 1.45)
			_spawn_local_prop(root, "res://assets/environments/rocks/setu_reef_boulder.glb", lpos + Vector3(5.0, 0.0, 0.0), -z_cur * 0.1, 1.45)
			# Visible milestone causeway lanterns every 120 m along the 1 km bridge
			if int(z_cur) % 120 < 22:
				Util.cyl(root, lpos + Vector3(-9.5, 1.8, 0.0), 0.25, 3.2, Color(0.84, 0.68, 0.36), false, 0.0, 1.0, PbrLibrary.carved_sandstone())
				Util.cyl(root, lpos + Vector3(9.5, 1.8, 0.0), 0.25, 3.2, Color(0.84, 0.68, 0.36), false, 0.0, 1.0, PbrLibrary.carved_sandstone())
			z_cur += 24.0

	# 5. Data-Driven POI Compounds, Chokepoints & Architecture (with MultiMesh & distance culling)
	_populate_chunk_pois(root, origin, size_m)

	# 6. MultiMesh Foliage, Waypoint Roadside Stones & Cliffs (budgeted density for 60 FPS)
	if bool(data["has_land"]):
		_populate_chunk_foliage(root, cx, cz, origin, size_m, str(data["biome"]))

	return root


static func _mm_primitive(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, tfs: Array[Transform3D], vis_end: float, fade_m: float = 16.0, culled_tag: bool = false) -> void:
	if tfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = tfs.size()
	for i in range(tfs.size()):
		mm.set_instance_transform(i, tfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	var eff_end := vis_end * _vis_range_scale
	mmi.visibility_range_end = eff_end
	mmi.visibility_range_end_margin = fade_m
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if culled_tag:
		mmi.set_meta("m4_vis_end", eff_end)
		mmi.add_to_group("m4_range_culled")
	parent.add_child(mmi)


static func _poi_ground_y(wx: float, wz: float) -> float:
	return maxf(_WC.terrain_height(wx, wz), 0.65 if _WC.is_ram_setu_causeway(wx, wz) else -0.4)


static func _add_box_col(parent: Node3D, pos: Vector3, sz: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos + Vector3(0.0, sz.y * 0.5, 0.0)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	sb.add_child(cs)
	parent.add_child(sb)


static func _spawn_explorable_house_shell(parent: Node3D, h: Dictionary, origin: Vector2, mm_house_roofs: Array[Transform3D], mm_braziers: Array[Transform3D]) -> void:
	var wp3: Vector3 = h["world_pos"]
	var lx := wp3.x - origin.x
	var lz := wp3.z - origin.y
	var ly := wp3.y
	var yaw := float(h.get("yaw", 0.0))
	var sz: Vector3 = h.get("size", Vector3(7.2, 3.5, 6.8))
	var w := sz.x
	var h_y := sz.y
	var d := sz.z
	var arch := str(h.get("archetype", "forest_hut"))
	var spec: Dictionary = _HIDB.get_archetype(arch)
	var wall_st := str(spec.get("wall_style", "teak_timber"))
	var floor_st := str(spec.get("floor_style", "packed_earth"))

	var w_mat: Material = PbrLibrary.teak_wood()
	var w_col := Color(0.52, 0.36, 0.22)
	if wall_st == "dark_basalt":
		w_mat = PbrLibrary.dark_basalt()
		w_col = Color(0.22, 0.20, 0.26)
	elif wall_st in ["carved_sandstone", "lanka_gold_stone"]:
		w_mat = PbrLibrary.carved_sandstone()
		w_col = Color(0.76, 0.66, 0.48)
	var f_mat: Material = PbrLibrary.dark_basalt() if floor_st == "dark_basalt" else (PbrLibrary.carved_sandstone() if floor_st == "sandstone" else PbrLibrary.forest_soil())
	var f_col := Color(0.25, 0.22, 0.24) if floor_st == "dark_basalt" else Color(0.62, 0.52, 0.38)

	var house_node := Node3D.new()
	house_node.name = "House_%s" % str(h.get("id", "x"))
	house_node.position = Vector3(lx, ly, lz)
	house_node.rotation.y = yaw
	parent.add_child(house_node)

	# Solid Floor + Gentle Entry Step (walk-in, zero snagging)
	Util.box(house_node, Vector3(0.0, 0.05, 0.0), Vector3(w, 0.22, d), f_col, true, 0.0, f_mat)
	Util.box(house_node, Vector3(0.0, 0.02, d * 0.5 + 0.55), Vector3(2.4, 0.14, 1.1), f_col, true, 0.0, f_mat)

	# Perimeter walls with 2.2 m wide front (+Z) open doorway
	var t := 0.28
	var door_w := 2.2
	var side_w := maxf(0.8, (w - door_w) * 0.5)
	var side_x := (door_w * 0.5) + (side_w * 0.5)
	Util.box(house_node, Vector3(-w * 0.5 + t * 0.5, h_y * 0.5, 0.0), Vector3(t, h_y, d), w_col, true, 0.0, w_mat)
	Util.box(house_node, Vector3(w * 0.5 - t * 0.5, h_y * 0.5, 0.0), Vector3(t, h_y, d), w_col, true, 0.0, w_mat)
	Util.box(house_node, Vector3(0.0, h_y * 0.5, -d * 0.5 + t * 0.5), Vector3(w, h_y, t), w_col, true, 0.0, w_mat)
	Util.box(house_node, Vector3(-side_x, h_y * 0.5, d * 0.5 - t * 0.5), Vector3(side_w, h_y, t), w_col, true, 0.0, w_mat)
	Util.box(house_node, Vector3(side_x, h_y * 0.5, d * 0.5 - t * 0.5), Vector3(side_w, h_y, t), w_col, true, 0.0, w_mat)
	# Doorway header lintel + ceiling slab
	var lintel_h := maxf(0.65, h_y - 2.45)
	Util.box(house_node, Vector3(0.0, h_y - lintel_h * 0.5, d * 0.5 - t * 0.5), Vector3(door_w, lintel_h, t), w_col, true, 0.0, w_mat)
	Util.box(house_node, Vector3(0.0, h_y + 0.10, 0.0), Vector3(w + 0.35, 0.22, d + 0.35), w_col, true, 0.0, w_mat)
	if wall_st == "lanka_gold_stone":
		Util.box(house_node, Vector3(0.0, h_y + 0.25, d * 0.5 - 0.1), Vector3(w + 0.4, 0.16, 0.32), Color(0.92, 0.72, 0.24), false, 0.65, PbrLibrary.burnished_gold(0.3))

	# Batched pitched roof + porch torch
	var r_basis := Basis(Vector3.UP, yaw).scaled(Vector3(w * 0.22, 1.0, d * 0.22))
	mm_house_roofs.append(Transform3D(r_basis, Vector3(lx, ly + h_y + 0.95, lz)))
	if arch in ["asura_occupied_house", "lanka_armoury_house", "lanka_residential"]:
		var porch := Vector3(lx, ly, lz) + (Basis(Vector3.UP, yaw) * Vector3(-1.55, 1.1, d * 0.5 + 0.55))
		mm_braziers.append(Transform3D(Basis(), porch))


static func _populate_chunk_pois(root: Node3D, origin: Vector2, size_m: float) -> void:
	# Modular MultiMesh instance transform collectors batched once per chunk
	var mm_barricades: Array[Transform3D] = []
	var mm_banners: Array[Transform3D] = []
	var mm_walls: Array[Transform3D] = []
	var mm_walls_dark: Array[Transform3D] = []
	var mm_fence_posts: Array[Transform3D] = []
	var mm_fence_rails: Array[Transform3D] = []
	var mm_tower_bases: Array[Transform3D] = []
	var mm_tower_roofs: Array[Transform3D] = []
	var mm_houses: Array[Transform3D] = []
	var mm_house_roofs: Array[Transform3D] = []
	var mm_tents: Array[Transform3D] = []
	var mm_tents_danger: Array[Transform3D] = []
	var mm_braziers: Array[Transform3D] = []

	for poi in _PDB.get_all_pois():
		var wp: Vector2 = poi["world_pos"]
		if wp.x < origin.x or wp.x >= origin.x + size_m or wp.y < origin.y or wp.y >= origin.y + size_m:
			continue
		var lx := wp.x - origin.x
		var lz := wp.y - origin.y
		var ly := _poi_ground_y(wp.x, wp.y)
		var lpos := Vector3(lx, ly, lz)
		var lid := str(poi["id"])
		var style := str(poi.get("compound_style", "ruins_compound"))
		var region := str(poi.get("region", "dandakaranya"))
		var is_lanka := (region == "lanka")
		var is_danger := bool(poi.get("danger_poi", false))

		# Reserve central road corridor unobstructed: place side buildings outside |dx| >= 11m
		var rx_here := _WC.road_center_x(wp.y)
		var on_road := absf(wp.x - rx_here) < 28.0

		# Bespoke signature hero monuments preserved intact
		match lid:
			"ayodhya_palace":
				_spawn_local_prop(root, "res://assets/environments/architecture/ayodhya_palace_facade.glb", lpos + Vector3(0, 0, -45), 0.0, 1.0, 18.0, 520.0)
				_spawn_local_prop(root, "res://assets/environments/props/temple_mandapa.glb", lpos + Vector3(32, 0, 8), 0.0, 1.0, 5.0, 420.0)
				_spawn_local_prop(root, "res://assets/environments/props/temple_mandapa.glb", lpos + Vector3(-34, 0, 8), 0.0, 1.0, 5.0, 420.0)
				for s in [-1, 1]:
					for i in 3:
						_spawn_local_prop(root, "res://assets/environments/architecture/market_stall.glb", lpos + Vector3(s * 22.5, 0, 14.0 - i * 11.5), -s * PI * 0.5, 1.05, 2.2, 260.0)
				continue
			"sarayu_ghat":
				_spawn_local_prop(root, "res://assets/environments/architecture/sarayu_ghat.glb", Vector3(lx - 15.0, 0.15, lz + 10.0), PI, 1.0, 5.0, 400.0)
				_spawn_local_prop(root, "res://assets/environments/architecture/sarayu_ghat.glb", Vector3(lx + 15.0, 0.15, lz + 10.0), PI, 1.0, 5.0, 400.0)
				_spawn_local_prop(root, "res://assets/environments/architecture/river_boat.glb", Vector3(lx - 10.0, _WC.SARAYU_WATER_LEVEL + 0.05, lz - 6.0), 0.35, 1.15, 0.0, 260.0)
				_spawn_local_prop(root, "res://assets/environments/architecture/river_boat.glb", Vector3(lx + 12.0, _WC.SARAYU_WATER_LEVEL + 0.05, lz - 8.0), -0.4, 1.15, 0.0, 260.0)
				continue
			"godavari_bridge", "sarayu_bridge":
				Util.box(root, Vector3(lx, ly - 0.15, lz), Vector3(13.0, 0.9, 38.0), Color(0.75, 0.65, 0.50), true, 0.0, PbrLibrary.carved_sandstone())
				for side in [-1.0, 1.0]:
					mm_walls.append(Transform3D(Basis.from_scale(Vector3(0.45, 0.9, 1.4)), Vector3(lx + side * 6.5, ly + 0.7, lz)))
					mm_banners.append(Transform3D(Basis(), Vector3(lx + side * 6.8, ly + 0.4, lz - 16.0)))
					mm_banners.append(Transform3D(Basis(), Vector3(lx + side * 6.8, ly + 0.4, lz + 16.0)))
				_spawn_local_prop(root, "res://assets/environments/props/ancient_gate_torana.glb", lpos + Vector3(0, 0, -17.0), 0.0, 1.25, 0.0, 360.0)
				_add_box_col(root, lpos + Vector3(-5.8, 0, -17.0), Vector3(1.6, 5.0, 1.6))
				_add_box_col(root, lpos + Vector3(5.8, 0, -17.0), Vector3(1.6, 5.0, 1.6))
				continue
			"waterfall_gorge":
				_spawn_local_prop(root, "res://assets/environments/rocks/granite_cliff_formation.glb", lpos + Vector3(14, -2, -9), 0.5, 1.65, 5.5, 420.0)
				_spawn_local_prop(root, "res://assets/environments/rocks/granite_cliff_formation.glb", lpos + Vector3(14, -2, 9), -0.8, 1.65, 5.5, 420.0)
				var wf := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(11.0, 16.0)
				wf.mesh = qm
				wf.position = lpos + Vector3(6.0, 7.0, 0.0)
				wf.rotation_degrees = Vector3(-10, -90, 0)
				wf.material_override = WaterMaterial.waterfall_material()
				_apply_vis_range(wf, 420.0)
				root.add_child(wf)
				continue
			"ravana_court":
				_spawn_local_prop(root, "res://assets/environments/architecture/lanka_citadel_palace.glb", lpos + Vector3(0, 0, -48), 0.0, 1.0, 18.0, 560.0)
				_spawn_local_prop(root, "res://assets/vehicles/pushpaka_vimana.glb", lpos + Vector3(30, 2.2, -32), -0.4, 1.35, 0.0, 380.0)
				_spawn_local_prop(root, "res://assets/environments/architecture/lanka_bastion_wall.glb", lpos + Vector3(-26, 0, 28), 0.0, 1.0, 6.0, 420.0)
				_spawn_local_prop(root, "res://assets/environments/architecture/lanka_bastion_wall.glb", lpos + Vector3(26, 0, 28), 0.0, 1.0, 6.0, 420.0)
				for side in [-1.0, 1.0]:
					mm_tower_bases.append(Transform3D(Basis(), lpos + Vector3(side * 34.0, 3.5, 14.0)))
					mm_tower_roofs.append(Transform3D(Basis(), lpos + Vector3(side * 34.0, 7.8, 14.0)))
					mm_braziers.append(Transform3D(Basis(), lpos + Vector3(side * 16.0, 1.2, 24.0)))
				continue

		# Modular Reusable Compound Styles (Walls, Houses, Towers, Tents, Fences)
		match style:
			"chokepoint_fort", "torana_gate":
				_spawn_local_prop(root, "res://assets/environments/props/ancient_gate_torana.glb", lpos, 0.0, 1.28, 0.0, 380.0)
				_add_box_col(root, lpos + Vector3(-5.8, 0, 0.0), Vector3(1.6, 5.2, 1.6))
				_add_box_col(root, lpos + Vector3(5.8, 0, 0.0), Vector3(1.6, 5.2, 1.6))
				for sf in [-1.0, 1.0]:
					var s: float = float(sf)
					var wx_tw: float = wp.x + s * 13.0
					var ty := _poi_ground_y(wx_tw, wp.y)
					var tp := Vector3(lx + s * 13.0, ty, lz)
					mm_tower_bases.append(Transform3D(Basis(), tp + Vector3(0, 3.2, 0)))
					mm_tower_roofs.append(Transform3D(Basis(), tp + Vector3(0, 7.4, 0)))
					_add_box_col(root, tp, Vector3(3.0, 6.5, 3.0))
					mm_barricades.append(Transform3D(Basis(Vector3.UP, s * 0.25), tp + Vector3(-s * 2.5, 0.0, 4.5)))
					mm_banners.append(Transform3D(Basis(), tp + Vector3(-s * 4.5, 0.0, -3.5)))
					mm_braziers.append(Transform3D(Basis(), Vector3(lx + s * 6.5, _poi_ground_y(wp.x + s * 6.5, wp.y + 3.5) + 1.1, lz + 3.5)))
					if style == "chokepoint_fort":
						_spawn_local_prop(root, "res://assets/environments/architecture/lanka_bastion_wall.glb" if is_lanka else "res://assets/environments/rocks/granite_cliff_formation.glb", Vector3(lx + s * 29.0, _poi_ground_y(wp.x + s * 29.0, wp.y) - (0.0 if is_lanka else 1.5), lz), 0.0, 1.05 if is_lanka else 1.45, 4.0, 380.0)
			"danger_fort":
				# Tier-4 Hot Drop Compound positioned flanking the arrival center (|dx| >= 28 m) with walls, watchtowers & crimson tents
				var fx_dir := -1.0 if (int(absf(wp.y)) % 2 == 0) else 1.0
				var c_wx := wp.x + fx_dir * 28.0
				var cy := _poi_ground_y(c_wx, wp.y)
				var cp := Vector3(c_wx - origin.x, cy, lz)
				_spawn_local_prop(root, "res://assets/environments/props/temple_mandapa.glb", cp, fx_dir * 0.4, 1.0, 4.0, 360.0)
				_spawn_local_prop(root, "res://assets/environments/architecture/lanka_bastion_wall.glb", cp + Vector3(0, 0, -14.0), 0.0, 0.95, 5.0, 340.0)
				for sf in [-1.0, 1.0]:
					var s: float = float(sf)
					var twp := cp + Vector3(s * 12.0, 0, 11.0)
					mm_tower_bases.append(Transform3D(Basis(), twp + Vector3(0, 3.2, 0)))
					mm_tower_roofs.append(Transform3D(Basis(), twp + Vector3(0, 7.4, 0)))
					_add_box_col(root, twp, Vector3(3.2, 6.4, 3.2))
					mm_tents_danger.append(Transform3D(Basis(Vector3.UP, s * 0.7), cp + Vector3(s * 9.5, 0.0, -3.5)))
					mm_barricades.append(Transform3D(Basis(Vector3.UP, s * 0.4), cp + Vector3(s * 7.5, 0.0, 13.5)))
					mm_braziers.append(Transform3D(Basis(), cp + Vector3(s * 5.0, 1.1, 9.5)))
				mm_fence_posts.append(Transform3D(Basis(), cp + Vector3(-11.0, 0.8, 0.0)))
				mm_fence_posts.append(Transform3D(Basis(), cp + Vector3(11.0, 0.8, 0.0)))
			"village_compound":
				var side := -1.0 if (int(absf(wp.y)) % 2 == 0) else 1.0
				var vx := wp.x + side * 16.0
				var vy := _poi_ground_y(vx, wp.y)
				var vp := Vector3(vx - origin.x, vy, lz)
				_spawn_local_prop(root, "res://assets/environments/props/ashram_hermitage.glb", vp + Vector3(0, 0, -5.0), -side * 0.5, 1.05, 3.8, 320.0)
				# Timber perimeter fence posts & rails
				for fi in range(-2, 3):
					var fz := wp.y + float(fi) * 5.0
					var fx := vx - side * 5.5
					var fy := _poi_ground_y(fx, fz)
					mm_fence_posts.append(Transform3D(Basis(), Vector3(fx - origin.x, fy + 0.7, fz - origin.y)))
					if fi < 2:
						mm_fence_rails.append(Transform3D(Basis(), Vector3(fx - origin.x, fy + 0.95, fz - origin.y + 2.5)))
				mm_banners.append(Transform3D(Basis(), vp + Vector3(-side * 4.5, 0, -10.0)))
			"lanka_city_district":
				var d_side := -1.0 if (int(absf(wp.y)) % 2 == 0) else 1.0
				mm_walls_dark.append(Transform3D(Basis(), Vector3(wp.x + d_side * 12.0 - origin.x, ly + 1.2, lz)))
				mm_braziers.append(Transform3D(Basis(), Vector3(wp.x + d_side * 14.0 - origin.x, ly + 1.2, lz + 6.0)))
			"market_square":
				for sf in [-1.0, 1.0]:
					var s: float = float(sf)
					var mx: float = wp.x + (s * 12.5 if on_road else s * 8.5)
					var my := _poi_ground_y(mx, wp.y)
					_spawn_local_prop(root, "res://assets/environments/architecture/market_stall.glb", Vector3(mx - origin.x, my, lz - 5.0), -s * PI * 0.5, 1.05, 2.0, 240.0)
					_spawn_local_prop(root, "res://assets/environments/architecture/market_stall.glb", Vector3(mx - origin.x, my, lz + 5.5), -s * PI * 0.5, 1.05, 2.0, 240.0)
					mm_banners.append(Transform3D(Basis(), Vector3(mx - origin.x, my, lz - 11.0)))
					var w_mat_list := mm_walls_dark if is_lanka else mm_walls
					w_mat_list.append(Transform3D(Basis(), Vector3(mx - origin.x + s * 4.0, my + 0.9, lz)))
			"hermitage_compound", "temple_compound":
				var h_side := -1.0
				var hx := wp.x + h_side * 15.0
				var hy := _poi_ground_y(hx, wp.y)
				var h_glb := "res://assets/environments/props/temple_mandapa.glb" if style == "temple_compound" else "res://assets/environments/props/ashram_hermitage.glb"
				_spawn_local_prop(root, h_glb, Vector3(hx - origin.x, hy, lz), 0.35, 1.12, 4.2, 340.0)
				mm_banners.append(Transform3D(Basis(), Vector3(hx - origin.x + 5.5, hy, lz + 5.0)))
				mm_braziers.append(Transform3D(Basis(), Vector3(hx - origin.x - 5.5, hy + 1.0, lz + 5.0)))
			"traveler_camp", "mount_stables":
				var cs := 1.0 if (int(absf(wp.y)) % 2 == 0) else -1.0
				var cx_w := wp.x + cs * 14.5
				var cy := _poi_ground_y(cx_w, wp.y)
				var cp := Vector3(cx_w - origin.x, cy, lz)
				for ti in [-1.0, 1.0]:
					mm_tents.append(Transform3D(Basis(Vector3.UP, ti * 0.5), cp + Vector3(0.0, 0.0, ti * 5.8)))
				mm_barricades.append(Transform3D(Basis(), cp + Vector3(-cs * 5.5, 0.0, 0.0)))
				mm_braziers.append(Transform3D(Basis(), cp + Vector3(2.2, 0.9, 0.0)))
				mm_fence_posts.append(Transform3D(Basis(), cp + Vector3(cs * 6.0, 0.7, -4.5)))
				mm_fence_posts.append(Transform3D(Basis(), cp + Vector3(cs * 6.0, 0.7, 4.5)))
				mm_fence_rails.append(Transform3D(Basis(), cp + Vector3(cs * 6.0, 0.95, 0.0)))
			"stone_bridge_gate":
				Util.box(root, Vector3(lx, ly - 0.1, lz), Vector3(13.0, 0.85, 22.0), Color(0.75, 0.65, 0.50), true, 0.0, PbrLibrary.carved_sandstone())
				for s in [-1.0, 1.0]:
					mm_banners.append(Transform3D(Basis(), lpos + Vector3(s * 6.8, 0.3, 0.0)))
					mm_braziers.append(Transform3D(Basis(), lpos + Vector3(s * 6.8, 1.2, -9.0)))
			"roadside_shrine":
				var sh_x := wp.x + 13.0
				var sh_y := _poi_ground_y(sh_x, wp.y)
				_spawn_local_prop(root, "res://assets/environments/props/temple_mandapa.glb", Vector3(sh_x - origin.x, sh_y, lz), -0.4, 0.65, 2.5, 260.0)
				mm_braziers.append(Transform3D(Basis(), Vector3(sh_x - origin.x - 3.6, sh_y + 1.0, lz + 3.0)))
			_: # ruins_compound / fallback
				var rx_p := wp.x - 15.5
				var ry_p := _poi_ground_y(rx_p, wp.y)
				_spawn_local_prop(root, "res://assets/environments/rocks/granite_cliff_formation.glb", Vector3(rx_p - origin.x, ry_p - 1.2, lz), 0.4, 1.15, 3.8, 320.0)
				var wlist := mm_walls_dark if is_lanka else mm_walls
				wlist.append(Transform3D(Basis(Vector3.UP, 0.45), Vector3(rx_p - origin.x + 4.5, ry_p + 1.2, lz - 3.5)))
				if is_danger:
					mm_braziers.append(Transform3D(Basis(), Vector3(rx_p - origin.x + 2.0, ry_p + 1.1, lz + 4.0)))

	# Build walkable hollow-shell buildings with real open doorways for every house in this chunk
	for h in _HIDB.get_all_houses():
		var hwp: Vector3 = h["world_pos"]
		if hwp.x >= origin.x and hwp.x < origin.x + size_m and hwp.z >= origin.y and hwp.z < origin.y + size_m:
			_spawn_explorable_house_shell(root, h, origin, mm_house_roofs, mm_braziers)

	# Flush all batched MultiMesh POI compound pieces for this chunk with M4 configurable visibility_range culling!
	var cull_cfg: Dictionary = _RMM.get_culling_config()
	var small_end := float(cull_cfg.get("small_prop_end_m", 95.0))
	var small_fade := float(cull_cfg.get("small_prop_fade_m", 16.0))
	var int_end := float(cull_cfg.get("poi_interior_end_m", 135.0))
	var int_fade := float(cull_cfg.get("poi_interior_fade_m", 20.0))
	var ext_end := float(cull_cfg.get("poi_exterior_end_m", 320.0))
	var ext_fade := float(cull_cfg.get("poi_exterior_fade_m", 28.0))
	_scatter_multimesh_props(root, "res://assets/environments/architecture/camp_barricade.glb", mm_barricades, int_end, false, int_fade, true)
	_scatter_multimesh_props(root, "res://assets/environments/lobby/ayodhya_banner.glb", mm_banners, int_end, false, int_fade, true)

	var m_wall := BoxMesh.new()
	m_wall.size = Vector3(1.1, 2.6, 8.5)
	_mm_primitive(root, "PLACEHOLDER_poi_wall_sandstone", m_wall, PbrLibrary.carved_sandstone(), mm_walls, ext_end, ext_fade, false)
	_mm_primitive(root, "PLACEHOLDER_poi_wall_basalt", m_wall, PbrLibrary.dark_basalt(), mm_walls_dark, ext_end, ext_fade, false)

	var m_post := CylinderMesh.new()
	m_post.top_radius = 0.14
	m_post.bottom_radius = 0.18
	m_post.height = 1.6
	_mm_primitive(root, "PLACEHOLDER_poi_fence_post", m_post, PbrLibrary.teak_wood(), mm_fence_posts, small_end, small_fade, true)

	var m_rail := BoxMesh.new()
	m_rail.size = Vector3(0.16, 0.14, 5.2)
	_mm_primitive(root, "PLACEHOLDER_poi_fence_rail", m_rail, PbrLibrary.teak_wood(), mm_fence_rails, small_end, small_fade, true)

	var m_tw_base := BoxMesh.new()
	m_tw_base.size = Vector3(3.4, 6.4, 3.4)
	_mm_primitive(root, "PLACEHOLDER_poi_tower_base", m_tw_base, PbrLibrary.carved_sandstone(), mm_tower_bases, ext_end + 60.0, ext_fade, false)

	var m_tw_roof := CylinderMesh.new()
	m_tw_roof.top_radius = 0.35
	m_tw_roof.bottom_radius = 3.0
	m_tw_roof.height = 2.2
	_mm_primitive(root, "PLACEHOLDER_poi_tower_roof", m_tw_roof, PbrLibrary.textile("tw_roof", Color(0.72, 0.24, 0.12)), mm_tower_roofs, ext_end + 60.0, ext_fade, false)

	var m_house := BoxMesh.new()
	m_house.size = Vector3(4.8, 3.6, 4.2)
	_mm_primitive(root, "PLACEHOLDER_poi_house_body", m_house, PbrLibrary.carved_sandstone(), mm_houses, ext_end - 20.0, ext_fade, false)

	var m_hroof := CylinderMesh.new()
	m_hroof.top_radius = 0.4
	m_hroof.bottom_radius = 3.6
	m_hroof.height = 1.6
	_mm_primitive(root, "PLACEHOLDER_poi_house_roof", m_hroof, PbrLibrary.teak_wood(), mm_house_roofs, ext_end - 20.0, ext_fade, false)

	var m_tent := PrismMesh.new()
	m_tent.size = Vector3(3.6, 2.5, 4.4)
	_mm_primitive(root, "PLACEHOLDER_poi_tent_saffron", m_tent, PbrLibrary.textile("tent_saf", Color(0.78, 0.42, 0.16)), mm_tents, int_end, int_fade, true)
	_mm_primitive(root, "PLACEHOLDER_poi_tent_danger", m_tent, PbrLibrary.textile("tent_dn", Color(0.56, 0.10, 0.12)), mm_tents_danger, int_end, int_fade, true)

	var m_braz := SphereMesh.new()
	m_braz.radius = 0.42
	m_braz.height = 0.84
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(1.0, 0.56, 0.14)
	b_mat.emission_enabled = true
	b_mat.emission = Color(1.0, 0.45, 0.10)
	b_mat.emission_energy_multiplier = 2.4
	_mm_primitive(root, "PLACEHOLDER_poi_brazier", m_braz, b_mat, mm_braziers, int_end, int_fade, true)


static func _populate_chunk_foliage(root: Node3D, cx: int, cz: int, origin: Vector2, size_m: float, biome: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = (cx * 73856093) ^ (cz * 19349663)

	var primary_trees: Array[Transform3D] = []
	var accent_trees: Array[Transform3D] = []
	var understory_trees: Array[Transform3D] = []
	var shrub_clumps: Array[Transform3D] = []
	var boulders: Array[Transform3D] = []
	var grasses: Array[Transform3D] = []

	# Highway stone milestones every ~128 m inside land chunks so route guidance looks physically grounded
	var lz_step := origin.y + 64.0
	while lz_step < origin.y + size_m:
		var rx := _WC.road_center_x(lz_step)
		if rx >= origin.x and rx < origin.x + size_m:
			var rh := _WC.terrain_height(rx, lz_step)
			if rh > _WC.OCEAN_LEVEL + 0.4:
				Util.cyl(root, Vector3(rx - origin.x + 8.5, rh + 0.75, lz_step - origin.y), 0.35, 1.5, Color(0.76, 0.66, 0.48), false, 0.0, 1.0, PbrLibrary.carved_sandstone())
		lz_step += 128.0

	var cull_cfg: Dictionary = _RMM.get_culling_config()
	var grass_end := float(cull_cfg.get("grass_end_m", 62.0))
	var grass_fade := float(cull_cfg.get("grass_fade_m", 10.0))
	var small_end := float(cull_cfg.get("small_prop_end_m", 95.0))
	var small_fade := float(cull_cfg.get("small_prop_fade_m", 16.0))

	if biome == "dense_forest":
		var clear_pts: Array[Vector2] = []
		for lm in _WC.LANDMARKS:
			var wp: Vector2 = lm.get("world_pos", Vector2.ZERO)
			if wp.x >= origin.x - 40.0 and wp.x <= origin.x + size_m + 40.0 and wp.y >= origin.y - 40.0 and wp.y <= origin.y + size_m + 40.0:
				clear_pts.append(wp)

		var is_clear_of_landmarks := func(wx: float, wz: float, min_r: float) -> bool:
			for cp in clear_pts:
				if Vector2(wx, wz).distance_squared_to(cp) < min_r * min_r:
					return false
			return true

		var grove_count := 28
		var grove_centers: Array[Vector2] = []
		for g in range(grove_count):
			var gx := origin.x + rng.randf_range(20.0, size_m - 20.0)
			var gz := origin.y + rng.randf_range(20.0, size_m - 20.0)
			if absf(gx - _WC.road_center_x(gz)) < 18.0:
				continue
			if _WC.terrain_height(gx, gz) <= _WC.OCEAN_LEVEL + 0.8:
				continue
			grove_centers.append(Vector2(gx, gz))

		for gc in grove_centers:
			var grove_rad := rng.randf_range(24.0, 58.0)
			var members := rng.randi_range(8, 14)
			for m in range(members):
				var ang := rng.randf_range(0.0, TAU)
				var dist := sqrt(rng.randf()) * grove_rad
				var tx := gc.x + cos(ang) * dist
				var tz := gc.y + sin(ang) * dist
				if tx < origin.x + 6.0 or tx > origin.x + size_m - 6.0 or tz < origin.y + 6.0 or tz > origin.y + size_m - 6.0:
					continue
				if absf(tx - _WC.road_center_x(tz)) < 14.0:
					continue
				if not is_clear_of_landmarks.call(tx, tz, 20.0):
					continue
				var ty := _WC.terrain_height(tx, tz)
				if ty <= _WC.OCEAN_LEVEL + 0.6:
					continue
				var s_base := rng.randf_range(0.95, 1.75)
				var tilt := Basis(Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized(), rng.randf_range(0.0, 0.045))
				var b_tf := tilt * Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3(s_base, s_base * rng.randf_range(0.92, 1.18), s_base))
				var tf := Transform3D(b_tf, Vector3(tx - origin.x, ty - 0.18, tz - origin.y))
				var pick := rng.randf()
				if pick < 0.34:
					accent_trees.append(tf)
				elif pick < 0.56:
					primary_trees.append(tf)
				elif pick < 0.80:
					understory_trees.append(tf)
				else:
					shrub_clumps.append(tf)

			for gr in range(24):
				var ga := rng.randf_range(0.0, TAU)
				var gd := sqrt(rng.randf()) * (grove_rad + 14.0)
				var grx := gc.x + cos(ga) * gd
				var grz := gc.y + sin(ga) * gd
				if grx < origin.x + 4.0 or grx > origin.x + size_m - 4.0 or grz < origin.y + 4.0 or grz > origin.y + size_m - 4.0:
					continue
				if absf(grx - _WC.road_center_x(grz)) < 8.5:
					continue
				var gry := _WC.terrain_height(grx, grz)
				if gry <= _WC.OCEAN_LEVEL + 0.4:
					continue
				var gs := rng.randf_range(0.95, 1.85)
				grasses.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3(gs, gs * rng.randf_range(0.8, 1.25), gs)), Vector3(grx - origin.x, gry - 0.06, grz - origin.y)))

		var rz_step := origin.y + 20.0
		while rz_step < origin.y + size_m - 20.0:
			var rcx := _WC.road_center_x(rz_step)
			for side in [-1.0, 1.0]:
				var edge_x: float = rcx + float(side) * rng.randf_range(16.0, 38.0)
				var edge_z := rz_step + rng.randf_range(-12.0, 12.0)
				if edge_x < origin.x + 8.0 or edge_x > origin.x + size_m - 8.0 or edge_z < origin.y + 8.0 or edge_z > origin.y + size_m - 8.0:
					continue
				if not is_clear_of_landmarks.call(edge_x, edge_z, 22.0):
					continue
				var ey := _WC.terrain_height(edge_x, edge_z)
				if ey <= _WC.OCEAN_LEVEL + 0.6:
					continue
				var es := rng.randf_range(1.05, 1.80)
				var etf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3(es, es * rng.randf_range(0.94, 1.15), es)), Vector3(edge_x - origin.x, ey - 0.18, edge_z - origin.y))
				var ep := rng.randf()
				if ep < 0.45:
					accent_trees.append(etf)
				elif ep < 0.72:
					primary_trees.append(etf)
				elif ep < 0.90:
					understory_trees.append(etf)
				else:
					shrub_clumps.append(etf)
			rz_step += rng.randf_range(18.0, 28.0)

		for i in range(42):
			var bx := origin.x + rng.randf_range(12.0, size_m - 12.0)
			var bz := origin.y + rng.randf_range(12.0, size_m - 12.0)
			if absf(bx - _WC.road_center_x(bz)) < 11.5:
				continue
			if not is_clear_of_landmarks.call(bx, bz, 15.0):
				continue
			var by := _WC.terrain_height(bx, bz)
			if by <= _WC.OCEAN_LEVEL - 0.2:
				continue
			var bs := rng.randf_range(0.65, 1.85)
			boulders.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3(bs, bs * rng.randf_range(0.75, 1.15), bs * rng.randf_range(0.85, 1.2))), Vector3(bx - origin.x, by - 0.20, bz - origin.y)))

		for i in range(260):
			var gx := origin.x + rng.randf_range(6.0, size_m - 6.0)
			var gz := origin.y + rng.randf_range(6.0, size_m - 6.0)
			if absf(gx - _WC.road_center_x(gz)) < 8.5:
				continue
			var gy := _WC.terrain_height(gx, gz)
			if gy <= _WC.OCEAN_LEVEL + 0.4:
				continue
			var gs := rng.randf_range(0.9, 1.8)
			grasses.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3(gs, gs * rng.randf_range(0.8, 1.2), gs)), Vector3(gx - origin.x, gy - 0.06, gz - origin.y)))

		_scatter_multimesh_props(root, "res://assets/environments/foliage/banyan_tree_v2.glb", primary_trees, 0.0, false, 0.0)
		_scatter_multimesh_props(root, "res://assets/environments/foliage/sal_tree.glb", accent_trees, 0.0, false, 0.0)
		_scatter_multimesh_props(root, "res://assets/environments/foliage/ashoka_tree_v2.glb", understory_trees, 0.0, false, 0.0)
		_scatter_multimesh_props(root, "res://assets/environments/foliage/bamboo_clump.glb", shrub_clumps, 0.0, false, 0.0)
		_scatter_multimesh_props(root, "res://assets/environments/rocks/boulder_realistic.glb", boulders, 0.0, false, 0.0)
		_scatter_multimesh_props(root, "res://assets/environments/foliage/grass_undergrowth.glb", grasses, 0.0, false, 0.0)
		return

	var tree_count := 28 if biome in ["royal_capital", "volcanic_citadel"] else 16
	for i in range(tree_count):
		var lx := origin.x + rng.randf_range(12.0, size_m - 12.0)
		var lz := origin.y + rng.randf_range(12.0, size_m - 12.0)
		if absf(lx - _WC.road_center_x(lz)) < 16.0:
			continue
		var ly := _WC.terrain_height(lx, lz)
		if ly <= _WC.OCEAN_LEVEL + 0.6:
			continue
		var tf := Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.85, 1.45)), Vector3(lx - origin.x, ly - 0.15, lz - origin.y))
		if i % 2 == 0:
			primary_trees.append(tf)
		else:
			accent_trees.append(tf)

	for i in range(18):
		var bx := origin.x + rng.randf_range(16.0, size_m - 16.0)
		var bz := origin.y + rng.randf_range(16.0, size_m - 16.0)
		if absf(bx - _WC.road_center_x(bz)) < 12.0:
			continue
		var by := _WC.terrain_height(bx, bz)
		if by <= _WC.OCEAN_LEVEL - 0.5:
			continue
		boulders.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.75, 1.6)), Vector3(bx - origin.x, by - 0.15, bz - origin.y)))

	for i in range(60):
		var gx := origin.x + rng.randf_range(8.0, size_m - 8.0)
		var gz := origin.y + rng.randf_range(8.0, size_m - 8.0)
		if absf(gx - _WC.road_center_x(gz)) < 9.0:
			continue
		var gy := _WC.terrain_height(gx, gz)
		if gy <= _WC.OCEAN_LEVEL + 0.4:
			continue
		grasses.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.95, 1.75)), Vector3(gx - origin.x, gy - 0.05, gz - origin.y)))

	var p_glb := "res://assets/environments/foliage/banyan_tree_v2.glb"
	var a_glb := "res://assets/environments/foliage/sal_tree.glb"
	if biome == "coastal_dunes" or biome == "ocean_causeway":
		p_glb = "res://assets/environments/foliage/coconut_palm.glb"
		a_glb = "res://assets/environments/foliage/bamboo_clump.glb"
	elif biome == "volcanic_citadel":
		p_glb = "res://assets/environments/foliage/ashoka_tree_v2.glb"
		a_glb = "res://assets/environments/foliage/bamboo_clump.glb"

	_scatter_multimesh_props(root, p_glb, primary_trees, 220.0, false)
	_scatter_multimesh_props(root, a_glb, accent_trees, 200.0, false)
	_scatter_multimesh_props(root, "res://assets/environments/rocks/boulder_realistic.glb", boulders, small_end * 1.4, false, small_fade, true)
	_scatter_multimesh_props(root, "res://assets/environments/foliage/grass_undergrowth.glb", grasses, grass_end, false, grass_fade, true)


static func _scatter_multimesh_props(parent: Node3D, src_glb: String, transforms: Array[Transform3D], vis_end: float = 135.0, cast_shadows: bool = false, fade_m: float = 14.0, culled_tag: bool = false) -> void:
	if not ResourceLoader.exists(src_glb) or transforms.is_empty():
		return
	var ps := load(src_glb) as PackedScene
	if ps == null:
		return
	var proto := ps.instantiate()
	var meshes := proto.find_children("*", "MeshInstance3D", true, false)
	for m in meshes:
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi.mesh
		mm.instance_count = transforms.size()
		var local_tf := mi.transform
		for i in range(transforms.size()):
			mm.set_instance_transform(i, transforms[i] * local_tf)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var raw_m := mi.get_active_material(0)
		if raw_m is BaseMaterial3D:
			var bm := raw_m.duplicate() as BaseMaterial3D
			if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or "Leaf" in bm.resource_name or "Grass" in bm.resource_name or "Frond" in bm.resource_name:
				bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				bm.alpha_scissor_threshold = 0.42
				bm.cull_mode = BaseMaterial3D.CULL_DISABLED
			mmi.material_override = bm
		else:
			mmi.material_override = raw_m
		var eff_end := (vis_end * _vis_range_scale) if vis_end > 0.0 else 0.0
		mmi.visibility_range_end = eff_end
		mmi.visibility_range_end_margin = fade_m if eff_end > 0.0 else 0.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF if eff_end > 0.0 else GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if culled_tag:
			mmi.set_meta("m4_vis_end", eff_end)
			mmi.add_to_group("m4_range_culled")
		parent.add_child(mmi)
	proto.queue_free()


static func set_culling_enabled(root: Node, enabled: bool) -> int:
	if root == null:
		return 0
	var count := 0
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi != null and gi.has_meta("m4_vis_end"):
			gi.visibility_range_end = float(gi.get_meta("m4_vis_end", 62.0)) if enabled else 0.0
			count += 1
	return count
