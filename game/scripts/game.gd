extends Node

const AI_URL = "http://127.0.0.1:8765"
const MAPS = {
	"OpenWorld": "res://scenes/open_world.tscn",
	"Ayodhya": "res://scenes/ayodhya.tscn",
	"Vanavas": "res://scenes/vanavas.tscn",
	"Ram Setu": "res://scenes/setu.tscn",
	"Lanka": "res://scenes/lanka.tscn",
}

signal replied(text: String)
signal profile_updated
signal mount_distance_updated(kind_id: String, total_m: float)

var dharma := 0
var last_ms := 0.0
var ai_device := ""
var profile: Dictionary = {}
var selected_character := "rama"
var pending_spawn_logical := Vector3.INF
var pending_save_data: Dictionary = {}
var free_exploration_mode: bool = false


func _ready() -> void:
	profile = SaveManager.load_profile()
	selected_character = str(profile.get("selected_character", "rama"))


func go(map_name: String) -> void:
	get_tree().paused = false
	CampaignManager.select_mission_for_hero_and_map(selected_character, map_name)
	get_tree().change_scene_to_file(MAPS.get(map_name, MAPS["OpenWorld"]))


func start_open_world_free(target_id: String) -> void:
	free_exploration_mode = true
	_launch_open_world(target_id, Vector3.INF)


func start_open_world(target_id: String = "ayodhya_palace", custom_lp: Vector3 = Vector3.INF) -> void:
	free_exploration_mode = false
	_launch_open_world(target_id, custom_lp)


func _launch_open_world(target_id: String = "ayodhya_palace", custom_lp: Vector3 = Vector3.INF) -> void:
	get_tree().paused = false
	pending_save_data = {}
	if custom_lp != Vector3.INF:
		pending_spawn_logical = custom_lp
	elif target_id == "":
		pending_spawn_logical = WorldConfig.START_LOGICAL_POS
	elif not WorldConfig.get_landmark(target_id).is_empty():
		pending_spawn_logical = WorldConfig.get_landmark_pos3d(target_id)
	else:
		var map_lower := target_id.strip_edges().to_lower()
		var reg_id := "ayodhya"
		if "vanavas" in map_lower or "dandaka" in map_lower or "panchavati" in map_lower:
			reg_id = "dandakaranya"
		elif "setu" in map_lower or "coast" in map_lower:
			reg_id = "ram_setu"
		elif "lanka" in map_lower or "ashoka" in map_lower:
			reg_id = "lanka"
		var reg := WorldConfig.get_region(reg_id)
		var c2: Vector2 = reg.get("center", Vector2(0.0, -7168.0))
		pending_spawn_logical = Vector3(c2.x, WorldConfig.terrain_height(c2.x, c2.y) + 0.45, c2.y)
	get_tree().change_scene_to_file(MAPS["OpenWorld"])


func continue_saved_journey() -> bool:
	if not SaveManager.has_save():
		return false
	var d := SaveManager.load_game()
	if d.is_empty():
		return false
	if d.has("selected_character"):
		set_character(str(d["selected_character"]))
	CampaignManager.pending_entry_tag = str(d.get("entry_tag", ""))
	pending_save_data = d.duplicate(true)
	var lp_arr = d.get("logical_pos", [])
	if lp_arr is Array and lp_arr.size() >= 3:
		pending_spawn_logical = Vector3(float(lp_arr[0]), float(lp_arr[1]), float(lp_arr[2]))
	else:
		pending_spawn_logical = WorldConfig.START_LOGICAL_POS
	get_tree().paused = false
	get_tree().change_scene_to_file(MAPS["OpenWorld"])
	return true


func menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func add_dharma(n: int) -> void:
	dharma += n
	if n > 0:
		award_xp(n * 25, n * 50)


func award_xp(xp_gain: int, gold_gain: int = 0) -> void:
	if profile.is_empty():
		profile = SaveManager.load_profile()
	profile["xp"] = int(profile.get("xp", 0)) + xp_gain
	profile["currency"] = int(profile.get("currency", 0)) + gold_gain
	while int(profile["xp"]) >= int(profile.get("xp_next", 100)):
		profile["xp"] = int(profile["xp"]) - int(profile.get("xp_next", 100))
		profile["level"] = int(profile.get("level", 1)) + 1
		profile["xp_next"] = int(profile.get("xp_next", 100)) + 50
	SaveManager.save_profile(profile)
	profile_updated.emit()


func record_enemy_kill() -> void:
	if profile.is_empty():
		profile = SaveManager.load_profile()
	profile["enemies_defeated"] = int(profile.get("enemies_defeated", 0)) + 1
	var cstats: Dictionary = profile.get("character_stats", {})
	var hrow: Dictionary = cstats.get(selected_character, {"missions": 0, "defeated": 0, "time_min": 0})
	hrow["defeated"] = int(hrow.get("defeated", 0)) + 1
	cstats[selected_character] = hrow
	profile["character_stats"] = cstats
	award_xp(15, 20)
	CampaignManager.evaluate_and_grant_achievements()


func record_boss_kill() -> void:
	if profile.is_empty():
		profile = SaveManager.load_profile()
	profile["bosses_defeated"] = int(profile.get("bosses_defeated", 0)) + 1
	var ach: Array = profile.get("achievements", [])
	if not ("Slayer of Ravana" in ach):
		ach.append("Slayer of Ravana")
		profile["achievements"] = ach
	award_xp(150, 300)
	CampaignManager.evaluate_and_grant_achievements()


func complete_level(level_name: String) -> void:
	if profile.is_empty():
		profile = SaveManager.load_profile()
	var completed: Array = profile.get("completed_levels", [])
	if not (level_name in completed):
		completed.append(level_name)
		profile["completed_levels"] = completed
		profile["missions_completed"] = int(profile.get("missions_completed", 0)) + 1
		award_xp(100, 150)
	else:
		SaveManager.save_profile(profile)


func record_mount_distance(kind_id: String, meters: float) -> void:
	if meters <= 0.0:
		return
	if profile.is_empty():
		profile = SaveManager.load_profile()
	var md: Dictionary = profile.get("mount_distance_m", {"horse": 0.0, "elephant": 0.0})
	var next_m := float(md.get(kind_id, 0.0)) + meters
	md[kind_id] = next_m
	profile["mount_distance_m"] = md
	SaveManager.save_profile(profile)
	mount_distance_updated.emit(kind_id, next_m)
	profile_updated.emit()


func set_character(char_id: String) -> void:
	selected_character = char_id
	profile["selected_character"] = char_id
	SaveManager.save_profile(profile)
	profile_updated.emit()


func bench_text() -> String:
	if last_ms > 0.0:
		return "AI on %s | last reply %d ms" % [ai_device, int(last_ms)]
	return "AI: talk to a character to run the on-device model"


func ask(npc: String, msg: String) -> void:
	var http := HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_ask_done.bind(http, Time.get_ticks_msec()))
	var body := JSON.stringify({"npc": npc, "message": msg, "dharma": dharma})
	http.request(AI_URL + "/chat", ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)


func _ask_done(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest, t0: int) -> void:
	http.queue_free()
	var d = null
	if code == 200:
		d = JSON.parse_string(body.get_string_from_utf8())
	if d == null:
		replied.emit("(The AI service is offline. Start ai_service/server.py.)")
		return
	last_ms = float(Time.get_ticks_msec() - t0)
	ai_device = str(d.get("device", "?"))
	var text := str(d.get("reply", ""))
	if d.get("fallback", false):
		text = "[lore-only mode, no AI model loaded] " + text
	replied.emit(text)
