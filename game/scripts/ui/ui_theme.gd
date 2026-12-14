class_name UiTheme
extends RefCounted

## AAA Dark Charcoal / Deep Navy & Muted Gold UI Theme helpers for Ramayana: Dharma Yatra.

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _TF := preload("res://scripts/ui/dharma_theme_factory.gd")

const BG_CHARCOAL := Color(0.055, 0.075, 0.165, 0.90)
const BG_NAVY := Color(0.082, 0.106, 0.227, 0.92)
const GOLD_MUTED := Color(0.831, 0.686, 0.216, 1.0)
const GOLD_BRIGHT := Color(0.957, 0.827, 0.416, 1.0)
const GOLD_BORDER := Color(0.831, 0.686, 0.216, 0.72)
const TEXT_IVORY := Color(0.957, 0.914, 0.816, 1.0)
const TEXT_MUTED := Color(0.749, 0.718, 0.643, 1.0)


static func panel_style(bg: Color = BG_CHARCOAL, border: Color = GOLD_BORDER, radius: int = 8, pad: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


static func style_panel(p: PanelContainer, bg: Color = BG_CHARCOAL, border: Color = GOLD_BORDER, pad: int = 18) -> void:
	p.add_theme_stylebox_override("panel", panel_style(bg, border, 8, pad))


static func style_button(btn: Button, primary: bool = false) -> void:
	var normal := StyleBoxFlat.new()
	var hover := StyleBoxFlat.new()
	var pressed := StyleBoxFlat.new()
	var disabled := StyleBoxFlat.new()
	for sb in [normal, hover, pressed, disabled]:
		sb.set_corner_radius_all(6)
		sb.set_border_width_all(1)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8

	if primary:
		normal.bg_color = Color(0.74, 0.57, 0.24, 0.96)
		normal.border_color = GOLD_BRIGHT
		hover.bg_color = Color(0.86, 0.68, 0.32, 1.0)
		hover.border_color = Color(1.0, 0.88, 0.56, 1.0)
		pressed.bg_color = Color(0.60, 0.45, 0.18, 1.0)
		pressed.border_color = GOLD_MUTED
		btn.add_theme_color_override("font_color", Color(0.06, 0.07, 0.09))
		btn.add_theme_color_override("font_hover_color", Color(0.04, 0.05, 0.07))
		btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.05, 0.07))
		btn.add_theme_font_size_override("font_size", 20)
	else:
		normal.bg_color = Color(0.09, 0.11, 0.16, 0.88)
		normal.border_color = Color(0.55, 0.44, 0.24, 0.45)
		hover.bg_color = Color(0.14, 0.17, 0.24, 0.96)
		hover.border_color = GOLD_MUTED
		pressed.bg_color = Color(0.06, 0.08, 0.12, 0.96)
		pressed.border_color = GOLD_BRIGHT
		btn.add_theme_color_override("font_color", TEXT_IVORY)
		btn.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
		btn.add_theme_font_size_override("font_size", 16)

	disabled.bg_color = Color(0.07, 0.08, 0.10, 0.55)
	disabled.border_color = Color(0.3, 0.3, 0.35, 0.3)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_progress(bar: ProgressBar, fill_col: Color = GOLD_BRIGHT) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.10, 0.14, 0.92)
	bg.border_color = Color(0.55, 0.44, 0.24, 0.45)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


static func style_nav_active(btn: Button, active: bool) -> void:
	if not active:
		style_button(btn, false)
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.24, 0.19, 0.09, 0.96)
	sb.border_color = GOLD_BRIGHT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_color_override("font_color", GOLD_BRIGHT)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.55))
	btn.add_theme_font_size_override("font_size", 16)


static var _cached_hud_theme: Theme = null


static func build_hud_theme() -> Theme:
	if _cached_hud_theme != null:
		return _cached_hud_theme
	var t := _TF.get_theme().duplicate() as Theme
	t.set_color("font_outline_color", "Label", Color(0.03, 0.04, 0.09, 0.95))
	t.set_constant("outline_size", "Label", 6)
	t.set_font_size("font_size", "Label", _PAL.TYPE_BODY)
	_cached_hud_theme = t
	return t
