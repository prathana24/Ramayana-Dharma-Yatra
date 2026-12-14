class_name EnemyActor
extends Node3D

## Multi-State Enemy & Commander AI for Ramayana: Dharma Yatra.
## Supports States: IDLE, PATROL, DETECT, ALERT, CHASE, ATTACK, DEFEND, RETREAT, DEFEATED.
## Enemy Archetypes: "rakshasa", "archer", "giant", "commander" (Indrajit/Atikaya), "ravana".

const _SCDB := preload("res://scripts/systems/survival_combat_db.gd")

enum State { IDLE, PATROL, DETECT, ALERT, CHASE, ATTACK, DEFEND, RETREAT, DEFEATED }

signal hit_player(dmg: float)
signal fire_projectile(origin: Vector3, velocity: Vector3, dmg: float, color: Color)
signal defeated(enemy: EnemyActor)
signal phase_changed(new_phase: int)

var archetype := "rakshasa"
var faction := "hostile_asura"
var display_name := ""
var max_hp := 40.0
var hp := 40.0
var move_speed := 3.8
var attack_dmg := 10.0
var attack_reach := 2.1
var detect_range := 22.0
var is_boss := false
var phase := 1

var ai_state := State.PATROL
var npc_rig: NpcCharacter
var nav_agent: NavigationAgent3D
var max_leash_m := 48.0
var armor_rating := 0.08
var is_ranged := false
var is_shielded := false
var ordinary_arrow_cap_phase3 := false
var ordinary_arrow_mult := 1.0
var burn_dps := 0.0
var burn_timer := 0.0
var region_difficulty_mult := 1.0
var _burn_tick_acc := 0.0
var _home_pos := Vector3.ZERO
var _patrol_target := Vector3.ZERO
var _state_timer := 0.0
var _attack_cd := 0.0
var _windup_timer := 0.0
var _telegraph_mesh: MeshInstance3D
var _rng := RandomNumberGenerator.new()


static func spawn_enemy(parent: Node, pos: Vector3, kind: String = "rakshasa", title_label: String = "", boss: bool = false, seed_v: int = 1, diff_mult: float = 1.0) -> EnemyActor:
	var ea := EnemyActor.new()
	ea.archetype = kind
	ea.display_name = title_label
	ea.is_boss = boss
	ea.region_difficulty_mult = diff_mult
	ea.position = pos
	ea._home_pos = pos
	ea._rng.seed = seed_v
	parent.add_child(ea)
	return ea


func _ready() -> void:
	var spec: Dictionary = _SCDB.get_archetype_spec(archetype)
	var glb := str(spec.get("glb", "res://assets/characters/rakshasa.glb"))
	var sc := float(spec.get("scale", 1.0))
	var dm := maxf(0.6, region_difficulty_mult)
	max_hp = float(spec.get("hp", 42.0)) * (1.0 if is_boss else dm)
	move_speed = float(spec.get("move_speed", 3.9))
	attack_dmg = float(spec.get("damage", 9.0)) * (1.0 if is_boss else lerpf(1.0, dm, 0.55))
	attack_reach = float(spec.get("reach", 2.0))
	detect_range = float(spec.get("detect_range", 22.0))
	max_leash_m = float(spec.get("leash_m", 48.0))
	armor_rating = float(spec.get("armor_rating", 0.08))
	is_ranged = bool(spec.get("ranged", archetype in ["archer", "commander"]))
	is_shielded = bool(spec.get("shielded", false))
	is_boss = is_boss or bool(spec.get("is_boss", false))
	ordinary_arrow_cap_phase3 = bool(spec.get("ordinary_arrow_cap_phase3", false))
	ordinary_arrow_mult = float(spec.get("ordinary_arrow_mult", 1.0))
	hp = max_hp

	# Scale health slightly by Difficulty setting
	var gfx := get_node_or_null("/root/Graphics")
	if gfx != null:
		var diff := int(gfx.get("difficulty"))
		if diff == 0:
			max_hp *= 0.8
			attack_dmg *= 0.75
		elif diff == 2:
			max_hp *= 1.25
			attack_dmg *= 1.25
		hp = max_hp

	npc_rig = NpcCharacter.spawn(self, Vector3.ZERO, glb, display_name, 0.0, sc, faction)

	# Ground Attack Telegraph Ring (subtle crimson aura during windup!)
	_telegraph_mesh = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = attack_reach * 0.45 if archetype != "archer" else 0.75
	tm.outer_radius = attack_reach * 0.55 if archetype != "archer" else 0.92
	_telegraph_mesh.mesh = tm
	_telegraph_mesh.position.y = 0.08
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.25, 0.14)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.22, 0.12)
	mat.emission_energy_multiplier = 2.4
	_telegraph_mesh.material_override = mat
	_telegraph_mesh.visible = false
	add_child(_telegraph_mesh)

	nav_agent = NavigationAgent3D.new()
	nav_agent.path_desired_distance = 1.4
	nav_agent.target_desired_distance = 1.6
	nav_agent.max_speed = move_speed
	add_child(nav_agent)

	_pick_patrol_point()


func shift_origin(delta_shift: Vector3) -> void:
	position -= delta_shift
	_home_pos -= delta_shift
	_patrol_target -= delta_shift


func _nav_step_dir(target_world: Vector3) -> Vector3:
	if nav_agent != null and is_inside_tree():
		nav_agent.target_position = target_world
		if not nav_agent.is_navigation_finished():
			var next_pt := nav_agent.get_next_path_position()
			var dvec := next_pt - global_position
			dvec.y = 0.0
			if dvec.length() > 0.15:
				return dvec.normalized()
	var fallback := target_world - global_position
	fallback.y = 0.0
	return fallback.normalized() if fallback.length() > 0.05 else Vector3.ZERO


func _pick_patrol_point() -> void:
	_patrol_target = _home_pos + Vector3(_rng.randf_range(-9.0, 9.0), 0.0, _rng.randf_range(-9.0, 9.0))


func apply_damage(amount: float, knock_dir: Vector3 = Vector3.ZERO, armor_pen: float = 0.0, burn_dps_in: float = 0.0, burn_dur_in: float = 0.0, arrow_type: String = "") -> bool:
	if ai_state == State.DEFEATED:
		return false
	var eff_armor := armor_rating * (1.0 - clampf(armor_pen, 0.0, 1.0))
	var dmg := amount * (1.0 - eff_armor)
	if ai_state == State.DEFEND:
		dmg *= (0.35 + clampf(armor_pen, 0.0, 1.0) * 0.35)
	if ordinary_arrow_cap_phase3 and arrow_type == "ordinary":
		dmg *= ordinary_arrow_mult
	if burn_dps_in > 0.0 and burn_dur_in > 0.0:
		burn_dps = maxf(burn_dps, burn_dps_in)
		burn_timer = maxf(burn_timer, burn_dur_in)
	hp -= dmg
	if is_boss:
		var ratio_pre := hp / maxf(1.0, max_hp)
		if ratio_pre <= 0.33 and phase < 3:
			phase = 3
			move_speed *= 1.25
			phase_changed.emit(3)
		elif ratio_pre <= 0.66 and phase < 2:
			phase = 2
			move_speed *= 1.15
			phase_changed.emit(2)
	if ordinary_arrow_cap_phase3 and phase >= 3 and arrow_type != "divine" and arrow_type != "":
		hp = maxf(hp, 1.0)
	if knock_dir.length() > 0.1 and archetype != "giant" and archetype != "ravana":
		position += knock_dir.normalized() * 0.65

	if hp <= 0.0:
		hp = 0.0
		ai_state = State.DEFEATED
		_telegraph_mesh.visible = false
		if npc_rig != null:
			npc_rig.play_action("Death")
		defeated.emit(self)
		return true

	if npc_rig != null:
		npc_rig.play_action("Hit")
	if is_boss:
		var ratio := hp / maxf(1.0, max_hp)
		if ratio <= 0.33 and phase < 3:
			phase = 3
			move_speed *= 1.25
			phase_changed.emit(3)
		elif ratio <= 0.66 and phase < 2:
			phase = 2
			move_speed *= 1.15
			phase_changed.emit(2)
	if hp < max_hp * 0.22 and not is_boss and archetype != "giant":
		ai_state = State.RETREAT
		_state_timer = 1.8
	elif ai_state in [State.IDLE, State.PATROL]:
		ai_state = State.ALERT
		_state_timer = 0.45
	return false


func update_ai(delta: float, player_pos: Vector3) -> void:
	if ai_state == State.DEFEATED:
		return
	if burn_timer > 0.0 and burn_dps > 0.0:
		burn_timer = maxf(0.0, burn_timer - delta)
		_burn_tick_acc += delta
		if _burn_tick_acc >= 0.5:
			var burn_step := burn_dps * _burn_tick_acc
			_burn_tick_acc = 0.0
			apply_damage(burn_step, Vector3.ZERO, 0.5, 0.0, 0.0, "fire")
			if ai_state == State.DEFEATED:
				return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_state_timer = maxf(0.0, _state_timer - delta)

	var to_p := player_pos - global_position
	to_p.y = 0.0
	var dist := to_p.length()

	match ai_state:
		State.IDLE:
			if npc_rig != null:
				npc_rig.update_move(0.0)
			if dist <= detect_range:
				ai_state = State.DETECT
				_state_timer = 0.35
			elif _state_timer <= 0.0:
				_pick_patrol_point()
				ai_state = State.PATROL
		State.PATROL:
			if dist <= detect_range:
				ai_state = State.DETECT
				_state_timer = 0.30
			else:
				var dp := _patrol_target - global_position
				dp.y = 0.0
				if dp.length() < 1.2:
					ai_state = State.IDLE
					_state_timer = _rng.randf_range(1.2, 2.5)
				else:
					var step_dir := _nav_step_dir(_patrol_target)
					global_position += step_dir * (move_speed * 0.48) * delta
					if step_dir.length() > 0.05:
						rotation.y = lerp_angle(rotation.y, atan2(step_dir.x, step_dir.z), 6.0 * delta)
					if npc_rig != null:
						npc_rig.update_move(move_speed * 0.48)
		State.DETECT, State.ALERT:
			if dist > 0.1:
				rotation.y = lerp_angle(rotation.y, atan2(to_p.x, to_p.z), 9.0 * delta)
			if _state_timer <= 0.0:
				ai_state = State.CHASE
		State.CHASE:
			var home_dist := Vector2(global_position.x - _home_pos.x, global_position.z - _home_pos.z).length()
			if (dist > detect_range * 1.45 or home_dist > max_leash_m) and not is_boss:
				ai_state = State.PATROL
				_pick_patrol_point()
				return
			if dist > 0.1:
				rotation.y = lerp_angle(rotation.y, atan2(to_p.x, to_p.z), 8.0 * delta)
			# Archers maintain kiting range ~7m
			if archetype == "archer" and dist < 6.0:
				global_position -= to_p.normalized() * (move_speed * 0.65) * delta
				if npc_rig != null:
					npc_rig.update_move(move_speed * 0.65)
			elif dist > attack_reach:
				var chase_dir := _nav_step_dir(player_pos)
				global_position += chase_dir * move_speed * delta
				if npc_rig != null:
					npc_rig.update_move(move_speed)
			else:
				if npc_rig != null:
					npc_rig.update_move(0.0)
				if _attack_cd <= 0.0:
					# Occasional defensive guard for commanders/warriors
					if _rng.randf() < 0.22 and archetype in ["commander", "rakshasa"]:
						ai_state = State.DEFEND
						_state_timer = 1.1
					else:
						ai_state = State.ATTACK
						_windup_timer = 0.55 if archetype in ["giant", "ravana", "commander"] else 0.35
						_telegraph_mesh.visible = true
		State.ATTACK:
			if dist > 0.1:
				rotation.y = lerp_angle(rotation.y, atan2(to_p.x, to_p.z), 10.0 * delta)
			_windup_timer -= delta
			_telegraph_mesh.scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() * 0.015) * 0.12)
			if _windup_timer <= 0.0:
				_telegraph_mesh.visible = false
				if npc_rig != null:
					npc_rig.play_action("RavanaSummon" if is_boss and dist > 4.5 else "Attack")
				if archetype in ["archer", "commander"] and dist > 3.2:
					var shoot_dir := (player_pos + Vector3(0, 1.0, 0) - (global_position + Vector3(0, 1.5, 0))).normalized()
					var col := Color(0.75, 0.28, 1.0) if archetype == "commander" else Color(1.0, 0.28, 0.14)
					fire_projectile.emit(global_position + Vector3(0, 1.5, 0), shoot_dir * 18.0, attack_dmg, col)
				elif is_boss and archetype == "ravana" and dist > 3.8:
					# Ravana Maya barrage: 3 bolts in Phase 1, 5-bolt fan + golden crimson Maya bolts in Phase 2/3
					var base_dir := (player_pos + Vector3(0, 1.0, 0) - (global_position + Vector3(0, 2.0, 0))).normalized()
					var angles := [-0.36, -0.18, 0.0, 0.18, 0.36] if phase >= 2 else [-0.22, 0.0, 0.22]
					var bcol := Color(0.95, 0.18, 0.72) if phase >= 3 else Color(1.0, 0.25, 0.12)
					for ang in angles:
						var bd := base_dir.rotated(Vector3.UP, ang)
						fire_projectile.emit(global_position + Vector3(0, 2.0, 0), bd * (19.0 if phase >= 2 else 17.5), attack_dmg * (0.85 if phase >= 3 else 0.75), bcol)
				elif dist <= attack_reach + 0.9:
					hit_player.emit(attack_dmg)
				_attack_cd = 0.95 if phase >= 2 else 1.25
				ai_state = State.CHASE
		State.DEFEND:
			if npc_rig != null:
				npc_rig.update_move(0.0)
			if _state_timer <= 0.0:
				ai_state = State.CHASE
		State.RETREAT:
			if dist > 0.1:
				var away := -to_p.normalized()
				global_position += away * (move_speed * 0.85) * delta
				rotation.y = lerp_angle(rotation.y, atan2(away.x, away.z), 7.0 * delta)
				if npc_rig != null:
					npc_rig.update_move(move_speed * 0.85)
			if _state_timer <= 0.0:
				ai_state = State.CHASE
