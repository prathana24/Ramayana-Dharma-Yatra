extends SceneTree

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PHASE 3 RAMA RESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	var rama_scene: PackedScene = load("res://scenes/characters/rama.tscn")
	check(rama_scene != null, "rama.tscn loads")
	var rama := rama_scene.instantiate() as CharacterRig
	root.add_child(rama)
	await process_frame

	check(rama != null, "Rama is CharacterRig")
	check(rama.skeleton != null and rama.skeleton.get_bone_count() == 53, "Rama Skeleton3D has 53 bones")
	check(rama.anim_player != null, "Rama AnimationPlayer present")
	if rama.anim_player != null:
		print("ANIMS: ", rama.anim_player.get_animation_list())
	for anim in ["Idle", "Walk", "Jog_Fwd", "Sprint", "Idle_Talking", "Bow_Aim", "Bow_Shoot", "Sword_Attack", "Hit_Chest", "Death01"]:
		check(rama.anim_player != null and rama.anim_player.has_animation(anim), "Animation present: " + anim)
	check(rama.anim_tree != null and rama.anim_tree.active, "AnimationTree active")
	check(rama.state_machine != null, "AnimationNodeStateMachinePlayback ready")

	rama.update_locomotion(2.5, true, false, false)
	check(rama.current_state == "Walk", "Locomotion state -> Walk")
	rama.update_locomotion(8.0, true, false, false)
	check(rama.current_state == "Run", "Locomotion state -> Run")
	rama.update_locomotion(0.0, true, true, false)
	check(rama.current_state == "BowAim", "Locomotion state -> BowAim")
	rama.trigger_action("BowShoot")
	check(rama.current_state == "BowShoot", "Action trigger -> BowShoot")

	rama.queue_free()
	await process_frame

	var ayodhya: Node = load("res://scenes/ayodhya.tscn").instantiate()
	root.add_child(ayodhya)
	await process_frame
	check(ayodhya.player != null and ayodhya.player.rig != null, "Player in Ayodhya uses rigged Rama")
	check(ayodhya.player.rig.skeleton != null, "Player Rama skeleton active in map")
	ayodhya.queue_free()
	await process_frame
