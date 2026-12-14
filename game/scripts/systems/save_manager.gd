class_name SaveManager
extends Node

const SAVE_PATH := "user://savegame.json"
const PROFILE_PATH := "user://profile.json"
const SAVE_VERSION := 3

const _WC := preload("res://scripts/systems/world_config.gd")
const _WMD := preload("res://scripts/systems/world_map_data.gd")


static func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func save_game(data: Dictionary) -> bool:
	var raw_lp = data.get("logical_pos", data.get("player_pos", [_WC.START_LOGICAL_POS.x, _WC.START_LOGICAL_POS.y, _WC.START_LOGICAL_POS.z]))
	var lp_arr := [float(raw_lp[0]), float(raw_lp[1]), float(raw_lp[2])] if (raw_lp is Array and raw_lp.size() >= 3) else [_WC.START_LOGICAL_POS.x, _WC.START_LOGICAL_POS.y, _WC.START_LOGICAL_POS.z]
	var reg := _WC.get_region_at_logical(Vector3(lp_arr[0], lp_arr[1], lp_arr[2]))
	var payload := {
		"save_version": SAVE_VERSION,
		"version": SAVE_VERSION,
		"map_name": str(data.get("map_name", "OpenWorld")),
		"region_id": str(data.get("region_id", str(reg.get("id", "ayodhya")))),
		"selected_character": str(data.get("selected_character", "rama")),
		"dharma": int(data.get("dharma", 0)),
		"player_hp": float(data.get("player_hp", 100.0)),
		"player_pos": lp_arr,
		"logical_pos": lp_arr,
		"player_yaw": float(data.get("player_yaw", 0.0)),
		"mounted_kind": str(data.get("mounted_kind", "")),
		"world_mounts": data.get("world_mounts", []),
		"completed_quests": data.get("completed_quests", []),
		"discovered_landmarks": data.get("discovered_landmarks", []),
		"explored_regions": data.get("explored_regions", []),
		"discovered_cells": data.get("discovered_cells", []),
		"world_seed": int(data.get("world_seed", 108108)),
		"looted_containers": data.get("looted_containers", []),
		"bridge_placed": int(data.get("bridge_placed", 0)),
		"boss_defeated": bool(data.get("boss_defeated", false)),
		"mission_state": data.get("mission_state", {}),
		"survival_state": data.get("survival_state", {}),
		"companion_state": data.get("companion_state", {}),
		"checkpoint_state": data.get("checkpoint_state", {}),
	}
	var tmp_path := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_dst := ProjectSettings.globalize_path(SAVE_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(abs_dst, ProjectSettings.globalize_path(SAVE_PATH + ".bak"))
	DirAccess.rename_absolute(abs_tmp, abs_dst)
	return true


static func load_game() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) != OK or not (j.data is Dictionary):
		return {}
	var d := j.data as Dictionary
	var has_valid_key := (
		(d.has("map_name") and d["map_name"] is String)
		or d.has("logical_pos")
		or d.has("player_pos")
		or d.has("region_id")
		or d.has("selected_character")
	)
	if not has_valid_key:
		return {}
	return migrate_save(d)


static func migrate_save(raw: Dictionary) -> Dictionary:
	var ver := int(raw.get("save_version", raw.get("version", 1)))
	var d := raw.duplicate(true)
	if not (d.get("map_name") is String) or str(d.get("map_name", "")) == "":
		d["map_name"] = "OpenWorld"
	if not (d.get("selected_character") is String) or str(d.get("selected_character", "")) == "":
		d["selected_character"] = "rama"
	if not d.has("dharma"):
		d["dharma"] = 0
	if not d.has("player_hp"):
		d["player_hp"] = 120.0
	if not d.has("player_yaw"):
		d["player_yaw"] = 0.0
	if not d.has("mounted_kind"):
		d["mounted_kind"] = ""
	if not (d.get("world_mounts") is Array):
		d["world_mounts"] = []
	if not (d.get("completed_quests") is Array):
		d["completed_quests"] = []
	if not (d.get("discovered_landmarks") is Array):
		d["discovered_landmarks"] = []
	if not (d.get("explored_regions") is Array):
		d["explored_regions"] = ["ayodhya"]
	if not (d.get("discovered_cells") is Array):
		d["discovered_cells"] = ["0,-14", "0,-15", "-1,-14", "1,-14", "0,-13"]
	if not (d.get("survival_state") is Dictionary):
		d["survival_state"] = {}
	if not (d.get("companion_state") is Dictionary):
		d["companion_state"] = {}
	if not (d.get("checkpoint_state") is Dictionary):
		d["checkpoint_state"] = {}
	if not d.has("world_seed") or int(d.get("world_seed", 0)) == 0:
		d["world_seed"] = 108108
	if not (d.get("looted_containers") is Array):
		d["looted_containers"] = []
	if not (d.get("mission_state") is Dictionary):
		d["mission_state"] = {}
	if ver >= SAVE_VERSION and d.has("logical_pos") and d["logical_pos"] is Array and (d["logical_pos"] as Array).size() >= 3:
		return d

	# Migrate v1/v2/incomplete saves cleanly into 12 km x 20 km WorldConfig coordinates without overwriting disk file
	var old_map := str(d.get("map_name", "Ayodhya"))
	var old_pos_arr = d.get("player_pos", [0.0, 0.5, 0.0])
	var old_v := Vector3.ZERO
	if old_pos_arr is Array and old_pos_arr.size() >= 3:
		old_v = Vector3(float(old_pos_arr[0]), float(old_pos_arr[1]), float(old_pos_arr[2]))
	var mapped_xz := _WMD.scene_to_world_xz(old_map, old_v)
	mapped_xz.x = clampf(mapped_xz.x, _WC.WORLD_RECT.position.x + 120.0, _WC.WORLD_RECT.end.x - 120.0)
	mapped_xz.y = clampf(mapped_xz.y, -8400.0, 7950.0)
	var gy := maxf(_WC.terrain_height(mapped_xz.x, mapped_xz.y), -0.5)
	d["logical_pos"] = [mapped_xz.x, gy + 0.35, mapped_xz.y]
	if old_map in ["Ayodhya", "Vanavas", "Ram Setu", "Lanka"]:
		d["legacy_map_name"] = old_map
	var reg := _WC.get_region_at_logical(Vector3(mapped_xz.x, gy, mapped_xz.y))
	d["region_id"] = str(reg.get("id", "ayodhya"))
	d["save_version"] = SAVE_VERSION
	d["version"] = SAVE_VERSION
	d["migrated_from_version"] = ver
	print("SaveManager: Migrated legacy v%d save (%s -> region=%s @ %.1f, %.1f, %.1f)" % [ver, old_map, d["region_id"], mapped_xz.x, gy + 0.35, mapped_xz.y])
	return d


static func clear_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


static func default_profile() -> Dictionary:
	return {
		"profile_version": 2,
		"player_name": "Sri Rama",
		"avatar_id": "rama",
		"level": 1,
		"xp": 0,
		"xp_next": 100,
		"currency": 250,
		"divya_tokens": 3,
		"missions_completed": 0,
		"enemies_defeated": 0,
		"bosses_defeated": 0,
		"completed_levels": [],
		"achievements": [],
		"achievements_data": {},
		"titles": ["Prince of Ayodhya", "Seeker of Dharma"],
		"equipped_title": "Seeker of Dharma",
		"selected_character": "rama",
		"equipped_weapon": "kodanda_bow",
		"equipped_slots": {
			"outfit": "vanavasa_garb_saffron",
			"weapon": "kodanda_bow",
			"crown": "surya_mukuta",
			"armour": "dharma_kavacha",
			"accessory": "rudraksha_mala",
			"relic": "agneyastra_seal",
		},
		"unlocked_items": ["kodanda_bow", "divya_arrows", "hanuman_gada", "vanavasa_garb_saffron", "surya_mukuta", "dharma_kavacha", "rudraksha_mala", "agneyastra_seal"],
		"explored_regions": ["ayodhya"],
		"discovered_cells": ["0,-14", "0,-15", "-1,-14", "1,-14", "0,-13"],
		"discovered_landmarks": ["ayodhya_palace", "sarayu_ghat", "ayodhya_temple", "royal_stables"],
		"unlocked_fast_travel": ["ayodhya_palace"],
		"active_destination": "sarayu_ghat",
		"mount_distance_m": {"horse": 0.0, "elephant": 0.0},
		"seen_mount_tutorials": [],
		"journal_expanded": true,
		"minimap_north_up": true,
		"character_stats": {
			"rama": {"missions": 0, "defeated": 0, "time_min": 0},
			"lakshmana": {"missions": 0, "defeated": 0, "time_min": 0},
			"hanuman": {"missions": 0, "defeated": 0, "time_min": 0},
			"ravana": {"missions": 0, "defeated": 0, "time_min": 0},
			"jatayu": {"missions": 0, "defeated": 0, "time_min": 0},
		},
	}


static func save_profile(profile: Dictionary) -> bool:
	var f := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(profile, "\t"))
	f.close()
	return true


static func load_profile() -> Dictionary:
	var base := default_profile()
	if not FileAccess.file_exists(PROFILE_PATH):
		return base
	var f := FileAccess.open(PROFILE_PATH, FileAccess.READ)
	if f == null:
		return base
	var j := JSON.new()
	if j.parse(f.get_as_text()) != OK or not (j.data is Dictionary):
		f.close()
		return base
	f.close()
	var parsed: Dictionary = j.data as Dictionary
	for k in base.keys():
		if not parsed.has(k):
			parsed[k] = base[k]
		elif base[k] is Dictionary and parsed[k] is Dictionary:
			for sk in (base[k] as Dictionary).keys():
				if not (parsed[k] as Dictionary).has(sk):
					(parsed[k] as Dictionary)[sk] = (base[k] as Dictionary)[sk]
	return parsed
