extends Node

## Authoritative World Coordinate System, Region Partition Table, Landmark Registry,
## Deterministic Continuous Terrain Field & Floating-Origin Manager (12 km x 20 km).
## Units: 1 Godot unit = 1 metre | +X = East | -Z = North | +Z = South | +Y = Up.

const UNITS_PER_METER := 1.0
const WORLD_RECT := Rect2(-6000.0, -10000.0, 12000.0, 20000.0) # X: [-6000..6000], Z: [-10000..10000]
const CHUNK_SIZE := 512.0
const LOAD_RADIUS := 768.0
const PRELOAD_RADIUS := 1280.0
const UNLOAD_RADIUS := 1792.0
const FLOATING_ORIGIN_THRESHOLD := 2000.0

const OCEAN_LEVEL := -1.8
const SARAYU_WATER_LEVEL := -0.55
const GODAVARI_WATER_LEVEL := -0.65

const START_LOGICAL_POS := Vector3(-18.0, 0.35, -4620.0)

const REGIONS := [
	{
		"id": "himalayan_frontier",
		"name": "NORTHERN HIMALAYAN BARRIER",
		"subtitle": "Snow-Crowned Northern Escarpment",
		"rect": Rect2(-6000.0, -10000.0, 12000.0, 1400.0),
		"center": Vector2(0.0, -9300.0),
		"biome": "alpine_barrier",
		"elevation_range": Vector2(18.0, 140.0),
		"neighbours": ["ayodhya"],
		"color": Color(0.68, 0.74, 0.82, 0.22),
		"border": Color(0.84, 0.90, 0.96),
		"description": "Impassable jagged mountain wall guarding the northern frontier beyond Kosala.",
	},
	{
		"id": "ayodhya",
		"name": "AYODHYA & SARAYU",
		"subtitle": "Kingdom of Kosala",
		"rect": Rect2(-6000.0, -8600.0, 12000.0, 3000.0),
		"center": Vector2(0.0, -7200.0),
		"biome": "royal_capital",
		"elevation_range": Vector2(-2.4, 14.0),
		"neighbours": ["himalayan_frontier", "dandakaranya"],
		"color": Color(0.84, 0.68, 0.34, 0.22),
		"border": Color(0.96, 0.78, 0.28),
		"description": "The ancient jewel of Kosala lining the sacred Sarayu river — palace courtyards, markets, ghats, royal stables, and Shringaverapura settlements.",
	},
	{
		"id": "dandakaranya",
		"name": "DANDAKARANYA & PANCHAVATI",
		"subtitle": "Chitrakoot, Panchavati & Route South",
		"rect": Rect2(-6000.0, -5600.0, 12000.0, 7200.0),
		"center": Vector2(0.0, -2800.0),
		"biome": "dense_forest",
		"elevation_range": Vector2(-2.5, 38.0),
		"neighbours": ["ayodhya", "southern_coast"],
		"color": Color(0.24, 0.56, 0.30, 0.22),
		"border": Color(0.46, 0.80, 0.42),
		"description": "7.2 km expanse of ancient forest hermitages, Chitrakoot hills, Godavari waterfalls, Panchavati's banyans, Shabari's ashram, and Kishkindha passes.",
	},
	{
		"id": "southern_coast",
		"name": "SOUTHERN COAST & MAHENDRAGIRI",
		"subtitle": "Vanara Camps & Dhanushkodi Shores",
		"rect": Rect2(-6000.0, 1600.0, 12000.0, 1500.0),
		"center": Vector2(0.0, 2400.0),
		"biome": "coastal_dunes",
		"elevation_range": Vector2(-4.0, 44.0),
		"neighbours": ["dandakaranya", "ram_setu"],
		"color": Color(0.76, 0.62, 0.36, 0.22),
		"border": Color(0.90, 0.74, 0.42),
		"description": "Wind-swept dunes, Sugriva's camps, Mahendragiri bluffs, and Dhanushkodi harbour facing Palk Strait.",
	},
	{
		"id": "ram_setu",
		"name": "RAM SETU & PALK STRAIT",
		"subtitle": "1,000 m Megalithic Sea Causeway",
		"rect": Rect2(-6000.0, 3100.0, 12000.0, 1000.0),
		"center": Vector2(0.0, 3600.0),
		"biome": "ocean_causeway",
		"elevation_range": Vector2(-6.0, 2.5),
		"neighbours": ["southern_coast", "lanka"],
		"color": Color(0.20, 0.64, 0.74, 0.22),
		"border": Color(0.36, 0.86, 0.94),
		"description": "Monumental 1 km coral-and-sandstone causeway spanning Palk Strait from Dhanushkodi to Lanka's northern sea gate.",
	},
	{
		"id": "lanka",
		"name": "LANKA & ASHOKA VATIKA",
		"subtitle": "Fortress Island of Trikuta",
		"rect": Rect2(-6000.0, 4100.0, 12000.0, 5900.0),
		"center": Vector2(0.0, 6100.0),
		"biome": "volcanic_citadel",
		"elevation_range": Vector2(-5.0, 62.0),
		"neighbours": ["ram_setu"],
		"color": Color(0.74, 0.32, 0.24, 0.22),
		"border": Color(0.96, 0.46, 0.28),
		"description": "3.8 km x 3.8 km fortified island citadel ringed by volcanic cliffs, obsidian ramparts, golden courts, and Ashoka Vatika sanctuary.",
	},
]

const LANDMARKS := [
	{"id": "sarayu_ghat", "name": "Sarayu River Ghats", "type": "temple", "region_id": "ayodhya", "world_pos": Vector2(0.0, -7315.0), "hidden": false, "description": "Sacred stone bathing steps and river boats along the flowing Sarayu."},
	{"id": "ayodhya_palace", "name": "Ayodhya Royal Courtyard", "type": "palace", "region_id": "ayodhya", "world_pos": Vector2(0.0, -7200.0), "hidden": false, "description": "Sunlit sandstone and marble palace complex of King Dasharatha and Sage Vasishtha."},
	{"id": "ayodhya_temple", "name": "Vasishtha Gurukul Temple", "type": "temple", "region_id": "ayodhya", "world_pos": Vector2(150.0, -7155.0), "hidden": false, "description": "Ancient sandstone sanctuary where Sage Vasishtha counsels the princes of the Solar Dynasty."},
	{"id": "royal_stables", "name": "Ashva & Gaja Royal Stables", "type": "mount_horse", "region_id": "ayodhya", "world_pos": Vector2(54.0, -7140.0), "hidden": false, "description": "Kosala royal stables housing trained Sindhu war-steeds and temple elephants."},
	{"id": "kosala_south_gate", "name": "Kosala Southern Gate", "type": "landmark", "region_id": "ayodhya", "world_pos": Vector2(0.0, -6800.0), "hidden": false, "description": "Monolithic Torana gateway opening onto the great southern royal road."},
	{"id": "tamasa_village", "name": "Tamasa Pilgrim Village", "type": "settlement", "region_id": "ayodhya", "world_pos": Vector2(-28.0, -6250.0), "hidden": false, "description": "First riverside waystation on the Kosala frontier where citizens bid farewell."},
	{"id": "shringaverapura", "name": "Shringaverapura Crossing", "type": "settlement", "region_id": "ayodhya", "world_pos": Vector2(20.0, -5750.0), "hidden": false, "description": "Southernmost river town of Guha marking the edge of civilized Kosala."},
	{"id": "chitrakoot_gate", "name": "Chitrakoot Forest Gate", "type": "landmark", "region_id": "dandakaranya", "world_pos": Vector2(-50.0, -5100.0), "hidden": false, "description": "Shaded woodland pass entering the wild valleys of Dandakaranya."},
	{"id": "bharadwaja_ashram", "name": "Bharadwaja Hermitage", "type": "ashram", "region_id": "dandakaranya", "world_pos": Vector2(-95.0, -4550.0), "hidden": false, "description": "Quiet forest clearing of Rishi Bharadwaja beside the northern Mandakini."},
	{"id": "chitrakoot_sun_temple", "name": "Chitrakoot Sun Sanctuary", "type": "temple", "region_id": "dandakaranya", "world_pos": Vector2(90.0, -4050.0), "hidden": false, "description": "Ancient hilltop carved mandapa overlooking Chitrakoot's sandstone crags."},
	{"id": "agastya_sanctuary", "name": "Sage Agastya Ashram", "type": "ashram", "region_id": "dandakaranya", "world_pos": Vector2(-85.0, -3450.0), "hidden": false, "description": "Sacred hermitage where Sage Agastya counsels wanderers heading toward Panchavati."},
	{"id": "godavari_bridge", "name": "Godavari Stone Bridge", "type": "landmark", "region_id": "dandakaranya", "world_pos": Vector2(0.0, -2890.0), "hidden": false, "description": "Masonry bridge spanning the crystal currents of the Godavari river."},
	{"id": "panchavati_hermitage", "name": "Panchavati Hermitage", "type": "mission", "region_id": "dandakaranya", "world_pos": Vector2(0.0, -2800.0), "hidden": false, "description": "Banyan clearing and thatched refuge where Rama, Sita, and Lakshmana dwelled."},
	{"id": "waterfall_gorge", "name": "Godavari Falls Overlook", "type": "landmark", "region_id": "dandakaranya", "world_pos": Vector2(165.0, -2860.0), "hidden": true, "description": "Plunging granite gorge waterfall feeding the eastern branch of the Godavari."},
	{"id": "jatayu_cliff", "name": "Jatayu's High Crags", "type": "mission", "region_id": "dandakaranya", "world_pos": Vector2(310.0, -2680.0), "hidden": false, "description": "Wind-swept promontory overlooking Panchavati from which Jatayu watched the skies."},
	{"id": "shabari_ashram", "name": "Shabari's Forest Retreat", "type": "ashram", "region_id": "dandakaranya", "world_pos": Vector2(95.0, -1100.0), "hidden": true, "description": "Humble southern sanctuary hidden amidst flowering sal groves beside Pampa's tributary."},
	{"id": "pampa_lake_bridge", "name": "Pampa Lotus Crossing", "type": "landmark", "region_id": "dandakaranya", "world_pos": Vector2(-55.0, -350.0), "hidden": false, "description": "Calm lotus-ringed crossing linking the southern forests toward Kishkindha."},
	{"id": "kishkindha_camp", "name": "Kishkindha Vanara Muster", "type": "settlement", "region_id": "dandakaranya", "world_pos": Vector2(-120.0, 450.0), "hidden": false, "description": "Rocky Vanara vanguard staging post in the hills north of the southern coast."},
	{"id": "mahendragiri_foothills", "name": "Mahendragiri Watch", "type": "settlement", "region_id": "dandakaranya", "world_pos": Vector2(85.0, 1150.0), "hidden": false, "description": "Caravan lookout where coastal winds announce the approach of the great ocean."},
	{"id": "mahendragiri_peak", "name": "Mahendragiri Launch Ridge", "type": "landmark", "region_id": "southern_coast", "world_pos": Vector2(220.0, 2350.0), "hidden": true, "description": "Towering coastal ridge famed as the launching cliff of Hanuman across Palk Strait."},
	{"id": "sugriva_camp", "name": "Sugriva's Coastal Encampment", "type": "mount_elephant", "region_id": "southern_coast", "world_pos": Vector2(-95.0, 2650.0), "hidden": false, "description": "Vanara seafront logistics base with trained tusker haulers and war-steeds."},
	{"id": "dhanushkodi_camp", "name": "Dhanushkodi Bridgehead", "type": "settlement", "region_id": "southern_coast", "world_pos": Vector2(0.0, 3020.0), "hidden": false, "description": "Sandy southern cape where Nala, Hanuman, and Rama inspect the ocean crossing."},
	{"id": "ram_setu_center", "name": "Ram Setu Causeway Midspan", "type": "mission", "region_id": "ram_setu", "world_pos": Vector2(0.0, 3600.0), "hidden": false, "description": "Central span of the 1 km sacred stone causeway bridging Palk Strait."},
	{"id": "lanka_fort_gate", "name": "Lanka Northern Sea Gate", "type": "landmark", "region_id": "lanka", "world_pos": Vector2(0.0, 4220.0), "hidden": false, "description": "Towering basalt-and-gold sea bastion guarding the harbour approach of Trikuta."},
	{"id": "trikuta_bazaar", "name": "Trikuta Citadel Avenue", "type": "settlement", "region_id": "lanka", "world_pos": Vector2(35.0, 5200.0), "hidden": false, "description": "Outer fortress boulevard ascending toward the sovereign terraces of Lanka."},
	{"id": "ravana_court", "name": "Ravana's Golden Citadel", "type": "boss", "region_id": "lanka", "world_pos": Vector2(0.0, 6100.0), "hidden": false, "description": "Pillared grand court of Trikuta Citadel where Ravana holds sway."},
	{"id": "ashoka_vatika", "name": "Ashoka Vatika Sanctuary", "type": "mission", "region_id": "lanka", "world_pos": Vector2(920.0, 6750.0), "hidden": false, "description": "Quiet eastern garden grove of ashoka trees and clear springs sheltering Mata Sita."},
	{"id": "lanka_south_cliffs", "name": "Southern Sea Cliffs", "type": "landmark", "region_id": "lanka", "world_pos": Vector2(0.0, 7600.0), "hidden": true, "description": "Dramatic basalt headlands overlooking the boundless southern ocean."},
]

var origin_offset := Vector3.ZERO
var origin_shifts_count := 0
var logical_player_pos := START_LOGICAL_POS


func reset_origin(initial_logical_pos: Vector3 = START_LOGICAL_POS) -> void:
	# Quantize origin to chunk multiples so chunks sit close to engine origin
	var snap_x := roundf(initial_logical_pos.x / CHUNK_SIZE) * CHUNK_SIZE
	var snap_z := roundf(initial_logical_pos.z / CHUNK_SIZE) * CHUNK_SIZE
	origin_offset = Vector3(snap_x, 0.0, snap_z)
	origin_shifts_count = 0
	logical_player_pos = initial_logical_pos


func to_logical(engine_pos: Vector3) -> Vector3:
	return engine_pos + origin_offset


func to_engine(logical_pos: Vector3) -> Vector3:
	return logical_pos - origin_offset


func shift_origin(delta_offset: Vector3) -> void:
	origin_offset += delta_offset
	origin_shifts_count += 1


static func world_to_chunk(lx: float, lz: float) -> Vector2i:
	return Vector2i(floori(lx / CHUNK_SIZE), floori(lz / CHUNK_SIZE))


static func chunk_origin_xz(cx: int, cz: int) -> Vector2:
	return Vector2(float(cx) * CHUNK_SIZE, float(cz) * CHUNK_SIZE)


static func get_region(region_id: String) -> Dictionary:
	for r in REGIONS:
		if str(r["id"]) == region_id:
			return r
	return {}


static func get_region_at_logical(lpos: Vector3) -> Dictionary:
	var p2 := Vector2(lpos.x, lpos.z)
	for r in REGIONS:
		if (r["rect"] as Rect2).has_point(p2):
			return r
	if lpos.z < -8600.0:
		return REGIONS[0]
	return REGIONS[REGIONS.size() - 1]


static func get_landmark(lm_id: String) -> Dictionary:
	for lm in LANDMARKS:
		if str(lm["id"]) == lm_id:
			return lm
	return {}


static func get_landmark_pos3d(lm_id: String) -> Vector3:
	var lm := get_landmark(lm_id)
	if lm.is_empty():
		return START_LOGICAL_POS
	var wp: Vector2 = lm["world_pos"]
	return Vector3(wp.x, terrain_height(wp.x, wp.y), wp.y)


static func mainland_half_width(lz: float) -> float:
	if lz <= -5600.0:
		return 4300.0
	if lz >= 3100.0:
		return 0.0
	var t := clampf((lz + 5600.0) / 8700.0, 0.0, 1.0)
	return lerpf(4300.0, 260.0, pow(t, 0.88))


static func road_center_x(lz: float) -> float:
	# Ayodhya royal plaza, Ram Setu, Lanka Gate & Citadel keep road dead on X=0;
	# smooth sinusoidal bends sweep gently through Dandakaranya & Kishkindha!
	if lz < -6750.0:
		return 0.0
	if lz >= 2850.0 and lz <= 4350.0:
		return 0.0
	if lz > 5900.0 and lz <= 6200.0:
		return 0.0
	if lz > 6200.0 and lz <= 6850.0:
		# Road forks gracefully southeast toward Ashoka Vatika (+920, +6750)
		var bt := smoothstep(6200.0, 6750.0, lz)
		return 920.0 * bt
	if lz > 6850.0:
		return 920.0 * (1.0 - smoothstep(6850.0, 7600.0, lz))
	var env := smoothstep(-6750.0, -5800.0, lz) * (1.0 - smoothstep(1800.0, 2850.0, lz))
	var pach_damp := 1.0 - smoothstep(320.0, 0.0, absf(lz + 2800.0))
	return sin(lz * 0.0014) * 95.0 * env * (1.0 - pach_damp * 0.92)


static func is_ram_setu_causeway(lx: float, lz: float) -> bool:
	return lz >= 3060.0 and lz <= 4140.0 and absf(lx) <= 13.0


static func lanka_island_sdf(lx: float, lz: float) -> float:
	# Asymmetric Trikuta Citadel island (~3.8 km x 3.8 km centered at (0, 6000))
	var nx := (lx - 40.0) / 1920.0
	var nz := (lz - 6000.0) / 1900.0
	var wob := sin(lx * 0.0025 + lz * 0.002) * 0.08 + cos(lz * 0.0031) * 0.06
	return 1.0 + wob - sqrt(nx * nx + nz * nz)


static func terrain_height(lx: float, lz: float) -> float:
	# 1. Base regional elevation envelope (C1-continuous across all 12 km x 20 km!)
	var ayo_w := 1.0 - smoothstep(-6000.0, -5200.0, lz)
	var for_w := smoothstep(-6000.0, -5200.0, lz) * (1.0 - smoothstep(1200.0, 1900.0, lz))
	var cst_w := smoothstep(1200.0, 1900.0, lz) * (1.0 - smoothstep(2950.0, 3150.0, lz))
	var lnk_w := smoothstep(4050.0, 4250.0, lz)

	# Multi-octave ridge, hill & valley landforms
	var rolling := sin(lx * 0.0082) * cos(lz * 0.0076) * 8.5 + sin(lx * 0.022 + lz * 0.018) * 3.1
	var ridge_wave := (1.0 - absf(sin(lx * 0.0042 + cos(lz * 0.0038) * 1.35))) * 11.5
	var micro := sin(lx * 0.058) * cos(lz * 0.052) * 0.65

	var rx_cur := road_center_x(lz)
	var off_road := absf(lx - rx_cur)

	var h := 0.0
	# Ayodhya alluvial terrace flanked by sunlit Kosala hills
	var ayo_valley_rise := smoothstep(-7300.0, -6850.0, lz) * 3.2 + (1.0 - smoothstep(-7320.0, -7220.0, lz)) * 1.4
	var ayo_flank := clampf((off_road - 95.0) * 0.048, 0.0, 22.0) * (0.45 + 0.55 * absf(sin(lx * 0.009 + lz * 0.008)))
	var ayo_h := ayo_valley_rise + rolling * 0.22 + ayo_flank

	# Dandakaranya: layered hills, Chitrakoot crags, Panchavati Ridge Gap saddle & southern passes
	var chitrakoot_plateau := exp(-pow((lz + 4300.0) / 850.0, 2.0)) * 7.5
	var panch_ridge_shoulders := clampf((off_road - 22.0) * 0.18, 0.0, 34.0) * exp(-pow((lz + 2550.0) / 210.0, 2.0))
	var panch_saddle := 15.5 * exp(-pow((lz + 2550.0) / 180.0, 2.0))
	var kish_hills := clampf((off_road - 30.0) * 0.075, 0.0, 26.0) * smoothstep(-600.0, 1200.0, lz)
	var for_flank := clampf((off_road - 110.0) * 0.052, 0.0, 32.0)
	var for_h := maxf(1.2, rolling * 0.92 + ridge_wave * 0.45 + 8.5 + chitrakoot_plateau + panch_saddle + panch_ridge_shoulders + kish_hills + for_flank)

	# Southern Coast: elevated Mahendragiri cliff headlands dropping toward Dhanushkodi beach
	var coast_descend := 1.0 - smoothstep(1850.0, 3040.0, lz)
	var headland_cliffs := clampf((off_road - 38.0) * 0.14, 0.0, 34.0) * (0.55 + 0.45 * sin(lz * 0.0065 + lx * 0.005)) * (1.0 - smoothstep(2800.0, 3080.0, lz))
	var cst_h := (rolling * 0.45 + 3.0 + 13.5 * coast_descend) * (1.0 - smoothstep(2780.0, 3115.0, lz)) + headland_cliffs

	# Lanka Citadel: elevated inner fortified terraces, volcanic cliffs & Trikuta massif
	var lnk_center_h := 11.2 * exp(-Vector2(lx, lz - 6100.0).length_squared() / (980.0 * 980.0))
	var lnk_tier := 5.5 * exp(-pow((lz - 5200.0) / 480.0, 2.0)) + 4.8 * exp(-pow((lz - 6750.0) / 420.0, 2.0))
	var trikuta_ridge := clampf((-lx - 220.0) * 0.065, 0.0, 44.0) * exp(-pow((lz - 6200.0) / 950.0, 2.0))
	var east_bluff := clampf((lx - 1150.0) * 0.07, 0.0, 30.0) * exp(-pow((lz - 6600.0) / 700.0, 2.0))
	var lnk_h := 3.2 + lnk_center_h + lnk_tier + trikuta_ridge + east_bluff + rolling * 0.85 + ridge_wave * 0.32

	h = ayo_h * ayo_w + for_h * for_w + cst_h * cst_w + lnk_h * lnk_w + micro * (for_w + cst_w * 0.5 + lnk_w * 0.7)

	# 2. Northern Himalayan mountain wall (lz < -8520)
	if lz < -8500.0:
		var m_t := clampf((-8500.0 - lz) / 600.0, 0.0, 1.0)
		var peak := 115.0 * pow(m_t, 1.35) + absf(sin(lx * 0.015)) * 24.0 * m_t
		h += peak

	# 3. East/West Continental Ocean Falloff + Palk Strait + Lanka Coastline
	if lz < 3120.0:
		var hw := mainland_half_width(lz)
		if hw > 0.0:
			var edge := smoothstep(hw - 160.0, hw + 90.0, absf(lx))
			var tip_sea := smoothstep(3040.0, 3140.0, lz) * smoothstep(22.0, 110.0, absf(lx))
			var drop := maxf(edge, tip_sea)
			h = lerpf(h, -5.8, drop)
	elif lz <= 4140.0:
		# Palk Strait open ocean everywhere except Ram Setu Causeway & shore transition slips
		var north_slip := 1.0 - smoothstep(3080.0, 3160.0, lz)
		var south_slip := smoothstep(4060.0, 4140.0, lz)
		var lanka_d := clampf(lanka_island_sdf(lx, lz) * 3.5, 0.0, 1.0) * south_slip
		var shore_blend := clampf(maxf(north_slip * smoothstep(140.0, 20.0, absf(lx)), lanka_d), 0.0, 1.0)
		h = lerpf(-5.6, h, shore_blend)
		# Raise walkable Ram Setu causeway cleanly over ocean level (-1.8 m)!
		var causeway_w := 1.0 - smoothstep(10.5, 19.5, absf(lx))
		if causeway_w > 0.0:
			var deck_h := 0.65 + sin(lz * 0.05) * 0.14
			h = maxf(h, lerpf(-5.6, deck_h, causeway_w))
	else:
		var l_sdf := lanka_island_sdf(lx, lz)
		var land_mask := smoothstep(-0.08, 0.06, l_sdf)
		h = lerpf(-5.8, maxf(0.4, h), land_mask)
		# Keep Northern Sea Gate Landing Ramp clear near (0, 4120..4280)
		var gate_blend := 1.0 - smoothstep(24.0, 65.0, absf(lx))
		if lz < 4280.0 and gate_blend > 0.0:
			h = maxf(h, lerpf(-5.8, 0.9, gate_blend))

	# 4. River Beds (Sarayu Z=-7315, Godavari Z=-2890) with road bridge immunity
	var r_off_sarayu := absf(lz - (-7315.0 + sin(lx * 0.015) * 16.0))
	var bridge_s := 1.0 - smoothstep(6.5, 14.0, absf(lx))
	if r_off_sarayu < 18.0 and bridge_s < 0.99:
		var d_s := (1.0 - smoothstep(8.0, 18.0, r_off_sarayu)) * (1.0 - bridge_s)
		h = lerpf(h, -1.9, d_s)

	var road_gx := road_center_x(-2890.0)
	var r_off_goda := absf(lz - (-2890.0 + sin(lx * 0.012) * 20.0))
	var bridge_g := 1.0 - smoothstep(6.5, 14.0, absf(lx - road_gx))
	if r_off_goda < 20.0 and bridge_g < 0.99:
		var d_g := (1.0 - smoothstep(9.0, 20.0, r_off_goda)) * (1.0 - bridge_g)
		h = lerpf(h, -2.0, d_g)

	# 5. Smooth C1 Highway Corridor Grade + Landmark Plazas (preserves long hills <= 15 deg, zero flat slab!)
	if h > -1.0 and lz >= -7340.0 and lz <= 7680.0:
		var rd := off_road
		if rd < 24.0:
			var flat_w := (1.0 - smoothstep(8.0, 24.0, rd)) * 0.92
			# Gentle undulating natural elevation curve along main route (max grade < 14 deg)
			var road_undul := (sin(lz * 0.0024) * 5.2 + cos(lz * 0.0058) * 2.8 + 8.5 + panch_saddle * 0.72) * for_w
			var road_cst := (2.2 + 12.0 * coast_descend) * cst_w
			var road_ayo := ayo_valley_rise * ayo_w
			var road_lnk := (2.5 + 11.5 * exp(-pow((lz - 6100.0) / 1100.0, 2.0)) + 4.5 * exp(-pow((lz - 5200.0) / 520.0, 2.0))) * lnk_w
			var target_h := road_ayo + road_undul + road_cst + road_lnk
			# Smooth Gaussian plaza pads only right at major architectural complexes & bridges
			var w_ayo := exp(-pow((lz + 7200.0) / 120.0, 2.0))
			var w_pach := exp(-pow((lz + 2800.0) / 110.0, 2.0))
			var w_goda := exp(-pow((lz + 2890.0) / 36.0, 2.0))
			var w_setu := exp(-pow((lz - 3600.0) / 560.0, 2.0))
			var w_lanka := exp(-pow((lz - 6100.0) / 130.0, 2.0))
			var w_vat := exp(-Vector2(lx - 920.0, lz - 6750.0).length_squared() / (110.0 * 110.0))
			target_h = lerpf(target_h, 0.25, w_ayo)
			target_h = lerpf(target_h, 1.8, w_pach)
			target_h = lerpf(target_h, 1.4, w_goda)
			target_h = lerpf(target_h, 0.65, w_setu)
			target_h = lerpf(target_h, 13.8, w_lanka)
			target_h = lerpf(target_h, 5.4, w_vat)
			h = lerpf(h, target_h, flat_w)

	return h


static func check_boundary_pushback(lx: float, lz: float) -> Dictionary:
	# Natural boundaries: Himalayas north, Outer ocean deep water everywhere else
	if lz < -8535.0:
		return {"blocked": true, "push_dir": Vector2(0.0, 1.0), "reason": "Journey ends here. The towering Himalayas bar your path."}
	if lz > 8150.0 or lx < -5700.0 or lx > 5700.0:
		var push_x := 0.0 if absf(lx) < 5600.0 else -signf(lx)
		var push_z := -1.0 if lz > 8100.0 else 0.0
		return {"blocked": true, "push_dir": Vector2(push_x, push_z).normalized(), "reason": "Journey ends here. Find another route."}
	var th := terrain_height(lx, lz)
	if th < OCEAN_LEVEL - 0.65 and not is_ram_setu_causeway(lx, lz):
		# Push gently toward nearest inland shore/causeway direction
		var grad_x := terrain_height(lx + 4.0, lz) - terrain_height(lx - 4.0, lz)
		var grad_z := terrain_height(lx, lz + 4.0) - terrain_height(lx, lz - 4.0)
		var pdir := Vector2(grad_x, grad_z)
		if pdir.length() < 0.01:
			pdir = Vector2(-signf(lx), 0.0)
		else:
			pdir = pdir.normalized()
		return {"blocked": true, "push_dir": pdir, "reason": "Journey ends here. The deep ocean currents bar your passage — follow the coast or Ram Setu."}
	return {"blocked": false, "push_dir": Vector2.ZERO, "reason": ""}
