class_name MapBase extends Node3D

var player: Player
var hud: Hud
var things: Array = []  # each: {pos: Vector3, text: String, fn: Callable}
var extra_things: Array = []  # additional NPCs/quests without altering things.size()
var map_title := ""
var objective := ""
var spawn := Vector3.ZERO
var fall_y := -6.0
var pause_panel: PanelContainer
var streamer: WorldStreamer
var mounts: Array = []
var _border_portals: Array = []
var _discovered_check_cd := 0.0


func setup(spawn_pos: Vector3) -> void:
	spawn = spawn_pos
	player = Player.new()
	player.position = spawn
	add_child(player)
	hud = Hud.new()
	add_child(hud)
	player.damaged.connect(func(_amt): hud.flash_damage())
	hud.pause_requested.connect(_toggle_pause)
	_build_pause_menu()
	streamer = WorldStreamer.new()
	add_child(streamer)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_restore_pending_mount()


func _build_pause_menu() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_panel.custom_minimum_size = Vector2(380, 340)
	pause_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pause_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_panel.visible = false
	UiTheme.style_panel(pause_panel, UiTheme.BG_CHARCOAL, UiTheme.GOLD_BORDER, 18)
	hud.add_child(pause_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pause_panel.add_child(vb)

	var lbl := Label.new()
	lbl.text = "PAUSED"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(lbl)

	var res := Button.new()
	res.text = "Resume"
	UiTheme.style_button(res, true)
	res.pressed.connect(_toggle_pause)
	vb.add_child(res)

	var rst := Button.new()
	rst.text = "Restart Level"
	UiTheme.style_button(rst)
	rst.pressed.connect(func():
		get_tree().paused = false
		pause_panel.visible = false
		get_tree().reload_current_scene()
	)
	vb.add_child(rst)

	var gfx := get_node_or_null("/root/Graphics")
	var gfx_btn := Button.new()
	gfx_btn.text = "Graphics: " + (gfx.preset_name() if gfx != null else "HIGH")
	UiTheme.style_button(gfx_btn)
	gfx_btn.pressed.connect(func():
		if gfx != null:
			gfx.cycle_preset()
			gfx_btn.text = "Graphics: " + gfx.preset_name()
	)
	vb.add_child(gfx_btn)

	var audio := get_node_or_null("/root/Audio")
	var aud_btn := Button.new()
	aud_btn.text = "Audio: " + ("MUTED" if (audio != null and audio.muted) else "ON")
	UiTheme.style_button(aud_btn)
	aud_btn.pressed.connect(func():
		if audio != null:
			audio.set_muted(not audio.muted)
			aud_btn.text = "Audio: " + ("MUTED" if audio.muted else "ON")
	)
	vb.add_child(aud_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Return to Main Lobby"
	UiTheme.style_button(menu_btn)
	menu_btn.pressed.connect(Game.menu)
	vb.add_child(menu_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Exit Game"
	UiTheme.style_button(exit_btn)
	exit_btn.pressed.connect(func():
		get_tree().paused = false
		get_tree().quit()
	)
	vb.add_child(exit_btn)


func _toggle_pause() -> void:
	if pause_panel == null:
		Game.menu()
		return
	var will_pause := not pause_panel.visible
	pause_panel.visible = will_pause
	get_tree().paused = will_pause
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if will_pause else Input.MOUSE_MODE_CAPTURED


func add_thing(pos: Vector3, text: String, fn: Callable) -> Dictionary:
	var t := {"pos": pos, "text": text, "fn": fn}
	things.append(t)
	return t


func add_extra_thing(pos: Vector3, text: String, fn: Callable) -> Dictionary:
	var t := {"pos": pos, "text": text, "fn": fn}
	extra_things.append(t)
	return t


func nearest_thing():
	var best = null
	var bd := 3.8
	if player != null and player.mounted_on != null:
		return {"pos": player.global_position, "text": "Dismount [E]", "fn": func(): player.mounted_on.dismount()}
	for m in mounts:
		if is_instance_valid(m) and m.rider == null:
			var dm := player.global_position.distance_to(m.global_position)
			if dm < 4.2 and dm < bd + 0.5:
				bd = dm
				var cap_m = m
				best = {"pos": m.global_position, "text": "Mount " + ("Royal Elephant" if m.is_heavy_mount() else "War Horse"), "fn": func(): cap_m.interact_with(player)}
	for t in things:
		var d := player.global_position.distance_to(t.pos)
		if d < bd:
			bd = d
			best = t
	for t in extra_things:
		var d := player.global_position.distance_to(t.pos)
		if d < bd:
			bd = d
			best = t
	return best


func register_mount(m) -> void:
	mounts.append(m)


func _restore_pending_mount() -> void:
	var mk := CampaignManager.pending_mount_kind
	CampaignManager.pending_mount_kind = ""
	if mk != "" and player != null:
		var mkind := MountActor.Kind.ELEPHANT if mk == "elephant" else MountActor.Kind.HORSE
		var m := MountActor.spawn_mount(self, player.position + Vector3(3.2, 0.0, 0.0), mkind)
		register_mount(m)


func add_border_gate(pos: Vector3, label: String, target_map: String, entry_tag: String, yaw: float = 0.0) -> void:
	var torana_path := "res://assets/environments/props/ancient_gate_torana.glb"
	if ResourceLoader.exists(torana_path):
		var ps := load(torana_path) as PackedScene
		if ps != null:
			var inst := ps.instantiate() as Node3D
			inst.position = pos
			inst.rotation.y = yaw
			add_child(inst)
	var portal_ring := Util.cyl(self, pos + Vector3(0, 0.25, 0), 2.8, 0.4, Color(0.24, 0.88, 0.96), false, 2.2)
	var pre_path := str(Game.MAPS.get(target_map, "")) if Game != null else ""
	_border_portals.append({"pos": pos, "map": target_map, "entry": entry_tag, "preload": pre_path})
	add_extra_thing(pos, label, func():
		if streamer != null:
			streamer.traverse_to_region(target_map, entry_tag, player, hud)
		else:
			Game.go(target_map)
	)


func add_treasure_chest(pos: Vector3, chest_id: String, item_unlock: String, dharma_coins: int) -> void:
	var box_n := Util.box(self, pos + Vector3(0, 0.35, 0), Vector3(1.1, 0.7, 0.75), Color(0.42, 0.25, 0.12), true, 0.0, PbrLibrary.teak_wood())
	Util.box(box_n, Vector3(0, 0.36, 0), Vector3(1.15, 0.14, 0.78), Color(0.92, 0.72, 0.22), false, 0.3, PbrLibrary.burnished_gold(0.25))
	var th := {}
	th = add_extra_thing(pos, "Open Sacred Treasure Chest", func():
		extra_things.erase(th)
		var gnode := get_node_or_null("/root/Game")
		if gnode != null:
			gnode.award_xp(60, dharma_coins)
		if item_unlock != "":
			CampaignManager.unlock_item_reward(item_unlock, hud)
		var aud := get_node_or_null("/root/Audio")
		if aud != null:
			aud.play_sfx("chest")
		spawn_vfx_burst(pos + Vector3(0, 0.8, 0), Color(1.0, 0.82, 0.28), 3.0)
		box_n.queue_free()
		hud.toast("Chest Opened (%s): +%d Dharma Coins!" % [chest_id, dharma_coins], 4.0)
	)


func add_inscription(pos: Vector3, title: String, lore_text: String) -> void:
	var pillar := Util.box(self, pos + Vector3(0, 1.0, 0), Vector3(0.95, 2.0, 0.35), Color(0.74, 0.65, 0.48), true, 0.0, PbrLibrary.carved_sandstone())
	Util.box(pillar, Vector3(0, 0.85, 0), Vector3(1.05, 0.18, 0.42), Color(0.90, 0.70, 0.24), false, 0.25, PbrLibrary.burnished_gold(0.2))
	add_extra_thing(pos, "Read Inscription: " + title, func():
		hud.toast("%s — %s" % [title, lore_text], 6.5)
	)


func spawn_vfx_burst(pos: Vector3, col: Color, max_r: float = 4.2) -> void:
	var gfx := get_node_or_null("/root/Graphics")
	if gfx != null and int(gfx.get("current_preset")) == 0:
		max_r *= 0.6
	var flash := Util.sphere(self, pos, 0.45, col, 2.2)
	var mi: MeshInstance3D = flash.get_child(0)
	var m := mi.material_override as StandardMaterial3D
	if m != null:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.42
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(flash, "scale", Vector3.ONE * max_r, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if m != null:
		tw.tween_property(m, "albedo_color:a", 0.0, 0.28)
	tw.chain().tween_callback(flash.queue_free)


func _process(delta: float) -> void:
	if player == null:
		return
	var gfx := get_node_or_null("/root/Graphics")
	if hud != null and gfx != null:
		hud.visible = gfx.hud_visible or hud.chatting or (pause_panel != null and pause_panel.visible)
	player.locked = hud.chatting or (pause_panel != null and pause_panel.visible) or (hud.has_method("is_world_map_open") and hud.is_world_map_open())
	var t = nearest_thing()
	var prompt := ""
	if t != null and not hud.chatting:
		prompt = "\n[E] " + t.text
	hud.set_objective(objective)
	hud.set_health(player.hp, player.max_hp, player.stamina, player.max_stamina)
	hud.info.text = "%s\nDharma: %d%s%s\n%s" % [map_title, Game.dharma, extra_info(), prompt, Game.bench_text()]
	if player.position.y < fall_y:
		player.position = spawn
		player.velocity = Vector3.ZERO
		hud.toast("You were swept back to safety.", 2.0)
	tick(delta)
	if hud != null and hud.has_method("update_navigation") and player != null:
		hud.update_navigation(map_title, player.global_position, player.yaw, things, extra_things)
	# Proximity Region Streaming Preload + Automatic Landmark Discovery
	_discovered_check_cd -= delta
	if _discovered_check_cd <= 0.0 and player != null:
		_discovered_check_cd = 0.65
		if streamer != null:
			for bp in _border_portals:
				if player.global_position.distance_to(bp["pos"]) < 24.0:
					streamer.preload_region(bp["preload"])
		var pw := WorldMapData.scene_to_world_xz(map_title, player.global_position)
		for lm in WorldMapData.LANDMARKS:
			if str(lm.get("map_scene", "")) == map_title and pw.distance_to(lm["world_pos"]) < 42.0:
				CampaignManager.discover_landmark(str(lm["id"]), hud)


func _unhandled_input(event: InputEvent) -> void:
	if hud == null or hud.chatting:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if hud.has_method("is_world_map_open") and hud.is_world_map_open():
				hud.toggle_world_map(false)
				get_viewport().set_input_as_handled()
				return
			_toggle_pause()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_M and (pause_panel == null or not pause_panel.visible):
			if hud.has_method("toggle_world_map"):
				hud.toggle_world_map()
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_N and (pause_panel == null or not pause_panel.visible):
			if hud.has_method("cycle_minimap_zoom"):
				hud.cycle_minimap_zoom()
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_E and (pause_panel == null or not pause_panel.visible) and not (hud.has_method("is_world_map_open") and hud.is_world_map_open()):
			var t = nearest_thing()
			if t != null:
				t.fn.call()


func tick(_delta: float) -> void:
	pass


func extra_info() -> String:
	return ""
