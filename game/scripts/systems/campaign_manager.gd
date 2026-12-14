class_name CampaignManager
extends RefCounted

## Manages cross-region story continuity, chronological 5-character campaigns,
## live mission objectives, unlockable achievements, rewards, and border traversal state.

static var pending_entry_tag: String = "" # e.g. "from_north", "from_south", "from_sky"
static var pending_mount_kind: String = "" # preserves mounted travel across borders!
static var active_mission_id: String = "m_ayodhya_blessing"
static var active_objective_step: int = 0


static func get_active_mission() -> Dictionary:
	for m in ProgressionDatabase.MISSIONS:
		if str(m["id"]) == active_mission_id:
			return m
	return ProgressionDatabase.MISSIONS[0]


static func select_mission_for_hero_and_map(hero_id: String, map_name: String) -> Dictionary:
	# Prefer a chronological mission matching hero + current map region
	var region_id := "ayodhya"
	match map_name:
		"Vanavas": region_id = "vanavas"
		"Ram Setu": region_id = "ram_setu"
		"Lanka": region_id = "lanka"

	for m in ProgressionDatabase.MISSIONS:
		if str(m["hero_id"]) == hero_id and (str(m["map_scene"]) == map_name or str(m["region_id"]) == region_id):
			active_mission_id = str(m["id"])
			return m
	for m in ProgressionDatabase.MISSIONS:
		if str(m["map_scene"]) == map_name or str(m["region_id"]) == region_id:
			active_mission_id = str(m["id"])
			return m
	return get_active_mission()


static func complete_mission(mission_id: String, hero_id: String, hud_ref = null) -> void:
	var gnode: Node = Engine.get_main_loop().root.get_node_or_null("Game")
	if gnode == null:
		return
	var prof: Dictionary = gnode.profile
	var m := {}
	for item in ProgressionDatabase.MISSIONS:
		if str(item["id"]) == mission_id:
			m = item
			break
	if m.is_empty():
		return

	var done_list: Array = prof.get("completed_missions", [])
	var first_time := not (mission_id in done_list)
	if first_time:
		done_list.append(mission_id)
		prof["completed_missions"] = done_list
		prof["missions_completed"] = int(prof.get("missions_completed", 0)) + 1

		var xp := int(m.get("reward_xp", 100))
		var dharma_c := int(m.get("reward_dharma", 80))
		gnode.award_xp(xp, dharma_c)

		# Character specific stats
		var cstats: Dictionary = prof.get("character_stats", {})
		var hrow: Dictionary = cstats.get(hero_id, {"missions": 0, "defeated": 0, "time_min": 0})
		hrow["missions"] = int(hrow.get("missions", 0)) + 1
		cstats[hero_id] = hrow
		prof["character_stats"] = cstats

		var ui := str(m.get("unlock_item", ""))
		if ui != "":
			var unlocked: Array = prof.get("unlocked_items", [])
			if not (ui in unlocked):
				unlocked.append(ui)
				prof["unlocked_items"] = unlocked
		evaluate_and_grant_achievements(hud_ref)
		SaveManager.save_profile(prof)
		if hud_ref != null and hud_ref.has_method("toast"):
			hud_ref.toast("Mission Complete: %s (+%d XP, +%d Dharma Coins)" % [str(m["title"]), xp, dharma_c], 5.0)


static func discover_region(region_id: String, hud_ref = null) -> void:
	var gnode: Node = Engine.get_main_loop().root.get_node_or_null("Game")
	if gnode == null or not (gnode.get("profile") is Dictionary):
		return
	var prof: Dictionary = gnode.profile
	var exp: Array = prof.get("explored_regions", ["ayodhya"])
	if not (region_id in exp):
		exp.append(region_id)
		prof["explored_regions"] = exp
		gnode.award_xp(75, 100)
		var reg := WorldMapData.get_region(region_id)
		if hud_ref != null and hud_ref.has_method("toast"):
			hud_ref.toast("Region Discovered: %s (+75 XP, +100 Dharma Coins)" % str(reg.get("name", region_id)), 4.5)
		evaluate_and_grant_achievements(hud_ref)
		SaveManager.save_profile(prof)


static func discover_landmark(lm_id: String, hud_ref = null) -> void:
	var gnode: Node = Engine.get_main_loop().root.get_node_or_null("Game")
	if gnode == null or not (gnode.get("profile") is Dictionary):
		return
	var prof: Dictionary = gnode.profile
	var disc: Array = prof.get("discovered_landmarks", [])
	if not (lm_id in disc):
		disc.append(lm_id)
		prof["discovered_landmarks"] = disc
		var ft: Array = prof.get("unlocked_fast_travel", ["ayodhya_palace"])
		if not (lm_id in ft):
			ft.append(lm_id)
			prof["unlocked_fast_travel"] = ft
		gnode.award_xp(40, 50)
		var lm := WorldMapData.get_landmark(lm_id)
		if hud_ref != null and hud_ref.has_method("toast") and not lm.is_empty():
			hud_ref.toast("Discovered %s — Fast Travel & Atlas Updated!" % str(lm["name"]), 3.5)
		SaveManager.save_profile(prof)


static func unlock_item_reward(item_id: String, hud_ref = null) -> void:
	var gnode: Node = Engine.get_main_loop().root.get_node_or_null("Game")
	if gnode == null or not (gnode.get("profile") is Dictionary):
		return
	var prof: Dictionary = gnode.profile
	var unlocked: Array = prof.get("unlocked_items", [])
	if not (item_id in unlocked):
		unlocked.append(item_id)
		prof["unlocked_items"] = unlocked
		var item := InventoryDatabase.get_item(item_id)
		if hud_ref != null and hud_ref.has_method("toast") and not item.is_empty():
			hud_ref.toast("Sacred Item Unlocked: %s!" % str(item["name"]), 4.5)
		evaluate_and_grant_achievements(hud_ref)
		SaveManager.save_profile(prof)


static func evaluate_and_grant_achievements(hud_ref = null) -> void:
	var ml := Engine.get_main_loop() as SceneTree
	var am: Node = ml.root.get_node_or_null("AchievementManager") if ml != null else null
	if am != null and am.has_method("evaluate_all"):
		am.evaluate_all()
		return
	var gnode: Node = Engine.get_main_loop().root.get_node_or_null("Game")
	if gnode == null or not (gnode.get("profile") is Dictionary):
		return
	var prof: Dictionary = gnode.profile
	var saved_achs: Array = prof.get("achievements", [])
	var titles: Array = prof.get("titles", ["Prince of Ayodhya", "Seeker of Dharma"])
	var changed := false
	for a in ProgressionDatabase.ACHIEVEMENTS:
		var ev := ProgressionDatabase.evaluate_achievement(a, prof)
		var tname := str(a["title"])
		if bool(ev["unlocked"]) and not (tname in saved_achs):
			saved_achs.append(tname)
			prof["achievements"] = saved_achs
			prof["currency"] = int(prof.get("currency", 0)) + int(a.get("reward_dharma", 50))
			prof["divya_tokens"] = int(prof.get("divya_tokens", 0)) + int(a.get("reward_divya", 1))
			var gt := str(a.get("grant_title", ""))
			if gt != "" and not (gt in titles):
				titles.append(gt)
				prof["titles"] = titles
			changed = true
			if hud_ref != null and hud_ref.has_method("toast"):
				hud_ref.toast("Achievement Unlocked: %s (+%d Divya Tokens)" % [tname, int(a.get("reward_divya", 1))], 4.5)
	if changed:
		SaveManager.save_profile(prof)
