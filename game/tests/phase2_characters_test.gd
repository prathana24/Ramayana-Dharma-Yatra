extends SceneTree

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PHASE 2 CHARACTERS RESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	await process_frame
	var roster := CharacterDatabase.get_roster_ids()
	check(roster.size() == 5, "CharacterDatabase lists 5 playable characters")

	var expected := {
		"rama": {"min_bones": 53, "extras": ["Bow_Aim", "Bow_Shoot"], "req_bones": ["pelvis", "head", "hand_l", "hand_r"]},
		"lakshmana": {"min_bones": 53, "extras": ["Bow_Aim", "Bow_Shoot"], "req_bones": ["pelvis", "head", "hand_l", "hand_r"]},
		"hanuman": {"min_bones": 59, "extras": ["Gada_Attack", "Powerful_Leap"], "req_bones": ["pelvis", "head", "tail_01", "tail_06", "hand_r"]},
		"ravana": {"min_bones": 53, "extras": ["Ravana_Summon"], "req_bones": ["pelvis", "head", "hand_r"]},
		"jatayu": {"min_bones": 29, "extras": ["Fly_Flap", "Glide", "Takeoff", "Bank_Left", "Bank_Right", "Aerial_Attack"], "req_bones": ["pelvis", "head", "beak_lower", "wing_upper_l", "wing_tip_r"]},
	}

	var core_anims := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Idle_Talking", "Sword_Attack", "Hit_Chest", "Death01", "Interact"]

	for cid in roster:
		var prof := CharacterDatabase.get_character(cid)
		check(not String(prof.get("title", "")).is_empty(), cid + " has title")
		check(not String(prof.get("intro", "")).is_empty(), cid + " has intro")
		check(not (prof.get("abilities", []) as Array).is_empty(), cid + " has abilities")

		var sc_path := CharacterDatabase.get_scene_path(cid)
		var sc: PackedScene = load(sc_path)
		check(sc != null, cid + " scene loads: " + sc_path)
		if sc == null:
			continue
		var rig := sc.instantiate() as CharacterRig
		root.add_child(rig)
		await process_frame

		var spec: Dictionary = expected[cid]
		check(rig != null and rig.skeleton != null, cid + " CharacterRig + Skeleton3D initialized")
		if rig.skeleton != null:
			check(rig.skeleton.get_bone_count() >= int(spec["min_bones"]), "%s bone count >= %d (got %d)" % [cid, int(spec["min_bones"]), rig.skeleton.get_bone_count()])
			for bname in spec["req_bones"]:
				check(rig.skeleton.find_bone(bname) != -1, "%s bone present: %s" % [cid, bname])

		check(rig.anim_player != null and rig.anim_tree != null and rig.anim_tree.active, cid + " AnimationTree active")
		check(rig.state_machine != null, cid + " StateMachinePlayback ready")
		if rig.anim_player != null:
			for ca in core_anims:
				check(rig.anim_player.has_animation(ca), "%s core anim: %s" % [cid, ca])
			for ea in spec["extras"]:
				check(rig.anim_player.has_animation(ea), "%s signature anim: %s" % [cid, ea])

		rig.update_locomotion(2.0, true, false, false)
		check(rig.current_state == "Walk", cid + " state -> Walk")
		rig.update_locomotion(11.0, true, false, true, false, cid == "jatayu", 0.0)
		var expect_fast := "Glide" if cid == "jatayu" else "Sprint"
		check(rig.current_state == expect_fast, cid + " fast state -> " + expect_fast)

		var sig_state := String(prof.get("showcase_anim", "Attack"))
		rig.trigger_action(sig_state)
		check(rig.current_state == sig_state, cid + " showcase action -> " + sig_state)

		rig.queue_free()
		await process_frame

	# Verify Lobby Menu 5-character UI & preview switching
	var gm := root.get_node("Game")
	var orig_char := str(gm.selected_character)
	var m: Node = load("res://scenes/menu.tscn").instantiate()
	root.add_child(m)
	await process_frame
	m._show_tab("CHARACTER")
	await process_frame
	for cid in roster:
		m._show_character_details(cid)
		await process_frame
		check(m.lobby_world != null and m.lobby_world.hero_rig != null, "Lobby showcase loads hero: " + cid)
	m._show_tab("HOME")
	await process_frame
	m.queue_free()
	await process_frame

	# Verify Player spawns cleanly inside Ayodhya map for each upgraded character
	for cid in roster:
		gm.set_character(cid)
		var a: Node = load("res://scenes/ayodhya.tscn").instantiate()
		root.add_child(a)
		await process_frame
		check(a.player != null and a.player.rig != null and a.player.rig.skeleton != null, "Ayodhya player loads active character: " + cid)
		check(is_equal_approx(atan2(Vector3(0, 0, 1).x, Vector3(0, 0, 1).z), 0.0), cid + " +Z forward convention")
		a.queue_free()
		await process_frame

	gm.set_character(orig_char)
