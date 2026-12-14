extends SceneTree

var fails := 0


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func _initialize() -> void:
	await _run()
	print("PHASE 2 RESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	var gfx := root.get_node_or_null("Graphics")
	check(gfx != null, "Graphics autoload registered")
	if gfx != null:
		for p in [0, 1, 2, 3]:
			gfx.set_preset(p)
			check(gfx.current_preset == p, "Graphics preset %s applied" % gfx.preset_name(p))
		gfx.set_preset(GraphicsSettings.Preset.HIGH)

	var m_sand := PbrLibrary.sandstone()
	var m_gold := PbrLibrary.burnished_gold()
	var m_water := PbrLibrary.ocean_water()
	check(m_sand != null and m_sand.normal_enabled and m_sand.normal_texture != null, "PbrLibrary sandstone has normal map")
	check(m_gold != null and m_gold.metallic > 0.8, "PbrLibrary burnished_gold has metallic PBR")
	check(m_water != null and m_water.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA, "PbrLibrary ocean_water configured")

	var a: Node = load("res://scenes/ayodhya.tscn").instantiate()
	root.add_child(a)
	await process_frame
	check(a.player != null and a.player.spring_arm is SpringArm3D, "Player uses SpringArm3D")
	check(a.player.cam != null and a.player.cam.get_parent() == a.player.spring_arm, "Camera3D attached to SpringArm3D")
	var has_env := false
	var dir_lights := 0
	var has_probe := false
	for ch in a.get_children():
		if ch is WorldEnvironment:
			has_env = ch.environment != null and ch.environment.tonemap_mode == Environment.TONE_MAPPER_ACES
		elif ch is DirectionalLight3D:
			dir_lights += 1
		elif ch is ReflectionProbe:
			has_probe = true
	check(has_env, "WorldEnvironment uses ACES tonemapping")
	check(dir_lights == 2, "Key + Fill DirectionalLight3D setup")
	check(has_probe, "ReflectionProbe added")
	a.queue_free()
	await process_frame
