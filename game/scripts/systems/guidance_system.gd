extends Node

## Authoritative Player Guidance & Navigation Autoload.
## Tracks active mission/destination objectives, real logical distances & compass bearings,
## proximity hysteresis alerts (500m / 200m / 50m / arrived), sustained off-course detection,
## collapsible step tracker persistence, and non-overlapping queued HUD notifications.

signal guidance_updated(snapshot: Dictionary)
signal tracker_toggled(expanded: bool)
signal notification_queued(payload: Dictionary)

var active_mission_id := ""
var mission_title := "Explore Bharatavarsha"
var current_step_text := "Journey across Kosala toward your chosen landmark"
var step_index := 1
var total_steps := 1
var next_steps_preview: Array[String] = []

var target_landmark_id := ""
var target_name := ""
var target_logical_pos := Vector3.ZERO
var has_target := false
var manual_dest_id := ""
var manual_dest_pos := Vector3.ZERO
var has_manual_dest := false

var tracker_expanded := false

# Proximity, Off-course & Route-Node Progression State (advances only by player position)
var _prox_stage := -1 # -1=none, 0=500m, 1=200m, 2=50m, 3=arrived
var _off_course_timer := 0.0
var _off_course_cooldown := 0.0
var _prev_dist_for_drift := -1.0
var _last_mission_sync_key := ""
var _route_pts := PackedVector2Array()
var _route_node_idx := 0
var _route_hint_text := ""


func _ready() -> void:
	var gm := get_node_or_null("/root/Game")
	if gm != null and gm.get("profile") is Dictionary:
		tracker_expanded = bool(gm.profile.get("journal_expanded", true))
		var dest := str(gm.profile.get("active_destination", "sarayu_ghat"))
		if dest != "":
			set_destination_target(dest)


func toggle_tracker_expanded(force_val = null) -> bool:
	tracker_expanded = (not tracker_expanded) if force_val == null else bool(force_val)
	var gm := get_node_or_null("/root/Game")
	if gm != null and gm.get("profile") is Dictionary:
		gm.profile["journal_expanded"] = tracker_expanded
		SaveManager.save_profile(gm.profile)
	tracker_toggled.emit(tracker_expanded)
	return tracker_expanded


func set_destination_target(lm_id: String) -> void:
	if lm_id == "":
		clear_target()
		return
	var lm := WorldConfig.get_landmark(lm_id)
	if lm.is_empty():
		lm = WorldMapData.get_landmark(lm_id)
	if lm.is_empty():
		return
	var resolved_id := str(lm["id"])
	var wp: Vector2 = lm["world_pos"]
	var tp := Vector3(wp.x, WorldConfig.terrain_height(wp.x, wp.y), wp.y)
	if resolved_id != target_landmark_id:
		_reset_hysteresis()
	target_landmark_id = resolved_id
	target_name = str(lm.get("name", resolved_id))
	target_logical_pos = tp
	has_target = true
	if active_mission_id == "":
		mission_title = "Wayfinder: %s" % target_name
		current_step_text = "Travel to %s" % target_name
		step_index = 1
		total_steps = 1
		next_steps_preview = []


func clear_target() -> void:
	target_landmark_id = ""
	target_name = ""
	target_logical_pos = Vector3.ZERO
	has_target = false
	_reset_hysteresis()


func set_manual_destination(lm_id: String) -> void:
	if lm_id == "":
		manual_dest_id = ""
		manual_dest_pos = Vector3.ZERO
		has_manual_dest = false
		if active_mission_id == "":
			clear_target()
		return
	var lm := WorldConfig.get_landmark(lm_id)
	if lm.is_empty():
		lm = WorldMapData.get_landmark(lm_id)
	if lm.is_empty():
		return
	var wp: Vector2 = lm["world_pos"]
	manual_dest_id = str(lm["id"])
	manual_dest_pos = Vector3(wp.x, WorldConfig.terrain_height(wp.x, wp.y), wp.y)
	has_manual_dest = true
	if active_mission_id == "":
		set_destination_target(manual_dest_id)


func set_custom_point_destination(wpos: Vector2) -> void:
	manual_dest_id = "__custom_marker__"
	manual_dest_pos = Vector3(wpos.x, WorldConfig.terrain_height(wpos.x, wpos.y), wpos.y)
	has_manual_dest = true
	if active_mission_id == "":
		target_landmark_id = "__custom_marker__"
		target_name = "Custom Marker"
		target_logical_pos = manual_dest_pos
		has_target = true
		mission_title = "Wayfinder: Custom Marker"
		current_step_text = "Travel to marked coordinates (%.0f, %.0f)" % [wpos.x, wpos.y]
		_reset_hysteresis()


func clear_custom_point_destination() -> void:
	if manual_dest_id == "__custom_marker__":
		set_manual_destination("")


func set_mission_guidance(m_id: String, title: String, step_idx: int, tot_steps: int, step_text: String, preview_next: Array, tgt_pos: Vector3, tgt_label: String = "", tgt_lm_id: String = "") -> void:
	var key := "%s:%d:%s" % [m_id, step_idx, tgt_lm_id]
	if key != _last_mission_sync_key:
		_last_mission_sync_key = key
		_reset_hysteresis()
	active_mission_id = m_id
	mission_title = title
	step_index = clampi(step_idx, 1, maxi(1, tot_steps))
	total_steps = maxi(1, tot_steps)
	current_step_text = step_text
	next_steps_preview.clear()
	for s in preview_next:
		if next_steps_preview.size() < 2:
			next_steps_preview.append(str(s))
	target_landmark_id = tgt_lm_id
	target_name = tgt_label
	target_logical_pos = tgt_pos
	has_target = (tgt_pos != Vector3.INF)


func _reset_hysteresis() -> void:
	_prox_stage = -1
	_off_course_timer = 0.0
	_prev_dist_for_drift = -1.0
	_route_pts = PackedVector2Array()
	_route_node_idx = 0
	_route_hint_text = ""


func _update_route_nodes(player_lp: Vector3) -> void:
	if not has_target:
		_route_pts = PackedVector2Array()
		_route_node_idx = 0
		_route_hint_text = ""
		return
	var p2 := Vector2(player_lp.x, player_lp.z)
	var t2 := Vector2(target_logical_pos.x, target_logical_pos.z)
	if _route_pts.is_empty():
		_route_pts = WorldMapData.compute_route(p2, t2)
		_route_node_idx = 1 if _route_pts.size() > 1 else 0
	# Advance route-node hints ONLY when player physically arrives at intermediate node
	while _route_node_idx < _route_pts.size() - 1 and p2.distance_to(_route_pts[_route_node_idx]) <= 68.0:
		_route_node_idx += 1
	if _route_pts.size() > 2 and _route_node_idx < _route_pts.size():
		var next_pt := _route_pts[_route_node_idx]
		var node_label := _nearest_landmark_label(next_pt)
		var d_node := p2.distance_to(next_pt)
		_route_hint_text = "Route Waypoint %d/%d: %s (%s)" % [_route_node_idx, maxi(1, _route_pts.size() - 1), node_label, WorldMapData.format_distance(d_node)]
	else:
		_route_hint_text = ""


static func _nearest_landmark_label(pt: Vector2) -> String:
	var best_name := "Southern Road"
	var best_d := 220.0
	for lm in WorldConfig.LANDMARKS:
		var d := pt.distance_to(lm["world_pos"])
		if d < best_d:
			best_d = d
			best_name = str(lm["name"])
	return best_name


func queue_notification(text: String, secs: float = 3.6, kind: String = "info") -> void:
	if text.strip_edges() == "":
		return
	notification_queued.emit({"text": text, "secs": secs, "kind": kind})


func update_tick(delta: float, player_lp: Vector3, player_yaw: float, vel_xz: Vector2 = Vector2.ZERO) -> Dictionary:
	# Pull active MissionManager state automatically if MissionManager is active
	var mm := get_node_or_null("/root/MissionManager")
	if mm != null and mm.has_method("get_guidance_payload"):
		var mp: Dictionary = mm.get_guidance_payload()
		if bool(mp.get("has_active", false)):
			set_mission_guidance(
				str(mp.get("mission_id", "")),
				str(mp.get("title", "")),
				int(mp.get("step_index", 1)),
				int(mp.get("total_steps", 1)),
				str(mp.get("step_text", "")),
				mp.get("next_steps", []),
				mp.get("target_pos", Vector3.ZERO),
				str(mp.get("target_name", "")),
				str(mp.get("landmark_id", ""))
			)
		elif active_mission_id != "" and not mm.get_mission_def(active_mission_id).is_empty():
			active_mission_id = ""
			var gm := get_node_or_null("/root/Game")
			var dest := str(gm.profile.get("active_destination", "")) if (gm != null and gm.get("profile") is Dictionary) else ""
			if dest != "":
				set_destination_target(dest)
	else:
		# Fallback sync with Game profile active_destination only when no mission guidance is active
		if active_mission_id == "":
			var gm := get_node_or_null("/root/Game")
			if gm != null and gm.get("profile") is Dictionary:
				var prof_dest := str(gm.profile.get("active_destination", ""))
				if prof_dest != target_landmark_id and prof_dest != "":
					set_destination_target(prof_dest)
				elif prof_dest == "" and target_landmark_id != "":
					clear_target()

	var snap := get_guidance_snapshot(player_lp, player_yaw)
	if has_target:
		var dist_m: float = float(snap["distance_m"])
		_update_route_nodes(player_lp)
		snap["route_hint_text"] = _route_hint_text
		snap["route_node_idx"] = _route_node_idx
		snap["route_node_total"] = maxi(0, _route_pts.size() - 1)
		_update_proximity_alerts(dist_m)
		_update_off_course_alert(delta, dist_m, player_lp, vel_xz)
	guidance_updated.emit(snap)
	return snap


func _update_proximity_alerts(dist_m: float) -> void:
	var label := target_name if target_name != "" else "Objective"
	if dist_m <= 14.0:
		if _prox_stage < 3:
			_prox_stage = 3
			queue_notification("Arrived at %s!" % label, 3.2, "arrival")
	elif dist_m <= 50.0:
		if _prox_stage < 2:
			_prox_stage = 2
			queue_notification("%s is just ahead (%s)." % [label, WorldMapData.format_distance(dist_m)], 3.0, "prox")
		elif _prox_stage == 3 and dist_m > 68.0:
			_prox_stage = 2
	elif dist_m <= 200.0:
		if _prox_stage < 1:
			_prox_stage = 1
			queue_notification("Approaching %s (%s)." % [label, WorldMapData.format_distance(dist_m)], 3.0, "prox")
		elif _prox_stage == 2 and dist_m > 230.0:
			_prox_stage = 1
	elif dist_m <= 500.0:
		if _prox_stage < 0:
			_prox_stage = 0
			queue_notification("Nearing %s (%s)." % [label, WorldMapData.format_distance(dist_m)], 3.0, "prox")
		elif _prox_stage >= 1 and dist_m > 540.0:
			_prox_stage = 0
	elif dist_m > 560.0:
		_prox_stage = -1


func _update_off_course_alert(delta: float, dist_m: float, player_lp: Vector3, vel_xz: Vector2) -> void:
	_off_course_cooldown = maxf(0.0, _off_course_cooldown - delta)
	if dist_m <= 45.0 or vel_xz.length() < 2.2:
		_off_course_timer = maxf(0.0, _off_course_timer - delta * 2.0)
		_prev_dist_for_drift = dist_m
		return

	var to_t := Vector2(target_logical_pos.x - player_lp.x, target_logical_pos.z - player_lp.z).normalized()
	var move_dir := vel_xz.normalized()
	var align := move_dir.dot(to_t)
	var increasing := (_prev_dist_for_drift >= 0.0 and dist_m > _prev_dist_for_drift + 0.01)
	_prev_dist_for_drift = dist_m

	# Sustained moving away (> 8 seconds continuous & > 40m off target vector)
	if align < -0.25 and increasing:
		_off_course_timer += delta
		if _off_course_timer >= 8.0 and _off_course_cooldown <= 0.0:
			_off_course_timer = 0.0
			_off_course_cooldown = 25.0
			var label := target_name if target_name != "" else "your destination"
			queue_notification("Heading away from %s — follow compass or check [M] World Map." % label, 4.2, "warn")
	else:
		_off_course_timer = maxf(0.0, _off_course_timer - delta * 1.5)


func get_guidance_snapshot(player_lp: Vector3, player_yaw: float) -> Dictionary:
	var p2 := Vector2(player_lp.x, player_lp.z)
	var t2 := Vector2(target_logical_pos.x, target_logical_pos.z)
	var dist_m := p2.distance_to(t2) if has_target else 0.0
	var dir2 := (t2 - p2).normalized() if (has_target and dist_m > 0.5) else Vector2(0.0, -1.0)
	var card := bearing_to_cardinal(dir2)
	var rel := bearing_to_relative(dir2, player_yaw)
	var ratio := clampf(float(step_index - 1) / maxf(1.0, float(total_steps)), 0.0, 1.0) if total_steps > 1 else (1.0 if (has_target and dist_m <= 14.0) else 0.0)
	var gm_dest := get_node_or_null("/root/Game")
	var prof_dest_id := manual_dest_id
	var prof_dest_pos := manual_dest_pos
	var prof_has_dest := has_manual_dest
	if not prof_has_dest and gm_dest != null and gm_dest.get("profile") is Dictionary:
		var did := str(gm_dest.profile.get("active_destination", ""))
		if did != "":
			var dlm := WorldConfig.get_landmark(did)
			if not dlm.is_empty():
				var dwp: Vector2 = dlm["world_pos"]
				prof_dest_id = did
				prof_dest_pos = Vector3(dwp.x, WorldConfig.terrain_height(dwp.x, dwp.y), dwp.y)
				prof_has_dest = true
	return {
		"mission_id": active_mission_id,
		"mission_title": mission_title,
		"step_text": current_step_text,
		"step_index": step_index,
		"total_steps": total_steps,
		"progress_ratio": ratio,
		"next_steps": next_steps_preview,
		"tracker_expanded": tracker_expanded,
		"has_target": has_target,
		"target_name": target_name,
		"target_pos": target_logical_pos,
		"target_landmark_id": target_landmark_id,
		"has_manual_dest": prof_has_dest,
		"manual_dest_id": prof_dest_id,
		"manual_dest_pos": prof_dest_pos,
		"distance_m": dist_m,
		"distance_text": WorldMapData.format_distance(dist_m),
		"compass_cardinal": card,
		"relative_dir": rel,
		"player_lp": player_lp,
		"player_yaw": player_yaw,
		"route_hint_text": _route_hint_text,
		"route_node_idx": _route_node_idx,
		"route_node_total": maxi(0, _route_pts.size() - 1),
	}


static func bearing_to_cardinal(dir2: Vector2) -> String:
	# +X = East, -Z(y on 2D) = North
	var deg := wrapf(rad_to_deg(atan2(dir2.x, -dir2.y)), 0.0, 360.0)
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx := int(roundf(deg / 45.0)) % 8
	return dirs[idx]


static func bearing_to_relative(dir2: Vector2, player_yaw: float) -> String:
	var fwd := Vector2(-sin(player_yaw), -cos(player_yaw))
	var cross := fwd.x * dir2.y - fwd.y * dir2.x
	var dot := fwd.dot(dir2)
	var ang := rad_to_deg(atan2(cross, dot)) # positive = right
	if absf(ang) <= 22.0:
		return "Ahead"
	elif absf(ang) >= 150.0:
		return "Behind"
	elif ang > 22.0 and ang <= 68.0:
		return "Ahead-Right"
	elif ang > 68.0 and ang <= 115.0:
		return "Right"
	elif ang > 115.0:
		return "Behind-Right"
	elif ang < -22.0 and ang >= -68.0:
		return "Ahead-Left"
	elif ang < -68.0 and ang >= -115.0:
		return "Left"
	return "Behind-Left"
