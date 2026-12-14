class_name WorldMapCanvas
extends Control

## Interactive Top-Down Geographical Cartographic Canvas for the unified Ramayana World.
## Supports smooth zoom, drag-pan, landmark/region selection, fog-of-war shading,
## live player arrow, A*-style road routing, legend, and compass rose.

signal landmark_selected(lm: Dictionary)
signal region_selected(reg: Dictionary)
signal custom_marker_changed(active: bool, world_pos: Vector2)

var map_zoom := 1.0
var min_zoom := 0.75
var max_zoom := 18.0
var pan_center := Vector2(0.0, -400.0) # WorldConfig XY coordinate at screen center

var player_world_pos := Vector2(0.0, -7168.0)
var player_heading := 0.0
const GRID_COLS := 8
const GRID_ROWS := 8
const _WC := preload("res://scripts/systems/world_config.gd")
const _DP := preload("res://scripts/ui/dharma_palette.gd")

static var _cached_relief_tex: ImageTexture = null

var active_dest_id := "sarayu_ghat"
var selected_landmark_id := "sarayu_ghat"
var selected_region_id := "ayodhya"
var has_custom_marker := false
var custom_marker_pos := Vector2.ZERO
var explored_regions: Array = ["ayodhya"]
var discovered_cells: Array = [] # Array of "cx,cz" keys physically walked by player
var extra_markers: Array = [] # [{pos: Vector2, label: String, color: Color, kind: String}]
var show_fog := true
var show_legend := true
var filters := {
	"villages": true,
	"shrines": true,
	"forts": true,
	"danger": true,
	"mounts": true,
	"routes": true,
	"grid": true,
}

var _dragging := false
var _drag_moved := false
var _drag_start := Vector2.ZERO
var _atlas_tex: Texture2D = null
var _relief_tex: ImageTexture = null


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	if ResourceLoader.exists("res://assets/ui/bharatavarsha_atlas_2k.png"):
		_atlas_tex = load("res://assets/ui/bharatavarsha_atlas_2k.png") as Texture2D
	_relief_tex = build_relief_texture()


static func build_relief_texture() -> ImageTexture:
	if _cached_relief_tex != null:
		return _cached_relief_tex
	var w := 144
	var h := 240
	var wr: Rect2 = _WC.WORLD_RECT
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for py in range(h):
		var vz := wr.position.y + ((float(py) + 0.5) / float(h)) * wr.size.y
		for px in range(w):
			var vx := wr.position.x + ((float(px) + 0.5) / float(w)) * wr.size.x
			heights[py * w + px] = _WC.terrain_height(vx, vz)

	var dx_step := wr.size.x / float(w)
	var dz_step := wr.size.y / float(h)
	var sun_dir := Vector3(-0.58, 0.72, -0.38).normalized()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for py in range(h):
		var vz := wr.position.y + ((float(py) + 0.5) / float(h)) * wr.size.y
		var y0 := maxi(0, py - 1)
		var y1 := mini(h - 1, py + 1)
		for px in range(w):
			var x0 := maxi(0, px - 1)
			var x1 := mini(w - 1, px + 1)
			var elev := heights[py * w + px]
			var dhx := (heights[py * w + x1] - heights[py * w + x0]) / maxf(1.0, float(x1 - x0) * dx_step)
			var dhz := (heights[y1 * w + px] - heights[y0 * w + px]) / maxf(1.0, float(y1 - y0) * dz_step)
			var nrm := Vector3(-dhx * 3.8, 1.0, -dhz * 3.8).normalized()
			var shade := clampf(0.56 + nrm.dot(sun_dir) * 0.58, 0.36, 1.24)

			var col: Color
			if elev <= -0.15:
				var shallow := clampf((elev + 4.5) / 4.35, 0.0, 1.0)
				col = Color(0.045, 0.105, 0.215).lerp(Color(0.11, 0.36, 0.44), shallow)
			elif vz > 4150.0:
				var t := clampf(elev / 26.0, 0.0, 1.0)
				col = Color(0.26, 0.21, 0.16).lerp(Color(0.45, 0.32, 0.21), t)
			elif vz > 2400.0:
				var t := clampf(elev / 26.0, 0.0, 1.0)
				col = Color(0.46, 0.41, 0.28).lerp(Color(0.38, 0.34, 0.24), t)
			elif vz > -5250.0:
				var t := clampf(elev / 28.0, 0.0, 1.0)
				col = Color(0.16, 0.30, 0.17).lerp(Color(0.41, 0.35, 0.24), t)
			else:
				var t := clampf(elev / 18.0, 0.0, 1.0)
				col = Color(0.28, 0.36, 0.21).lerp(Color(0.48, 0.42, 0.29), t)

			img.set_pixel(px, py, Color(clampf(col.r * shade, 0.0, 1.0), clampf(col.g * shade, 0.0, 1.0), clampf(col.b * shade, 0.0, 1.0), 1.0))

	_cached_relief_tex = ImageTexture.create_from_image(img)
	return _cached_relief_tex


static func get_grid_cell_label(wpos: Vector2) -> String:
	var wr: Rect2 = _WC.WORLD_RECT
	var nx := clampf((wpos.x - wr.position.x) / maxf(1.0, wr.size.x), 0.0, 0.9999)
	var nz := clampf((wpos.y - wr.position.y) / maxf(1.0, wr.size.y), 0.0, 0.9999)
	var ci := clampi(int(floorf(nx * float(GRID_COLS))), 0, GRID_COLS - 1)
	var ri := clampi(int(floorf(nz * float(GRID_ROWS))), 0, GRID_ROWS - 1)
	return "%s%d" % [char(65 + ci), ri + 1]


static func get_grid_cell_rect(col_idx: int, row_idx: int) -> Rect2:
	var wr: Rect2 = _WC.WORLD_RECT
	var cw := wr.size.x / float(GRID_COLS)
	var ch := wr.size.y / float(GRID_ROWS)
	return Rect2(wr.position.x + float(col_idx) * cw, wr.position.y + float(row_idx) * ch, cw, ch)


func set_filter(key: String, enabled: bool) -> void:
	filters[key] = enabled
	queue_redraw()


func set_discovered_cells(cells: Array) -> void:
	discovered_cells = cells.duplicate()
	queue_redraw()


func is_world_pos_discovered(wpos: Vector2) -> bool:
	var ch: Vector2i = _WC.world_to_chunk(wpos.x, wpos.y)
	var key := "%d,%d" % [ch.x, ch.y]
	if key in discovered_cells:
		return true
	var reg := WorldMapData.get_region_at_world(wpos)
	var rid := str(reg.get("id", ""))
	return rid != "" and (rid in explored_regions)


func passes_poi_filter(lm: Dictionary) -> bool:
	var is_danger := bool(lm.get("danger_poi", int(lm.get("tier", 1)) >= 4))
	if is_danger:
		return bool(filters.get("danger", true))
	var kind := str(lm.get("type", lm.get("legacy_type", "landmark")))
	match kind:
		"village", "market":
			return bool(filters.get("villages", true))
		"temple", "hermitage", "shrine":
			return bool(filters.get("shrines", true))
		"fort", "camp", "gate", "bridge", "ruins", "boss":
			return bool(filters.get("forts", true))
		"mount_horse", "mount_elephant":
			return bool(filters.get("mounts", true))
		_:
			return true


func get_route_distance_meters() -> float:
	if active_dest_id == "":
		return 0.0
	var dlm := WorldMapData.get_landmark(active_dest_id)
	if dlm.is_empty():
		return 0.0
	var route_w := WorldMapData.compute_route(player_world_pos, dlm["world_pos"])
	if route_w.size() < 2:
		return WorldMapData.distance_meters(player_world_pos, dlm["world_pos"])
	var total := 0.0
	for i in range(route_w.size() - 1):
		total += (route_w[i] as Vector2).distance_to(route_w[i + 1] as Vector2)
	return total


func set_player_state(world_pos: Vector2, heading_rad: float) -> void:
	player_world_pos = world_pos
	player_heading = heading_rad
	queue_redraw()


func set_destination(lm_id: String) -> void:
	active_dest_id = lm_id
	if lm_id != "":
		selected_landmark_id = lm_id
	queue_redraw()


func set_explored_regions(regs: Array) -> void:
	explored_regions = regs.duplicate()
	queue_redraw()


func set_extra_markers(markers: Array) -> void:
	extra_markers = markers.duplicate()
	queue_redraw()


func zoom_in() -> void:
	set_zoom(map_zoom * 1.25)


func zoom_out() -> void:
	set_zoom(map_zoom / 1.25)


func set_zoom(z: float, focal_screen: Vector2 = Vector2(-1, -1)) -> void:
	var old_z := map_zoom
	var new_z := clampf(z, min_zoom, max_zoom)
	if is_equal_approx(old_z, new_z):
		return
	if focal_screen.x >= 0.0 and focal_screen.y >= 0.0:
		var before_w := screen_to_world(focal_screen)
		map_zoom = new_z
		var after_w := screen_to_world(focal_screen)
		pan_center += (before_w - after_w)
	else:
		map_zoom = new_z
	_clamp_pan()
	queue_redraw()


func focus_on_world(world_pos: Vector2, target_zoom: float = -1.0) -> void:
	pan_center = world_pos
	if target_zoom > 0.0:
		map_zoom = clampf(target_zoom, min_zoom, max_zoom)
	_clamp_pan()
	queue_redraw()


func reset_view() -> void:
	pan_center = Vector2(0.0, -400.0)
	map_zoom = 1.0
	queue_redraw()


func _base_pixels_per_meter() -> float:
	var sz := size
	if sz.x < 10.0 or sz.y < 10.0:
		return 0.048
	var sx := (sz.x * 0.90) / WorldMapData.WORLD_RECT.size.x
	var sy := (sz.y * 0.92) / WorldMapData.WORLD_RECT.size.y
	return minf(sx, sy)


func world_to_screen(wpos: Vector2) -> Vector2:
	var ppm := _base_pixels_per_meter() * map_zoom
	return size * 0.5 + (wpos - pan_center) * ppm


func screen_to_world(spos: Vector2) -> Vector2:
	var ppm := maxf(0.0005, _base_pixels_per_meter() * map_zoom)
	return pan_center + (spos - size * 0.5) / ppm


func _clamp_pan() -> void:
	pan_center.x = clampf(pan_center.x, WorldMapData.WORLD_RECT.position.x - 400.0, WorldMapData.WORLD_RECT.end.x + 400.0)
	pan_center.y = clampf(pan_center.y, WorldMapData.WORLD_RECT.position.y - 400.0, WorldMapData.WORLD_RECT.end.y + 400.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_zoom(map_zoom * 1.18, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_zoom(map_zoom / 1.18, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if has_custom_marker:
				clear_custom_marker()
				accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_drag_start = mb.position
			else:
				if _dragging and not _drag_moved:
					_handle_click(mb.position)
				_dragging = false
				_drag_moved = false
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		if mm.position.distance_to(_drag_start) > 4.0:
			_drag_moved = true
		var ppm := maxf(0.01, _base_pixels_per_meter() * map_zoom)
		pan_center -= mm.relative / ppm
		_clamp_pan()
		queue_redraw()
		accept_event()


func _handle_click(spos: Vector2) -> void:
	# Check POI / landmark proximity in screen pixels first
	var best_lm := {}
	var best_dist := 24.0
	for lm in WorldMapData.get_all_pois():
		if not passes_poi_filter(lm):
			continue
		var sp := world_to_screen(lm["world_pos"])
		var d := sp.distance_to(spos)
		if d < best_dist:
			best_dist = d
			best_lm = lm
	if not best_lm.is_empty():
		selected_landmark_id = str(best_lm["id"])
		selected_region_id = str(best_lm.get("region_id", best_lm.get("region", "")))
		landmark_selected.emit(best_lm)
		queue_redraw()
		return

	var wpos := screen_to_world(spos)
	if has_custom_marker and world_to_screen(custom_marker_pos).distance_to(spos) <= 18.0:
		clear_custom_marker()
		return
	set_custom_marker(wpos)
	var reg := WorldMapData.get_region_at_world(wpos)
	if not reg.is_empty():
		selected_region_id = str(reg["id"])
		region_selected.emit(reg)
		queue_redraw()


func set_custom_marker(wpos: Vector2) -> void:
	var wr: Rect2 = _WC.WORLD_RECT
	custom_marker_pos = Vector2(
		clampf(wpos.x, wr.position.x + 20.0, wr.end.x - 20.0),
		clampf(wpos.y, wr.position.y + 20.0, wr.end.y - 20.0)
	)
	has_custom_marker = true
	custom_marker_changed.emit(true, custom_marker_pos)
	queue_redraw()


func clear_custom_marker() -> void:
	has_custom_marker = false
	custom_marker_pos = Vector2.ZERO
	custom_marker_changed.emit(false, Vector2.ZERO)
	queue_redraw()


func _draw() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return

	# 1. Deep Ocean Cartographic Backdrop + Live Heightmap Relief Shading (1:1 georeferenced)
	draw_rect(Rect2(Vector2.ZERO, size), _DP.INDIGO_DEEP, true)
	var atlas_tl := world_to_screen(WorldMapData.WORLD_RECT.position)
	var atlas_br := world_to_screen(WorldMapData.WORLD_RECT.end)
	var world_scr_rect := Rect2(atlas_tl, atlas_br - atlas_tl)
	if _relief_tex == null:
		_relief_tex = build_relief_texture()
	if _relief_tex != null:
		draw_texture_rect(_relief_tex, world_scr_rect, false)
	if _atlas_tex != null:
		draw_texture_rect(_atlas_tex, world_scr_rect, false, Color(1.0, 1.0, 1.0, 0.24))

	# 2. BGMI Cartographic Grid A1..H8 over authoritative WorldConfig.WORLD_RECT
	var ui_font: Font = _DP.get_body_font()
	if ui_font == null:
		ui_font = ThemeDB.fallback_font
	if bool(filters.get("grid", true)):
		var wr: Rect2 = WorldMapData.WORLD_RECT
		var cw := wr.size.x / float(GRID_COLS)
		var ch := wr.size.y / float(GRID_ROWS)
		var g_col := Color(_DP.GOLD.r, _DP.GOLD.g, _DP.GOLD.b, 0.28)
		for ci in range(GRID_COLS + 1):
			var wx := wr.position.x + float(ci) * cw
			var a := world_to_screen(Vector2(wx, wr.position.y))
			var b := world_to_screen(Vector2(wx, wr.end.y))
			draw_line(a, b, g_col, 1.2)
		for ri in range(GRID_ROWS + 1):
			var wz := wr.position.y + float(ri) * ch
			var a := world_to_screen(Vector2(wr.position.x, wz))
			var b := world_to_screen(Vector2(wr.end.x, wz))
			draw_line(a, b, g_col, 1.2)
		if ui_font != null:
			for ci in range(GRID_COLS):
				var mid_x := wr.position.x + (float(ci) + 0.5) * cw
				var hp := world_to_screen(Vector2(mid_x, wr.position.y))
				var hx := clampf(hp.x - 5.0, 22.0, size.x - 22.0)
				var hy := clampf(hp.y + 15.0, 16.0, size.y - 20.0)
				draw_string(ui_font, Vector2(hx, hy), char(65 + ci), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _DP.GOLD_BRIGHT)
			for ri in range(GRID_ROWS):
				var mid_z := wr.position.y + (float(ri) + 0.5) * ch
				var vp := world_to_screen(Vector2(wr.position.x, mid_z))
				var vx := clampf(vp.x + 6.0, 8.0, size.x - 24.0)
				var vy := clampf(vp.y + 4.0, 26.0, size.y - 12.0)
				draw_string(ui_font, Vector2(vx, vy), str(ri + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _DP.GOLD_BRIGHT)
			if map_zoom >= 1.35:
				for ci in range(GRID_COLS):
					for ri in range(GRID_ROWS):
						var crect := get_grid_cell_rect(ci, ri)
						var cpos := world_to_screen(crect.position + Vector2(110.0, 220.0))
						if cpos.x > 16.0 and cpos.x < size.x - 32.0 and cpos.y > 20.0 and cpos.y < size.y - 16.0:
							draw_string(ui_font, cpos, "%s%d" % [char(65 + ci), ri + 1], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(_DP.PARCHMENT.r, _DP.PARCHMENT.g, _DP.PARCHMENT.b, 0.34))

	# 3. Delicate Shorelines & Selected District Highlights (preserving underlying relief shading)
	_draw_landmass(WorldMapData.MAINLAND_POLY, Color(0, 0, 0, 0), Color(_DP.GOLD.r, _DP.GOLD.g, _DP.GOLD.b, 0.45))
	_draw_landmass(WorldMapData.LANKA_POLY, Color(0, 0, 0, 0), Color(_DP.SAFFRON.r, _DP.SAFFRON.g, _DP.SAFFRON.b, 0.55))

	# 4. Region Highlight Only When Active/Selected (removes distracting rectangular boxes!)
	for reg in WorldMapData.REGIONS:
		var is_sel := str(reg["id"]) == selected_region_id
		if not is_sel:
			continue
		var rr: Rect2 = reg["rect"]
		var tl := world_to_screen(rr.position)
		var br := world_to_screen(rr.end)
		var srect := Rect2(tl, br - tl)
		var col: Color = reg["color"]
		draw_rect(srect, Color(col.r, col.g, col.b, 0.10), true)
		var bcol: Color = reg["border"]
		draw_rect(srect, Color(bcol.r, bcol.g, bcol.b, 0.58), false, 1.8)

	# 5. Subtle Canopy Overlay Hints (soft translucent blend over shaded relief)
	var ppm := _base_pixels_per_meter() * map_zoom
	if _atlas_tex == null:
		for fp in WorldMapData.FOREST_PATCHES:
			var c := world_to_screen(fp["center"])
			var rx := float(fp["radius_x"]) * ppm
			var ry := float(fp["radius_y"]) * ppm
			_draw_ellipse(c, rx, ry, fp["color"])

	# 6. Rivers (Sarayu & Godavari - subtle translucent cartographic ribbon)
	for rv in WorldMapData.RIVERS:
		var pts := PackedVector2Array()
		for wp in rv["points"]:
			pts.append(world_to_screen(wp))
		var rw := maxf(2.0, float(rv["width"]) * ppm * 0.42)
		draw_polyline(pts, Color(0.14, 0.42, 0.56, 0.36), rw + 3.0, true)
		draw_polyline(pts, Color(0.28, 0.68, 0.84, 0.78), rw, true)

	# 7. Mountain Ranges (topographic ridgelines & triangular peak symbols)
	var font: Font = _DP.get_body_font()
	if font == null:
		font = ThemeDB.fallback_font
	for mr in WorldMapData.MOUNTAIN_RANGES:
		var pts: Array = mr["points"]
		for i in range(pts.size()):
			var sp := world_to_screen(pts[i])
			var sz_m := clampf(9.0 * sqrt(map_zoom), 6.0, 18.0)
			var tri := PackedVector2Array([
				sp + Vector2(0, -sz_m),
				sp + Vector2(-sz_m * 0.85, sz_m * 0.65),
				sp + Vector2(sz_m * 0.85, sz_m * 0.65),
			])
			draw_colored_polygon(tri, Color(0.45, 0.39, 0.32, 0.88))
			draw_polyline(PackedVector2Array([tri[1], tri[0], tri[2]]), Color(0.82, 0.76, 0.66, 0.85), 1.5)
		if font != null and pts.size() > 0:
			var mid := world_to_screen(pts[pts.size() / 2])
			draw_string(font, mid + Vector2(-42, 16), str(mr["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, clampi(int(10 * sqrt(map_zoom)), 9, 14), Color(0.84, 0.80, 0.72, 0.85))

	# 8. Ram Setu Stone Causeway across Palk Strait
	var p_north := world_to_screen(Vector2(0.0, 3060.0))
	var p_south := world_to_screen(Vector2(0.0, 4140.0))
	draw_line(p_north, p_south, Color(0.32, 0.78, 0.86, 0.35), clampf(16.0 * sqrt(map_zoom), 8.0, 26.0))
	draw_line(p_north, p_south, Color(0.82, 0.72, 0.44, 0.92), clampf(7.0 * sqrt(map_zoom), 4.0, 14.0))
	for step_i in range(1, 14):
		var t := float(step_i) / 14.0
		var stone_p := p_north.lerp(p_south, t)
		draw_circle(stone_p, clampf(4.2 * sqrt(map_zoom), 2.5, 8.0), Color(0.95, 0.85, 0.56))

	# 9. Road & Trail Network
	for edge in WorldMapData.ROAD_EDGES:
		var a := world_to_screen(WorldMapData.ROAD_NODES[edge[0]])
		var b := world_to_screen(WorldMapData.ROAD_NODES[edge[1]])
		draw_line(a, b, Color(0.55, 0.44, 0.25, 0.85), clampf(3.6 * sqrt(map_zoom), 2.0, 7.0))
		draw_line(a, b, Color(0.92, 0.78, 0.48, 0.65), clampf(1.4 * sqrt(map_zoom), 1.0, 2.5))

	# 10. Fog of Discovery (Chunk & Region shading; keeps map readable & selectable)
	if show_fog:
		for reg in WorldMapData.REGIONS:
			var rid := str(reg["id"])
			var rr: Rect2 = reg["rect"]
			if not (rid in explored_regions):
				var tl := world_to_screen(rr.position)
				var br := world_to_screen(rr.end)
				var frect := Rect2(tl, br - tl)
				draw_rect(frect, Color(_DP.INDIGO_DEEP.r, _DP.INDIGO_DEEP.g, _DP.INDIGO_DEEP.b, 0.46), true)
				if font != null:
					draw_string(font, tl + Vector2(12, 24), "UNEXPLORED TERRAIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, _DP.PARCHMENT_MUTED)
			elif not discovered_cells.is_empty():
				# Fine tile veil on unvisited chunks inside partially explored regions
				var step_m: float = float(_WC.CHUNK_SIZE) * 2.0
				var x := rr.position.x
				while x < rr.end.x:
					var z := rr.position.y
					while z < rr.end.y:
						var probe := Vector2(x + step_m * 0.5, z + step_m * 0.5)
						var ch: Vector2i = _WC.world_to_chunk(probe.x, probe.y)
						var ckey := "%d,%d" % [ch.x, ch.y]
						if not (ckey in discovered_cells):
							var ctl := world_to_screen(Vector2(x, z))
							var cbr := world_to_screen(Vector2(minf(x + step_m, rr.end.x), minf(z + step_m, rr.end.y)))
							draw_rect(Rect2(ctl, cbr - ctl), Color(_DP.INDIGO_DEEP.r, _DP.INDIGO_DEEP.g, _DP.INDIGO_DEEP.b, 0.16), true)
						z += step_m
					x += step_m

	# 11. Active Route Navigation Line (Player -> Selected Destination)
	if active_dest_id != "" and bool(filters.get("routes", true)):
		var dlm := WorldMapData.get_landmark(active_dest_id)
		if not dlm.is_empty():
			var route_w := WorldMapData.compute_route(player_world_pos, dlm["world_pos"])
			var route_s := PackedVector2Array()
			for wp in route_w:
				route_s.append(world_to_screen(wp))
			if route_s.size() >= 2:
				draw_polyline(route_s, Color(_DP.RIVER_TEAL.r, _DP.RIVER_TEAL.g, _DP.RIVER_TEAL.b, 0.42), 7.5, true)
				draw_polyline(route_s, _DP.GOLD_BRIGHT, 3.0, true)

	# 12. Region Titles (positioned cleanly inside each 12km x 20km band)
	if font != null:
		var offsets := {
			"himalayan_frontier": Vector2(-130.0, -8.0),
			"ayodhya": Vector2(-210.0, -28.0),
			"dandakaranya": Vector2(-240.0, -32.0),
			"southern_coast": Vector2(-240.0, -18.0),
			"ram_setu": Vector2(-200.0, 12.0),
			"lanka": Vector2(-200.0, -22.0),
		}
		for reg in WorldMapData.REGIONS:
			var rid := str(reg["id"])
			var off_v: Vector2 = offsets.get(rid, Vector2(-110.0, -18.0))
			var rc: Vector2 = world_to_screen(reg["center"]) + off_v
			var bcol: Color = reg["border"]
			var title := str(reg["name"])
			var fs := clampi(int(12 * sqrt(map_zoom)), 10, 16)
			draw_string(font, rc + Vector2(1, 1), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.03, 0.04, 0.06, 0.88))
			draw_string(font, rc, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(bcol.r, bcol.g, bcol.b, 0.95))

	# 13. Extra Dynamic Markers (e.g. Live Scene Props/NPCs/Mounts/Enemies/Map Events)
	for em in extra_markers:
		var ek := str(em.get("kind", ""))
		if ek == "mount" and not bool(filters.get("mounts", true)):
			continue
		if (ek == "threat" or ek == "fire_rain") and not bool(filters.get("danger", true)):
			continue
		var sp := world_to_screen(em.get("pos", Vector2.ZERO))
		var ecol: Color = em.get("color", _DP.SAFFRON)
		if ek == "fire_rain":
			var zone_r := maxf(14.0, float(em.get("radius_m", 42.0)) * ppm)
			var is_warn := bool(em.get("warning", false))
			draw_circle(sp, zone_r, Color(_DP.VERMILION.r, _DP.VERMILION.g, _DP.VERMILION.b, 0.16 if is_warn else 0.28))
			draw_arc(sp, zone_r, 0.0, TAU, 36, _DP.SAFFRON if is_warn else _DP.VERMILION, 2.4)
			if font != null:
				draw_string(font, sp + Vector2(-42, -zone_r - 5), str(em.get("label", "FIRE-RAIN")), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, _DP.SAFFRON if is_warn else _DP.VERMILION)
		elif ek == "supply_drop":
			draw_circle(sp, 11.0, Color(_DP.RIVER_TEAL.r, _DP.RIVER_TEAL.g, _DP.RIVER_TEAL.b, 0.28))
			draw_rect(Rect2(sp - Vector2(5.5, 5.5), Vector2(11.0, 11.0)), _DP.RIVER_TEAL, true)
			draw_rect(Rect2(sp - Vector2(6.5, 6.5), Vector2(13.0, 13.0)), _DP.GOLD_BRIGHT, false, 1.8)
			if font != null:
				draw_string(font, sp + Vector2(10, 4), str(em.get("label", "Divine Drop")), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, _DP.GOLD_BRIGHT)
		elif ek == "threat":
			var dpoly := PackedVector2Array([sp + Vector2(0, -5), sp + Vector2(5, 0), sp + Vector2(0, 5), sp + Vector2(-5, 0)])
			draw_colored_polygon(dpoly, _DP.VERMILION)
		else:
			draw_circle(sp, 4.8, ecol)
			draw_circle(sp, 5.4, _DP.INDIGO_DEEP, false, 1.2)

	# 14. Tiered POIs, Landmarks, Chokepoints, Danger Hot Drops & Destination Halo
	for lm in WorldMapData.get_all_pois():
		if not passes_poi_filter(lm):
			continue
		var lid := str(lm["id"])
		var sp := world_to_screen(lm["world_pos"])
		var is_dest := lid == active_dest_id
		var is_sel := lid == selected_landmark_id
		var tier := int(lm.get("tier", 1))
		var is_danger := bool(lm.get("danger_poi", tier >= 4))
		if is_dest:
			draw_circle(sp, 18.0, Color(0.98, 0.80, 0.22, 0.24))
			draw_arc(sp, 16.0, 0.0, TAU, 32, Color(1.0, 0.86, 0.30, 0.95), 2.2)
		elif is_sel:
			draw_arc(sp, 13.0, 0.0, TAU, 24, Color(0.35, 0.88, 0.96, 0.95), 1.8)
		var ltype := str(lm.get("legacy_type", lm.get("type", "landmark")))
		_draw_landmark_icon(sp, ltype, is_dest or is_sel, tier, is_danger)
		if font != null and (map_zoom >= 2.6 or is_dest or is_sel or (is_danger and map_zoom >= 1.15) or ltype in ["palace", "mission", "boss"]):
			var lbl := str(lm["name"])
			var text_col := Color(1.0, 0.92, 0.65) if is_dest else (Color(1.0, 0.45, 0.42) if is_danger else Color(0.94, 0.92, 0.86, 0.92))
			draw_string(font, sp + Vector2(12, 4), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.04, 0.05, 0.07, 0.88))
			draw_string(font, sp + Vector2(11, 3), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, text_col)

	# 14b. Custom Player-Placed Tactical Map Marker + Route Line
	if has_custom_marker:
		var cm_sp := world_to_screen(custom_marker_pos)
		var p_line_sp := world_to_screen(player_world_pos)
		draw_line(p_line_sp, cm_sp, Color(0.28, 0.94, 0.98, 0.85), 2.0, true)
		var m_poly := PackedVector2Array([cm_sp + Vector2(0, -11), cm_sp + Vector2(8, 0), cm_sp + Vector2(0, 11), cm_sp + Vector2(-8, 0)])
		draw_colored_polygon(m_poly, Color(0.22, 0.94, 0.98))
		draw_polyline(m_poly + PackedVector2Array([m_poly[0]]), Color(0.98, 0.86, 0.34), 2.0)
		if font != null:
			var md_m := player_world_pos.distance_to(custom_marker_pos)
			draw_string(font, cm_sp + Vector2(12, 4), "MARKER (%s)" % WorldMapData.format_distance(md_m), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.35, 0.96, 1.0))

	# 15. Player Position & Facing Chevron
	var p_scr := world_to_screen(player_world_pos)
	draw_circle(p_scr, 14.0, Color(0.24, 0.82, 0.98, 0.24))
	var fwd := Vector2(sin(player_heading), cos(player_heading))
	# Note in world XZ: yaw 0 looks along -Z (North = up on screen = (0, -1)), yaw + rotates CCW
	fwd = Vector2(-sin(player_heading), -cos(player_heading))
	var right_v := Vector2(-fwd.y, fwd.x)
	var arrow := PackedVector2Array([
		p_scr + fwd * 11.0,
		p_scr - fwd * 6.0 + right_v * 7.5,
		p_scr - fwd * 2.5,
		p_scr - fwd * 6.0 - right_v * 7.5,
	])
	draw_colored_polygon(arrow, Color(0.30, 0.92, 1.0))
	draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(0.05, 0.10, 0.14), 1.8)

	# 16. Top-Left Cartographic Compass Rose
	_draw_compass_rose(Vector2(54.0, 56.0), 28.0)

	# 17. Bottom-Left Dynamic Distance Scale Bar
	var scale_meters := 2000.0
	for cand in [50.0, 100.0, 250.0, 500.0, 1000.0, 2000.0, 4000.0]:
		var cm: float = float(cand)
		var px_w: float = cm * ppm
		if px_w >= 65.0 and px_w <= 185.0:
			scale_meters = cm
			break
	var scale_px := clampf(scale_meters * ppm, 40.0, 210.0)
	var sb_pos := Vector2(26.0, size.y - 26.0)
	draw_line(sb_pos, sb_pos + Vector2(scale_px, 0.0), Color(0.95, 0.88, 0.72), 3.0)
	draw_line(sb_pos + Vector2(0, -5), sb_pos + Vector2(0, 4), Color(0.95, 0.88, 0.72), 2.0)
	draw_line(sb_pos + Vector2(scale_px, -5), sb_pos + Vector2(scale_px, 4), Color(0.95, 0.88, 0.72), 2.0)
	if font != null:
		draw_string(font, sb_pos + Vector2(0, -9), "%s  (Zoom %.2fx)" % [WorldMapData.format_distance(scale_meters), map_zoom], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.90, 0.78))

	# 18. Bottom-Right Cartographic Legend
	if show_legend:
		_draw_legend(Vector2(size.x - 196.0, size.y - 168.0))


func _draw_landmass(poly: Array, fill_c: Color, shore_c: Color) -> void:
	var pts := PackedVector2Array()
	for p in poly:
		pts.append(world_to_screen(p))
	draw_colored_polygon(pts, fill_c)
	var loop := pts.duplicate()
	loop.append(pts[0])
	draw_polyline(loop, shore_c, 3.2, true)


func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := (float(i) / 20.0) * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _draw_skull_glyph(sp: Vector2, rad: float) -> void:
	var vermilion := Color("#C1272D")
	draw_circle(sp, rad + 3.0, Color(vermilion.r, vermilion.g, vermilion.b, 0.28))
	draw_arc(sp, rad + 2.0, 0.0, TAU, 20, vermilion, 1.8)
	# Stylized vermilion skull cranium + jaw
	draw_circle(sp + Vector2(0, -1.5), rad * 0.72, vermilion)
	draw_rect(Rect2(sp + Vector2(-rad * 0.42, 0.5), Vector2(rad * 0.84, rad * 0.52)), vermilion, true)
	draw_circle(sp + Vector2(-rad * 0.26, -1.6), rad * 0.20, Color("#0B1026"))
	draw_circle(sp + Vector2(rad * 0.26, -1.6), rad * 0.20, Color("#0B1026"))


func _draw_tier_pips(sp: Vector2, tier: int, r: float) -> void:
	var col := Color("#D4AF37") if tier >= 3 else (Color("#4EA8FF") if tier == 2 else Color("#BFB7A4"))
	var base_y := sp.y - r - 4.0
	var count := clampi(tier, 1, 3)
	var start_x := sp.x - float(count - 1) * 2.4
	for i in range(count):
		var px := start_x + float(i) * 4.8
		if tier == 3:
			var d := PackedVector2Array([Vector2(px, base_y - 2.2), Vector2(px + 2.2, base_y), Vector2(px, base_y + 2.2), Vector2(px - 2.2, base_y)])
			draw_colored_polygon(d, col)
		else:
			draw_circle(Vector2(px, base_y), 1.6, col)


func _draw_landmark_icon(sp: Vector2, kind: String, highlight: bool, tier: int = 1, is_danger: bool = false) -> void:
	if is_danger or tier >= 4:
		var sr := 9.2 if not highlight else 11.2
		_draw_skull_glyph(sp, sr)
		return
	var r := 4.4 + float(clampi(tier, 1, 3)) * 1.35 + (1.5 if highlight else 0.0)
	match kind:
		"palace":
			var d := PackedVector2Array([sp + Vector2(0, -r - 2), sp + Vector2(r + 2, 0), sp + Vector2(0, r + 2), sp + Vector2(-r - 2, 0)])
			draw_colored_polygon(d, Color(0.98, 0.78, 0.22))
			draw_polyline(PackedVector2Array([d[0], d[1], d[2], d[3], d[0]]), Color(0.18, 0.12, 0.04), 1.6)
		"temple", "ashram", "shrine", "hermitage":
			var t := PackedVector2Array([sp + Vector2(0, -r - 1), sp + Vector2(r, r), sp + Vector2(-r, r)])
			draw_colored_polygon(t, Color(0.96, 0.56, 0.20))
			draw_polyline(PackedVector2Array([t[0], t[1], t[2], t[0]]), Color(0.20, 0.10, 0.04), 1.5)
		"mission":
			draw_circle(sp, r + 1.0, Color(0.98, 0.78, 0.20))
			draw_circle(sp, maxf(1.5, r - 2.2), Color(0.16, 0.12, 0.06))
			draw_circle(sp, 2.2, Color(1.0, 0.92, 0.55))
		"mount_horse", "mount_elephant":
			draw_circle(sp, r, Color(0.22, 0.84, 0.76))
			draw_circle(sp, r, Color(0.06, 0.16, 0.18), false, 1.5)
		"boss":
			_draw_skull_glyph(sp, r + 2.0)
			return
		"fort", "gate":
			var sq := Rect2(sp - Vector2.ONE * r * 0.85, Vector2.ONE * r * 1.7)
			draw_rect(sq, Color(0.86, 0.68, 0.28), true)
			draw_rect(sq, Color(0.14, 0.10, 0.04), false, 1.4)
		_:
			draw_circle(sp, r - 0.8, Color(0.86, 0.84, 0.76))
			draw_circle(sp, r - 0.8, Color(0.15, 0.15, 0.15), false, 1.4)
	_draw_tier_pips(sp, tier, r)


func _draw_compass_rose(center: Vector2, rad: float) -> void:
	var font: Font = _DP.get_title_font()
	if font == null:
		font = ThemeDB.fallback_font
	draw_circle(center, rad, Color(_DP.INDIGO_DEEP.r, _DP.INDIGO_DEEP.g, _DP.INDIGO_DEEP.b, 0.88))
	draw_arc(center, rad, 0.0, TAU, 32, Color(_DP.GOLD.r, _DP.GOLD.g, _DP.GOLD.b, 0.90), 1.8)
	var n_tri := PackedVector2Array([center + Vector2(0, -rad + 5), center + Vector2(5, 0), center + Vector2(-5, 0)])
	draw_colored_polygon(n_tri, _DP.GOLD_BRIGHT)
	var s_tri := PackedVector2Array([center + Vector2(0, rad - 5), center + Vector2(5, 0), center + Vector2(-5, 0)])
	draw_colored_polygon(s_tri, Color(0.55, 0.58, 0.64))
	if font != null:
		draw_string(font, center + Vector2(-4, -rad - 4), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _DP.GOLD_BRIGHT)
		draw_string(font, center + Vector2(-4, rad + 12), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, _DP.PARCHMENT_MUTED)
		draw_string(font, center + Vector2(rad + 4, 4), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, _DP.PARCHMENT_MUTED)
		draw_string(font, center + Vector2(-rad - 13, 4), "W", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, _DP.PARCHMENT_MUTED)


func _draw_legend(tl: Vector2) -> void:
	draw_rect(Rect2(tl, Vector2(188.0, 154.0)), Color(_DP.INDIGO_DEEP.r, _DP.INDIGO_DEEP.g, _DP.INDIGO_DEEP.b, 0.90), true)
	draw_rect(Rect2(tl, Vector2(188.0, 154.0)), Color(_DP.GOLD.r, _DP.GOLD.g, _DP.GOLD.b, 0.78), false, 1.5)
	var font: Font = _DP.get_body_font()
	if font == null:
		font = ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, tl + Vector2(10, 18), "MAP LEGEND", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, _DP.GOLD_BRIGHT)
	var entries := [
		["palace", "Royal Palace / Citadel", 3, false],
		["mission", "Story / Mission Objective", 2, false],
		["temple", "Temple / Hermitage", 2, false],
		["mount_horse", "Horse / Elephant Mount", 2, false],
		["boss", "Tier 4 Danger / Boss POI", 4, true],
		["landmark", "Tier 1-3 Waypoint / Gate", 1, false],
	]
	for i in range(entries.size()):
		var y := tl.y + 38.0 + float(i) * 19.0
		_draw_landmark_icon(Vector2(tl.x + 18.0, y - 3.0), entries[i][0], false, int(entries[i][2]), bool(entries[i][3]))
		draw_string(font, Vector2(tl.x + 34.0, y + 1.0), entries[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, _DP.PARCHMENT)
