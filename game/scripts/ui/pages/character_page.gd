class_name CharacterPage
extends Control

## Full-Screen Hero Selection & Cinematic Presentation Page.
## Features isolated HeroStudioViewport turntable, dramatic title/lore intro,
## abilities, stats, camera angles, Gear shortcut, and Campaign launch.

signal hero_selected(char_id: String)
signal launch_chapter_requested(map_scene: String)
signal open_page_requested(page_id: String)

var _selected_id := "rama"
var _studio: HeroStudioViewport
var _name_lbl: Label
var _title_lbl: Label
var _role_lbl: Label
var _weapon_lbl: Label
var _intro_lbl: RichTextLabel
var _abilities_box: VBoxContainer
var _stats_box: VBoxContainer
var _roster_row: HBoxContainer
var _select_btn: Button
var _launch_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.042, 0.048, 0.074, 1.0)
	add_child(bg)

	var gnode := get_node_or_null("/root/Game")
	_selected_id = str(gnode.get("selected_character") if gnode != null else "rama")

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 68)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	margin.add_child(cols)

	# LEFT COLUMN (58%): Large 3D Hero Studio + Angle Presets + 5-Hero Carousel
	var left_v := VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.size_flags_stretch_ratio = 1.32
	left_v.add_theme_constant_override("separation", 10)
	cols.add_child(left_v)

	var studio_frame := PanelContainer.new()
	studio_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiTheme.style_panel(studio_frame, Color(0.035, 0.045, 0.075), UiTheme.GOLD_BORDER, 4)
	left_v.add_child(studio_frame)

	_studio = HeroStudioViewport.new()
	_studio.set_anchors_preset(Control.PRESET_FULL_RECT)
	studio_frame.add_child(_studio)

	var cam_bar := HBoxContainer.new()
	cam_bar.add_theme_constant_override("separation", 8)
	left_v.add_child(cam_bar)
	for spec in [
		["Replay Intro Pose", func(): _studio.play_intro_anim()],
		["Front Close", func(): _studio.set_camera_angle(0.04, 0.22)],
		["Heroic 3/4", func(): _studio.set_camera_angle(-0.56, 0.20)],
		["Weapon Profile", func(): _studio.set_camera_angle(-1.55, 0.16)],
		["Rear Detail", func(): _studio.set_camera_angle(3.12, 0.24)],
	]:
		var b := Button.new()
		b.text = spec[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		UiTheme.style_button(b)
		b.pressed.connect(spec[1])
		cam_bar.add_child(b)

	_roster_row = HBoxContainer.new()
	_roster_row.add_theme_constant_override("separation", 8)
	left_v.add_child(_roster_row)

	# RIGHT COLUMN (42%): Cinematic Presentation Details
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	UiTheme.style_panel(right_panel, Color(0.075, 0.088, 0.13, 0.96), UiTheme.GOLD_BORDER, 4)
	cols.add_child(right_panel)

	var rm := MarginContainer.new()
	rm.add_theme_constant_override("margin_left", 20)
	rm.add_theme_constant_override("margin_right", 20)
	rm.add_theme_constant_override("margin_top", 18)
	rm.add_theme_constant_override("margin_bottom", 18)
	right_panel.add_child(rm)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	rm.add_child(rv)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 12)
	_title_lbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	rv.add_child(_title_lbl)

	_name_lbl = Label.new()
	_name_lbl.add_theme_font_size_override("font_size", 32)
	_name_lbl.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	rv.add_child(_name_lbl)

	_role_lbl = Label.new()
	_role_lbl.add_theme_font_size_override("font_size", 13)
	_role_lbl.add_theme_color_override("font_color", Color(0.55, 0.88, 0.96))
	rv.add_child(_role_lbl)

	_weapon_lbl = Label.new()
	_weapon_lbl.add_theme_font_size_override("font_size", 13)
	_weapon_lbl.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
	rv.add_child(_weapon_lbl)

	var quote_box := PanelContainer.new()
	UiTheme.style_panel(quote_box, Color(0.10, 0.115, 0.165, 0.92), UiTheme.GOLD_BORDER, 4)
	rv.add_child(quote_box)
	var qm := MarginContainer.new()
	qm.add_theme_constant_override("margin_left", 14)
	qm.add_theme_constant_override("margin_right", 14)
	qm.add_theme_constant_override("margin_top", 12)
	qm.add_theme_constant_override("margin_bottom", 12)
	quote_box.add_child(qm)
	_intro_lbl = RichTextLabel.new()
	_intro_lbl.fit_content = true
	_intro_lbl.custom_minimum_size = Vector2(0, 74)
	_intro_lbl.add_theme_font_size_override("normal_font_size", 13)
	_intro_lbl.add_theme_color_override("default_color", Color(0.92, 0.91, 0.86))
	qm.add_child(_intro_lbl)

	var ab_hdr := Label.new()
	ab_hdr.text = "SIGNATURE COMBAT ABILITIES"
	ab_hdr.add_theme_font_size_override("font_size", 12)
	ab_hdr.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	rv.add_child(ab_hdr)

	_abilities_box = VBoxContainer.new()
	_abilities_box.add_theme_constant_override("separation", 6)
	rv.add_child(_abilities_box)

	var st_hdr := Label.new()
	st_hdr.text = "WARRIOR ATTRIBUTES"
	st_hdr.add_theme_font_size_override("font_size", 12)
	st_hdr.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	rv.add_child(st_hdr)

	_stats_box = VBoxContainer.new()
	_stats_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stats_box.add_theme_constant_override("separation", 8)
	rv.add_child(_stats_box)

	var btn_col := VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 8)
	rv.add_child(btn_col)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 8)
	btn_col.add_child(r1)

	_select_btn = Button.new()
	_select_btn.text = "Select Active Hero"
	_select_btn.custom_minimum_size = Vector2(0, 42)
	_select_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_select_btn, true)
	_select_btn.pressed.connect(_on_confirm_hero)
	r1.add_child(_select_btn)

	var gear_btn := Button.new()
	gear_btn.text = "Customize Gear ->"
	gear_btn.custom_minimum_size = Vector2(160, 42)
	UiTheme.style_button(gear_btn)
	gear_btn.pressed.connect(func():
		_on_confirm_hero()
		open_page_requested.emit("INVENTORY")
	)
	r1.add_child(gear_btn)

	_launch_btn = Button.new()
	_launch_btn.text = "Enter Hero's Story Region"
	_launch_btn.custom_minimum_size = Vector2(0, 42)
	UiTheme.style_button(_launch_btn)
	_launch_btn.pressed.connect(_on_launch_hero_campaign)
	btn_col.add_child(_launch_btn)

	_rebuild_roster()
	preview_hero(_selected_id)


func _rebuild_roster() -> void:
	for c in _roster_row.get_children():
		_roster_row.remove_child(c)
		c.queue_free()
	var gnode := get_node_or_null("/root/Game")
	var active_cid := str(gnode.get("selected_character") if gnode != null else "rama")
	for cid in CharacterDatabase.ROSTER_ORDER:
		var hd := CharacterDatabase.get_character(cid)
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 46)
		b.text = "%s%s" % [str(hd["name"]), "\n[ACTIVE]" if cid == active_cid else ""]
		b.add_theme_font_size_override("font_size", 12)
		UiTheme.style_button(b, cid == _selected_id)
		var cap: String = str(cid)
		b.pressed.connect(func(): preview_hero(cap))
		_roster_row.add_child(b)


func preview_hero(cid: String) -> void:
	_selected_id = cid
	var prof := CharacterDatabase.get_character(cid)
	_studio.set_hero(cid, true)

	_title_lbl.text = str(prof.get("title", ""))
	_name_lbl.text = str(prof.get("name", ""))
	_role_lbl.text = str(prof.get("role", ""))
	_weapon_lbl.text = "Signature Armament: %s" % str(prof.get("weapon", ""))
	_intro_lbl.text = "\"%s\"" % str(prof.get("intro", ""))

	for c in _abilities_box.get_children():
		_abilities_box.remove_child(c)
		c.queue_free()
	for ab in prof.get("abilities", []):
		var l := Label.new()
		l.text = "◆  %s" % str(ab)
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
		_abilities_box.add_child(l)

	for c in _stats_box.get_children():
		_stats_box.remove_child(c)
		c.queue_free()
	var st: Dictionary = prof.get("stats", {"Power": 85, "Agility": 85, "Resolve": 90})
	var accent: Color = prof.get("accent_color", UiTheme.GOLD_BRIGHT)
	for k in st.keys():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_stats_box.add_child(row)
		var kl := Label.new()
		kl.text = "%s (%d)" % [str(k), int(st[k])]
		kl.custom_minimum_size = Vector2(120, 0)
		kl.add_theme_font_size_override("font_size", 12)
		kl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		row.add_child(kl)
		var pb := ProgressBar.new()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 14)
		pb.max_value = 100
		pb.value = int(st[k])
		pb.show_percentage = false
		UiTheme.style_progress(pb, accent)
		row.add_child(pb)

	var gnode := get_node_or_null("/root/Game")
	var is_cur := gnode != null and str(gnode.get("selected_character")) == cid
	_select_btn.text = "Selected Active Hero" if is_cur else "Select %s as Active Hero" % str(prof.get("name", ""))
	_select_btn.disabled = is_cur
	_rebuild_roster()


func _on_confirm_hero() -> void:
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.has_method("set_character"):
		gnode.set_character(_selected_id)
	hero_selected.emit(_selected_id)
	preview_hero(_selected_id)


func _on_launch_hero_campaign() -> void:
	_on_confirm_hero()
	var scene := "Ayodhya"
	if _selected_id in ["hanuman", "ravana"]:
		scene = "Lanka"
	elif _selected_id in ["jatayu", "lakshmana"]:
		scene = "Vanavas"
	launch_chapter_requested.emit(scene)
