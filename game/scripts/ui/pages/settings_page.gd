class_name SettingsPage
extends Control

## Full-Screen Sectioned Settings Page:
## Graphics, Display, Audio, Controls & Sensitivity, Gameplay & Accessibility, AI Service & Reset.

signal ai_device_switch_requested(mode: String)

var _section := "Graphics"
var _ai_status_text := "Checking local AI daemon..."

var _nav_box: VBoxContainer
var _content_box: VBoxContainer
var _ai_lbl: Label


func set_ai_status(txt: String) -> void:
	_ai_status_text = txt
	if _ai_lbl != null:
		_ai_lbl.text = txt


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.044, 0.050, 0.078, 1.0)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 68)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	margin.add_child(cols)

	# LEFT SIDEBAR: Settings Sections + Reset Defaults
	var left_p := PanelContainer.new()
	left_p.custom_minimum_size = Vector2(250, 0)
	UiTheme.style_panel(left_p, Color(0.075, 0.088, 0.13, 0.96), UiTheme.GOLD_BORDER, 4)
	cols.add_child(left_p)
	var lm := MarginContainer.new()
	lm.add_theme_constant_override("margin_left", 14)
	lm.add_theme_constant_override("margin_right", 14)
	lm.add_theme_constant_override("margin_top", 16)
	lm.add_theme_constant_override("margin_bottom", 16)
	left_p.add_child(lm)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	lm.add_child(lv)

	var sh := Label.new()
	sh.text = "SETTINGS SECTIONS"
	sh.add_theme_font_size_override("font_size", 13)
	sh.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	lv.add_child(sh)

	_nav_box = VBoxContainer.new()
	_nav_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_nav_box.add_theme_constant_override("separation", 6)
	lv.add_child(_nav_box)

	var reset_btn := Button.new()
	reset_btn.text = "Reset Settings to Defaults"
	UiTheme.style_button(reset_btn)
	reset_btn.pressed.connect(func():
		var gfx := get_node_or_null("/root/Graphics")
		if gfx != null and gfx.has_method("reset_defaults"):
			gfx.reset_defaults()
		_rebuild_content()
	)
	lv.add_child(reset_btn)

	# RIGHT DETAIL PANEL
	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_panel(right_p, Color(0.072, 0.085, 0.125, 0.95), UiTheme.GOLD_BORDER, 4)
	cols.add_child(right_p)
	var rm := MarginContainer.new()
	rm.add_theme_constant_override("margin_left", 24)
	rm.add_theme_constant_override("margin_right", 24)
	rm.add_theme_constant_override("margin_top", 20)
	rm.add_theme_constant_override("margin_bottom", 20)
	right_p.add_child(rm)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rm.add_child(sc)
	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 14)
	sc.add_child(_content_box)

	_rebuild_nav()
	_rebuild_content()


func _rebuild_nav() -> void:
	for c in _nav_box.get_children():
		_nav_box.remove_child(c)
		c.queue_free()
	for sec in ["Graphics", "Display", "Audio", "Controls", "Gameplay & Accessibility", "AI Backend"]:
		var b := Button.new()
		b.text = sec
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiTheme.style_button(b, sec == _section)
		var cap: String = str(sec)
		b.pressed.connect(func():
			_section = cap
			_rebuild_nav()
			_rebuild_content()
		)
		_nav_box.add_child(b)


func _rebuild_content() -> void:
	for c in _content_box.get_children():
		_content_box.remove_child(c)
		c.queue_free()

	var h := Label.new()
	h.text = _section.to_upper()
	h.add_theme_font_size_override("font_size", 22)
	h.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	_content_box.add_child(h)

	var gfx := get_node_or_null("/root/Graphics")
	match _section:
		"Graphics":
			if gfx == null:
				return
			_add_row_label("Quality Preset (RTX 3050 6GB Target):")
			var prow := HBoxContainer.new()
			prow.add_theme_constant_override("separation", 8)
			_content_box.add_child(prow)
			var pnames := ["Low", "Medium", "High", "Cinematic"]
			for i in range(pnames.size()):
				var b := Button.new()
				b.text = pnames[i]
				UiTheme.style_button(b, int(gfx.current_preset) == i)
				var pi := i
				b.pressed.connect(func():
					gfx.set_preset(pi)
					_rebuild_content()
				)
				prow.add_child(b)
			_add_toggle("Ambient Occlusion (SSAO)", bool(gfx.ssao_enabled), func(on: bool):
				gfx.ssao_enabled = on
				gfx.save_settings()
			)
			_add_toggle("Subtle Motion Blur", bool(gfx.motion_blur_enabled), func(on: bool):
				gfx.motion_blur_enabled = on
				gfx.save_settings()
			)
		"Display":
			if gfx == null:
				return
			_add_toggle("VSync (Reduce Screen Tearing)", bool(gfx.vsync_enabled), func(on: bool): gfx.set_vsync(on))
			_add_toggle("Fullscreen Borderless Mode", bool(gfx.fullscreen), func(on: bool): gfx.set_fullscreen(on))
			_add_row_label("Windowed Resolution:")
			var rrow := HBoxContainer.new()
			rrow.add_theme_constant_override("separation", 8)
			_content_box.add_child(rrow)
			for i in range(gfx.RESOLUTIONS.size()):
				var sz: Vector2i = gfx.RESOLUTIONS[i]
				var rb := Button.new()
				rb.text = "%dx%d" % [sz.x, sz.y]
				UiTheme.style_button(rb, int(gfx.resolution_index) == i)
				var idx := i
				rb.pressed.connect(func():
					gfx.set_resolution(idx)
					_rebuild_content()
				)
				rrow.add_child(rb)
		"Audio":
			var am := get_node_or_null("/root/Audio")
			for bus in [["Master Volume", "Master"], ["Sacred Music Volume", "Music"], ["Combat & Environment SFX", "SFX"]]:
				var idx := AudioServer.get_bus_index(bus[1])
				var cur_db := AudioServer.get_bus_volume_db(idx) if idx != -1 else 0.0
				var cur_val := db_to_linear(cur_db) * 100.0
				var bname: String = bus[1]
				_add_slider(bus[0], 0.0, 100.0, 2.0, cur_val, "%d%%", func(val: float):
					if am != null and am.has_method("set_volume"):
						am.set_volume(bname, val / 100.0)
						am.save_settings()
					elif idx != -1:
						AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, val / 100.0)))
				)
		"Controls":
			if gfx == null:
				return
			_add_slider("Camera Sensitivity Multiplier", 0.3, 2.5, 0.05, float(gfx.camera_sensitivity), "%.2fx", func(val: float):
				gfx.camera_sensitivity = val
				gfx.save_settings()
			)
			_add_slider("Mouse Look Base Speed", 0.0005, 0.0080, 0.0002, float(gfx.mouse_sensitivity), "%.4f", func(val: float):
				gfx.mouse_sensitivity = val
				gfx.save_settings()
			)
			_add_toggle("Invert Look Y-Axis", bool(gfx.invert_y), func(on: bool):
				gfx.invert_y = on
				gfx.save_settings()
			)
			var cref: Dictionary = preload("res://scripts/systems/input_config.gd").get_controls_reference()
			var fmt_txt := "\nKEYBINDINGS & MOUNT CONTROLS:"
			for sec in [["On Foot Combat & Exploration", "on_foot"], ["War Horse Mount", "horse"], ["Royal Elephant Mount", "elephant"], ["Maps, Journal & UI", "ui"]]:
				fmt_txt += "\n\n[" + str(sec[0]) + "]"
				for pair in cref.get(sec[1], []):
					fmt_txt += "\n  • %s  —  %s" % [str(pair[0]), str(pair[1])]
			_add_row_label(fmt_txt)
		"Gameplay & Accessibility":
			if gfx == null:
				return
			_add_row_label("Combat Difficulty:")
			var drow := HBoxContainer.new()
			drow.add_theme_constant_override("separation", 8)
			_content_box.add_child(drow)
			for i in range(3):
				var dn: String = ["Story", "Warrior", "Yoddha"][i]
				var db := Button.new()
				db.text = dn
				UiTheme.style_button(db, int(gfx.difficulty) == i)
				var di := i
				db.pressed.connect(func():
					gfx.difficulty = di
					gfx.save_settings()
					_rebuild_content()
				)
				drow.add_child(db)
			_add_toggle("Dialogue & Story Subtitles", bool(gfx.subtitles_enabled), func(on: bool):
				gfx.subtitles_enabled = on
				gfx.save_settings()
			)
			_add_toggle("Gameplay HUD & Minimap Visible", bool(gfx.hud_visible), func(on: bool):
				gfx.hud_visible = on
				gfx.save_settings()
			)
			_add_toggle("Dynamic Map Events (Fire-Rain & Supply Drops — Default OFF)", bool(gfx.map_events_enabled), func(on: bool):
				gfx.map_events_enabled = on
				gfx.save_settings()
			)
		"AI Backend":
			_ai_lbl = Label.new()
			_ai_lbl.text = _ai_status_text
			_ai_lbl.add_theme_color_override("font_color", Color(0.55, 0.88, 0.96))
			_content_box.add_child(_ai_lbl)
			_add_row_label("Local NPC Dialogue AI Inference Device:")
			var arow := HBoxContainer.new()
			arow.add_theme_constant_override("separation", 8)
			_content_box.add_child(arow)
			for m in ["auto", "cpu", "gpu"]:
				var ab := Button.new()
				ab.text = "Use " + m.to_upper()
				UiTheme.style_button(ab)
				var mode: String = m
				ab.pressed.connect(func(): ai_device_switch_requested.emit(mode))
				arow.add_child(ab)


func _add_row_label(txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	_content_box.add_child(l)


func _add_toggle(label: String, initial: bool, cb: Callable) -> void:
	var ck := CheckBox.new()
	ck.text = label
	ck.button_pressed = initial
	ck.toggled.connect(cb)
	_content_box.add_child(ck)


func _add_slider(label: String, mn: float, mx: float, st: float, val: float, fmt: String, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_content_box.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(240, 0)
	row.add_child(l)
	var sl := HSlider.new()
	sl.min_value = mn
	sl.max_value = mx
	sl.step = st
	sl.value = val
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sl)
	var vl := Label.new()
	vl.text = fmt % val
	vl.custom_minimum_size = Vector2(72, 0)
	row.add_child(vl)
	sl.value_changed.connect(func(nv: float):
		vl.text = fmt % nv
		cb.call(nv)
	)
