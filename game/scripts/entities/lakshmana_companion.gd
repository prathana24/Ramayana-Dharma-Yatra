class_name LakshmanaCompanion
extends Node3D

## AI Companion for Rama's campaign (B1.9 & B5).
## Follows Rama diagonally behind-right (never blocks narrow trails),
## scales pace during Horse/Elephant rides, assists in combat via FactionRules,
## enters timed Knockdown (never permadeath), persists across streaming/saves.

signal fire_projectile(origin: Vector3, velocity: Vector3, dmg: float, color: Color)
signal state_notice(text: String)

const _FR := preload("res://scripts/systems/faction_rules.gd")

var faction := "friendly_npc"
var display_name := "Lakshmana"
var max_hp := 120.0
var hp := 120.0
var knocked_down := false
var recover_timer := 0.0

var npc_rig: Node3D
var _attack_cd := 0.0
var _reposition_timer := 0.0


static func spawn_companion(parent: Node, engine_pos: Vector3) -> Node3D:
	var script_res := load("res://scripts/entities/lakshmana_companion.gd")
	var comp: Node3D = script_res.new()
	comp.name = "LakshmanaCompanion"
	comp.position = engine_pos
	parent.add_child(comp)
	return comp


func _ready() -> void:
	add_to_group("companion")
	npc_rig = NpcCharacter.spawn(self, Vector3.ZERO, "res://assets/characters/lakshmana.glb", "Lakshmana", 0.0, 1.0, faction)


func shift_origin(delta_shift: Vector3) -> void:
	position -= delta_shift


func apply_damage(amount: float) -> void:
	if knocked_down or amount <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0:
		knocked_down = true
		recover_timer = 10.0
		if npc_rig != null:
			npc_rig.play_action("Death")
		state_notice.emit("Lakshmana is knocked down! Assisting recovery...")


func revive(hp_ratio: float = 0.65) -> void:
	knocked_down = false
	recover_timer = 0.0
	hp = clampf(max_hp * hp_ratio, 35.0, max_hp)
	if npc_rig != null:
		npc_rig.play_action("Idle")
	state_notice.emit("Lakshmana rises ready to fight!")


func export_state() -> Dictionary:
	return {
		"hp": hp,
		"knocked_down": knocked_down,
		"recover_timer": recover_timer,
	}


func import_state(d: Dictionary) -> void:
	if d.is_empty():
		return
	hp = clampf(float(d.get("hp", max_hp)), 0.0, max_hp)
	knocked_down = bool(d.get("knocked_down", false))
	recover_timer = float(d.get("recover_timer", 0.0))
	if knocked_down and hp <= 0.0:
		if recover_timer <= 0.0:
			revive(0.6)
		elif npc_rig != null:
			npc_rig.play_action("Death")


func update_companion(delta: float, hero: CharacterBody3D, enemies: Array, wc: Node, get_ground_y_fn: Callable = Callable()) -> void:
	if hero == null or not is_instance_valid(hero):
		return

	if knocked_down:
		recover_timer -= delta
		if npc_rig != null:
			npc_rig.update_move(0.0)
		if recover_timer <= 0.0:
			revive(0.6)
		return

	_attack_cd = maxf(0.0, _attack_cd - delta)
	var hero_pos := hero.global_position
	var yaw := float(hero.get("yaw")) if hero.get("yaw") != null else 0.0
	var hero_right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var hero_back := Vector3(sin(yaw), 0.0, cos(yaw))
	var mounted: bool = hero.get("mounted_on") != null and is_instance_valid(hero.get("mounted_on"))

	# Target slot diagonally behind-right so narrow bridges/trails are never blocked
	var follow_target := hero_pos + hero_back * 2.8 + hero_right * 2.3
	var dist_hero := global_position.distance_to(hero_pos)

	# Stream/mount catchup if far separated across chunks or steep mount gallop
	if dist_hero > 52.0:
		var warp_p := follow_target
		var lp: Vector3 = wc.to_logical(warp_p)
		warp_p.y = maxf(wc.terrain_height(lp.x, lp.z), 0.2) + 0.1
		global_position = warp_p
		if npc_rig != null:
			npc_rig.update_move(0.0)
		return

	# Locate nearest visible hostile Asura within engagement leash of Rama
	var target_enemy: Node3D = null
	var best_d := 26.0
	for ea in enemies:
		if not is_instance_valid(ea) or ea.get("ai_state") == null or int(ea.get("ai_state")) == 8: # State.DEFEATED
			continue
		if not _FR.can_damage(self, ea):
			continue
		var de := (ea as Node3D).global_position.distance_to(hero_pos)
		if de < best_d:
			best_d = de
			target_enemy = ea as Node3D

	var move_goal := follow_target
	var combat_engage := false
	if target_enemy != null and dist_hero < 22.0 and not mounted:
		combat_engage = true
		var to_e := target_enemy.global_position - global_position
		to_e.y = 0.0
		var edist := to_e.length()
		if edist > 0.1:
			rotation.y = lerp_angle(rotation.y, atan2(to_e.x, to_e.z), 9.0 * delta)
		if edist > 13.0:
			move_goal = target_enemy.global_position - to_e.normalized() * 10.5
		else:
			move_goal = global_position
		if _attack_cd <= 0.0:
			var is_boss_target := bool(target_enemy.get("is_boss"))
			var dmg := 6.0 if is_boss_target else 12.0 # assists cleanly without trivializing Ravana
			_attack_cd = 2.0 if is_boss_target else 1.55
			if edist <= 2.7:
				if npc_rig != null:
					npc_rig.play_action("Attack")
				if target_enemy.has_method("apply_damage"):
					target_enemy.apply_damage(dmg, to_e.normalized() * 0.5, 0.15, 0.0, 0.0, "lakshmana")
			else:
				if npc_rig != null:
					npc_rig.play_action("BowShoot" if npc_rig.has_method("play_action") else "Attack")
				var sdir := (target_enemy.global_position + Vector3(0, 1.25, 0) - (global_position + Vector3(0, 1.35, 0))).normalized()
				fire_projectile.emit(global_position + Vector3(0, 1.35, 0), sdir * 28.0, dmg, Color(0.95, 0.85, 0.35))

	var to_goal := move_goal - global_position
	to_goal.y = 0.0
	var gdist := to_goal.length()
	var spd := 0.0
	if gdist > (1.3 if not combat_engage else 0.8):
		var move_dir := to_goal.normalized()
		if mounted:
			spd = clampf(dist_hero * 2.2, 9.0, 22.0)
		elif dist_hero > 12.0:
			spd = 13.0
		elif dist_hero > 5.2:
			spd = 8.4
		else:
			spd = 5.2
		global_position += move_dir * spd * delta
		if not combat_engage:
			rotation.y = lerp_angle(rotation.y, atan2(move_dir.x, move_dir.z), 8.0 * delta)

	# Keep snapped cleanly to walkable terrain height
	var cur_lp: Vector3 = wc.to_logical(global_position)
	var gy: float = wc.terrain_height(cur_lp.x, cur_lp.z)
	if get_ground_y_fn.is_valid():
		gy = float(get_ground_y_fn.call(global_position.x, global_position.z, gy))
	global_position.y = maxf(gy, -0.3)
	if npc_rig != null:
		npc_rig.update_move(spd)
