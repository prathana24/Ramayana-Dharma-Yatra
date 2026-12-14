extends SceneTree

const _WC := preload("res://scripts/systems/world_config.gd")

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PRIORITY 2 GUIDANCE TEST: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var gs := root.get_node("GuidanceSystem")
	var mm := root.get_node_or_null("MissionManager")
	if mm != null:
		mm.active_mission_id = ""
	var gm := root.get_node("Game")
	var orig_prof: Dictionary = gm.profile.duplicate(true)

	# 1. Exact distance (< 1m) & bearing calculation
	var target_lp := _WC.get_landmark_pos3d("panchavati_hermitage")
	gs.set_mission_guidance("m_test", "Journey to Panchavati", 2, 5, "Walk south along Kosala road", ["Rest at Bharadwaja Ashram", "Cross Godavari Stone Bridge"], target_lp, "Panchavati Hermitage", "panchavati_hermitage")
	var hero_lp := Vector3(0.0, 0.2, -7168.0)
	var snap: Dictionary = gs.get_guidance_snapshot(hero_lp, PI) # yaw=PI faces South (+Z)
	var exact_dist := Vector2(hero_lp.x, hero_lp.z).distance_to(Vector2(target_lp.x, target_lp.z))
	check(absf(float(snap["distance_m"]) - exact_dist) < 0.5, "Guidance distance matches WorldConfig exact ground distance (<0.5m, got=%.2fm vs %.2fm)" % [float(snap["distance_m"]), exact_dist])
	check(str(snap["compass_cardinal"]) == "S", "Cardinal bearing to Panchavati from Ayodhya is South (got=%s)" % str(snap["compass_cardinal"]))
	check(str(snap["relative_dir"]) == "Ahead", "Facing South (+PI) sees Panchavati Ahead (got=%s)" % str(snap["relative_dir"]))

	var snap_flip: Dictionary = gs.get_guidance_snapshot(hero_lp, 0.0) # yaw=0 faces North (-Z)
	check(str(snap_flip["relative_dir"]) == "Behind", "Facing North (0) sees southern target Behind (got=%s)" % str(snap_flip["relative_dir"]))

	# 2. Proximity Hysteresis (480m -> 195m -> 45m -> 10m with jitter test across 510m)
	var queued_msgs: Array[String] = []
	var cap_conn := func(p: Dictionary): queued_msgs.append(str(p.get("text", "")))
	gs.notification_queued.connect(cap_conn)

	gs._reset_hysteresis()
	gs._update_proximity_alerts(480.0) # < 500m triggers stage 0
	gs._update_proximity_alerts(515.0) # jitter inside hysteresis band [500..540] must NOT reset or retrigger!
	gs._update_proximity_alerts(485.0)
	check(queued_msgs.size() == 1, "Proximity hysteresis prevents duplicate 500m alerts on boundary jitter (count=%d)" % queued_msgs.size())

	gs._update_proximity_alerts(190.0) # < 200m
	gs._update_proximity_alerts(45.0)  # < 50m
	gs._update_proximity_alerts(10.0)  # Arrived
	check(queued_msgs.size() == 4, "Proximity milestones announce 500m, 200m, 50m, Arrived (count=%d)" % queued_msgs.size())

	# 3. Sustained Off-Course Alert (> 8s walking away from target at > 40m)
	queued_msgs.clear()
	gs._off_course_timer = 0.0
	gs._off_course_cooldown = 0.0
	gs._prev_dist_for_drift = 2000.0
	var walk_lp := target_lp - Vector3(0.0, 0.0, 2000.0)
	for _i in range(10):
		walk_lp.z -= 10.0 # Walking North directly away from target South!
		gs.update_tick(1.0, walk_lp, 0.0, Vector2(0.0, -10.0))
	var saw_offcourse := false
	for mtxt in queued_msgs:
		if "Heading away" in mtxt:
			saw_offcourse = true
	check(saw_offcourse, "Sustained off-course movement (>8s away) emits gentle warning")
	gs.notification_queued.disconnect(cap_conn)

	# 4. Collapsible [Tab] Tracker & HUD + OpenWorld WaypointBeacon Integration
	var ow: Node = load("res://scenes/open_world.tscn").instantiate()
	root.add_child(ow)
	await process_frame
	await process_frame
	gs.set_mission_guidance("m_test", "Journey to Panchavati", 2, 5, "Walk south along Kosala road", ["Rest at Bharadwaja Ashram", "Cross Godavari"], target_lp, "Panchavati Hermitage", "panchavati_hermitage")
	await process_frame

	check(ow.hud._obj_step_badge.text == "Step 2 of 5", "HUD Objective card displays Step 2 of 5")
	check(ow.hud._next_steps_box.visible and ow.hud._next_steps_box.get_child_count() == 2, "Expanded tracker previews next 2 steps cleanly")
	gs.toggle_tracker_expanded(false)
	await process_frame
	check(not ow.hud._next_steps_box.visible, "Collapsed tracker hides preview steps while keeping current step visible")
	check(ow.hud.objective_label.visible and ow.hud.objective_label.text != "", "Current objective stays always visible when collapsed")

	# 5. Non-overlapping queued toast test
	ow.hud._toast_queue.clear()
	ow.hud._toast_active = false
	ow.hud.toast("Notice Alpha", 2.0)
	ow.hud.toast("Notice Beta", 2.0)
	check(ow.hud.msg.text == "Notice Alpha" and ow.hud._toast_queue.size() == 1, "Queued HUD banner prevents Notification Beta overwriting Notification Alpha mid-display")

	# 6. 3D WaypointBeacon active in scene
	check(ow._waypoint_beacon != null and ow._waypoint_beacon.visible, "3D WaypointBeacon active & visible for tracked objective")
	check(ow._waypoint_label != null and "Panchavati" in ow._waypoint_label.text, "3D WaypointBeacon Label3D shows target name & distance")

	ow.queue_free()
	await process_frame
	if mm != null:
		mm.reset_to_default()
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
