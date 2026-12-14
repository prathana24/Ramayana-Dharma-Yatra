extends SceneTree

## Master Pass Final 1080p RTX 3050 Screenshots + Frame-Time Benchmark

var _out_dir := "C:/Users/prart/.gemini/antigravity/brain/24594d81-3c5a-40ed-a31b-f637fbf737f8/"


func _snap(fname: String) -> void:
	await create_timer(0.15).timeout
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(_out_dir + fname)
	print("SNAP  %s" % fname)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var gm := root.get_node("Game")
	var wc := root.get_node("WorldConfig")
	var hidb := preload("res://scripts/systems/house_interior_db.gd")
	gm.selected_character = "rama"
	gm.pending_save_data = {}
	gm.pending_spawn_logical = Vector3.INF

	var ow_sc: PackedScene = load("res://scenes/open_world.tscn")
	var ow := ow_sc.instantiate()
	root.add_child(ow)
	await create_timer(0.55).timeout

	# 1. Vanvas Forest Settlement + Explorable Houses (Chitrakoot Forest Hamlet)
	var target_h := {}
	for h in hidb.get_all_houses():
		if str(h["poi_id"]) == "chitrakoot_west_hamlet":
			target_h = h
			break
	if not target_h.is_empty():
		var hwp: Vector3 = target_h["world_pos"]
		ow._rebase_world_to_logical(hwp + Vector3(2.0, 0.5, 11.5))
		ow.house_interiors.update(wc.logical_player_pos, ow)
		await create_timer(0.45).timeout
		await _snap("master_01_vanvas_houses_1080p.png")

		# 2. Open Door & Step Inside House Interior (furniture + lamp + chest)
		for th in ow.extra_things.duplicate():
			var tlp: Vector3 = th.get("logical_pos", Vector3.ZERO)
			if tlp.distance_to(hwp) <= 8.0 and "Open Door" in str(th.get("text", "")):
				th["fn"].call()
				break
		ow._rebase_world_to_logical(hwp + Vector3(0.0, 0.45, 0.8))
		await create_timer(0.35).timeout
		await _snap("master_02_house_interior_1080p.png")

	# 3. Field Bag Modal [I]
	ow._toggle_bag_modal(true)
	await _snap("master_03_bag_inventory_1080p.png")
	ow._toggle_bag_modal(false)

	# 4. Swapped Armour/Outfit/Bow Visual + Combat & Bottom-Center Ammo HUD (Divine Arrows)
	ow.trigger_demo_shortcut("mid_forest_geared")
	ow.player.rig.apply_equipment({"outfit": "ayodhya_royal_silk", "armour": "surya_kavacha", "crown": "dashagriva_kireeta", "weapon": "indrajit_celestial_bow"})
	ow.player.survival_state["arrows_reserve"]["divine"] = 6
	ow.player.set_active_arrow("divine")
	ow.player.reload_quiver()
	await create_timer(0.45).timeout
	await _snap("master_04_combat_ammo_hud_1080p.png")

	# 5. Ram Setu Combat Bridge
	ow.trigger_demo_shortcut("ram_setu")
	await create_timer(0.55).timeout
	await _snap("master_05_ram_setu_1080p.png")

	# 6. Lanka City Districts & Streets
	var lanka_y: float = wc.terrain_height(-42.0, 5495.0) + 0.8
	ow._rebase_world_to_logical(Vector3(-42.0, lanka_y, 5495.0))
	ow.house_interiors.update(wc.logical_player_pos, ow)
	await create_timer(0.55).timeout
	await _snap("master_06_lanka_city_1080p.png")

	# 7. Ravana Boss Phase 3 Arena
	ow.trigger_demo_shortcut("ravana_arena")
	await create_timer(0.45).timeout
	ow._ravana_boss.apply_damage(ow._ravana_boss.max_hp * 0.72, Vector3.FORWARD, 1.0, 0.0, 0.0, "piercing")
	await create_timer(0.30).timeout
	await _snap("master_07_ravana_boss_1080p.png")

	# 8. World Map Modal [M]
	ow.hud.toggle_world_map(true)
	await _snap("master_10_world_map_1080p.png")
	ow.hud.toggle_world_map(false)

	# 9. Victory & Defeat Endings
	ow._ravana_boss.apply_damage(9999.0, Vector3.FORWARD, 1.0, 0.0, 0.0, "divine")
	await _snap("master_08_victory_1080p.png")
	ow._victory_panel.visible = false
	ow._show_defeat_overlay()
	await _snap("master_09_defeat_1080p.png")
	ow._restore_from_checkpoint()

	# 10. RTX 3050 1080p Live Frame-Time Benchmark (180 frames at Lanka/Citadel)
	var fms: Array[float] = []
	var prev_us := Time.get_ticks_usec()
	for _i in range(180):
		await process_frame
		var now_us := Time.get_ticks_usec()
		fms.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us
	fms.sort()
	var sum_ms := 0.0
	for v in fms:
		sum_ms += v
	var avg_ms := sum_ms / float(fms.size())
	var avg_fps := 1000.0 / maxf(0.1, avg_ms)
	var p99_ms := fms[int(floorf(float(fms.size()) * 0.99))]
	var low1_fps := 1000.0 / maxf(0.1, p99_ms)
	print("BENCH_1080P_RTX3050: avg_fps=%.1f (%.2f ms) | 1%%_low_fps=%.1f (%.2f ms) | vram_mb=%.1f" % [
		avg_fps, avg_ms, low1_fps, p99_ms, float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / (1024.0 * 1024.0)
	])
	quit(0)
