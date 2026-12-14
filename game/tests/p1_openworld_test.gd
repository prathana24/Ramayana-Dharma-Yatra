extends SceneTree

const _WC := preload("res://scripts/systems/world_config.gd")

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PRIORITY 1 OPENWORLD TEST: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var gm := root.get_node("Game")
	var wc := root.get_node("WorldConfig")
	var orig_prof: Dictionary = gm.profile.duplicate(true)

	# 1. Zero-gap, zero-overlap region tiling across entire 12km x 20km world
	var gaps := 0
	var overlaps := 0
	for z in range(-9800, 9900, 400):
		for x in range(-5800, 5900, 800):
			var p2 := Vector2(float(x), float(z))
			var matches := 0
			for r in _WC.REGIONS:
				if (r["rect"] as Rect2).has_point(p2):
					matches += 1
			if matches == 0:
				gaps += 1
			elif matches > 1:
				overlaps += 1
	check(gaps == 0, "WorldConfig REGIONS have zero gaps across 12km x 20km (gaps=%d)" % gaps)
	check(overlaps == 0, "WorldConfig REGIONS have zero overlaps (overlaps=%d)" % overlaps)

	# 2. Coordinate round-trip < 1.0 m for all landmarks & scenes
	var max_err := 0.0
	for lm in _WC.LANDMARKS:
		var wp: Vector2 = lm["world_pos"]
		var sc_pos := WorldMapData.world_to_scene_xz("OpenWorld", wp)
		var back := WorldMapData.scene_to_world_xz("OpenWorld", sc_pos)
		max_err = maxf(max_err, wp.distance_to(back))
	check(max_err < 0.05, "WorldMapData 1:1 OpenWorld round-trip accuracy < 1m (max=%.4fm)" % max_err)

	# 3. Legacy v2 Save Migration -> v3 OpenWorld Lanka coords
	SaveManager.clear_save()
	var f := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"version": 2,
			"map_name": "Lanka",
			"dharma": 12,
			"player_hp": 77.0,
			"player_pos": [42.0, 1.0, 18.0],
		}))
		f.close()
	var migrated := SaveManager.load_game()
	check(int(migrated.get("save_version", 0)) == 3, "Legacy v2 save migrates cleanly to save_version=3")
	check(str(migrated.get("region_id", "")) == "lanka", "Legacy Lanka v2 save maps into Lanka region (got=%s)" % str(migrated.get("region_id", "")))
	SaveManager.clear_save()

	# 4. Boot real OpenWorld scene at Ayodhya
	var ow_scene: PackedScene = load("res://scenes/open_world.tscn")
	check(ow_scene != null, "res://scenes/open_world.tscn loads")
	var ow: Node = ow_scene.instantiate()
	root.add_child(ow)
	await process_frame
	await process_frame
	check(ow.player != null and ow.streamer != null, "OpenWorld spawned Player & WorldStreamer")
	check(ow.streamer.get_loaded_chunk_count() >= 9, "Initial synchronous chunk ring loaded (>=9 chunks, got=%d)" % ow.streamer.get_loaded_chunk_count())
	check(ow.hud != null and ow.hud.get_minimap() != null, "OpenWorld HUD & Minimap active")

	# 5. Minimap FIXED North-Up lock
	var mm: MinimapWidget = ow.hud.get_minimap()
	mm.toggle_north_up()
	check(mm.north_up == true, "MinimapWidget stays FIXED North-Up per blueprint")

	# 6. F3 Debug Telemetry Toggle
	check(ow.debug_panel != null and not ow.debug_panel.visible, "F3 debug overlay hidden by default")
	ow.debug_panel.visible = true
	await process_frame
	check("F3 OPEN-WORLD TELEMETRY" in ow.debug_label.text, "F3 telemetry overlay renders logical/engine/chunk metrics")

	# 7. Floating-origin shift preservation check (> 2000m walk delta cleanly preserves logical_pos)
	ow.player.global_position += Vector3(0.0, 0.0, 2250.0) # Simulate crossing threshold
	var expected_lp: Vector3 = wc.to_logical(ow.player.global_position)
	expected_lp.y = maxf(_WC.terrain_height(expected_lp.x, expected_lp.z), 0.0) + 0.35
	ow.player.global_position.y = wc.to_engine(expected_lp).y
	ow.streamer.ensure_immediate_chunk_sync(expected_lp)
	ow._perform_floating_origin_shift(ow.player.global_position)
	var after_shift_lp: Vector3 = wc.to_logical(ow.player.global_position)
	check(wc.origin_shifts_count >= 1, "Floating-origin shift executed when > 2000m")
	check(absf(ow.player.global_position.z) < 600.0, "Engine Z coordinate re-centered near origin (z=%.1f)" % ow.player.global_position.z)
	check(Vector2(after_shift_lp.x, after_shift_lp.z).distance_to(Vector2(expected_lp.x, expected_lp.z)) < 0.01, "Floating-origin shift preserves logical XZ with < 0.01m error")

	# 8. Natural Boundary Pushback check (Himalayas & Deep Ocean)
	var him_b := _WC.check_boundary_pushback(0.0, -8600.0)
	check(bool(him_b["blocked"]) and Vector2(him_b["push_dir"]).y > 0.5, "Northern Himalayan boundary blocks with southward pushback")
	var sea_b := _WC.check_boundary_pushback(2400.0, 3600.0)
	check(bool(sea_b["blocked"]), "Palk Strait deep water blocks without reset/teleport")
	var bridge_b := _WC.check_boundary_pushback(0.0, 3600.0)
	check(not bool(bridge_b["blocked"]), "Ram Setu causeway at (0, 3600) remains walkable")

	# 9. Walkable Lanka Save-Reload Preservation Check
	var lanka_pos := _WC.get_landmark_pos3d("ashoka_vatika")
	lanka_pos.y = _WC.terrain_height(lanka_pos.x, lanka_pos.z) + 0.45
	ow.streamer.ensure_immediate_chunk_sync(lanka_pos)
	ow.player.global_position = wc.to_engine(lanka_pos)
	wc.logical_player_pos = lanka_pos
	ow.save_current_progress(false)
	ow.queue_free()
	await process_frame

	var loaded := SaveManager.load_game()
	check(str(loaded.get("region_id", "")) == "lanka", "Saved Lanka region persists accurately")
	var larr: Array = loaded.get("logical_pos", [])
	var reloaded_v := Vector3(float(larr[0]), float(larr[1]), float(larr[2])) if larr.size() >= 3 else Vector3.ZERO
	check(reloaded_v.distance_to(lanka_pos) < 0.1, "Lanka saved logical_pos reloads with < 0.1m error")

	# Re-instantiate OpenWorld directly from pending_spawn_logical (simulating Continue)
	gm.pending_spawn_logical = reloaded_v
	gm.pending_save_data = loaded
	var ow2: Node = ow_scene.instantiate()
	root.add_child(ow2)
	await process_frame
	await process_frame
	var spawn_back: Vector3 = wc.to_logical(ow2.player.global_position)
	check(Vector2(spawn_back.x, spawn_back.z).distance_to(Vector2(lanka_pos.x, lanka_pos.z)) < 0.1, "Continue spawns hero at exact Lanka Ashoka Vatika coordinates")
	check(_WC.get_region_at_logical(spawn_back).get("id") == "lanka", "Continue spawns hero inside lanka region")

	# 10. Verify chunk NavigationRegion3D + EnemyActor NavigationAgent3D across chunks
	var has_nav := false
	for ch in ow2.chunks_root.get_children():
		if ch.find_children("*", "NavigationRegion3D", true, false).size() > 0:
			has_nav = true
			break
	check(has_nav, "Streamed chunks expose baked NavigationRegion3D for AI pathfinding")
	if ow2.enemies.size() > 0 and is_instance_valid(ow2.enemies[0]):
		var ea0: EnemyActor = ow2.enemies[0]
		check(ea0.nav_agent != null and ea0.max_leash_m >= 30.0, "EnemyActor uses NavigationAgent3D with home leash cap")
	ow2.queue_free()
	await process_frame

	SaveManager.clear_save()
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
