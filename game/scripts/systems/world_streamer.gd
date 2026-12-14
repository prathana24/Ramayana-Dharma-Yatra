class_name WorldStreamer
extends Node

## Manages continuous 512 m chunk-based open-world streaming with load/preload/unload hysteresis,
## WorkerThreadPool async mesh preparation, frame-budgeted instantiation, floating-origin shifting,
## legacy scene border preloading, and MultiMesh environment utilities.

signal region_entered(region_id: String, region_data: Dictionary)
signal chunk_loaded(cx: int, cz: int)
signal chunk_unloaded(cx: int, cz: int)

const _WCB := preload("res://scripts/systems/world_chunk_builder.gd")

const MAX_BUILDS_PER_FRAME := 1
const MAX_PREP_PER_FRAME := 2

var chunks_root: Node3D
var loaded_chunks: Dictionary = {}   # Vector2i -> Node3D
var _pending_data: Dictionary = {}   # Vector2i -> Dictionary (computed in worker thread)
var _building_keys: Dictionary = {}  # Vector2i -> int (WorkerThreadPool task id)
var _build_queue: Array[Vector2i] = []
var _last_region_id := ""
var commits_count := 0
var total_commit_ms := 0.0
var max_commit_ms := 0.0
var last_commit_ms := 0.0
var streaming_miss_count := 0
var did_commit_this_frame := false

# Legacy single-scene transition compatibility fields
var _loading_path := ""
var _transitioning := false


func initialize_open_world(world_root: Node3D) -> void:
	chunks_root = world_root
	loaded_chunks.clear()
	_pending_data.clear()
	_building_keys.clear()
	_build_queue.clear()
	_last_region_id = ""
	# Warm critical GLBs so chunk prop instantiation adds minimal hitching
	for res_p in [
		"res://assets/environments/foliage/banyan_tree_v2.glb",
		"res://assets/environments/foliage/sal_tree.glb",
		"res://assets/environments/foliage/ashoka_tree_v2.glb",
		"res://assets/environments/foliage/coconut_palm.glb",
		"res://assets/environments/foliage/bamboo_clump.glb",
		"res://assets/environments/foliage/grass_undergrowth.glb",
		"res://assets/environments/rocks/boulder_realistic.glb",
		"res://assets/environments/rocks/setu_reef_boulder.glb",
		"res://assets/environments/rocks/granite_cliff_formation.glb",
	]:
		if DisplayServer.get_name() != "headless" and ResourceLoader.exists(res_p):
			ResourceLoader.load_threaded_request(res_p)


func ensure_immediate_chunk_sync(logical_pos: Vector3) -> void:
	if chunks_root == null:
		return
	var c := WorldConfig.world_to_chunk(logical_pos.x, logical_pos.z)
	for dz in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var k := Vector2i(c.x + dx, c.y + dz)
			if not _chunk_in_world(k) or loaded_chunks.has(k):
				continue
			var data: Dictionary = _pending_data.get(k, {})
			if data.is_empty():
				data = _WCB.compute_chunk_mesh_data(k.x, k.y)
			_commit_chunk_from_data(k, data)


func update_streaming(logical_pos: Vector3, player_vel: Vector3, hud_ref = null) -> void:
	if chunks_root == null:
		return
	did_commit_this_frame = false

	# 1. Guarantee ground collision under & immediately ahead of player before step!
	var lead_pos := logical_pos + Vector3(player_vel.x, 0.0, player_vel.z).limit_length(40.0) * 1.5
	if not has_collision_at(logical_pos.x, logical_pos.z):
		streaming_miss_count += 1
	ensure_chunk_ready_if_missing(logical_pos)
	ensure_chunk_ready_if_missing(lead_pos)

	# 2. Region transition detection by spatial coordinate bounds (zero portals/scene switches)
	var reg := WorldConfig.get_region_at_logical(logical_pos)
	var rid := str(reg.get("id", ""))
	if rid != "" and rid != _last_region_id:
		_last_region_id = rid
		region_entered.emit(rid, reg)
		if rid != "himalayan_frontier":
			CampaignManager.discover_region(rid, hud_ref)

	# 3. Determine preload / load / unload rings with 512 m hysteresis
	var p2 := Vector2(logical_pos.x, logical_pos.z)
	var ahead_p2 := p2 + Vector2(player_vel.x, player_vel.z).normalized() * 384.0 if Vector2(player_vel.x, player_vel.z).length() > 1.0 else p2
	var center_c := WorldConfig.world_to_chunk(p2.x, p2.y)
	var span := ceili(WorldConfig.PRELOAD_RADIUS / WorldConfig.CHUNK_SIZE) + 1

	for dz in range(-span, span + 1):
		for dx in range(-span, span + 1):
			var k := Vector2i(center_c.x + dx, center_c.y + dz)
			if not _chunk_in_world(k):
				continue
			var c_center := WorldConfig.chunk_origin_xz(k.x, k.y) + Vector2.ONE * (WorldConfig.CHUNK_SIZE * 0.5)
			var d := minf(c_center.distance_to(p2), c_center.distance_to(ahead_p2))
			if d <= WorldConfig.PRELOAD_RADIUS and not loaded_chunks.has(k) and not _pending_data.has(k) and not _building_keys.has(k):
				_schedule_async_compute(k)
			if d <= WorldConfig.LOAD_RADIUS and not loaded_chunks.has(k) and not (k in _build_queue):
				_build_queue.append(k)

	# 4. Sort build queue nearest first & instantiate max MAX_BUILDS_PER_FRAME
	if not _build_queue.is_empty():
		_build_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			var da := (WorldConfig.chunk_origin_xz(a.x, a.y) + Vector2.ONE * 256.0).distance_squared_to(p2)
			var db := (WorldConfig.chunk_origin_xz(b.x, b.y) + Vector2.ONE * 256.0).distance_squared_to(p2)
			return da < db
		)
		var built := 0
		var rem: Array[Vector2i] = []
		for k in _build_queue:
			if built < MAX_BUILDS_PER_FRAME and _pending_data.has(k):
				var data: Dictionary = _pending_data[k]
				_pending_data.erase(k)
				_commit_chunk_from_data(k, data)
				built += 1
			else:
				rem.append(k)
		_build_queue = rem

	# 5. Unload distant chunks beyond hysteresis UNLOAD_RADIUS (cleanly free GPU/Physics resources!)
	var to_unload: Array[Vector2i] = []
	for k in loaded_chunks.keys():
		var c_center := WorldConfig.chunk_origin_xz(k.x, k.y) + Vector2.ONE * (WorldConfig.CHUNK_SIZE * 0.5)
		if c_center.distance_to(p2) > WorldConfig.UNLOAD_RADIUS:
			to_unload.append(k)
	for k in to_unload:
		var node: Node = loaded_chunks[k]
		loaded_chunks.erase(k)
		if is_instance_valid(node):
			node.queue_free()
		chunk_unloaded.emit(k.x, k.y)


func ensure_chunk_ready_if_missing(logical_pos: Vector3) -> void:
	var k := WorldConfig.world_to_chunk(logical_pos.x, logical_pos.z)
	if not _chunk_in_world(k) or loaded_chunks.has(k):
		return
	var data: Dictionary = _pending_data.get(k, {})
	if data.is_empty():
		data = _WCB.compute_chunk_mesh_data(k.x, k.y)
	else:
		_pending_data.erase(k)
	_commit_chunk_from_data(k, data)


func has_collision_at(lx: float, lz: float) -> bool:
	return loaded_chunks.has(WorldConfig.world_to_chunk(lx, lz))


func get_loaded_chunk_count() -> int:
	return loaded_chunks.size()


func get_pending_chunk_count() -> int:
	return _building_keys.size() + _pending_data.size() + _build_queue.size()


func shift_active_chunks(delta_shift: Vector3) -> void:
	for k in loaded_chunks.keys():
		var cnode: Node3D = loaded_chunks[k]
		if is_instance_valid(cnode):
			cnode.position -= delta_shift
			cnode.force_update_transform()
			for ch in cnode.get_children():
				if ch is StaticBody3D:
					var sb := ch as StaticBody3D
					sb.force_update_transform()
					PhysicsServer3D.body_set_state(sb.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, sb.global_transform)


func _chunk_in_world(k: Vector2i) -> bool:
	var c_orig := WorldConfig.chunk_origin_xz(k.x, k.y)
	return Rect2(
		WorldConfig.WORLD_RECT.position - Vector2.ONE * WorldConfig.CHUNK_SIZE,
		WorldConfig.WORLD_RECT.size + Vector2.ONE * (WorldConfig.CHUNK_SIZE * 2.0)
	).has_point(c_orig)


func _schedule_async_compute(k: Vector2i) -> void:
	if DisplayServer.get_name() == "headless":
		_pending_data[k] = _WCB.compute_chunk_mesh_data(k.x, k.y)
		return
	var tid := WorkerThreadPool.add_task(func():
		var res: Dictionary = _WCB.compute_chunk_mesh_data(k.x, k.y)
		call_deferred("_on_worker_chunk_ready", k, res)
	)
	_building_keys[k] = tid


func _on_worker_chunk_ready(k: Vector2i, res: Dictionary) -> void:
	_building_keys.erase(k)
	if not loaded_chunks.has(k):
		_pending_data[k] = res


func get_avg_chunk_load_ms() -> float:
	return total_commit_ms / float(maxi(1, commits_count))


func _commit_chunk_from_data(k: Vector2i, data: Dictionary) -> void:
	if loaded_chunks.has(k) or chunks_root == null:
		return
	var t0 := Time.get_ticks_usec()
	_build_queue.erase(k)
	var node: Node3D = _WCB.instantiate_chunk_node(data, WorldConfig.origin_offset)
	chunks_root.add_child(node)
	loaded_chunks[k] = node
	last_commit_ms = float(Time.get_ticks_usec() - t0) / 1000.0
	commits_count += 1
	total_commit_ms += last_commit_ms
	max_commit_ms = maxf(max_commit_ms, last_commit_ms)
	did_commit_this_frame = true
	chunk_loaded.emit(k.x, k.y)


# --- Legacy Single-Scene Compatibility APIs Preserved for Existing Region Tests ---

func preload_region(scene_path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _loading_path == scene_path or scene_path == "":
		return
	if ResourceLoader.exists(scene_path):
		_loading_path = scene_path
		ResourceLoader.load_threaded_request(scene_path)


func traverse_to_region(map_name: String, entry_tag: String, player_ref = null, hud_ref = null) -> void:
	if _transitioning:
		return
	_transitioning = true
	var gnode := get_node_or_null("/root/Game")
	if gnode == null:
		_transitioning = false
		return

	CampaignManager.pending_entry_tag = entry_tag
	if player_ref != null and player_ref.has_method("get_mount_kind"):
		CampaignManager.pending_mount_kind = player_ref.get_mount_kind()
	else:
		CampaignManager.pending_mount_kind = ""

	var reg_id := "ayodhya"
	match map_name:
		"Vanavas": reg_id = "vanavas"
		"Ram Setu": reg_id = "ram_setu"
		"Lanka": reg_id = "lanka"
	CampaignManager.discover_region(reg_id, hud_ref)

	var path := str(gnode.MAPS.get(map_name, ""))
	if path == "" or not ResourceLoader.exists(path):
		_transitioning = false
		return

	if hud_ref != null and hud_ref.has_method("toast"):
		hud_ref.toast("Entering %s..." % map_name, 1.5)

	SaveManager.save_game({
		"map_name": map_name,
		"dharma": gnode.dharma,
		"player_hp": player_ref.hp if player_ref != null else 100.0,
		"entry_tag": entry_tag,
		"selected_character": gnode.selected_character,
	})

	if _loading_path == path:
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var packed := ResourceLoader.load_threaded_get(path) as PackedScene
			if packed != null:
				get_tree().paused = false
				get_tree().change_scene_to_packed(packed)
				return
	gnode.go(map_name)


static func apply_distance_culling(node: Node3D, begin_m: float = 0.0, end_m: float = 115.0) -> void:
	for mi in node.find_children("*", "GeometryInstance3D", true, false):
		var gi := mi as GeometryInstance3D
		if gi != null:
			gi.visibility_range_begin = begin_m
			gi.visibility_range_end = end_m
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


static func add_box_occluder(parent: Node, pos: Vector3, size: Vector3) -> void:
	var occ := OccluderInstance3D.new()
	var box := BoxOccluder3D.new()
	box.size = size
	occ.occluder = box
	occ.position = pos
	parent.add_child(occ)


static func scatter_multimesh_props(parent: Node3D, src_glb: String, transforms: Array[Transform3D], vis_end: float = 135.0, cast_shadows: bool = false) -> void:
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
		mmi.visibility_range_end = vis_end
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)
	proto.queue_free()
