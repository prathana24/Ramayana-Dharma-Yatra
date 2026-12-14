class_name ProfilePage
extends Control

## Full-Screen Warrior Profile & Chronicle Screen.
## Bound cleanly to SaveManager profile & ProgressionDatabase statistics.

signal open_page_requested(page_id: String)

var _name_edit: LineEdit
var _title_opt: OptionButton


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.045, 0.052, 0.082, 1.0)
	add_child(bg)

	var prof := _profile()
	var gnode := get_node_or_null("/root/Game")
	var cid := str(gnode.get("selected_character") if gnode != null else prof.get("selected_character", "rama"))
	var cprof := CharacterDatabase.get_character(cid)
	var eq_slots := InventoryDatabase.get_equipped_slots(prof)
	var loadout_stats := InventoryDatabase.compute_loadout_totals(prof)
	var lvl := int(prof.get("level", 1))
	var xp := int(prof.get("xp", 0))
	var xp_next := maxi(1, int(prof.get("xp_next", 100)))
	var regions_explored: Array = prof.get("explored_regions", ["ayodhya"])
	var landmarks_disc: Array = prof.get("discovered_landmarks", [])
	var titles := ProgressionDatabase.get_available_titles(prof)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 68)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 14)
	margin.add_child(root_v)

	# 1. TOP HERO IDENTITY BANNER
	var banner := PanelContainer.new()
	UiTheme.style_panel(banner, Color(0.08, 0.095, 0.145, 0.96), UiTheme.GOLD_BORDER, 4)
	root_v.add_child(banner)

	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 20)
	bm.add_theme_constant_override("margin_right", 20)
	bm.add_theme_constant_override("margin_top", 14)
	bm.add_theme_constant_override("margin_bottom", 14)
	banner.add_child(bm)

	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 20)
	bm.add_child(bh)

	# Stylized Avatar Crest Panel
	var avatar := PanelContainer.new()
	avatar.custom_minimum_size = Vector2(96, 96)
	UiTheme.style_panel(avatar, Color(0.14, 0.12, 0.08), UiTheme.GOLD_BRIGHT, 4)
	bh.add_child(avatar)
	var av_lbl := Label.new()
	av_lbl.text = str(cprof.get("name", "Rama")).left(2).to_upper() + "\nLVL " + str(lvl)
	av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av_lbl.add_theme_font_size_override("font_size", 20)
	av_lbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	avatar.add_child(av_lbl)

	# Name + Title + XP Column
	var id_col := VBoxContainer.new()
	id_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_col.add_theme_constant_override("separation", 6)
	bh.add_child(id_col)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	id_col.add_child(name_row)

	var nl_lbl := Label.new()
	nl_lbl.text = "Warrior Name:"
	nl_lbl.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
	name_row.add_child(nl_lbl)

	_name_edit = LineEdit.new()
	_name_edit.text = str(prof.get("player_name", "Sri Rama"))
	_name_edit.custom_minimum_size = Vector2(220, 32)
	name_row.add_child(_name_edit)

	var save_name_btn := Button.new()
	save_name_btn.text = "Update Name"
	UiTheme.style_button(save_name_btn)
	save_name_btn.pressed.connect(func():
		var nt := _name_edit.text.strip_edges()
		if nt != "":
			prof["player_name"] = nt
			SaveManager.save_profile(prof)
	)
	name_row.add_child(save_name_btn)

	var ttl_lbl := Label.new()
	ttl_lbl.text = "Sacred Title:"
	ttl_lbl.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
	name_row.add_child(ttl_lbl)

	_title_opt = OptionButton.new()
	_title_opt.custom_minimum_size = Vector2(220, 32)
	var eq_t := str(prof.get("equipped_title", titles[0] if titles.size() > 0 else "Seeker of Dharma"))
	for i in range(titles.size()):
		_title_opt.add_item(titles[i], i)
		if titles[i] == eq_t:
			_title_opt.selected = i
	_title_opt.item_selected.connect(func(idx: int):
		prof["equipped_title"] = _title_opt.get_item_text(idx)
		SaveManager.save_profile(prof)
	)
	name_row.add_child(_title_opt)

	var xp_lbl := Label.new()
	xp_lbl.text = "Experience Level %d  •  %d / %d XP  •  Active Hero: %s (%s)" % [lvl, xp, xp_next, str(cprof.get("name", "Lord Rama")), str(cprof.get("title", ""))]
	xp_lbl.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	id_col.add_child(xp_lbl)

	var xp_bar := ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(0, 14)
	xp_bar.max_value = xp_next
	xp_bar.value = xp
	xp_bar.show_percentage = false
	UiTheme.style_progress(xp_bar, UiTheme.GOLD_BRIGHT)
	id_col.add_child(xp_bar)

	# Right Currency Column
	var cur_col := VBoxContainer.new()
	cur_col.custom_minimum_size = Vector2(210, 0)
	cur_col.add_theme_constant_override("separation", 6)
	bh.add_child(cur_col)
	for cspec in [
		["Dharma Coins", str(int(prof.get("currency", 250))), UiTheme.GOLD_BRIGHT],
		["Divya Tokens", str(int(prof.get("divya_tokens", 3))), Color(0.84, 0.62, 1.0)],
		["Campaigns Done", "%d / %d" % [(prof.get("completed_levels", []) as Array).size(), ProgressionDatabase.CAMPAIGN_CHAPTERS.size()], Color(0.46, 0.88, 0.68)],
	]:
		var cr := HBoxContainer.new()
		cur_col.add_child(cr)
		var l1 := Label.new()
		l1.text = cspec[0]
		l1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l1.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		cr.add_child(l1)
		var l2 := Label.new()
		l2.text = cspec[1]
		l2.add_theme_font_size_override("font_size", 15)
		l2.add_theme_color_override("font_color", cspec[2])
		cr.add_child(l2)

	# 2. MAIN THREE-COLUMN ANALYTICS & ROSTER BODY
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root_v.add_child(cols)

	# LEFT PANEL: Exploration & Combat Statistics + Achievements Preview
	var stat_panel := _make_card(cols, "CHRONICLE STATISTICS", 0.32)
	for stat_spec in [
		["Missions Completed", str(int(prof.get("missions_completed", 0)))],
		["Enemies Defeated", str(int(prof.get("enemies_defeated", 0)))],
		["Boss Victories", str(int(prof.get("bosses_defeated", 0)))],
		["Regions Explored", "%d / %d" % [regions_explored.size(), WorldMapData.REGIONS.size()]],
		["Landmarks Discovered", "%d / %d" % [landmarks_disc.size(), WorldMapData.LANDMARKS.size()]],
		["Unlocked Gear Items", str((prof.get("unlocked_items", []) as Array).size())],
		["Unlocked Titles", str(titles.size())],
	]:
		var row := HBoxContainer.new()
		stat_panel.add_child(row)
		var lk := Label.new()
		lk.text = stat_spec[0]
		lk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lk.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		row.add_child(lk)
		var lv := Label.new()
		lv.text = stat_spec[1]
		lv.add_theme_font_size_override("font_size", 14)
		lv.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
		row.add_child(lv)

	var reg_hdr := Label.new()
	reg_hdr.text = "\nDISCOVERED REGIONS"
	reg_hdr.add_theme_font_size_override("font_size", 12)
	reg_hdr.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
	stat_panel.add_child(reg_hdr)
	for reg in WorldMapData.REGIONS:
		var exp := str(reg["id"]) in regions_explored
		var rl := Label.new()
		rl.text = "%s  %s" % ["[EXPLORED]" if exp else "[UNDISCOVERED]", str(reg["name"])]
		rl.add_theme_font_size_override("font_size", 12)
		rl.add_theme_color_override("font_color", Color(0.46, 0.88, 0.64) if exp else Color(0.55, 0.58, 0.66))
		stat_panel.add_child(rl)

	var ach_btn := Button.new()
	ach_btn.text = "View All Achievements & Titles ->"
	UiTheme.style_button(ach_btn)
	ach_btn.pressed.connect(func(): open_page_requested.emit("ACHIEVEMENTS"))
	stat_panel.add_child(ach_btn)

	# CENTER PANEL: Playable Hero Collection & Per-Character Statistics
	var hero_panel := _make_card(cols, "PLAYABLE HERO ROSTER & STATS", 0.36)
	var cstats: Dictionary = prof.get("character_stats", {})
	for hid in CharacterDatabase.ROSTER_ORDER:
		var hd := CharacterDatabase.get_character(hid)
		var hs: Dictionary = cstats.get(hid, {})
		var box := PanelContainer.new()
		var is_sel: bool = (str(hid) == cid)
		UiTheme.style_panel(box, Color(0.11, 0.13, 0.18, 0.92), UiTheme.GOLD_BRIGHT if is_sel else UiTheme.GOLD_BORDER, 4)
		hero_panel.add_child(box)
		var b_in := MarginContainer.new()
		b_in.add_theme_constant_override("margin_left", 10)
		b_in.add_theme_constant_override("margin_right", 10)
		b_in.add_theme_constant_override("margin_top", 8)
		b_in.add_theme_constant_override("margin_bottom", 8)
		box.add_child(b_in)
		var bv := VBoxContainer.new()
		b_in.add_child(bv)
		var ht := Label.new()
		ht.text = "%s  %s" % [str(hd["name"]), "[ACTIVE HERO]" if is_sel else ""]
		ht.add_theme_font_size_override("font_size", 14)
		ht.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT if is_sel else UiTheme.TEXT_IVORY)
		bv.add_child(ht)
		var hs_lbl := Label.new()
		hs_lbl.text = "%s  •  Missions: %d  •  Vanquished: %d" % [str(hd["weapon"]), int(hs.get("missions", 0)), int(hs.get("defeated", 0))]
		hs_lbl.add_theme_font_size_override("font_size", 11)
		hs_lbl.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		bv.add_child(hs_lbl)

	# RIGHT PANEL: Active Hero Equipment Loadout & Quick Jump
	var eq_panel := _make_card(cols, "EQUIPPED GEAR LOADOUT", 0.32)
	for slot_spec in [
		["Outfit", "outfit"],
		["Weapon", "weapon"],
		["Crown", "crown"],
		["Armour", "armour"],
		["Ornament", "accessory"],
		["Sacred Relic", "relic"],
	]:
		var iid := str(eq_slots.get(slot_spec[1], ""))
		var item := InventoryDatabase.get_item(iid)
		var r := HBoxContainer.new()
		eq_panel.add_child(r)
		var sk := Label.new()
		sk.text = slot_spec[0] + ":"
		sk.custom_minimum_size = Vector2(96, 0)
		sk.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
		r.add_child(sk)
		var sv := Label.new()
		sv.text = str(item.get("name", "None Equipped"))
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_theme_color_override("font_color", InventoryDatabase.get_rarity_color(str(item.get("rarity", "Common"))))
		r.add_child(sv)

	var tot_lbl := Label.new()
	tot_lbl.text = "\nTotal Loadout Bonus:\nATK +%d   |   DEF +%d   |   SPD +%d   |   DHARMA +%d" % [
		int(loadout_stats["ATK"]), int(loadout_stats["DEF"]), int(loadout_stats["SPD"]), int(loadout_stats["DHARMA"])
	]
	tot_lbl.add_theme_font_size_override("font_size", 12)
	tot_lbl.add_theme_color_override("font_color", Color(0.54, 0.88, 0.96))
	eq_panel.add_child(tot_lbl)

	var inv_btn := Button.new()
	inv_btn.text = "Customize Gear in Inventory ->"
	UiTheme.style_button(inv_btn, true)
	inv_btn.pressed.connect(func(): open_page_requested.emit("INVENTORY"))
	eq_panel.add_child(inv_btn)

	var map_btn := Button.new()
	map_btn.text = "Inspect Unified World Map ->"
	UiTheme.style_button(map_btn)
	map_btn.pressed.connect(func(): open_page_requested.emit("WORLD_MAP"))
	eq_panel.add_child(map_btn)


func _make_card(parent: Control, heading: String, ratio: float) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_stretch_ratio = ratio
	UiTheme.style_panel(pc, Color(0.075, 0.088, 0.13, 0.94), UiTheme.GOLD_BORDER, 4)
	parent.add_child(pc)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_top", 14)
	m.add_theme_constant_override("margin_bottom", 14)
	pc.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var h := Label.new()
	h.text = heading
	h.add_theme_font_size_override("font_size", 14)
	h.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	v.add_child(h)
	return v


func _profile() -> Dictionary:
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.get("profile") is Dictionary:
		return gnode.profile
	return SaveManager.load_profile()
