extends SceneTree

## M4 Verification Test:
## - Data-driven region_moods.json loading & spatial border smoothing (no abrupt jump across borders)
## - Per-region sky, fog, ambient, sunlight & color grading transitions (Ayodhya/Forest/Coast/Lanka)
## - Configurable grass/small-prop/POI interior range culling via WorldChunkBuilder & RegionMoodManager
## - Measures frame-time impact of M4 culling ON vs OFF inside OpenWorld

var _fails := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  %s" % msg)
	else:
		print("FAIL  %s" % msg)
		_fails += 1


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func():
		print("FAIL  M4 test timed out")
		quit(1)
	)
	await _run()
	print("==============================================")
	print("M4 MOODS & CULLING TEST: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)


func _run() -> void:
	await process_frame
	var rmm := load("res://scripts/systems/region_mood_manager.gd")
	var wcb := load("res://scripts/systems/world_chunk_builder.gd")
	var game_al := root.get_node_or_null("Game")
	_check(game_al != null, "Game autoload present")

	# 1. Data-driven Moods & Smooth Distance Blending Across Borders
	var m_ayodhya: Dictionary = rmm.sample_mood_at(-7000.0)
	var m_border: Dictionary = rmm.sample_mood_at(-5250.0)
	var m_border_plus50: Dictionary = rmm.sample_mood_at(-5200.0)
	var m_forest: Dictionary = rmm.sample_mood_at(-2800.0)
	var m_coast: Dictionary = rmm.sample_mood_at(2600.0)
	var m_lanka: Dictionary = rmm.sample_mood_at(5800.0)

	_check(str(m_ayodhya.get("primary_region", "")) == "ayodhya", "Ayodhya mood active at Z=-7000")
	_check(str(m_forest.get("primary_region", "")) == "dandakaranya", "Forest mood active at Z=-2800")
	_check(str(m_coast.get("primary_region", "")) == "southern_coast", "Southern Coast mood active at Z=2600")
	_check(str(m_lanka.get("primary_region", "")) == "lanka", "Lanka mood active at Z=5800")

	var sun_a: Color = m_ayodhya["sun_color"]
	var sun_b: Color = m_border["sun_color"]
	var sun_b2: Color = m_border_plus50["sun_color"]
	var sun_f: Color = m_forest["sun_color"]
	var fog_c: Color = m_coast["fog_color"]
	var fog_l: Color = m_lanka["fog_color"]
	_check(sun_a.g > sun_b.g or absf(sun_a.r - sun_f.r) > 0.02, "Ayodhya vs Forest sunlight tones differ (%s vs %s)" % [str(sun_a), str(sun_f)])
	_check(absf(sun_b.g - sun_b2.g) < 0.03 and absf(sun_b.r - sun_b2.r) < 0.03, "Border transition at Z=-5250 -> -5200 is continuous (no snap)")
	_check(fog_c.b > fog_c.r and fog_l.r > fog_l.b, "Coast fog is oceanic blue and Lanka fog is volcanic warm crimson")

	# 2. Culling Config & Chunk MultiMesh Tags
	var ccfg: Dictionary = rmm.get_culling_config()
	_check(
		float(ccfg.get("grass_end_m", 0.0)) < float(ccfg.get("small_prop_end_m", 0.0)) and float(ccfg.get("small_prop_end_m", 0.0)) < float(ccfg.get("poi_interior_end_m", 0.0)) and float(ccfg.get("poi_interior_end_m", 0.0)) < float(ccfg.get("poi_exterior_end_m", 0.0)),
		"Configured culling hierarchy strictly ordered: grass=%.0fm < small=%.0fm < interior=%.0fm < exterior=%.0fm" % [
			float(ccfg.get("grass_end_m")), float(ccfg.get("small_prop_end_m")), float(ccfg.get("poi_interior_end_m")), float(ccfg.get("poi_exterior_end_m"))
		]
	)

	# 3. Verify OpenWorld Atmosphere + Culling Toggle + Frame-Time Impact
	var ow_sc: PackedScene = load("res://scenes/open_world.tscn")
	game_al.pending_save_data = {}
	var ow := ow_sc.instantiate()
	root.add_child(ow)
	await create_timer(0.35).timeout

	var wc_al := root.get_node("WorldConfig")
	wc_al.logical_player_pos = Vector3(0.0, 1.0, -7000.0)
	ow._apply_region_atmosphere("ayodhya", 1.0)
	var ayo_fog_col: Color = ow.world_env.environment.fog_light_color

	wc_al.logical_player_pos = Vector3(0.0, 1.0, 5800.0)
	ow._apply_region_atmosphere("lanka", 1.0)
	var lanka_fog_col: Color = ow.world_env.environment.fog_light_color
	_check(ayo_fog_col.b > lanka_fog_col.b and lanka_fog_col.r > lanka_fog_col.b, "OpenWorld applies live Lanka crimson mood vs Ayodhya golden mood")

	var culled_cnt: int = wcb.set_culling_enabled(ow, false)
	_check(culled_cnt >= 4, "OpenWorld chunks expose %d range-culled MultiMesh groups (grass/small props/interiors)" % culled_cnt)
	await create_timer(0.25).timeout

	# Measure 30 frames with culling OFF vs ON
	var t0 := Time.get_ticks_usec()
	for i in range(30):
		await process_frame
	var ms_off := float(Time.get_ticks_usec() - t0) / 30000.0

	wcb.set_culling_enabled(ow, true)
	await create_timer(0.15).timeout
	var t1 := Time.get_ticks_usec()
	for i in range(30):
		await process_frame
	var ms_on := float(Time.get_ticks_usec() - t1) / 30000.0
	print("INFO  M4 Culling Timing (display=%s): Culling OFF=%.2f ms/frame | Culling ON=%.2f ms/frame (%d culled MultiMeshes)" % [DisplayServer.get_name(), ms_off, ms_on, culled_cnt])
	_check(ms_on > 0.0 and culled_cnt >= 4, "M4 culling toggle & frame-time sample completed cleanly")

	ow.queue_free()
	await process_frame
