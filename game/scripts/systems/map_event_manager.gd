class_name MapEventManager
extends RefCounted

## Data-Driven Optional Map Events (M5 — Default OFF in Story Missions).
## Manages timed "Asura Fire-Rain Zone" and rare safe-terrain "Divine Supply Drop" events
## using parameters loaded from res://data/map_events.json.

const EVENTS_PATH := "res://data/map_events.json"
const _WC := preload("res://scripts/systems/world_config.gd")

var fire_active := false
var fire_warning := false
var fire_center := Vector2.ZERO
var fire_radius := 42.0
var fire_timer := 0.0
var fire_tick_acc := 0.0
var fire_cooldown := 12.0

var drop_active := false
var drop_id := ""
var drop_pos := Vector2.ZERO
var drop_tier := 4
var drop_container_type := "drop_crate"
var drop_timer := 0.0
var drop_cooldown := 18.0

var _check_acc := 0.0
var _seq_id := 0
var _data: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()
	_load_spec()


func _load_spec() -> void:
	if not FileAccess.file_exists(EVENTS_PATH):
		push_warning("MapEventManager: Missing %s" % EVENTS_PATH)
		return
	var f := FileAccess.open(EVENTS_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var j := JSON.new()
	if j.parse(txt) == OK and j.data is Dictionary:
		_data = j.data as Dictionary
	var fr: Dictionary = _data.get("fire_rain", {})
	var sd: Dictionary = _data.get("supply_drop", {})
	fire_radius = float(fr.get("radius_m", 42.0))
	drop_tier = int(sd.get("loot_tier", 4))
	drop_container_type = str(sd.get("container_type", "drop_crate"))


func get_spec() -> Dictionary:
	return _data


static func is_events_enabled(gfx_node: Node) -> bool:
	if gfx_node != null and gfx_node.get("map_events_enabled") != null:
		return bool(gfx_node.get("map_events_enabled"))
	return false


func find_safe_drop_pos(around_xz: Vector2) -> Vector2:
	var sd: Dictionary = _data.get("supply_drop", {})
	var min_r := float(sd.get("min_offset_m", 26.0))
	var max_r := float(sd.get("max_offset_m", 74.0))
	for _attempt in range(18):
		var ang := _rng.randf_range(0.0, TAU)
		var dist := _rng.randf_range(min_r, max_r)
		var cand := around_xz + Vector2(cos(ang), sin(ang)) * dist
		var h: float = _WC.terrain_height(cand.x, cand.y)
		if h <= 0.75:
			continue
		var hx: float = absf(_WC.terrain_height(cand.x + 2.5, cand.y) - _WC.terrain_height(cand.x - 2.5, cand.y)) / 5.0
		var hz: float = absf(_WC.terrain_height(cand.x, cand.y + 2.5) - _WC.terrain_height(cand.x, cand.y - 2.5)) / 5.0
		if maxf(hx, hz) <= 0.34:
			return cand
	var fallback := Vector2(_WC.road_center_x(around_xz.y + 32.0), around_xz.y + 32.0)
	return fallback


func trigger_fire_rain(center_wpos: Vector2, skip_warning: bool = false) -> void:
	var fr: Dictionary = _data.get("fire_rain", {})
	fire_radius = float(fr.get("radius_m", 42.0))
	fire_center = center_wpos
	fire_active = true
	fire_warning = not skip_warning
	fire_timer = float(fr.get("duration_s", 11.0)) if skip_warning else float(fr.get("warning_s", 4.0))
	fire_tick_acc = 0.0


func trigger_supply_drop(drop_wpos: Vector2) -> Dictionary:
	var sd: Dictionary = _data.get("supply_drop", {})
	_seq_id += 1
	drop_active = true
	drop_pos = drop_wpos
	drop_tier = int(sd.get("loot_tier", 4))
	drop_container_type = str(sd.get("container_type", "drop_crate"))
	drop_id = "divine_supply_drop_%d_%d" % [int(Time.get_unix_time_from_system()) & 0xFFFF, _seq_id]
	drop_timer = float(sd.get("duration_s", 95.0))
	drop_cooldown = float(sd.get("cooldown_s", 85.0))
	return {
		"id": drop_id,
		"pos": drop_pos,
		"tier": drop_tier,
		"container_type": drop_container_type,
	}


func clear_fire_rain() -> void:
	fire_active = false
	fire_warning = false
	fire_timer = 0.0
	fire_tick_acc = 0.0


func tick(delta: float, enabled: bool, suppressed: bool, player_xz: Vector2) -> Dictionary:
	var out := {
		"started_warning": false,
		"started_burn": false,
		"ended_fire": false,
		"fire_damage_tick": 0.0,
		"spawn_drop": {},
		"expired_drop_id": "",
	}
	var fr: Dictionary = _data.get("fire_rain", {})
	var sd: Dictionary = _data.get("supply_drop", {})

	if (not enabled) or suppressed:
		if fire_active:
			clear_fire_rain()
			out["ended_fire"] = true
		if (not enabled) and drop_active:
			out["expired_drop_id"] = drop_id
			drop_active = false
			drop_id = ""
		return out

	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	drop_cooldown = maxf(0.0, drop_cooldown - delta)

	# 1. Step active Fire-Rain state machine
	if fire_active:
		fire_timer -= delta
		if fire_warning:
			if fire_timer <= 0.0:
				fire_warning = false
				fire_timer = float(fr.get("duration_s", 11.0))
				fire_tick_acc = float(fr.get("tick_interval_s", 1.0)) # Deal initial burn tick immediately upon rain start
				out["started_burn"] = true
		else:
			var tick_iv := maxf(0.25, float(fr.get("tick_interval_s", 1.0)))
			fire_tick_acc += delta
			if fire_tick_acc >= tick_iv:
				fire_tick_acc -= tick_iv
				out["fire_damage_tick"] = float(fr.get("damage_per_sec", 8.0)) * tick_iv
			if fire_timer <= 0.0:
				clear_fire_rain()
				fire_cooldown = float(fr.get("cooldown_s", 55.0))
				out["ended_fire"] = true

	# 2. Step active Supply Drop lifetime
	if drop_active:
		drop_timer -= delta
		if drop_timer <= 0.0:
			out["expired_drop_id"] = drop_id
			drop_active = false
			drop_id = ""

	# 3. Data-driven periodic spawn rolls when idle
	var interval := maxf(2.0, float(_data.get("check_interval_s", 14.0)))
	_check_acc += delta
	if _check_acc >= interval:
		_check_acc = 0.0
		if (not fire_active) and fire_cooldown <= 0.0 and _rng.randf() <= float(fr.get("probability", 0.42)):
			var ang := _rng.randf_range(0.0, TAU)
			var off := _rng.randf_range(float(fr.get("min_offset_m", 18.0)), float(fr.get("max_offset_m", 58.0)))
			trigger_fire_rain(player_xz + Vector2(cos(ang), sin(ang)) * off, false)
			out["started_warning"] = true
		elif (not drop_active) and drop_cooldown <= 0.0 and _rng.randf() <= float(sd.get("probability", 0.30)):
			var safe_pos := find_safe_drop_pos(player_xz)
			out["spawn_drop"] = trigger_supply_drop(safe_pos)

	return out


func get_map_markers() -> Array:
	var arr: Array = []
	if fire_active:
		arr.append({
			"kind": "fire_rain",
			"pos": fire_center,
			"radius_m": fire_radius,
			"warning": fire_warning,
			"label": "Asura Fire-Rain (WARNING!)" if fire_warning else "Asura Fire-Rain Zone!",
		})
	if drop_active:
		arr.append({
			"kind": "supply_drop",
			"pos": drop_pos,
			"tier": drop_tier,
			"label": "Divine Supply Drop (T%d)" % drop_tier,
		})
	return arr
