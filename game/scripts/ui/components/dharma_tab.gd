class_name DharmaTabBar
extends Control

## Animated Horizontal Navigation Tab Bar with smooth sliding antique-gold/saffron underline.

signal tab_selected(tab_id: String)

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _DBTN := preload("res://scripts/ui/components/dharma_button.gd")

var _hbox: HBoxContainer
var _underline: ColorRect
var _buttons: Dictionary = {}
var active_tab_id := ""
var tab_min_width := 74


func _ready() -> void:
	custom_minimum_size = Vector2(0, 38)
	_hbox = HBoxContainer.new()
	_hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hbox.add_theme_constant_override("separation", 5)
	add_child(_hbox)

	_underline = ColorRect.new()
	_underline.color = _PAL.SAFFRON
	_underline.size = Vector2(60, 3)
	_underline.position = Vector2(0, 35)
	_underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_underline)


func _get_minimum_size() -> Vector2:
	if _hbox != null:
		var ms := _hbox.get_combined_minimum_size()
		return Vector2(ms.x, maxf(ms.y, 38.0))
	return custom_minimum_size


func set_tabs(tabs: Array, initial_id: String = "") -> void:
	for c in _hbox.get_children():
		_hbox.remove_child(c)
		c.queue_free()
	_buttons.clear()
	for spec in tabs:
		var tid: String = str(spec[0])
		var lbl: String = str(spec[1])
		var b := _DBTN.new()
		b.configure(lbl, false, _PAL.TYPE_CAPTION)
		b.custom_minimum_size = Vector2(tab_min_width, 32)
		var cap_id := tid
		b.pressed.connect(func():
			set_active_tab(cap_id, true)
			tab_selected.emit(cap_id)
		)
		_hbox.add_child(b)
		_buttons[tid] = b
	var min_w := maxf(0.0, float(tabs.size()) * float(tab_min_width) + float(maxi(0, tabs.size() - 1)) * 5.0)
	custom_minimum_size = Vector2(min_w, 38)
	if _underline != null:
		_underline.visible = (initial_id != "" and _buttons.has(initial_id))
	if initial_id != "":
		set_active_tab(initial_id, false)


func set_active_tab(tab_id: String, animate: bool = true) -> void:
	active_tab_id = tab_id
	for k in _buttons.keys():
		var b := _buttons[k] as _DBTN
		if b != null:
			b.set_selected_state(k == tab_id)
	if _underline != null:
		_underline.visible = _buttons.has(tab_id)
	if _buttons.has(tab_id):
		call_deferred("_move_underline", animate)


func _move_underline(animate: bool) -> void:
	if _underline == null or not _buttons.has(active_tab_id):
		return
	var b := _buttons[active_tab_id] as Control
	if b == null or not is_instance_valid(b):
		return
	var target_x := b.position.x + 6.0
	var target_w := maxf(24.0, b.size.x - 12.0)
	var target_y := size.y - 3.0
	_underline.position.y = target_y
	if not animate or not is_inside_tree():
		_underline.position.x = target_x
		_underline.size.x = target_w
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_underline, "position:x", target_x, 0.20).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_underline, "size:x", target_w, 0.20).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
