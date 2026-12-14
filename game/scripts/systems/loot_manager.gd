class_name LootManager
extends RefCounted

## Data-Driven Tiered & Seeded Loot System (M2).
## Loads res://data/loot_tables.json, rolls deterministically using FNV-1a(world_seed, container_id),
## enforces FactionRules (peaceful villages drop supplies only, never weapons),
## and assigns per-POI loot containers synced with SaveManager persistence.

const LOOT_TABLES_PATH := "res://data/loot_tables.json"
const _IDB := preload("res://scripts/systems/inventory_database.gd")
const _PDB := preload("res://scripts/systems/poi_database.gd")
const _WC := preload("res://scripts/systems/world_config.gd")

const RARITY_RANK := {
	"Common": 1.0,
	"Rare": 2.0,
	"Epic": 3.0,
	"Divine": 4.0,
	"Mythic": 5.0,
}

static var _loaded := false
static var _data: Dictionary = {}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(LOOT_TABLES_PATH):
		push_warning("LootManager: Missing %s" % LOOT_TABLES_PATH)
		return
	var f := FileAccess.open(LOOT_TABLES_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) == OK and j.data is Dictionary:
		_data = j.data as Dictionary


static func _fnv1a_32(txt: String) -> int:
	var h: int = 2166136261
	var bytes := txt.to_utf8_buffer()
	for b in bytes:
		h = (h ^ int(b)) & 0x7FFFFFFF
		h = (h * 16777619) & 0x7FFFFFFF
	return maxi(1, h)


static func get_container_spec(ctype: String) -> Dictionary:
	_ensure_loaded()
	var ctypes: Dictionary = _data.get("container_types", {})
	return ctypes.get(ctype, ctypes.get("village_supply", {}))


static func get_tier_spec(tier: int) -> Dictionary:
	_ensure_loaded()
	var tiers: Dictionary = _data.get("tiers", {})
	var k := str(clampi(tier, 1, 4))
	return tiers.get(k, {})


static func roll_loot(world_seed: int, container_id: String, tier: int, container_type: String = "bastion_chest", forced_item_id: String = "") -> Dictionary:
	_ensure_loaded()
	var c_spec := get_container_spec(container_type)
	var eff_tier := clampi(int(c_spec.get("tier", tier)) if tier <= 0 else tier, 1, 4)
	var t_spec := get_tier_spec(eff_tier)
	var allow_weapons := bool(t_spec.get("allow_weapons", false)) and bool(c_spec.get("allow_weapons", true))

	var rng := RandomNumberGenerator.new()
	rng.seed = _fnv1a_32("%d:%s:%d:%s" % [world_seed, container_id, eff_tier, container_type])

	# Roll target rarity using tier rarity weights
	var rweights: Dictionary = t_spec.get("rarity_weights", {"Common": 1.0})
	var target_rarity := _pick_weighted_rarity(rng, rweights)

	var item_id := forced_item_id
	var rolled_rarity := target_rarity
	if item_id == "":
		var item_chance := float(t_spec.get("item_chance", 0.0))
		var pool: Array = t_spec.get("item_pool", [])
		if not pool.is_empty() and rng.randf() <= item_chance:
			var candidates := _filter_pool(pool, target_rarity, allow_weapons)
			if candidates.is_empty():
				candidates = _filter_pool(pool, "", allow_weapons)
			if not candidates.is_empty():
				item_id = str(candidates[rng.randi_range(0, candidates.size() - 1)])

	if item_id != "":
		var it := _IDB.get_item(item_id)
		if not it.is_empty():
			rolled_rarity = str(it.get("rarity", rolled_rarity))
			if (not allow_weapons) and str(it.get("slot", "")) == "weapon":
				item_id = ""
				rolled_rarity = "Common"

	var arrows_rng: Array = t_spec.get("arrows", [6, 12])
	var heal_rng: Array = t_spec.get("healing", [15, 30])
	var dhar_rng: Array = t_spec.get("dharma", [20, 40])
	var arrows := rng.randi_range(int(arrows_rng[0]), int(arrows_rng[1]))
	var healing := rng.randi_range(int(heal_rng[0]), int(heal_rng[1]))
	var dharma := rng.randi_range(int(dhar_rng[0]), int(dhar_rng[1]))

	# B1 Survival & Combat additions: arrow_type, food/heal consumables, and bow tier drops
	var at_weights: Dictionary = t_spec.get("arrow_type_weights", {"ordinary": 1.0})
	var arrow_type := _pick_weighted_key(rng, at_weights, "ordinary")
	if eff_tier < 4 and arrow_type == "divine":
		arrow_type = "piercing"
	if arrow_type == "divine":
		arrows = clampi(int(arrows / 8), 2, 4)
	elif arrow_type == "fire" or arrow_type == "piercing":
		arrows = clampi(int(arrows / 2), 4, 12)

	var consumables_out: Dictionary = {}
	var c_pool: Array = t_spec.get("consumable_pool", [])
	var food_id := ""
	var food_qty := 0
	var heal_id := ""
	var heal_qty := 0
	if not c_pool.is_empty():
		var c_count := 1 if eff_tier <= 2 else 2
		for _ci in range(c_count):
			var cid := str(c_pool[rng.randi_range(0, c_pool.size() - 1)])
			consumables_out[cid] = int(consumables_out.get(cid, 0)) + 1
			if cid in ["forest_fruits", "roasted_roots", "royal_provisions"]:
				food_id = cid
				food_qty += 1
			else:
				heal_id = cid
				heal_qty += 1

	var bow_id := ""
	if allow_weapons:
		var b_pool: Array = t_spec.get("bow_pool", [])
		if not b_pool.is_empty() and rng.randf() <= (0.28 + 0.12 * float(eff_tier)):
			bow_id = str(b_pool[rng.randi_range(0, b_pool.size() - 1)])

	return {
		"container_id": container_id,
		"container_type": container_type,
		"display_name": str(c_spec.get("display_name", "Treasure Chest")),
		"tier": eff_tier,
		"rarity": rolled_rarity,
		"rarity_rank": float(RARITY_RANK.get(rolled_rarity, 1.0)),
		"item_id": item_id,
		"arrows": arrows,
		"arrow_type": arrow_type,
		"bow_id": bow_id,
		"consumables": consumables_out,
		"food_id": food_id,
		"food_qty": food_qty,
		"heal_id": heal_id,
		"heal_qty": heal_qty,
		"healing": healing,
		"dharma": dharma,
		"roll_seed": int(rng.seed),
	}


static func _pick_weighted_key(rng: RandomNumberGenerator, weights: Dictionary, fallback: String) -> String:
	var total := 0.0
	for k in weights.keys():
		total += maxf(0.0, float(weights[k]))
	if total <= 0.0:
		return fallback
	var roll := rng.randf() * total
	var acc := 0.0
	for k in weights.keys():
		acc += maxf(0.0, float(weights[k]))
		if roll <= acc:
			return str(k)
	return fallback


static func _pick_weighted_rarity(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var total := 0.0
	for k in ["Common", "Rare", "Epic", "Divine", "Mythic"]:
		total += maxf(0.0, float(weights.get(k, 0.0)))
	if total <= 0.0:
		return "Common"
	var roll := rng.randf() * total
	var acc := 0.0
	for k in ["Common", "Rare", "Epic", "Divine", "Mythic"]:
		acc += maxf(0.0, float(weights.get(k, 0.0)))
		if roll <= acc:
			return k
	return "Common"


static func _filter_pool(pool: Array, want_rarity: String, allow_weapons: bool) -> Array[String]:
	var out: Array[String] = []
	for raw_id in pool:
		var iid := str(raw_id)
		var it := _IDB.get_item(iid)
		if it.is_empty():
			continue
		if (not allow_weapons) and str(it.get("slot", "")) == "weapon":
			continue
		if want_rarity == "" or str(it.get("rarity", "")) == want_rarity:
			out.append(iid)
	return out


static func build_world_container_specs() -> Array[Dictionary]:
	_ensure_loaded()
	var specs: Array[Dictionary] = []
	for poi in _PDB.get_all_pois():
		var pid := str(poi.get("id", ""))
		var ptype := str(poi.get("type", "village"))
		var tier := int(poi.get("tier", 1))
		var wp: Vector2 = poi["world_pos"]
		var is_danger := bool(poi.get("danger_poi", false))
		var is_choke := bool(poi.get("chokepoint", false))

		# Map POI type & tier cleanly onto container archetype (peaceful towns -> supplies only!)
		var ctype := "village_supply"
		match ptype:
			"village":
				ctype = "village_supply"
			"hermitage":
				ctype = "hermitage_herb"
			"market":
				ctype = "market_crate"
			"shrine":
				ctype = "shrine_vessel" if tier >= 2 else "hermitage_herb"
			"camp":
				ctype = "asura_armoury_vault" if is_danger else "camp_footlocker"
			"fort":
				ctype = "asura_armoury_vault" if is_danger else "bastion_chest"
			"gate", "bridge", "ruins":
				ctype = "bastion_chest" if (tier >= 3 or is_choke) else "camp_footlocker"

		var side := -1.0 if (int(absf(wp.y)) % 2 == 0) else 1.0
		var offset_x := (side * 12.0) if absf(wp.x - _WC.road_center_x(wp.y)) < 28.0 else 5.5
		if is_danger:
			offset_x = side * 20.5 if absf(wp.x - _WC.road_center_x(wp.y)) < 28.0 else 6.0

		specs.append({
			"id": "poi_%s_loot_a" % pid,
			"poi_id": pid,
			"region": str(poi.get("region", "")),
			"tier": tier,
			"container_type": ctype,
			"pos": Vector3(wp.x + offset_x, 0.0, wp.y + 4.5),
		})

		# Tier-4 Danger POIs ("Hot Drops") spawn a second elite vault cache inside the courtyard!
		if is_danger:
			specs.append({
				"id": "poi_%s_loot_b" % pid,
				"poi_id": pid,
				"region": str(poi.get("region", "")),
				"tier": 4,
				"container_type": "asura_armoury_vault",
				"pos": Vector3(wp.x + offset_x + 4.2, 0.0, wp.y - 4.5),
			})
	return specs
