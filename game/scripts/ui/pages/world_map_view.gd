class_name WorldMapView
extends Control

## Shared Full-Screen Interactive World Map Page / Overlay.
## Used identically by Menu PageNavigator (WORLD_MAP) and In-Game [M] Map Toggle.

signal destination_changed(lm_id: String)
signal close_requested
signal travel_to_region_requested(map_scene: String, lm_id: String)

var canvas: WorldMapCanvas
var _allow_fast_travel := false
var _is_overlay := false

var _detail_title: Label
var _detail_type: Label
var _detail_region: Label
var _detail_desc: RichTextLabel
var _dist_label: Label
var _set_dest_btn: Button
var _clear_dest_btn: Button
var _fast_travel_btn: Button
var _fog_btn: Button
var _landmark_list: VBoxContainer
var _selected_lm_id := ""
const _DP := preload("res://scripts/ui/dharma_palette.gd")

var _current_scene_name := ""
var _filter_btns: Dictionary = {}
var _grid_coord_lbl: Label


static func format_travel_eta(dist_m: float) -> String:
	var foot_s := int(roundf(dist_m / 8.0))
	var horse_s := int(roundf(dist_m / 16.0))
	return "Foot %s | Horse %s" % [_fmt_sec(foot_s), _fmt_sec(horse_s)]


static func _fmt_sec(sec: int) -> String:
	if sec < 60:
		return "%ds" % sec
	var m := sec / 60
	var s := sec % 60
	return "%dm %02ds" % [m, s]


func setup(is_overlay: bool = false, allow_fast_travel: bool = false, current_scene_name: String = "") -> void:
	_is_overlay = is_overlay
	_allow_fast_travel = allow_fast_travel
	_current_scene_name = current_scene_name


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var root_bg := ColorRect.new()
	root_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_bg.color = Color(0.04, 0.05, 0.08, 0.96 if _is_overlay else 1.0)
	add_child(root_bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var top_pad := 66 if not _is_overlay else 18
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", top_pad)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 16)
	margin.add_child(hbox)

	# LEFT/CENTER: Interactive Cartographic World Map Canvas + Floating Controls
	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiTheme.style_panel(map_frame, Color(0.05, 0.11, 0.18, 1.0), UiTheme.GOLD_BORDER, 4)
	hbox.add_child(map_frame)

	var map_overlay_holder := Control.new()
	map_overlay_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_overlay_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_overlay_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_frame.add_child(map_overlay_holder)

	canvas = WorldMapCanvas.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.landmark_selected.connect(_on_landmark_selected)
	canvas.region_selected.connect(_on_region_selected)
	canvas.custom_marker_changed.connect(_on_custom_marker_changed)
	map_overlay_holder.add_child(canvas)

	# Top-Right Map Toolbar inside canvas
	var toolbar := HBoxContainer.new()
	toolbar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toolbar.offset_left = -500
	toolbar.offset_right = -14
	toolbar.offset_top = 12
	toolbar.offset_bottom = 48
	toolbar.add_theme_constant_override("separation", 6)
	map_overlay_holder.add_child(toolbar)

	for spec in [
		["+ Zoom", func(): canvas.zoom_in()],
		["- Zoom", func(): canvas.zoom_out()],
		["Center Hero", func(): canvas.focus_on_world(canvas.player_world_pos, 4.5)],
		["Full World", func(): canvas.reset_view()],
	]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(90, 32)
		UiTheme.style_button(b)
		b.pressed.connect(spec[1])
		toolbar.add_child(b)

	_fog_btn = Button.new()
	_fog_btn.text = "Fog: ON"
	_fog_btn.custom_minimum_size = Vector2(78, 32)
	UiTheme.style_button(_fog_btn)
	_fog_btn.pressed.connect(func():
		canvas.show_fog = not canvas.show_fog
		_fog_btn.text = "Fog: ON" if canvas.show_fog else "Fog: OFF"
		canvas.queue_redraw()
	)
	toolbar.add_child(_fog_btn)

	# BGMI-style POI & Layer Filter Bar (bottom-left of map canvas)
	var filter_row := HBoxContainer.new()
	filter_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	filter_row.offset_left = 12
	filter_row.offset_top = -46
	filter_row.offset_right = 680
	filter_row.offset_bottom = -12
	filter_row.add_theme_constant_override("separation", 6)
	map_overlay_holder.add_child(filter_row)
	var filter_specs := [
		["danger", "Danger"],
		["forts", "Forts"],
		["villages", "Towns"],
		["shrines", "Shrines"],
		["mounts", "Mounts"],
		["routes", "Route"],
		["grid", "A1-H8"],
	]
	for fs in filter_specs:
		var fkey := str(fs[0])
		var flbl := str(fs[1])
		var fb := Button.new()
		fb.text = "%s: ON" % flbl
		fb.custom_minimum_size = Vector2(76, 30)
		fb.add_theme_font_size_override("font_size", 11)
		UiTheme.style_button(fb, true)
		fb.pressed.connect(func():
			var next_v := not bool(canvas.filters.get(fkey, true))
			canvas.set_filter(fkey, next_v)
			fb.text = "%s: %s" % [flbl, "ON" if next_v else "OFF"]
			UiTheme.style_button(fb, next_v)
		)
		filter_row.add_child(fb)
		_filter_btns[fkey] = fb

	# RIGHT SIDEBAR: Inspector, Destination Control, Directory
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(360, 0)
	UiTheme.style_panel(side, _DP.INDIGO_PANEL, _DP.GOLD, 4)
	hbox.add_child(side)

	var sm := MarginContainer.new()
	sm.add_theme_constant_override("margin_left", 16)
	sm.add_theme_constant_override("margin_right", 16)
	sm.add_theme_constant_override("margin_top", 14)
	sm.add_theme_constant_override("margin_bottom", 14)
	side.add_child(sm)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	sm.add_child(sv)

	var hdr_row := HBoxContainer.new()
	sv.add_child(hdr_row)
	var hdr := Label.new()
	hdr.text = "BHARATAVARSHA ATLAS"
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_theme_font_size_override("font_size", 18)
	hdr.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	hdr_row.add_child(hdr)

	if _is_overlay:
		var cls := Button.new()
		cls.text = "Close [M]"
		UiTheme.style_button(cls)
		cls.pressed.connect(func(): close_requested.emit())
		hdr_row.add_child(cls)

	var hint := Label.new()
	hint.text = "Drag to pan • Scroll or +/- to zoom • Click pin to set destination"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	sv.add_child(hint)

	# Inspector Card
	var card := PanelContainer.new()
	UiTheme.style_panel(card, Color(0.11, 0.13, 0.18, 0.92), UiTheme.GOLD_BORDER, 4)
	sv.add_child(card)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 12)
	cm.add_theme_constant_override("margin_right", 12)
	cm.add_theme_constant_override("margin_top", 10)
	cm.add_theme_constant_override("margin_bottom", 10)
	card.add_child(cm)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	cm.add_child(cv)

	_detail_title = Label.new()
	_detail_title.text = "Select a Region or Landmark"
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_title.add_theme_font_size_override("font_size", 16)
	_detail_title.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	cv.add_child(_detail_title)

	_detail_type = Label.new()
	_detail_type.text = "UNIFIED OPEN-WORLD MAP"
	_detail_type.add_theme_font_size_override("font_size", 11)
	_detail_type.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
	cv.add_child(_detail_type)

	_detail_region = Label.new()
	_detail_region.text = "Region: Ayodhya [D2]"
	_detail_region.add_theme_font_size_override("font_size", 12)
	_detail_region.add_theme_color_override("font_color", _DP.RIVER_TEAL)
	cv.add_child(_detail_region)

	_dist_label = Label.new()
	_dist_label.text = "Distance: --"
	_dist_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dist_label.add_theme_font_size_override("font_size", 12)
	_dist_label.add_theme_color_override("font_color", _DP.GOLD_BRIGHT)
	cv.add_child(_dist_label)

	_detail_desc = RichTextLabel.new()
	_detail_desc.fit_content = true
	_detail_desc.custom_minimum_size = Vector2(0, 62)
	_detail_desc.add_theme_font_size_override("normal_font_size", 12)
	_detail_desc.add_theme_color_override("default_color", Color(0.84, 0.86, 0.90))
	cv.add_child(_detail_desc)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	cv.add_child(act_row)

	_set_dest_btn = Button.new()
	_set_dest_btn.text = "Set Destination"
	_set_dest_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_set_dest_btn, true)
	_set_dest_btn.pressed.connect(_on_set_destination)
	act_row.add_child(_set_dest_btn)

	_clear_dest_btn = Button.new()
	_clear_dest_btn.text = "Clear Route"
	UiTheme.style_button(_clear_dest_btn)
	_clear_dest_btn.pressed.connect(_on_clear_destination)
	act_row.add_child(_clear_dest_btn)

	_fast_travel_btn = Button.new()
	_fast_travel_btn.text = "Enter Region / Fast Travel"
	UiTheme.style_button(_fast_travel_btn)
	_fast_travel_btn.visible = false
	_fast_travel_btn.pressed.connect(_on_fast_travel)
	cv.add_child(_fast_travel_btn)

	var list_hdr := Label.new()
	list_hdr.text = "LOCATIONS & MISSION SITES"
	list_hdr.add_theme_font_size_override("font_size", 12)
	list_hdr.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
	sv.add_child(list_hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(sc)

	_landmark_list = VBoxContainer.new()
	_landmark_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_landmark_list.add_theme_constant_override("separation", 5)
	sc.add_child(_landmark_list)

	_populate_directory()
	sync_from_profile()


func _on_custom_marker_changed(active: bool, wpos: Vector2) -> void:
	if not active:
		return
	_detail_title.text = "Custom Map Marker"
	_detail_type.text = "TACTICAL WAYPOINT [%s]" % WorldMapCanvas.get_grid_cell_label(wpos)
	var dist_m := WorldMapData.distance_meters(canvas.player_world_pos, wpos)
	_dist_label.text = "[%s] Marker %s (%s)" % [WorldMapCanvas.get_grid_cell_label(wpos), WorldMapData.format_distance(dist_m), format_travel_eta(dist_m)]
	_detail_desc.text = "Custom tactical marker placed at (%.0f, %.0f). Click the pin again, right-click, or press Clear Route to remove." % [wpos.x, wpos.y]


func sync_from_profile() -> void:
	var gnode := get_node_or_null("/root/Game")
	var prof: Dictionary = gnode.get("profile") if (gnode != null and gnode.get("profile") is Dictionary) else SaveManager.load_profile()
	var dest_id := str(prof.get("active_destination", "sarayu_ghat"))
	canvas.set_explored_regions(prof.get("explored_regions", ["ayodhya"]))
	canvas.set_discovered_cells(prof.get("discovered_cells", []))
	canvas.set_destination(dest_id)
	if dest_id != "":
		var lm := WorldMapData.get_landmark(dest_id)
		if not lm.is_empty():
			_on_landmark_selected(lm)
			return
	_on_landmark_selected(WorldMapData.LANDMARKS[0])


func sync_live_state(world_pos: Vector2, heading_rad: float, extra_markers: Array) -> void:
	canvas.set_player_state(world_pos, heading_rad)
	canvas.set_extra_markers(extra_markers)
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.get("profile") is Dictionary:
		canvas.discovered_cells = (gnode.profile.get("discovered_cells", []) as Array).duplicate()
	if _selected_lm_id != "":
		var lm := WorldMapData.get_landmark(_selected_lm_id)
		if not lm.is_empty():
			var d := WorldMapData.distance_meters(world_pos, lm["world_pos"])
			var grid_c := WorldMapCanvas.get_grid_cell_label(lm["world_pos"])
			var route_d := canvas.get_route_distance_meters() if _selected_lm_id == canvas.active_dest_id else d
			_dist_label.text = "[%s] Route %s (%s)" % [grid_c, WorldMapData.format_distance(route_d), format_travel_eta(route_d)]


func _populate_directory() -> void:
	for c in _landmark_list.get_children():
		_landmark_list.remove_child(c)
		c.queue_free()
	for lm in WorldMapData.get_all_pois():
		var rid := str(lm.get("region_id", lm.get("region", "")))
		var is_danger := bool(lm.get("danger_poi", false))
		var tier := int(lm.get("tier", 1))
		if not (lm in WorldMapData.LANDMARKS) and (not is_danger) and tier < 3:
			continue
		var reg := WorldMapData.get_region(rid)
		var b := Button.new()
		var grid_tag := WorldMapCanvas.get_grid_cell_label(lm["world_pos"])
		var danger_tag := " [T4 DANGER]" if is_danger else ""
		b.text = "[%s] %s%s  •  %s" % [grid_tag, str(lm["name"]), danger_tag, str(reg.get("name", ""))]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 11)
		UiTheme.style_button(b)
		if is_danger:
			b.add_theme_color_override("font_color", Color(1.0, 0.56, 0.52))
		var captured: Dictionary = lm
		b.pressed.connect(func():
			canvas.focus_on_world(captured["world_pos"], maxf(canvas.map_zoom, 1.55))
			_on_landmark_selected(captured)
		)
		_landmark_list.add_child(b)


func _on_landmark_selected(lm: Dictionary) -> void:
	_selected_lm_id = str(lm.get("id", ""))
	canvas.selected_landmark_id = _selected_lm_id
	canvas.selected_region_id = str(lm.get("region_id", lm.get("region", "")))
	canvas.queue_redraw()
	var reg := WorldMapData.get_region(canvas.selected_region_id)
	var grid_c := WorldMapCanvas.get_grid_cell_label(lm.get("world_pos", Vector2.ZERO))
	var tier := int(lm.get("tier", 1))
	var is_danger := bool(lm.get("danger_poi", tier >= 4))
	_detail_title.text = str(lm.get("name", ""))
	_detail_type.text = "%s • TIER %d%s • GRID [%s]" % [str(lm.get("type", "landmark")).to_upper().replace("_", " "), tier, " (DANGER POI)" if is_danger else "", grid_c]
	_detail_region.text = "Region: %s" % str(reg.get("name", ""))
	_detail_desc.text = str(lm.get("description", ""))
	var d := WorldMapData.distance_meters(canvas.player_world_pos, lm.get("world_pos", Vector2.ZERO))
	var route_d := canvas.get_route_distance_meters() if _selected_lm_id == canvas.active_dest_id else d
	_dist_label.text = "Route: %s  (%s)" % [WorldMapData.format_distance(route_d), format_travel_eta(route_d)]

	var gnode := get_node_or_null("/root/Game")
	var prof: Dictionary = gnode.get("profile") if (gnode != null and gnode.get("profile") is Dictionary) else {}
	var unlocked_ft: Array = prof.get("unlocked_fast_travel", ["ayodhya_palace"])
	var can_ft := _allow_fast_travel and (str(lm.get("map_scene", "")) != "")
	_fast_travel_btn.visible = can_ft
	if can_ft:
		var is_ft_unlocked := (_selected_lm_id in unlocked_ft) or not _is_overlay
		_fast_travel_btn.text = "Travel to %s" % str(lm.get("map_scene", "")) if is_ft_unlocked else "Fast Travel Locked"
		_fast_travel_btn.disabled = not is_ft_unlocked


func _on_region_selected(reg: Dictionary) -> void:
	_selected_lm_id = ""
	var gnode := get_node_or_null("/root/Game")
	var prof: Dictionary = gnode.get("profile") if (gnode != null and gnode.get("profile") is Dictionary) else {}
	var explored: Array = prof.get("explored_regions", ["ayodhya"])
	var is_exp := str(reg.get("id", "")) in explored
	_detail_title.text = str(reg.get("name", ""))
	_detail_type.text = "EXPLORED REGION" if is_exp else "UNDISCOVERED REGION"
	_detail_region.text = str(reg.get("subtitle", ""))
	_detail_desc.text = str(reg.get("description", ""))
	var d := WorldMapData.distance_meters(canvas.player_world_pos, reg.get("center", Vector2.ZERO))
	_dist_label.text = "Center distance: %s" % WorldMapData.format_distance(d)
	_fast_travel_btn.visible = false


func _on_set_destination() -> void:
	if _selected_lm_id == "":
		return
	canvas.set_destination(_selected_lm_id)
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.get("profile") is Dictionary:
		gnode.profile["active_destination"] = _selected_lm_id
		SaveManager.save_profile(gnode.profile)
	destination_changed.emit(_selected_lm_id)


func _on_clear_destination() -> void:
	canvas.set_destination("")
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.get("profile") is Dictionary:
		gnode.profile["active_destination"] = ""
		SaveManager.save_profile(gnode.profile)
	destination_changed.emit("")


func _on_fast_travel() -> void:
	if _selected_lm_id == "":
		return
	var lm := WorldMapData.get_landmark(_selected_lm_id)
	if lm.is_empty():
		return
	var sc := str(lm.get("map_scene", ""))
	if sc != "":
		travel_to_region_requested.emit(sc, _selected_lm_id)
