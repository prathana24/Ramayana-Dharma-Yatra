extends SceneTree

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PHASE 4 OPEN WORLD RESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	await process_frame
	var gm := root.get_node("Game")
	var orig_prof: Dictionary = gm.profile.duplicate(true)
	var orig_char := str(gm.selected_character)

	# 1. Verify all 9 Blender 5.3 PBR GLB assets load cleanly
	var glbs := [
		"res://assets/vehicles/pushpaka_vimana.glb",
		"res://assets/mounts/war_horse.glb",
		"res://assets/mounts/royal_elephant.glb",
		"res://assets/wildlife/golden_deer.glb",
		"res://assets/environments/props/ancient_gate_torana.glb",
		"res://assets/environments/props/temple_mandapa.glb",
		"res://assets/environments/props/ashram_hermitage.glb",
		"res://assets/environments/props/banyan_tree.glb",
		"res://assets/environments/props/ashoka_tree.glb",
	]
	for g in glbs:
		var ps := load(g) as PackedScene
		check(ps != null, "Asset loads cleanly: " + g.get_file())

	# 2. Verify Audio themes & SFX buffers compile cleanly
	var audio := root.get_node_or_null("Audio")
	check(audio != null, "AudioManager loaded")
	for sfx in ["hoof", "horse_neigh", "elephant_step", "astra", "chest"]:
		var st = audio._get_sfx(sfx)
		check(st != null and st.data.size() > 0, "Audio SFX buffer valid: " + sfx)

	# 3. Verify Vanavas Scene, Terrain Heightfield, Mounts, AI, Wildlife & Pushpaka Vimana Sequence
	gm.set_character("jatayu")
	var v: Node = load("res://scenes/vanavas.tscn").instantiate()
	root.add_child(v)
	await process_frame
	await process_frame
	check(v.map_title == "VANAVAS", "Vanavas scene loaded cleanly")
	check(v.player != null and v.player.can_fly, "Jatayu playable flight active in Vanavas")
	check(v.enemies.size() >= 3, "Vanavas Rakshasa outpost spawned (%d enemies)" % v.enemies.size())
	check(v.mounts.size() >= 2, "Vanavas mounts spawned (Horse + Elephant)")
	check(v.hud.get_minimap() != null, "Minimap synchronized inside Vanavas")

	# Test Equip ATK scaling
	check(v.player.get_attack_damage(15.0) > 15.0, "Player attack damage scales with equipped inventory ATK")

	# Test Mounts (Horse vs Elephant distinct kinematics + enter/exit mount)
	var horse: MountActor = v.mounts[0]
	var elephant: MountActor = v.mounts[1]
	check(not horse.is_heavy_mount() and elephant.is_heavy_mount(), "Horse vs Elephant classes distinct")
	horse.mount(v.player)
	check(v.player.mounted_on == horse, "Player cleanly mounts War Horse")
	horse.dismount()
	check(v.player.mounted_on == null, "Player cleanly dismounts War Horse")
	elephant.mount(v.player)
	check(v.player.mounted_on == elephant, "Player cleanly mounts Royal Elephant")
	elephant.dismount()

	# Test Enemy AI FSM Progression + Defeat
	var scout: EnemyActor = v.enemies[0]
	scout.global_position = v.player.global_position + Vector3(3.0, 0.0, 0.0)
	for _i in 4:
		scout.update_ai(0.2, v.player.global_position)
	check(scout.ai_state != EnemyActor.State.IDLE, "Enemy AI reacts cleanly to player proximity")
	var died_flag := scout.apply_damage(999.0, Vector3.FORWARD)
	check(died_flag and scout.ai_state == EnemyActor.State.DEFEATED, "Enemy AI handles defeat state cleanly")

	# Test Sita Abduction, Pushpaka Vimana & Playable Jatayu Aerial Interception
	v._trigger_sita_abduction_sequence()
	await process_frame
	check(v.sita_abducted and v.vimana_node != null, "Pushpaka Vimana spawned above Panchavati during Abduction")
	check(v.aerial_battle_active, "Playable Jatayu aerial interception activated")
	v._damage_vimana(300.0)
	await process_frame
	check(v.aerial_complete, "Pushpaka Vimana confrontation completes & awards Chudamani relic")
	var saved_prof := SaveManager.load_profile()
	check("chudamani_signet" in saved_prof.get("unlocked_items", []), "Chudamani signet unlocked in profile inventory")

	# 4. Verify Ayodhya, Setu, Lanka Border Portals & Continue Saved Journey
	v.queue_free()
	await process_frame

	CampaignManager.pending_entry_tag = "from_south"
	var ayo: Node = load("res://scenes/ayodhya.tscn").instantiate()
	root.add_child(ayo)
	await process_frame
	check(ayo.player.position.z > 50.0, "Ayodhya spawns at Southern Gate when arriving from_south")
	check(ayo._border_portals.size() >= 1, "Ayodhya has Southern Border Portal to Vanavas")
	ayo.queue_free()
	await process_frame

	CampaignManager.pending_entry_tag = "from_north"
	var setu: Node = load("res://scenes/setu.tscn").instantiate()
	root.add_child(setu)
	await process_frame
	check(setu._border_portals.size() >= 1 and setu.mounts.size() >= 2, "Ram Setu has Vanavas gate + coastal Horse & Elephant mounts")
	setu.queue_free()
	await process_frame

	var lanka: Node = load("res://scenes/lanka.tscn").instantiate()
	root.add_child(lanka)
	await process_frame
	check(lanka._border_portals.size() >= 1 and lanka.npcs.has("sita"), "Lanka includes Ashoka Vatika Mata Sita + Ram Setu return portal")
	lanka.queue_free()
	await process_frame

	# Clean restore
	gm.set_character(orig_char)
	gm.profile = orig_prof.duplicate(true)
	SaveManager.save_profile(gm.profile)
