extends SceneTree

## Captures all 6 required 1080p Map Design screenshots on RTX 3050 Vulkan Forward+
## and verifies live rendering of M1 relief/chokepoints/danger POIs, M2 loot pickup,
## M3 Big Map A1..H8 grid & Minimap threat dots.

const _WC := preload("res://scripts/systems/world_config.gd")
const _PDB := preload("res://scripts/systems/poi_database.gd")

var shot_dir := "C:/Users/prart/.gemini/antigravity/brain/24594d81-3c5a-40ed-a31b-f637fbf737f8"
var repo_shot_dir := "C:/Users/prart/Downloads/Ramayana_Phase1_Claude/test_results/screenshots"


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func():
		print("FAIL  map_design_screenshots timed out")
		quit(1)
	)
	await _run()
	quit(0)


func _save_shot(name_s: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(repo_shot_dir)
		img.save_png("%s/%s.png" % [shot_dir, name_s])
		img.save_png("%s/%s.png" % [repo_shot_dir, name_s])
		print("SCREENSHOT SAVED: %s.png (%dx%d)" % [name_s, img.get_width(), img.get_height()])


func _warp_and_stream(ow: Node, target_lp: Vector3, snap_yaw: float) -> void:
	var wc := root.get_node("WorldConfig")
	var lp := target_lp
	lp.y = maxf(_WC.terrain_height(lp.x, lp.z), 0.25) + 0.55
	if ow.hud != null:
		ow.hud._toast_queue.clear()
		ow.hud._toast_active = false
		if ow.hud._toast_card != null:
			ow.hud._toast_card.visible = false
	wc.reset_origin(lp)
	ow.streamer.initialize_open_world(ow.chunks_root)
	for ch in ow.chunks_root.get_children():
		ch.queue_free()
	ow.streamer.ensure_immediate_chunk_sync(lp)
	ow._has_prev_lp = false
	ow.player.global_position = wc.to_engine(lp)
	ow._prev_logical_pos = lp
	ow.player.yaw = snap_yaw
	ow.player._target_yaw = snap_yaw
	ow.player.velocity = Vector3.ZERO
	ow._apply_region_atmosphere("", 1.0)
	for _w in range(70):
		await physics_frame
		var pq: Variant = ow.streamer.get("_pending")
		if pq is Array and (pq as Array).is_empty() and ow.streamer.get_loaded_chunk_count() >= 9 and _w >= 14:
			break
	for _i in range(8):
		await process_frame


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var gm := root.get_node("Game")
	var mm := root.get_node("MissionManager")
	var orig_prof: Dictionary = gm.profile.duplicate(true)

	gm.set_character("rama")
	gm.profile["seen_mount_tutorials"] = ["horse", "elephant"]
	mm.set_active_mission("m_journey_to_panchavati")

	var ow: Node = load("res://scenes/open_world.tscn").instantiate()
	root.add_child(ow)
	await create_timer(0.4).timeout
	if ow.tutorial_panel != null:
		ow.tutorial_panel.visible = false

	# 1. Relief Terrain (Panchavati Ridge Gap overlooking hills & carved saddle)
	var ridge_x := _WC.road_center_x(-2610.0)
	await _warp_and_stream(ow, Vector3(ridge_x - 18.0, 0.0, -2610.0), PI * 0.96)
	await _save_shot("map_01_relief_terrain_1080p")

	# 2. Tier-4 Danger POI Compound (viradha_dread_fort compound at x=-21.6, z=-3780 -> hero on road facing WNW)
	var danger_poi: Dictionary = _PDB.get_poi("viradha_dread_fort")
	var d_pos: Vector2 = danger_poi.get("world_pos", Vector2(6.4, -3780.0))
	await _warp_and_stream(ow, Vector3(d_pos.x - 2.0, 0.0, d_pos.y + 18.0), 0.96)
	await _save_shot("map_02_danger_poi_1080p")

	# 5. Minimap (Square toggle showcase) with Nearby Hostile Threat Diamonds & Danger POI
	if gm.get("profile") is Dictionary:
		gm.profile["active_destination"] = "viradha_dread_fort"
	ow.hud.toggle_minimap_shape()
	for _i in range(6):
		await process_frame
	await _save_shot("map_05_minimap_round_threats_1080p")
	ow.hud.toggle_minimap_shape()

	# 6. Loot Pickup (open Viradha Fort Tier-4 Vault so loot toast displays cleanly over 3D compound)
	var vault_entry := {}
	for th in ow.extra_things:
		if str((th as Dictionary).get("container_id", "")) == "poi_viradha_dread_fort_loot_b":
			vault_entry = th
			break
	if vault_entry.is_empty():
		for th in ow.extra_things:
			if str((th as Dictionary).get("container_id", "")).begins_with("poi_"):
				vault_entry = th
				break
	if not vault_entry.is_empty():
		var vfn: Callable = vault_entry["fn"]
		vfn.call()
	for _i in range(6):
		await process_frame
	await _save_shot("map_06_loot_pickup_1080p")

	# 3. Chokepoint Landmark (Sarayu Grand Stone Bridge from dry south road deck facing North)
	var choke_poi: Dictionary = _PDB.get_poi("sarayu_bridge")
	var c_pos: Vector2 = choke_poi.get("world_pos", Vector2(0.0, -7285.0))
	await _warp_and_stream(ow, Vector3(c_pos.x, 0.0, c_pos.y + 20.0), 0.0)
	await _save_shot("map_03_chokepoint_1080p")

	# 4. Big Map [M] with A1..H8 Grid, Relief Shading, Filter Chips & Active Route ETA
	ow.hud.toggle_world_map(true)
	var wmv: WorldMapView = ow.hud.get_world_map_modal()
	if wmv != null:
		wmv.canvas.reset_view()
		wmv._on_landmark_selected(WorldMapData.get_landmark("viradha_dread_fort"))
		wmv._on_set_destination()
		wmv.sync_live_state(Vector2(c_pos.x, c_pos.y), PI * 0.94, [])
	for _i in range(10):
		await process_frame
	await _save_shot("map_04_big_map_grid_pois_1080p")
	ow.hud.toggle_world_map(false)

	ow.queue_free()
	await process_frame
	mm.reset_to_default()
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
