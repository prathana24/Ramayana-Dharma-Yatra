extends SceneTree

## B3 Vanvas Forest Start, Emergent Story Discovery, Dense World Population & Lanka City Test Suite

var _fails := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  %s" % msg)
	else:
		print("FAIL  %s" % msg)
		_fails += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var pdb := preload("res://scripts/systems/poi_database.gd")
	var lm := preload("res://scripts/systems/loot_manager.gd")
	var wc := root.get_node_or_null("WorldConfig")
	var game_al := root.get_node_or_null("Game")
	var mm := root.get_node_or_null("MissionManager")
	_check(wc != null and game_al != null and mm != null, "Core autoloads loaded")
	if wc == null or game_al == null or mm == null:
		_finish()
		return

	# 1. Clean fresh boot as Rama -> starts in Vanvas Forest with NO opening exposition toast
	game_al.selected_character = "rama"
	game_al.pending_save_data = {}
	game_al.pending_spawn_logical = Vector3.INF
	var ow_sc: PackedScene = load("res://scenes/open_world.tscn")
	var ow := ow_sc.instantiate()
	root.add_child(ow)
	await create_timer(0.35).timeout

	var start_reg: Dictionary = wc.get_region_at_logical(wc.logical_player_pos)
	_check(str(start_reg.get("id", "")) == "dandakaranya", "New Rama game starts in Vanvas Forest (region=%s @ %.1f, %.1f)" % [str(start_reg.get("id", "")), wc.logical_player_pos.x, wc.logical_player_pos.z])
	_check(not ow.hud._toast_active and ow.hud._toast_queue.is_empty(), "No opening exposition toast shown on fresh Vanvas Forest start")
	_check(ow.lakshmana_companion != null and ow.lakshmana_companion.global_position.distance_to(ow.player.global_position) < 12.0, "Lakshmana companion starts right beside Rama in Vanvas Forest")
	_check(mm.active_mission_id == "m_vanvas_trail", "Emergent story mission 'm_vanvas_trail' active on fresh Rama start")

	# 2. Inspect physical story clue -> advances Step 1
	mm.notify_interact("sita_trail_clue")
	var st_trail: Dictionary = mm.get_mission_state("m_vanvas_trail")
	_check(int(st_trail.get("step_index", 0)) == 1, "Inspecting Sita trail clue advances story step 0 -> 1")

	# 3. Regional Building / Camp / Container / Mount / Enemy Density Audit
	var houses := {"ayodhya": 0, "dandakaranya": 0, "southern_coast": 0, "ram_setu": 0, "lanka": 0}
	var camps := {"ayodhya": 0, "dandakaranya": 0, "southern_coast": 0, "ram_setu": 0, "lanka": 0}
	for poi in pdb.get_all_pois():
		var rid := str(poi.get("region", ""))
		if not houses.has(rid):
			continue
		var style := str(poi.get("compound_style", ""))
		if style == "lanka_city_district":
			houses[rid] += 9
		elif style == "village_compound":
			houses[rid] += 3
		elif style in ["temple_compound", "hermitage_compound", "ayodhya_palace", "ravana_court"]:
			houses[rid] += 1
		if str(poi.get("type", "")) in ["camp", "fort"] or style in ["traveler_camp", "danger_fort"]:
			camps[rid] += 1

	var containers := {"ayodhya": 0, "dandakaranya": 0, "southern_coast": 0, "ram_setu": 0, "lanka": 0}
	for cs in lm.build_world_container_specs():
		var cr := str(cs.get("region", ""))
		if containers.has(cr):
			containers[cr] += 1

	var ram_setu_enemies := 0
	var lanka_enemies := 0
	for ea in ow.enemies:
		if is_instance_valid(ea):
			var elp: Vector3 = wc.to_logical(ea.global_position)
			var er := str(wc.get_region_at_logical(elp).get("id", ""))
			if er == "ram_setu":
				ram_setu_enemies += 1
			elif er == "lanka":
				lanka_enemies += 1

	print("INFO  B3_HOUSES=%s" % str(houses))
	print("INFO  B3_CAMPS=%s" % str(camps))
	print("INFO  B3_CONTAINERS=%s" % str(containers))
	print("INFO  B3_MOUNTS=%d  RAM_SETU_ENEMIES=%d  LANKA_ENEMIES=%d" % [ow.mounts.size(), ram_setu_enemies, lanka_enemies])

	_check(houses["dandakaranya"] >= 25, "Vanvas Forest has >= 25 houses/buildings (%d)" % houses["dandakaranya"])
	_check(houses["lanka"] >= 40, "Lanka City has >= 40 buildings (%d)" % houses["lanka"])
	_check(ram_setu_enemies >= 3, "Ram Setu is a playable combat bridge with >= 3 enemies (%d)" % ram_setu_enemies)
	_check(ow.mounts.size() >= 8, "Multiple Horse/Elephant mounts distributed across world (%d)" % ow.mounts.size())
	var gap_info: Dictionary = pdb.compute_longest_route_gap()
	_check(float(gap_info.get("max_gap_m", 999.0)) < 300.0, "Longest main-route empty stretch < 300m (%.1fm)" % float(gap_info.get("max_gap_m", 999.0)))

	# 4. Explorable House Interiors Audit & Streaming Verification
	var hidb := preload("res://scripts/systems/house_interior_db.gd")
	var h_counts: Dictionary = hidb.count_houses_by_region()
	print("INFO  EXPLORABLE_HOUSES=%s" % str(h_counts))
	_check(int(h_counts.get("dandakaranya", 0)) >= 25, "Explorable Vanvas Forest houses >= 25 (%d)" % int(h_counts.get("dandakaranya", 0)))
	_check(int(h_counts.get("lanka", 0)) >= 40, "Explorable Lanka City buildings >= 40 (%d)" % int(h_counts.get("lanka", 0)))
	_check(int(h_counts.get("ram_setu", 0)) >= 2, "Explorable Ram Setu outpost houses >= 2 (%d)" % int(h_counts.get("ram_setu", 0)))

	# Rebase to Chitrakoot Forest Hamlet village where houses are right beside player -> streams nearby ONLY
	var target_h := {}
	for h in hidb.get_all_houses():
		if str(h["poi_id"]) == "chitrakoot_west_hamlet":
			target_h = h
			break
	_check(not target_h.is_empty(), "Located Chitrakoot Forest Hamlet explorable house")
	if not target_h.is_empty():
		var hwp: Vector3 = target_h["world_pos"]
		ow._rebase_world_to_logical(hwp + Vector3(0.0, 0.5, 5.2))
		ow.house_interiors.update(wc.logical_player_pos, ow)
		await process_frame
		var hid := str(target_h["id"])
		_check(ow.house_interiors.active_houses.has(hid), "Nearby house interior streamed into memory cleanly")
		_check(ow.house_interiors.active_houses.size() < 12, "Does NOT load every house interior globally (%d loaded)" % ow.house_interiors.active_houses.size())

		# Open door -> Step inside house -> Search interior chest -> Persist looted state
		var door_found := false
		var chest_found := false
		var looted_cid := ""
		for th in ow.extra_things.duplicate():
			var txt := str(th.get("text", ""))
			var tlp: Vector3 = th.get("logical_pos", Vector3.ZERO)
			if tlp.distance_to(hwp) > 8.0:
				continue
			if "Open Door" in txt and not door_found:
				th["fn"].call()
				door_found = true
			elif "Search Interior Chest" in txt and not chest_found:
				looted_cid = str(th.get("container_id", ""))
				th["fn"].call()
				chest_found = true
		_check(door_found and bool(ow.house_interiors.door_open_state.get(hid, false)), "Interactive house door opens cleanly")
		_check(chest_found and looted_cid in ow._looted_containers, "Interior container searched & recorded in _looted_containers (%s)" % looted_cid)
		# Verify Rama can walk straight through open doorway onto solid interior floor without falling
		var p_in_start: Vector3 = ow.player.global_position
		var walk_vec := Vector2(hwp.x - wc.logical_player_pos.x, hwp.z - wc.logical_player_pos.z).normalized()
		ow.player.external_move_world_dir = walk_vec
		for _wf in range(28):
			await physics_frame
		ow.player.external_move_world_dir = Vector2.ZERO
		_check(wc.logical_player_pos.distance_to(hwp) < 4.5 and ow.fall_restore_count == 0, "Rama walks inside open house doorway onto solid interior floor (dist=%.2fm, falls=%d)" % [wc.logical_player_pos.distance_to(hwp), ow.fall_restore_count])

		# Save and verify looted container does NOT respawn on interior reload
		ow.save_current_progress(false)
		ow._rebase_world_to_logical(hwp + Vector3(260.0, 0.5, 260.0))
		ow.house_interiors.update(wc.logical_player_pos, ow)
		await process_frame
		_check(not ow.house_interiors.active_houses.has(hid), "Far house interior unloaded cleanly when > 108m away")
		ow._rebase_world_to_logical(hwp + Vector3(0.0, 0.5, 5.2))
		ow.house_interiors.update(wc.logical_player_pos, ow)
		await process_frame
		var respawned_loot := false
		for th2 in ow.extra_things:
			if str(th2.get("container_id", "")) == looted_cid:
				respawned_loot = true
		_check(not respawned_loot, "Looted interior chest stays looted after unload/reload")

	# 5. Visual Equipment Change on Rama (Armour & Bow visual attachments / tint)
	var eq_slots := {"outfit": "ayodhya_royal_silk", "armour": "surya_kavacha", "crown": "dashagriva_kireeta", "weapon": "indrajit_celestial_bow"}
	ow.player.rig.apply_equipment(eq_slots)
	await process_frame
	var chest_node: Node = null
	if ow.player.rig.skeleton != null:
		for ch in ow.player.rig.skeleton.get_children():
			if "EquipArmourChest" in ch.name or "EquipCrownHead" in ch.name:
				chest_node = ch
				break
	_check(chest_node != null, "Equipping armour & crown attaches visible 3D gear on Rama's skeleton")

	_finish()


func _finish() -> void:
	print("==============================================")
	print("B3 WORLD & STORY TEST: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)
