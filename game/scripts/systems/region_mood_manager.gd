class_name RegionMoodManager
extends RefCounted

## Data-Driven Per-Region Visual Moods & Configurable Range Culling (M4).
## Reads res://data/region_moods.json and computes smooth distance-blended
## transitions (sky, fog, ambient, sunlight, colour grading) across region borders.

const MOODS_PATH := "res://data/region_moods.json"

static var _loaded := false
static var _data: Dictionary = {}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(MOODS_PATH):
		push_warning("RegionMoodManager: Missing %s" % MOODS_PATH)
		return
	var f := FileAccess.open(MOODS_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) == OK and j.data is Dictionary:
		_data = j.data as Dictionary


static func _arr_to_color(a: Array, fallback: Color) -> Color:
	if a.size() < 3:
		return fallback
	return Color(float(a[0]), float(a[1]), float(a[2]), 1.0)


static func get_culling_config() -> Dictionary:
	_ensure_loaded()
	var c: Dictionary = _data.get("culling", {})
	return {
		"grass_end_m": float(c.get("grass_end_m", 62.0)),
		"grass_fade_m": float(c.get("grass_fade_m", 10.0)),
		"small_prop_end_m": float(c.get("small_prop_end_m", 95.0)),
		"small_prop_fade_m": float(c.get("small_prop_fade_m", 16.0)),
		"poi_interior_end_m": float(c.get("poi_interior_end_m", 135.0)),
		"poi_interior_fade_m": float(c.get("poi_interior_fade_m", 20.0)),
		"poi_exterior_end_m": float(c.get("poi_exterior_end_m", 320.0)),
		"poi_exterior_fade_m": float(c.get("poi_exterior_fade_m", 28.0)),
	}


static func get_mood_spec(region_id: String) -> Dictionary:
	_ensure_loaded()
	var moods: Dictionary = _data.get("moods", {})
	var m: Dictionary = moods.get(region_id, moods.get("ayodhya", {}))
	return {
		"id": region_id,
		"label": str(m.get("label", region_id.capitalize())),
		"sky_top": _arr_to_color(m.get("sky_top", []), Color(0.28, 0.50, 0.80)),
		"sky_horizon": _arr_to_color(m.get("sky_horizon", []), Color(0.90, 0.78, 0.56)),
		"sun_color": _arr_to_color(m.get("sun_color", []), Color(1.0, 0.92, 0.74)),
		"sun_energy": float(m.get("sun_energy", 1.24)),
		"ambient_color": _arr_to_color(m.get("ambient_color", []), Color(0.96, 0.86, 0.66)),
		"ambient_energy": float(m.get("ambient_energy", 0.74)),
		"fog_color": _arr_to_color(m.get("fog_color", []), Color(0.86, 0.78, 0.62)),
		"fog_density": float(m.get("fog_density", 0.00085)),
		"sky_tint_strength": float(m.get("sky_tint_strength", 0.30)),
		"exposure": float(m.get("exposure", 1.0)),
		"contrast": float(m.get("contrast", 1.06)),
		"saturation": float(m.get("saturation", 1.08)),
	}


static func _smooth01(edge0: float, edge1: float, x: float) -> float:
	if is_equal_approx(edge0, edge1):
		return 1.0 if x >= edge1 else 0.0
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func sample_mood_at(lz: float) -> Dictionary:
	_ensure_loaded()
	var bands: Array = _data.get("region_bands_z", [])
	if bands.is_empty():
		return get_mood_spec("ayodhya")

	var half_blend := maxf(40.0, float(_data.get("blend_distance_m", 420.0)) * 0.5)
	var weights: Array[float] = []
	var specs: Array[Dictionary] = []
	var sum_w := 0.0
	var best_idx := 0
	var best_w := -1.0

	for i in range(bands.size()):
		var b: Dictionary = bands[i]
		var z0 := float(b.get("z_min", -10000.0))
		var z1 := float(b.get("z_max", 10000.0))
		var w_in := 1.0 if i == 0 else _smooth01(z0 - half_blend, z0 + half_blend, lz)
		var w_out := 1.0 if i == (bands.size() - 1) else (1.0 - _smooth01(z1 - half_blend, z1 + half_blend, lz))
		var w := clampf(minf(w_in, w_out), 0.0, 1.0)
		weights.append(w)
		specs.append(get_mood_spec(str(b.get("id", "ayodhya"))))
		sum_w += w
		if w > best_w:
			best_w = w
			best_idx = i

	if sum_w <= 0.0001:
		return specs[best_idx]

	var sky_top := Color(0, 0, 0, 1)
	var sky_horizon := Color(0, 0, 0, 1)
	var sun_color := Color(0, 0, 0, 1)
	var ambient_color := Color(0, 0, 0, 1)
	var fog_color := Color(0, 0, 0, 1)
	var sun_energy := 0.0
	var ambient_energy := 0.0
	var fog_density := 0.0
	var sky_tint := 0.0
	var exposure := 0.0
	var contrast := 0.0
	var saturation := 0.0

	for i in range(specs.size()):
		var nw := weights[i] / sum_w
		if nw <= 0.0001:
			continue
		var sp: Dictionary = specs[i]
		sky_top += (sp["sky_top"] as Color) * nw
		sky_horizon += (sp["sky_horizon"] as Color) * nw
		sun_color += (sp["sun_color"] as Color) * nw
		ambient_color += (sp["ambient_color"] as Color) * nw
		fog_color += (sp["fog_color"] as Color) * nw
		sun_energy += float(sp["sun_energy"]) * nw
		ambient_energy += float(sp["ambient_energy"]) * nw
		fog_density += float(sp["fog_density"]) * nw
		sky_tint += float(sp["sky_tint_strength"]) * nw
		exposure += float(sp["exposure"]) * nw
		contrast += float(sp["contrast"]) * nw
		saturation += float(sp["saturation"]) * nw

	return {
		"primary_region": str(specs[best_idx]["id"]),
		"primary_weight": best_w / sum_w,
		"sky_top": Color(sky_top.r, sky_top.g, sky_top.b, 1.0),
		"sky_horizon": Color(sky_horizon.r, sky_horizon.g, sky_horizon.b, 1.0),
		"sun_color": Color(sun_color.r, sun_color.g, sun_color.b, 1.0),
		"sun_energy": sun_energy,
		"ambient_color": Color(ambient_color.r, ambient_color.g, ambient_color.b, 1.0),
		"ambient_energy": ambient_energy,
		"fog_color": Color(fog_color.r, fog_color.g, fog_color.b, 1.0),
		"fog_density": fog_density,
		"sky_tint_strength": sky_tint,
		"exposure": exposure,
		"contrast": contrast,
		"saturation": saturation,
	}
