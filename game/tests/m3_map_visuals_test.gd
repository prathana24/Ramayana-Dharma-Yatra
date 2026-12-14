extends SceneTree

## M3 Verification Test:
## - BGMI A1..H8 grid bounds over authoritative WorldConfig.WORLD_RECT
## - Real heightmap relief texture generation & terrain contrast (ocean vs ridge vs plains)
## - <= 1.0 m world<->map<->screen round-trip across >= 28 baseline landmarks + all 79 POIs
## - Filter toggles (danger/forts/villages/shrines/mounts/routes/grid)
## - Fog of discovery & chunk cell tracking
## - Route distance & On-Foot / Horse ETA formatting on WorldMapView
## - Minimap Round/Square toggle, zoom levels, north-up toggle, threat markers

var _fails := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  %s" % msg)
	else:
		print("FAIL  %s" % msg)
		_fails += 1


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func():
		print("FAIL  M3 test timed out")
		quit(1)
	)
	await _run()
	print("==============================================")
	print("M3 MAP VISUALS & GRID TEST: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)


func _run() -> void:
	await process_frame
	var wc := load("res://scripts/systems/world_config.gd")
	var wmd := load("res://scripts/systems/world_map_data.gd")
	var wmc_sc := load("res://scripts/ui/world_map_canvas.gd")
	var wmv_sc := load("res://scripts/ui/pages/world_map_view.gd")
	var mm_sc := load("res://scripts/ui/minimap_widget.gd")

	# 1. BGMI Grid A1..H8 coverage over WorldConfig.WORLD_RECT
	_check(wmc_sc.get_grid_cell_label(Vector2(-5999.0, -9999.0)) == "A1", "NW corner (-5999, -9999) maps to grid A1")
	_check(wmc_sc.get_grid_cell_label(Vector2(5999.0, 9999.0)) == "H8", "SE corner (5999, 9999) maps to grid H8")
	var g_ayo: String = wmc_sc.get_grid_cell_label(Vector2(0.0, -7168.0))
	var g_lanka: String = wmc_sc.get_grid_cell_label(Vector2(0.0, 6100.0))
	_check(g_ayo.begins_with("E") and g_lanka.begins_with("E") and g_ayo != g_lanka, "Ayodhya [%s] and Lanka [%s] map to distinct grid rows" % [g_ayo, g_lanka])
	var r_tl: Rect2 = wmc_sc.get_grid_cell_rect(0, 0)
	var r_br: Rect2 = wmc_sc.get_grid_cell_rect(7, 7)
	_check(r_tl.position.is_equal_approx(wc.WORLD_RECT.position) and r_br.end.is_equal_approx(wc.WORLD_RECT.end), "A1..H8 grid tiles exact WorldConfig.WORLD_RECT (12km x 20km)")

	# 2. Live Heightmap Relief Shading Texture
	var rel_tex: ImageTexture = wmc_sc.build_relief_texture()
	_check(rel_tex != null and rel_tex.get_width() >= 120 and rel_tex.get_height() >= 200, "Relief texture generated (%dx%d)" % [rel_tex.get_width(), rel_tex.get_height()])
	var rel_img: Image = rel_tex.get_image()
	var px_ocean: Color = rel_img.get_pixel(10, 160) # Palk ocean flank
	var px_lanka: Color = rel_img.get_pixel(72, 195) # Lanka highland
	var px_forest: Color = rel_img.get_pixel(72, 95) # Dandakaranya forest
	var px_diff: float = absf(px_ocean.r - px_lanka.r) + absf(px_ocean.g - px_lanka.g) + absf(px_ocean.b - px_lanka.b)
	_check(
		px_ocean.b > px_ocean.r and px_forest.g > px_forest.b and px_diff > 0.10,
		"Relief shading shows terrain & elevation contrast (ocean vs forest vs Lanka plateau)"
	)

	# 3. Round-Trip <= 1.0 m across >= 28 baseline landmarks + ALL 79 POIs
	var wmc: WorldMapCanvas = wmc_sc.new()
	wmc.size = Vector2(1280, 900)
	root.add_child(wmc)
	await process_frame
	wmc.reset_view()

	var base_count: int = wmd.LANDMARKS.size()
	var pois: Array = wmd.get_all_pois()
	_check(base_count >= 28, "Baseline landmarks count=%d (>= 28)" % base_count)
	_check(pois.size() >= 79, "Full POI count=%d (>= 79)" % pois.size())

	var max_rt_err := 0.0
	var max_scr_err := 0.0
	for lm in pois:
		var wp: Vector2 = lm["world_pos"]
		var sc3: Vector3 = wmd.world_to_scene_xz("OpenWorld", wp)
		var back: Vector2 = wmd.scene_to_world_xz("OpenWorld", sc3)
		max_rt_err = maxf(max_rt_err, wp.distance_to(back))

		var sp: Vector2 = wmc.world_to_screen(wp)
		var wback: Vector2 = wmc.screen_to_world(sp)
		max_scr_err = maxf(max_scr_err, wp.distance_to(wback))

	# Test again under zoomed & panned view
	wmc.focus_on_world(Vector2(18.0, -2800.0), 3.6)
	for lm in pois:
		var wp: Vector2 = lm["world_pos"]
		var sp: Vector2 = wmc.world_to_screen(wp)
		var wback: Vector2 = wmc.screen_to_world(sp)
		max_scr_err = maxf(max_scr_err, wp.distance_to(wback))

	_check(max_rt_err <= 1.0 and max_scr_err <= 1.0, "All %d POIs/landmarks round-trip <= 1.0 m (world=%.4f m, screen=%.4f m)" % [pois.size(), max_rt_err, max_scr_err])

	# 4. Filter Toggles & Fog of Discovery
	var danger_poi: Dictionary = wmd.get_landmark("viradha_dread_fort")
	var village_poi: Dictionary = wmd.get_landmark("ayodhya_palace")
	_check((not danger_poi.is_empty()) and (not village_poi.is_empty()), "Danger POI (viradha_dread_fort) and Ayodhya Palace resolve cleanly")
	_check(wmc.passes_poi_filter(danger_poi) and wmc.passes_poi_filter(village_poi), "Default filters show Danger and City POIs")
	wmc.set_filter("danger", false)
	_check((not wmc.passes_poi_filter(danger_poi)) and wmc.passes_poi_filter(village_poi), "Disabling 'danger' filter hides Danger POIs only")
	wmc.set_filter("danger", true)

	wmc.explored_regions = ["ayodhya"]
	wmc.set_discovered_cells(["0,-14"])
	_check(wmc.is_world_pos_discovered(Vector2(10.0, -7168.0)), "Walked Ayodhya chunk marked discovered")
	_check(not wmc.is_world_pos_discovered(Vector2(0.0, 6100.0)), "Unvisited Lanka cell remains shaded by fog of discovery")

	# 5. WorldMapView Route Distance & Foot/Horse ETA + Filters UI
	var wmv: WorldMapView = wmv_sc.new()
	wmv.size = Vector2(1920, 1080)
	root.add_child(wmv)
	await process_frame
	wmv.canvas.set_player_state(Vector2(0.0, -7168.0), 0.0)
	wmv._on_landmark_selected(wmd.get_landmark("panchavati_hermitage"))
	wmv._on_set_destination()
	wmv.sync_live_state(Vector2(0.0, -7168.0), 0.0, [])
	var rdist: float = wmv.canvas.get_route_distance_meters()
	_check(rdist > 4000.0, "Route from Ayodhya to Panchavati computed accurately (%.0f m)" % rdist)
	_check(("Foot " in wmv._dist_label.text) and ("Horse " in wmv._dist_label.text) and ("[" in wmv._dist_label.text), "WorldMapView shows grid ref + Foot & Horse ETA: '%s'" % wmv._dist_label.text)
	_check(wmv._filter_btns.has("danger") and wmv._filter_btns.has("grid") and wmv._filter_btns.has("mounts"), "WorldMapView exposes interactive POI/grid filter toggle chips")

	# 6. MinimapWidget Round/Square Toggle, Zoom, North-Up, Threats
	var mm: MinimapWidget = mm_sc.new()
	root.add_child(mm)
	await process_frame
	var init_round: bool = mm.is_round_shape
	mm.toggle_shape()
	var after_toggle: bool = mm.is_round_shape
	mm.toggle_shape()
	_check(init_round != after_toggle and mm.is_round_shape == init_round, "Minimap shape toggles Round <-> Square cleanly")
	var init_zoom: int = mm.zoom_idx
	mm.cycle_zoom()
	_check(mm.zoom_idx != init_zoom, "Minimap cycles zoom levels cleanly")
	mm.toggle_north_up()
	_check(mm.north_up == true, "Minimap remains FIXED North-Up per blueprint")
	mm.update_navigation("OpenWorld", Vector2(0.0, -7168.0), 0.25, "panchavati_hermitage", [
		{"world_pos": Vector2(15.0, -7140.0), "label": "Rakshasa", "color": Color(0.8, 0.2, 0.2), "radius": 4.2, "kind": "threat"}
	])
	await process_frame
	_check(mm.scene_markers.size() == 1, "Minimap accepts threat markers and redraws cleanly")

	wmc.queue_free()
	wmv.queue_free()
	mm.queue_free()
	await process_frame
