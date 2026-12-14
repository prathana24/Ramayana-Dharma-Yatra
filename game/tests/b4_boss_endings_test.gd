extends SceneTree

## B4 Hero Spawn Filter, F5 Demo Menu, 3-Phase Ravana Boss (Divine Arrows Final Phase), Victory & Defeat Endings Test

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
	var gm := root.get_node_or_null("Game")
	var wc := root.get_node_or_null("WorldConfig")
	_check(gm != null and wc != null, "Game & WorldConfig autoloads present")
	if gm == null or wc == null:
		_finish()
		return

	# 1. Hero Spawn Filter across all 5 character IDs
	for hid in ["rama", "lakshmana", "hanuman", "ravana", "jatayu"]:
		var fil: Dictionary = scdb.hero_spawn_filter(hid)
		var expect_rav: bool = (hid == "rama")
		_check(bool(fil.get("spawn_ravana", false)) == expect_rav, "hero_spawn_filter('%s').spawn_ravana == %s" % [hid, str(expect_rav)])

	# 2. Boot OpenWorld as non-Rama ('ravana') -> _ravana_boss must be null
	gm.selected_character = "ravana"
	gm.pending_save_data = {}
	gm.pending_spawn_logical = Vector3(0.0, 0.0, 6080.0)
	var ow_sc: PackedScene = load("res://scenes/open_world.tscn")
	var ow_other := ow_sc.instantiate()
	root.add_child(ow_other)
	await create_timer(0.25).timeout
	_check(ow_other._ravana_boss == null, "OpenWorld does NOT spawn Ravana boss when playing as Ravana")
	ow_other.queue_free()
	await process_frame

	# 3. Boot OpenWorld as Rama -> F5 Demo Menu 5 presets + Pre-boss warning + 3-Phase Ravana + Endings
	gm.selected_character = "rama"
	gm.pending_save_data = {}
	gm.pending_spawn_logical = Vector3.INF
	var ow := ow_sc.instantiate()
	root.add_child(ow)
	await create_timer(0.30).timeout
	_check(ow._ravana_boss != null, "OpenWorld spawns Ravana boss for Rama")

	for preset in ["forest", "mid_forest_geared", "ram_setu", "lanka", "ravana_arena"]:
		var ok: bool = ow.trigger_demo_shortcut(preset)
		await process_frame
		_check(ok and ow.player.hp > 0.0 and ow.player.hunger > 0.0, "F5 Demo Shortcut '%s' loads valid HP/hunger/mission" % preset)

	# Should now be at ravana_arena (~6092, within 135m of Ravana @ 6118)
	await create_timer(0.20).timeout
	_check(ow._boss_warn_shown, "Pre-boss readiness warning & auto-checkpoint triggered on Citadel approach")

	# Track Phase transitions firing strictly once each
	var phases_seen: Array[int] = []
	var boss = ow._ravana_boss
	boss.phase_changed.connect(func(np: int): phases_seen.append(np))

	# Damage into Phase 2 (<= 66% HP)
	var enemy_count_before: int = ow.enemies.size()
	boss.apply_damage(boss.max_hp * 0.42, Vector3.FORWARD, 1.0, 0.0, 0.0, "piercing")
	await process_frame
	_check(boss.phase == 2 and phases_seen == [2], "Ravana Phase 2 triggers cleanly once at <= 66%% HP (adds %d -> %d)" % [enemy_count_before, ow.enemies.size()])
	_check(ow.enemies.size() >= enemy_count_before + 2, "Phase 2 summons 2 Citadel Guard adds")

	# Damage into Phase 3 (<= 33% HP) and verify ordinary arrows CANNOT kill Ravana
	boss.apply_damage(boss.max_hp * 0.40, Vector3.FORWARD, 1.0, 0.0, 0.0, "piercing")
	await process_frame
	_check(boss.phase == 3 and phases_seen == [2, 3], "Ravana Phase 3 triggers cleanly once at <= 33%% HP")
	boss.apply_damage(9999.0, Vector3.FORWARD, 0.0, 0.0, 0.0, "ordinary")
	_check(boss.hp >= 1.0 and boss.ai_state != EnemyActor.State.DEFEATED, "Phase 3 Maya Barrier blocks ordinary arrows from killing Ravana (hp=%.1f)" % boss.hp)

	# Finish Ravana with Divine Astra arrow -> Victory Overlay
	boss.apply_damage(9999.0, Vector3.FORWARD, 1.0, 0.0, 0.0, "divine")
	await process_frame
	_check(boss.ai_state == EnemyActor.State.DEFEATED and ow._victory_panel.visible, "Divine Astra arrow defeats Ravana in Phase 3 & triggers Victory Overlay")
	ow._victory_panel.visible = false

	# 4. Defeat Overlay & Retry Restore without item duplication
	var ord_before: int = ow.player.get_loaded_arrows("ordinary") + ow.player.get_reserve_arrows("ordinary")
	var div_before: int = ow.player.get_loaded_arrows("divine") + ow.player.get_reserve_arrows("divine")
	ow._capture_checkpoint()
	# Spend arrows, then die -> Retry must restore exact checkpoint counts without duplicating
	ow.player.consume_active_arrow()
	ow.player.hp = 0.0
	ow.player._dead = true
	ow.player.died.emit()
	await process_frame
	_check(ow._defeat_panel.visible, "Player defeat shows Defeat Overlay")
	ow._restore_from_checkpoint()
	await process_frame
	var ord_after: int = ow.player.get_loaded_arrows("ordinary") + ow.player.get_reserve_arrows("ordinary")
	var div_after: int = ow.player.get_loaded_arrows("divine") + ow.player.get_reserve_arrows("divine")
	_check(not ow._defeat_panel.visible and not ow.player._dead and ow.player.hp > 50.0, "Retry restores Rama alive from checkpoint")
	_check(ord_after == ord_before and div_after == div_before, "Retry restores exact arrows without duplication (%d==%d, %d==%d)" % [ord_after, ord_before, div_after, div_before])

	_finish()


func _finish() -> void:
	print("==============================================")
	print("B4 BOSS & ENDINGS TEST: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)
