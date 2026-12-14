class_name MissionJournalModal
extends Control

## In-Game [J] / Pause-Menu Mission Journal Overlay.
## Displays Active / Available, Completed, and Locked story & exploration missions,
## full stepped checklists, unlock requirements, and Track / Set Destination actions.

signal close_requested
signal track_mission_requested(mission_id: String)
signal destination_requested(landmark_id: String)

const _MM := preload("res://scripts/systems/mission_manager.gd")

var _filter := "active" # "active" | "completed" | "locked"
var _selected_id := ""

var _tab_btns: Dictionary = {}
var _list_box: VBoxContainer
var _title_lbl: Label
var _status_lbl: Label
var _summary_lbl: RichTextLabel
var _steps_box: VBoxContainer
var _reward_lbl: Label
var _track_btn: Button
var _dest_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.065, 0.92)
	add_child(bg)

	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 86
	frame.offset_right = -86
	frame.offset_top = 56
	frame.offset_bottom = -56
	UiTheme.style_panel(frame, UiTheme.BG_NAVY, UiTheme.GOLD_BORDER, 16)
	add_child(frame)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	frame.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_v.add_child(hdr)

	var title := Label.new()
	title.text = "MISSION JOURNAL  —  RAMAYANA CHRONICLE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	hdr.add_child(title)

	for tab_spec in [["active", "Active / Available"], ["completed", "Completed"], ["locked", "Locked"]]:
		var tid: String = tab_spec[0]
		var tb := Button.new()
		tb.text = str(tab_spec[1])
		tb.custom_minimum_size = Vector2(150, 34)
		UiTheme.style_button(tb, tid == _filter)
		tb.pressed.connect(func():
			_filter = tid
			_selected_id = ""
			refresh_journal()
		)
		hdr.add_child(tb)
		_tab_btns[tid] = tb

	var cls := Button.new()
	cls.text = "Close [J / Esc]"
	cls.custom_minimum_size = Vector2(126, 34)
	UiTheme.style_button(cls)
	cls.pressed.connect(func(): close_requested.emit())
	hdr.add_child(cls)

	# Body split
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	root_v.add_child(split)

	var left_p := PanelContainer.new()
	left_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_p.size_flags_stretch_ratio = 0.9
	UiTheme.style_panel(left_p, Color(0.06, 0.075, 0.11, 0.94), UiTheme.GOLD_BORDER, 10)
	split.add_child(left_p)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_p.add_child(sc)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	sc.add_child(_list_box)

	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.size_flags_stretch_ratio = 1.2
	UiTheme.style_panel(right_p, Color(0.065, 0.080, 0.115, 0.96), UiTheme.GOLD_BORDER, 12)
	split.add_child(right_p)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right_p.add_child(rv)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 21)
	_title_lbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_title_lbl)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 0.96))
	rv.add_child(_status_lbl)

	_summary_lbl = RichTextLabel.new()
	_summary_lbl.fit_content = true
	_summary_lbl.custom_minimum_size = Vector2(0, 56)
	_summary_lbl.add_theme_font_size_override("normal_font_size", 13)
	_summary_lbl.add_theme_color_override("default_color", Color(0.86, 0.88, 0.92))
	rv.add_child(_summary_lbl)

	var steps_hdr := Label.new()
	steps_hdr.text = "MISSION STEPS CHECKLIST:"
	steps_hdr.add_theme_font_size_override("font_size", 12)
	steps_hdr.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
	rv.add_child(steps_hdr)

	var ssc := ScrollContainer.new()
	ssc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(ssc)

	_steps_box = VBoxContainer.new()
	_steps_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steps_box.add_theme_constant_override("separation", 6)
	ssc.add_child(_steps_box)

	_reward_lbl = Label.new()
	_reward_lbl.add_theme_font_size_override("font_size", 13)
	_reward_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))
	rv.add_child(_reward_lbl)

	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 10)
	rv.add_child(act)

	_track_btn = Button.new()
	_track_btn.text = "Track Mission"
	_track_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_track_btn, true)
	_track_btn.pressed.connect(_on_track_pressed)
	act.add_child(_track_btn)

	_dest_btn = Button.new()
	_dest_btn.text = "Set Current Step Destination"
	_dest_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(_dest_btn)
	_dest_btn.pressed.connect(_on_dest_pressed)
	act.add_child(_dest_btn)

	refresh_journal()


func refresh_journal() -> void:
	for k in _tab_btns.keys():
		UiTheme.style_button(_tab_btns[k], k == _filter)

	for c in _list_box.get_children():
		c.queue_free()

	var mm := get_node_or_null("/root/MissionManager")
	var active_mid := str(mm.get("active_mission_id")) if mm != null else "m_ayodhya_blessing"
	var first_id := ""

	for m in _MM.STEPPED_MISSIONS:
		var mid := str(m["id"])
		var st: Dictionary = mm.get_mission_state(mid) if mm != null else {"status": "available", "step_index": 0}
		var status_s := str(st.get("status", "locked"))
		var matches := false
		if _filter == "active":
			matches = status_s in ["active", "available"]
		elif _filter == "completed":
			matches = status_s == "completed"
		else:
			matches = status_s == "locked"
		if not matches:
			continue

		if first_id == "":
			first_id = mid
		var steps: Array = m.get("steps", [])
		var sidx := int(st.get("step_index", 0))
		var badge := " [TRACKING]" if mid == active_mid else (" [DONE]" if status_s == "completed" else (" [LOCKED]" if status_s == "locked" else ""))
		var b := Button.new()
		b.text = "%s%s\n%s  •  Step %d/%d" % [
			str(m["title"]), badge, str(m.get("category", "Main")), mini(sidx + (1 if status_s == "completed" else 1), steps.size()), steps.size()
		]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 12)
		UiTheme.style_button(b, mid == _selected_id or (_selected_id == "" and mid == active_mid))
		var cap_id := mid
		b.pressed.connect(func():
			_selected_id = cap_id
			refresh_journal()
		)
		_list_box.add_child(b)

	if _selected_id == "":
		_selected_id = active_mid if (_filter == "active" and active_mid != "") else first_id
	_populate_detail(_selected_id)


func _populate_detail(mid: String) -> void:
	for c in _steps_box.get_children():
		c.queue_free()
	var m := _MM.get_mission_def(mid)
	if m.is_empty():
		_title_lbl.text = "No Missions in Category"
		_status_lbl.text = ""
		_summary_lbl.text = "Switch tabs above to inspect active, completed, or locked chronicles."
		_reward_lbl.text = ""
		_track_btn.disabled = true
		_dest_btn.disabled = true
		return

	var mm := get_node_or_null("/root/MissionManager")
	var st: Dictionary = mm.get_mission_state(mid) if mm != null else {"status": "available", "step_index": 0, "step_progress": 0}
	var status_s := str(st.get("status", "locked"))
	var active_mid := str(mm.get("active_mission_id")) if mm != null else ""

	_title_lbl.text = str(m["title"])
	_status_lbl.text = "Hero: %s  |  Timeline Chapter %d  |  Status: %s" % [
		str(m.get("hero_id", "rama")).capitalize(),
		int(m.get("timeline", 1)),
		"CURRENTLY TRACKED" if mid == active_mid else status_s.to_upper(),
	]

	if status_s == "locked":
		var prereq_names: Array[String] = []
		for pid in m.get("prereq", []):
			var pdef := _MM.get_mission_def(str(pid))
			prereq_names.append(str(pdef.get("title", pid)))
		_summary_lbl.text = "Locked Chronicle — Complete prerequisite mission first:\nRequires: %s" % ", ".join(prereq_names)
		var lock_l := Label.new()
		lock_l.text = "Steps remain sealed until %s is completed." % ", ".join(prereq_names)
		lock_l.add_theme_color_override("font_color", Color(0.75, 0.72, 0.68))
		_steps_box.add_child(lock_l)
		_track_btn.disabled = true
		_dest_btn.disabled = true
	else:
		_summary_lbl.text = str(m.get("summary", ""))
		var steps: Array = m.get("steps", [])
		var sidx := int(st.get("step_index", 0))
		var sprog := int(st.get("step_progress", 0))
		for i in range(steps.size()):
			var step: Dictionary = steps[i]
			var done := (status_s == "completed") or (i < sidx)
			var is_cur := (status_s != "completed") and (i == sidx)
			var prefix := "[✓] " if done else ("[▶] " if is_cur else "[ ] ")
			var slbl := Label.new()
			var req := int(step.get("required_count", 1))
			var txt := prefix + str(step.get("text", ""))
			if is_cur and req > 1:
				txt += " (%d/%d)" % [mini(sprog, req), req]
			slbl.text = txt
			slbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			slbl.add_theme_font_size_override("font_size", 13)
			if done:
				slbl.add_theme_color_override("font_color", Color(0.48, 0.90, 0.56))
			elif is_cur:
				slbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
			else:
				slbl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.78))
			_steps_box.add_child(slbl)
		_track_btn.disabled = (status_s == "completed" or mid == active_mid)
		_dest_btn.disabled = (status_s == "completed")

	_reward_lbl.text = "Rewards: +%d XP  •  +%d Dharma Coins%s" % [
		int(m.get("reward_xp", 0)),
		int(m.get("reward_dharma", 0)),
		("  •  Unlocks " + str(m.get("unlock_item", ""))) if str(m.get("unlock_item", "")) != "" else "",
	]


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_J or event.keycode == KEY_ESCAPE:
			close_requested.emit()
			get_viewport().set_input_as_handled()


func _on_track_pressed() -> void:
	if _selected_id == "":
		return
	var mm := get_node_or_null("/root/MissionManager")
	if mm != null and mm.set_active_mission(_selected_id):
		track_mission_requested.emit(_selected_id)
		refresh_journal()


func _on_dest_pressed() -> void:
	var mm := get_node_or_null("/root/MissionManager")
	if mm == null or _selected_id == "":
		return
	var st_def: Dictionary = mm.get_current_step(_selected_id)
	var lm_id := str(st_def.get("landmark_id", ""))
	if lm_id != "":
		var gm := get_node_or_null("/root/Game")
		if gm != null and gm.get("profile") is Dictionary:
			gm.profile["active_destination"] = lm_id
			SaveManager.save_profile(gm.profile)
		destination_requested.emit(lm_id)
