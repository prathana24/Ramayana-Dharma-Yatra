class_name FactionRules
extends RefCounted

## Configurable Data-Driven Faction & Hostility Matrix for Ramayana: Dharma Yatra.
## Enforces single-player Dharma rules: Rama & allies may only harm hostile Asuras;
## peaceful villagers, sages, Vanaras & wildlife cannot be attacked or turn hostile.

const FACTIONS := {
	"hero": {
		"label": "Hero",
		"hostile_to_player": false,
		"attackable_by_player": false,
		"auto_aggro": false,
	},
	"friendly_npc": {
		"label": "Allied Sage / Noble",
		"hostile_to_player": false,
		"attackable_by_player": false,
		"auto_aggro": false,
	},
	"peaceful_villager": {
		"label": "Peaceful Villager / Citizen",
		"hostile_to_player": false,
		"attackable_by_player": false,
		"auto_aggro": false,
	},
	"neutral_wildlife": {
		"label": "Forest Wildlife",
		"hostile_to_player": false,
		"attackable_by_player": false,
		"auto_aggro": false,
	},
	"hostile_asura": {
		"label": "Hostile Asura / Rakshasa",
		"hostile_to_player": true,
		"attackable_by_player": true,
		"auto_aggro": true,
	},
}


static func get_faction(faction_id: String) -> Dictionary:
	return FACTIONS.get(faction_id, FACTIONS["friendly_npc"])


static func can_player_attack(faction_id: String) -> bool:
	return bool(get_faction(faction_id).get("attackable_by_player", false))


static func is_hostile_to_player(faction_id: String) -> bool:
	return bool(get_faction(faction_id).get("hostile_to_player", false))


static func can_auto_aggro_player(faction_id: String) -> bool:
	return bool(get_faction(faction_id).get("auto_aggro", false))


static func is_protected_friendly(faction_id: String) -> bool:
	return not can_player_attack(faction_id) and not is_hostile_to_player(faction_id)


static func _extract_faction(unit: Variant) -> String:
	if unit == null:
		return ""
	if unit is String:
		var s := str(unit).to_lower()
		if s in ["rama", "hero", "player"]:
			return "hero"
		if s in ["lakshmana", "companion", "friendly", "friendly_npc"]:
			return "friendly_npc"
		if s in ["hostile", "asura", "hostile_asura", "rakshasa"]:
			return "hostile_asura"
		return str(unit)
	if unit is Node:
		var n := unit as Node
		var f: Variant = n.get("faction")
		if f != null and str(f) != "":
			return str(f)
		if n.is_in_group("hostile_enemy"):
			return "hostile_asura"
		if n.is_in_group("hero") or n.name == "Player" or n.has_method("enter_mount"):
			return "hero"
		if n.is_in_group("companion") or n.is_in_group("friendly_npc"):
			return "friendly_npc"
	if unit is Dictionary:
		return str((unit as Dictionary).get("faction", "friendly_npc"))
	return "friendly_npc"


static func can_damage(attacker: Variant, target: Variant) -> bool:
	var af := _extract_faction(attacker)
	var tf := _extract_faction(target)
	if af == "" or tf == "" or af == tf:
		return false
	if af in ["hero", "friendly_npc"]:
		return is_hostile_to_player(tf) and can_player_attack(tf)
	if af == "hostile_asura":
		return tf in ["hero", "friendly_npc"]
	return false
