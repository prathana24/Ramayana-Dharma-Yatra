class_name ChipCounter
extends PanelContainer

## Header Counter Chip with procedural vector badge + animated integer count-up tween.

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _TF := preload("res://scripts/ui/dharma_theme_factory.gd")

var _glyph: _ChipIcon
var _lbl: Label
var _prefix := ""
var _displayed_val := 0
var _is_numeric := true


class _ChipIcon extends Control:
	var kind := "dharma"
	var col: Color = _PAL.GOLD

	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"hero":
				# Crown 3-spire icon
				var p := PackedVector2Array([c + Vector2(-6, 4), c + Vector2(-6, -3), c + Vector2(-2, 0), c + Vector2(0, -6), c + Vector2(2, 0), c + Vector2(6, -3), c + Vector2(6, 4)])
				draw_colored_polygon(p, col)
			"divya":
				# Diamond star relic
				var p := PackedVector2Array([c + Vector2(0, -6), c + Vector2(5, 0), c + Vector2(0, 6), c + Vector2(-5, 0)])
				draw_colored_polygon(p, col)
				draw_circle(c, 2.0, _PAL.PARCHMENT)
			_:
				# Chakra sun ring
				draw_circle(c, 3.0, col)
				draw_arc(c, 5.8, 0.0, TAU, 16, _PAL.SAFFRON, 1.5, true)


func setup_chip(kind: String, prefix_txt: String, accent: Color = _PAL.GOLD_BRIGHT) -> void:
	theme = _TF.get_theme()
	_prefix = prefix_txt
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.16, 0.92)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.72)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 10
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	add_theme_stylebox_override("panel", sb)

	if get_child_count() == 0:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		add_child(row)
		_glyph = _ChipIcon.new()
		_glyph.custom_minimum_size = Vector2(16, 16)
		row.add_child(_glyph)
		_lbl = Label.new()
		_lbl.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
		row.add_child(_lbl)

	_glyph.kind = kind
	_glyph.col = accent
	_glyph.queue_redraw()
	_lbl.add_theme_color_override("font_color", accent)


func set_text_value(txt: String) -> void:
	_is_numeric = false
	if _lbl != null:
		_lbl.text = "%s: %s" % [_prefix, txt] if _prefix != "" else txt


func set_numeric_value(val: int, animate: bool = true) -> void:
	_is_numeric = true
	if not animate or not is_inside_tree() or _displayed_val == val:
		_displayed_val = val
		if _lbl != null:
			_lbl.text = "%s: %d" % [_prefix, _displayed_val]
		return
	var start_v := _displayed_val
	_displayed_val = val
	var tw := create_tween()
	tw.tween_method(func(cur: float):
		if _lbl != null:
			_lbl.text = "%s: %d" % [_prefix, int(roundf(cur))]
	, float(start_v), float(val), 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
