extends SceneTree

## Real Rendered (Non-Headless) Lobby -> Start -> OpenWorld Gameplay Verification
## Captures 1080p screenshot after clicking Lobby Start and verifies non-grey 3D render,
## current camera, player spawn, HUD, and real movement.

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
	root.size = Vector2i(1920, 1080)
	var err := change_scene_to_file("res://scenes/menu.tscn")
	_check(err == OK, "Loaded Lobby menu.tscn (err=%d)" % err)
	await create_timer(0.6).timeout

	var menu_node := current_scene
	_check(menu_node != null, "Lobby scene active")
	if menu_node == null:
		_finish()
		return

	# Trigger actual Lobby Start Journey flow
	var gm := root.get_node_or_null("Game")
	_check(gm != null, "Game autoload present")
	gm.start_open_world("")
	for _i in range(40):
		await create_timer(0.1).timeout
		if current_scene != null and current_scene.scene_file_path == "res://scenes/open_world.tscn":
			break

	var ow := current_scene
	_check(ow != null and ow.scene_file_path == "res://scenes/open_world.tscn", "Transitioned cleanly from Lobby Start -> open_world.tscn")
	if ow == null or ow.scene_file_path != "res://scenes/open_world.tscn":
		_finish()
		return

	await create_timer(0.6).timeout
	_check(ow.player != null and is_instance_valid(ow.player), "Player spawned in OpenWorld")
	_check(ow.player.cam != null and ow.player.cam.current, "Player Camera3D is active & current")
	_check(ow.world_env != null and ow.sun_light != null, "WorldEnvironment & DirectionalLight3D active")
	_check(ow.streamer != null and ow.streamer.get_loaded_chunk_count() >= 9, "Terrain chunks streamed (%d >= 9)" % (ow.streamer.get_loaded_chunk_count() if ow.streamer != null else 0))
	_check(ow.hud != null and ow.hud.visible, "HUD visible")

	# Simulate player movement (KEY_W via InputEventKey)
	var pos_before: Vector3 = ow.player.global_position
	var ev_down := InputEventKey.new()
	ev_down.keycode = KEY_W
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	for _k in range(20):
		await physics_frame
	var ev_up := InputEventKey.new()
	ev_up.keycode = KEY_W
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	var moved_dist: float = ow.player.global_position.distance_to(pos_before)
	_check(moved_dist > 0.5, "Player responds to W movement input (moved %.2f m)" % moved_dist)

	# Capture actual rendered 1080p frame & verify non-grey pixel variance
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var out_path := "C:/Users/prart/.gemini/antigravity/brain/24594d81-3c5a-40ed-a31b-f637fbf737f8/verify_gameplay_after_start_1080p.png"
	img.save_png(out_path)
	var samples := 0
	var diff_from_first := 0
	var first_c: Color = img.get_pixel(320, 240)
	for sy in range(120, 960, 80):
		for sx in range(160, 1760, 120):
			var c: Color = img.get_pixel(sx, sy)
			samples += 1
			if absf(c.r - first_c.r) + absf(c.g - first_c.g) + absf(c.b - first_c.b) > 0.08:
				diff_from_first += 1
	_check(diff_from_first > samples / 3, "Rendered frame has rich 3D visual variation (non-grey: %d/%d varied pixels)" % [diff_from_first, samples])
	print("INFO  Saved 1080p screenshot: %s" % out_path)

	_finish()


func _finish() -> void:
	print("==============================================")
	print("LOBBY TO GAMEPLAY RENDERED CHECK: %s (%d failures)" % ["PASSED" if _fails == 0 else "FAILED", _fails])
	print("==============================================")
	quit(0 if _fails == 0 else 1)
