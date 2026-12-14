class_name NearbyLootPanel
extends PanelContainer

## BGMI-style Compact Nearby Loot Panel.
## Displays nearby collectible containers & ground loot within reach,
## allowing item selection and [F] / click pickup without auto-looting everything.

signal pickup_requested(entry: Dictionary)

const _PAL := preload("res://scripts/ui/dharma_palette.gd")

var _list_box: VBoxContainer
var _status_lbl: Label
var _pickup_btn: Button
var _entries: Array[Dictionary] = []
var _selected_idx := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	offset_left = -368
	offset_right = -24
	offset_top = -165
	offset_bottom = 145
	clip_contents = true
	visible = false
	UiTheme.style_panel(self, Color(0.055, 0.065, 0.095, 0.90), _PAL.GOLD, 8)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pad.add_child(v)

	var hdr := Label.new()
	hdr.text = "NEARBY LOOT  [F] Pick Up"
	hdr.add_theme_font_size_override("font_size", 13)
	hdr.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	v.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_box)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color(0.95, 0.45, 0.35))
	_status_lbl.visible = false
	v.add_child(_status_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	v.add_child(btn_row)

	_pickup_btn = Button.new()
	_pickup_btn.text = "F — Pick Up"
	_pickup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pickup_btn.custom_minimum_size = Vector2(0, 32)
	UiTheme.style_button(_pickup_btn, true)
	_pickup_btn.pressed.connect(trigger_selected_pickup)
	btn_row.add_child(_pickup_btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(72, 32)
	UiTheme.style_button(close_btn, false)
	close_btn.pressed.connect(func(): visible = false)
	btn_row.add_child(close_btn)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _entries.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_UP:
			_selected_idx = posmod(_selected_idx - 1, _entries.size())
			_rebuild_list()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_DOWN:
			_selected_idx = posmod(_selected_idx + 1, _entries.size())
			_rebuild_list()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			trigger_selected_pickup()
			get_viewport().set_input_as_handled()


func set_entries(entries: Array[Dictionary]) -> void:
	_entries = entries
	visible = not _entries.is_empty()
	if not visible:
		return
	_selected_idx = clampi(_selected_idx, 0, _entries.size() - 1)
	_rebuild_list()


func show_capacity_warning(msg: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.visible = true


func clear_warning() -> void:
	if _status_lbl != null:
		_status_lbl.visible = false


func trigger_selected_pickup() -> void:
	if _entries.is_empty() or _selected_idx < 0 or _selected_idx >= _entries.size():
		return
	clear_warning()
	pickup_requested.emit(_entries[_selected_idx])


func _rebuild_list() -> void:
	for ch in _list_box.get_children():
		ch.queue_free()
	for i in range(_entries.size()):
		var e: Dictionary = _entries[i]
		var idx := i
		var b := Button.new()
		var qty_txt := " x%d" % int(e.get("qty", 1)) if int(e.get("qty", 1)) > 1 else ""
		b.text = "%s%s  (%s)" % [str(e.get("label", "Supply")), qty_txt, str(e.get("cat", "Loot"))]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 30)
		UiTheme.style_button(b, idx == _selected_idx)
		b.pressed.connect(func():
			_selected_idx = idx
			_rebuild_list()
		)
		_list_box.add_child(b)
