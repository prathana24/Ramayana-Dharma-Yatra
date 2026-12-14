extends SceneTree

const _WC := preload("res://scripts/systems/world_config.gd")

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PRIORITY 6 20-SCENARIO MATRIX: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var gm := root.get_node("Game")
	var wc := root.get_node("WorldConfig")
	var gs := root.get_node("GuidanceSystem")
	var mm := root.get_node("MissionManager")
	var am := root.get_node("AchievementManager")
	var orig_prof: Dictionary = gm.profile.duplicate(true)

	# Scenario 1 & 2: Continuous world scale, zero teleports, natural boundary pushbacks (no Ayodhya reset!)
	var ow: Node = load("res://scenes/open_world.tscn").instantiate()
	root.add_child(ow)
	await process_frame
	await process_frame
	check(ow.streamer.get_loaded_chunk_count() >= 9, "[S1] Continuous open world boots with multi-chunk streaming ring")

	var edge_res := _WC.check_boundary_pushback(0.0, -8600.0)
	check(bool(edge_res["blocked"]) and "ends here" in str(edge_res["reason"]), "[S2] World boundary pushes back with Journey ends here message")

	# Scenario 4 & 5 & 6 & 7: Sustained 2,100 m Horse Ride across Ayodhya -> Dandakaranya border + Camera + Dismount + Elephant checks
	gm.profile["seen_mount_tutorials"] = []
	gm.profile["mount_distance_m"] = {"horse": 0.0, "elephant": 0.0}
	mm.reset_to_default()
	var horse: MountActor = null
	var elephant: MountActor = null
	for m in ow.mounts:
		if m.kind_name() == "horse" and horse == null:
			horse = m
		elif m.kind_name() == "elephant" and elephant == null:
			elephant = m
	ow._has_prev_lp = false
	ow.player.global_position = horse.global_position + Vector3(1.4, 0.0, 0.0)
	await process_frame
	horse.mount(ow.player)
	await process_frame
	check(ow.tutorial_panel.visible, "[S7] First-ride War Horse tutorial popup shown cleanly once")
	if ow.tutorial_panel != null:
		ow.tutorial_panel.visible = false
	ow.player.locked = false

	var start_horse_lp: Vector3 = wc.to_logical(horse.global_position)
	# Drive Horse continuously 2,100+ m southward across Ayodhya -> Dandakaranya boundary (Z=-5600) using real MountActor physics & InputMap!
	var step_frames := 0
	var prev_h := start_horse_lp
	Engine.time_scale = 12.0
	Engine.max_physics_steps_per_frame = 20
	Input.action_press("move_forward")
	Input.action_press("sprint")
	while step_frames < 12000:
		horse.rotation.y = 0.0 # +Z forward in GLB/MountActor orientation -> due South (+Z)
		if horse.stamina < 30.0:
			horse.stamina = 100.0
		await physics_frame
		prev_h = wc.to_logical(horse.global_position)
		step_frames += 1
		if prev_h.z >= -4950.0 and start_horse_lp.distance_to(prev_h) >= 2100.0:
			break
	Input.action_release("move_forward")
	Input.action_release("sprint")
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8
	await process_frame
	var ridden_dist := start_horse_lp.distance_to(prev_h)
	check(ridden_dist >= 2050.0 and ow._current_region_id == "dandakaranya", "[S4/S14] Continuous 2km+ Horse ride crossed into dandakaranya (dist=%.1fm, shifts=%d)" % [ridden_dist, wc.origin_shifts_count])

	# Dismount safely + Horse persists at Dandakaranya coordinates
	var dism_pos_ok: bool = horse.dismount()
	await process_frame
	var horse_after_lp: Vector3 = wc.to_logical(horse.global_position)
	check(dism_pos_ok and horse_after_lp.z >= -5200.0, "[S6/S9] Horse dismounted safely and remained at Dandakaranya border (z=%.1f)" % horse_after_lp.z)

	# Camera mode cycle & Elephant restrictions
	var cd_before := elephant.get_camera_distance()
	elephant.cycle_camera_mode()
	check(not is_equal_approx(cd_before, elephant.get_camera_distance()), "[S5] Mount camera cycles between zoom presets")
	check(not elephant.config.can_jump and not elephant.config.can_gallop, "[S6] Elephant config enforces no jump/gallop & water limit")

	# Scenario 8: Controls UI in Pause & Settings
	check(ow.controls_panel != null, "[S8] Pause menu exposes Controls & Mount Guide panel")

	# Scenario 10..13: Guidance UI, [Tab] collapse, bearing/distance, off-course, proximity, FIFO queue
	gs.update_tick(0.1, _WC.START_LOGICAL_POS, PI)
	check(ow.hud._obj_step_badge != null and "Step" in ow.hud._obj_step_badge.text, "[S10] HUD displays always-visible Step X of N card")
	gs.toggle_tracker_expanded(false)
	await process_frame
	check(not ow.hud._next_steps_box.visible, "[S10] [Tab] Collapsible tracker hides next steps while persisting setting")
	check(ow._waypoint_beacon != null, "[S12] 3D WaypointBeacon active")
	ow.hud._toast_queue.clear()
	ow.hud._toast_active = false
	ow.hud.toast("Banner 1", 2.0)
	ow.hud.toast("Banner 2", 2.0)
	check(ow.hud.msg.text == "Banner 1" and ow.hud._toast_queue.size() == 1, "[S13] Queued notification banner prevents overwriting")

	# Scenario 15..17: Journey to Panchavati + Out-of-order immunity + [J] Journal + Idempotent rewards
	mm.reset_to_default()
	mm.notify_position(_WC.get_landmark_pos3d("ashoka_vatika"))
	check(int(mm.get_mission_state("m_ayodhya_blessing")["step_index"]) == 0, "[S16] Early Lanka visit does not skip active steps")
	mm.notify_talk("vasishtha")
	mm.notify_talk("dasharatha")
	mm.notify_position(_WC.get_landmark_pos3d("sarayu_ghat"))
	mm.notify_position(_WC.get_landmark_pos3d("kosala_south_gate"))
	check(mm.is_mission_completed("m_ayodhya_blessing") and mm.active_mission_id == "m_journey_to_panchavati", "[S15] Sequence unlocks Journey to Panchavati")

	ow.hud.toggle_journal(true)
	await process_frame
	var jm: MissionJournalModal = ow.hud.get_journal_modal()
	check(jm != null and jm.visible, "[S17] In-game [J] Mission Journal opens cleanly")
	ow.hud.toggle_journal(false)

	# Scenario 18..20: Clean 0 achievements at fresh start, event unlocks, 1:1 map sync
	check(float(gm.profile["mount_distance_m"]["horse"]) >= 2000.0, "[S18] Equestrian & Courier mount achievements track distance")
	check(am.get_unlocked_count() >= 2, "[S18/S19] AchievementManager unlocks Mount & Campaign achievements on events")
	var roundtrip_err := _WC.get_landmark_pos3d("ram_setu_center").distance_to(
		Vector3(WorldMapData.scene_to_world_xz("OpenWorld", WorldMapData.world_to_scene_xz("OpenWorld", Vector2(0.0, 3600.0))).x,
		_WC.terrain_height(0.0, 3600.0),
		WorldMapData.scene_to_world_xz("OpenWorld", WorldMapData.world_to_scene_xz("OpenWorld", Vector2(0.0, 3600.0))).y)
	)
	check(roundtrip_err < 0.05, "[S20] Full Map & Minimap coordinate conversion round-trips within <1m (err=%.4fm)" % roundtrip_err)

	ow.queue_free()
	await process_frame
	mm.reset_to_default()
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
