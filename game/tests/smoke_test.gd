extends SceneTree
# Headless gameplay smoke test. Run from the game/ folder:
#   godot --headless --path . -s res://tests/smoke_test.gd
var fails := 0
var gm: Node


func check(cond: bool, label: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + label)
	if not cond:
		fails += 1


func load_map(path: String) -> Node:
	var m: Node = load(path).instantiate()
	root.add_child(m)
	return m


func _initialize() -> void:
	await _run()
	print("RESULT: %s (%d failures)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func _run() -> void:
	gm = root.get_node("Game")
	# ---- Ayodhya
	var a = load_map("res://scenes/ayodhya.tscn")
	await process_frame
	check(a.player != null and a.hud != null, "Ayodhya: player + HUD created")
	check(a.things.size() == 3, "Ayodhya: 3 interactions registered")
	check(not a.portal.visible, "Ayodhya: portal hidden before decision")
	a.hud.open_chat("vasishtha", "Sage Vasishtha")
	check(a.hud.chatting, "HUD: open_chat() sets chatting = true")
	a.hud.close_chat()
	check(not a.hud.chatting, "HUD: close_chat() clears chatting")
	a._dilemma()
	check(a.awaiting, "Ayodhya: dilemma awaiting choice")
	a._decide(true)
	check(a.portal.visible and gm.dharma == 2, "Ayodhya: honour choice -> dharma +2, portal visible")
	check(a.things.size() == 4, "Ayodhya: portal interaction added")
	await process_frame
	a.queue_free()
	await process_frame
	# ---- Ram Setu
	var s = load_map("res://scenes/setu.tscn")
	await process_frame
	var stones: Array = []
	for t in s.things.duplicate():
		if t.text == "Pick up stone":
			stones.append(t)
	check(stones.size() == 12, "Setu: 12 stones available (10 needed)")
	for i in 10:
		stones[i].fn.call()
		check(s.carrying != null, "Setu: stone %d picked" % (i + 1)) if i == 0 else null
		s._place()
		await process_frame
	check(s.placed == 10 and s.over, "Setu: bridge complete after 10 stones")
	check(gm.dharma >= 3, "Setu: dharma awarded (now %d)" % gm.dharma)
	s.queue_free()
	await process_frame
	# ---- Lanka
	var l = load_map("res://scenes/lanka.tscn")
	await process_frame
	l.between = 0.0
	for i in 3:
		l._next_wave()
		check(l.enemies.size() >= 3, "Lanka: wave %d spawned (%d foes)" % [l.wave, l.enemies.size()])
		for e in l.enemies.duplicate():
			e.node.position = l.player.position + Vector3(1, 0, 0)
		for k in 8:
			l.player.attacked.emit()
		await process_frame
		check(l.enemies.is_empty(), "Lanka: wave %d cleared by F-attack signal" % l.wave)
	l._next_wave()
	check(l.boss_spawned and l.enemies.size() == 1, "Lanka: Ravana spawned")
	l.enemies[0].node.position = l.player.position + Vector3(2, 0, 0)
	for k in 25:
		l.player.attacked.emit()
		await process_frame
	check(l.done, "Lanka: Ravana defeated -> win state")
	# damage + death signal
	var l2 = load_map("res://scenes/lanka.tscn")
	await process_frame
	l2.player.take_damage(500.0)
	await process_frame
	check(l2.done, "Lanka: player death triggers lose state")
	# ---- menu
	var m = load_map("res://scenes/menu.tscn")
	await process_frame
	check(m.get_child_count() > 0, "Menu: built")
