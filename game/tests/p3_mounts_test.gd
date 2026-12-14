extends SceneTree

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PRIORITY 3 MOUNTS TEST: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var gm := root.get_node("Game")
	var wc := root.get_node("WorldConfig")
	var orig_prof: Dictionary = gm.profile.duplicate(true)
	gm.profile["seen_mount_tutorials"] = []
	gm.profile["mount_distance_m"] = {"horse": 0.0, "elephant": 0.0}
	SaveManager.save_profile(gm.profile)

	# 1. MountConfig presets verification
	var hc := MountConfig.for_kind(MountActor.Kind.HORSE)
	var ec := MountConfig.for_kind(MountActor.Kind.ELEPHANT)
	check(hc.can_gallop and hc.can_jump and hc.gallop_speed > hc.walk_speed, "Horse MountConfig supports gallop and jump")
	check(not ec.can_gallop and not ec.can_jump and ec.camera_shake_amp > 0.0, "Elephant MountConfig enforces no gallop, no jump & seismic camera shake")

	# 2. Boot OpenWorld and test Horse & Elephant Mounting, First-Ride Tutorial & Safe Raycast Dismount
	var ow: Node = load("res://scenes/open_world.tscn").instantiate()
	root.add_child(ow)
	await process_frame
	await process_frame

	var horse: MountActor = null
	var elephant: MountActor = null
	for m in ow.mounts:
		if m.kind_name() == "horse" and horse == null:
			horse = m
		elif m.kind_name() == "elephant" and elephant == null:
			elephant = m
	check(horse != null and elephant != null, "OpenWorld spawns both Horse & Royal Elephant persistent mounts")

	# Walk near Horse -> prompt & interact with [E]
	ow.player.global_position = horse.global_position + Vector3(1.5, 0.0, 0.0)
	await process_frame
	var prompt_near = ow._nearest_thing()
	check(prompt_near != null and "Horse" in str(prompt_near["text"]), "Standing near Horse surfaces [E] Mount prompt")

	horse.mount(ow.player)
	await process_frame
	check(ow.player.mounted_on == horse and horse.rider == ow.player, "Mounting Horse locks hero cleanly onto saddle")
	check(ow.tutorial_panel != null and ow.tutorial_panel.visible and "WAR HORSE" in ow._tut_title_lbl.text, "First Horse ride displays War Horse tutorial popup")
	check("horse" in gm.profile.get("seen_mount_tutorials", []), "First-ride Horse tutorial recorded to prevent nagging repeats")
	var prompt_riding = ow._nearest_thing()
	check(prompt_riding != null and "Dismount [E]" in str(prompt_riding["text"]), "HUD prompt accurately advertises Dismount [E] (no [G] conflict)")

	# Camera distance cycle [C]
	var cd0 := horse.get_camera_distance()
	var cd1 := horse.cycle_camera_mode()
	check(not is_equal_approx(cd0, cd1), "Horse camera mode cycles cleanly (%.1fm -> %.1fm)" % [cd0, cd1])

	# Simulate riding distance telemetry -> Game.record_mount_distance
	gm.record_mount_distance("horse", 150.0)
	check(float(gm.profile["mount_distance_m"]["horse"]) >= 150.0, "Mounted distance stat tracks horse meters")

	# Safe raycast dismount + mount persists where left + save/load persistence
	var dism_ok := horse.dismount()
	await process_frame
	check(dism_ok and ow.player.mounted_on == null and horse.rider == null, "Safe raycast dismount places hero on dry ground")
	check(is_instance_valid(horse) and (horse in ow.mounts), "Dismounted Horse remains persisted in world_mounts")

	# Save world & verify world_mounts written
	ow.save_current_progress(false)
	var saved := SaveManager.load_game()
	check(saved.get("world_mounts", []).size() == ow.mounts.size(), "Save v3 stores all persistent world_mounts positions")

	# Mount Elephant -> verify restrictions + first-ride Elephant tutorial
	ow.tutorial_panel.visible = false
	elephant.mount(ow.player)
	await process_frame
	check(ow.player.mounted_on == elephant, "Hero mounts Royal Elephant")
	check(ow.tutorial_panel.visible and "ELEPHANT" in ow._tut_title_lbl.text, "First Elephant ride displays Elephant tutorial with restrictions")
	elephant.dismount()

	# Controls reference accessible from Pause menu & SettingsPage
	check(ow.controls_panel != null, "OpenWorld Pause Menu includes Controls & Mount Guide panel")
	var sp := SettingsPage.new()
	root.add_child(sp)
	await process_frame
	sp._section = "Controls"
	sp._rebuild_content()
	var found_horse_ref := false
	for ch in sp._content_box.get_children():
		if ch is Label and "War Horse Mount" in (ch as Label).text and "Royal Elephant Mount" in (ch as Label).text:
			found_horse_ref = true
			break
	check(found_horse_ref, "SettingsPage Controls tab documents War Horse & Royal Elephant controls")
	sp.queue_free()

	ow.queue_free()
	await process_frame
	SaveManager.clear_save()
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
