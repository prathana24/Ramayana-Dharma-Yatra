class_name PoiDatabase
extends RefCounted

## Data-Driven Point of Interest (POI) Registry loaded from res://data/pois.json.
## Preserves all 28 baseline WorldConfig landmarks plus expanded regional villages,
## hermitages, markets, shrines, forts, ruins, bridges, 6 chokepoints, and Tier-4 Danger POIs.

const POIS_JSON_PATH := "res://data/pois.json"

const VALID_TYPES := [
	"village", "hermitage", "fort", "camp", "shrine", "bridge", "gate", "ruins", "market"
]

static var _loaded := false
static var _pois: Array[Dictionary] = []
static var _by_id: Dictionary = {}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_pois.clear()
	_by_id.clear()
	if not FileAccess.file_exists(POIS_JSON_PATH):
		push_warning("PoiDatabase: Missing %s" % POIS_JSON_PATH)
		return
	var f := FileAccess.open(POIS_JSON_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) != OK or not (j.data is Array):
		push_error("PoiDatabase: Failed to parse %s" % POIS_JSON_PATH)
		return
	for raw in (j.data as Array):
		if not (raw is Dictionary):
			continue
		var d: Dictionary = (raw as Dictionary).duplicate(true)
		var x := float(d.get("x", 0.0))
		var z := float(d.get("z", 0.0))
		d["world_pos"] = Vector2(x, z)
		d["tier"] = clampi(int(d.get("tier", 1)), 1, 4)
		d["danger_poi"] = bool(d.get("danger_poi", int(d["tier"]) >= 4))
		d["chokepoint"] = bool(d.get("chokepoint", false))
		_pois.append(d)
		_by_id[str(d.get("id", ""))] = d


static func reload() -> void:
	_loaded = false
	_ensure_loaded()


static func get_all_pois() -> Array[Dictionary]:
	_ensure_loaded()
	return _pois


static func get_poi(poi_id: String) -> Dictionary:
	_ensure_loaded()
	return _by_id.get(poi_id, {})


static func get_pois_by_region(region_id: String) -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for p in _pois:
		if str(p.get("region", "")) == region_id:
			out.append(p)
	return out


static func get_danger_pois() -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for p in _pois:
		if bool(p.get("danger_poi", false)):
			out.append(p)
	return out


static func get_chokepoints() -> Array[Dictionary]:
	_ensure_loaded()
	var out: Array[Dictionary] = []
	for p in _pois:
		if bool(p.get("chokepoint", false)):
			out.append(p)
	return out


static func get_counts_by_region() -> Dictionary:
	_ensure_loaded()
	var counts: Dictionary = {}
	for p in _pois:
		var r := str(p.get("region", ""))
		counts[r] = int(counts.get(r, 0)) + 1
	return counts


static func get_main_route_pois() -> Array[Dictionary]:
	_ensure_loaded()
	var spine: Array[Dictionary] = []
	for p in _pois:
		if bool(p.get("on_main_route", false)):
			spine.append(p)
	spine.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var za := float(a.get("z", 0.0))
		var zb := float(b.get("z", 0.0))
		if is_equal_approx(za, zb):
			return float(a.get("x", 0.0)) < float(b.get("x", 0.0))
		return za < zb
	)
	return spine


static func compute_longest_route_gap() -> Dictionary:
	var spine := get_main_route_pois()
	var max_d := 0.0
	var max_a := ""
	var max_b := ""
	for i in range(spine.size() - 1):
		var pa: Vector2 = spine[i]["world_pos"]
		var pb: Vector2 = spine[i + 1]["world_pos"]
		var d := pa.distance_to(pb)
		if d > max_d:
			max_d = d
			max_a = str(spine[i]["id"])
			max_b = str(spine[i + 1]["id"])
	return {"max_gap_m": max_d, "from_id": max_a, "to_id": max_b, "route_count": spine.size()}
