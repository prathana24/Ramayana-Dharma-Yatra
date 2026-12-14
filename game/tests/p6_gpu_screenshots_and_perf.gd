extends SceneTree

const _WC := preload("res://scripts/systems/world_config.gd")

var shot_dir := "C:/Users/prart/.gemini/antigravity/brain/24594d81-3c5a-40ed-a31b-f637fbf737f8"
var repo_shot_dir := "C:/Users/prart/Downloads/Ramayana_Phase1_Claude/test_results/screenshots"


func _initialize() -> void:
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


func _sample_perf(frames: int) -> Dictionary:
	var frame_ms_arr: Array[float] = []
	var prev_t := Time.get_ticks_usec()
	for _i in range(frames):
		await process_frame
		var now_t := Time.get_ticks_usec()
		frame_ms_arr.append(float(now_t - prev_t) / 1000.0)
		prev_t = now_t
	var sum_ms := 0.0
	var peak_ms := 0.0
	for v in frame_ms_arr:
		sum_ms += v
		peak_ms = maxf(peak_ms, v)
	frame_ms_arr.sort()
	var p99_idx := clampi(int(floorf(float(frame_ms_arr.size()) * 0.99)), 0, frame_ms_arr.size() - 1)
	var avg_ms := sum_ms / float(maxi(1, frames))
	var fps := 1000.0 / maxf(0.01, avg_ms)
	var low1_fps := 1000.0 / maxf(0.01, frame_ms_arr[p99_idx])
	return {"fps": fps, "avg_ms": avg_ms, "low1_fps": low1_fps, "peak_ms": peak_ms, "eng_fps": Engine.get_frames_per_second()}


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var gm := root.get_node("Game")
	var wc := root.get_node("WorldConfig")
	var mm := root.get_node("MissionManager")
	var am := root.get_node("AchievementManager")
	var gs := root.get_node("GuidanceSystem")
	var orig_prof: Dictionary = gm.profile.duplicate(true)

	# Clear seen tutorials & ensure tracked journey mission for crisp Rama visuals
	var start_mem_mb := float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
	gm.set_character("rama")
	gm.profile["seen_mount_tutorials"] = []
	mm.reset_to_default()
	SaveManager.save_profile(gm.profile)

	# 1. Lobby Courtyard
	var menu_sc: Node = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu_sc)
	for _i in range(18):
		await process_frame
	await _save_shot("p6_01_lobby_courtyard_1080p")

	# 2. Settings Controls Reference
	menu_sc._show_tab("SETTINGS")
	await process_frame
	var sp := menu_sc._active_page_ctrl as SettingsPage
	if sp != null:
		sp._section = "Controls"
		sp._rebuild_nav()
		sp._rebuild_content()
		for _i in range(6):
			await process_frame
		await _save_shot("p6_10_settings_controls_1080p")

	# 3. Achievements Page (with sample unlocked progression)
	gm.record_mount_distance("horse", 140.0)
	am.evaluate_all()
	menu_sc._show_tab("ACHIEVEMENTS")
	for _i in range(6):
		await process_frame
	await _save_shot("p6_09_achievements_page_1080p")
	menu_sc.queue_free()
	await process_frame

	# 4. Boot Live OpenWorld on RTX 3050 Vulkan Forward+
	var ow: Node = load("res://scenes/open_world.tscn").instantiate()
	root.add_child(ow)
	for _i in range(20):
		await process_frame
	var perf_ayo := await _sample_perf(30)
	await _save_shot("p6_02_ayodhya_hud_minimap_1080p")

	# 5. Mount Horse + Show F3 Debug Overlay + First Ride Tutorial + Live Streaming Ride Perf
	var horse: MountActor = null
	for m in ow.mounts:
		if m.kind_name() == "horse":
			horse = m
			break
	var ride_ms := 0.0
	if horse != null:
		ow._has_prev_lp = false
		ow.player.global_position = horse.global_position + Vector3(1.5, 0.0, 0.0)
		await process_frame
		horse.mount(ow.player)
		ow.debug_panel.visible = true
		for _i in range(10):
			await process_frame
		await _save_shot("p6_03_horse_mount_f3_telemetry_1080p")
		ow.player.locked = false
		# Ride horse physically southward for 45 frames across chunks & sample streaming FPS!
		var t_ride_0 := Time.get_ticks_usec()
		Input.action_press("move_forward")
		Input.action_press("sprint")
		for _f in range(45):
			horse.rotation.y = 0.0
			await process_frame
		Input.action_release("move_forward")
		Input.action_release("sprint")
		ride_ms = float(Time.get_ticks_usec() - t_ride_0) / (1000.0 * 45.0)
		print("RTX 3050 PERF HORSE STREAMING: %.1f FPS (%.2f ms/frame) loaded=%d" % [1000.0 / maxf(0.1, ride_ms), ride_ms, ow.streamer.get_loaded_chunk_count()])
		horse.dismount()
		ow.debug_panel.visible = false
		if ow.tutorial_panel != null:
			ow.tutorial_panel.visible = false

	# 6. Move Camera/Hero to Panchavati Forest, Ram Setu, Lanka Citadel & Capture Region Views + GPU Perf
	mm.set_active_mission("m_journey_to_panchavati")
	var regions_to_snap := [
		["p6_04_panchavati_forest_1080p", _WC.get_landmark_pos3d("panchavati_hermitage") + Vector3(-16, 0, -28), PI * 0.92],
		["p6_05_ram_setu_causeway_1080p", _WC.get_landmark_pos3d("ram_setu_center") + Vector3(0, 0, -35), PI],
		["p6_06_lanka_citadel_1080p", Vector3(0, 0, 5940), PI],
	]
	var region_perfs := {}
	for spec in regions_to_snap:
		var sname: String = spec[0]
		var target_lp: Vector3 = spec[1]
		var snap_yaw: float = float(spec[2])
		target_lp.y = maxf(_WC.terrain_height(target_lp.x, target_lp.z), 0.2) + 0.45
		ow.hud._toast_queue.clear()
		ow.hud._toast_active = false
		if ow.hud._toast_card != null:
			ow.hud._toast_card.visible = false
		wc.reset_origin(target_lp)
		ow.streamer.initialize_open_world(ow.chunks_root)
		for ch in ow.chunks_root.get_children():
			ch.queue_free()
		ow.streamer.ensure_immediate_chunk_sync(target_lp)
		ow._has_prev_lp = false
		ow.player.global_position = wc.to_engine(target_lp)
		ow._prev_logical_pos = target_lp
		ow.player.yaw = snap_yaw
		ow.player._target_yaw = snap_yaw
		# Let async streamer populate surrounding chunks (forest, river, fortress towers) before perf & snap
		for _w in range(90):
			await physics_frame
			var pqueue: Variant = ow.streamer.get("_pending")
			if pqueue is Array and (pqueue as Array).is_empty() and ow.streamer.get_loaded_chunk_count() >= 9 and _w >= 18:
				break
		for _i in range(12):
			await process_frame
		var pdict := await _sample_perf(30)
		region_perfs[sname] = pdict
		await _save_shot(sname)

	# 7. World Map Full-Screen Modal [M]
	ow.hud.toggle_world_map(true)
	var wmv: Control = ow.hud.get_world_map_modal()
	if wmv != null:
		var wmv_canvas: Variant = wmv.get("canvas")
		if wmv_canvas != null and wmv_canvas.has_method("reset_view"):
			wmv_canvas.reset_view()
	for _i in range(8):
		await process_frame
	await _save_shot("p6_07_world_map_1080p")
	ow.hud.toggle_world_map(false)

	# 8. Mission Journal Modal [J]
	ow.hud.toggle_journal(true)
	var jm: MissionJournalModal = ow.hud.get_journal_modal()
	if jm != null:
		jm._filter = "active"
		jm._selected_id = "m_journey_to_panchavati"
		jm.refresh_journal()
	for _i in range(6):
		await process_frame
	await _save_shot("p6_08_mission_journal_1080p")
	ow.hud.toggle_journal(false)

	# 9. Demo Shortcut Menu [F5]
	ow._toggle_demo_menu(true)
	for _i in range(4):
		await process_frame
	await _save_shot("stage_a_f5_demo_menu_1080p")
	ow._toggle_demo_menu(false)

	# Write perf summary to test_results/gpu_perf_report.txt
	var end_mem_mb := float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
	var perf_path := "C:/Users/prart/Downloads/Ramayana_Phase1_Claude/test_results/gpu_perf_report.txt"
	var pf := FileAccess.open(perf_path, FileAccess.WRITE)
	if pf != null:
		var txt := "RTX 3050 1920x1080 VULKAN FORWARD+ BENCHMARK\n"
		txt += "Ayodhya:     %.1f FPS (avg %.2f ms, 1%% low %.1f FPS, peak %.2f ms)\n" % [float(perf_ayo["fps"]), float(perf_ayo["avg_ms"]), float(perf_ayo["low1_fps"]), float(perf_ayo["peak_ms"])]
		if ride_ms > 0.0:
			txt += "Horse Stream: %.1f FPS (%.2f ms/frame)\n" % [1000.0 / maxf(0.1, ride_ms), ride_ms]
		for k in region_perfs.keys():
			var d: Dictionary = region_perfs[k]
			txt += "%s: %.1f FPS (avg %.2f ms, 1%% low %.1f FPS, peak %.2f ms)\n" % [k, float(d["fps"]), float(d["avg_ms"]), float(d["low1_fps"]), float(d["peak_ms"])]
		txt += "Chunk Commit Avg / Max: %.2f ms / %.2f ms (%d commits)\n" % [ow.streamer.get_avg_chunk_load_ms(), ow.streamer.max_commit_ms, ow.streamer.commits_count]
		txt += "Static Memory: %.1f MB -> %.1f MB (Growth %+.1f MB)\n" % [start_mem_mb, end_mem_mb, end_mem_mb - start_mem_mb]
		pf.store_string(txt)
		pf.close()
		print(txt)

	ow.queue_free()
	await process_frame
	mm.reset_to_default()
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
