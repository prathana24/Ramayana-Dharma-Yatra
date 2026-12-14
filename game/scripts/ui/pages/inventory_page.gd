class_name InventoryPage
extends Control

## Royal Armoury & Outfits Screen (Stage C P0-B Reference Screen).
## Three-column responsive layout:
##   Categories + Loadout Totals (Left) | Rarity Vault Grid (Center) | 3D Studio + StatBars + Side-by-Side Compare + Actions (Right)
## Preserves all equip/unequip logic, filters, loadout bonuses, 3D attachment previews & save/load hooks.

signal equipment_updated(slots: Dictionary)

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _TF := preload("res://scripts/ui/dharma_theme_factory.gd")
const _BD := preload("res://scripts/ui/components/backdrop.gd")
const _DP := preload("res://scripts/ui/components/dharma_panel.gd")
const _DBTN := preload("res://scripts/ui/components/dharma_button.gd")
const _TILE := preload("res://scripts/ui/components/item_tile.gd")
const _SBAR := preload("res://scripts/ui/components/stat_bar.gd")
const _CHIP := preload("res://scripts/ui/components/chip_counter.gd")
const _HSV := preload("res://scripts/ui/hero_studio_viewport.gd")

var _category := "All"
var _selected_item_id := ""

var _left_panel: Control
var _mid_panel: Control
var _right_panel: Control
var _studio_frame: PanelContainer
var _scroll: ScrollContainer

var _cat_box: VBoxContainer
var _cat_buttons: Dictionary = {}
var _totals_label: Label
var _power_chip: Control
var _loadout_bars: Dictionary = {}

var _vault_title: Label
var _grid: GridContainer
var _tiles_by_id: Dictionary = {}
var _grid_fade_tween: Tween

var _studio: HeroStudioViewport
var _spin_btn: Button
var _det_title: Label
var _det_rarity: Label
var _det_desc: Label
var _item_bars: Dictionary = {}

var _compare_label: Label
var _cmp_names_lbl: Label
var _cmp_delta_lbl: Label
var _cmp_same_lbl: Label
var _cmp_bars_grid: GridContainer
var _cmp_bars: Dictionary = {}

var _equip_btn: Button
var _unequip_btn: Button
var _drop_btn: Button


class _CategoryGlyph extends Control:
	var cat := "All"
	var col: Color = _PAL.GOLD

	func _draw() -> void:
		var c := size * 0.5
		match cat:
			"Outfits":
				var p := PackedVector2Array([c + Vector2(-6, -5), c + Vector2(-2, -6), c + Vector2(2, -6), c + Vector2(6, -5), c + Vector2(5, 6), c + Vector2(-5, 6)])
				draw_polyline(p + PackedVector2Array([p[0]]), col, 1.5, true)
			"Armour":
				var p := PackedVector2Array([c + Vector2(-5, -5), c + Vector2(5, -5), c + Vector2(5, 1), c + Vector2(0, 6), c + Vector2(-5, 1)])
				draw_colored_polygon(p, Color(col.r, col.g, col.b, 0.25))
				draw_polyline(p + PackedVector2Array([p[0]]), col, 1.5, true)
			"Weapons":
				draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), col, 2.0, true)
				draw_line(c + Vector2(-3, 1), c + Vector2(-1, 3), _PAL.SAFFRON, 1.6, true)
			"Crowns":
				var p := PackedVector2Array([c + Vector2(-6, 4), c + Vector2(-6, -3), c + Vector2(-2, 0), c + Vector2(0, -6), c + Vector2(2, 0), c + Vector2(6, -3), c + Vector2(6, 4)])
				draw_polyline(p + PackedVector2Array([p[0]]), col, 1.5, true)
			"Ornaments":
				draw_arc(c, 4.8, 0.0, TAU, 16, col, 1.6, true)
				draw_circle(c + Vector2(0, -4.8), 2.0, _PAL.SAFFRON)
			"Relics":
				draw_circle(c, 2.5, col)
				draw_arc(c, 5.5, 0.0, TAU, 16, col, 1.4, true)
			"Consumables":
				var p := PackedVector2Array([c + Vector2(-2, -6), c + Vector2(2, -6), c + Vector2(5, 4), c + Vector2(-5, 4)])
				draw_polyline(p + PackedVector2Array([p[0]]), col, 1.5, true)
			_:
				for dx in [-4.0, 2.0]:
					for dy in [-4.0, 2.0]:
						draw_rect(Rect2(c + Vector2(dx, dy), Vector2(3.5, 3.5)), col, true)


class _LegendGem extends Control:
	var rarity := "Common"

	func _draw() -> void:
		var c := size * 0.5
		var spec: Dictionary = _PAL.get_rarity_spec(rarity)
		var col: Color = spec["color"]
		var shape_id := str(spec.get("shape", "circle"))
		var rad := 4.4
		match shape_id:
			"diamond":
				var p := PackedVector2Array([c + Vector2(0, -rad), c + Vector2(rad, 0), c + Vector2(0, rad), c + Vector2(-rad, 0)])
				draw_colored_polygon(p, col)
			"triangle":
				var p := PackedVector2Array([c + Vector2(0, -rad), c + Vector2(rad * 0.9, rad * 0.8), c + Vector2(-rad * 0.9, rad * 0.8)])
				draw_colored_polygon(p, col)
			"hexagon":
				var p := PackedVector2Array()
				for i in range(6):
					var a := float(i) * (TAU / 6.0) - PI * 0.5
					p.append(c + Vector2(cos(a), sin(a)) * rad)
				draw_colored_polygon(p, col)
			"star":
				var p := PackedVector2Array()
				for i in range(10):
					var a := float(i) * (TAU / 10.0) - PI * 0.5
					var r := rad * 1.1 if (i % 2 == 0) else rad * 0.48
					p.append(c + Vector2(cos(a), sin(a)) * r)
				draw_colored_polygon(p, col)
			_:
				draw_circle(c, rad * 0.85, col)


func _ready() -> void:
	theme = _TF.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := _BD.new()
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 68)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	margin.add_child(cols)

	# ---------------------------------------------------------
	# 1. LEFT RAIL: Categories + Active Loadout Totals
	# ---------------------------------------------------------
	var lp := _DP.new()
	_left_panel = lp
	lp.custom_minimum_size = Vector2(236, 0)
	cols.add_child(lp)
	lp.setup_style(_PAL.INDIGO_PANEL, _PAL.GOLD, 12, 8)
	lp.animate_enter(0.0, 10.0)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	lp.add_child(lv)

	var ch := Label.new()
	ch.text = "WARGEAR CATEGORIES"
	ch.add_theme_font_override("font", _PAL.get_title_font())
	ch.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	ch.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	lv.add_child(ch)

	var cat_scroll := ScrollContainer.new()
	cat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(cat_scroll)

	_cat_box = VBoxContainer.new()
	_cat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cat_box.add_theme_constant_override("separation", 5)
	cat_scroll.add_child(_cat_box)

	var tot_box := _DP.new()
	tot_box.ornamental = false
	lv.add_child(tot_box)
	tot_box.setup_style(_PAL.INDIGO_ELEVATED, Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.50), 10, 6)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 5)
	tot_box.add_child(tv)

	var tot_top := HBoxContainer.new()
	tot_top.add_theme_constant_override("separation", 6)
	tv.add_child(tot_top)

	var th := Label.new()
	th.text = "LOADOUT"
	th.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_theme_font_override("font", _PAL.get_title_font())
	th.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	th.add_theme_color_override("font_color", _PAL.GOLD)
	tot_top.add_child(th)

	var pchip := _CHIP.new()
	pchip.setup_chip("dharma", "PWR", _PAL.SAFFRON)
	tot_top.add_child(pchip)
	_power_chip = pchip

	for k in ["ATK", "DEF", "SPD", "DHARMA"]:
		var sb := _SBAR.new()
		tv.add_child(sb)
		_loadout_bars[k] = sb

	_totals_label = Label.new()
	_totals_label.add_theme_font_size_override("font_size", 11)
	_totals_label.add_theme_color_override("font_color", _PAL.PARCHMENT_MUTED)
	_totals_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(_totals_label)

	# ---------------------------------------------------------
	# 2. CENTER VAULT: Header + Rarity Legend + Responsive ItemTile Grid
	# ---------------------------------------------------------
	var mp := _DP.new()
	_mid_panel = mp
	mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp.size_flags_stretch_ratio = 1.18
	cols.add_child(mp)
	mp.setup_style(_PAL.INDIGO_PANEL, _PAL.GOLD, 12, 8)
	mp.animate_enter(0.05, 10.0)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 8)
	mp.add_child(mv)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	mv.add_child(top_bar)

	_vault_title = Label.new()
	_vault_title.text = "ROYAL ARMOURY VAULT"
	_vault_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vault_title.add_theme_font_override("font", _PAL.get_title_font())
	_vault_title.add_theme_font_size_override("font_size", _PAL.TYPE_HEADING)
	_vault_title.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	top_bar.add_child(_vault_title)

	var leg_row := HBoxContainer.new()
	leg_row.add_theme_constant_override("separation", 8)
	top_bar.add_child(leg_row)
	for rname in ["Common", "Rare", "Epic", "Divine", "Mythic"]:
		var rg := _LegendGem.new()
		rg.rarity = rname
		rg.custom_minimum_size = Vector2(12, 12)
		leg_row.add_child(rg)
		var rl := Label.new()
		rl.text = rname
		rl.add_theme_font_size_override("font_size", 11)
		rl.add_theme_color_override("font_color", _PAL.get_rarity_spec(rname)["color"])
		leg_row.add_child(rl)

	var div_line := ColorRect.new()
	div_line.custom_minimum_size = Vector2(0, 1)
	div_line.color = Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.35)
	mv.add_child(div_line)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.resized.connect(_update_responsive_layout)
	mv.add_child(_scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_scroll.add_child(_grid)

	# ---------------------------------------------------------
	# 3. RIGHT STAGE: 3D Hero Preview + StatBars + Side-by-Side Compare + Actions
	# ---------------------------------------------------------
	var rp := _DP.new()
	_right_panel = rp
	rp.custom_minimum_size = Vector2(476, 0)
	cols.add_child(rp)
	rp.setup_style(_PAL.INDIGO_PANEL, _PAL.GOLD, 12, 8)
	rp.animate_enter(0.10, 10.0)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 7)
	rp.add_child(rv)

	_studio_frame = PanelContainer.new()
	_studio_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_studio_frame.custom_minimum_size = Vector2(0, 310)
	_studio_frame.add_theme_stylebox_override("panel", _TF.make_panel_style(Color(0.03, 0.04, 0.10, 0.96), _PAL.GOLD, 6, 2))
	rv.add_child(_studio_frame)

	# Plain Control inside PanelContainer so overlay children keep exact anchors instead of being stretched full-height
	var studio_host := Control.new()
	studio_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	studio_host.clip_contents = true
	_studio_frame.add_child(studio_host)

	_studio = _HSV.new()
	_studio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	studio_host.add_child(_studio)

	var hint_lbl := Label.new()
	hint_lbl.text = "Drag to Orbit  •  Wheel to Zoom"
	hint_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hint_lbl.offset_left = 10
	hint_lbl.offset_top = 8
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", Color(_PAL.PARCHMENT_MUTED.r, _PAL.PARCHMENT_MUTED.g, _PAL.PARCHMENT_MUTED.b, 0.85))
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	studio_host.add_child(hint_lbl)

	# Sleek overlay camera controls along bottom of the 3D showcase stage
	var cam_bg := PanelContainer.new()
	cam_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	cam_bg.offset_left = 6
	cam_bg.offset_right = -6
	cam_bg.offset_top = -42
	cam_bg.offset_bottom = -6
	cam_bg.add_theme_stylebox_override("panel", _TF.make_panel_style(Color(0.04, 0.05, 0.12, 0.82), Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.45), 6, 4))
	studio_host.add_child(cam_bg)

	var cam_bar := HBoxContainer.new()
	cam_bar.add_theme_constant_override("separation", 5)
	cam_bg.add_child(cam_bar)
	for ang_spec in [
		["3/4", -0.58],
		["Front", 0.05],
		["Side", -1.45],
		["Back", 3.10],
	]:
		var ab := _DBTN.new()
		ab.configure(ang_spec[0], false, _PAL.TYPE_CAPTION)
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var a: float = ang_spec[1]
		ab.pressed.connect(func():
			_studio.set_camera_angle(a, 0.16)
			_sync_spin_btn()
		)
		cam_bar.add_child(ab)

	var spin_btn := _DBTN.new()
	spin_btn.configure("Spin", false, _PAL.TYPE_CAPTION)
	spin_btn.custom_minimum_size = Vector2(56, 0)
	spin_btn.pressed.connect(func():
		_studio.auto_rotate = not _studio.auto_rotate
		_sync_spin_btn()
	)
	cam_bar.add_child(spin_btn)
	_spin_btn = spin_btn

	var det_head := HBoxContainer.new()
	det_head.add_theme_constant_override("separation", 8)
	rv.add_child(det_head)

	_det_title = Label.new()
	_det_title.text = "Select an Item"
	_det_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_det_title.clip_text = true
	_det_title.add_theme_font_override("font", _PAL.get_title_font())
	_det_title.add_theme_font_size_override("font_size", _PAL.TYPE_HEADING)
	_det_title.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	det_head.add_child(_det_title)

	_det_rarity = Label.new()
	_det_rarity.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	det_head.add_child(_det_rarity)

	_det_desc = Label.new()
	_det_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_det_desc.max_lines_visible = 2
	_det_desc.clip_text = true
	_det_desc.add_theme_font_size_override("font_size", 13)
	_det_desc.add_theme_color_override("font_color", _PAL.PARCHMENT_MUTED)
	rv.add_child(_det_desc)

	var stats_grid := GridContainer.new()
	stats_grid.columns = 2
	stats_grid.add_theme_constant_override("h_separation", 10)
	stats_grid.add_theme_constant_override("v_separation", 4)
	rv.add_child(stats_grid)
	for k in ["ATK", "DEF", "SPD", "DHARMA"]:
		var isb := _SBAR.new()
		isb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats_grid.add_child(isb)
		_item_bars[k] = isb

	# Dedicated Side-by-Side Current vs Selected Compare Card
	var cmp_box := _DP.new()
	cmp_box.ornamental = false
	rv.add_child(cmp_box)
	cmp_box.setup_style(_PAL.INDIGO_ELEVATED, Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.55), 8, 6)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	cmp_box.add_child(cv)

	var cmp_head := HBoxContainer.new()
	cmp_head.add_theme_constant_override("separation", 8)
	cv.add_child(cmp_head)

	_compare_label = Label.new()
	_compare_label.text = "COMPARE — Current vs Selected"
	_compare_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compare_label.add_theme_font_override("font", _PAL.get_title_font())
	_compare_label.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	_compare_label.add_theme_color_override("font_color", _PAL.GOLD)
	cmp_head.add_child(_compare_label)

	_cmp_delta_lbl = Label.new()
	_cmp_delta_lbl.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	cmp_head.add_child(_cmp_delta_lbl)

	_cmp_names_lbl = Label.new()
	_cmp_names_lbl.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	_cmp_names_lbl.add_theme_color_override("font_color", _PAL.PARCHMENT)
	_cmp_names_lbl.clip_text = true
	cv.add_child(_cmp_names_lbl)

	_cmp_same_lbl = Label.new()
	_cmp_same_lbl.text = "No change — Currently equipped in this slot"
	_cmp_same_lbl.add_theme_font_size_override("font_size", 13)
	_cmp_same_lbl.add_theme_color_override("font_color", _PAL.RIVER_TEAL)
	_cmp_same_lbl.visible = false
	cv.add_child(_cmp_same_lbl)

	_cmp_bars_grid = GridContainer.new()
	_cmp_bars_grid.columns = 2
	_cmp_bars_grid.add_theme_constant_override("h_separation", 8)
	_cmp_bars_grid.add_theme_constant_override("v_separation", 3)
	cv.add_child(_cmp_bars_grid)
	for k in ["ATK", "DEF", "SPD", "DHARMA"]:
		var csb := _SBAR.new()
		csb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cmp_bars_grid.add_child(csb)
		_cmp_bars[k] = csb

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	rv.add_child(act_row)

	var eq_btn := _DBTN.new()
	eq_btn.configure("Equip Item", true, _PAL.TYPE_BODY)
	eq_btn.custom_minimum_size = Vector2(0, 40)
	eq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_btn.pressed.connect(_on_equip_pressed)
	act_row.add_child(eq_btn)
	_equip_btn = eq_btn

	var un_btn := _DBTN.new()
	un_btn.configure("Unequip Slot", false, _PAL.TYPE_BODY)
	un_btn.custom_minimum_size = Vector2(124, 40)
	un_btn.pressed.connect(_on_unequip_pressed)
	act_row.add_child(un_btn)
	_unequip_btn = un_btn

	var dr_btn := _DBTN.new()
	dr_btn.configure("Drop", false, _PAL.TYPE_BODY)
	dr_btn.custom_minimum_size = Vector2(82, 40)
	dr_btn.pressed.connect(_on_drop_pressed)
	act_row.add_child(dr_btn)
	_drop_btn = dr_btn

	resized.connect(_update_responsive_layout)
	_init_hero_studio()
	_build_categories()
	_rebuild_grid()
	_select_first_visible_item()
	_sync_spin_btn()
	call_deferred("_update_responsive_layout")


func _update_responsive_layout() -> void:
	var vp := size if (size.x > 0.0 and size.y > 0.0) else get_viewport_rect().size
	if vp.x <= 0.0:
		return
	var is_compact := (vp.x < 1400.0 or vp.y < 800.0)
	if _left_panel != null:
		_left_panel.custom_minimum_size.x = 212.0 if is_compact else (260.0 if vp.x > 2100.0 else 236.0)
	if _right_panel != null:
		_right_panel.custom_minimum_size.x = 420.0 if is_compact else (560.0 if vp.x > 2100.0 else 486.0)
	if _studio_frame != null:
		_studio_frame.custom_minimum_size.y = 166.0 if vp.y < 780.0 else (440.0 if vp.y > 1200.0 else 330.0)
	if _det_desc != null:
		_det_desc.max_lines_visible = 1 if vp.y < 780.0 else 2
	if _equip_btn != null:
		_equip_btn.custom_minimum_size.y = 34.0 if vp.y < 780.0 else 40.0
	if _unequip_btn != null:
		_unequip_btn.custom_minimum_size.y = 34.0 if vp.y < 780.0 else 40.0
	var tile_w := 162.0 if is_compact else (188.0 if vp.x > 2100.0 else 176.0)
	var tile_h := 172.0 if vp.y < 780.0 else 188.0
	for k in _tiles_by_id.keys():
		var t := _tiles_by_id[k] as Control
		if t != null:
			t.custom_minimum_size = Vector2(tile_w, tile_h)
	if _grid != null and _scroll != null:
		var avail_w := maxf(240.0, _scroll.size.x - 12.0)
		_grid.columns = clampi(int((avail_w + 12.0) / (tile_w + 12.0)), 2, 5)


func _sync_spin_btn() -> void:
	if _spin_btn != null and _studio != null:
		_spin_btn.call("set_selected_state", _studio.auto_rotate)


func _init_hero_studio() -> void:
	var prof := _profile()
	var gnode := get_node_or_null("/root/Game")
	var cid := str(gnode.get("selected_character") if gnode != null else prof.get("selected_character", "rama"))
	_studio.set_hero(cid, false)
	_studio.apply_equipment(InventoryDatabase.get_equipped_slots(prof))


func _build_categories() -> void:
	for c in _cat_box.get_children():
		_cat_box.remove_child(c)
		c.queue_free()
	_cat_buttons.clear()

	for cat in InventoryDatabase.CATEGORIES:
		var cname := str(cat)
		var count := InventoryDatabase.get_items_by_category(cname).size()
		var btn := _DBTN.new()
		btn.configure("", false, _PAL.TYPE_CAPTION)
		btn.custom_minimum_size = Vector2(0, 34)
		btn.set_selected_state(cname == _category)

		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(row)

		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(3, 0)
		bar.color = _PAL.SAFFRON if cname == _category else Color(0, 0, 0, 0)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)

		var pad := Control.new()
		pad.custom_minimum_size = Vector2(2, 0)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pad)

		var glyph := _CategoryGlyph.new()
		glyph.cat = cname
		glyph.col = _PAL.GOLD_BRIGHT if cname == _category else _PAL.PARCHMENT_MUTED
		glyph.custom_minimum_size = Vector2(16, 16)
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(glyph)

		var lbl := Label.new()
		lbl.text = cname
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", _PAL.TYPE_BODY)
		lbl.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT if cname == _category else _PAL.PARCHMENT)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)

		var cnt := Label.new()
		cnt.text = str(count)
		cnt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cnt.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
		cnt.add_theme_color_override("font_color", _PAL.GOLD if cname == _category else _PAL.PARCHMENT_MUTED)
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(cnt)

		var right_pad := Control.new()
		right_pad.custom_minimum_size = Vector2(8, 0)
		right_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(right_pad)

		var cap := cname
		btn.pressed.connect(func():
			if _category == cap:
				return
			_category = cap
			_build_categories()
			_rebuild_grid()
			_select_first_visible_item()
		)
		_cat_box.add_child(btn)
		_cat_buttons[cname] = btn

	_refresh_totals()


func _refresh_totals() -> void:
	var prof := _profile()
	var tot := InventoryDatabase.compute_loadout_totals(prof)
	var a := int(tot["ATK"])
	var d := int(tot["DEF"])
	var s := int(tot["SPD"])
	var h := int(tot["DHARMA"])
	if _power_chip != null:
		_power_chip.call("set_numeric_value", a + d + s + h, true)
	for k in ["ATK", "DEF", "SPD", "DHARMA"]:
		var sb: Control = _loadout_bars.get(k)
		if sb != null:
			sb.call("set_stat", k, int(tot[k]), 120.0, 0, false)
	_totals_label.text = "ATK +%d  •  DEF +%d  •  SPD +%d  •  DHA +%d" % [a, d, s, h]


func _rebuild_grid() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_tiles_by_id.clear()

	var prof := _profile()
	var eq := InventoryDatabase.get_equipped_slots(prof)
	var items := InventoryDatabase.get_items_by_category(_category)
	_vault_title.text = "%s (%d)" % [_category.to_upper() if _category != "All" else "ALL WARGEAR", items.size()]

	if _grid_fade_tween != null and _grid_fade_tween.is_running():
		_grid_fade_tween.kill()
	_grid.modulate.a = 0.0
	_grid_fade_tween = create_tween()
	_grid_fade_tween.tween_property(_grid, "modulate:a", 1.0, 0.16)

	for i in range(items.size()):
		var item: Dictionary = items[i]
		var iid := str(item["id"])
		var slot := str(item["slot"])
		var is_eq := str(eq.get(slot, "")) == iid
		var unlocked := InventoryDatabase.is_item_unlocked(iid, prof)
		var is_sel := (iid == _selected_item_id)

		var tile := _TILE.new()
		tile.setup(item, unlocked, is_eq, is_sel)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.item_clicked.connect(func(clicked_id: String):
			select_item(clicked_id)
			var t: Control = _tiles_by_id.get(clicked_id)
			if t != null and not InventoryDatabase.is_item_unlocked(clicked_id, _profile()):
				t.call("play_reject_shake")
		)
		_grid.add_child(tile)
		_tiles_by_id[iid] = tile
		tile.play_enter(minf(float(i) * 0.03, 0.36))

	_update_responsive_layout()


func _sync_tile_states() -> void:
	var prof := _profile()
	var eq := InventoryDatabase.get_equipped_slots(prof)
	for item in InventoryDatabase.get_items_by_category(_category):
		var iid := str(item["id"])
		var t: Control = _tiles_by_id.get(iid)
		if t == null:
			continue
		var slot := str(item["slot"])
		var is_eq := str(eq.get(slot, "")) == iid
		var unlocked := InventoryDatabase.is_item_unlocked(iid, prof)
		t.call("update_states", unlocked, is_eq, iid == _selected_item_id)


func _select_first_visible_item() -> void:
	var items := InventoryDatabase.get_items_by_category(_category)
	if items.size() > 0:
		select_item(str(items[0]["id"]))


func select_item(item_id: String) -> void:
	_selected_item_id = item_id
	var item := InventoryDatabase.get_item(item_id)
	if item.is_empty():
		return
	var prof := _profile()
	var eq := InventoryDatabase.get_equipped_slots(prof)
	var slot := str(item["slot"])
	var cur_id := str(eq.get(slot, ""))
	var is_eq := (cur_id == item_id)
	var unlocked := InventoryDatabase.is_item_unlocked(item_id, prof)
	var rname := str(item["rarity"])
	var spec: Dictionary = _PAL.get_rarity_spec(rname)

	_det_title.text = str(item["name"])
	_det_rarity.text = "%s  •  %s%s" % [rname.to_upper(), slot.to_upper(), "  •  EQUIPPED" if is_eq else ("  •  LOCKED" if not unlocked else "")]
	_det_rarity.add_theme_color_override("font_color", spec["color"] if unlocked else _PAL.PARCHMENT_MUTED)
	_det_desc.text = str(item["description"])

	var st_new: Dictionary = item.get("stats", {})
	for k in ["ATK", "DEF", "SPD", "DHARMA"]:
		var isb: Control = _item_bars.get(k)
		if isb != null:
			isb.call("set_stat", k, int(st_new.get(k, 0)), 40.0, 0, false)

	# Side-by-side comparison vs currently equipped slot item
	var cur_item := InventoryDatabase.get_item(cur_id)
	var st_old: Dictionary = cur_item.get("stats", {}) if not cur_item.is_empty() else {}
	var cur_name := str(cur_item.get("name", "Empty Slot")) if cur_id != "" else "Empty Slot"
	if slot == "consumable":
		_compare_label.text = "COMPARE — Instant Elixir Effect"
		_cmp_names_lbl.text = "Effect on consumption (+25 Dharma & Resonance)"
		_cmp_delta_lbl.text = "+25 DHA"
		_cmp_delta_lbl.add_theme_color_override("font_color", _PAL.STAT_POS)
		_cmp_same_lbl.visible = false
		_cmp_bars_grid.visible = true
		for k in ["ATK", "DEF", "SPD", "DHARMA"]:
			var csb: Control = _cmp_bars.get(k)
			if csb != null:
				var nv := int(st_new.get(k, 0))
				csb.call("set_stat", k, nv, 40.0, nv, nv > 0)
	elif is_eq:
		_compare_label.text = "COMPARE — Current vs Selected"
		_cmp_names_lbl.text = "Current: %s  |  Selected: %s" % [cur_name, str(item["name"])]
		_cmp_delta_lbl.text = "No Change"
		_cmp_delta_lbl.add_theme_color_override("font_color", _PAL.RIVER_TEAL)
		_cmp_same_lbl.visible = true
		_cmp_bars_grid.visible = false
	else:
		_compare_label.text = "COMPARE — Current vs Selected"
		_cmp_names_lbl.text = "Current: %s  ->  Selected: %s" % [cur_name, str(item["name"])]
		var total_delta := 0
		for k in ["ATK", "DEF", "SPD", "DHARMA"]:
			var nv := int(st_new.get(k, 0))
			var ov := int(st_old.get(k, 0))
			total_delta += (nv - ov)
			var csb: Control = _cmp_bars.get(k)
			if csb != null:
				csb.call("set_stat", k, nv, 40.0, nv - ov, true)
		_cmp_delta_lbl.text = ("Total: +%d ▲" % total_delta) if total_delta > 0 else (("Total: %d ▼" % total_delta) if total_delta < 0 else "Total: 0")
		_cmp_delta_lbl.add_theme_color_override("font_color", _PAL.STAT_POS if total_delta > 0 else (_PAL.STAT_NEG if total_delta < 0 else _PAL.PARCHMENT_MUTED))
		_cmp_same_lbl.visible = false
		_cmp_bars_grid.visible = true

	if slot == "consumable":
		_equip_btn.call("configure", "Use Elixir" if unlocked else "Locked", unlocked, _PAL.TYPE_BODY)
		_equip_btn.disabled = not unlocked
		_unequip_btn.disabled = true
	else:
		_equip_btn.call("configure", "Equipped" if is_eq else ("Equip Item" if unlocked else "Locked"), unlocked and (not is_eq), _PAL.TYPE_BODY)
		_equip_btn.disabled = is_eq or (not unlocked)
		_unequip_btn.disabled = (cur_id == "")
	if _drop_btn != null:
		_drop_btn.disabled = (not unlocked) or is_eq or (_selected_item_id == "vanavasa_garb_saffron")

	_sync_tile_states()


func equip_item(item_id: String) -> void:
	var item := InventoryDatabase.get_item(item_id)
	if item.is_empty():
		return
	var prof := _profile()
	if not InventoryDatabase.is_item_unlocked(item_id, prof):
		if _equip_btn != null:
			_equip_btn.call("play_reject_shake")
		var lt: Control = _tiles_by_id.get(item_id)
		if lt != null:
			lt.call("play_reject_shake")
		return
	var slot := str(item["slot"])
	if slot == "consumable":
		prof["currency"] = int(prof.get("currency", 250)) + 25
		SaveManager.save_profile(prof)
		_det_rarity.text = "CONSUMED (+25 Dharma Resonance)"
		_studio.play_equip_flash()
		equipment_updated.emit(InventoryDatabase.get_equipped_slots(prof))
		return
	var eq := InventoryDatabase.get_equipped_slots(prof)
	eq[slot] = item_id
	prof["equipped_slots"] = eq
	if slot == "weapon":
		prof["equipped_weapon"] = item_id
	SaveManager.save_profile(prof)
	_studio.apply_equipment(eq)
	equipment_updated.emit(eq)
	_refresh_totals()
	select_item(item_id)
	var eq_tile: Control = _tiles_by_id.get(item_id)
	if eq_tile != null:
		eq_tile.call("play_equip_pop")


func _on_equip_pressed() -> void:
	if _selected_item_id != "":
		equip_item(_selected_item_id)


func _on_unequip_pressed() -> void:
	var item := InventoryDatabase.get_item(_selected_item_id)
	if item.is_empty():
		return
	var slot := str(item["slot"])
	var prof := _profile()
	var eq := InventoryDatabase.get_equipped_slots(prof)
	eq[slot] = ""
	prof["equipped_slots"] = eq
	SaveManager.save_profile(prof)
	_studio.apply_equipment(eq)
	equipment_updated.emit(eq)
	_refresh_totals()
	select_item(_selected_item_id)


func _on_drop_pressed() -> void:
	if _selected_item_id == "" or _selected_item_id == "vanavasa_garb_saffron":
		return
	var prof := _profile()
	var eq := InventoryDatabase.get_equipped_slots(prof)
	for sl in eq.keys():
		if str(eq[sl]) == _selected_item_id:
			return
	var unlocked_arr: Array = prof.get("unlocked_items", []).duplicate()
	if _selected_item_id in unlocked_arr:
		unlocked_arr.erase(_selected_item_id)
		prof["unlocked_items"] = unlocked_arr
		SaveManager.save_profile(prof)
		_det_rarity.text = "DROPPED FROM ARMOURY BAG"
		_refresh_totals()
		select_item(_selected_item_id)


func _profile() -> Dictionary:
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.get("profile") is Dictionary:
		return gnode.profile
	return SaveManager.load_profile()
