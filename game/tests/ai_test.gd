extends SceneTree
# Needs ai_service/server.py running.  godot --headless --path . -s res://tests/ai_test.gd
var got := ""


func _initialize() -> void:
	await process_frame
	var gm = root.get_node("Game")
	gm.replied.connect(func(t): got = t)
	gm.ask("hanuman", "Tell me about the bridge to Lanka")
	var waited := 0.0
	while got == "" and waited < 15.0:
		await create_timer(0.1).timeout
		waited += 0.1
	print("REPLY: ", got)
	print("DEVICE LABEL: ", gm.ai_device, " | latency ms: ", gm.last_ms)
	quit(0 if got != "" and not got.begins_with("(The AI service is offline") else 1)
