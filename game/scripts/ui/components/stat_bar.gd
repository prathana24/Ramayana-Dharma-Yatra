class_name StatBar
extends HBoxContainer

## Labelled Stat Bar with crisp procedural vector glyph (ATK/DEF/SPD/DHARMA),
## animated bar fill, value label & optional signed compare delta (+8▲ / -4▼).

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _TF := preload("res://scripts/ui/dharma_theme_factory.gd")

var _glyph: _StatGlyph
var _name_lbl: Label
var _bar: ProgressBar
var _val_lbl: Label
var _diff_lbl: Label
var _stat_key := "ATK"


class _StatGlyph extends Control:
	var kind := "ATK"
	var col: Color = _PAL.GOLD

	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"ATK":
				# Crossed blade slash vector
				draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), col, 2.0, true)
				draw_line(c + Vector2(-3, 1), c + Vector2(-1, 3), _PAL.SAFFRON, 1.6, true)
			"DEF":
				# Shield outline polygon
				var s := PackedVector2Array([c + Vector2(-5, -5), c + Vector2(5, -5), c + Vector2(5, 1), c + Vector2(0, 6), c + Vector2(-5, 1)])
				draw_colored_polygon(s, Color(col.r, col.g, col.b, 0.28))
				draw_polyline(s + PackedVector2Array([s[0]]), col, 1.4, true)
			"SPD":
				# Swift twin chevrons
				draw_polyline(PackedVector2Array([c + Vector2(-5, -4), c + Vector2(0, 0), c + Vector2(-5, 4)]), col, 1.8, true)
				draw_polyline(PackedVector2Array([c + Vector2(0, -4), c + Vector2(5, 0), c + Vector2(0, 4)]), _PAL.RIVER_TEAL, 1.8, true)
			_:
				# Dharma sun chakra ring
				draw_circle(c, 3.2, col)
				draw_arc(c, 5.5, 0.0, TAU, 16, _PAL.SAFFRON, 1.3, true)


func _ready() -> void:
	theme = _TF.get_theme()
	add_theme_constant_override("separation", 5)
	alignment = BoxContainer.ALIGNMENT_CENTER

	_glyph = _StatGlyph.new()
	_glyph.custom_minimum_size = Vector2(14, 14)
	add_child(_glyph)

	_name_lbl = Label.new()
	_name_lbl.custom_minimum_size = Vector2(34, 0)
	_name_lbl.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	_name_lbl.add_theme_color_override("font_color", _PAL.PARCHMENT_MUTED)
	add_child(_name_lbl)

	_bar = ProgressBar.new()
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.custom_minimum_size = Vector2(36, 9)
	_bar.max_value = 40.0
	_bar.value = 0.0
	_bar.show_percentage = false
	add_child(_bar)

	_val_lbl = Label.new()
	_val_lbl.custom_minimum_size = Vector2(26, 0)
	_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_val_lbl.add_theme_font_size_override("font_size", _PAL.TYPE_STAT_NUM)
	_val_lbl.add_theme_color_override("font_color", _PAL.PARCHMENT)
	add_child(_val_lbl)

	_diff_lbl = Label.new()
	_diff_lbl.custom_minimum_size = Vector2(40, 0)
	_diff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_diff_lbl.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	_diff_lbl.visible = false
	add_child(_diff_lbl)


func set_stat(stat_key: String, val: int, max_val: float = 40.0, diff: int = 0, show_diff: bool = false) -> void:
	_stat_key = stat_key
	if _glyph != null:
		_glyph.kind = stat_key
		_glyph.col = _PAL.SAFFRON if stat_key == "ATK" else (_PAL.RIVER_TEAL if stat_key == "DEF" else (_PAL.GOLD_BRIGHT if stat_key == "DHARMA" else Color("#78C8FF")))
		_glyph.queue_redraw()
	if _name_lbl != null:
		_name_lbl.text = "DHA" if stat_key == "DHARMA" else stat_key
	if _val_lbl != null:
		_val_lbl.text = str(val)
	if _bar != null:
		_bar.max_value = maxf(1.0, max_val)
		var fill := StyleBoxFlat.new()
		fill.bg_color = _glyph.col if _glyph != null else _PAL.RIVER_TEAL
		fill.set_corner_radius_all(3)
		_bar.add_theme_stylebox_override("fill", fill)
		var target_v := clampf(float(val), 0.0, max_val)
		if is_inside_tree():
			var tw := create_tween()
			tw.tween_property(_bar, "value", target_v, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		else:
			_bar.value = target_v
	if _diff_lbl != null:
		_diff_lbl.visible = show_diff
		if diff > 0:
			_diff_lbl.text = "+%d ^" % diff
			_diff_lbl.add_theme_color_override("font_color", _PAL.STAT_POS)
		elif diff < 0:
			_diff_lbl.text = "%d v" % diff
			_diff_lbl.add_theme_color_override("font_color", _PAL.STAT_NEG)
		else:
			_diff_lbl.text = "0"
			_diff_lbl.add_theme_color_override("font_color", _PAL.PARCHMENT_MUTED)
