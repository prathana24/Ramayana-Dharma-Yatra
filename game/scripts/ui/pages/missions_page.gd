class_name MissionsPage
extends Control

## Full-Screen Missions & Expeditions Board (Main, Side, Exploration, Character-Specific).

signal start_mission_requested(map_scene: String, hero_id: String, dest_id: String)
signal track_on_map_requested(dest_id: String)

var _cat := "All"
var _selected_id := "m_ayodhya_blessing"

var _cat_row: HBoxContainer
var _list_box: VBoxContainer
var _title_lbl: Label
var _meta_lbl: Label
var _summary_lbl: RichTextLabel
var _obj_box: VBoxContainer
var _reward_lbl: Label
var _track_btn: Button
var _start_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.044, 0.050, 0.078, 1.0)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 68)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var vroot := VBoxContainer.new()
	vroot.add_theme_constant_override("separation", 12)
	margin.add_child(vroot)

	_cat_row = HBoxContainer.new()
	_cat_row.add_theme_constant_override("separation", 8)
	vroot.add_child(_cat_row)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	vroot.add_child(split)

	var left_p := PanelContainer.new()
	left_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_p.size_flags_stretch_ratio = 1.15
	UiTheme.style_panel(left_p, Color(0.072, 0.085, 0.125, 0.95), UiTheme.GOLD_BORDER, 4)
	split.add_child(left_p)
	var lm := MarginContainer.new()
	lm.add_theme_constant_override("margin_left", 14)
	lm.add_theme_constant_override("margin_right", 14)
	lm.add_theme_constant_override("margin_top", 14)
	lm.add_theme_constant_override("margin_bottom", 14)
	left_p.add_child(lm)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lm.add_child(sc)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	sc.add_child(_list_box)

	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.size_flags_stretch_ratio = 0.95
	UiTheme.style_panel(right_p, Color(0.075, 0.088, 0.13, 0.96), UiTheme.GOLD_BORDER, 4)
	split.add_child(right_p)
	var rm := MarginContainer.new()
	rm.add_theme_constant_override("margin_left", 20)
	rm.add_theme_constant_override("margin_right", 20)
	rm.add_theme_constant_override("margin_top", 18)
	rm.add_theme_constant_override("margin_bottom", 18)
	right_p.add_child(rm)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	rm.add_child(rv)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	rv.add_child(_title_lbl)

	_meta_lbl = Label.new()
	_meta_lbl.add_theme_font_size_override("font_size", 12)
	_meta_lbl.add_theme_color_override("font_color", Color(0.55, 0.88, 0.96))
	rv.add_child(_meta_lbl)

	_summary_lbl = RichTextLabel.new()
	_summary_lbl.fit_content = true
	_summary_lbl.custom_minimum_size = Vector2(0, 68)
	_summary_lbl.add_theme_font_size_override("normal_font_size", 13)
	_summary_lbl.add_theme_color_override("default_color", Color(0.88, 0.88, 0.84))
	rv.add_child(_summary_lbl)

	var oh := Label.new()
	oh.text = "MISSION OBJECTIVES"
	oh.add_theme_font_size_override("font_size", 12)
	oh.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	rv.add_child(oh)

	_obj_box = VBoxContainer.new()
	_obj_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_obj_box.add_theme_constant_override("separation", 6)
	rv.add_child(_obj_box)

	_reward_lbl = Label.new()
	_reward_lbl.add_theme_font_size_override("font_size", 13)
	_reward_lbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	rv.add_child(_reward_lbl)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	rv.add_child(act_row)

	_start_btn = Button.new()
	_start_btn.text = "Start Mission"
	_start_btn.custom_minimum_size = Vector2(0, 44)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_start_btn, true)
	_start_btn.pressed.connect(_on_start)
	act_row.add_child(_start_btn)

	_track_btn = Button.new()
	_track_btn.text = "Set Waypoint on Map ->"
	_track_btn.custom_minimum_size = Vector2(180, 44)
	UiTheme.style_button(_track_btn)
	_track_btn.pressed.connect(_on_track)
	act_row.add_child(_track_btn)

	_rebuild_cats()
	_rebuild_list()
	_select_mission(_selected_id)


func _rebuild_cats() -> void:
	for c in _cat_row.get_children():
		_cat_row.remove_child(c)
		c.queue_free()
	for cat in ["All", "Main", "Side", "Exploration", "Character"]:
		var b := Button.new()
		b.text = "%s Missions" % cat if cat != "All" else "All Missions"
		UiTheme.style_button(b, _cat == cat)
		var cap: String = str(cat)
		b.pressed.connect(func():
			_cat = cap
			_rebuild_cats()
			_rebuild_list()
		)
		_cat_row.add_child(b)


func _rebuild_list() -> void:
	for c in _list_box.get_children():
		_list_box.remove_child(c)
		c.queue_free()
	for m in ProgressionDatabase.MISSIONS:
		if _cat != "All" and str(m["category"]) != _cat:
			continue
		var hid := str(m["hero_id"])
		var hname := "Any Hero" if hid == "all" else str(CharacterDatabase.get_character(hid)["name"])
		var reg := WorldMapData.get_region(str(m["region_id"]))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 62)
		btn.text = "[%s]  %s\nHero: %s  •  Region: %s" % [str(m["category"]).to_upper(), str(m["title"]), hname, str(reg.get("name", ""))]
		UiTheme.style_button(btn, str(m["id"]) == _selected_id)
		var cap := str(m["id"])
		btn.pressed.connect(func(): _select_mission(cap))
		_list_box.add_child(btn)


func _select_mission(mid: String) -> void:
	_selected_id = mid
	var m := {}
	for item in ProgressionDatabase.MISSIONS:
		if str(item["id"]) == mid:
			m = item
			break
	if m.is_empty():
		m = ProgressionDatabase.MISSIONS[0]
		_selected_id = str(m["id"])
	var hid := str(m["hero_id"])
	var hname := "Any Selected Hero" if hid == "all" else str(CharacterDatabase.get_character(hid)["name"])
	var lm := WorldMapData.get_landmark(str(m["destination_id"]))
	_title_lbl.text = str(m["title"])
	_meta_lbl.text = "Category: %s  •  Hero: %s  •  Pin: %s" % [str(m["category"]), hname, str(lm.get("name", ""))]
	_summary_lbl.text = str(m["summary"])

	for c in _obj_box.get_children():
		_obj_box.remove_child(c)
		c.queue_free()
	for obj in m.get("objectives", []):
		var l := Label.new()
		l.text = "◆  " + str(obj)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
		_obj_box.add_child(l)

	var rew := "Rewards: +%d XP  •  +%d Dharma Coins" % [int(m["reward_xp"]), int(m["reward_dharma"])]
	var ui := str(m.get("unlock_item", ""))
	if ui != "":
		var item := InventoryDatabase.get_item(ui)
		rew += "  •  Unlocks: %s" % str(item.get("name", ui))
	_reward_lbl.text = rew
	_rebuild_list()


func _on_start() -> void:
	for m in ProgressionDatabase.MISSIONS:
		if str(m["id"]) == _selected_id:
			var gnode := get_node_or_null("/root/Game")
			var fallback_hero := str(gnode.get("selected_character") if gnode != null else "rama")
			var hero := fallback_hero if str(m["hero_id"]) == "all" else str(m["hero_id"])
			start_mission_requested.emit(str(m["map_scene"]), hero, str(m["destination_id"]))
			return


func _on_track() -> void:
	for m in ProgressionDatabase.MISSIONS:
		if str(m["id"]) == _selected_id:
			track_on_map_requested.emit(str(m["destination_id"]))
			return
