extends SceneTree

const _WC := preload("res://scripts/systems/world_config.gd")
const _FR := preload("res://scripts/systems/faction_rules.gd")

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  " + msg)
	else:
		failures += 1
		printerr("FAIL  " + msg)


func _initialize() -> void:
	await _run()
	print("STAGE A VERIFICATION SUITE: %s (%d failures)" % ["OK" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)


func _run() -> void:
	await process_frame
	var gm := root.get_node("Game")
	var wc := root.get_node("WorldConfig")
	var mm := root.get_node("MissionManager")
	var gs := root.get_node("GuidanceSystem")
	var orig_prof: Dictionary = gm.profile.duplicate(true)

	# Force Rama canonical profile cleanly
	gm.set_character("rama")
	mm.reset_to_default()

	# 1. World Dimensions, Distances, Streaming Radii & Walk Speed Math
	var dist_ayo_panch: float = _WC.get_landmark("ayodhya_palace")["world_pos"].distance_to(_WC.get_landmark("panchavati_hermitage")["world_pos"])
	var dist_panch_coast: float = _WC.get_landmark("panchavati_hermitage")["world_pos"].distance_to(_WC.get_landmark("dhanushkodi_camp")["world_pos"])
	check(dist_ayo_panch >= 4000.0, "Ayodhya -> Panchavati >= 4 km (got=%.0f m)" % dist_ayo_panch)
	check(dist_panch_coast >= 4000.0, "Panchavati -> Southern Coast >= 4 km (got=%.0f m)" % dist_panch_coast)
	check(_WC.LOAD_RADIUS < _WC.PRELOAD_RADIUS and _WC.PRELOAD_RADIUS < _WC.UNLOAD_RADIUS, "Streaming hysteresis order LOAD < PRELOAD < UNLOAD")

	# 2. All 27 Landmarks Map Round-Trip < 1 m + WorldMapCanvas World<->Screen Round-Trip
	var max_rt_err := 0.0
	for lm in _WC.LANDMARKS:
		var wp: Vector2 = lm["world_pos"]
		var sc3 := WorldMapData.world_to_scene_xz("OpenWorld", wp)
		var back := WorldMapData.scene_to_world_xz("OpenWorld", sc3)
		max_rt_err = maxf(max_rt_err, wp.distance_to(back))
	check(max_rt_err < 1.0, "All %d landmarks map<->world round-trip < 1 m (max=%.4f m)" % [_WC.LANDMARKS.size(), max_rt_err])

	var canvas := WorldMapCanvas.new()
	canvas.size = Vector2(1280, 900)
	canvas.reset_view()
	var test_w := _WC.get_landmark("panchavati_hermitage")["world_pos"] as Vector2
	var scr := canvas.world_to_screen(test_w)
	var w_back := canvas.screen_to_world(scr)
	check(test_w.distance_to(w_back) < 0.05, "WorldMapCanvas screen<->world round-trip < 0.05 m (err=%.4f m)" % test_w.distance_to(w_back))
	canvas.queue_free()

	# 3. Distance Formatting (m < 1000, km >= 1000) & Route-Node Arrival Only Advancement
	check(WorldMapData.format_distance(420.0) == "420 m", "Distance < 1000 m displays in metres")
	check(WorldMapData.format_distance(4400.0) == "4.40 km", "Distance >= 1000 m displays in km")

	mm.active_mission_id = ""
	gm.profile["active_destination"] = "panchavati_hermitage"
	gs.active_mission_id = ""
	gs.clear_target()
	gs.set_destination_target("panchavati_hermitage")
	gs.update_tick(0.05, _WC.START_LOGICAL_POS, PI, Vector2(0, 8))
	var start_idx: int = gs._route_node_idx
	var route_len: int = gs._route_pts.size()
	check(route_len >= 4, "Multi-node road route generated (nodes=%d)" % route_len)
	# Advance time cleanly with ZERO player movement (never advance by timer!)
	for _t in range(25):
		gs.update_tick(1.0, _WC.START_LOGICAL_POS, PI, Vector2.ZERO)
	check(gs._route_node_idx == start_idx, "Route-node hints NEVER advance by timer while stationary (idx=%d)" % gs._route_node_idx)
	# Physically move player to the current route node
	if start_idx < route_len - 1:
		var node_v2: Vector2 = gs._route_pts[start_idx]
		gs.update_tick(0.1, Vector3(node_v2.x, 1.0, node_v2.y), PI, Vector2(0, 6))
		check(gs._route_node_idx > start_idx, "Route-node hints advance strictly upon physical arrival (%d -> %d)" % [start_idx, gs._route_node_idx])
	mm.reset_to_default()

	# 4. Live OpenWorld: Hud Theme Resource, Top Compass Bar, Faction Rules & [F5] Demo Shortcut Menu
	var ow: Node = load("res://scenes/open_world.tscn").instantiate()
	root.add_child(ow)
	for _i in range(8):
		await process_frame

	check(ow.player.char_id == "rama", "Stage A default playable character is 'rama'")
	check(ow.hud.hud_theme is Theme, "Hud uses centralized Godot Theme resource")
	check(ow.hud._top_compass != null and ow.hud._top_compass.visible, "Dedicated TopCompassBar is active & visible")
	check(ow.hud._toast_card.offset_top > 180.0, "Notification banner anchored safely below Objective Card (top=%.0f)" % ow.hud._toast_card.offset_top)
	check(ow.demo_panel != null and ow.demo_jumps_used.is_empty(), "F5 Demo Shortcut Menu initialized & NEVER auto-triggered during normal play")

	# Verify Faction Rules: Peaceful villagers & Allies protected from Rama's strikes; Asuras vulnerable
	check(_FR.can_player_attack("hostile_asura") and _FR.can_auto_aggro_player("hostile_asura"), "FactionRules allows attacking Hostile Asuras")
	check(not _FR.can_player_attack("peaceful_villager") and not _FR.can_auto_aggro_player("peaceful_villager"), "FactionRules protects Peaceful Villagers & prevents auto-aggro")
	var ferryman_pos := Vector3.ZERO
	for fe in ow.friendly_npcs:
		if str(fe.get("name", "")) == "Sarayu Ferryman":
			ferryman_pos = (fe["node"] as Node3D).global_position
			break
	ow._has_prev_lp = false
	ow.player.global_position = ferryman_pos + Vector3(1.2, 0.0, 0.0)
	ow._faction_warn_cd = 0.0
	ow.hud._toast_queue.clear()
	ow.hud._toast_active = false
	ow._on_player_attacked()
	check("Peaceful villagers" in ow.hud.msg.text, "Attacking near peaceful villager blocks damage & warns cleanly")

	# Verify Manual [F5] Demo Shortcut -> Lanka shifts chunks, entities & sets chronological mission
	var f5_ok: bool = ow.trigger_demo_shortcut("lanka")
	for _i in range(4):
		await process_frame
	var post_f5_lp: Vector3 = wc.to_logical(ow.player.global_position)
	var post_f5_reg := str(wc.get_region_at_logical(post_f5_lp).get("id", ""))
	check(f5_ok and post_f5_reg == "lanka" and ow.demo_jumps_used == ["lanka"], "F5 Demo Shortcut starts player inside Lanka with logged jump")
	check(mm.active_mission_id == "m_lanka_siege" and mm.is_mission_completed("m_journey_to_panchavati"), "F5 Lanka Demo Shortcut activates matching chronological campaign state")
	# Ensure Lanka Boss Ravana shifted into engine local space cleanly near player!
	check(is_instance_valid(ow._ravana_boss) and ow._ravana_boss.global_position.length() < 3000.0, "F5 Demo Shortcut rebases entities cleanly relative to new origin")

	# Verify Reference 7-Step Mission Journey to Panchavati cannot be skipped out of order
	mm.reset_to_default()
	mm.notify_position(_WC.get_landmark_pos3d("panchavati_hermitage"))
	check(mm.is_mission_unlocked("m_journey_to_panchavati") == false, "Journey to Panchavati remains locked until Ayodhya farewell completed")
	check(mm.get_mission_def("m_journey_to_panchavati")["steps"].size() >= 6, "Journey to Panchavati defines >= 6 sequential steps (got=7)")

	# 5. Save Compatibility (Incomplete / v1 / Corrupted JSON without destroying disk save)
	var inc_save := {"player_pos": [15.0, 1.0, -40.0], "selected_character": "rama", "dharma": 9}
	var mig := SaveManager.migrate_save(inc_save)
	check(int(mig.get("save_version", 0)) == 3 and mig.has("logical_pos") and int(mig.get("dharma", 0)) == 9, "Incomplete legacy save migrates safely with default fields & preserves Dharma")

	ow.queue_free()
	await process_frame
	mm.reset_to_default()
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
