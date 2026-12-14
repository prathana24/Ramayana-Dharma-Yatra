class_name SurvivalCombatDB
extends RefCounted

## Data-Driven Loader & State Manager for B1 Survival & Combat Core:
## Hunger, Timed-Interrupted Healing, Bows, Arrow Types (Ordinary/Fire/Piercing/Divine),
## Quiver Reload, Inventory Slot/Weight Capacity, and Enemy Archetype Tables.

const SURVIVAL_PATH := "res://data/survival_combat.json"
const ARCHETYPES_PATH := "res://data/enemy_archetypes.json"
const ARROW_ORDER := ["ordinary", "fire", "piercing", "divine"]

static var _loaded := false
static var _sc_data: Dictionary = {}
static var _arch_data: Dictionary = {}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(SURVIVAL_PATH):
		var f := FileAccess.open(SURVIVAL_PATH, FileAccess.READ)
		if f != null:
			var j := JSON.new()
			if j.parse(f.get_as_text()) == OK and j.data is Dictionary:
				_sc_data = j.data as Dictionary
			f.close()
	if FileAccess.file_exists(ARCHETYPES_PATH):
		var f2 := FileAccess.open(ARCHETYPES_PATH, FileAccess.READ)
		if f2 != null:
			var j2 := JSON.new()
			if j2.parse(f2.get_as_text()) == OK and j2.data is Dictionary:
				_arch_data = j2.data as Dictionary
			f2.close()


static func get_hunger_spec() -> Dictionary:
	_ensure_loaded()
	return _sc_data.get("hunger", {})


static func get_heal_spec() -> Dictionary:
	_ensure_loaded()
	return _sc_data.get("healing", {})


static func get_inventory_limits() -> Dictionary:
	_ensure_loaded()
	return _sc_data.get("inventory", {"max_slots": 24, "max_weight": 38.0})


static func get_bow_spec(bow_id: String) -> Dictionary:
	_ensure_loaded()
	var bows: Dictionary = _sc_data.get("bows", {})
	return bows.get(bow_id, bows.get("kodanda_bow", {}))


static func get_all_bows() -> Dictionary:
	_ensure_loaded()
	return _sc_data.get("bows", {})


static func get_arrow_spec(arrow_id: String) -> Dictionary:
	_ensure_loaded()
	var arrows: Dictionary = _sc_data.get("arrows", {})
	return arrows.get(arrow_id, arrows.get("ordinary", {}))


static func get_consumable_spec(cid: String) -> Dictionary:
	_ensure_loaded()
	var cons: Dictionary = _sc_data.get("consumables", {})
	return cons.get(cid, {})


static func get_all_consumables() -> Dictionary:
	_ensure_loaded()
	return _sc_data.get("consumables", {})


static func get_archetype_spec(arch_id: String) -> Dictionary:
	_ensure_loaded()
	var archs: Dictionary = _arch_data.get("archetypes", {})
	return archs.get(arch_id, archs.get("rakshasa", {}))


static func get_region_difficulty_mult(region_id: String) -> float:
	_ensure_loaded()
	var rmults: Dictionary = _arch_data.get("region_multipliers", {})
	return float(rmults.get(region_id, 1.0))


static func hero_spawn_filter(selected_character: String) -> Dictionary:
	_ensure_loaded()
	var tbl: Dictionary = _arch_data.get("antagonist_table", {})
	return tbl.get(selected_character.to_lower(), {"spawn_ravana": selected_character.to_lower() == "rama", "antagonist_id": "ravana"})


static func create_default_state() -> Dictionary:
	_ensure_loaded()
	var loaded := {}
	var reserve := {}
	var arrows: Dictionary = _sc_data.get("arrows", {})
	for aid in ARROW_ORDER:
		var spec: Dictionary = arrows.get(aid, {})
		loaded[aid] = int(spec.get("initial_loaded", 0))
		reserve[aid] = int(spec.get("initial_reserve", 0))
	var bag := {}
	var cons: Dictionary = _sc_data.get("consumables", {})
	for cid in cons.keys():
		var q := int((cons[cid] as Dictionary).get("initial_qty", 0))
		if q > 0:
			bag[str(cid)] = q
	var hspec := get_hunger_spec()
	return {
		"hunger": float(hspec.get("initial", 92.0)),
		"active_bow": "kodanda_bow",
		"unlocked_bows": ["tapasvi_ash_bow", "kodanda_bow"],
		"active_arrow": "ordinary",
		"arrows_loaded": loaded,
		"arrows_reserve": reserve,
		"bag_consumables": bag,
	}


static func compute_bag_usage(state: Dictionary, extra_equip_count: int = 0) -> Dictionary:
	_ensure_loaded()
	var limits := get_inventory_limits()
	var max_slots := int(limits.get("max_slots", 24))
	var max_w := float(limits.get("max_weight", 38.0))
	var slots_used := extra_equip_count
	var weight_used := float(extra_equip_count) * 1.2

	var bows: Dictionary = _sc_data.get("bows", {})
	for bid in state.get("unlocked_bows", []):
		if bows.has(str(bid)):
			slots_used += 1
			weight_used += float((bows[str(bid)] as Dictionary).get("weight", 2.5))

	var loaded: Dictionary = state.get("arrows_loaded", {})
	var reserve: Dictionary = state.get("arrows_reserve", {})
	for aid in ARROW_ORDER:
		var cnt := int(loaded.get(aid, 0)) + int(reserve.get(aid, 0))
		if cnt > 0:
			slots_used += 1
			var aspec := get_arrow_spec(aid)
			weight_used += float(cnt) * float(aspec.get("weight_per_arrow", 0.05))

	var bag: Dictionary = state.get("bag_consumables", {})
	for cid in bag.keys():
		var q := int(bag[cid])
		if q > 0:
			slots_used += 1
			var cspec := get_consumable_spec(str(cid))
			weight_used += float(q) * float(cspec.get("weight", 0.5))

	return {
		"slots": slots_used,
		"max_slots": max_slots,
		"weight": snappedf(weight_used, 0.1),
		"max_weight": max_w,
		"overloaded": slots_used > max_slots or weight_used > max_w,
	}


static func can_fit_in_bag(state: Dictionary, add_slots: int, add_weight: float, extra_equip_count: int = 0) -> bool:
	var u := compute_bag_usage(state, extra_equip_count)
	return (int(u["slots"]) + add_slots) <= int(u["max_slots"]) and (float(u["weight"]) + add_weight) <= float(u["max_weight"])
