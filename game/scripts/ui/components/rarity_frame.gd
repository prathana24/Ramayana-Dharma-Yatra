class_name RarityFrame
extends Control

## Color-Blind Safe Rarity Backdrop & Frame:
## Draws vertical rarity gradient, soft outer glow, metallic border, and a distinct corner gem polygon per rarity
## (Common=Circle, Rare=Diamond, Epic=Triangle, Divine=Hexagon, Mythic=Star).

const _PAL := preload("res://scripts/ui/dharma_palette.gd")

var rarity := "Common"
var is_selected := false
var is_equipped := false
var is_hovered := false


func configure(rarity_name: String, selected: bool = false, equipped: bool = false) -> void:
	rarity = rarity_name
	is_selected = selected
	is_equipped = equipped
	queue_redraw()


func _draw() -> void:
	if size.x < 12.0 or size.y < 12.0:
		return
	var spec: Dictionary = _PAL.get_rarity_spec(rarity)
	var rcol: Color = spec["color"]
	var top_col: Color = spec["bg_top"]
	var bot_col: Color = spec["bg_bot"]
	var shape_id := str(spec.get("shape", "circle"))

	# Soft outer aura when selected or hovered
	if is_selected or is_hovered:
		var glow_col := Color(_PAL.GOLD_BRIGHT.r, _PAL.GOLD_BRIGHT.g, _PAL.GOLD_BRIGHT.b, 0.24 if is_selected else 0.16)
		draw_rect(Rect2(-2.0, -2.0, size.x + 4.0, size.y + 4.0), glow_col, false, 3.0)

	# Vertical rarity tint gradient
	var pts := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	var cols := PackedColorArray([top_col, top_col, bot_col, bot_col])
	draw_polygon(pts, cols)

	# Faint upper radial sheen band
	draw_rect(Rect2(2.0, 2.0, size.x - 4.0, size.y * 0.28), Color(rcol.r, rcol.g, rcol.b, 0.08), true)

	# Frame border (Gold emphasis when equipped/selected, else rarity color)
	var border_col := _PAL.GOLD_BRIGHT if is_selected else (_PAL.GOLD if is_equipped else Color(rcol.r, rcol.g, rcol.b, 0.85))
	var bw := 2.2 if (is_selected or is_equipped or is_hovered) else 1.4
	draw_rect(Rect2(0.5, 0.5, size.x - 1.0, size.y - 1.0), border_col, false, bw)

	# Inner hairline trim
	draw_rect(Rect2(3.5, 3.5, size.x - 7.0, size.y - 7.0), Color(rcol.r, rcol.g, rcol.b, 0.22), false, 1.0)

	# Corner color-blind-safe Rarity Gem at top-left (13, 13)
	var gc := Vector2(13.5, 13.5)
	_draw_gem_shape(gc, 5.5, shape_id, rcol)


func _draw_gem_shape(c: Vector2, rad: float, shape_id: String, col: Color) -> void:
	draw_circle(c, rad + 2.0, Color(0.03, 0.04, 0.10, 0.85))
	var outline := col.lightened(0.35)
	match shape_id:
		"diamond":
			var p := PackedVector2Array([c + Vector2(0, -rad), c + Vector2(rad, 0), c + Vector2(0, rad), c + Vector2(-rad, 0)])
			draw_colored_polygon(p, col)
			draw_polyline(p + PackedVector2Array([p[0]]), outline, 1.2, true)
		"triangle":
			var p := PackedVector2Array([c + Vector2(0, -rad), c + Vector2(rad * 0.92, rad * 0.8), c + Vector2(-rad * 0.92, rad * 0.8)])
			draw_colored_polygon(p, col)
			draw_polyline(p + PackedVector2Array([p[0]]), outline, 1.2, true)
		"hexagon":
			var p := PackedVector2Array()
			for i in range(6):
				var a := float(i) * (TAU / 6.0) - PI * 0.5
				p.append(c + Vector2(cos(a), sin(a)) * rad)
			draw_colored_polygon(p, col)
			draw_polyline(p + PackedVector2Array([p[0]]), outline, 1.2, true)
		"star":
			var p := PackedVector2Array()
			for i in range(10):
				var a := float(i) * (TAU / 10.0) - PI * 0.5
				var r := rad * 1.08 if (i % 2 == 0) else rad * 0.48
				p.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(p, col)
			draw_polyline(p + PackedVector2Array([p[0]]), outline, 1.2, true)
		_:
			draw_circle(c, rad * 0.88, col)
			draw_arc(c, rad * 0.88, 0.0, TAU, 16, outline, 1.2, true)
