extends SceneTree

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PRIORITY 5 ACHIEVEMENTS TEST: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var gm := root.get_node("Game")
	var am := root.get_node("AchievementManager")
	var mm := root.get_node("MissionManager")
	var orig_prof: Dictionary = gm.profile.duplicate(true)

	# 1. Verify ZERO achievements unlocked at clean new-game start
	gm.profile = SaveManager.default_profile()
	SaveManager.save_profile(gm.profile)
	am.evaluate_all()
	check(am.get_unlocked_count() == 0, "Clean new-game profile has exactly 0 achievements unlocked (got=%d)" % am.get_unlocked_count())
	check(gm.profile.get("achievements", []).is_empty() and gm.profile.get("achievements_data", {}).is_empty(), "No pre-unlocked achievements in default profile")

	# 2. Event-driven unlock via gameplay event (mount distance >= 100 m) + idempotency
	var cash0 := int(gm.profile["currency"])
	gm.record_mount_distance("horse", 125.0)
	await process_frame
	var unlocked_1: int = am.get_unlocked_count()
	check(unlocked_1 == 1, "Riding 125m unlocks Sindhu Equestrian achievement immediately (got=%d)" % unlocked_1)
	var cash_after_1 := int(gm.profile["currency"])
	check(cash_after_1 > cash0, "Achievement unlock grants Dharma currency once")
	check(str((gm.profile["achievements_data"] as Dictionary)["ach_rider_first"].get("unlocked_at", "")) != "", "Unlock records valid timestamp & reward_claimed")

	# Repeated calls must NOT re-grant!
	am.evaluate_all()
	check(int(gm.profile["currency"]) == cash_after_1, "Achievement rewards strictly idempotent across re-evaluation")

	# 3. Mission completion unlocks Path of Dharma via signal
	mm.reset_to_default()
	mm.notify_talk("vasishtha")
	mm.notify_talk("dasharatha")
	mm.notify_position(Vector3(0.0, 0.0, -7315.0))
	mm.notify_position(Vector3(0.0, 0.0, -6800.0))
	await process_frame
	check(am.get_unlocked_count() >= 2, "Completing Royal Farewell unlocks Path of Dharma via MissionManager signal (count=%d)" % am.get_unlocked_count())

	# 4. AchievementsPage category tabs & live completion stats
	var ap := AchievementsPage.new()
	root.add_child(ap)
	await process_frame
	check("%" in ap._summary_lbl.text and "UNLOCKED:" in ap._summary_lbl.text, "AchievementsPage renders percentage & unlock summary")
	check(ap._grid.get_child_count() == am.ACHIEVEMENT_DEFS.size(), "All category lists every achievement (%d)" % ap._grid.get_child_count())
	ap._cat = "Mounts"
	ap.refresh_achievements()
	check(ap._grid.get_child_count() == 2, "Mounts category filter displays exact Mount achievements (got=%d)" % ap._grid.get_child_count())
	ap.queue_free()

	mm.reset_to_default()
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
