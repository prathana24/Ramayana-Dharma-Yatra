class_name ItemTile
extends Button

## Royal Armoury Item Tile Component (Stage C P0-B).
## Combines RarityFrame (gradient + color-blind-safe corner gem), async 3D/procedural icon,
## strictly scaled Item Name + single key Stat chip, high-contrast "EQUIPPED" badge (no mustard fill),
## lock indicator with tooltip, hover lift/tilt, gold selection pulse, and equip/reject feedback.

signal item_clicked(item_id: String)

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _TF := preload("res://scripts/ui/dharma_theme_factory.gd")
const _IC := preload("res://scripts/ui/item_icon_cache.gd")
const _RF := preload("res://scripts/ui/components/rarity_frame.gd")

var item_id := ""
var item_data: Dictionary = {}
var is_unlocked := true
var is_equipped := false
var is_selected := false

var _visual_root: Control
var _frame: _RF
var _icon_rect: TextureRect
var _name_lbl: Label
var _stat_chip: PanelContainer
var _stat_glyph: _MiniStatGlyph
var _stat_lbl: Label
var _equipped_badge: PanelContainer
var _lock_overlay: ColorRect
var _lock_glyph: _LockGlyph
var _hover_tween: Tween
var _pulse_tween: Tween


class _MiniStatGlyph extends Control:
	var kind := "ATK"
	var col: Color = _PAL.GOLD_BRIGHT

	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"ATK":
				draw_line(c + Vector2(-4, 4), c + Vector2(4, -4), col, 1.8, true)
			"DEF":
				var s := PackedVector2Array([c + Vector2(-4, -4), c + Vector2(4, -4), c + Vector2(4, 1), c + Vector2(0, 5), c + Vector2(-4, 1)])
				draw_polyline(s + PackedVector2Array([s[0]]), col, 1.4, true)
			"SPD":
				draw_polyline(PackedVector2Array([c + Vector2(-4, -3), c + Vector2(1, 0), c + Vector2(-4, 3)]), col, 1.6, true)
			"HEAL":
				draw_line(c + Vector2(0, -4), c + Vector2(0, 4), col, 2.0, true)
				draw_line(c + Vector2(-4, 0), c + Vector2(4, 0), col, 2.0, true)
			_:
				draw_circle(c, 3.0, col)
				draw_arc(c, 4.8, 0.0, TAU, 14, _PAL.SAFFRON, 1.1, true)


class _CheckGlyph extends Control:
	func _draw() -> void:
		var c := size * 0.5
		draw_polyline(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(-1, 3), c + Vector2(4, -3)]), _PAL.STAT_POS, 2.0, true)


class _LockGlyph extends Control:
	func _draw() -> void:
		var c := size * 0.5
		draw_arc(c + Vector2(0, -3), 4.0, PI, TAU, 12, _PAL.GOLD, 1.8, true)
		draw_rect(Rect2(c + Vector2(-5.5, -1), Vector2(11, 8.5)), _PAL.INDIGO_DEEP, true)
		draw_rect(Rect2(c + Vector2(-5.5, -1), Vector2(11, 8.5)), _PAL.GOLD, false, 1.5)


func _ready() -> void:
	theme = _TF.get_theme()
	flat = true
	text = ""
	clip_contents = false
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(174, 186)

	# Clear built-in button backgrounds so RarityFrame owns visual surface
	var empty_sb := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(st, empty_sb)
	var foc := StyleBoxFlat.new()
	foc.draw_center = false
	foc.border_color = _PAL.SAFFRON
	foc.set_border_width_all(2)
	foc.set_corner_radius_all(6)
	add_theme_stylebox_override("focus", foc)

	_visual_root = Control.new()
	_visual_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_visual_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual_root)

	_frame = _RF.new()
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual_root.add_child(_frame)

	# Center upper stage for the item icon
	_icon_rect = TextureRect.new()
	_icon_rect.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_icon_rect.offset_left = 28
	_icon_rect.offset_right = -28
	_icon_rect.offset_top = 18
	_icon_rect.offset_bottom = 104
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual_root.add_child(_icon_rect)

	# Dark readable footer strip for item name & primary stat chip (contrast >= 4.5:1)
	var footer := PanelContainer.new()
	footer.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 4
	footer.offset_right = -4
	footer.offset_top = -74
	footer.offset_bottom = -4
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.043, 0.060, 0.145, 0.94)
	fsb.set_corner_radius_all(4)
	fsb.content_margin_left = 8
	fsb.content_margin_right = 8
	fsb.content_margin_top = 5
	fsb.content_margin_bottom = 5
	footer.add_theme_stylebox_override("panel", fsb)
	_visual_root.add_child(footer)

	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 3)
	fv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(fv)

	_name_lbl = Label.new()
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_lbl.clip_text = true
	_name_lbl.max_lines_visible = 2
	_name_lbl.custom_minimum_size = Vector2(0, 34)
	_name_lbl.add_theme_font_size_override("font_size", _PAL.TYPE_ITEM_NAME)
	_name_lbl.add_theme_color_override("font_color", _PAL.PARCHMENT)
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fv.add_child(_name_lbl)

	var chip_row := CenterContainer.new()
	chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fv.add_child(chip_row)

	_stat_chip = PanelContainer.new()
	_stat_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.08, 0.11, 0.24, 0.96)
	csb.border_color = Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.45)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(3)
	csb.content_margin_left = 7
	csb.content_margin_right = 7
	csb.content_margin_top = 2
	csb.content_margin_bottom = 2
	_stat_chip.add_theme_stylebox_override("panel", csb)
	chip_row.add_child(_stat_chip)

	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 4)
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_chip.add_child(sh)

	_stat_glyph = _MiniStatGlyph.new()
	_stat_glyph.custom_minimum_size = Vector2(12, 12)
	_stat_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh.add_child(_stat_glyph)

	_stat_lbl = Label.new()
	_stat_lbl.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	_stat_lbl.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	_stat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh.add_child(_stat_lbl)

	# Subtle high-contrast "EQUIPPED" ribbon badge (top-right, never washes out the tile)
	_equipped_badge = PanelContainer.new()
	_equipped_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_equipped_badge.offset_left = -88
	_equipped_badge.offset_right = -6
	_equipped_badge.offset_top = 6
	_equipped_badge.offset_bottom = 26
	_equipped_badge.visible = false
	_equipped_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var esb := StyleBoxFlat.new()
	esb.bg_color = Color(0.043, 0.062, 0.149, 0.96)
	esb.border_color = _PAL.GOLD_BRIGHT
	esb.set_border_width_all(1)
	esb.set_corner_radius_all(3)
	esb.content_margin_left = 5
	esb.content_margin_right = 5
	esb.content_margin_top = 1
	esb.content_margin_bottom = 1
	_equipped_badge.add_theme_stylebox_override("panel", esb)
	_visual_root.add_child(_equipped_badge)

	var eh := HBoxContainer.new()
	eh.add_theme_constant_override("separation", 3)
	eh.alignment = BoxContainer.ALIGNMENT_CENTER
	eh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_equipped_badge.add_child(eh)

	var chk := _CheckGlyph.new()
	chk.custom_minimum_size = Vector2(11, 11)
	chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eh.add_child(chk)

	var elbl := Label.new()
	elbl.text = "EQUIPPED"
	elbl.add_theme_font_size_override("font_size", 10)
	elbl.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	elbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eh.add_child(elbl)

	# Dim + Lock glyph overlay for locked wargear
	_lock_overlay = ColorRect.new()
	_lock_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lock_overlay.color = Color(0.03, 0.04, 0.09, 0.56)
	_lock_overlay.visible = false
	_lock_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual_root.add_child(_lock_overlay)

	_lock_glyph = _LockGlyph.new()
	_lock_glyph.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lock_glyph.offset_left = -24
	_lock_glyph.offset_right = -6
	_lock_glyph.offset_top = 6
	_lock_glyph.offset_bottom = 24
	_lock_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock_overlay.add_child(_lock_glyph)

	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))
	pressed.connect(func(): item_clicked.emit(item_id))
	resized.connect(_sync_pivots)

	if not item_data.is_empty():
		_apply_data()


func setup(item: Dictionary, unlocked: bool, equipped: bool, selected: bool) -> void:
	item_id = str(item.get("id", ""))
	item_data = item
	is_unlocked = unlocked
	is_equipped = equipped
	is_selected = selected
	if is_inside_tree():
		_apply_data()


func update_states(unlocked: bool, equipped: bool, selected: bool) -> void:
	is_unlocked = unlocked
	var prev_sel := is_selected
	is_equipped = equipped
	is_selected = selected
	if not is_inside_tree():
		return
	var rarity := str(item_data.get("rarity", "Common"))
	if _frame != null:
		_frame.configure(rarity, is_selected, is_equipped)
	if _equipped_badge != null:
		_equipped_badge.visible = is_equipped
	if _lock_overlay != null:
		_lock_overlay.visible = not is_unlocked
	if _name_lbl != null:
		_name_lbl.add_theme_color_override("font_color", _PAL.PARCHMENT if is_unlocked else _PAL.PARCHMENT_MUTED)
	if is_selected and not prev_sel:
		play_select_pulse()


func _apply_data() -> void:
	var rarity := str(item_data.get("rarity", "Common"))
	_frame.configure(rarity, is_selected, is_equipped)
	_name_lbl.text = str(item_data.get("name", item_id))
	_name_lbl.add_theme_color_override("font_color", _PAL.PARCHMENT if is_unlocked else _PAL.PARCHMENT_MUTED)
	_equipped_badge.visible = is_equipped
	_lock_overlay.visible = not is_unlocked

	# Compute single primary key stat cleanly
	var prim := _pick_primary_stat(item_data)
	_stat_glyph.kind = str(prim["kind"])
	_stat_glyph.col = prim["color"]
	_stat_glyph.queue_redraw()
	_stat_lbl.text = str(prim["label"])
	_stat_lbl.add_theme_color_override("font_color", prim["color"] if is_unlocked else _PAL.PARCHMENT_MUTED)

	if not is_unlocked:
		var hint := str(item_data.get("unlock_hint", "Advance further along the Ramayana campaign to unlock."))
		tooltip_text = "LOCKED: %s" % hint
	else:
		tooltip_text = "%s (%s) — %s" % [str(item_data.get("name", "")), rarity, str(item_data.get("description", ""))]

	# Synchronous procedural/cached icon + async GPU SubViewport upgrade
	_icon_rect.texture = _IC.get_icon_sync_or_placeholder(item_data)
	_IC.ensure_icon_rendered_async(self, item_data, func(tex: Texture2D):
		if is_instance_valid(_icon_rect) and tex != null:
			_icon_rect.texture = tex
	)
	_sync_pivots()


func _pick_primary_stat(item: Dictionary) -> Dictionary:
	var st: Dictionary = item.get("stats", {})
	if str(item.get("slot", "")) == "consumable" and int(st.get("HEAL", 0)) > 0:
		return {"kind": "HEAL", "label": "HEAL +%d" % int(st.get("HEAL", 0)), "color": _PAL.STAT_POS}
	var pairs := [
		["ATK", "ATK", _PAL.SAFFRON],
		["DEF", "DEF", _PAL.RIVER_TEAL],
		["DHARMA", "DHA", _PAL.GOLD_BRIGHT],
		["SPD", "SPD", Color("#78C8FF")],
	]
	var best_key := "DHARMA"
	var best_val := -999
	var best_col: Color = _PAL.GOLD_BRIGHT
	for p in pairs:
		var v := int(st.get(p[0], 0))
		if v > best_val:
			best_val = v
			best_key = str(p[1])
			best_col = p[2]
	if best_val > 0:
		return {"kind": "ATK" if best_key == "ATK" else ("DEF" if best_key == "DEF" else ("SPD" if best_key == "SPD" else "DHARMA")), "label": "%s +%d" % [best_key, best_val], "color": best_col}
	if str(item.get("slot", "")) == "consumable":
		return {"kind": "HEAL", "label": "ELIXIR", "color": _PAL.STAT_POS}
	return {"kind": "DHARMA", "label": str(item.get("rarity", "Relic")).to_upper(), "color": _PAL.PARCHMENT_MUTED}


func _sync_pivots() -> void:
	if _visual_root != null:
		_visual_root.pivot_offset = size * 0.5
	if _icon_rect != null:
		_icon_rect.pivot_offset = _icon_rect.size * 0.5


func play_enter(delay_s: float) -> void:
	if _visual_root == null:
		return
	_visual_root.modulate.a = 0.0
	_visual_root.position.y = 14.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_visual_root, "modulate:a", 1.0, 0.22).set_delay(delay_s).set_ease(Tween.EASE_OUT)
	tw.tween_property(_visual_root, "position:y", 0.0, 0.26).set_delay(delay_s).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


func play_select_pulse() -> void:
	if _visual_root == null:
		return
	if _pulse_tween != null and _pulse_tween.is_running():
		_pulse_tween.kill()
	_sync_pivots()
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(_visual_root, "scale", Vector2(1.045, 1.045), 0.10).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_property(_visual_root, "scale", Vector2(1.02 if is_hovered() else 1.0, 1.02 if is_hovered() else 1.0), 0.14).set_ease(Tween.EASE_OUT)


func play_equip_pop() -> void:
	if _visual_root == null:
		return
	_sync_pivots()
	var tw := create_tween()
	tw.tween_property(_visual_root, "scale", Vector2(1.07, 1.07), 0.09).set_ease(Tween.EASE_OUT)
	tw.tween_property(_visual_root, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func play_reject_shake() -> void:
	if _visual_root == null:
		return
	var tw := create_tween()
	tw.tween_property(_visual_root, "position:x", -6.0, 0.04)
	tw.tween_property(_visual_root, "position:x", 6.0, 0.04)
	tw.tween_property(_visual_root, "position:x", -4.0, 0.035)
	tw.tween_property(_visual_root, "position:x", 0.0, 0.035)


func _on_hover(inside: bool) -> void:
	if _frame != null:
		_frame.is_hovered = inside
		_frame.queue_redraw()
	if _visual_root == null:
		return
	_sync_pivots()
	if _hover_tween != null and _hover_tween.is_running():
		_hover_tween.kill()
	_hover_tween = create_tween().set_parallel(true)
	var tgt_y := -4.0 if inside else 0.0
	var tgt_s := Vector2(1.025, 1.025) if inside else Vector2.ONE
	var tgt_rot := -3.5 if (inside and is_unlocked) else 0.0
	_hover_tween.tween_property(_visual_root, "position:y", tgt_y, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_hover_tween.tween_property(_visual_root, "scale", tgt_s, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_hover_tween.tween_property(_icon_rect, "rotation_degrees", tgt_rot, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
