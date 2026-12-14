class_name DharmaPanel
extends PanelContainer

## Translucent Midnight-Indigo Panel with antique gold rim, soft inner sheen & ornamental corners.

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _TF := preload("res://scripts/ui/dharma_theme_factory.gd")

var ornamental := true
var _corners: Control


class _CornerFiligree extends Control:
	var border_col: Color = _PAL.GOLD
	func _draw() -> void:
		if size.x < 24.0 or size.y < 24.0:
			return
		var clen := 13.0
		var inset := 3.5
		var c1 := Color(border_col.r, border_col.g, border_col.b, 0.90)
		var c_in := Color(_PAL.SAFFRON.r, _PAL.SAFFRON.g, _PAL.SAFFRON.b, 0.20)
		# Inner subtle hairline frame
		draw_rect(Rect2(inset, inset, size.x - inset * 2.0, size.y - inset * 2.0), c_in, false, 1.0)
		# Top-left L corner
		draw_polyline(PackedVector2Array([Vector2(1, clen), Vector2(1, 1), Vector2(clen, 1)]), c1, 2.0, true)
		# Top-right L corner
		draw_polyline(PackedVector2Array([Vector2(size.x - clen, 1), Vector2(size.x - 1, 1), Vector2(size.x - 1, clen)]), c1, 2.0, true)
		# Bottom-left L corner
		draw_polyline(PackedVector2Array([Vector2(1, size.y - clen), Vector2(1, size.y - 1), Vector2(clen, size.y - 1)]), c1, 2.0, true)
		# Bottom-right L corner
		draw_polyline(PackedVector2Array([Vector2(size.x - clen, size.y - 1), Vector2(size.x - 1, size.y - 1), Vector2(size.x - 1, size.y - clen)]), c1, 2.0, true)


func setup_style(bg: Color = _PAL.INDIGO_PANEL, border: Color = _PAL.GOLD, pad: int = 14, radius: int = 8) -> void:
	theme = _TF.get_theme()
	add_theme_stylebox_override("panel", _TF.make_panel_style(bg, border, radius, pad))
	if _corners != null and _corners is _CornerFiligree:
		(_corners as _CornerFiligree).border_col = border
		_corners.queue_redraw()


func _ready() -> void:
	theme = _TF.get_theme()
	add_theme_stylebox_override("panel", _TF.make_panel_style())
	if ornamental:
		_corners = _CornerFiligree.new()
		_corners.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_corners)


func animate_enter(delay_s: float = 0.0, slide_px: float = 12.0) -> void:
	modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.24).set_delay(delay_s).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var parent_is_container := (get_parent() is Container)
	if not parent_is_container and slide_px != 0.0:
		var orig_y := position.y
		position.y = orig_y + slide_px
		tw.tween_property(self, "position:y", orig_y, 0.26).set_delay(delay_s).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
