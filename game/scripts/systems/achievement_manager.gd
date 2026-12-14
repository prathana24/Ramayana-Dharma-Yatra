extends Node

## Event-Driven Achievement Manager Autoload.
## Zero achievements are unlocked at clean game start.
## Evaluates Exploration, Combat, Mounts & Campaign milestones on actual gameplay signals,
## guarantees idempotent reward_claimed payouts, records ISO timestamps, and notifies HUD.

signal achievement_unlocked(ach_def: Dictionary, record: Dictionary)
signal achievements_changed

const ACHIEVEMENT_DEFS := [
	{
		"id": "ach_path_dharma",
		"category": "Campaign",
		"title": "Path of Dharma",
		"description": "Complete your first story mission on the road of righteousness.",
		"reward_dharma": 60,
		"reward_divya": 1,
		"grant_title": "Prince of Ayodhya",
		"check_type": "missions_completed",
		"target": 1,
	},
	{
		"id": "ach_panchavati_hero",
		"category": "Campaign",
		"title": "Pilgrim of Panchavati",
		"description": "Complete the full 7-step Journey to Panchavati expedition.",
		"reward_dharma": 150,
		"reward_divya": 2,
		"grant_title": "Walker of the Exile",
		"check_type": "completed_mission",
		"target": "m_journey_to_panchavati",
	},
	{
		"id": "ach_bridge_builder",
		"category": "Campaign",
		"title": "Architect of Ram Setu",
		"description": "Complete the Ram Setu coastal crossing chronicle.",
		"reward_dharma": 220,
		"reward_divya": 2,
		"grant_title": "Setu-Bandha",
		"check_type": "completed_mission",
		"target": "m_ram_setu_causeway",
	},
	{
		"id": "ach_cartographer",
		"category": "Exploration",
		"title": "Cartographer of Bharatavarsha",
		"description": "Discover 3 or more regions on foot or mount in the continuous world.",
		"reward_dharma": 140,
		"reward_divya": 2,
		"grant_title": "Pathfinder of Dharma",
		"check_type": "regions_explored",
		"target": 3,
	},
	{
		"id": "ach_world_voyager",
		"category": "Exploration",
		"title": "Across Sea & Kingdom",
		"description": "Explore 5 regions from Ayodhya through Dandakaranya, Ram Setu & Lanka.",
		"reward_dharma": 300,
		"reward_divya": 3,
		"grant_title": "Wanderer of Bharatavarsha",
		"check_type": "regions_explored",
		"target": 5,
	},
	{
		"id": "ach_landmark_seeker",
		"category": "Exploration",
		"title": "Chronicler of Sacred Sites",
		"description": "Discover 8 or more landmarks across temples, ashrams & forts.",
		"reward_dharma": 120,
		"reward_divya": 1,
		"grant_title": "Lore Keeper",
		"check_type": "discovered_landmarks",
		"target": 8,
	},
	{
		"id": "ach_first_skirmish",
		"category": "Combat",
		"title": "Defender of the Forest",
		"description": "Defeat 3 Rakshasa enemies threatening Dandakaranya or Lanka.",
		"reward_dharma": 80,
		"reward_divya": 1,
		"grant_title": "Bow-Wielder",
		"check_type": "enemies_defeated",
		"target": 3,
	},
	{
		"id": "ach_warrior_elite",
		"category": "Combat",
		"title": "Vanquisher of Rakshasas",
		"description": "Defeat 10 hostile forces across your journey.",
		"reward_dharma": 180,
		"reward_divya": 2,
		"grant_title": "Kodanda Striker",
		"check_type": "enemies_defeated",
		"target": 10,
	},
	{
		"id": "ach_victor_lanka",
		"category": "Combat",
		"title": "Victor of Lanka",
		"description": "Vanquish Ravana at Trikuta Citadel to restore Dharma.",
		"reward_dharma": 450,
		"reward_divya": 4,
		"grant_title": "Lanka-Vijayi",
		"check_type": "bosses_defeated",
		"target": 1,
	},
	{
		"id": "ach_rider_first",
		"category": "Mounts",
		"title": "Sindhu Equestrian",
		"description": "Travel 100 m riding a War Horse or Royal Elephant.",
		"reward_dharma": 90,
		"reward_divya": 1,
		"grant_title": "Ashva Rider",
		"check_type": "mount_total_m",
		"target": 100,
	},
	{
		"id": "ach_rider_far",
		"category": "Mounts",
		"title": "Courier of the Realm",
		"description": "Cover 1,000 m mounted across Kosala & Dandakaranya.",
		"reward_dharma": 220,
		"reward_divya": 2,
		"grant_title": "Royal Outrider",
		"check_type": "mount_total_m",
		"target": 1000,
	},
]


func _ready() -> void:
	call_deferred("_connect_events")


func _connect_events() -> void:
	var gm := get_node_or_null("/root/Game")
	if gm != null:
		if not gm.profile_updated.is_connected(evaluate_all):
			gm.profile_updated.connect(evaluate_all)
		if gm.has_signal("mount_distance_updated") and not gm.mount_distance_updated.is_connected(_on_mount_distance):
			gm.mount_distance_updated.connect(_on_mount_distance)
	var mm := get_node_or_null("/root/MissionManager")
	if mm != null and not mm.mission_completed.is_connected(_on_mission_completed):
		mm.mission_completed.connect(_on_mission_completed)


func _on_mission_completed(_mid: String, _rew: Dictionary) -> void:
	evaluate_all()


func _on_mount_distance(_kind: String, _tot: float) -> void:
	evaluate_all()


func evaluate_progress(ach: Dictionary, profile: Dictionary) -> Dictionary:
	var aid := str(ach["id"])
	var ctype := str(ach.get("check_type", "missions_completed"))
	var target = ach.get("target", 1)
	var cur := 0
	var tgt_num := 1
	var cond_met := false

	match ctype:
		"missions_completed":
			cur = int(profile.get("missions_completed", 0))
			tgt_num = int(target)
			cond_met = cur >= tgt_num
		"completed_mission":
			var mlist: Array = profile.get("completed_missions_list", [])
			var lvls: Array = profile.get("completed_levels", [])
			cond_met = (str(target) in mlist) or (str(target) in lvls)
			cur = 1 if cond_met else 0
			tgt_num = 1
		"regions_explored":
			var regs: Array = profile.get("explored_regions", [])
			cur = regs.size()
			tgt_num = int(target)
			cond_met = cur >= tgt_num
		"discovered_landmarks":
			var dls: Array = profile.get("discovered_landmarks", [])
			cur = dls.size()
			tgt_num = int(target)
			cond_met = cur >= tgt_num
		"enemies_defeated":
			cur = int(profile.get("enemies_defeated", 0))
			tgt_num = int(target)
			cond_met = cur >= tgt_num
		"bosses_defeated":
			cur = int(profile.get("bosses_defeated", 0))
			tgt_num = int(target)
			cond_met = cur >= tgt_num
		"mount_total_m":
			var md: Dictionary = profile.get("mount_distance_m", {})
			cur = int(roundf(float(md.get("horse", 0.0)) + float(md.get("elephant", 0.0))))
			tgt_num = int(target)
			cond_met = cur >= tgt_num

	var records: Dictionary = profile.get("achievements_data", {})
	var rec: Dictionary = records.get(aid, {}) if records is Dictionary else {}
	var unlocked := cond_met or not rec.is_empty()
	if unlocked:
		cur = maxi(cur, tgt_num)
	return {
		"unlocked": unlocked,
		"current": mini(cur, tgt_num),
		"target": tgt_num,
		"unlocked_at": str(rec.get("unlocked_at", "")),
		"reward_claimed": bool(rec.get("reward_claimed", false)),
	}


var _evaluating := false


func evaluate_all() -> void:
	if _evaluating:
		return
	var gm := get_node_or_null("/root/Game")
	if gm == null or not (gm.get("profile") is Dictionary):
		return
	_evaluating = true
	var prof: Dictionary = gm.profile
	var records: Dictionary = prof.get("achievements_data", {})
	if not (records is Dictionary):
		records = {}
	var titles: Array = prof.get("titles", ["Prince of Ayodhya", "Seeker of Dharma"])
	var legacy_list: Array = prof.get("achievements", [])
	var changed := false

	for ach in ACHIEVEMENT_DEFS:
		var aid := str(ach["id"])
		var ev := evaluate_progress(ach, prof)
		if bool(ev["unlocked"]) and not records.has(aid):
			var stamp := Time.get_datetime_string_from_system(false, true)
			var rec := {"unlocked_at": stamp, "reward_claimed": true}
			records[aid] = rec
			prof["achievements_data"] = records
			var tname := str(ach["title"])
			if not (tname in legacy_list):
				legacy_list.append(tname)
				prof["achievements"] = legacy_list
			prof["currency"] = int(prof.get("currency", 0)) + int(ach.get("reward_dharma", 50))
			prof["divya_tokens"] = int(prof.get("divya_tokens", 0)) + int(ach.get("reward_divya", 1))
			var gt := str(ach.get("grant_title", ""))
			if gt != "" and not (gt in titles):
				titles.append(gt)
				prof["titles"] = titles
			changed = true

			var aud := get_node_or_null("/root/Audio")
			if aud != null and aud.has_method("play_sfx"):
				aud.play_sfx("chest")
			var gs := get_node_or_null("/root/GuidanceSystem")
			if gs != null and gs.has_method("queue_notification"):
				gs.queue_notification("Achievement Unlocked: %s (+%d Dharma, +%d Divya)" % [tname, int(ach.get("reward_dharma", 50)), int(ach.get("reward_divya", 1))], 4.5, "achievement")
			achievement_unlocked.emit(ach, rec)

	if changed:
		SaveManager.save_profile(prof)
		achievements_changed.emit()
	_evaluating = false


func get_unlocked_count() -> int:
	var gm := get_node_or_null("/root/Game")
	var prof: Dictionary = gm.profile if (gm != null and gm.get("profile") is Dictionary) else SaveManager.load_profile()
	var cnt := 0
	for a in ACHIEVEMENT_DEFS:
		if bool(evaluate_progress(a, prof)["unlocked"]):
			cnt += 1
	return cnt
