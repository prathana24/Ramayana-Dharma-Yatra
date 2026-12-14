extends SceneTree

## B1 Survival, Combat, Bag Capacity, Enemy Archetypes & Lakshmana Companion Test Suite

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
	var scdb := preload("res://scripts/systems/survival_combat_db.gd")
	var fr := preload("res://scripts/systems/faction_rules.gd")
	var ea_cls := preload("res://scripts/entities/enemy_actor.gd")
	var sm := load("res://scripts/systems/save_manager.gd")

	# 1. FactionRules.can_damage matrix
	_check(fr.can_damage("rama", "hostile_asura"), "FactionRules: Rama can damage hostile Asura")
	_check(fr.can_damage("lakshmana", "hostile_asura"), "FactionRules: Lakshmana can damage hostile Asura")
	_check(not fr.can_damage("rama", "friendly_npc"), "FactionRules: Rama CANNOT damage friendly NPC")
	_check(not fr.can_damage("lakshmana", "friendly_npc"), "FactionRules: Lakshmana CANNOT damage friendly NPC")
	_check(not fr.can_damage("rama", "lakshmana"), "FactionRules: Rama CANNOT damage Lakshmana")

	# 2. Boot OpenWorld as Rama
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

	var p: Player = ow.player
	var lc = ow.lakshmana_companion
	_check(p != null and is_instance_valid(p), "OpenWorld Player spawned")
	_check(lc != null and is_instance_valid(lc), "Lakshmana AI companion spawned for Rama")
	if p == null or lc == null:
		_finish()
		return

	# 3. Arrow consume, zero-ammo block & reload
	p.survival_state["arrows_loaded"]["ordinary"] = 1
	p.survival_state["arrows_reserve"]["ordinary"] = 6
	p.set_active_arrow("ordinary")
	var s1: Dictionary = p.consume_active_arrow()
	var s2: Dictionary = p.consume_active_arrow()
	_check(bool(s1.get("ok", false)) and not bool(s2.get("ok", false)), "Quiver consumes arrow and blocks firing at 0 loaded")
	_check(p.reload_quiver() and p.get_loaded_arrows("ordinary") == 6, "Reload transfers reserve arrows into quiver")

	# 4. Bow switch & arrow switch
	p.survival_state["unlocked_bows"] = ["kodanda_bow", "tapasvi_ash_bow"]
	var bow_next: String = p.switch_bow_next()
	_check(bow_next == "tapasvi_ash_bow", "Bow switching works cleanly (%s)" % bow_next)
	p.survival_state["arrows_reserve"]["fire"] = 5
	p.set_active_arrow("fire")
	_check(p.get_active_arrow() == "fire", "Arrow type switching selects fire arrows")

	# 5. Combat against EVERY enemy archetype + fire burn + piercing armor pen
	var archetypes := ["rakshasa", "armed_asura", "archer", "shield_guard", "giant", "commander"]
	var dummy_root := Node3D.new()
	ow.entities_root.add_child(dummy_root)
	var all_archetypes_ok := true
	for ak in archetypes:
		var e: EnemyActor = ea_cls.spawn_enemy(dummy_root, Vector3(10, 0, 10), ak, ak.capitalize(), false, 77)
		if ak == "shield_guard":
			# Compare ordinary vs piercing damage on shield_guard
			var hp_before_ord := e.hp
			e.apply_damage(20.0, Vector3.FORWARD, 0.0, 0.0, 0.0, "ordinary")
			var dmg_ord := hp_before_ord - e.hp
			var hp_before_pierce := e.hp
			e.apply_damage(20.0, Vector3.FORWARD, 0.85, 0.0, 0.0, "piercing")
			var dmg_pierce := hp_before_pierce - e.hp
			_check(dmg_pierce > dmg_ord * 1.4, "Piercing arrows bypass shield_guard armor (ord=%.1f, pierce=%.1f)" % [dmg_ord, dmg_pierce])
		elif ak == "armed_asura":
			e.apply_damage(10.0, Vector3.FORWARD, 0.0, 8.0, 2.0, "fire")
			var hp_burn_start := e.hp
			for _i in range(15):
				e.update_ai(0.1, Vector3(50, 0, 50))
			_check(e.hp < hp_burn_start - 4.0, "Fire arrow burn DoT ticks enemy HP down (%.1f -> %.1f)" % [hp_burn_start, e.hp])
		# Defeat archetype
		e.apply_damage(9999.0, Vector3.FORWARD, 1.0, 0.0, 0.0, "divine")
		if e.ai_state != EnemyActor.State.DEFEATED:
			all_archetypes_ok = false
	_check(all_archetypes_ok, "All 6 non-boss enemy archetypes spawned, fought, and defeated")

	# 6. Enemy leash enforcement
	var leash_e: EnemyActor = ea_cls.spawn_enemy(dummy_root, Vector3(0, 0, 0), "rakshasa", "Leash Probe", false, 88)
	leash_e.ai_state = EnemyActor.State.CHASE
	leash_e.global_position = Vector3(50.0, 0.0, 0.0)
	leash_e.update_ai(0.2, Vector3(60.0, 0.0, 0.0))
	_check(leash_e.ai_state == EnemyActor.State.PATROL, "Enemy exceeding leash_range returns to PATROL state")

	# 7. Hunger decay, stamina penalty, food restore, timed heal & interrupt
	p.hunger = 20.0
	p.stamina = 10.0
	p._physics_process(0.5)
	var low_hunger_stam: float = p.stamina
	p.hunger = 95.0
	p.stamina = 10.0
	p._physics_process(0.5)
	_check(p.stamina > low_hunger_stam, "Low hunger reduces stamina regen (%.2f vs %.2f)" % [low_hunger_stam, p.stamina])
	p.hunger = 40.0
	p.add_consumable("forest_fruits", 1)
	_check(p.consume_food("forest_fruits") and p.hunger > 55.0, "Food restores hunger cleanly (%.1f)" % p.hunger)

	p.hp = 50.0
	_check(p.start_timed_heal("herbal_poultice") and p.healing_active, "Timed healing starts")
	p.take_damage(5.0)
	_check(not p.healing_active, "Taking damage interrupts timed healing")
	p.hp = 50.0
	p.add_consumable("herbal_poultice", 1)
	p.start_timed_heal("herbal_poultice")
	p.healing_elapsed = p.healing_duration
	p._physics_process(0.05)
	_check(p.hp > 60.0 and not p.healing_active, "Completed timed heal restores HP (%.1f)" % p.hp)

	# 8. Armour DEF reduces incoming damage
	p._invuln = 0.0
	p.equip_def_factor = 1.0
	p.hp = 100.0
	p.take_damage(20.0)
	var dmg_no_def: float = 100.0 - p.hp
	p._invuln = 0.0
	p.equip_def_factor = 0.65
	p.hp = 100.0
	p.take_damage(20.0)
	var dmg_with_def: float = 100.0 - p.hp
	_check(dmg_with_def < dmg_no_def, "Armour DEF mitigates incoming damage (no_def=%.1f, def35%%=%.1f)" % [dmg_no_def, dmg_with_def])

	# 9. Bag capacity limit & drop
	p.survival_state["arrows_reserve"] = {"ordinary": 1000, "fire": 0, "piercing": 0, "divine": 0}
	var overflow_added: int = p.add_ammo("ordinary", 500)
	_check(overflow_added == 0, "Bag weight/slot capacity blocks overflow pickup")
	_check(p.drop_arrows("ordinary", 50) and int(p.survival_state["arrows_reserve"]["ordinary"]) == 950, "Drop frees arrow capacity cleanly")

	# 10. Lakshmana companion follow, fight, knockdown/revive & save/load
	var prev_lpos: Vector3 = lc.global_position
	p.global_position += Vector3(22.0, 0.0, 0.0)
	var wc := root.get_node_or_null("WorldConfig")
	for _j in range(25):
		lc.update_companion(0.1, p, [], wc)
	_check(lc.global_position.distance_to(prev_lpos) > 5.0, "Lakshmana companion actively follows Rama")
	lc.apply_damage(999.0)
	_check(lc.knocked_down, "Lakshmana enters downed state at 0 HP")
	lc.revive()
	_check(not lc.knocked_down and lc.hp > 50.0, "Lakshmana recovers cleanly on revive")

	# 11. Save/load survival_state & companion_state
	ow.save_current_progress(false)
	var loaded: Dictionary = sm.load_game()
	_check(loaded.get("survival_state") is Dictionary and loaded.get("companion_state") is Dictionary, "SaveManager persists survival_state and companion_state")

	_finish()


func _finish() -> void:
	print("==============================================")
	print("B1 SURVIVAL & COMBAT TEST: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)
