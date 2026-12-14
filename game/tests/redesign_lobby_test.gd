extends SceneTree

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("REDESIGN LOBBY RESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	await process_frame
	var m: Node = load("res://scenes/menu.tscn").instantiate()
	root.add_child(m)
	await process_frame
	check(m.lobby_world != null, "Menu has 3D LobbyWorld")
	check(m.lobby_world.hero_rig != null, "LobbyWorld spawned hero rig")

	for tab in ["CAMPAIGN", "MISSIONS", "CHARACTER", "INVENTORY", "PROFILE", "SETTINGS", "HOME"]:
		m._show_tab(tab)
		await process_frame
		check(m.active_tab == tab, "Lobby tab works: " + tab)

	var gm := root.get_node("Game")
	gm.set_character("hanuman")
	check(gm.selected_character == "hanuman", "Character selection updates Game.selected_character")
	gm.set_character("rama")

	gm.award_xp(50, 100)
	var loaded_prof := SaveManager.load_profile()
	check(int(loaded_prof.get("currency", 0)) >= 250, "Profile saved & loaded via SaveManager")

	m.queue_free()
	await process_frame

	# Pause menu test in Ayodhya
	var a: Node = load("res://scenes/ayodhya.tscn").instantiate()
	root.add_child(a)
	await process_frame
	a._toggle_pause()
	check(paused, "Pause menu pauses SceneTree")
	a._toggle_pause()
	check(not paused, "Pause menu resumes SceneTree")
	a.queue_free()
	await process_frame
