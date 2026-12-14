extends SceneTree

const _WC := preload("res://scripts/systems/world_config.gd")

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("LANKA QUIT-RELAUNCH CHECK: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	var gm := root.get_node("Game")
	var wc := root.get_node("WorldConfig")
	var mm := root.get_node("MissionManager")

	if "--write-lanka" in args:
		gm.set_character("hanuman")
		mm.reset_to_default()
		mm.set_active_mission("m_hanuman_ashoka_vatika")
		var target_lp := _WC.get_landmark_pos3d("ashoka_vatika")
		target_lp.y = _WC.terrain_height(target_lp.x, target_lp.z) + 0.45
		gm.pending_spawn_logical = target_lp
		var ow: Node = load("res://scenes/open_world.tscn").instantiate()
		root.add_child(ow)
		await process_frame
		await process_frame
		ow.player.hp = 68.0
		var m: MountActor = ow._spawn_persistent_mount(target_lp + Vector3(2.2, 0.0, 0.0), MountActor.Kind.HORSE, 0.5)
		m.mount(ow.player)
		await process_frame
		gm.dharma = 99
		var saved_ok: bool = ow.save_current_progress(false)
		check(saved_ok, "Process 1 saved Hanuman in Lanka Ashoka Vatika mounted on Horse with HP=68")
		ow.queue_free()
		await process_frame
		return

	# Process 2: Fresh process relaunches cleanly from disk via continue_saved_journey!
	var cont_ok: bool = gm.continue_saved_journey()
	check(cont_ok, "Process 2 Game.continue_saved_journey() succeeds from disk save")
	for _i in range(6):
		await process_frame
	var scene_root := current_scene
	check(scene_root != null and scene_root.name == "OpenWorld", "Fresh relaunch loaded OpenWorld scene")
	if scene_root != null and scene_root.get("player") != null:
		var lp: Vector3 = wc.to_logical(scene_root.player.global_position)
		var expected := _WC.get_landmark_pos3d("ashoka_vatika")
		check(_WC.get_region_at_logical(lp).get("id") == "lanka", "Reloaded player sits inside lanka region")
		check(Vector2(lp.x, lp.z).distance_to(Vector2(expected.x, expected.z)) < 5.0, "Reloaded player restored to exact Lanka coordinates (err=%.2fm)" % Vector2(lp.x, lp.z).distance_to(Vector2(expected.x, expected.z)))
		check(absf(scene_root.player.hp - 68.0) < 1.0, "Reloaded HP preserved accurately (got=%.1f)" % scene_root.player.hp)
		check(scene_root.player.mounted_on != null and scene_root.player.mounted_on.kind_name() == "horse", "Reloaded Horse mount restored on rider")
		check(mm.active_mission_id == "m_hanuman_ashoka_vatika", "Reloaded active stepped mission preserved across restart")
		check(str(gm.selected_character) == "hanuman", "Reloaded hero selection preserved (hanuman)")
	SaveManager.clear_save()
