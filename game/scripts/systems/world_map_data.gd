class_name WorldMapData
extends RefCounted

## Single Source of Truth connecting:
##   1. Unified Open-World Coordinates (1:1 metres across 12 km x 20 km WorldConfig)
##   2. Legacy Standalone Scene Coordinates (Ayodhya, Vanavas, Ram Setu, Lanka)
##   3. Full-Screen Interactive World Map & Top-Right Minimap (Rotating / North-Up)
##   4. Roads/Routes, Rivers, Mountain Ranges, Landmarks & Fog-of-War

const _WC := preload("res://scripts/systems/world_config.gd")
const _PDB := preload("res://scripts/systems/poi_database.gd")

const WORLD_RECT := _WC.WORLD_RECT
const REGIONS := _WC.REGIONS
const LANDMARKS := _WC.LANDMARKS

# Maps each playable 3D scene title/id into unified WorldConfig XZ space:
# world_xz = origin + Vector2(local_pos.x, local_pos.z) * scale
const SCENE_TRANSFORMS := {
	"OpenWorld": {"origin": Vector2.ZERO, "scale": 1.0, "region_id": "ayodhya"},
	"Ayodhya": {"origin": Vector2(0.0, -7200.0), "scale": 1.0, "region_id": "ayodhya"},
	"Vanavas": {"origin": Vector2(0.0, -2800.0), "scale": 1.0, "region_id": "dandakaranya"},
	"Ram Setu": {"origin": Vector2(0.0, 3600.0), "scale": 1.0, "region_id": "ram_setu"},
	"Lanka": {"origin": Vector2(0.0, 6100.0), "scale": 1.0, "region_id": "lanka"},
}

const MAINLAND_POLY := [
	Vector2(-4300, -8600), Vector2(4300, -8600), Vector2(4300, -5600),
	Vector2(3350, -3200), Vector2(2200, -800), Vector2(1250, 1200),
	Vector2(680, 2400), Vector2(280, 3080), Vector2(-280, 3080),
	Vector2(-680, 2400), Vector2(-1250, 1200), Vector2(-2200, -800),
	Vector2(-3350, -3200), Vector2(-4300, -5600),
]

const LANKA_POLY := [
	Vector2(-1500, 4450), Vector2(-650, 4150), Vector2(0, 4120),
	Vector2(750, 4160), Vector2(1650, 4520), Vector2(1980, 5650),
	Vector2(1820, 6950), Vector2(1100, 7720), Vector2(40, 7920),
	Vector2(-1150, 7650), Vector2(-1820, 6750), Vector2(-1880, 5500),
]

const FOREST_PATCHES := [
	{"center": Vector2(-1450, -4900), "radius_x": 1100.0, "radius_y": 650.0, "color": Color(0.14, 0.34, 0.16, 0.55)},
	{"center": Vector2(1350, -4300), "radius_x": 1150.0, "radius_y": 750.0, "color": Color(0.14, 0.36, 0.17, 0.55)},
	{"center": Vector2(-950, -2400), "radius_x": 1000.0, "radius_y": 850.0, "color": Color(0.11, 0.31, 0.14, 0.65)},
	{"center": Vector2(850, -1600), "radius_x": 920.0, "radius_y": 850.0, "color": Color(0.12, 0.33, 0.15, 0.65)},
	{"center": Vector2(920, 6750), "radius_x": 380.0, "radius_y": 290.0, "color": Color(0.13, 0.40, 0.20, 0.65)},
]

const MOUNTAIN_RANGES := [
	{"points": [Vector2(-4200, -9000), Vector2(-2100, -9200), Vector2(0, -9150), Vector2(2100, -9220), Vector2(4200, -9000)], "name": "Himalayan Wall"},
	{"points": [Vector2(-2400, -5200), Vector2(-1450, -5450), Vector2(-620, -5050)], "name": "Chitrakoot Escarpment"},
	{"points": [Vector2(750, -2800), Vector2(1350, -2550), Vector2(1950, -2900)], "name": "Dandaka Crags"},
	{"points": [Vector2(-1150, 380), Vector2(-650, 650), Vector2(-340, 820)], "name": "Kishkindha Peaks"},
	{"points": [Vector2(210, 2150), Vector2(360, 2380), Vector2(540, 2550)], "name": "Mahendragiri Ridge"},
	{"points": [Vector2(-1200, 6100), Vector2(-650, 5850), Vector2(-420, 6550)], "name": "Trikuta Massif"},
]

const RIVERS := [
	{"name": "Sarayu River", "points": [Vector2(-4100, -7330), Vector2(-2200, -7305), Vector2(-450, -7320), Vector2(450, -7310), Vector2(2200, -7330), Vector2(4100, -7295)], "width": 36.0},
	{"name": "Godavari River", "points": [Vector2(-2900, -2910), Vector2(-1300, -2880), Vector2(-250, -2895), Vector2(320, -2875), Vector2(1400, -2910), Vector2(2800, -2885)], "width": 40.0},
]

const ROAD_NODES := {
	"n_sarayu": Vector2(0.0, -7315.0),
	"n_ayodhya": Vector2(0.0, -7200.0),
	"n_ayodhya_temple": Vector2(150.0, -7155.0),
	"n_stables": Vector2(54.0, -7140.0),
	"n_south_gate": Vector2(0.0, -6800.0),
	"n_tamasa": Vector2(-28.0, -6250.0),
	"n_shringaverapura": Vector2(20.0, -5750.0),
	"n_chitrakoot_gate": Vector2(-50.0, -5100.0),
	"n_bharadwaja": Vector2(-95.0, -4550.0),
	"n_chitrakoot_temple": Vector2(90.0, -4050.0),
	"n_agastya": Vector2(-85.0, -3450.0),
	"n_godavari_bridge": Vector2(0.0, -2890.0),
	"n_panchavati": Vector2(0.0, -2800.0),
	"n_jatayu": Vector2(310.0, -2680.0),
	"n_shabari": Vector2(95.0, -1100.0),
	"n_pampa": Vector2(-55.0, -350.0),
	"n_kishkindha": Vector2(-120.0, 450.0),
	"n_mahendra_foot": Vector2(85.0, 1150.0),
	"n_mahendra_peak": Vector2(220.0, 2350.0),
	"n_sugriva": Vector2(-95.0, 2650.0),
	"n_dhanushkodi": Vector2(0.0, 3020.0),
	"n_setu_mid": Vector2(0.0, 3600.0),
	"n_lanka_gate": Vector2(0.0, 4220.0),
	"n_trikuta_bazaar": Vector2(35.0, 5200.0),
	"n_ravana_court": Vector2(0.0, 6100.0),
	"n_ashoka_vatika": Vector2(920.0, 6750.0),
	"n_lanka_south": Vector2(0.0, 7600.0),
}

const ROAD_EDGES := [
	["n_sarayu", "n_ayodhya"],
	["n_ayodhya", "n_stables"],
	["n_ayodhya", "n_ayodhya_temple"],
	["n_ayodhya", "n_south_gate"],
	["n_south_gate", "n_tamasa"],
	["n_tamasa", "n_shringaverapura"],
	["n_shringaverapura", "n_chitrakoot_gate"],
	["n_chitrakoot_gate", "n_bharadwaja"],
	["n_bharadwaja", "n_chitrakoot_temple"],
	["n_chitrakoot_temple", "n_agastya"],
	["n_agastya", "n_godavari_bridge"],
	["n_godavari_bridge", "n_panchavati"],
	["n_panchavati", "n_jatayu"],
	["n_panchavati", "n_shabari"],
	["n_shabari", "n_pampa"],
	["n_pampa", "n_kishkindha"],
	["n_kishkindha", "n_mahendra_foot"],
	["n_mahendra_foot", "n_sugriva"],
	["n_mahendra_foot", "n_mahendra_peak"],
	["n_mahendra_peak", "n_dhanushkodi"],
	["n_sugriva", "n_dhanushkodi"],
	["n_dhanushkodi", "n_setu_mid"],
	["n_setu_mid", "n_lanka_gate"],
	["n_lanka_gate", "n_trikuta_bazaar"],
	["n_trikuta_bazaar", "n_ravana_court"],
	["n_ravana_court", "n_ashoka_vatika"],
	["n_ashoka_vatika", "n_lanka_south"],
	["n_ravana_court", "n_lanka_south"],
]

const REGION_ALIASES := {
	"vanavas": "dandakaranya",
	"coast": "southern_coast",
}

const LANDMARK_ALIASES := {
	"chitrakoot_ashram": "bharadwaja_ashram",
	"ayodhya_south_gate": "kosala_south_gate",
	"elephant_sanctuary": "sugriva_camp",
}


static func _get_scene_tf(map_name: String) -> Dictionary:
	var key := map_name.strip_edges().to_lower()
	for k in SCENE_TRANSFORMS.keys():
		if str(k).to_lower() == key:
			return SCENE_TRANSFORMS[k]
	return SCENE_TRANSFORMS["OpenWorld"]


static func scene_to_world_xz(map_name: String, local_pos: Vector3) -> Vector2:
	var tf := _get_scene_tf(map_name)
	var origin: Vector2 = tf["origin"]
	var sc: float = float(tf["scale"])
	return origin + Vector2(local_pos.x, local_pos.z) * sc


static func world_to_scene_xz(map_name: String, world_xz: Vector2) -> Vector3:
	var tf := _get_scene_tf(map_name)
	var origin: Vector2 = tf["origin"]
	var sc: float = maxf(0.001, float(tf["scale"]))
	var d: Vector2 = (world_xz - origin) / sc
	return Vector3(d.x, 0.0, d.y)


static func get_all_pois() -> Array[Dictionary]:
	return _PDB.get_all_pois()


static func get_landmark(lm_id: String) -> Dictionary:
	var resolved := str(LANDMARK_ALIASES.get(lm_id, lm_id))
	for lm in LANDMARKS:
		if str(lm["id"]) == resolved:
			return lm
	var p: Dictionary = _PDB.get_poi(resolved)
	if not p.is_empty():
		return p
	return {}


static func get_region(region_id: String) -> Dictionary:
	var resolved := str(REGION_ALIASES.get(region_id, region_id))
	for r in REGIONS:
		if str(r["id"]) == resolved:
			return r
	return {}


static func get_region_at_world(world_pos: Vector2) -> Dictionary:
	return _WC.get_region_at_logical(Vector3(world_pos.x, 0.0, world_pos.y))


static func distance_meters(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b)


static func format_distance(meters: float) -> String:
	if meters >= 1000.0:
		return "%.2f km" % (meters / 1000.0)
	return "%d m" % int(roundf(meters))


static func _nearest_road_node(pos: Vector2) -> String:
	var best_id := "n_ayodhya"
	var best_d := 1e12
	for k in ROAD_NODES.keys():
		var d: float = pos.distance_to(ROAD_NODES[k])
		if d < best_d:
			best_d = d
			best_id = k
	return best_id


static func compute_route(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	if from_world.distance_to(to_world) < 35.0:
		pts.append(from_world)
		pts.append(to_world)
		return pts

	var start_node := _nearest_road_node(from_world)
	var end_node := _nearest_road_node(to_world)

	var adj: Dictionary = {}
	for k in ROAD_NODES.keys():
		adj[k] = []
	for e in ROAD_EDGES:
		var a: String = e[0]
		var b: String = e[1]
		var w: float = (ROAD_NODES[a] as Vector2).distance_to(ROAD_NODES[b])
		adj[a].append({"to": b, "w": w})
		adj[b].append({"to": a, "w": w})

	var dist: Dictionary = {}
	var prev: Dictionary = {}
	var unvisited: Array[String] = []
	for k in ROAD_NODES.keys():
		dist[k] = 1e12
		unvisited.append(k)
	dist[start_node] = 0.0

	while not unvisited.is_empty():
		var cur := unvisited[0]
		var cur_d := float(dist[cur])
		for u in unvisited:
			if float(dist[u]) < cur_d:
				cur = u
				cur_d = float(dist[u])
		unvisited.erase(cur)
		if cur == end_node or cur_d > 1e11:
			break
		for nb in adj[cur]:
			var nxt: String = nb["to"]
			var alt := cur_d + float(nb["w"])
			if alt < float(dist[nxt]):
				dist[nxt] = alt
				prev[nxt] = cur

	var chain: Array[String] = []
	var c := end_node
	while c != "":
		chain.push_front(c)
		c = str(prev.get(c, ""))

	pts.append(from_world)
	for node_id in chain:
		var wp: Vector2 = ROAD_NODES[node_id]
		if pts[pts.size() - 1].distance_to(wp) > 12.0:
			pts.append(wp)
	if pts[pts.size() - 1].distance_to(to_world) > 12.0:
		pts.append(to_world)
	return pts
