class_name AchievementsPage
extends Control

## Full-Screen Achievements & Sacred Titles Gallery.
## Features category tabs (All / Exploration / Combat / Mounts / Campaign),
## live refresh via AchievementManager signals, locked vs unlocked states, timestamps & progress bars.

const _AM := preload("res://scripts/systems/achievement_manager.gd")

var _cat := "All"
var _grid: GridContainer
var _summary_lbl: Label
var _overall_pb: ProgressBar
var _tab_row: HBoxContainer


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

	var vroot := VBoxContainer.new()
	vroot.add_theme_constant_override("separation", 12)
	margin.add_child(vroot)

	var hdr_box := PanelContainer.new()
	UiTheme.style_panel(hdr_box, Color(0.08, 0.092, 0.138, 0.96), UiTheme.GOLD_BORDER, 4)
	vroot.add_child(hdr_box)
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 18)
	hm.add_theme_constant_override("margin_right", 18)
	hm.add_theme_constant_override("margin_top", 12)
	hm.add_theme_constant_override("margin_bottom", 12)
	hdr_box.add_child(hm)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	hm.add_child(hv)

	_summary_lbl = Label.new()
	_summary_lbl.add_theme_font_size_override("font_size", 16)
	_summary_lbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	hv.add_child(_summary_lbl)

	_overall_pb = ProgressBar.new()
	_overall_pb.custom_minimum_size = Vector2(0, 12)
	_overall_pb.show_percentage = false
	hv.add_child(_overall_pb)

	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 8)
	vroot.add_child(_tab_row)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vroot.add_child(sc)

	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	sc.add_child(_grid)

	var am := get_node_or_null("/root/AchievementManager")
	if am != null and not am.achievements_changed.is_connected(refresh_achievements):
		am.achievements_changed.connect(refresh_achievements)

	refresh_achievements()


func refresh_achievements() -> void:
	for c in _tab_row.get_children():
		_tab_row.remove_child(c)
		c.queue_free()
	for cat_name in ["All", "Exploration", "Combat", "Mounts", "Campaign"]:
		var b := Button.new()
		b.text = cat_name
		b.custom_minimum_size = Vector2(118, 32)
		UiTheme.style_button(b, cat_name == _cat)
		var captured: String = str(cat_name)
		b.pressed.connect(func():
			_cat = captured
			refresh_achievements()
		)
		_tab_row.add_child(b)

	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()

	var gnode := get_node_or_null("/root/Game")
	var prof: Dictionary = gnode.get("profile") if (gnode != null and gnode.get("profile") is Dictionary) else SaveManager.load_profile()
	var am := get_node_or_null("/root/AchievementManager")
	var evaluator := am if (am != null and am.has_method("evaluate_progress")) else _AM.new()

	var unlocked_cnt := 0
	var total_cnt := _AM.ACHIEVEMENT_DEFS.size()
	for a in _AM.ACHIEVEMENT_DEFS:
		if bool(evaluator.evaluate_progress(a, prof)["unlocked"]):
			unlocked_cnt += 1

	var pct := int(roundf((float(unlocked_cnt) / maxf(1.0, float(total_cnt))) * 100.0))
	_summary_lbl.text = "SACRED MILESTONES UNLOCKED: %d / %d (%d%%)   •   Earned Titles: %d" % [
		unlocked_cnt, total_cnt, pct, ProgressionDatabase.get_available_titles(prof).size()
	]
	_overall_pb.max_value = float(total_cnt)
	_overall_pb.value = float(unlocked_cnt)

	for a in _AM.ACHIEVEMENT_DEFS:
		if _cat != "All" and str(a.get("category", "")) != _cat:
			continue
		var ev: Dictionary = evaluator.evaluate_progress(a, prof)
		var is_u := bool(ev["unlocked"])
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.style_panel(card, Color(0.095, 0.112, 0.158, 0.96) if is_u else Color(0.055, 0.062, 0.088, 0.88), UiTheme.GOLD_BRIGHT if is_u else Color(0.28, 0.30, 0.36, 0.72), 4)
		_grid.add_child(card)
		var cm := MarginContainer.new()
		cm.add_theme_constant_override("margin_left", 16)
		cm.add_theme_constant_override("margin_right", 16)
		cm.add_theme_constant_override("margin_top", 12)
		cm.add_theme_constant_override("margin_bottom", 12)
		card.add_child(cm)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 5)
		cm.add_child(cv)

		var tl := Label.new()
		tl.text = "[%s] %s  —  %s" % [str(a.get("category", "")), str(a["title"]), "UNLOCKED" if is_u else "LOCKED"]
		tl.add_theme_font_size_override("font_size", 15)
		tl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT if is_u else Color(0.58, 0.62, 0.68))
		cv.add_child(tl)

		var dl := Label.new()
		dl.text = str(a["description"])
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_color_override("font_color", UiTheme.TEXT_IVORY if is_u else Color(0.72, 0.75, 0.80))
		cv.add_child(dl)

		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(0, 10)
		pb.max_value = maxf(1.0, float(ev["target"]))
		pb.value = float(ev["current"])
		pb.show_percentage = false
		cv.add_child(pb)

		var meta := Label.new()
		var stamp := str(ev.get("unlocked_at", ""))
		var ts_txt := ("  •  Unlocked: %s" % stamp) if (is_u and stamp != "") else ""
		meta.text = "Progress: %d / %d  •  Reward: +%d Dharma, +%d Divya, Title \"%s\"%s" % [
			int(ev["current"]), int(ev["target"]),
			int(a.get("reward_dharma", 50)), int(a.get("reward_divya", 1)),
			str(a.get("grant_title", "Seeker")), ts_txt
		]
		meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta.add_theme_font_size_override("font_size", 11)
		meta.add_theme_color_override("font_color", Color(0.64, 0.90, 0.72) if is_u else UiTheme.TEXT_MUTED)
		cv.add_child(meta)
