class_name MountActor
extends CharacterBody3D

## Data-driven Interactive Mount System (Sindhu War Horse & Royal Elephant).
## Driven through InputConfig InputMap actions with safe raycast dismount,
## camera distance cycling ([C]), elephant weight restrictions, camera footstep rumble,
## mount-distance telemetry, and persistence across chunks & save/load.

enum Kind { HORSE, ELEPHANT }

const _WC := preload("res://scripts/systems/world_config.gd")

signal rider_mounted(mount: MountActor)
signal rider_dismounted(mount: MountActor)
signal mount_distance_recorded(kind_id: String, meters: float)
signal camera_mode_changed(cam_dist: float)
signal mount_warning(text: String)

@export var mount_kind := Kind.HORSE

var config: MountConfig
var rider: Player = null
var max_stamina := 100.0
var stamina := 100.0
var camera_mode_idx := 0
var model_root: Node3D
var _seat_anchor: Node3D
var _label: Label3D
var _gait_phase := 0.0
var _step_cd := 0.0
var _idle_phase := 0.0
var _mount_grace_cd := 0.0
var _warn_cd := 0.0
var _dist_accum_m := 0.0
var _camera_shake := 0.0

# Animated pivot nodes resolved cleanly from Blender GLB exports
var _neck: Node3D
var _tail: Node3D
var _trunk1: Node3D
var _trunk2: Node3D
var _legs: Array[Node3D] = []


static func spawn_mount(parent: Node, pos: Vector3, kind_type: int, yaw: float = 0.0) -> MountActor:
	var m := MountActor.new()
	m.mount_kind = kind_type
	m.position = pos
	m.rotation.y = yaw
	parent.add_child(m)
	return m


func kind_name() -> String:
	return config.kind_id if config != null else ("elephant" if mount_kind == Kind.ELEPHANT else "horse")


func is_heavy_mount() -> bool:
	return mount_kind == Kind.ELEPHANT


func get_camera_distance() -> float:
	if config == null or config.camera_distances.is_empty():
		return 8.8 if is_heavy_mount() else 7.0
	return float(config.camera_distances[camera_mode_idx % config.camera_distances.size()])


func get_camera_shake() -> float:
	return _camera_shake


func cycle_camera_mode() -> float:
	if config == null or config.camera_distances.is_empty():
		return get_camera_distance()
	camera_mode_idx = (camera_mode_idx + 1) % config.camera_distances.size()
	var d := get_camera_distance()
	camera_mode_changed.emit(d)
	return d


func _ready() -> void:
	if config == null:
		config = MountConfig.for_kind(mount_kind)
	var ic := get_node_or_null("/root/InputConfig")
	if ic != null and ic.has_method("ensure_actions"):
		ic.ensure_actions()

	collision_layer = 4
	collision_mask = 1
	floor_max_angle = deg_to_rad(config.max_slope_deg)
	floor_stop_on_slope = true
	floor_block_on_wall = true

	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = config.capsule_radius
	cap.height = config.capsule_height
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	add_child(cs)

	var glb_path := "res://assets/mounts/royal_elephant.glb" if is_heavy_mount() else "res://assets/mounts/war_horse.glb"
	if ResourceLoader.exists(glb_path):
		var ps := load(glb_path) as PackedScene
		if ps != null:
			model_root = ps.instantiate() as Node3D
			add_child(model_root)
			_resolve_anim_pivots()

	_seat_anchor = Node3D.new()
	_seat_anchor.position = Vector3(0.0, config.seat_height, 0.0)
	add_child(_seat_anchor)

	_label = Label3D.new()
	_label.text = "[E] Mount %s" % config.display_name
	_label.position.y = 4.1 if is_heavy_mount() else 2.5
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 38
	_label.outline_size = 10
	_label.modulate = Color(0.55, 0.94, 0.92)
	add_child(_label)


func _resolve_anim_pivots() -> void:
	if model_root == null:
		return
	_neck = model_root.find_child("NeckPivot", true, false) as Node3D
	_tail = model_root.find_child("TailPivot", true, false) as Node3D
	_trunk1 = model_root.find_child("TrunkBase", true, false) as Node3D
	_trunk2 = model_root.find_child("TrunkTip", true, false) as Node3D
	for ln in ["LegFL", "LegFR", "LegBL", "LegBR"]:
		var n := model_root.find_child(ln, true, false) as Node3D
		if n != null:
			_legs.append(n)


func interact_with(player_ref: Player) -> void:
	if rider == player_ref:
		dismount()
	elif rider == null:
		mount(player_ref)


func mount(player_ref: Player) -> void:
	if player_ref == null or rider != null:
		return
	rider = player_ref
	_mount_grace_cd = 0.25
	if _label != null:
		_label.visible = false
	rider.enter_mount(self)
	var audio := get_node_or_null("/root/Audio")
	if audio != null:
		audio.play_sfx("elephant_step" if is_heavy_mount() else "horse_neigh")
	rider_mounted.emit(self)


func dismount() -> bool:
	if rider == null:
		return false
	var safe_pos := _find_safe_dismount_position()
	if safe_pos == Vector3.INF:
		_emit_warning("No safe flat ground nearby — move before pressing [E] to dismount.")
		return false
	var r := rider
	rider = null
	_camera_shake = 0.0
	if _label != null:
		_label.visible = true
	r.exit_mount(safe_pos)
	_flush_distance_stat()
	rider_dismounted.emit(self)
	return true


func _find_safe_dismount_position() -> Vector3:
	var rad: float = config.dismount_offset_m if config != null else 1.8
	var rot_b := Basis(Vector3.UP, rotation.y)
	var candidates: Array[Vector3] = [
		Vector3(rad, 0.0, 0.0),
		Vector3(-rad, 0.0, 0.0),
		Vector3(0.0, 0.0, -rad * 1.1),
		Vector3(0.0, 0.0, rad * 1.1),
		Vector3(rad * 0.85, 0.0, -rad * 0.85),
		Vector3(-rad * 0.85, 0.0, -rad * 0.85),
	]
	var world3d := get_world_3d()
	var space := world3d.direct_space_state if (world3d != null and is_inside_tree()) else null
	var wc := get_node_or_null("/root/WorldConfig")
	if space != null:
		for local_off in candidates:
			var cand_xz: Vector3 = global_position + (rot_b * local_off)
			var q := PhysicsRayQueryParameters3D.create(cand_xz + Vector3(0.0, 3.2, 0.0), cand_xz + Vector3(0.0, -5.0, 0.0), 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				var hn: Vector3 = hit["normal"]
				var lp: Vector3 = wc.to_logical(hp) if wc != null else hp
				if hn.y >= 0.65 and lp.y >= -1.2:
					return hp + Vector3(0.0, 0.12, 0.0)
	# Deterministic terrain heightfield fallback if raycast space unready (e.g. headless test frames)
	for local_off in candidates:
		var cand: Vector3 = global_position + (rot_b * local_off)
		if wc != null:
			var lp: Vector3 = wc.to_logical(cand)
			var gy := _WC.terrain_height(lp.x, lp.z)
			if gy >= _WC.OCEAN_LEVEL + 0.1 or _WC.is_ram_setu_causeway(lp.x, lp.z):
				return Vector3(cand.x, wc.to_engine(Vector3(lp.x, gy, lp.z)).y + 0.15, cand.z)
		else:
			return Vector3(cand.x, maxf(global_position.y, 0.1), cand.z)
	return Vector3.INF


func _emit_warning(msg_txt: String) -> void:
	if _warn_cd <= 0.0:
		_warn_cd = 2.0
		mount_warning.emit(msg_txt)


func _flush_distance_stat() -> void:
	if _dist_accum_m < 1.0:
		return
	var meters := _dist_accum_m
	_dist_accum_m = 0.0
	mount_distance_recorded.emit(kind_name(), meters)
	var gm := get_node_or_null("/root/Game")
	if gm != null and gm.has_method("record_mount_distance"):
		gm.record_mount_distance(kind_name(), meters)


func get_seat_global_position() -> Vector3:
	return _seat_anchor.global_position if _seat_anchor != null else global_position + Vector3(0, 1.8, 0)


func _action_down(act: String, fallback_key: int) -> bool:
	return Input.is_action_pressed(act) if InputMap.has_action(act) else Input.is_key_pressed(fallback_key)


func _action_just(act: String) -> bool:
	return InputMap.has_action(act) and Input.is_action_just_pressed(act)


func _physics_process(delta: float) -> void:
	_idle_phase += delta
	_step_cd = maxf(0.0, _step_cd - delta)
	_mount_grace_cd = maxf(0.0, _mount_grace_cd - delta)
	_warn_cd = maxf(0.0, _warn_cd - delta)
	_camera_shake = lerpf(_camera_shake, 0.0, minf(10.0 * delta, 1.0))

	var speed := 0.0
	var sprinting := false
	var turn_input := 0.0

	if rider != null and is_instance_valid(rider):
		var fwd_in := float(_action_down("move_forward", KEY_W)) - float(_action_down("move_backward", KEY_S))
		turn_input = float(_action_down("move_left", KEY_A)) - float(_action_down("move_right", KEY_D))
		var locked: bool = rider.locked

		if not locked:
			if _action_just("camera_toggle"):
				cycle_camera_mode()

			var want_sprint := _action_down("sprint", KEY_SHIFT) and fwd_in > 0.1
			if want_sprint:
				if config.can_gallop and stamina > 5.0:
					sprinting = true
				elif not config.can_gallop:
					_emit_warning("Royal Elephant marches steadily and cannot gallop.")

			rotation.y += turn_input * config.turn_rate * delta
			var fwd_dir := Vector3(sin(rotation.y), 0.0, cos(rotation.y)) # Matches GLB +Z forward
			var max_spd := config.gallop_speed if sprinting else config.walk_speed

			# Deep-water / steep slope barrier guard (elephants refuse deep water AND steep uphill slopes > max_slope_deg!)
			var wc := get_node_or_null("/root/WorldConfig")
			if wc != null and absf(fwd_in) > 0.1:
				var probe_dist := config.capsule_radius + 1.8
				var probe_eng := global_position + fwd_dir * signf(fwd_in) * probe_dist
				var probe_lp: Vector3 = wc.to_logical(probe_eng)
				var water_h := _WC.terrain_height(probe_lp.x, probe_lp.z)
				if water_h < config.max_water_depth_level and not _WC.is_ram_setu_causeway(probe_lp.x, probe_lp.z):
					fwd_in = 0.0
					_emit_warning("%s cannot wade into deep water!" % config.display_name)
				elif is_heavy_mount() and fwd_in > 0.1:
					var cur_lp: Vector3 = wc.to_logical(global_position)
					var h_cur := _WC.terrain_height(cur_lp.x, cur_lp.z)
					var slope_deg := rad_to_deg(atan2(maxf(0.0, water_h - h_cur), probe_dist))
					if slope_deg > config.max_slope_deg:
						fwd_in = 0.0
						_emit_warning("%s cannot climb steep slopes (>%.0f°)!" % [config.display_name, config.max_slope_deg])

			var tgt_vel := fwd_dir * fwd_in * max_spd
			var rate := config.acceleration if absf(fwd_in) > 0.05 else config.deceleration
			velocity.x = move_toward(velocity.x, tgt_vel.x, rate * delta)
			velocity.z = move_toward(velocity.z, tgt_vel.z, rate * delta)

			if _action_down("jump", KEY_SPACE) and is_on_floor():
				if config.can_jump:
					velocity.y = config.jump_velocity
				else:
					_emit_warning("Royal Elephant is too heavy to jump.")

			if _mount_grace_cd <= 0.0 and _action_just("mount_dismount"):
				dismount()
				return
		else:
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)

		if sprinting:
			stamina = maxf(stamina - 16.0 * delta, 0.0)
		else:
			stamina = minf(stamina + 14.0 * delta, max_stamina)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		stamina = minf(stamina + 12.0 * delta, max_stamina)

	if not is_on_floor():
		velocity.y -= 22.0 * delta
	var prev_xz := Vector2(global_position.x, global_position.z)
	move_and_slide()
	var step_dist := prev_xz.distance_to(Vector2(global_position.x, global_position.z))
	if rider != null and step_dist > 0.001 and step_dist < 4.0:
		_dist_accum_m += step_dist
		if _dist_accum_m >= 25.0:
			_flush_distance_stat()

	speed = Vector2(velocity.x, velocity.z).length()
	_animate_body(delta, speed, sprinting)

	if speed > 1.2 and is_on_floor() and _step_cd <= 0.0:
		_step_cd = (0.48 if not sprinting else 0.34) if is_heavy_mount() else (0.34 if not sprinting else 0.22)
		if config.camera_shake_amp > 0.0:
			_camera_shake = config.camera_shake_amp
		var audio := get_node_or_null("/root/Audio")
		if audio != null:
			audio.play_sfx("elephant_step" if is_heavy_mount() else "hoof")


func _animate_body(delta: float, speed: float, sprinting: bool) -> void:
	if speed > 0.5:
		var freq := (5.0 if sprinting else 3.4) if is_heavy_mount() else (11.5 if sprinting else 7.2)
		_gait_phase += delta * freq
		var swing := 0.34 if is_heavy_mount() else (0.58 if sprinting else 0.40)
		for i in range(_legs.size()):
			var phase_off := 0.0 if (i == 0 or i == 3) else PI
			_legs[i].rotation.x = sin(_gait_phase + phase_off) * swing
		if model_root != null:
			model_root.position.y = absf(sin(_gait_phase)) * (0.04 if is_heavy_mount() else 0.10)
			model_root.rotation.z = sin(_gait_phase) * (0.025 if is_heavy_mount() else 0.0)
		if _neck != null:
			_neck.rotation.x = sin(_gait_phase * 2.0) * 0.08
	else:
		for leg in _legs:
			leg.rotation.x = lerpf(leg.rotation.x, 0.0, 8.0 * delta)
		if _neck != null:
			_neck.rotation.x = sin(_idle_phase * 1.3) * 0.06
	if _tail != null:
		_tail.rotation.z = sin(_idle_phase * 2.8) * 0.14
	if _trunk1 != null:
		_trunk1.rotation.x = sin(_idle_phase * 1.4) * 0.22 + (0.12 if speed > 1.0 else 0.0)
	if _trunk2 != null:
		_trunk2.rotation.x = cos(_idle_phase * 1.8) * 0.26
