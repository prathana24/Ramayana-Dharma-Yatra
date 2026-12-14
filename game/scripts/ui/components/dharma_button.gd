class_name DharmaButton
extends Button

## Interactive Animated Dharma Button with Primary (Saffron/Gold) or Secondary (Indigo/Gold) style,
## hover glow + scale micro-feedback, press-down detent, focus ring & optional audio hooks.

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _TF := preload("res://scripts/ui/dharma_theme_factory.gd")

var is_primary := false
var is_active_tab := false
var _base_scale := Vector2.ONE
var _tweener: Tween


func configure(label_txt: String, primary: bool = false, font_size: int = _PAL.TYPE_BODY) -> void:
	text = label_txt
	is_primary = primary
	add_theme_font_size_override("font_size", font_size)
	if is_inside_tree():
		_apply_palette()


func set_selected_state(selected: bool) -> void:
	is_active_tab = selected
	if is_inside_tree():
		_apply_palette()


func _ready() -> void:
	theme = _TF.get_theme()
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pivot_offset = size * 0.5
	_apply_palette()
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	button_down.connect(_on_press_down)
	button_up.connect(_on_press_up)
	resized.connect(func(): pivot_offset = size * 0.5)


func _apply_palette() -> void:
	if is_primary:
		add_theme_stylebox_override("normal", _TF._btn_box(Color(0.86, 0.53, 0.16, 0.98), _PAL.GOLD_BRIGHT, 1, 6))
		add_theme_stylebox_override("hover", _TF._btn_box(Color(0.98, 0.62, 0.22, 1.0), Color("#FFE28A"), 2, 6))
		add_theme_stylebox_override("pressed", _TF._btn_box(Color(0.70, 0.42, 0.12, 1.0), _PAL.GOLD, 2, 6))
		add_theme_color_override("font_color", Color("#0B1026"))
		add_theme_color_override("font_hover_color", Color("#080C1C"))
		add_theme_color_override("font_pressed_color", Color("#080C1C"))
		add_theme_color_override("font_focus_color", Color("#080C1C"))
		add_theme_font_override("font", _PAL.get_title_font())
	elif is_active_tab:
		add_theme_stylebox_override("normal", _TF._btn_box(Color(0.16, 0.19, 0.36, 0.98), _PAL.GOLD, 2, 6))
		add_theme_stylebox_override("hover", _TF._btn_box(Color(0.20, 0.24, 0.44, 1.0), _PAL.SAFFRON, 2, 6))
		add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
		add_theme_color_override("font_hover_color", _PAL.PARCHMENT)
		add_theme_font_override("font", _PAL.get_body_font())
	else:
		add_theme_stylebox_override("normal", _TF._btn_box(_PAL.INDIGO_ELEVATED, Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.55), 1, 6))
		add_theme_stylebox_override("hover", _TF._btn_box(Color(0.14, 0.17, 0.34, 0.98), _PAL.SAFFRON, 2, 6))
		add_theme_color_override("font_color", _PAL.PARCHMENT)
		add_theme_color_override("font_hover_color", _PAL.GOLD_BRIGHT)
		add_theme_font_override("font", _PAL.get_body_font())


func _on_hover(inside: bool) -> void:
	if disabled:
		return
	if _tweener != null and _tweener.is_running():
		_tweener.kill()
	_tweener = create_tween()
	var tgt := _base_scale * (1.02 if inside else 1.0)
	_tweener.tween_property(self, "scale", tgt, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _on_press_down() -> void:
	if disabled:
		return
	scale = _base_scale * 0.97


func _on_press_up() -> void:
	if disabled:
		return
	scale = _base_scale * (1.02 if is_hovered() else 1.0)


func play_reject_shake() -> void:
	var orig_x := position.x
	var tw := create_tween()
	tw.tween_property(self, "position:x", orig_x - 6.0, 0.045)
	tw.tween_property(self, "position:x", orig_x + 6.0, 0.045)
	tw.tween_property(self, "position:x", orig_x - 3.0, 0.04)
	tw.tween_property(self, "position:x", orig_x, 0.04)
