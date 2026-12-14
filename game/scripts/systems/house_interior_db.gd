class_name HouseInteriorDB
extends RefCounted

## Data-Driven Explorable Building & Interior Registry.
## Generates deterministic walkable house placements for every settlement, outpost,
## coastal shelter, Ram Setu guardhouse, and Lanka city district.

const DATA_PATH := "res://data/house_interiors.json"
const _PDB := preload("res://scripts/systems/poi_database.gd")
const _WC := preload("res://scripts/systems/world_config.gd")

static var _loaded := false
static var _archetypes: Dictionary = {}
static var _houses_cached := false
static var _houses: Array[Dictionary] = []


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(DATA_PATH):
		return
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return
	var j := JSON.new()
	if j.parse(f.get_as_text()) == OK and j.data is Dictionary:
		_archetypes = (j.data as Dictionary).get("archetypes", {})
	f.close()


static func get_archetype(arch_id: String) -> Dictionary:
	_ensure_loaded()
	return _archetypes.get(arch_id, _archetypes.get("forest_hut", {}))


static func _poi_ground_y(wx: float, wz: float) -> float:
	return maxf(_WC.terrain_height(wx, wz), 0.65 if _WC.is_ram_setu_causeway(wx, wz) else -0.4)


static func _fnv_hash(txt: String) -> int:
	var h: int = 2166136261
	for b in txt.to_utf8_buffer():
		h = (h ^ int(b)) & 0x7FFFFFFF
		h = (h * 16777619) & 0x7FFFFFFF
	return maxi(1, h)


static func get_all_houses() -> Array[Dictionary]:
	_ensure_loaded()
	if _houses_cached:
		return _houses
	_houses_cached = true
	_houses.clear()

	for poi in _PDB.get_all_pois():
		var pid := str(poi.get("id", ""))
		var wp: Vector2 = poi["world_pos"]
		var style := str(poi.get("compound_style", "ruins_compound"))
		var region := str(poi.get("region", "dandakaranya"))
		var is_lanka := (region == "lanka")
		var is_danger := bool(poi.get("danger_poi", false))
		var tier := int(poi.get("tier", 1))
		var side := -1.0 if (int(absf(wp.y)) % 2 == 0) else 1.0

		match style:
			"village_compound":
				var vx := wp.x + side * 16.0
				var idx := 0
				for hif in [-1.0, 0.0, 1.0]:
					var hi: float = float(hif)
					var hwx: float = vx + side * (6.0 + absf(hi) * 2.0)
					var hwz: float = wp.y + hi * 11.2
					var arch := "lanka_residential" if is_lanka else ("supply_storehouse" if idx == 1 else ("abandoned_house" if (int(absf(wp.y)) + idx) % 3 == 0 else "forest_hut"))
					_add_house("%s_h%d" % [pid, idx], pid, region, arch, hwx, hwz, side * 0.3, tier)
					idx += 1
			"lanka_city_district":
				var d_side := -1.0 if (int(absf(wp.y)) % 2 == 0) else 1.0
				var d_idx := 0
				for gx in [-1, 0, 1]:
					for gz in [-1, 0, 1]:
						var hwx: float = wp.x + d_side * 24.0 + float(gx) * 15.5
						var hwz: float = wp.y + float(gz) * 15.5
						var arch := "lanka_armoury_house" if (is_danger or d_idx % 4 == 0) else "lanka_residential"
						_add_house("%s_d%d" % [pid, d_idx], pid, region, arch, hwx, hwz, float(gx + gz) * 0.15, tier)
						d_idx += 1
			"hermitage_compound":
				var hx := wp.x - 16.5
				var arch := "forest_hut"
				_add_house("%s_hut0" % pid, pid, region, arch, hx + 5.5, wp.y + 8.5, 0.25, 1)
				_add_house("%s_hut1" % pid, pid, region, "supply_storehouse", hx - 6.5, wp.y - 8.5, -0.25, 2)
			"traveler_camp", "mount_stables":
				var cs := 1.0 if (int(absf(wp.y)) % 2 == 0) else -1.0
				var cx_w := wp.x + cs * 14.5
				var arch := "asura_occupied_house" if (region == "ram_setu" or is_lanka or tier >= 3) else "supply_storehouse"
				_add_house("%s_sh0" % pid, pid, region, arch, cx_w + cs * 7.5, wp.y + 7.5, cs * 0.4, tier)
			"danger_fort":
				var fx_dir := -1.0 if (int(absf(wp.y)) % 2 == 0) else 1.0
				var c_wx := wp.x + fx_dir * 28.0
				var arch := "lanka_armoury_house" if is_lanka else "asura_occupied_house"
				_add_house("%s_bar0" % pid, pid, region, arch, c_wx - 11.5, wp.y + 12.0, 0.2, 4)
				_add_house("%s_bar1" % pid, pid, region, arch, c_wx + 11.5, wp.y - 12.0, -0.2, 4)
			"ruins_compound":
				if region in ["dandakaranya", "southern_coast", "lanka"]:
					var arch := "lanka_residential" if is_lanka else "abandoned_house"
					_add_house("%s_ruin0" % pid, pid, region, arch, wp.x - side * 14.0, wp.y + 6.0, side * 0.35, tier)

	# Regional Settlement & Outpost Clusters to reach ~620 accessible houses across Bharatavarsha & Lanka
	var clusters := [
		["ayodhya_suburb_n", "ayodhya", Vector2(-120.0, -7050.0), 18, ["supply_storehouse", "forest_hut", "abandoned_house"], 1],
		["ayodhya_suburb_e", "ayodhya", Vector2(140.0, -6950.0), 18, ["supply_storehouse", "forest_hut"], 1],
		["tamasa_outskirts", "ayodhya", Vector2(-140.0, -6220.0), 22, ["forest_hut", "supply_storehouse", "abandoned_house"], 1],
		["shringaverapura_ext", "ayodhya", Vector2(150.0, -5720.0), 22, ["forest_hut", "supply_storehouse"], 1],
		["chitrakoot_village", "dandakaranya", Vector2(-180.0, -5050.0), 34, ["forest_hut", "abandoned_house", "supply_storehouse"], 2],
		["bharadwaja_settlement", "dandakaranya", Vector2(180.0, -4520.0), 34, ["forest_hut", "supply_storehouse", "abandoned_house"], 2],
		["chitrakoot_hills", "dandakaranya", Vector2(-210.0, -4020.0), 32, ["forest_hut", "asura_occupied_house", "supply_storehouse"], 2],
		["agastya_hamlet", "dandakaranya", Vector2(190.0, -3420.0), 32, ["forest_hut", "supply_storehouse", "abandoned_house"], 2],
		["godavari_hamlet", "dandakaranya", Vector2(-170.0, -2860.0), 32, ["forest_hut", "supply_storehouse", "abandoned_house"], 2],
		["panchavati_village", "dandakaranya", Vector2(180.0, -2760.0), 36, ["forest_hut", "supply_storehouse", "asura_occupied_house"], 2],
		["shabari_outpost", "dandakaranya", Vector2(-160.0, -1080.0), 28, ["forest_hut", "abandoned_house", "supply_storehouse"], 2],
		["kishkindha_ext", "dandakaranya", Vector2(190.0, 460.0), 32, ["forest_hut", "supply_storehouse", "asura_occupied_house"], 3],
		["coast_village", "southern_coast", Vector2(-210.0, 2660.0), 34, ["supply_storehouse", "forest_hut", "asura_occupied_house"], 3],
		["dhanushkodi_port", "southern_coast", Vector2(160.0, 3000.0), 26, ["supply_storehouse", "asura_occupied_house"], 3],
		["setu_guard_n", "ram_setu", Vector2(-18.0, 3320.0), 6, ["asura_occupied_house", "supply_storehouse"], 3],
		["setu_guard_s", "ram_setu", Vector2(18.0, 3880.0), 6, ["asura_occupied_house", "supply_storehouse"], 3],
		["lanka_harbour_w", "lanka", Vector2(-180.0, 4280.0), 26, ["lanka_residential", "lanka_armoury_house"], 4],
		["lanka_suburb_e", "lanka", Vector2(210.0, 5240.0), 26, ["lanka_residential", "lanka_armoury_house"], 4],
		["lanka_citadel_w", "lanka", Vector2(-220.0, 6080.0), 22, ["lanka_armoury_house", "lanka_residential"], 4],
	]
	for cl in clusters:
		var cid_base: String = str(cl[0])
		var reg_id: String = str(cl[1])
		var center: Vector2 = cl[2]
		var count: int = int(cl[3])
		var arch_pool: Array = cl[4]
		var cl_tier: int = int(cl[5])
		var cols := 4
		for i in range(count):
			var gx := i % cols
			var gz := int(i / cols)
			var hwx: float = center.x + (float(gx) - 1.5) * 18.0 + float((i * 7) % 5)
			var hwz: float = center.y + float(gz) * 18.0 + float((i * 11) % 5)
			var rcx := _WC.road_center_x(hwz)
			if absf(hwx - rcx) < 16.0 and reg_id != "ram_setu":
				hwx += 22.0 if hwx >= rcx else -22.0
			var arch: String = str(arch_pool[i % arch_pool.size()])
			_add_house("%s_%d" % [cid_base, i], cid_base, reg_id, arch, hwx, hwz, float((i % 7) - 3) * 0.14, cl_tier)

	return _houses


static func _add_house(hid: String, pid: String, region: String, arch: String, wx: float, wz: float, yaw: float, tier: int) -> void:
	var spec := get_archetype(arch)
	var sz_arr: Array = spec.get("size", [7.2, 3.5, 6.8])
	var sz := Vector3(float(sz_arr[0]), float(sz_arr[1]), float(sz_arr[2]))
	var gy := _poi_ground_y(wx, wz)
	var h := _fnv_hash(hid)
	_houses.append({
		"id": hid,
		"poi_id": pid,
		"region": region,
		"archetype": arch,
		"label": str(spec.get("label", "House")),
		"world_pos": Vector3(wx, gy, wz),
		"yaw": yaw,
		"size": sz,
		"tier": maxi(tier, int(spec.get("tier", 1))),
		"container_type": str(spec.get("container_type", "village_supply")),
		"guard_kind": str(spec.get("guard_kind", "")),
		"rooms": int(spec.get("rooms", 1)),
		"hash": h,
	})


static func count_houses_by_region() -> Dictionary:
	var out := {"ayodhya": 0, "dandakaranya": 0, "southern_coast": 0, "ram_setu": 0, "lanka": 0}
	for h in get_all_houses():
		var r := str(h.get("region", ""))
		if out.has(r):
			out[r] += 1
	return out
