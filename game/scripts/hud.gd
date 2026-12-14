class_name Hud extends CanvasLayer

const _DP := preload("res://scripts/ui/dharma_palette.gd")

const _WC := preload("res://scripts/systems/world_config.gd")

signal pause_requested
signal reload_requested()

var hud_theme: Theme
var _top_compass: _TopCompassBar
var info: Label
var objective_label: Label
var _obj_title: Label
var _obj_step_badge: Label
var _obj_bearing_lbl: Label
var _obj_progress: ProgressBar
var _route_hint_lbl: Label
var _next_steps_box: VBoxContainer
var _tracker_btn: Button
var _hint_bar: PanelContainer
var _hint_label: Label
var _info_card: PanelContainer
var _obj_card: PanelContainer
var _vitals_card: PanelContainer
var _hunger_bar: ProgressBar
var _hunger_label: Label
var _heal_count_lbl: Label
var _food_count_lbl: Label
var _heal_chan_bar: ProgressBar
var _heal_chan_lbl: Label
var _ammo_card: PanelContainer
var _bow_name_lbl: Label
var _arrow_badge_lbl: Label
var _ammo_count_lbl: Label
var _ammo_hint_lbl: Label
var _action_card: PanelContainer
var _action_lbl: Label


class _TopCompassBar extends Control:
	var player_lp := Vector3.ZERO
	var player_yaw := 0.0
	var has_target := false
	var target_pos := Vector3.ZERO
	var target_label := ""
	var has_manual_dest := false
	var manual_dest_pos := Vector3.ZERO

	func apply_snapshot(snap: Dictionary) -> void:
		player_lp = snap.get("player_lp", Vector3.ZERO)
		player_yaw = float(snap.get("player_yaw", 0.0))
		has_target = bool(snap.get("has_target", false))
		target_pos = snap.get("target_pos", Vector3.ZERO)
		target_label = str(snap.get("target_name", "Objective"))
		has_manual_dest = bool(snap.get("has_manual_dest", false))
		manual_dest_pos = snap.get("manual_dest_pos", Vector3.ZERO)
		queue_redraw()

	func _ang_deg_to(wp2: Vector2) -> float:
		var p2 := Vector2(player_lp.x, player_lp.z)
		if p2.distance_to(wp2) < 1.0:
			return 0.0
		var fwd := Vector2(-sin(player_yaw), -cos(player_yaw))
		var dir2 := (wp2 - p2).normalized()
		return rad_to_deg(atan2(fwd.x * dir2.y - fwd.y * dir2.x, fwd.dot(dir2)))

	func _draw() -> void:
		if size.x < 40.0:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.062, 0.09, 0.88), true)
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.GOLD_BORDER, false, 1.0)
		var font := ThemeDB.fallback_font
		var cx := size.x * 0.5
		var half_w := cx - 18.0
		var max_fov := 75.0
		var px_per_deg := half_w / max_fov
		var deg_facing := wrapf(rad_to_deg(-player_yaw), 0.0, 360.0)

		# Degree scale & cardinal ticks
		for d15 in range(0, 360, 15):
			var rel := wrapf(float(d15) - deg_facing + 180.0, 0.0, 360.0) - 180.0
			if absf(rel) <= max_fov:
				var tx := cx + rel * px_per_deg
				var is_card := (d15 % 45 == 0)
				draw_line(Vector2(tx, 2.0), Vector2(tx, 9.0 if is_card else 6.0), Color(0.75, 0.64, 0.36, 0.72 if is_card else 0.35), 1.2)

		if font != null:
			var cardinals := [[0.0, "N"], [45.0, "NE"], [90.0, "E"], [135.0, "SE"], [180.0, "S"], [225.0, "SW"], [270.0, "W"], [315.0, "NW"]]
			for c in cardinals:
				var d := wrapf(float(c[0]) - deg_facing + 180.0, 0.0, 360.0) - 180.0
				if absf(d) <= max_fov - 4.0:
					var x := cx + d * px_per_deg
					var maj := str(c[1]).length() == 1
					var col := Color(0.98, 0.84, 0.28) if c[1] == "N" else Color(0.86, 0.86, 0.82)
					draw_string(font, Vector2(x - (4.5 if maj else 8.0), 21.0), str(c[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if maj else 10, col)

		# Nearby relevant landmarks (<= 2,200 m) with type icons
		var p2 := Vector2(player_lp.x, player_lp.z)
		for lm in _WC.LANDMARKS:
			var wp: Vector2 = lm["world_pos"]
			var dist_lm := p2.distance_to(wp)
			if dist_lm <= 2200.0 and dist_lm > 14.0:
				var ang := _ang_deg_to(wp)
				if absf(ang) <= max_fov - 4.0:
					var lx := cx + ang * px_per_deg
					var lt := str(lm.get("type", "landmark"))
					var lcol := Color(0.36, 0.88, 0.94, 0.85) if lt.begins_with("mount") else (Color(0.96, 0.76, 0.32, 0.88) if lt in ["palace", "temple", "ashram"] else Color(0.74, 0.80, 0.86, 0.75))
					draw_circle(Vector2(lx, 26.0), 3.0, lcol)

		# Manual Map Destination Marker (cyan diamond)
		if has_manual_dest:
			var mang := _ang_deg_to(Vector2(manual_dest_pos.x, manual_dest_pos.z))
			var clamped_m := clampf(mang, -max_fov + 3.0, max_fov - 3.0)
			var mx := cx + clamped_m * px_per_deg
			var d_pts := PackedVector2Array([Vector2(mx, 10), Vector2(mx + 5, 16), Vector2(mx, 22), Vector2(mx - 5, 16)])
			draw_colored_polygon(d_pts, Color(0.30, 0.92, 0.98, 0.95))

		# Active Mission Objective Icon (bright gold star diamond + edge chevrons if behind)
		if has_target:
			var oang := _ang_deg_to(Vector2(target_pos.x, target_pos.z))
			var clamped_o := clampf(oang, -max_fov + 4.0, max_fov - 4.0)
			var ox := cx + clamped_o * px_per_deg
			var o_pts := PackedVector2Array([Vector2(ox, 8), Vector2(ox + 6, 16), Vector2(ox, 24), Vector2(ox - 6, 16)])
			draw_colored_polygon(o_pts, Color(1.0, 0.85, 0.24))
			if font != null and absf(oang) > max_fov - 4.0:
				var chev := "<" if oang < 0.0 else ">"
				draw_string(font, Vector2(ox - 4.0, 20.0), chev, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.92, 0.40))

		# Center Heading Reticle
		draw_line(Vector2(cx, 1.0), Vector2(cx, 31.0), Color(0.32, 0.94, 1.0, 0.75), 1.6)
var health_bar: ProgressBar
var health_label: Label
var stamina_bar: ProgressBar
var weapon_label: Label
var boss_box: VBoxContainer
var boss_label: Label
var boss_bar: ProgressBar
var msg: Label
var _toast_card: PanelContainer
var _toast_queue: Array[Dictionary] = []
var _toast_active := false
var _toast_timer := 0.0
var _toast_cur_text := ""
var damage_flash: ColorRect
var panel: PanelContainer
var chat_log: RichTextLabel
var chat_in: LineEdit
var npc_id := ""
var npc_name := ""
var chatting := false


func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.07))
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	return l


func _ready() -> void:
	hud_theme = UiTheme.build_hud_theme()
	damage_flash = ColorRect.new()
	damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	damage_flash.color = Color(0.75, 0.08, 0.08, 0.0)
	damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(damage_flash)

	# Dedicated Top-Center Compass Bar (Headings, Objective Icon, Destination Pin & Landmarks)
	_top_compass = _TopCompassBar.new()
	_top_compass.name = "TopCompassBar"
	_top_compass.theme = hud_theme
	_top_compass.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_top_compass.offset_left = -270
	_top_compass.offset_right = 270
	_top_compass.offset_top = 6
	_top_compass.offset_bottom = 38
	_top_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_compass)

	# Top-left Info Card
	var info_card := PanelContainer.new()
	info_card.name = "InfoCard"
	info_card.theme = hud_theme
	info_card.position = Vector2(16, 14)
	info_card.custom_minimum_size = Vector2(290, 0)
	_info_card = info_card
	UiTheme.style_panel(info_card, UiTheme.BG_CHARCOAL, UiTheme.GOLD_BORDER, 10)
	add_child(info_card)
	info = _label(16)
	info_card.add_child(info)

	# Top-center Objective & Compact 1-Line Readout (positioned cleanly below Top Compass Bar)
	var obj_card := PanelContainer.new()
	obj_card.name = "ObjectiveCard"
	_obj_card = obj_card
	obj_card.theme = hud_theme
	obj_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	obj_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	obj_card.custom_minimum_size = Vector2(460, 0)
	obj_card.offset_left = -230
	obj_card.offset_right = 230
	obj_card.offset_top = 44
	UiTheme.style_panel(obj_card, Color(0.055, 0.065, 0.092, 0.90), UiTheme.GOLD_BORDER, 8)
	add_child(obj_card)

	var obj_vb := VBoxContainer.new()
	obj_vb.add_theme_constant_override("separation", 3)
	obj_card.add_child(obj_vb)

	var obj_top := HBoxContainer.new()
	obj_top.add_theme_constant_override("separation", 8)
	obj_vb.add_child(obj_top)

	_obj_title = _label(13)
	_obj_title.text = "ACTIVE OBJECTIVE"
	_obj_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_obj_title.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	obj_top.add_child(_obj_title)

	_obj_step_badge = _label(12)
	_obj_step_badge.text = "Step 1/1"
	_obj_step_badge.add_theme_color_override("font_color", Color(0.55, 0.90, 0.96))
	obj_top.add_child(_obj_step_badge)

	_obj_bearing_lbl = _label(12)
	_obj_bearing_lbl.text = ""
	_obj_bearing_lbl.add_theme_color_override("font_color", Color(0.98, 0.86, 0.44))
	obj_top.add_child(_obj_bearing_lbl)

	_tracker_btn = Button.new()
	_tracker_btn.text = "[Tab] Steps"
	_tracker_btn.custom_minimum_size = Vector2(82, 20)
	_tracker_btn.add_theme_font_size_override("font_size", 10)
	UiTheme.style_button(_tracker_btn)
	_tracker_btn.pressed.connect(func():
		var gs := get_node_or_null("/root/GuidanceSystem")
		if gs != null:
			gs.toggle_tracker_expanded()
	)
	obj_top.add_child(_tracker_btn)

	objective_label = _label(16)
	objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	obj_vb.add_child(objective_label)

	_obj_progress = ProgressBar.new()
	_obj_progress.custom_minimum_size = Vector2(0, 6)
	_obj_progress.max_value = 100.0
	_obj_progress.value = 0.0
	_obj_progress.show_percentage = false
	obj_vb.add_child(_obj_progress)

	_route_hint_lbl = _label(11)
	_route_hint_lbl.text = ""
	_route_hint_lbl.visible = false
	_route_hint_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 0.92))
	obj_vb.add_child(_route_hint_lbl)

	_next_steps_box = VBoxContainer.new()
	_next_steps_box.add_theme_constant_override("separation", 1)
	obj_vb.add_child(_next_steps_box)

	# Top-right Pause Button positioned cleanly beside Minimap
	var pause_btn := Button.new()
	pause_btn.text = "Pause [Esc]"
	pause_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_btn.offset_left = -420
	pause_btn.offset_right = -292
	pause_btn.offset_top = 14
	pause_btn.offset_bottom = 50
	UiTheme.style_button(pause_btn)
	pause_btn.pressed.connect(func(): pause_requested.emit())
	add_child(pause_btn)

	# Top-right BGMI-inspired Rotating Minimap & Compass
	var mm := MinimapWidget.new()
	mm.name = "Minimap"
	mm.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mm.offset_left = -280
	mm.offset_right = -14
	mm.offset_top = 12
	mm.offset_bottom = 306
	mm.full_map_requested.connect(func(): toggle_world_map())
	add_child(mm)

	# Boss Health Bar
	boss_box = VBoxContainer.new()
	boss_box.theme = hud_theme
	boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	boss_box.offset_top = 202
	boss_box.offset_left = -240
	boss_box.offset_right = 240
	boss_box.visible = false
	add_child(boss_box)
	boss_label = _label(18)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_label.add_theme_color_override("font_color", Color(0.95, 0.35, 0.25))
	boss_box.add_child(boss_label)
	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(480, 18)
	boss_bar.show_percentage = false
	boss_box.add_child(boss_bar)

	# Bottom-left BGMI-Inspired Vitals (Health, Stamina, Hunger, Healing/Food Counts & Channel Bar)
	var vitals := PanelContainer.new()
	vitals.name = "VitalsCard"
	_vitals_card = vitals
	vitals.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	vitals.offset_left = 16
	vitals.offset_top = -152
	vitals.offset_right = 334
	vitals.offset_bottom = -14
	UiTheme.style_panel(vitals, _DP.INDIGO_PANEL, _DP.GOLD, 10)
	add_child(vitals)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vitals.add_child(vb)

	health_label = _label(14)
	vb.add_child(health_label)
	health_bar = ProgressBar.new()
	health_bar.custom_minimum_size = Vector2(0, 12)
	health_bar.max_value = 100.0
	health_bar.value = 100.0
	health_bar.show_percentage = false
	vb.add_child(health_bar)

	stamina_bar = ProgressBar.new()
	stamina_bar.custom_minimum_size = Vector2(0, 7)
	stamina_bar.max_value = 100.0
	stamina_bar.value = 100.0
	stamina_bar.show_percentage = false
	vb.add_child(stamina_bar)

	var h_row := HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 8)
	vb.add_child(h_row)
	_hunger_label = _label(12)
	_hunger_label.text = "Hunger: 92%"
	_hunger_label.custom_minimum_size = Vector2(96, 0)
	_hunger_label.add_theme_color_override("font_color", _DP.SAFFRON)
	h_row.add_child(_hunger_label)
	_hunger_bar = ProgressBar.new()
	_hunger_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hunger_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hunger_bar.custom_minimum_size = Vector2(0, 7)
	_hunger_bar.max_value = 100.0
	_hunger_bar.value = 92.0
	_hunger_bar.show_percentage = false
	h_row.add_child(_hunger_bar)

	var sup_row := HBoxContainer.new()
	sup_row.add_theme_constant_override("separation", 12)
	vb.add_child(sup_row)
	_heal_count_lbl = _label(12)
	_heal_count_lbl.text = "[H] Heal: 3"
	_heal_count_lbl.add_theme_color_override("font_color", _DP.STAT_POS)
	sup_row.add_child(_heal_count_lbl)
	_food_count_lbl = _label(12)
	_food_count_lbl.text = "[G] Food: 6"
	_food_count_lbl.add_theme_color_override("font_color", _DP.GOLD_BRIGHT)
	sup_row.add_child(_food_count_lbl)

	_heal_chan_lbl = _label(11)
	_heal_chan_lbl.text = "Applying Herbs..."
	_heal_chan_lbl.visible = false
	_heal_chan_lbl.add_theme_color_override("font_color", _DP.RIVER_TEAL)
	vb.add_child(_heal_chan_lbl)
	_heal_chan_bar = ProgressBar.new()
	_heal_chan_bar.custom_minimum_size = Vector2(0, 6)
	_heal_chan_bar.max_value = 100.0
	_heal_chan_bar.value = 0.0
	_heal_chan_bar.show_percentage = false
	_heal_chan_bar.visible = false
	vb.add_child(_heal_chan_bar)

	weapon_label = _label(11)
	weapon_label.visible = false
	vb.add_child(weapon_label)

	# Bottom-Center REQUIRED Weapon & Ammo Card (Bow, Arrow Type, Loaded/Reserve, Hotkeys)
	_ammo_card = PanelContainer.new()
	_ammo_card.name = "AmmoCard"
	_ammo_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_ammo_card.offset_left = -205
	_ammo_card.offset_right = 205
	_ammo_card.offset_top = -98
	_ammo_card.offset_bottom = -14
	_ammo_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_panel(_ammo_card, _DP.INDIGO_PANEL, _DP.GOLD, 10)
	add_child(_ammo_card)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 3)
	_ammo_card.add_child(av)
	var a_top := HBoxContainer.new()
	a_top.add_theme_constant_override("separation", 8)
	av.add_child(a_top)
	_bow_name_lbl = _label(13)
	_bow_name_lbl.text = "KODANDA BOW"
	_bow_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bow_name_lbl.add_theme_color_override("font_color", _DP.GOLD_BRIGHT)
	a_top.add_child(_bow_name_lbl)
	_arrow_badge_lbl = _label(13)
	_arrow_badge_lbl.text = "[ORDINARY]"
	_arrow_badge_lbl.add_theme_color_override("font_color", _DP.PARCHMENT)
	a_top.add_child(_arrow_badge_lbl)
	var reload_btn := Button.new()
	reload_btn.name = "ReloadArrowsButton"
	reload_btn.text = "Reload [R]"
	reload_btn.custom_minimum_size = Vector2(86, 24)
	reload_btn.focus_mode = Control.FOCUS_NONE
	UiTheme.style_button(reload_btn, false)
	reload_btn.pressed.connect(func(): reload_requested.emit())
	a_top.add_child(reload_btn)
	_ammo_count_lbl = _label(18)
	_ammo_count_lbl.text = "12 / 24"
	_ammo_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ammo_count_lbl.add_theme_color_override("font_color", _DP.PARCHMENT)
	av.add_child(_ammo_count_lbl)
	_ammo_hint_lbl = _label(11)
	_ammo_hint_lbl.text = "[R] Reload  •  [1-4 / T] Arrow  •  [U] Bow  •  [B] Backpack"
	_ammo_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ammo_hint_lbl.add_theme_color_override("font_color", _DP.PARCHMENT_MUTED)
	av.add_child(_ammo_hint_lbl)

	# Bottom-Right Action Controls Strip
	_action_card = PanelContainer.new()
	_action_card.name = "ActionCard"
	_action_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_action_card.offset_left = -318
	_action_card.offset_right = -16
	_action_card.offset_top = -74
	_action_card.offset_bottom = -14
	_action_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_panel(_action_card, _DP.INDIGO_PANEL, Color(_DP.GOLD.r, _DP.GOLD.g, _DP.GOLD.b, 0.55), 8)
	add_child(_action_card)
	_action_lbl = _label(11)
	_action_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_action_lbl.add_theme_color_override("font_color", _DP.PARCHMENT)
	_action_lbl.text = "[RMB] Aim  •  [LMB] Shoot  •  [F] Pick Up  •  [E] Door/Mount\n[C] Dodge  •  [R] Reload  •  [B] Backpack  •  [M] Map"
	_action_card.add_child(_action_lbl)

	# Queued Non-Overlapping Toast Notification Banner
	_toast_card = PanelContainer.new()
	_toast_card.theme = hud_theme
	_toast_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_card.offset_top = 248
	_toast_card.visible = false
	_toast_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.style_panel(_toast_card, Color(0.05, 0.06, 0.09, 0.88), UiTheme.GOLD_BORDER, 10)
	add_child(_toast_card)
	msg = _label(19)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	_toast_card.add_child(msg)

	_hint_bar = PanelContainer.new()
	_hint_bar.visible = false
	_hint_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_bar)
	_hint_label = _label(12)
	_hint_bar.add_child(_hint_label)

	var gs := get_node_or_null("/root/GuidanceSystem")
	if gs != null and not gs.notification_queued.is_connected(_on_guidance_notif):
		gs.notification_queued.connect(_on_guidance_notif)

	# AI Dialogue Panel
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 40
	panel.offset_right = -40
	panel.offset_top = -270
	panel.offset_bottom = -20
	panel.visible = false
	UiTheme.style_panel(panel, UiTheme.BG_NAVY, UiTheme.GOLD_BORDER, 14)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	chat_log = RichTextLabel.new()
	chat_log.custom_minimum_size = Vector2(0, 155)
	chat_log.scroll_following = true
	box.add_child(chat_log)
	var topics := HBoxContainer.new()
	topics.add_theme_constant_override("separation", 8)
	box.add_child(topics)
	for topic in ["Tell me about Dharma", "Why the 14-year exile?", "Tell me about Ram Setu", "Tell me about Lanka"]:
		var tb := Button.new()
		tb.text = topic
		UiTheme.style_button(tb)
		tb.pressed.connect(func(): _send(topic))
		topics.add_child(tb)
	var close_btn := Button.new()
	close_btn.text = "Close [Esc]"
	UiTheme.style_button(close_btn)
	close_btn.pressed.connect(close_chat)
	topics.add_child(close_btn)
	chat_in = LineEdit.new()
	chat_in.placeholder_text = "Ask a question... (Enter = send, Esc = leave)"
	chat_in.text_submitted.connect(_send)
	box.add_child(chat_in)
	var gnode := get_node_or_null("/root/Game")
	if gnode != null:
		gnode.replied.connect(_on_reply)

	# Full-screen Modals placed last in CanvasLayer order so they draw above HUD & toasts
	var wmv := WorldMapView.new()
	wmv.name = "WorldMapModal"
	wmv.setup(true, false, "")
	wmv.visible = false
	wmv.close_requested.connect(func(): toggle_world_map(false))
	wmv.destination_changed.connect(func(lm_id: String):
		var gsys := get_node_or_null("/root/GuidanceSystem")
		if gsys != null:
			gsys.set_manual_destination(lm_id)
	)
	add_child(wmv)
	wmv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wmv.canvas.custom_marker_changed.connect(func(active: bool, wpos: Vector2):
		var gsys := get_node_or_null("/root/GuidanceSystem")
		if gsys != null:
			if active:
				gsys.set_custom_point_destination(wpos)
			else:
				gsys.clear_custom_point_destination()
	)

	var mj := MissionJournalModal.new()
	mj.name = "MissionJournal"
	mj.visible = false
	mj.close_requested.connect(func(): toggle_journal(false))
	mj.destination_requested.connect(func(lm_id: String):
		var gsys := get_node_or_null("/root/GuidanceSystem")
		if gsys != null:
			gsys.set_manual_destination(lm_id)
	)
	add_child(mj)
	mj.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_objective(text: String) -> void:
	if objective_label != null:
		objective_label.text = text


func apply_guidance_snapshot(snap: Dictionary) -> void:
	if _obj_title != null:
		_obj_title.text = str(snap.get("mission_title", "ACTIVE OBJECTIVE")).to_upper()
	if objective_label != null:
		objective_label.text = str(snap.get("step_text", ""))
	if _obj_step_badge != null:
		_obj_step_badge.text = "Step %d of %d" % [int(snap.get("step_index", 1)), int(snap.get("total_steps", 1))]
	if _obj_bearing_lbl != null:
		if bool(snap.get("has_target", false)):
			_obj_bearing_lbl.text = "%s • %s (%s)" % [
				str(snap.get("distance_text", "0 m")),
				str(snap.get("compass_cardinal", "N")),
				str(snap.get("relative_dir", "Ahead")),
			]
		else:
			_obj_bearing_lbl.text = ""
	if _obj_progress != null:
		_obj_progress.value = float(snap.get("progress_ratio", 0.0)) * 100.0
	if _route_hint_lbl != null:
		var rh := str(snap.get("route_hint_text", ""))
		_route_hint_lbl.visible = rh != ""
		_route_hint_lbl.text = rh
	if _top_compass != null:
		_top_compass.apply_snapshot(snap)
	if _next_steps_box != null:
		var exp_on: bool = bool(snap.get("tracker_expanded", false))
		_next_steps_box.visible = exp_on
		if _tracker_btn != null:
			_tracker_btn.visible = false
		if exp_on:
			for c in _next_steps_box.get_children():
				_next_steps_box.remove_child(c)
				c.queue_free()
			var nxt: Array = snap.get("next_steps", [])
			for s in nxt:
				var nl := _label(11)
				nl.text = "Next: " + str(s)
				nl.add_theme_color_override("font_color", Color(0.72, 0.76, 0.80))
				_next_steps_box.add_child(nl)
	if _route_hint_lbl != null:
		_route_hint_lbl.visible = false


func set_survival_combat_status(snap: Dictionary) -> void:
	var hun := float(snap.get("hunger", 100.0))
	var max_hun := float(snap.get("max_hunger", 100.0))
	if _hunger_bar != null:
		_hunger_bar.max_value = max_hun
		_hunger_bar.value = hun
	if _hunger_label != null:
		var low_h := hun <= 25.0
		_hunger_label.text = ("HUNGRY %.0f%%" % hun) if low_h else ("Hunger: %.0f%%" % hun)
		_hunger_label.add_theme_color_override("font_color", _DP.VERMILION if low_h else _DP.SAFFRON)
	if _heal_count_lbl != null:
		_heal_count_lbl.text = "[H] Heal: %d" % int(snap.get("heal_count", 0))
	if _food_count_lbl != null:
		_food_count_lbl.text = "[G] Food: %d" % int(snap.get("food_count", 0))
	var healing_on := bool(snap.get("healing_active", false))
	if _heal_chan_lbl != null:
		_heal_chan_lbl.visible = healing_on
	if _heal_chan_bar != null:
		_heal_chan_bar.visible = healing_on
		if healing_on:
			var dur := maxf(0.1, float(snap.get("healing_duration", 2.2)))
			_heal_chan_bar.value = clampf((float(snap.get("healing_elapsed", 0.0)) / dur) * 100.0, 0.0, 100.0)
	if _bow_name_lbl != null:
		_bow_name_lbl.text = str(snap.get("bow_name", "Kodanda Bow")).to_upper()
	var aid := str(snap.get("arrow_id", "ordinary"))
	if _arrow_badge_lbl != null:
		var aname := str(snap.get("arrow_short", aid.to_upper()))
		_arrow_badge_lbl.text = "✦ %s ✦" % aname if aid == "divine" else "[%s]" % aname
		var acol: Color = _DP.RIVER_TEAL if aid == "divine" else (_DP.SAFFRON if aid == "fire" else (_DP.GOLD_BRIGHT if aid == "piercing" else _DP.PARCHMENT))
		_arrow_badge_lbl.add_theme_color_override("font_color", acol)
	if _ammo_count_lbl != null:
		var l_cnt := int(snap.get("loaded", 0))
		var r_cnt := int(snap.get("reserve", 0))
		_ammo_count_lbl.text = "%d / %d" % [l_cnt, r_cnt]
		_ammo_count_lbl.add_theme_color_override("font_color", _DP.VERMILION if (l_cnt + r_cnt) <= 0 else (_DP.RIVER_TEAL if aid == "divine" else _DP.PARCHMENT))


func set_context_hint(ctx: String, extra_prompt: String = "") -> void:
	if _hint_label == null:
		return
	match ctx:
		"dialogue":
			_hint_label.text = "Dialogue: [Enter] Send  •  [Esc] Close Conversation"
		"mounted_horse":
			_hint_label.text = "War Horse: [W/S/A/D] Ride  •  [Shift] Gallop  •  [Space] Jump  •  [E] Dismount  •  [C] Camera  •  [M] Map"
		"mounted_elephant":
			_hint_label.text = "Royal Elephant: [W/S/A/D] Walk  •  [E] Dismount  •  [C] Camera  •  [M] Map (Heavy — Cannot Jump)"
		"combat":
			_hint_label.text = "Combat: [LMB/F] Strike  •  [RMB] Aim  •  [V] Astra  •  [B] Block  •  [C] Dodge  •  [M] Map"
		"interact":
			_hint_label.text = "[E] %s   |   [WASD] Move  •  [Tab] Steps  •  [J] Journal  •  [M] Map" % extra_prompt
		_:
			_hint_label.text = "[WASD] Move  •  [Shift] Sprint  •  [Space] Jump  •  [F] Strike  •  [Tab] Steps  •  [J] Journal  •  [M] Map"


func set_health(hp: float, max_hp: float, stam: float = 100.0, max_stam: float = 100.0) -> void:
	health_bar.max_value = max_hp
	health_bar.value = hp
	health_label.text = "Health %d / %d" % [int(hp), int(max_hp)]
	if stamina_bar != null:
		stamina_bar.max_value = max_stam
		stamina_bar.value = stam


func flash_damage() -> void:
	if damage_flash == null:
		return
	damage_flash.color.a = 0.35
	var tw := create_tween()
	tw.tween_property(damage_flash, "color:a", 0.0, 0.35)


func set_boss_health(hp: float, max_hp: float, boss_name: String = "RAVANA, KING OF LANKA") -> void:
	if boss_box == null:
		return
	boss_box.visible = hp > 0.0 and max_hp > 0.0
	boss_label.text = boss_name
	boss_bar.max_value = max_hp
	boss_bar.value = hp


func toast(t: String, secs: float = 4.0) -> void:
	if t.strip_edges() == "":
		return
	if _toast_active and t == _toast_cur_text:
		_toast_timer = maxf(_toast_timer, secs)
		return
	for q in _toast_queue:
		if str(q.get("text", "")) == t:
			return
	_toast_queue.append({"text": t, "secs": secs})
	if not _toast_active:
		_advance_toast_queue()


func _on_guidance_notif(payload: Dictionary) -> void:
	toast(str(payload.get("text", "")), float(payload.get("secs", 3.4)))


func _advance_toast_queue() -> void:
	if _toast_queue.is_empty():
		_toast_active = false
		_toast_cur_text = ""
		if msg != null:
			msg.text = ""
		if _toast_card != null:
			_toast_card.visible = false
		return
	var next_item: Dictionary = _toast_queue.pop_front()
	_toast_active = true
	_toast_cur_text = str(next_item.get("text", ""))
	_toast_timer = float(next_item.get("secs", 3.5))
	if msg != null:
		msg.text = _toast_cur_text
	if _toast_card != null:
		_toast_card.visible = true


func _process(delta: float) -> void:
	if _toast_active:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_advance_toast_queue()


func open_chat(id: String, display: String) -> void:
	npc_id = id
	npc_name = display
	chatting = true
	panel.visible = true
	chat_log.append_text("-- You speak with %s --\n" % display)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	chat_in.grab_focus()


func close_chat() -> void:
	chatting = false
	panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _send(t: String) -> void:
	if t.strip_edges() == "":
		return
	chat_log.append_text("You: %s\n" % t)
	chat_in.clear()
	var gnode := get_node_or_null("/root/Game")
	if gnode != null:
		gnode.ask(npc_id, t)


func _on_reply(text: String) -> void:
	chat_log.append_text("%s: %s\n\n" % [npc_name, text])


func _input(event: InputEvent) -> void:
	if chatting and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close_chat()
		get_viewport().set_input_as_handled()


func get_minimap() -> MinimapWidget:
	return get_node_or_null("Minimap") as MinimapWidget


func get_world_map_modal() -> WorldMapView:
	return get_node_or_null("WorldMapModal") as WorldMapView


func is_world_map_open() -> bool:
	var wmv := get_world_map_modal()
	return wmv != null and wmv.visible


func get_journal_modal() -> MissionJournalModal:
	return get_node_or_null("MissionJournal") as MissionJournalModal


func is_journal_open() -> bool:
	var mj := get_journal_modal()
	return mj != null and mj.visible


func toggle_journal(force_state = null) -> void:
	var mj := get_journal_modal()
	if mj == null:
		return
	var target: bool = (not mj.visible) if force_state == null else bool(force_state)
	if target and is_world_map_open():
		toggle_world_map(false)
	mj.visible = target
	if target:
		mj.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mj.refresh_journal()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not get_tree().paused else Input.MOUSE_MODE_VISIBLE


func toggle_world_map(force_state = null) -> void:
	var wmv := get_world_map_modal()
	if wmv == null:
		return
	var target: bool = (not wmv.visible) if force_state == null else bool(force_state)
	wmv.visible = target
	if target:
		wmv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		wmv.sync_from_profile()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func cycle_minimap_zoom() -> void:
	var mm := get_minimap()
	if mm != null:
		mm.cycle_zoom()


func toggle_minimap_orientation() -> void:
	var mm := get_minimap()
	if mm != null:
		mm.toggle_north_up()


func toggle_minimap_shape() -> void:
	var mm := get_minimap()
	if mm != null and mm.has_method("toggle_shape"):
		mm.toggle_shape()


func update_navigation(scene_name: String, player_pos: Vector3, heading_rad: float, things: Array, extra_things: Array) -> void:
	var wpos := WorldMapData.scene_to_world_xz(scene_name, player_pos)
	var gnode := get_node_or_null("/root/Game")
	var dest_id := "sarayu_ghat"
	if gnode != null and gnode.get("profile") is Dictionary:
		dest_id = str(gnode.profile.get("active_destination", "sarayu_ghat"))
		var exp: Array = gnode.profile.get("explored_regions", ["ayodhya"])
		var reg := WorldMapData.get_region_at_world(wpos)
		var rid := str(reg.get("id", ""))
		if rid != "" and not (rid in exp):
			exp.append(rid)
			gnode.profile["explored_regions"] = exp
		var cells: Array = gnode.profile.get("discovered_cells", [])
		var ch: Vector2i = _WC.world_to_chunk(wpos.x, wpos.y)
		var cell_dirty := false
		for dcx in [-1, 0, 1]:
			for dcz in [-1, 0, 1]:
				var ckey := "%d,%d" % [ch.x + dcx, ch.y + dcz]
				if not (ckey in cells):
					cells.append(ckey)
					cell_dirty = true
		if cell_dirty:
			gnode.profile["discovered_cells"] = cells

	var mm_markers: Array = []
	var map_extras: Array = []
	for t in things:
		if not (t is Dictionary) or not t.has("pos"):
			continue
		var wp := WorldMapData.scene_to_world_xz(scene_name, t["pos"])
		var lbl := str(t.get("text", ""))
		mm_markers.append({"world_pos": wp, "label": lbl, "color": Color(0.95, 0.78, 0.28), "radius": 3.5, "kind": "interact"})
		map_extras.append({"pos": wp, "label": lbl, "color": Color(0.95, 0.78, 0.28), "kind": "interact"})
	for t in extra_things:
		if not (t is Dictionary) or not t.has("pos"):
			continue
		var wp2 := WorldMapData.scene_to_world_xz(scene_name, t["pos"])
		var ekind := str(t.get("kind", ""))
		if ekind == "fire_rain":
			var rad_m := float(t.get("radius_m", 42.0))
			var is_warn := bool(t.get("warning", false))
			mm_markers.append({"world_pos": wp2, "label": str(t.get("text", "Fire-Rain")), "color": _DP.VERMILION, "radius_m": rad_m, "warning": is_warn, "kind": "fire_rain"})
			map_extras.append({"pos": wp2, "label": str(t.get("text", "Fire-Rain")), "color": _DP.VERMILION, "radius_m": rad_m, "warning": is_warn, "kind": "fire_rain"})
		elif ekind == "supply_drop":
			mm_markers.append({"world_pos": wp2, "label": str(t.get("text", "Divine Supply Drop")), "color": _DP.RIVER_TEAL, "radius": 5.0, "kind": "supply_drop"})
			map_extras.append({"pos": wp2, "label": str(t.get("text", "Divine Supply Drop")), "color": _DP.RIVER_TEAL, "kind": "supply_drop"})
		elif bool(t.get("threat", false)):
			mm_markers.append({"world_pos": wp2, "label": str(t.get("text", "Asura")), "color": _DP.VERMILION, "radius": 4.2, "kind": "threat"})
			map_extras.append({"pos": wp2, "label": str(t.get("text", "Asura")), "color": _DP.VERMILION, "kind": "threat"})
		elif bool(t.get("mount", false)):
			mm_markers.append({"world_pos": wp2, "label": str(t.get("text", "Mount")), "color": _DP.SAFFRON, "radius": 3.4, "kind": "mount"})
			map_extras.append({"pos": wp2, "label": str(t.get("text", "Mount")), "color": _DP.SAFFRON, "kind": "mount"})
		else:
			mm_markers.append({"world_pos": wp2, "label": str(t.get("text", "")), "color": Color(0.45, 0.85, 0.96), "radius": 2.8, "kind": "extra"})

	var mm := get_minimap()
	if mm != null:
		mm.update_navigation(scene_name, wpos, heading_rad, dest_id, mm_markers)
	var wmv := get_world_map_modal()
	if wmv != null and wmv.visible:
		wmv.sync_live_state(wpos, heading_rad, map_extras)
