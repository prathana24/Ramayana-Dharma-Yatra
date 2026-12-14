class_name BagModal
extends Control

## BGMI-inspired In-Game Bag & Survival Inventory Modal (Key [I]).
## Shows slot/weight capacity, Bows, Arrow Quiver/Reserve, Food & Healing consumables,
## equipped Wargear, and Drop actions that spawn real ground pickups.

signal bag_closed()
signal item_dropped(kind: String, item_id: String, qty: int)
signal equipment_changed()

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _DP := preload("res://scripts/ui/components/dharma_panel.gd")
const _DBTN := preload("res://scripts/ui/components/dharma_button.gd")
const _SCDB := preload("res://scripts/systems/survival_combat_db.gd")
const _IDB := preload("res://scripts/systems/inventory_database.gd")

var _player: Node = null
var _cap_lbl: Label = null
var _cap_bar: ProgressBar = null
var _bows_box: VBoxContainer = null
var _arrows_box: VBoxContainer = null
var _consumables_box: VBoxContainer = null
var _gear_box: VBoxContainer = null


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.08, 0.76)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var frame := _DP.new()
	frame.custom_minimum_size = Vector2(960, 620)
	center.add_child(frame)
	frame.setup_style(_PAL.INDIGO_PANEL, _PAL.GOLD, 18, 10)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	frame.add_child(root_v)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr)

	var title := Label.new()
	title.text = "FIELD BAG & QUIVER"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_override("font", _PAL.get_title_font())
	title.add_theme_font_size_override("font_size", _PAL.TYPE_HEADING)
	title.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	hdr.add_child(title)

	_cap_lbl = Label.new()
	_cap_lbl.text = "Slots: 0/24  |  Weight: 0.0/38.0 kg"
	_cap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cap_lbl.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	_cap_lbl.add_theme_color_override("font_color", _PAL.RIVER_TEAL)
	hdr.add_child(_cap_lbl)

	var close_b := _DBTN.new()
	close_b.configure("Close [I / Esc]", true, _PAL.TYPE_CAPTION)
	close_b.custom_minimum_size = Vector2(138, 34)
	close_b.pressed.connect(func():
		visible = false
		bag_closed.emit()
	)
	hdr.add_child(close_b)

	_cap_bar = ProgressBar.new()
	_cap_bar.custom_minimum_size = Vector2(0, 8)
	_cap_bar.show_percentage = false
	_cap_bar.max_value = 38.0
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = _PAL.INDIGO_DEEP
	sb_bg.set_corner_radius_all(3)
	var sb_fg := StyleBoxFlat.new()
	sb_fg.bg_color = _PAL.RIVER_TEAL
	sb_fg.set_corner_radius_all(3)
	_cap_bar.add_theme_stylebox_override("background", sb_bg)
	_cap_bar.add_theme_stylebox_override("fill", sb_fg)
	root_v.add_child(_cap_bar)

	# Columns: Left (Bows + Arrows), Center (Food + Healing), Right (Wargear)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	root_v.add_child(cols)

	var left_col := _make_section_col("BOWS & ARROWS", cols)
	_bows_box = VBoxContainer.new()
	_bows_box.add_theme_constant_override("separation", 6)
	left_col.add_child(_bows_box)
	var sep := HSeparator.new()
	left_col.add_child(sep)
	_arrows_box = VBoxContainer.new()
	_arrows_box.add_theme_constant_override("separation", 6)
	left_col.add_child(_arrows_box)

	_consumables_box = _make_section_col("PROVISIONS & HEALING", cols)
	_gear_box = _make_section_col("WARGEAR & ARMOUR", cols)


func _make_section_col(heading: String, parent: HBoxContainer) -> VBoxContainer:
	var card := _DP.new()
	card.ornamental = false
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	card.setup_style(_PAL.INDIGO_ELEVATED, Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.35), 10, 8)

	var v := VBoxContainer.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)

	var hl := Label.new()
	hl.text = heading
	hl.add_theme_font_override("font", _PAL.get_title_font())
	hl.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
	hl.add_theme_color_override("font_color", _PAL.GOLD)
	v.add_child(hl)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)

	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 6)
	sc.add_child(inner)
	return inner


func bind_player(p: Node) -> void:
	_player = p
	refresh()


func refresh() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	for box in [_bows_box, _arrows_box, _consumables_box, _gear_box]:
		if box == null:
			continue
		for ch in box.get_children():
			box.remove_child(ch)
			ch.queue_free()

	var st: Dictionary = _player.get("survival_state")
	var gnode := get_node_or_null("/root/Game")
	var prof: Dictionary = gnode.profile if (gnode != null and gnode.get("profile") is Dictionary) else SaveManager.load_profile()
	var unlocked: Array = prof.get("unlocked_items", [])
	var usage := _SCDB.compute_bag_usage(st, unlocked.size())
	var max_sl := int(usage.get("max_slots", 24))
	var max_wt := float(usage.get("max_weight", 38.0))
	var cur_sl := int(usage.get("slots", 0))
	var cur_wt := float(usage.get("weight", 0.0))
	if _cap_lbl != null:
		_cap_lbl.text = "Slots: %d/%d  |  Weight: %.1f/%.1f kg" % [cur_sl, max_sl, cur_wt, max_wt]
		_cap_lbl.add_theme_color_override("font_color", _PAL.VERMILION if cur_sl >= max_sl or cur_wt >= max_wt * 0.95 else _PAL.RIVER_TEAL)
	if _cap_bar != null:
		_cap_bar.max_value = max_wt
		_cap_bar.value = clampf(cur_wt, 0.0, max_wt)

	# 1. Bows
	var active_bow := str(st.get("active_bow", "kodanda_bow"))
	var owned_bows: Array = st.get("unlocked_bows", ["kodanda_bow"])
	for raw_bid in owned_bows:
		var bid := str(raw_bid)
		var bspec := _SCDB.get_bow_spec(bid)
		var bname := str(bspec.get("name", bid))
		var is_act: bool = (bid == active_bow)
		var row := _make_row(
			"%s%s" % [bname, " [EQUIPPED]" if is_act else ""],
			"DMG x%.2f • Quiver %d" % [float(bspec.get("damage_mult", 1.0)), int(bspec.get("quiver_size", 12))],
			_bows_box,
			_PAL.GOLD_BRIGHT if is_act else _PAL.PARCHMENT
		)
		if not is_act:
			var eq_b := _small_btn("Equip", true)
			eq_b.pressed.connect(func():
				st["active_bow"] = bid
				if _player != null and _player.has_method("refresh_bow_visual"):
					_player.refresh_bow_visual()
				refresh()
			)
			row.add_child(eq_b)

	# 2. Arrows
	var active_arr := str(st.get("active_arrow", "ordinary"))
	var loaded: Dictionary = st.get("arrows_loaded", {})
	var reserve: Dictionary = st.get("arrows_reserve", {})
	for aid in ["ordinary", "fire", "piercing", "divine"]:
		var aspec := _SCDB.get_arrow_spec(aid)
		var l_cnt := int(loaded.get(aid, 0))
		var r_cnt := int(reserve.get(aid, 0))
		var is_act: bool = (aid == active_arr)
		var title_col: Color = _PAL.GOLD_BRIGHT if aid == "divine" else (_PAL.RIVER_TEAL if is_act else _PAL.PARCHMENT)
		var row := _make_row(
			"%s%s" % [str(aspec.get("name", aid)), " [ACTIVE]" if is_act else ""],
			"Loaded %d  |  Reserve %d" % [l_cnt, r_cnt],
			_arrows_box,
			title_col
		)
		if not is_act and (l_cnt > 0 or r_cnt > 0):
			var sel_b := _small_btn("Select", true)
			sel_b.pressed.connect(func():
				_player.set_active_arrow(aid)
				refresh()
			)
			row.add_child(sel_b)
		if r_cnt > 0:
			var dr_b := _small_btn("Drop 5", false)
			dr_b.pressed.connect(func():
				var amt := mini(5, r_cnt)
				if _player.drop_arrows(aid, amt):
					item_dropped.emit("arrow", aid, amt)
					refresh()
			)
			row.add_child(dr_b)

	# 3. Food & Healing Consumables
	var cons: Dictionary = st.get("bag_consumables", {})
	var any_cons := false
	for raw_cid in cons.keys():
		var cid := str(raw_cid)
		var qty := int(cons.get(cid, 0))
		if qty <= 0:
			continue
		any_cons = true
		var cspec := _SCDB.get_consumable_spec(cid)
		var is_food := str(cspec.get("kind", "")) == "food"
		var desc := ("+%d Hunger, +%d HP" % [int(cspec.get("hunger_restore", 0)), int(cspec.get("heal_hp", 0))]) if is_food else ("+%d HP (%.1fs)" % [int(cspec.get("heal_hp", 0)), float(_SCDB.get_heal_spec().get("channel_seconds", 2.2))])
		var row := _make_row(
			"%s x%d" % [str(cspec.get("name", cid)), qty],
			desc,
			_consumables_box,
			_PAL.RIVER_TEAL if is_food else _PAL.SAFFRON
		)
		var use_b := _small_btn("Eat" if is_food else "Heal", true)
		use_b.pressed.connect(func():
			if is_food:
				_player.consume_food(cid)
			else:
				_player.start_timed_heal(cid)
			refresh()
		)
		row.add_child(use_b)
		var dr_b := _small_btn("Drop", false)
		dr_b.pressed.connect(func():
			if _player.drop_consumable(cid, 1):
				item_dropped.emit("consumable", cid, 1)
				refresh()
		)
		row.add_child(dr_b)
	if not any_cons:
		var empty_l := Label.new()
		empty_l.text = "No food or healing herbs in bag."
		empty_l.add_theme_font_size_override("font_size", _PAL.TYPE_CAPTION)
		empty_l.add_theme_color_override("font_color", _PAL.PARCHMENT_MUTED)
		_consumables_box.add_child(empty_l)

	# 4. Unlocked Gear & Armour
	var eq := _IDB.get_equipped_slots(prof)
	for raw_iid in unlocked:
		var iid := str(raw_iid)
		var item := _IDB.get_item(iid)
		if item.is_empty():
			continue
		var slot := str(item.get("slot", ""))
		if slot == "consumable":
			continue
		var is_eq := str(eq.get(slot, "")) == iid
		var st_d: Dictionary = item.get("stats", {})
		var row := _make_row(
			"%s%s" % [str(item.get("name", iid)), " [EQ]" if is_eq else ""],
			"DEF+%d ATK+%d (%s)" % [int(st_d.get("DEF", 0)), int(st_d.get("ATK", 0)), slot],
			_gear_box,
			_PAL.GOLD_BRIGHT if is_eq else _PAL.PARCHMENT
		)
		if not is_eq:
			var eq_b := _small_btn("Equip", true)
			eq_b.pressed.connect(func():
				eq[slot] = iid
				prof["equipped_slots"] = eq
				SaveManager.save_profile(prof)
				_player.refresh_equipment_from_profile()
				equipment_changed.emit()
				refresh()
			)
			row.add_child(eq_b)
			if iid != "vanavasa_garb_saffron":
				var dr_b := _small_btn("Drop", false)
				dr_b.pressed.connect(func():
					var arr: Array = prof.get("unlocked_items", []).duplicate()
					arr.erase(iid)
					prof["unlocked_items"] = arr
					SaveManager.save_profile(prof)
					item_dropped.emit("gear", iid, 1)
					refresh()
				)
				row.add_child(dr_b)


func _make_row(title_txt: String, sub_txt: String, parent: VBoxContainer, col: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 1)
	row.add_child(tv)
	var l1 := Label.new()
	l1.text = title_txt
	l1.clip_text = true
	l1.add_theme_font_size_override("font_size", 13)
	l1.add_theme_color_override("font_color", col)
	tv.add_child(l1)
	var l2 := Label.new()
	l2.text = sub_txt
	l2.clip_text = true
	l2.add_theme_font_size_override("font_size", 11)
	l2.add_theme_color_override("font_color", _PAL.PARCHMENT_MUTED)
	tv.add_child(l2)
	return row


func _small_btn(txt: String, primary: bool) -> Button:
	var b := _DBTN.new()
	b.configure(txt, primary, 12)
	b.custom_minimum_size = Vector2(58, 28)
	return b
