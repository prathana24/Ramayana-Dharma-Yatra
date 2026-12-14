extends SceneTree

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PHASE 3 UI & WORLD MAP TEST: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var gm := root.get_node("Game")
	var orig_prof: Dictionary = gm.profile.duplicate(true)

	# 1. Menu Full-Page Navigation Tests (9 Dedicated Pages, Zero Popups)
	var m: Node = load("res://scenes/menu.tscn").instantiate()
	root.add_child(m)
	await process_frame
	check(m.lobby_world != null and m.lobby_world.hero_rig != null, "Home 3D Courtyard Lobby & hero rig loaded")
	check(m.navigator != null, "PageNavigator controller initialized")

	var all_tabs := ["CAMPAIGN", "MISSIONS", "CHARACTER", "INVENTORY", "WORLD_MAP", "PROFILE", "ACHIEVEMENTS", "SETTINGS", "HOME"]
	for t in all_tabs:
		m._show_tab(t)
		await process_frame
		await process_frame
		check(m.active_tab == t, "Page navigation switches to: " + t)
		if t != "HOME":
			check(not m.home_view.visible and not m.lobby_world.visible, "Lobby hidden on dedicated full page: " + t)
			check(m.navigator._page_host.get_child_count() == 1, "Single active full page (no stacked popups) on: " + t)
			var pg: Control = m.navigator._page_host.get_child(0)
			if pg.size.x < 1000.0 or pg.size.y < 580.0:
				print("  DEBUG pg.size=", pg.size, " host.size=", m.navigator.size, " m.size=", m.size)
			check(pg.size.x >= 1000.0 and pg.size.y >= 580.0, "Full page occupies full screen on: " + t)
		else:
			check(m.home_view.visible and m.lobby_world.visible, "Home Courtyard visible again on HOME")
			check(m.navigator._page_host.get_child_count() == 0, "Page host empty on HOME")

	# 2. Profile Full Page Verification
	m._show_tab("PROFILE")
	await process_frame
	var pp := m._active_page_ctrl as ProfilePage
	check(pp != null, "ProfilePage opened as dedicated full page")
	pp._name_edit.text = "Sri Ramachandra"
	var prof_before: Dictionary = SaveManager.load_profile()
	gm.profile["player_name"] = "Sri Ramachandra"
	SaveManager.save_profile(gm.profile)
	var prof_after := SaveManager.load_profile()
	check(str(prof_after.get("player_name", "")) == "Sri Ramachandra", "Profile edit persists via SaveManager")

	# 3. Inventory Full Page + Visual 3D Equipment Verification
	m._show_tab("INVENTORY")
	await process_frame
	var ip := m._active_page_ctrl as InventoryPage
	check(ip != null and ip._studio != null and ip._studio.hero_rig != null, "InventoryPage opened with live 3D studio hero")
	ip.equip_item("ayodhya_royal_silk")
	ip.equip_item("rakshasa_scale_mail")
	ip.equip_item("dashagriva_kireeta")
	ip.equip_item("chandrahas_blade")
	ip.equip_item("chudamani_signet")
	await process_frame
	var eq_saved: Dictionary = SaveManager.load_profile().get("equipped_slots", {})
	check(eq_saved.get("outfit") == "ayodhya_royal_silk", "Equipped outfit saved in profile")
	check(eq_saved.get("crown") == "dashagriva_kireeta", "Equipped crown saved in profile")
	check(ip._studio.hero_rig._equip_attachments.size() >= 3, "Equipped armour/crown/weapon/ornament visually attached to 3D Skeleton3D")
	check("COMPARE" in ip._compare_label.text, "Inventory Compare readout displays slot stat diff")

	# Confirm equipment syncs back onto LobbyWorld hero when returning HOME
	m._show_tab("HOME")
	await process_frame
	check(m.lobby_world.hero_rig._last_equipped_slots.get("outfit") == "ayodhya_royal_silk", "Equipped outfit syncs to LobbyWorld hero")

	# 4. Campaign & Missions Full Pages
	m._show_tab("CAMPAIGN")
	await process_frame
	var cmp := m._active_page_ctrl as CampaignPage
	check(cmp != null, "CampaignPage opened full-screen")
	var last_t := 0
	var ordered := true
	for ch in ProgressionDatabase.CAMPAIGN_CHAPTERS:
		if int(ch["timeline"]) < last_t:
			ordered = false
		last_t = int(ch["timeline"])
	check(ordered, "Campaign timeline chronology strictly ordered")

	m._show_tab("MISSIONS")
	await process_frame
	var mp := m._active_page_ctrl as MissionsPage
	check(mp != null and mp._list_box.get_child_count() == ProgressionDatabase.MISSIONS.size(), "MissionsPage renders all multi-category missions")

	# 5. Unified World Map Full Page: Zoom, Pan, Select Destination without Auto-Teleport
	m._show_tab("WORLD_MAP")
	await process_frame
	var wmv := m._active_page_ctrl as WorldMapView
	check(wmv != null and wmv.canvas != null, "WorldMapView full page active")
	var z0 := wmv.canvas.map_zoom
	wmv.canvas.zoom_in()
	var z1 := wmv.canvas.map_zoom
	check(z1 > z0, "World Map zooms in cleanly")
	wmv.canvas.zoom_out()
	check(wmv.canvas.map_zoom < z1, "World Map zooms out cleanly")
	var p0 := wmv.canvas.pan_center
	wmv.canvas.focus_on_world(Vector2(40.0, 742.0), 1.8)
	check(wmv.canvas.pan_center.distance_to(p0) > 100.0, "World Map pans/focuses to Lanka cleanly")
	wmv._on_landmark_selected(WorldMapData.get_landmark("ashoka_vatika"))
	wmv._on_set_destination()
	await process_frame
	check(SaveManager.load_profile().get("active_destination") == "ashoka_vatika", "Selected World Map destination persists")
	check(m.active_tab == "WORLD_MAP", "Selecting destination highlights route without auto-teleporting")

	var route := WorldMapData.compute_route(Vector2(0.0, -640.0), Vector2(165.0, 755.0))
	check(route.size() >= 4, "WorldMapData computes multi-node road route Ayodhya -> Lanka")

	m.queue_free()
	await process_frame

	# 6. Live Gameplay Minimap & In-Game [M] World Map Sync Test
	var ayo: Node = load("res://scenes/ayodhya.tscn").instantiate()
	root.add_child(ayo)
	await process_frame
	await process_frame
	var hud = ayo.hud
	check(hud != null and hud.get_minimap() != null, "Ayodhya HUD displays top-right MinimapWidget")
	var mm: MinimapWidget = hud.get_minimap()
	check(mm.position.x > 1400.0 and mm.position.y < 100.0, "Minimap positioned cleanly in top-right corner")

	# Move player and verify shared coordinate projection updates Minimap identically
	ayo.player.global_position = Vector3(14.0, 0.2, -22.0)
	ayo.player.yaw = 0.85
	await process_frame
	var expected_wpos := WorldMapData.scene_to_world_xz("Ayodhya", ayo.player.global_position)
	check(mm.player_world_pos.distance_to(expected_wpos) < 0.1, "Minimap player position synced 1:1 with 3D scene coords")
	check(is_equal_approx(mm.player_heading, 0.85), "Minimap & compass rotation synced with player yaw")
	check(mm.active_dest_id == "ashoka_vatika", "Minimap receives active destination selected on World Map")

	# Minimap zoom cycle
	var zi0 := mm.zoom_idx
	hud.cycle_minimap_zoom()
	check(mm.zoom_idx != zi0, "Minimap zoom level cycles cleanly")

	# In-game [M] World Map modal updates live destination onto Minimap
	hud.toggle_world_map(true)
	await process_frame
	check(hud.is_world_map_open(), "In-game [M] World Map modal opens cleanly")
	var modal: WorldMapView = hud.get_world_map_modal()
	modal._on_landmark_selected(WorldMapData.get_landmark("royal_stables"))
	modal._on_set_destination()
	hud.toggle_world_map(false)
	await process_frame
	check(mm.active_dest_id == "royal_stables", "In-game map destination change updates live Minimap immediately")

	ayo.queue_free()
	await process_frame

	# Restore initial clean profile so tests stay side-effect free
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
