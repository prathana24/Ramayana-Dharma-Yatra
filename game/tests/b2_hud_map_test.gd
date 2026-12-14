extends SceneTree

## B2 BGMI-Inspired HUD, Fixed North-Up Minimap & Custom Map Marker Test Suite

var _fails := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  %s" % msg)
	else:
		print("FAIL  %s" % msg)
		_fails += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var game_al := root.get_node_or_null("Game")
	_check(game_al != null, "Game autoload loaded")
	if game_al == null:
		_finish()
		return
	game_al.selected_character = "rama"
	game_al.pending_save_data = {}
	game_al.pending_spawn_logical = Vector3(0.0, 0.0, -2796.0)

	var ow_sc: PackedScene = load("res://scenes/open_world.tscn")
	var ow := ow_sc.instantiate()
	root.add_child(ow)
	await create_timer(0.35).timeout

	var h = ow.hud
	var p = ow.player
	_check(h != null and p != null, "OpenWorld HUD & Player ready")
	if h == null or p == null:
		_finish()
		return

	# 1. Fixed North-Up Minimap check
	var mm = h.get_minimap()
	_check(mm != null and mm.north_up == true, "Minimap defaults to FIXED North-Up")
	mm.toggle_north_up()
	_check(mm.north_up == true, "Minimap cannot be switched to rotating mode (remains North-Up)")
	mm.update_navigation("OpenWorld", Vector2(0.0, -2796.0), 1.4, "panchavati_hermitage", [])
	await process_frame
	var north_pt: Vector2 = mm._map_surface._to_radar(Vector2(0.0, -2850.0))
	var center_pt: Vector2 = mm._map_surface._to_radar(Vector2(0.0, -2796.0))
	_check(north_pt.y < center_pt.y and absf(north_pt.x - center_pt.x) < 0.01, "North-Up radar keeps North strictly upward regardless of player yaw")

	# 2. Bottom-Center Ammo Card + Vitals Card live updates
	p.survival_state["arrows_reserve"]["divine"] = 3
	p.set_active_arrow("divine")
	p.reload_quiver()
	p.hunger = 22.0
	p.hp = 60.0
	p.start_timed_heal("herbal_poultice")
	await create_timer(0.15).timeout
	_check("DIVINE" in h._arrow_badge_lbl.text and h._ammo_count_lbl.text == "3 / 0", "Bottom-Center AmmoCard highlights Divine arrows & Loaded/Reserve (3 / 0)")
	_check("HUNGRY" in h._hunger_label.text and h._heal_chan_bar.visible, "VitalsCard shows low-hunger warning & active timed-heal progress bar")
	p.cancel_healing("")

	# 3. Multi-Resolution Non-Overlap HUD Check (720p, 1080p, 1440p)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = res
		await create_timer(0.10).timeout
		var r_info: Rect2 = h._info_card.get_global_rect()
		var r_obj: Rect2 = h._obj_card.get_global_rect()
		var r_mm: Rect2 = mm.get_global_rect()
		var r_vit: Rect2 = h._vitals_card.get_global_rect()
		var r_ammo: Rect2 = h._ammo_card.get_global_rect()
		var r_act: Rect2 = h._action_card.get_global_rect()
		var top_ok := (r_info.end.x <= r_obj.position.x + 2.0) and (r_obj.end.x <= r_mm.position.x + 2.0)
		var bot_ok := (r_vit.end.x <= r_ammo.position.x + 2.0) and (r_ammo.end.x <= r_act.position.x + 2.0)
		var vp_ok := r_act.end.x <= float(res.x) + 2.0 and r_mm.end.x <= float(res.x) + 2.0 and r_ammo.end.y <= float(res.y) + 2.0
		_check(top_ok and bot_ok and vp_ok, "Zero HUD overlap & fits inside %dx%d viewport" % [res.x, res.y])

	# 4. Custom Map Marker Place / Replace / Remove & World Coordinate Sync
	var wmv = h.get_world_map_modal()
	_check(wmv != null and wmv.canvas != null, "WorldMapModal & canvas available")
	wmv.canvas.set_custom_marker(Vector2(180.0, -2500.0))
	_check(wmv.canvas.has_custom_marker and wmv.canvas.custom_marker_pos.distance_to(Vector2(180.0, -2500.0)) < 0.01, "Custom map marker placed accurately")
	var gs := root.get_node_or_null("GuidanceSystem")
	_check(gs != null and gs.has_manual_dest and gs.manual_dest_id == "__custom_marker__", "Custom map marker updates GuidanceSystem destination")
	wmv.canvas.set_custom_marker(Vector2(-320.0, 4200.0))
	_check(gs.manual_dest_pos.distance_to(Vector3(-320.0, gs.manual_dest_pos.y, 4200.0)) < 0.5, "Replacing custom marker updates GuidanceSystem coordinates")
	wmv.canvas.clear_custom_marker()
	_check(not wmv.canvas.has_custom_marker and not gs.has_manual_dest, "Clearing custom marker removes destination cleanly")

	_finish()


func _finish() -> void:
	print("==============================================")
	print("B2 HUD & MAP TEST: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)
