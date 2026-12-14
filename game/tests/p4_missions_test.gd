extends SceneTree

const _WC := preload("res://scripts/systems/world_config.gd")

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PRIORITY 4 MISSIONS TEST: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var mm := root.get_node("MissionManager")
	var gs := root.get_node("GuidanceSystem")
	var gm := root.get_node("Game")
	var orig_prof: Dictionary = gm.profile.duplicate(true)

	mm.reset_to_default()
	check(mm.active_mission_id == "m_ayodhya_blessing", "Initial mission starts on Royal Farewell at Kosala")
	check(not mm.is_mission_unlocked("m_journey_to_panchavati"), "Journey to Panchavati locked until prereq completed")
	check(not mm.is_mission_unlocked("m_lanka_siege"), "Lanka Siege locked at clean start")

	# 1. Out-of-order immunity: visiting Lanka early must NOT complete m_lanka_siege, m_ram_setu_causeway, or m_ayodhya_blessing
	var lanka_p := _WC.get_landmark_pos3d("ashoka_vatika")
	mm.notify_position(lanka_p)
	mm.notify_position(_WC.get_landmark_pos3d("kosala_south_gate")) # Step 4 of m_ayodhya_blessing while still on Step 1!
	check(int(mm.get_mission_state("m_ayodhya_blessing")["step_index"]) == 0, "Out-of-order immunity: Step 4 trigger ignored while on Step 1")
	check(not mm.is_mission_completed("m_lanka_siege") and not mm.is_mission_completed("m_ram_setu_causeway"), "Visiting Lanka early never auto-completes future missions")

	# 2. Complete m_ayodhya_blessing step-by-step -> idempotent reward + auto-unlock & activate Journey to Panchavati
	mm.notify_talk("vasishtha")
	mm.notify_talk("dasharatha")
	mm.notify_position(_WC.get_landmark_pos3d("sarayu_ghat"))
	mm.notify_position(_WC.get_landmark_pos3d("kosala_south_gate"))
	check(mm.is_mission_completed("m_ayodhya_blessing"), "Royal Farewell completed in sequence")
	check(mm.is_mission_unlocked("m_journey_to_panchavati"), "Journey to Panchavati unlocked upon completion")
	check(mm.active_mission_id == "m_journey_to_panchavati", "Journey to Panchavati automatically activated next")

	var xp_after := int(gm.profile["xp"])
	var dharma_after := int(gm.profile["currency"])
	# Re-invoking reward method manually must NOT double-grant!
	var def0: Dictionary = mm.get_mission_def("m_ayodhya_blessing")
	var st0: Dictionary = mm.get_mission_state("m_ayodhya_blessing")
	mm._grant_mission_reward_once("m_ayodhya_blessing", def0, st0)
	check(int(gm.profile["xp"]) == xp_after and int(gm.profile["currency"]) == dharma_after, "Mission rewards are strictly idempotent (zero duplicate grants)")

	# 3. Walk through full 7-step Journey to Panchavati end-to-end
	mm.notify_position(_WC.get_landmark_pos3d("tamasa_village"))
	mm.notify_talk("guha")
	mm.notify_position(_WC.get_landmark_pos3d("bharadwaja_ashram"))
	mm.notify_talk("agastya")
	check(int(mm.get_mission_state("m_journey_to_panchavati")["step_index"]) == 4, "Journey to Panchavati advanced cleanly to Gather 3 Herbs (step index 4)")
	mm.notify_collect("vanavas_herb", 1)
	mm.notify_collect("vanavas_herb", 1)
	check(int(mm.get_mission_state("m_journey_to_panchavati")["step_progress"]) == 2, "Collect counter increments cleanly (2/3 herbs)")
	mm.notify_collect("vanavas_herb", 1)
	mm.notify_enemy_defeated("rakshasa", false)
	mm.notify_position(_WC.get_landmark_pos3d("panchavati_hermitage"))
	check(mm.is_mission_completed("m_journey_to_panchavati"), "Full 7-step Journey to Panchavati completed end-to-end")
	check(mm.is_mission_unlocked("m_ram_setu_causeway"), "Architects of Ram Setu unlocked after Panchavati")

	# 4. Save / Import State Round-Trip + Guidance Sync + In-Game [J] Journal Modal
	var exported: Dictionary = mm.export_state()
	mm.reset_to_default()
	mm.import_state(exported)
	check(mm.is_mission_completed("m_journey_to_panchavati") and mm.active_mission_id == "m_ram_setu_causeway", "Mission state export/import preserves completed & active chronicle")

	var ow: Node = load("res://scenes/open_world.tscn").instantiate()
	root.add_child(ow)
	await process_frame
	await process_frame
	gs.update_tick(0.1, _WC.START_LOGICAL_POS, 0.0)
	await process_frame
	check(gs.active_mission_id == "m_ram_setu_causeway" and "Kishkindha" in gs.current_step_text, "GuidanceSystem pulls live MissionManager step text automatically")

	ow.hud.toggle_journal(true)
	await process_frame
	var jm: MissionJournalModal = ow.hud.get_journal_modal()
	check(jm != null and jm.visible, "In-game [J] Mission Journal opens cleanly")
	jm._filter = "completed"
	jm.refresh_journal()
	check(jm._list_box.get_child_count() >= 2, "Journal Completed tab lists completed missions")
	jm._filter = "locked"
	jm.refresh_journal()
	check(jm._list_box.get_child_count() >= 1, "Journal Locked tab lists locked missions with prerequisites")
	jm._filter = "active"
	jm.refresh_journal()
	jm._on_track_pressed()
	ow.hud.toggle_journal(false)
	await process_frame

	ow.queue_free()
	await process_frame
	mm.reset_to_default()
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
