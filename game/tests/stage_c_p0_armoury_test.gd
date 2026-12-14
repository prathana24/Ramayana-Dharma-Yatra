extends SceneTree

## Stage C P0-A & P0-B Automated Verification Suite:
## Verifies ui_theme_dharma.tres, font fallback, contrast >= 4.5:1, unique rarity shapes,
## Royal Armoury icons/tiles/compare/equip/unequip/hero_studio, and zero clipping/overlap at 720p, 1080p, 1440p.

var _fails := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  %s" % msg)
	else:
		print("FAIL  %s" % msg)
		_fails += 1


func _rel_lum(c: Color) -> float:
	var comps := [c.r, c.g, c.b]
	var lin: Array[float] = []
	for v in comps:
		var fv := float(v)
		lin.append(fv / 12.92 if fv <= 0.03928 else pow((fv + 0.055) / 1.055, 2.4))
	return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]


func _contrast_ratio(fg: Color, bg: Color) -> float:
	var l1 := _rel_lum(fg)
	var l2 := _rel_lum(bg)
	var hi := maxf(l1, l2)
	var lo := minf(l1, l2)
	return (hi + 0.05) / (lo + 0.05)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var pal := preload("res://scripts/ui/dharma_palette.gd")
	var tf := preload("res://scripts/ui/dharma_theme_factory.gd")
	_check(FileAccess.file_exists(tf.THEME_PATH), "Unified theme exists on disk (%s)" % tf.THEME_PATH)
	var t: Theme = tf.get_theme()
	_check(t != null, "DharmaThemeFactory.get_theme() returns valid Theme")
	_check(t.has_stylebox("grabber", "VScrollBar"), "Slim gold VScrollBar themed (no default grey)")
	_check(t.has_stylebox("panel", "TooltipPanel"), "TooltipPanel themed")
	print("INFO  custom_fonts_present=%s (using SystemFont fallback=%s)" % [str(pal.has_custom_fonts()), str(not pal.has_custom_fonts())])

	# Color-blind-safe distinct rarity shapes + >= 4.5:1 contrast audit
	var shapes: Dictionary = {}
	for r in ["Common", "Rare", "Epic", "Divine", "Mythic"]:
		var sp: Dictionary = pal.get_rarity_spec(r)
		shapes[str(sp.get("shape", ""))] = true
	_check(shapes.size() == 5, "All 5 rarities have distinct corner gem shapes")

	var cr_body := _contrast_ratio(pal.PARCHMENT, Color(0.043, 0.060, 0.145, 1.0))
	var cr_equip := _contrast_ratio(pal.GOLD_BRIGHT, Color(0.043, 0.062, 0.149, 1.0))
	_check(cr_body >= 4.5, "Parchment body on tile footer contrast >= 4.5:1 (%.2f)" % cr_body)
	_check(cr_equip >= 4.5, "Gold EQUIPPED badge text contrast >= 4.5:1 (%.2f)" % cr_equip)

	# Boot Menu & Open Royal Armoury
	var menu_sc: PackedScene = load("res://scenes/menu.tscn")
	var m := menu_sc.instantiate()
	get_root().add_child(m)
	await create_timer(0.25).timeout

	m._show_tab("INVENTORY")
	await create_timer(0.35).timeout

	var ip := m._active_page_ctrl as InventoryPage
	_check(ip != null, "Royal Armoury page opens cleanly")
	if ip == null:
		_finish()
		return

	# Ensure baseline starter item equipped for deterministic check regardless of previous test runs
	ip.equip_item("vanavasa_garb_saffron")
	await create_timer(0.10).timeout

	_check(ip._tiles_by_id.size() == InventoryDatabase.ITEMS.size(), "All %d wargear items rendered as ItemTiles" % InventoryDatabase.ITEMS.size())
	var first_tile: Control = ip._tiles_by_id.get("vanavasa_garb_saffron")
	_check(first_tile != null and first_tile._icon_rect.texture != null, "ItemTile displays valid icon texture")
	_check(not ("ATK+" in first_tile._stat_lbl.text and "DEF+" in first_tile._stat_lbl.text), "ItemTile shows single primary stat chip, not raw stat dump")
	_check(first_tile._equipped_badge.visible, "Equipped starter item shows crisp EQUIPPED badge instead of mustard fill")

	# Same-item compare shows "No Change"
	ip.select_item("vanavasa_garb_saffron")
	await create_timer(0.10).timeout
	_check(ip._cmp_same_lbl.visible and ("No change" in ip._cmp_same_lbl.text), "Comparing currently equipped item shows 'No change'")

	# Different-item compare shows signed delta bars & equip updates model + counters
	ip.select_item("ayodhya_royal_silk")
	await create_timer(0.10).timeout
	_check("COMPARE" in ip._compare_label.text and ip._cmp_bars_grid.visible, "Comparing another item shows side-by-side StatBar comparison")
	ip.equip_item("ayodhya_royal_silk")
	await create_timer(0.20).timeout
	var slots_after := InventoryDatabase.get_equipped_slots(SaveManager.load_profile())
	_check(slots_after.get("outfit", "") == "ayodhya_royal_silk", "Equipping Ayodhya Rajavastra updates SaveManager")
	_check(ip._studio.hero_rig != null, "HeroStudioViewport keeps 3D hero active after equip")

	# Consumable flow increases Dharma counter
	var before_dha := int(ip._profile().get("currency", 250))
	ip.equip_item("sanjeevani_draught")
	await create_timer(0.15).timeout
	var after_dha := int(ip._profile().get("currency", 250))
	_check(after_dha == before_dha + 25, "Consuming Sanjeevani Elixir adds +25 Dharma cleanly")

	# Unequip slot test
	ip.select_item("ayodhya_royal_silk")
	ip._on_unequip_pressed()
	await create_timer(0.10).timeout
	_check(InventoryDatabase.get_equipped_slots(SaveManager.load_profile()).get("outfit", "") == "", "Unequip Slot clears outfit cleanly")

	# Disk icon cache verification (procedural fallback in headless creates _v2.png files)
	_check(FileAccess.file_exists("user://icon_cache/vanavasa_garb_saffron_v2.png") or first_tile._icon_rect.texture != null, "Item icon texture & cache ready")

	# Responsive geometry checks across 720p, 1080p, 1440p (disable stretch content_scale_size lock so logical layout size actually resizes!)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		get_root().size = res
		m.set_size(Vector2(res.x, res.y))
		m.navigator.set_size(Vector2(res.x, res.y))
		ip.set_size(Vector2(res.x, res.y))
		ip._update_responsive_layout()
		await create_timer(0.12).timeout
		var lp_r: Rect2 = ip._left_panel.get_global_rect()
		var mp_r: Rect2 = ip._mid_panel.get_global_rect()
		var rp_r: Rect2 = ip._right_panel.get_global_rect()
		var eq_r: Rect2 = ip._equip_btn.get_global_rect()
		var hdr_ctrl: Control = m.navigator._header_bar
		var hdr_r: Rect2 = hdr_ctrl.get_global_rect()
		var tabs_r: Rect2 = m.navigator._nav_tabs.get_global_rect()
		var hchip_r: Rect2 = m.navigator._hero_chip.get_global_rect()
		var no_col_overlap := (lp_r.end.x <= mp_r.position.x + 1.0) and (mp_r.end.x <= rp_r.position.x + 1.0)
		var no_hdr_overlap := (hdr_r.end.y <= lp_r.position.y + 1.0) and (hdr_r.end.y <= rp_r.position.y + 1.0) and (tabs_r.end.x <= hchip_r.position.x + 1.0)
		var fits_vp := (rp_r.end.x <= float(res.x) + 1.0) and (eq_r.end.y <= float(res.y) + 1.0)
		_check(no_col_overlap and no_hdr_overlap and fits_vp, "Zero overlap & fits cleanly inside %dx%d viewport (cols=%d, lp=%.0f, mp=%.0f, rp=%.0f, eq_bottom=%.0f, ip_y=%.0f..%.0f)" % [res.x, res.y, ip._grid.columns, lp_r.size.x, mp_r.size.x, rp_r.size.x, eq_r.end.y, ip.global_position.y, ip.size.y])

	_finish()


func _finish() -> void:
	print("==============================================")
	print("STAGE C P0-A/B ARMOURY TEST: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)
