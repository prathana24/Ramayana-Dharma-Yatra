class_name DharmaThemeFactory
extends RefCounted

## Builds & manages the single unified Godot Theme (`res://assets/ui/ui_theme_dharma.tres`).
## Zero default Godot grey widgets anywhere; slim gold scrollbars, tooltips, panels, focus rings & type scale.

const THEME_PATH := "res://assets/ui/ui_theme_dharma.tres"
const _PAL := preload("res://scripts/ui/dharma_palette.gd")

static var _cached_theme: Theme = null


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	if ResourceLoader.exists(THEME_PATH):
		var loaded := ResourceLoader.load(THEME_PATH)
		if loaded is Theme:
			_cached_theme = loaded as Theme
			_apply_runtime_fonts(_cached_theme)
			return _cached_theme
	_cached_theme = build_theme()
	return _cached_theme


static func _apply_runtime_fonts(t: Theme) -> void:
	var body_f: Font = _PAL.get_body_font()
	var title_f: Font = _PAL.get_title_font()
	t.default_font = body_f
	t.set_font("font", "Label", body_f)
	t.set_font("font", "Button", body_f)
	t.set_font("normal_font", "RichTextLabel", body_f)
	t.set_font("bold_font", "RichTextLabel", title_f)
	t.set_font("font", "TooltipLabel", body_f)


static func build_theme(save_to_disk: bool = true) -> Theme:
	var t := Theme.new()
	var body_f: Font = _PAL.get_body_font()
	var title_f: Font = _PAL.get_title_font()
	t.default_font = body_f
	t.default_font_size = _PAL.TYPE_BODY

	# PanelContainer (midnight indigo translucent, crisp 1px antique gold border)
	t.set_stylebox("panel", "PanelContainer", make_panel_style())

	# Label & RichTextLabel (Parchment high-contrast >= 4.5:1)
	t.set_color("font_color", "Label", _PAL.PARCHMENT)
	t.set_color("font_outline_color", "Label", Color(0.03, 0.04, 0.09, 0.92))
	t.set_constant("outline_size", "Label", 2)
	t.set_font("font", "Label", body_f)
	t.set_font_size("font_size", "Label", _PAL.TYPE_BODY)

	t.set_color("default_color", "RichTextLabel", _PAL.PARCHMENT)
	t.set_font("normal_font", "RichTextLabel", body_f)
	t.set_font("bold_font", "RichTextLabel", title_f)
	t.set_font_size("normal_font_size", "RichTextLabel", _PAL.TYPE_BODY)
	t.set_font_size("bold_font_size", "RichTextLabel", _PAL.TYPE_ITEM_NAME)

	# Button states (midnight indigo -> saffron/gold hover glow, focus ring, press-down)
	t.set_stylebox("normal", "Button", _btn_box(_PAL.INDIGO_ELEVATED, Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.55), 1, 6))
	t.set_stylebox("hover", "Button", _btn_box(Color(0.14, 0.17, 0.34, 0.98), _PAL.SAFFRON, 2, 6))
	t.set_stylebox("pressed", "Button", _btn_box(Color(0.06, 0.08, 0.18, 0.98), _PAL.GOLD_BRIGHT, 2, 6))
	t.set_stylebox("focus", "Button", _btn_box(Color(0.12, 0.15, 0.30, 0.98), _PAL.GOLD_BRIGHT, 2, 6))
	t.set_stylebox("disabled", "Button", _btn_box(Color(0.06, 0.07, 0.13, 0.55), Color(0.42, 0.42, 0.48, 0.25), 1, 6))
	t.set_color("font_color", "Button", _PAL.PARCHMENT)
	t.set_color("font_hover_color", "Button", _PAL.GOLD_BRIGHT)
	t.set_color("font_pressed_color", "Button", _PAL.SAFFRON)
	t.set_color("font_focus_color", "Button", _PAL.GOLD_BRIGHT)
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.56, 0.62, 0.65))
	t.set_font("font", "Button", body_f)
	t.set_font_size("font_size", "Button", _PAL.TYPE_BODY)

	# ProgressBar / StatBar styling
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0.04, 0.06, 0.14, 0.94)
	pbg.border_color = Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.38)
	pbg.set_border_width_all(1)
	pbg.set_corner_radius_all(4)
	var pfill := StyleBoxFlat.new()
	pfill.bg_color = _PAL.RIVER_TEAL
	pfill.set_corner_radius_all(4)
	t.set_stylebox("background", "ProgressBar", pbg)
	t.set_stylebox("fill", "ProgressBar", pfill)

	# Slim Themed Scrollbar with Antique Gold Handle (no default Godot grey!)
	var s_track := StyleBoxFlat.new()
	s_track.bg_color = Color(0.04, 0.05, 0.12, 0.65)
	s_track.set_corner_radius_all(4)
	s_track.content_margin_left = 4
	s_track.content_margin_right = 4
	var s_grab := StyleBoxFlat.new()
	s_grab.bg_color = Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.72)
	s_grab.set_corner_radius_all(4)
	var s_grab_hi := StyleBoxFlat.new()
	s_grab_hi.bg_color = _PAL.SAFFRON
	s_grab_hi.set_corner_radius_all(4)
	for sb_type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb_type, s_track)
		t.set_stylebox("grabber", sb_type, s_grab)
		t.set_stylebox("grabber_highlight", sb_type, s_grab_hi)
		t.set_stylebox("grabber_pressed", sb_type, s_grab_hi)

	# Tooltip Styling
	t.set_stylebox("panel", "TooltipPanel", make_panel_style(Color(0.04, 0.06, 0.14, 0.97), _PAL.GOLD, 6, 10))
	t.set_color("font_color", "TooltipLabel", _PAL.PARCHMENT)
	t.set_font("font", "TooltipLabel", body_f)
	t.set_font_size("font_size", "TooltipLabel", _PAL.TYPE_CAPTION)

	if save_to_disk and Engine.is_editor_hint() == false:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui"))
		ResourceSaver.save(t, THEME_PATH)
	_cached_theme = t
	return t


static func make_panel_style(bg: Color = _PAL.INDIGO_PANEL, border: Color = _PAL.GOLD, radius: int = 8, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(border.r, border.g, border.b, 0.72)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(border.r, border.g, border.b, 0.10)
	sb.shadow_size = 6
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


static func _btn_box(bg: Color, border: Color, bw: int, r: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(r)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb
