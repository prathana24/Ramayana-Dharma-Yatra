class_name CampaignPage
extends Control

## Full-Screen Story Campaign & Ramayana Chronological Timeline Screen.

signal launch_campaign_requested(map_scene: String, hero_id: String, dest_id: String)
signal open_world_map_requested(dest_id: String)

var _hero_filter := "all"
var _selected_chapter_id := "ch1_ayodhya"

var _filter_row: HBoxContainer
var _list_box: VBoxContainer
var _det_title: Label
var _det_hero: Label
var _det_region: Label
var _det_status: Label
var _det_summary: RichTextLabel
var _obj_box: VBoxContainer
var _reward_lbl: Label
var _launch_btn: Button
var _map_btn: Button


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

	# Hero Perspective Filter Bar
	_filter_row = HBoxContainer.new()
	_filter_row.add_theme_constant_override("separation", 8)
	vroot.add_child(_filter_row)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	vroot.add_child(split)

	# LEFT COLUMN: Chronological Timeline Chapters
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
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	lm.add_child(lv)

	var tl_hdr := Label.new()
	tl_hdr.text = "CHRONOLOGICAL RAMAYANA TIMELINE (ORDERED)"
	tl_hdr.add_theme_font_size_override("font_size", 13)
	tl_hdr.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	lv.add_child(tl_hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(sc)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	sc.add_child(_list_box)

	# RIGHT COLUMN: Chapter Brief & Objectives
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

	_det_title = Label.new()
	_det_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_det_title.add_theme_font_size_override("font_size", 22)
	_det_title.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	rv.add_child(_det_title)

	_det_hero = Label.new()
	_det_hero.add_theme_font_size_override("font_size", 13)
	_det_hero.add_theme_color_override("font_color", Color(0.55, 0.88, 0.96))
	rv.add_child(_det_hero)

	_det_region = Label.new()
	_det_region.add_theme_font_size_override("font_size", 12)
	_det_region.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
	rv.add_child(_det_region)

	_det_status = Label.new()
	_det_status.add_theme_font_size_override("font_size", 13)
	rv.add_child(_det_status)

	_det_summary = RichTextLabel.new()
	_det_summary.fit_content = true
	_det_summary.custom_minimum_size = Vector2(0, 62)
	_det_summary.add_theme_font_size_override("normal_font_size", 13)
	_det_summary.add_theme_color_override("default_color", Color(0.88, 0.88, 0.84))
	rv.add_child(_det_summary)

	var oh := Label.new()
	oh.text = "CHAPTER OBJECTIVES"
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

	_launch_btn = Button.new()
	_launch_btn.text = "Launch Chapter"
	_launch_btn.custom_minimum_size = Vector2(0, 44)
	_launch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_launch_btn, true)
	_launch_btn.pressed.connect(_on_launch)
	act_row.add_child(_launch_btn)

	_map_btn = Button.new()
	_map_btn.text = "Locate on Atlas ->"
	_map_btn.custom_minimum_size = Vector2(160, 44)
	UiTheme.style_button(_map_btn)
	_map_btn.pressed.connect(_on_locate)
	act_row.add_child(_map_btn)

	_rebuild_filters()
	_rebuild_list()
	_select_chapter(_selected_chapter_id)


func _rebuild_filters() -> void:
	for c in _filter_row.get_children():
		_filter_row.remove_child(c)
		c.queue_free()
	var tabs := [["all", "All Perspectives"]]
	for hid in CharacterDatabase.ROSTER_ORDER:
		var hd := CharacterDatabase.get_character(hid)
		tabs.append([hid, str(hd["name"])])
	for spec in tabs:
		var b := Button.new()
		b.text = spec[1]
		UiTheme.style_button(b, _hero_filter == spec[0])
		var cap: String = spec[0]
		b.pressed.connect(func():
			_hero_filter = cap
			_rebuild_filters()
			_rebuild_list()
		)
		_filter_row.add_child(b)


func _rebuild_list() -> void:
	for c in _list_box.get_children():
		_list_box.remove_child(c)
		c.queue_free()
	var prof := _profile()
	var completed: Array = prof.get("completed_levels", [])
	for ch in ProgressionDatabase.CAMPAIGN_CHAPTERS:
		if _hero_filter != "all" and str(ch["hero_id"]) != _hero_filter:
			continue
		var unlocked := ProgressionDatabase.is_chapter_unlocked(ch, prof)
		var comp_l: Array[String] = []
		for lv in completed:
			comp_l.append(str(lv).to_lower().replace(" ", "_"))
		var is_done := str(ch["level_key"]).to_lower() in comp_l
		var status := "COMPLETED" if is_done else ("AVAILABLE" if unlocked else "LOCKED")
		var hd := CharacterDatabase.get_character(str(ch["hero_id"]))
		var reg := WorldMapData.get_region(str(ch["region_id"]))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 68)
		btn.text = "%s   [%s]\nHero: %s  •  Region: %s" % [str(ch["title"]), status, str(hd["name"]), str(reg.get("name", ""))]
		UiTheme.style_button(btn, _selected_chapter_id == str(ch["id"]))
		if not unlocked and not is_done:
			btn.add_theme_color_override("font_color", Color(0.54, 0.56, 0.64))
		elif is_done:
			btn.add_theme_color_override("font_color", Color(0.46, 0.90, 0.64))
		var cap_id := str(ch["id"])
		btn.pressed.connect(func(): _select_chapter(cap_id))
		_list_box.add_child(btn)


func _select_chapter(cid: String) -> void:
	_selected_chapter_id = cid
	var ch := {}
	for c in ProgressionDatabase.CAMPAIGN_CHAPTERS:
		if str(c["id"]) == cid:
			ch = c
			break
	if ch.is_empty():
		ch = ProgressionDatabase.CAMPAIGN_CHAPTERS[0]
		_selected_chapter_id = str(ch["id"])

	var prof := _profile()
	var completed: Array = prof.get("completed_levels", [])
	var unlocked := ProgressionDatabase.is_chapter_unlocked(ch, prof)
	var is_done := str(ch["level_key"]) in completed
	var hd := CharacterDatabase.get_character(str(ch["hero_id"]))
	var reg := WorldMapData.get_region(str(ch["region_id"]))

	_det_title.text = str(ch["title"])
	_det_hero.text = "Perspective: %s  (%s)" % [str(hd["name"]), str(hd["title"])]
	_det_region.text = "Region: %s  •  Destination Stage: %s" % [str(reg.get("name", "")), str(ch["map_scene"])]
	if is_done:
		_det_status.text = "Status: COMPLETED (Replayable)"
		_det_status.add_theme_color_override("font_color", Color(0.46, 0.90, 0.64))
	elif unlocked:
		_det_status.text = "Status: AVAILABLE"
		_det_status.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	else:
		_det_status.text = "Status: LOCKED (Prerequisite: %s)" % ", ".join(ch.get("prereq", []))
		_det_status.add_theme_color_override("font_color", Color(0.88, 0.42, 0.42))

	_det_summary.text = str(ch["subtitle"])
	for c in _obj_box.get_children():
		_obj_box.remove_child(c)
		c.queue_free()
	for obj in ch.get("objectives", []):
		var ol := Label.new()
		ol.text = "•  " + str(obj)
		ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ol.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
		_obj_box.add_child(ol)

	_reward_lbl.text = "Rewards: +%d XP  •  +%d Dharma Coins" % [int(ch["reward_xp"]), int(ch["reward_dharma"])]
	_launch_btn.disabled = not unlocked and not is_done
	_launch_btn.text = "Replay Chapter" if is_done else ("Launch Chapter" if unlocked else "Chapter Locked")
	_rebuild_list()


func _on_launch() -> void:
	for c in ProgressionDatabase.CAMPAIGN_CHAPTERS:
		if str(c["id"]) == _selected_chapter_id:
			launch_campaign_requested.emit(str(c["map_scene"]), str(c["hero_id"]), str(c["destination_id"]))
			return


func _on_locate() -> void:
	for c in ProgressionDatabase.CAMPAIGN_CHAPTERS:
		if str(c["id"]) == _selected_chapter_id:
			open_world_map_requested.emit(str(c["destination_id"]))
			return


func _profile() -> Dictionary:
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.get("profile") is Dictionary:
		return gnode.profile
	return SaveManager.load_profile()
