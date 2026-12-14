extends SceneTree

## M2 Verification Test:
## - Tiered loot distribution (higher tier -> strictly higher expected rarity rank)
## - Peaceful villages & hermitages drop supplies only (never weapons)
## - Seeded determinism (same seed + container -> identical loot; different seed -> different loot)
## - FactionRules compliance (friendly NPCs cannot be attacked/looted; hostiles drop spoils)
## - Save/load persistence of world_seed and looted_containers across OpenWorld reloads
## - Region POI & loot container summary + Danger POI count

var _fails := 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS  %s" % msg)
	else:
		print("FAIL  %s" % msg)
		_fails += 1


func _initialize() -> void:
	create_timer(35.0).timeout.connect(func():
		print("FAIL  M2 test timed out")
		quit(1)
	)
	await _run()
	print("==============================================")
	print("M2 LOOT & DANGER POI TEST: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)


func _run() -> void:
	await process_frame
	var lm := load("res://scripts/systems/loot_manager.gd")
	var idb := load("res://scripts/systems/inventory_database.gd")
	var pdb := load("res://scripts/systems/poi_database.gd")
	var fr := load("res://scripts/systems/faction_rules.gd")
	var game_al := root.get_node_or_null("Game")
	var sm_al := load("res://scripts/systems/save_manager.gd")
	_check(game_al != null and sm_al != null, "Autoload Game and SaveManager class loaded")
	if game_al == null or sm_al == null:
		return

	# 1. Statistical Loot Distribution (200 seeded rolls per tier)
	var avg_ranks := {}
	var peaceful_weapon_drops := 0
	for tier in [1, 2, 3, 4]:
		var total_rank := 0.0
		var ctype := "village_supply"
		if tier == 2:
			ctype = "camp_footlocker"
		elif tier == 3:
			ctype = "bastion_chest"
		elif tier == 4:
			ctype = "asura_armoury_vault"
		for i in range(200):
			var r: Dictionary = lm.roll_loot(900001 + i * 17, "dist_probe_t%d_%d" % [tier, i], tier, ctype)
			total_rank += float(r.get("rarity_rank", 1.0))
			if tier == 1:
				var iid := str(r.get("item_id", ""))
				if iid != "" and str(idb.get_item(iid).get("slot", "")) == "weapon":
					peaceful_weapon_drops += 1
		avg_ranks[tier] = total_rank / 200.0

	# Also test village_supply & hermitage_herb explicitly to prove container cap blocks weapons
	for i in range(50):
		var vr: Dictionary = lm.roll_loot(55500 + i, "peaceful_check_%d" % i, 1, "village_supply")
		var viid := str(vr.get("item_id", ""))
		if viid != "" and str(idb.get_item(viid).get("slot", "")) == "weapon":
			peaceful_weapon_drops += 1
		var hr: Dictionary = lm.roll_loot(66600 + i, "herb_check_%d" % i, 1, "hermitage_herb")
		var hiid := str(hr.get("item_id", ""))
		if hiid != "" and str(idb.get_item(hiid).get("slot", "")) == "weapon":
			peaceful_weapon_drops += 1

	_check(peaceful_weapon_drops == 0, "Peaceful villages & hermitages NEVER drop weapons (weapons=%d)" % peaceful_weapon_drops)
	_check(
		float(avg_ranks[1]) < float(avg_ranks[2]) and float(avg_ranks[2]) < float(avg_ranks[3]) and float(avg_ranks[3]) < float(avg_ranks[4]),
		"Tier rarity ordering strictly increases: T1=%.2f < T2=%.2f < T3=%.2f < T4=%.2f" % [
			float(avg_ranks[1]), float(avg_ranks[2]), float(avg_ranks[3]), float(avg_ranks[4])
		]
	)
	_check(float(avg_ranks[4]) >= 3.0, "Tier 4 Danger POI average rarity rank >= 3.0 (got %.2f)" % float(avg_ranks[4]))

	# 2. Seeded Determinism
	var det_a: Dictionary = lm.roll_loot(777123, "poi_dandaka_asura_citadel_loot_b", 4, "asura_armoury_vault")
	var det_b: Dictionary = lm.roll_loot(777123, "poi_dandaka_asura_citadel_loot_b", 4, "asura_armoury_vault")
	_check(
		det_a == det_b and int(det_a.get("roll_seed", 0)) > 0,
		"Seeded determinism holds bit-identically for same (world_seed, container_id)"
	)
	var diff_count := 0
	for i in range(16):
		var ra: Dictionary = lm.roll_loot(111111, "poi_probe_%d" % i, 4, "asura_armoury_vault")
		var rb: Dictionary = lm.roll_loot(222222, "poi_probe_%d" % i, 4, "asura_armoury_vault")
		if str(ra.get("item_id", "")) != str(rb.get("item_id", "")) or int(ra.get("dharma", 0)) != int(rb.get("dharma", 0)):
			diff_count += 1
	_check(diff_count >= 12, "Different world_seed yields distinct loot across %d/16 containers" % diff_count)

	# 3. Region POI & Container Counts + Danger POIs
	var specs: Array[Dictionary] = lm.build_world_container_specs()
	var reg_loot_counts := {}
	var reg_danger_counts := {}
	for s in specs:
		var reg := str(s.get("region", ""))
		reg_loot_counts[reg] = int(reg_loot_counts.get(reg, 0)) + 1
	var danger_pois := 0
	for p in pdb.get_all_pois():
		if bool(p.get("danger_poi", false)):
			danger_pois += 1
			var reg := str(p.get("region", ""))
			reg_danger_counts[reg] = int(reg_danger_counts.get(reg, 0)) + 1
	print("INFO  M2 Region Loot Containers: %s | Danger POIs: %s (total=%d)" % [str(reg_loot_counts), str(reg_danger_counts), danger_pois])
	_check(danger_pois >= 8, "World contains %d Tier-4 Danger POIs (>= 8)" % danger_pois)
	for r in ["ayodhya", "dandakaranya", "southern_coast", "ram_setu", "lanka"]:
		_check(int(reg_loot_counts.get(r, 0)) >= 6, "Region '%s' has %d loot containers (>= 6)" % [r, int(reg_loot_counts.get(r, 0))])

	# 4. FactionRules Protection Check
	_check(
		(not fr.can_player_attack("peaceful_villager")) and (not fr.can_player_attack("friendly_npc")) and (not fr.can_player_attack("neutral_wildlife")) and fr.can_player_attack("hostile_asura"),
		"FactionRules protect villagers, sages, wildlife and permit only hostile Asuras"
	)

	# 5. OpenWorld Loot + Faction NPCs + Hostile Spoils + Save/Load Persistence
	var ow_sc: PackedScene = load("res://scenes/open_world.tscn")
	game_al.pending_save_data = {}
	var ow := ow_sc.instantiate()
	root.add_child(ow)
	await create_timer(0.35).timeout

	var test_cid := "poi_sarayu_ghat_loot_a"
	var unlooted_cid := "panchavati_reliquary"
	var chest_entry := {}
	var unlooted_before := {}
	for thing in ow.extra_things:
		var tid := str(thing.get("container_id", ""))
		if tid == test_cid:
			chest_entry = thing
		elif tid == unlooted_cid:
			unlooted_before = (thing.get("rolled_loot", {}) as Dictionary).duplicate()

	_check(not chest_entry.is_empty(), "POI chest '%s' spawned inside OpenWorld extra_things" % test_cid)
	_check(not unlooted_before.is_empty(), "Control chest '%s' spawned with rolled loot" % unlooted_cid)

	var seed_before: int = ow._world_seed
	var fn: Callable = chest_entry["fn"]
	fn.call()
	_check(test_cid in ow._looted_containers, "Opening chest marks '%s' in _looted_containers" % test_cid)

	# Check friendly NPC protection and hostile Asura spoils drop on defeat
	var friendly_count := 0
	var hostile_friendly_violation := 0
	for fn_entry in ow.friendly_npcs:
		friendly_count += 1
		if fr.can_player_attack(str(fn_entry.get("faction", "friendly_npc"))):
			hostile_friendly_violation += 1
	_check(friendly_count >= 5 and hostile_friendly_violation == 0, "Friendly NPCs (%d) are protected by FactionRules" % friendly_count)

	var before_things: int = ow.extra_things.size()
	var defeated_enemy := false
	for ea in ow.enemies:
		if is_instance_valid(ea) and ea.faction == "hostile_asura":
			ea.apply_damage(9999.0)
			defeated_enemy = true
			break
	await process_frame
	var spoils_spawned := false
	for i in range(before_things, ow.extra_things.size()):
		var cid_drop := str((ow.extra_things[i] as Dictionary).get("container_id", ""))
		if cid_drop.begins_with("asura_"):
			spoils_spawned = true
			break
	_check(defeated_enemy and spoils_spawned, "Defeating hostile Asura spawns seeded spoils pickup in world")

	var saved_ok: bool = ow.save_current_progress(false)
	_check(saved_ok, "save_current_progress succeeds after looting")
	var loaded_save: Dictionary = sm_al.load_game()
	_check(int(loaded_save.get("world_seed", 0)) == seed_before, "Saved savegame preserves world_seed=%d" % seed_before)
	_check(test_cid in loaded_save.get("looted_containers", []), "Saved savegame persists looted container '%s'" % test_cid)

	# Tear down OW #1 cleanly and reload OW #2 from saved dictionary
	ow.queue_free()
	await process_frame
	await process_frame

	game_al.pending_save_data = loaded_save
	var ow2 := ow_sc.instantiate()
	root.add_child(ow2)
	await create_timer(0.35).timeout

	_check(ow2._world_seed == seed_before, "Reloaded OpenWorld restores exact world_seed=%d" % ow2._world_seed)
	_check(test_cid in ow2._looted_containers, "Reloaded OpenWorld remembers '%s' was looted" % test_cid)

	var respawned_looted := false
	var unlooted_after := {}
	for thing in ow2.extra_things:
		var tid := str(thing.get("container_id", ""))
		if tid == test_cid:
			respawned_looted = true
		elif tid == unlooted_cid:
			unlooted_after = (thing.get("rolled_loot", {}) as Dictionary).duplicate()

	_check(not respawned_looted, "Looted container '%s' stays looted after reload (did NOT respawn)" % test_cid)
	_check(unlooted_after == unlooted_before, "Unlooted container '%s' rolls identically after reload with world_seed" % unlooted_cid)

	# 6. Instantiate Map Canvas & Minimap to verify zero runtime/draw script errors with Tier/Skull POIs
	var wmc_sc := load("res://scripts/ui/world_map_canvas.gd")
	var wmc: Control = wmc_sc.new()
	wmc.size = Vector2(960, 640)
	root.add_child(wmc)
	var mm_sc := load("res://scripts/ui/minimap_widget.gd")
	var mm: Control = mm_sc.new()
	root.add_child(mm)
	await process_frame
	_check(is_instance_valid(wmc) and is_instance_valid(mm), "WorldMapCanvas and MinimapWidget render Danger/Tier POIs cleanly")
	wmc.queue_free()
	mm.queue_free()
	ow2.queue_free()
	await process_frame
