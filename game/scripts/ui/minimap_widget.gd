class_name MinimapWidget
extends Control

## BGMI-Inspired Top-Right Minimap & Compass HUD Widget (Rotating OR North-Up).
## Uses WorldMapData / WorldConfig unified 1:1 coordinate system so player position,
## player facing, rivers, roads, buildings, destination route, and distance stay 1:1 synced.

signal full_map_requested
signal zoom_cycled
signal orientation_toggled(is_north_up: bool)
signal shape_toggled(is_round: bool)

const ZOOM_LEVELS := [0.55, 1.05, 0.24] # pixels per 1:1 WorldConfig metre (~388m / ~200m / ~890m diameter)
const _DP := preload("res://scripts/ui/dharma_palette.gd")
const _WMC := preload("res://scripts/ui/world_map_canvas.gd")

var zoom_idx := 0
var north_up := true
var is_round_shape := true
var map_name := "OpenWorld"
var player_world_pos := Vector2(0.0, -7168.0)
var player_heading := 0.0 # radians (player camera yaw)
var active_dest_id := "sarayu_ghat"
var scene_markers: Array = [] # Array of {"world_pos": Vector2, "label": String, "color": Color, "radius": float}

var _compass_bar: Control
var _radar_mask: Control
var _map_surface: Control
var _dist_label: Label
var _region_label: Label
var _orient_btn: Button
var _shape_btn: Button


class _CompassStrip extends Control:
	var heading := 0.0
	var north_up := false
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.07, 0.10, 0.92), true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.84, 0.66, 0.28, 0.65), false, 1.0)
		var font := ThemeDB.fallback_font
		if font == null:
			return
		var cx := size.x * 0.5
		var deg_facing := wrapf(rad_to_deg(-heading), 0.0, 360.0)
		if north_up:
			draw_string(font, Vector2(8.0, 16.0), "N↑ NORTH-UP   •   Heading %d°" % int(roundf(deg_facing)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.98, 0.84, 0.34))
			return
		var px_per_deg := size.x / 150.0
		var cardinals := [[0.0, "N"], [45.0, "NE"], [90.0, "E"], [135.0, "SE"], [180.0, "S"], [225.0, "SW"], [270.0, "W"], [315.0, "NW"]]
		for c in cardinals:
			var d := wrapf(float(c[0]) - deg_facing + 180.0, 0.0, 360.0) - 180.0
			if absf(d) <= 72.0:
				var x := cx + d * px_per_deg
				var is_major := (str(c[1]).length() == 1)
				draw_line(Vector2(x, size.y - 4.0), Vector2(x, size.y - (8.0 if is_major else 5.0)), Color(0.95, 0.80, 0.30, 0.85), 1.5)
				var col := Color(0.98, 0.82, 0.28) if c[1] == "N" else Color(0.86, 0.86, 0.82)
				draw_string(font, Vector2(x - (5.0 if is_major else 8.0), 15.0), str(c[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if is_major else 10, col)
		draw_line(Vector2(cx, 1.0), Vector2(cx, 5.0), Color(0.32, 0.92, 1.0), 2.2)


class _RadarClipMask extends Control:
	var owner_widget: MinimapWidget
	func _ready() -> void:
		clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		clip_contents = true
	func _draw() -> void:
		if owner_widget != null and owner_widget.is_round_shape:
			var r := minf(size.x, size.y) * 0.49
			draw_circle(size * 0.5, r, Color.WHITE)
		else:
			draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE, true)


class _RotatingRadar extends Control:
	var owner_widget: MinimapWidget
	var _atlas_tex: Texture2D = null
	var _relief_tex: ImageTexture = null
	func _ready() -> void:
		clip_contents = true
		if ResourceLoader.exists("res://assets/ui/bharatavarsha_atlas_2k.png"):
			_atlas_tex = load("res://assets/ui/bharatavarsha_atlas_2k.png") as Texture2D
		_relief_tex = _WMC.build_relief_texture()

	func _to_radar(wpos: Vector2) -> Vector2:
		var ppm: float = MinimapWidget.ZOOM_LEVELS[owner_widget.zoom_idx]
		var rel: Vector2 = (wpos - owner_widget.player_world_pos) * ppm
		if owner_widget.north_up:
			return size * 0.5 + rel
		var h: float = -owner_widget.player_heading
		var c := cos(h)
		var s := sin(h)
		return size * 0.5 + Vector2(rel.x * c - rel.y * s, rel.x * s + rel.y * c)

	func _draw() -> void:
		if owner_widget == null or size.x < 10.0:
			return
		var reg := WorldMapData.get_region_at_world(owner_widget.player_world_pos)
		var is_sea := str(reg.get("id", "")) == "ram_setu"
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.16, 0.25) if is_sea else _DP.INDIGO_DEEP, true)
		var ppm: float = MinimapWidget.ZOOM_LEVELS[owner_widget.zoom_idx]
		var rot := 0.0 if owner_widget.north_up else -owner_widget.player_heading
		if _relief_tex == null:
			_relief_tex = _WMC.build_relief_texture()
		if _relief_tex != null:
			draw_set_transform(size * 0.5, rot, Vector2.ONE)
			var rel_tl := (WorldMapData.WORLD_RECT.position - owner_widget.player_world_pos) * ppm
			draw_texture_rect(_relief_tex, Rect2(rel_tl, WorldMapData.WORLD_RECT.size * ppm), false)
			if _atlas_tex != null:
				draw_texture_rect(_atlas_tex, Rect2(rel_tl, WorldMapData.WORLD_RECT.size * ppm), false, Color(1.0, 1.0, 1.0, 0.22))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif _atlas_tex != null:
			draw_set_transform(size * 0.5, rot, Vector2.ONE)
			var atl_tl := (WorldMapData.WORLD_RECT.position - owner_widget.player_world_pos) * ppm
			draw_texture_rect(_atlas_tex, Rect2(atl_tl, WorldMapData.WORLD_RECT.size * ppm), false, Color(0.84, 0.86, 0.88, 0.90))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			_draw_poly(WorldMapData.MAINLAND_POLY, Color(0.22, 0.26, 0.20, 0.92), Color(0.68, 0.58, 0.38))
			_draw_poly(WorldMapData.LANKA_POLY, Color(0.26, 0.21, 0.18, 0.92), Color(0.76, 0.56, 0.32))

		# Rivers
		for rv in WorldMapData.RIVERS:
			var rpts := PackedVector2Array()
			for wp in rv["points"]:
				rpts.append(_to_radar(wp))
			draw_polyline(rpts, Color(0.26, 0.66, 0.82, 0.85), maxf(3.0, 26.0 * ppm), true)

		# Roads
		for edge in WorldMapData.ROAD_EDGES:
			var a := _to_radar(WorldMapData.ROAD_NODES[edge[0]])
			var b := _to_radar(WorldMapData.ROAD_NODES[edge[1]])
			draw_line(a, b, Color(0.62, 0.50, 0.28, 0.92), 2.8)

		# Ram Setu Bridge
		var rs_a := _to_radar(Vector2(0.0, 3060.0))
		var rs_b := _to_radar(Vector2(0.0, 4140.0))
		draw_line(rs_a, rs_b, Color(0.86, 0.74, 0.44), maxf(4.0, 14.0 * ppm))

		# Nearby scene structures / NPCs / Hostile Threats / Map Events passed from live 3D world
		for sm in owner_widget.scene_markers:
			var p := _to_radar(sm.get("world_pos", Vector2.ZERO))
			var skind := str(sm.get("kind", ""))
			if skind == "fire_rain":
				var rr_px := maxf(8.0, float(sm.get("radius_m", 42.0)) * ppm)
				var warn := bool(sm.get("warning", false))
				draw_circle(p, rr_px, Color(_DP.VERMILION.r, _DP.VERMILION.g, _DP.VERMILION.b, 0.18 if warn else 0.30))
				draw_arc(p, rr_px, 0.0, TAU, 32, _DP.SAFFRON if warn else _DP.VERMILION, 1.8)
			elif skind == "supply_drop":
				if Rect2(Vector2(-12, -12), size + Vector2(24, 24)).has_point(p):
					draw_rect(Rect2(p - Vector2(4.5, 4.5), Vector2(9.0, 9.0)), _DP.RIVER_TEAL, true)
					draw_rect(Rect2(p - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), _DP.GOLD_BRIGHT, false, 1.4)
			elif Rect2(Vector2(-12, -12), size + Vector2(24, 24)).has_point(p):
				if skind == "threat":
					var dpoly := PackedVector2Array([p + Vector2(0, -4.5), p + Vector2(4.5, 0), p + Vector2(0, 4.5), p + Vector2(-4.5, 0)])
					draw_colored_polygon(dpoly, _DP.VERMILION)
				else:
					draw_circle(p, float(sm.get("radius", 3.5)), sm.get("color", Color(0.74, 0.72, 0.64)))

		# Destination Route Guideline
		var dest_id := owner_widget.active_dest_id
		if dest_id != "":
			var dlm := WorldMapData.get_landmark(dest_id)
			if not dlm.is_empty():
				var route := WorldMapData.compute_route(owner_widget.player_world_pos, dlm["world_pos"])
				var r_scr := PackedVector2Array()
				for wp in route:
					r_scr.append(_to_radar(wp))
				if r_scr.size() >= 2:
					draw_polyline(r_scr, Color(0.98, 0.82, 0.28, 0.92), 2.5, true)

		# POIs & Landmarks + Edge-Clamped Directional Beacon
		var half := size * 0.5
		var pad := 11.0
		for lm in WorldMapData.get_all_pois():
			var lid := str(lm["id"])
			var sp := _to_radar(lm["world_pos"])
			var is_dest := lid == dest_id
			var tier := int(lm.get("tier", 1))
			var is_danger := bool(lm.get("danger_poi", tier >= 4))
			if is_dest:
				var clamped := Vector2(clampf(sp.x, pad, size.x - pad), clampf(sp.y, pad, size.y - pad))
				var on_edge := sp.distance_to(clamped) > 2.0
				draw_circle(clamped, 7.0, Color(0.98, 0.78, 0.22, 0.32))
				draw_circle(clamped, 4.2, Color(1.0, 0.86, 0.24))
				if on_edge:
					var dir := (sp - half).normalized()
					var perp := Vector2(-dir.y, dir.x)
					var tri := PackedVector2Array([clamped + dir * 7.0, clamped - dir * 3.0 + perp * 4.5, clamped - dir * 3.0 - perp * 4.5])
					draw_colored_polygon(tri, Color(1.0, 0.88, 0.30))
			elif Rect2(Vector2.ZERO, size).has_point(sp):
				if is_danger:
					var verm := Color("#C1272D")
					draw_circle(sp, 6.2, Color(verm.r, verm.g, verm.b, 0.30))
					draw_circle(sp + Vector2(0, -1), 4.0, verm)
					draw_rect(Rect2(sp + Vector2(-2.2, 0.2), Vector2(4.4, 2.5)), verm, true)
					draw_circle(sp + Vector2(-1.4, -1.2), 1.0, Color("#0B1026"))
					draw_circle(sp + Vector2(1.4, -1.2), 1.0, Color("#0B1026"))
				else:
					var kind := str(lm.get("legacy_type", lm.get("type", "landmark")))
					var rad := 2.8 + float(tier) * 0.9
					var col := Color(0.24, 0.86, 0.78) if "mount" in kind else (Color(0.95, 0.58, 0.22) if kind in ["temple", "ashram", "shrine", "hermitage"] else Color(0.90, 0.84, 0.64))
					draw_circle(sp, rad, col)

		draw_arc(half, size.x * 0.42, 0.0, TAU, 36, Color(0.84, 0.70, 0.32, 0.22), 1.0)

		# Player View Cone + Arrow (rotates in North-Up mode; fixed UP in Rotating mode)
		var fwd := Vector2(-sin(owner_widget.player_heading), -cos(owner_widget.player_heading)) if owner_widget.north_up else Vector2(0.0, -1.0)
		var right_v := Vector2(-fwd.y, fwd.x)
		var cone := PackedVector2Array([half, half + fwd * 44.0 - right_v * 24.0, half + fwd * 44.0 + right_v * 24.0])
		draw_colored_polygon(cone, Color(0.32, 0.90, 1.0, 0.14))
		var arrow := PackedVector2Array([
			half + fwd * 8.5,
			half - fwd * 6.0 + right_v * 6.5,
			half - fwd * 2.5,
			half - fwd * 6.0 - right_v * 6.5,
		])
		draw_colored_polygon(arrow, Color(0.32, 0.94, 1.0))
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(0.05, 0.12, 0.16), 1.4)
		if owner_widget.is_round_shape:
			var rr := minf(size.x, size.y) * 0.49 - 1.2
			draw_arc(size * 0.5, rr, 0.0, TAU, 48, Color(_DP.GOLD.r, _DP.GOLD.g, _DP.GOLD.b, 0.95), 2.2)
		else:
			draw_rect(Rect2(Vector2.ZERO, size), Color(_DP.GOLD.r, _DP.GOLD.g, _DP.GOLD.b, 0.92), false, 2.0)

	func _draw_poly(poly: Array, fill_c: Color, edge_c: Color) -> void:
		var pts := PackedVector2Array()
		for p in poly:
			pts.append(_to_radar(p))
		draw_colored_polygon(pts, fill_c)
		var lp := pts.duplicate()
		lp.append(pts[0])
		draw_polyline(lp, edge_c, 1.5)


func _ready() -> void:
	custom_minimum_size = Vector2(266, 294)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.get("profile") is Dictionary:
		north_up = bool(gnode.profile.get("minimap_north_up", false))
		is_round_shape = bool(gnode.profile.get("minimap_round_shape", true))

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 4)
	add_child(vbox)

	_compass_bar = _CompassStrip.new()
	_compass_bar.custom_minimum_size = Vector2(266, 24)
	vbox.add_child(_compass_bar)

	_radar_mask = _RadarClipMask.new()
	_radar_mask.owner_widget = self
	_radar_mask.custom_minimum_size = Vector2(266, 178)
	vbox.add_child(_radar_mask)

	_map_surface = _RotatingRadar.new()
	_map_surface.owner_widget = self
	_map_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_radar_mask.add_child(_map_surface)

	var foot := PanelContainer.new()
	UiTheme.style_panel(foot, Color(0.06, 0.07, 0.10, 0.90), UiTheme.GOLD_BORDER, 4)
	vbox.add_child(foot)

	var fl := VBoxContainer.new()
	fl.add_theme_constant_override("separation", 3)
	foot.add_child(fl)

	_region_label = Label.new()
	_region_label.text = "AYODHYA"
	_region_label.clip_text = true
	_region_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_region_label.add_theme_font_size_override("font_size", 11)
	_region_label.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	fl.add_child(_region_label)

	_dist_label = Label.new()
	_dist_label.text = "No Destination"
	_dist_label.clip_text = true
	_dist_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_dist_label.add_theme_font_size_override("font_size", 11)
	_dist_label.add_theme_color_override("font_color", Color(0.86, 0.90, 0.94))
	fl.add_child(_dist_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	fl.add_child(btn_row)

	var map_btn := Button.new()
	map_btn.text = "[M] Map"
	map_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_btn.custom_minimum_size = Vector2(64, 24)
	map_btn.add_theme_font_size_override("font_size", 10)
	UiTheme.style_button(map_btn)
	map_btn.pressed.connect(func(): full_map_requested.emit())
	btn_row.add_child(map_btn)

	var z_btn := Button.new()
	z_btn.text = "[N] Zoom"
	z_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	z_btn.custom_minimum_size = Vector2(72, 24)
	z_btn.add_theme_font_size_override("font_size", 10)
	UiTheme.style_button(z_btn)
	z_btn.pressed.connect(func():
		cycle_zoom()
		zoom_cycled.emit()
	)
	btn_row.add_child(z_btn)

	_shape_btn = Button.new()
	_shape_btn.text = "O" if is_round_shape else "[]"
	_shape_btn.tooltip_text = "Toggle Round / Square Minimap [K]"
	_shape_btn.custom_minimum_size = Vector2(34, 24)
	_shape_btn.add_theme_font_size_override("font_size", 10)
	UiTheme.style_button(_shape_btn)
	_shape_btn.pressed.connect(toggle_shape)
	btn_row.add_child(_shape_btn)


func toggle_north_up() -> void:
	# Blueprint rule: Minimap is permanently FIXED North-Up (world never rotates; only Rama arrow rotates).
	north_up = true
	orientation_toggled.emit(true)
	if _compass_bar != null:
		(_compass_bar as _CompassStrip).north_up = true
		_compass_bar.queue_redraw()
	if _map_surface != null:
		_map_surface.queue_redraw()


func toggle_shape() -> void:
	is_round_shape = not is_round_shape
	if _shape_btn != null:
		_shape_btn.text = "O" if is_round_shape else "[]"
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.get("profile") is Dictionary:
		gnode.profile["minimap_round_shape"] = is_round_shape
		SaveManager.save_profile(gnode.profile)
	shape_toggled.emit(is_round_shape)
	if _radar_mask != null:
		_radar_mask.queue_redraw()
	if _map_surface != null:
		_map_surface.queue_redraw()


func cycle_zoom() -> void:
	zoom_idx = (zoom_idx + 1) % ZOOM_LEVELS.size()
	if _map_surface != null:
		_map_surface.queue_redraw()


func update_navigation(scene_name: String, world_pos: Vector2, heading_rad: float, dest_id: String, markers: Array) -> void:
	map_name = scene_name
	player_world_pos = world_pos
	player_heading = heading_rad
	active_dest_id = dest_id
	scene_markers = markers
	if _compass_bar != null:
		(_compass_bar as _CompassStrip).heading = heading_rad
		(_compass_bar as _CompassStrip).north_up = north_up
		_compass_bar.queue_redraw()
	if _map_surface != null:
		_map_surface.queue_redraw()
	if _region_label != null:
		var reg := WorldMapData.get_region_at_world(world_pos)
		_region_label.text = "%s (%d, %d)" % [str(reg.get("name", scene_name)), int(roundf(world_pos.x)), int(roundf(world_pos.y))]
	if _dist_label != null:
		if dest_id != "":
			var dlm := WorldMapData.get_landmark(dest_id)
			if not dlm.is_empty():
				var dm := WorldMapData.distance_meters(world_pos, dlm["world_pos"])
				_dist_label.text = "-> %s (%s)" % [str(dlm["name"]), WorldMapData.format_distance(dm)]
				return
		_dist_label.text = "No Active Destination"
