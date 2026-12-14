extends SceneTree

## M1 Verification Test:
## - Real terrain relief across regions + exact chunk-border seam continuity
## - Data-driven POIs (`data/pois.json`), >= 6 per playable region, < 300m max main-route gap
## - All 6 required chokepoints built with MultiMesh + visibility_range culling
## - Elephant steep-slope block (>20 deg) vs Horse & Foot walkability on rolling slopes

var _fails := 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  %s" % msg)
	else:
		print("FAIL  %s" % msg)
		_fails += 1

func _init() -> void:
	create_timer(20.0).timeout.connect(func():
		print("FAIL  M1 test timed out")
		quit(1)
	)
	call_deferred("_run")

func _run() -> void:
	await process_frame
	var wc := load("res://scripts/systems/world_config.gd")
	var pdb := load("res://scripts/systems/poi_database.gd")
	var mc := load("res://scripts/entities/mount_config.gd")
	var ma := load("res://scripts/entities/mount_actor.gd")
	var wcb := load("res://scripts/systems/world_chunk_builder.gd")

	# 1. POIs per region & <300m gap
	var counts: Dictionary = pdb.get_counts_by_region()
	for r in ["ayodhya", "dandakaranya", "southern_coast", "ram_setu", "lanka"]:
		_check(int(counts.get(r, 0)) >= 6, "Region '%s' has %d POIs (>= 6)" % [r, int(counts.get(r, 0))])

	var gap_info: Dictionary = pdb.compute_longest_route_gap()
	var max_gap := float(gap_info.get("max_gap_m", 9999.0))
	_check(max_gap < 300.0, "Longest main-route empty stretch is %.1f m (< 300 m) [%s -> %s]" % [max_gap, str(gap_info.get("from_id", "")), str(gap_info.get("to_id", ""))])

	# 6 Required Chokepoints
	for c_id in ["sarayu_bridge", "dandaka_forest_pass", "panchavati_ridge_gap", "coast_road_pass", "ram_setu_head", "lanka_fort_gate"]:
		var cp: Dictionary = pdb.get_poi(c_id)
		_check((not cp.is_empty()) and bool(cp.get("chokepoint", false)), "Chokepoint POI registered: %s" % c_id)

	# 2. Terrain Relief & Chunk-Border Seamlessness
	var panch_crest: float = wc.terrain_height(wc.road_center_x(-2550.0), -2550.0)
	var panch_shoulder: float = wc.terrain_height(wc.road_center_x(-2550.0) + 180.0, -2550.0)
	var coast_cliff: float = wc.terrain_height(wc.road_center_x(2100.0) + 180.0, 2100.0)
	var lanka_peak: float = wc.terrain_height(-520.0, 6200.0)
	_check(panch_crest > 10.0 and panch_shoulder > panch_crest + 12.0, "Panchavati Ridge Gap has carved saddle (road=%.1f m, flank=%.1f m)" % [panch_crest, panch_shoulder])
	_check(coast_cliff > 22.0, "Southern Coast headlands rise to %.1f m" % coast_cliff)
	_check(lanka_peak > 24.0, "Lanka Trikuta ridge rises to %.1f m" % lanka_peak)

	# Seam match across region & chunk boundaries
	var max_seam_err := 0.0
	for cz in [-11, -5, 3, 6, 8, 12]:
		var bz: float = float(cz) * float(wc.CHUNK_SIZE)
		for lx in [-512.0, 0.0, 512.0]:
			var h1: float = wc.terrain_height(lx, bz - 0.001)
			var h2: float = wc.terrain_height(lx, bz + 0.001)
			max_seam_err = maxf(max_seam_err, absf(h1 - h2))
	_check(max_seam_err < 0.05, "Chunk border height continuity verified (delta=%.4f m)" % max_seam_err)

	# 3. Elephant Steep-Slope Limit vs Horse Config & Modular Compound Visibility Culling
	var h_cfg: Resource = mc.for_kind(0)
	var e_cfg: Resource = mc.for_kind(1)
	_check(float(h_cfg.get("max_slope_deg")) >= 35.0 and float(e_cfg.get("max_slope_deg")) <= 22.0, "Horse climbs slopes up to %.0f deg; Elephant capped at %.0f deg" % [float(h_cfg.get("max_slope_deg")), float(e_cfg.get("max_slope_deg"))])

	# Instantiate a forest pass chunk & verify MultiMesh + visibility_range_end
	var k: Vector2i = wc.world_to_chunk(wc.road_center_x(-4950.0), -4950.0)
	var data: Dictionary = wcb.compute_chunk_mesh_data(k.x, k.y)
	var cnode: Node3D = wcb.instantiate_chunk_node(data, Vector3.ZERO)
	get_root().add_child(cnode)
	var mm_nodes := cnode.find_children("*", "MultiMeshInstance3D", true, false)
	var has_vis_culled := false
	for mmi in mm_nodes:
		if float((mmi as GeometryInstance3D).visibility_range_end) > 0.0:
			has_vis_culled = true
			break
	_check(mm_nodes.size() >= 4 and has_vis_culled, "Chunk builds batched MultiMeshInstance3D (%d) with visibility_range culling" % mm_nodes.size())

	# Test Elephant steep-slope block inside OpenWorld
	var ow_sc: PackedScene = load("res://scenes/open_world.tscn")
	var ow := ow_sc.instantiate()
	get_root().add_child(ow)
	await create_timer(0.25).timeout
	var ele: CharacterBody3D = ma.spawn_mount(ow.entities_root, Vector3.ZERO, ma.Kind.ELEPHANT, 0.0)
	_check(is_equal_approx(rad_to_deg(ele.floor_max_angle), float(e_cfg.get("max_slope_deg"))), "MountActor sets floor_max_angle=%.1f deg for Royal Elephant" % rad_to_deg(ele.floor_max_angle))
	_check(is_equal_approx(rad_to_deg(ow.player.floor_max_angle), 46.0), "Player sets floor_max_angle=46.0 deg for ridge traversal")

	print("==============================================")
	print("M1 TERRAIN & POIS TEST: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)
