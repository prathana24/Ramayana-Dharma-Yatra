extends SceneTree

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("FULL SYSTEMS RESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	await process_frame
	# 1. Verify all 10 rigged GLB characters
	var chars := ["rama", "lakshmana", "sita", "hanuman", "ravana", "sage", "king", "vanara", "rakshasa", "citizen"]
	for c in chars:
		var path := "res://assets/characters/%s.glb" % c
		var sc: PackedScene = load(path)
		check(sc != null, "Character GLB loads: " + c)
		if sc != null:
			var inst := sc.instantiate()
			var skel := inst.find_child("Skeleton3D", true, false) as Skeleton3D
			var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
			check(skel != null and skel.get_bone_count() == 53, c + " has 53-bone Skeleton3D")
			check(ap != null and ap.has_animation("Idle"), c + " has Idle animation")
			inst.queue_free()

	# 2. Verify SaveManager (save, load, corrupted save resilience, clear)
	SaveManager.clear_save()
	check(not SaveManager.has_save(), "SaveManager clean initially")
	var ok := SaveManager.save_game({"map_name": "Ram Setu", "dharma": 5, "player_hp": 85.0, "bridge_placed": 4})
	check(ok and SaveManager.has_save(), "SaveManager saves checkpoint")
	var loaded := SaveManager.load_game()
	check(loaded.get("map_name", "") == "Ram Setu" and int(loaded.get("dharma", 0)) == 5, "SaveManager loads checkpoint accurately")
	var f := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string("{corrupted json")
		f.close()
	var bad := SaveManager.load_game()
	check(bad.is_empty(), "SaveManager handles corrupted save without crashing")
	SaveManager.clear_save()

	# 3. Verify AudioManager autoload & buses
	var audio := root.get_node_or_null("Audio")
	check(audio != null, "Audio autoload registered")
	if audio != null:
		for b in ["Master", "Music", "Effects", "Dialogue"]:
			check(AudioServer.get_bus_index(b) != -1, "Audio bus exists: " + b)
		audio.set_volume("Music", 0.4)
		check(absf(audio.volumes["Music"] - 0.4) < 0.01, "Audio volume setter works")

	await process_frame
