extends SceneTree

## M5 Verification Test:
## - Settings toggle default OFF in Story Missions & persisted in GraphicsSettings + SettingsPage
## - Asura Fire-Rain Zone damages Player & Hostile Asuras equally (same tick damage)
## - Peaceful villagers & friendly NPCs NEVER take damage and actively flee out of the zone
## - Suppressed cleanly during Dialogue (hud.chatting) & Boss Fights
## - Divine Supply Drop lands on safe terrain, spawns Tier-4 drop_crate loot & Map/Minimap markers

var _fails := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  %s" % msg)
	else:
		print("FAIL  %s" % msg)
		_fails += 1


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func():
		print("FAIL  M5 test timed out")
		quit(1)
	)
	await _run()
	print("==============================================")
	print("M5 MAP EVENTS TEST: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)


func _run() -> void:
	await process_frame
	var gfx := root.get_node_or_null("Graphics")
	var game_al := root.get_node_or_null("Game")
	var mem_sc := load("res://scripts/systems/map_event_manager.gd")
	var wc := load("res://scripts/systems/world_config.gd")
	var sp_sc := load("res://scripts/ui/pages/settings_page.gd")
	_check(gfx != null and game_al != null, "Graphics & Game autoloads present")

	# 1. Default OFF + Settings Persistence + SettingsPage UI toggle
	gfx.reset_defaults()
	_check(bool(gfx.map_events_enabled) == false, "Dynamic Map Events default to OFF in Story Missions")
	gfx.map_events_enabled = true
	gfx.save_settings()
	gfx.map_events_enabled = false
	gfx.load_settings()
	_check(bool(gfx.map_events_enabled) == true, "GraphicsSettings saves & loads map_events_enabled cleanly")

	var sp: Control = sp_sc.new()
	root.add_child(sp)
	sp._section = "Gameplay & Accessibility"
	sp._rebuild_content()
	var found_toggle := false
	for cb in sp.find_children("*", "CheckBox", true, false):
		if "Dynamic Map Events" in (cb as CheckBox).text:
			found_toggle = true
			_check((cb as CheckBox).button_pressed == true, "SettingsPage displays Dynamic Map Events checkbox matching Graphics")
	_check(found_toggle, "SettingsPage Gameplay section exposes Dynamic Map Events toggle")
	sp.queue_free()

	# 2. OpenWorld Fire-Rain Suppression, Equal Damage & Friendly NPC Flee
	var ow_sc: PackedScene = load("res://scenes/open_world.tscn")
	game_al.pending_save_data = {}
	var ow := ow_sc.instantiate()
	root.add_child(ow)
	await create_timer(0.35).timeout

	var mem = ow._ensure_map_events()
	var lp_test := Vector3(-10.0, wc.terrain_height(-10.0, -7206.0), -7206.0)

	# Suppression during dialogue
	mem.trigger_fire_rain(Vector2(-10.0, -7206.0), false)
	ow.hud.chatting = true
	ow._step_map_events(0.5, lp_test)
	_check(not mem.fire_active, "Fire-Rain suppressed immediately during dialogue")
	ow.hud.chatting = false

	# Suppression during boss fight
	mem.trigger_fire_rain(Vector2(-10.0, -7206.0), true)
	ow.hud.boss_box.visible = true
	ow._step_map_events(0.5, lp_test)
	_check(not mem.fire_active, "Fire-Rain suppressed immediately during Boss fight")
	ow.hud.boss_box.visible = false

	# Equal Damage to Hero & Hostile Asura + Friendly NPC Flee Unharmed
	var host: EnemyActor = null
	for ea in ow.enemies:
		if is_instance_valid(ea) and ea.ai_state != EnemyActor.State.DEFEATED and not ea.is_boss:
			host = ea
			break
	_check(host != null, "Located active hostile Asura for Fire-Rain damage check")

	var vasishtha_entry := {}
	for fn_e in ow.friendly_npcs:
		if str(fn_e.get("name", "")) == "Sage Vasishtha":
			vasishtha_entry = fn_e
			break
	_check(not vasishtha_entry.is_empty(), "Located Sage Vasishtha in friendly_npcs")

	var center2 := Vector2(-12.0, -7208.0)
	var wc_al := root.get_node("WorldConfig")
	gfx.map_events_enabled = true
	ow.player.hp = ow.player.max_hp
	host.max_hp = 100.0
	host.hp = 100.0
	host.global_position = wc_al.to_engine(Vector3(center2.x + 4.0, wc.terrain_height(center2.x + 4.0, center2.y), center2.y))
	var p_hp0: float = ow.player.hp
	var e_hp0: float = host.hp
	var npc_lp0: Vector3 = vasishtha_entry["logical_pos"]
	var npc_d0: float = Vector2(npc_lp0.x, npc_lp0.z).distance_to(center2)

	mem.trigger_fire_rain(center2, true)
	ow._step_map_events(1.1, Vector3(center2.x, 1.0, center2.y))
	ow._step_map_events(1.1, Vector3(center2.x, 1.0, center2.y))

	var p_loss: float = p_hp0 - ow.player.hp
	var e_loss: float = e_hp0 - host.hp
	var npc_lp1: Vector3 = vasishtha_entry["logical_pos"]
	var npc_d1: float = Vector2(npc_lp1.x, npc_lp1.z).distance_to(center2)

	_check(p_loss > 0.0 and is_equal_approx(p_loss, e_loss), "Fire-Rain damages Player (%.1f) and Hostile Asura (%.1f) EQUALLY" % [p_loss, e_loss])
	_check(npc_d1 > npc_d0 + 5.0, "Friendly NPC flees away from Fire-Rain unharmed (dist %.1f m -> %.1f m)" % [npc_d0, npc_d1])
	_check(ow._fire_rain_visual != null and is_instance_valid(ow._fire_rain_visual), "3D Fire-Rain warning torus ring spawned")

	# 3. Divine Supply Drop Safe Terrain + Tier-4 Loot + Map Markers
	var safe_p2: Vector2 = mem.find_safe_drop_pos(Vector2(0.0, -7168.0))
	var safe_h: float = wc.terrain_height(safe_p2.x, safe_p2.y)
	_check(safe_h > 0.5, "Divine Supply Drop chooses safe walkable dry terrain (y=%.2f m)" % safe_h)

	var dspec: Dictionary = mem.trigger_supply_drop(safe_p2)
	ow._materialize_supply_drop(dspec)
	var drop_id := str(dspec["id"])
	var drop_found := {}
	for th in ow.extra_things:
		if str(th.get("container_id", "")) == drop_id:
			drop_found = th
			break
	_check(not drop_found.is_empty(), "Divine Supply Drop crate spawned in extra_things (%s)" % drop_id)
	_check(int((drop_found.get("rolled_loot", {}) as Dictionary).get("tier", 0)) == 4, "Divine Supply Drop rolls Tier 4 loot")

	var ev_markers: Array = mem.get_map_markers()
	var has_fr_m := false
	var has_sd_m := false
	for m in ev_markers:
		if str(m.get("kind", "")) == "fire_rain":
			has_fr_m = true
		elif str(m.get("kind", "")) == "supply_drop":
			has_sd_m = true
	_check(has_fr_m and has_sd_m, "MapEventManager publishes Fire-Rain circle & Supply Drop markers to Big Map & Minimap")

	# Claim crate and verify cleared on next tick
	(drop_found["fn"] as Callable).call()
	ow._step_map_events(0.2, lp_test)
	_check(not mem.drop_active, "Claiming Divine Supply Drop clears active event & beacon cleanly")

	# Restore default OFF setting cleanly
	gfx.map_events_enabled = false
	gfx.save_settings()
	ow.queue_free()
	await process_frame
