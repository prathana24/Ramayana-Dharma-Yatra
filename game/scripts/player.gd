class_name Player extends CharacterBody3D

signal attacked
signal special_attacked(origin: Vector3, dir: Vector3, power: float, color: Color)
signal died
signal damaged(amount: float)
signal survival_notice(text: String)
signal survival_changed

const _SCDB := preload("res://scripts/systems/survival_combat_db.gd")
const SPEED := 8.0
const SPRINT_SPEED := 12.2
const AIM_SPEED := 4.5
const ACCEL := 28.0
const DECEL := 32.0
const ATTACK_COOLDOWN := 0.45

var yaw := 0.0
var pitch := -0.28
var _target_yaw := 0.0
var _target_pitch := -0.28
var pivot: Node3D
var spring_arm: SpringArm3D
var cam: Camera3D
var body: Node3D
var rig: CharacterRig
var locked := false
var aiming := false
var sprinting := false
var blocking := false
var max_hp := 100.0
var hp := 100.0
var max_stamina := 100.0
var stamina := 100.0
var attack_cd := 0.0
var dodge_cd := 0.0
var _invuln := 0.0
var _step_cd := 0.0
var mouse_sensitivity := 0.0028
var _dead := false
var char_id := "rama"
var char_profile: Dictionary = {}
var move_speed := SPEED
var sprint_speed := SPRINT_SPEED
var jump_velocity := 7.2
var can_fly := false
var flying := false
var _fly_cd := 0.0
var default_attack_state := "Attack"
var base_cam_len := 5.5
var mounted_on: Node3D = null
var equip_atk_bonus := 0.0
var equip_def_factor := 1.0
var special_cd := 0.0
var lock_target: Node3D = null
var external_move_world_dir := Vector2.ZERO
var external_sprint := false
var faction := "hero"
var survival_state: Dictionary = {}
var hunger := 92.0
var max_hunger := 100.0
var healing_active := false
var healing_item_id := ""
var healing_elapsed := 0.0
var healing_duration := 2.2
var _low_hunger_warn_cd := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	floor_stop_on_slope = true
	var gfx := get_node_or_null("/root/Graphics")
	if gfx != null:
		mouse_sensitivity = float(gfx.mouse_sensitivity) * float(gfx.camera_sensitivity)

	var gm_init := get_node_or_null("/root/Game")
	char_id = str(gm_init.selected_character) if gm_init != null else "rama"
	char_profile = CharacterDatabase.get_character(char_id)
	move_speed = float(char_profile.get("walk_speed", SPEED))
	sprint_speed = float(char_profile.get("sprint_speed", SPRINT_SPEED))
	jump_velocity = float(char_profile.get("jump_vel", 7.2))
	max_hp = float(char_profile.get("max_health", 100.0))
	hp = max_hp
	can_fly = bool(char_profile.get("can_fly", false))
	default_attack_state = String(char_profile.get("attack_anim", "Attack"))
	base_cam_len = float(char_profile.get("gameplay_camera_distance", 5.5))

	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = float(char_profile.get("capsule_radius", 0.4))
	sh.height = float(char_profile.get("capsule_height", 1.8))
	cs.shape = sh
	cs.position.y = sh.height * 0.5
	add_child(cs)

	var scene_path := CharacterDatabase.get_scene_path(char_id)
	if ResourceLoader.exists(scene_path):
		var char_scene: PackedScene = load(scene_path)
		if char_scene != null:
			rig = char_scene.instantiate() as CharacterRig
	else:
		var glb_path := "res://assets/characters/%s.glb" % char_id
		if ResourceLoader.exists(glb_path):
			var sc: PackedScene = load(glb_path)
			if sc != null:
				rig = CharacterRig.new()
				rig.model_scene = sc
		elif ResourceLoader.exists("res://scenes/characters/rama.tscn"):
			rig = (load("res://scenes/characters/rama.tscn") as PackedScene).instantiate() as CharacterRig

	if rig != null:
		body = rig
		add_child(rig)
		refresh_equipment_from_profile()
	else:
		body = Node3D.new()
		add_child(body)
	init_survival_state()

	pivot = Node3D.new()
	pivot.position.y = sh.height * 0.90
	add_child(pivot)
	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = base_cam_len
	spring_arm.margin = 0.35
	spring_arm.collision_mask = 1
	spring_arm.add_excluded_object(get_rid())
	pivot.add_child(spring_arm)
	cam = Camera3D.new()
	cam.position = Vector3(0.45, 0.2, 0.0)
	cam.fov = 68.0
	cam.far = 600.0
	spring_arm.add_child(cam)
	cam.current = true


func refresh_equipment_from_profile() -> void:
	var gnode := get_node_or_null("/root/Game")
	if gnode != null and gnode.get("profile") is Dictionary:
		var slots := InventoryDatabase.get_equipped_slots(gnode.profile)
		if rig != null:
			rig.apply_equipment(slots)
		var tots := InventoryDatabase.compute_loadout_totals(gnode.profile)
		equip_atk_bonus = float(tots.get("ATK", 0)) * 0.40
		equip_def_factor = clampf(1.0 - float(tots.get("DEF", 0)) * 0.0045, 0.45, 1.0)
		var base_walk := float(char_profile.get("walk_speed", SPEED))
		var base_sp := float(char_profile.get("sprint_speed", SPRINT_SPEED))
		move_speed = base_walk + float(tots.get("SPD", 0)) * 0.05
		sprint_speed = base_sp + float(tots.get("SPD", 0)) * 0.07
		var weap := str(slots.get("weapon", ""))
		if weap in _SCDB.get_all_bows().keys() and not survival_state.is_empty():
			survival_state["active_bow"] = weap
			var ubows: Array = survival_state.get("unlocked_bows", [])
			if not (weap in ubows):
				ubows.append(weap)
				survival_state["unlocked_bows"] = ubows


func init_survival_state(loaded: Dictionary = {}) -> void:
	var def_st: Dictionary = _SCDB.create_default_state()
	if loaded.is_empty():
		survival_state = def_st
	else:
		survival_state = loaded.duplicate(true)
		for k in def_st.keys():
			if not survival_state.has(k):
				survival_state[k] = def_st[k]
	var hspec: Dictionary = _SCDB.get_hunger_spec()
	max_hunger = float(hspec.get("max", 100.0))
	hunger = clampf(float(survival_state.get("hunger", max_hunger)), 0.0, max_hunger)
	var heal_sp: Dictionary = _SCDB.get_heal_spec()
	healing_duration = float(heal_sp.get("channel_seconds", 2.2))
	survival_changed.emit()


func export_survival_state() -> Dictionary:
	survival_state["hunger"] = hunger
	return survival_state.duplicate(true)


func get_active_bow() -> String:
	return str(survival_state.get("active_bow", "kodanda_bow"))


func get_active_arrow() -> String:
	return str(survival_state.get("active_arrow", "ordinary"))


func get_loaded_arrows(aid: String = "") -> int:
	var a := aid if aid != "" else get_active_arrow()
	var loaded: Dictionary = survival_state.get("arrows_loaded", {})
	return int(loaded.get(a, 0))


func get_reserve_arrows(aid: String = "") -> int:
	var a := aid if aid != "" else get_active_arrow()
	var res: Dictionary = survival_state.get("arrows_reserve", {})
	return int(res.get(a, 0))


func set_active_arrow(aid: String) -> bool:
	if not (aid in _SCDB.ARROW_ORDER):
		return false
	survival_state["active_arrow"] = aid
	var spec: Dictionary = _SCDB.get_arrow_spec(aid)
	survival_notice.emit("Selected %s (%d / %d)" % [str(spec.get("name", aid)), get_loaded_arrows(aid), get_reserve_arrows(aid)])
	survival_changed.emit()
	return true


func switch_arrow_next() -> String:
	var cur := get_active_arrow()
	var idx := _SCDB.ARROW_ORDER.find(cur)
	var next_id := str(_SCDB.ARROW_ORDER[(idx + 1) % _SCDB.ARROW_ORDER.size()])
	set_active_arrow(next_id)
	return next_id


func switch_bow_next() -> String:
	var ubows: Array = survival_state.get("unlocked_bows", ["kodanda_bow"])
	if ubows.is_empty():
		return get_active_bow()
	var cur := get_active_bow()
	var idx := ubows.find(cur)
	var next_b := str(ubows[(idx + 1) % ubows.size()])
	survival_state["active_bow"] = next_b
	refresh_bow_visual()
	var bspec: Dictionary = _SCDB.get_bow_spec(next_b)
	survival_notice.emit("Equipped Bow: %s" % str(bspec.get("name", next_b)))
	survival_changed.emit()
	return next_b


func refresh_bow_visual() -> void:
	if rig == null:
		return
	var gnode := get_node_or_null("/root/Game")
	var prof: Dictionary = gnode.profile if (gnode != null and gnode.get("profile") is Dictionary) else SaveManager.load_profile()
	var slots := InventoryDatabase.get_equipped_slots(prof)
	slots["weapon"] = get_active_bow()
	rig.apply_equipment(slots)


func consume_active_arrow() -> Dictionary:
	var a := get_active_arrow()
	var loaded: Dictionary = survival_state.get("arrows_loaded", {})
	var cur_l := int(loaded.get(a, 0))
	if cur_l <= 0:
		if get_reserve_arrows(a) > 0:
			survival_notice.emit("Quiver empty for %s! Press [R] to prepare arrows." % str(_SCDB.get_arrow_spec(a).get("name", a)))
		else:
			survival_notice.emit("Out of %s! Loot caches or switch arrow type [1-4]." % str(_SCDB.get_arrow_spec(a).get("name", a)))
		return {}
	loaded[a] = cur_l - 1
	survival_state["arrows_loaded"] = loaded
	survival_changed.emit()
	var aspec: Dictionary = _SCDB.get_arrow_spec(a)
	var bspec: Dictionary = _SCDB.get_bow_spec(get_active_bow())
	var col_arr: Array = aspec.get("color", [0.95, 0.84, 0.36])
	var acol := Color(float(col_arr[0]), float(col_arr[1]), float(col_arr[2])) if col_arr.size() >= 3 else get_astra_color()
	return {
		"ok": true,
		"arrow_id": a,
		"damage": float(bspec.get("damage_bonus", 26.0)) * float(aspec.get("dmg_mult", 1.0)),
		"speed": float(bspec.get("projectile_speed", 34.0)),
		"armor_pen": float(aspec.get("armor_pen", 0.0)),
		"burn_dps": float(aspec.get("burn_dps", 0.0)),
		"burn_s": float(aspec.get("burn_s", 0.0)),
		"color": acol,
		"spec": aspec,
		"bow_spec": bspec,
	}


func reload_quiver() -> bool:
	var a := get_active_arrow()
	var bspec: Dictionary = _SCDB.get_bow_spec(get_active_bow())
	var cap := int(bspec.get("quiver_size", 18))
	var loaded: Dictionary = survival_state.get("arrows_loaded", {})
	var res: Dictionary = survival_state.get("arrows_reserve", {})
	var cur_l := int(loaded.get(a, 0))
	var cur_r := int(res.get(a, 0))
	if cur_l >= cap:
		survival_notice.emit("Quiver already full (%d / %d)." % [cur_l, cur_r])
		return false
	if cur_r <= 0:
		survival_notice.emit("No reserve %s left to reload!" % str(_SCDB.get_arrow_spec(a).get("name", a)))
		return false
	var take := mini(cap - cur_l, cur_r)
	loaded[a] = cur_l + take
	res[a] = cur_r - take
	survival_state["arrows_loaded"] = loaded
	survival_state["arrows_reserve"] = res
	survival_notice.emit("Prepared Quiver: %d / %d %s" % [int(loaded[a]), int(res[a]), str(_SCDB.get_arrow_spec(a).get("short", a))])
	survival_changed.emit()
	return true


func add_ammo(aid: String, qty: int) -> int:
	if qty <= 0 or not (aid in _SCDB.ARROW_ORDER):
		return 0
	var aspec: Dictionary = _SCDB.get_arrow_spec(aid)
	var per_w := float(aspec.get("weight_per_arrow", 0.05))
	var cur_tot := get_loaded_arrows(aid) + get_reserve_arrows(aid)
	var add_slots := 1 if cur_tot <= 0 else 0
	var u: Dictionary = _SCDB.compute_bag_usage(survival_state)
	var free_w := maxf(0.0, float(u["max_weight"]) - float(u["weight"]))
	if add_slots > 0 and int(u["slots"]) >= int(u["max_slots"]):
		survival_notice.emit("Inventory slots full (%d/%d)! Drop an item [I] first." % [int(u["slots"]), int(u["max_slots"])])
		return 0
	var fit_qty := mini(qty, int(floorf(free_w / maxf(0.01, per_w))))
	if fit_qty <= 0:
		survival_notice.emit("Bag weight limit reached (%.1f/%.1f kg)! Drop items [I]." % [float(u["weight"]), float(u["max_weight"])])
		return 0
	var res: Dictionary = survival_state.get("arrows_reserve", {})
	res[aid] = int(res.get(aid, 0)) + fit_qty
	survival_state["arrows_reserve"] = res
	survival_changed.emit()
	return fit_qty


func add_consumable(cid: String, qty: int = 1) -> bool:
	var cspec: Dictionary = _SCDB.get_consumable_spec(cid)
	if cspec.is_empty() or qty <= 0:
		return false
	var bag: Dictionary = survival_state.get("bag_consumables", {})
	var cur_q := int(bag.get(cid, 0))
	var add_slots := 1 if cur_q <= 0 else 0
	var add_w := float(cspec.get("weight", 0.5)) * float(qty)
	if not _SCDB.can_fit_in_bag(survival_state, add_slots, add_w):
		survival_notice.emit("Bag capacity full! Drop items in Inventory [I] to carry %s." % str(cspec.get("name", cid)))
		return false
	bag[cid] = cur_q + qty
	survival_state["bag_consumables"] = bag
	survival_changed.emit()
	return true


func drop_consumable(cid: String, qty: int = 1) -> bool:
	var bag: Dictionary = survival_state.get("bag_consumables", {})
	var cur_q := int(bag.get(cid, 0))
	if cur_q <= 0:
		return false
	var next_q := maxi(0, cur_q - qty)
	if next_q <= 0:
		bag.erase(cid)
	else:
		bag[cid] = next_q
	survival_state["bag_consumables"] = bag
	survival_changed.emit()
	return true


func drop_arrows(aid: String, qty: int = 6) -> bool:
	var res: Dictionary = survival_state.get("arrows_reserve", {})
	var cur_r := int(res.get(aid, 0))
	if cur_r <= 0:
		return false
	res[aid] = maxi(0, cur_r - qty)
	survival_state["arrows_reserve"] = res
	survival_changed.emit()
	return true


func get_consumable_count(kind_filter: String = "") -> int:
	var bag: Dictionary = survival_state.get("bag_consumables", {})
	var total := 0
	for cid in bag.keys():
		var q := int(bag[cid])
		if q <= 0:
			continue
		if kind_filter == "" or str(_SCDB.get_consumable_spec(str(cid)).get("kind", "")) == kind_filter:
			total += q
	return total


func _pick_consumable_by_kind(kind_filter: String) -> String:
	var bag: Dictionary = survival_state.get("bag_consumables", {})
	for cid in bag.keys():
		if int(bag[cid]) > 0 and str(_SCDB.get_consumable_spec(str(cid)).get("kind", "")) == kind_filter:
			return str(cid)
	return ""


func consume_food(specific_cid: String = "") -> bool:
	var cid := specific_cid if specific_cid != "" else _pick_consumable_by_kind("food")
	var bag: Dictionary = survival_state.get("bag_consumables", {})
	if cid == "" or int(bag.get(cid, 0)) <= 0:
		survival_notice.emit("No food left in bag! Loot forest provisions.")
		return false
	var spec: Dictionary = _SCDB.get_consumable_spec(cid)
	bag[cid] = int(bag[cid]) - 1
	if int(bag[cid]) <= 0:
		bag.erase(cid)
	survival_state["bag_consumables"] = bag
	hunger = minf(max_hunger, hunger + float(spec.get("hunger_restore", 20.0)))
	var bhp := float(spec.get("heal_hp", 0.0))
	if bhp > 0.0:
		heal(bhp)
	survival_notice.emit("Ate %s (Hunger %.0f%%)" % [str(spec.get("name", cid)), hunger])
	survival_changed.emit()
	return true


func start_timed_heal(specific_cid: String = "") -> bool:
	if healing_active:
		return false
	var cid := specific_cid if specific_cid != "" else _pick_consumable_by_kind("heal")
	var bag: Dictionary = survival_state.get("bag_consumables", {})
	if cid == "" or int(bag.get(cid, 0)) <= 0:
		survival_notice.emit("No healing herbs or elixirs left in bag!")
		return false
	if hp >= max_hp:
		survival_notice.emit("Health is already full.")
		return false
	healing_active = true
	healing_item_id = cid
	healing_elapsed = 0.0
	healing_duration = float(_SCDB.get_heal_spec().get("channel_seconds", 2.2))
	survival_notice.emit("Applying %s (stand steady)..." % str(_SCDB.get_consumable_spec(cid).get("name", cid)))
	return true


func cancel_healing(reason: String = "") -> void:
	if not healing_active:
		return
	healing_active = false
	healing_item_id = ""
	healing_elapsed = 0.0
	if reason != "":
		survival_notice.emit(reason)


func take_damage(amount: float, bypass_defense: bool = false) -> void:
	if (not bypass_defense and _invuln > 0.0) or _dead:
		return
	var final_dmg := amount if bypass_defense else ((amount * equip_def_factor) * (0.35 if blocking else 1.0))
	if blocking:
		var audio := get_node_or_null("/root/Audio")
		if audio != null:
			audio.play_sfx("block")
	hp = maxf(hp - final_dmg, 0.0)
	if final_dmg > 0.0 and healing_active:
		cancel_healing("Healing interrupted by enemy damage!")
	damaged.emit(final_dmg)
	if hp <= 0.0 and not _dead:
		_dead = true
		if rig != null:
			rig.trigger_action("Death")
		died.emit()
	elif hp > 0.0 and rig != null:
		rig.trigger_action("Hit")


func get_attack_damage(base_dmg: float = 18.0) -> float:
	return base_dmg + equip_atk_bonus


func get_astra_color() -> Color:
	return char_profile.get("accent_color", Color(1.0, 0.78, 0.25))


func enter_mount(mount_node: Node3D) -> void:
	mounted_on = mount_node
	velocity = Vector3.ZERO
	flying = false
	for ch in get_children():
		if ch is CollisionShape3D:
			(ch as CollisionShape3D).disabled = true
	if rig != null:
		rig.travel("Sit")


func exit_mount(drop_pos: Vector3) -> void:
	mounted_on = null
	global_position = drop_pos
	velocity = Vector3.ZERO
	for ch in get_children():
		if ch is CollisionShape3D:
			(ch as CollisionShape3D).disabled = false
	if rig != null:
		rig.travel("Idle")


func get_mount_kind() -> String:
	if mounted_on != null and mounted_on.has_method("kind_name"):
		return mounted_on.kind_name()
	return ""


func heal(amount: float) -> void:
	hp = minf(hp + amount, max_hp)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not locked:
		var gfx := get_node_or_null("/root/Graphics")
		var sens := mouse_sensitivity
		var inv := -1.0 if (gfx != null and gfx.invert_y) else 1.0
		if gfx != null:
			sens = float(gfx.mouse_sensitivity) * float(gfx.camera_sensitivity)
		_target_yaw -= event.relative.x * sens
		_target_pitch = clampf(_target_pitch - event.relative.y * sens * inv, -1.05, 0.35)
	elif event is InputEventMouseButton and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not locked:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and attack_cd <= 0.0:
			attack_cd = ATTACK_COOLDOWN
			if rig != null:
				var atk := "BowShoot" if (aiming and rig.has_state("BowShoot")) else default_attack_state
				rig.trigger_action(atk)
			attacked.emit()


func _physics_process(delta: float) -> void:
	yaw = lerpf(yaw, _target_yaw, minf(18.0 * delta, 1.0))
	pitch = lerpf(pitch, _target_pitch, minf(18.0 * delta, 1.0))
	pivot.rotation = Vector3(pitch, yaw, 0.0)
	attack_cd -= delta
	dodge_cd -= delta
	_invuln -= delta
	_step_cd -= delta
	_fly_cd -= delta
	special_cd = maxf(0.0, special_cd - delta)

	# If mounted on Horse or Elephant, sync player cleanly onto mount seat & sync camera mode + shake!
	if mounted_on != null and is_instance_valid(mounted_on):
		if mounted_on.has_method("get_seat_global_position"):
			global_position = mounted_on.get_seat_global_position()
		body.rotation.y = lerp_angle(body.rotation.y, mounted_on.rotation.y, 14.0 * delta)
		if rig != null:
			rig.travel("Sit")
		var mount_dist: float = float(mounted_on.get_camera_distance()) if mounted_on.has_method("get_camera_distance") else (base_cam_len + 1.8)
		spring_arm.spring_length = lerpf(spring_arm.spring_length, mount_dist, minf(6.0 * delta, 1.0))
		if cam != null:
			var shake_v := float(mounted_on.get_camera_shake()) if mounted_on.has_method("get_camera_shake") else 0.0
			cam.v_offset = sin(Time.get_ticks_msec() * 0.045) * shake_v if shake_v > 0.002 else lerpf(cam.v_offset, 0.0, 10.0 * delta)
		if not locked and Input.is_key_pressed(KEY_F) and attack_cd <= 0.0:
			attack_cd = ATTACK_COOLDOWN
			attacked.emit()
		return
	if cam != null and absf(cam.v_offset) > 0.001:
		cam.v_offset = lerpf(cam.v_offset, 0.0, 12.0 * delta)

	var dir := Vector3.ZERO
	var ix := 0
	aiming = false
	sprinting = false
	blocking = false
	if not locked:
		if external_move_world_dir.length() > 0.05:
			var edir := external_move_world_dir.normalized()
			dir = Vector3(edir.x, 0.0, edir.y)
			sprinting = external_sprint and stamina > 4.0
		else:
			ix = int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A))
			var iz := int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))
			dir = Basis(Vector3.UP, yaw) * Vector3(ix, 0, iz)
			if dir.length() > 0.0:
				dir = dir.normalized()
			aiming = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and (rig == null or rig.has_state("BowAim"))
			blocking = Input.is_key_pressed(KEY_B) and not aiming
			sprinting = Input.is_key_pressed(KEY_SHIFT) and dir.length() > 0.1 and not aiming and not blocking and stamina > 4.0
		if Input.is_key_pressed(KEY_F) and attack_cd <= 0.0:
			attack_cd = ATTACK_COOLDOWN
			if rig != null:
				var atk := "BowShoot" if (aiming and rig.has_state("BowShoot")) else default_attack_state
				rig.trigger_action(atk)
			attacked.emit()
		if Input.is_key_pressed(KEY_V) and special_cd <= 0.0 and stamina >= 25.0:
			special_cd = 5.0
			stamina -= 25.0
			if rig != null:
				rig.trigger_action("PowerfulLeap" if char_id == "hanuman" else ("RavanaSummon" if char_id == "ravana" else default_attack_state))
			var fwd := Vector3(sin(body.rotation.y), 0.0, cos(body.rotation.y)).normalized()
			special_attacked.emit(global_position + Vector3(0, 1.3, 0), fwd, get_attack_damage(38.0), get_astra_color())
			var audio_s := get_node_or_null("/root/Audio")
			if audio_s != null:
				audio_s.play_sfx("astra")
		if Input.is_key_pressed(KEY_C) and dodge_cd <= 0.0 and stamina >= 20.0 and dir.length() > 0.1:
			dodge_cd = 0.85
			_invuln = 0.4
			stamina -= 20.0
			velocity.x = dir.x * 16.0
			velocity.z = dir.z * 16.0
			var audio := get_node_or_null("/root/Audio")
			if audio != null:
				audio.play_sfx("dodge")

	if sprinting and not flying:
		stamina = maxf(stamina - 22.0 * delta, 0.0)
	else:
		var hspec: Dictionary = _SCDB.get_hunger_spec()
		var regen_mult := float(hspec.get("low_stamina_regen_mult", 0.45)) if hunger <= float(hspec.get("low_threshold", 25.0)) else 1.0
		stamina = minf(stamina + 16.0 * regen_mult * delta, max_stamina)

	# Hunger decay (gentle; starvation lowers stamina regen cleanly without instant death)
	var hsp: Dictionary = _SCDB.get_hunger_spec()
	var h_decay := float(hsp.get("decay_per_sec", 0.28)) * (float(hsp.get("sprint_mult", 1.55)) if sprinting else 1.0)
	hunger = maxf(0.0, hunger - h_decay * delta)
	_low_hunger_warn_cd = maxf(0.0, _low_hunger_warn_cd - delta)
	if hunger <= float(hsp.get("low_threshold", 25.0)) and _low_hunger_warn_cd <= 0.0:
		_low_hunger_warn_cd = 18.0
		survival_notice.emit("Low Hunger (%.0f%%)! Eat provisions [G] to restore stamina recovery." % hunger)

	# Timed Healing Channel (interrupted if moving!)
	if healing_active:
		var h_spd := Vector2(velocity.x, velocity.z).length()
		var max_move := float(_SCDB.get_heal_spec().get("interrupt_move_speed", 1.4))
		if h_spd > max_move or mounted_on != null:
			cancel_healing("Healing interrupted by movement!")
		else:
			healing_elapsed += delta
			if healing_elapsed >= healing_duration:
				var bag: Dictionary = survival_state.get("bag_consumables", {})
				var h_cid := healing_item_id
				healing_active = false
				healing_item_id = ""
				healing_elapsed = 0.0
				if int(bag.get(h_cid, 0)) > 0:
					bag[h_cid] = int(bag[h_cid]) - 1
					if int(bag[h_cid]) <= 0:
						bag.erase(h_cid)
					survival_state["bag_consumables"] = bag
					var cspec: Dictionary = _SCDB.get_consumable_spec(h_cid)
					heal(float(cspec.get("heal_hp", 35.0)))
					var h_rest := float(cspec.get("hunger_restore", 0.0))
					if h_rest > 0.0:
						hunger = minf(max_hunger, hunger + h_rest)
					survival_notice.emit("Healed with %s (HP %.0f/%.0f)" % [str(cspec.get("name", h_cid)), hp, max_hp])
					survival_changed.emit()

	var cur_walk := move_speed * (1.8 if flying else 1.0)
	var target_speed := AIM_SPEED if aiming else (cur_walk * 0.55 if blocking else (sprint_speed if sprinting else cur_walk))
	var target_vx := dir.x * target_speed
	var target_vz := dir.z * target_speed
	var rate := ACCEL if dir.length() > 0.05 else DECEL
	velocity.x = move_toward(velocity.x, target_vx, rate * delta)
	velocity.z = move_toward(velocity.z, target_vz, rate * delta)

	if can_fly:
		var climb_in := 1.0 if (not locked and (Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E))) else (-1.0 if (not locked and (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_Q))) else 0.0)
		if is_on_floor():
			if climb_in > 0.0 and _fly_cd <= 0.0:
				flying = true
				_fly_cd = 0.35
				velocity.y = jump_velocity * 0.85
				if rig != null:
					rig.trigger_action("Takeoff")
			else:
				flying = false
				if dir.length() > 0.2 and _step_cd <= 0.0:
					_step_cd = 0.45
					var audio_g := get_node_or_null("/root/Audio")
					if audio_g != null:
						audio_g.play_sfx("footstep")
		else:
			if flying:
				velocity.y = move_toward(velocity.y, climb_in * 10.5, 22.0 * delta)
				if climb_in < -0.5 and is_on_floor():
					flying = false
			else:
				if climb_in > 0.0 and _fly_cd <= 0.0:
					flying = true
					_fly_cd = 0.35
					velocity.y = maxf(velocity.y, 4.5)
					if rig != null:
						rig.trigger_action("Takeoff")
				else:
					velocity.y -= 20.0 * delta
	elif is_on_floor():
		if not locked and Input.is_key_pressed(KEY_SPACE):
			if char_id == "hanuman" and sprinting and stamina >= 15.0:
				stamina -= 15.0
				velocity.y = jump_velocity * 1.15
				velocity.x += dir.x * 4.0
				velocity.z += dir.z * 4.0
				if rig != null:
					rig.trigger_action("PowerfulLeap")
			else:
				velocity.y = jump_velocity
		elif dir.length() > 0.2 and _step_cd <= 0.0:
			_step_cd = 0.32 if sprinting else 0.46
			var audio := get_node_or_null("/root/Audio")
			if audio != null:
				audio.play_sfx("footstep")
	else:
		velocity.y -= 22.0 * delta
	move_and_slide()

	if aiming:
		body.rotation.y = lerp_angle(body.rotation.y, yaw + PI, 12.0 * delta)
	elif dir.length() > 0.1:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(dir.x, dir.z), 10.0 * delta)

	var target_fov := 54.0 if aiming else (76.0 if (flying or sprinting) else 68.0)
	var target_len := 3.6 if aiming else (base_cam_len + (1.2 if (flying or sprinting) else 0.0))
	cam.fov = lerpf(cam.fov, target_fov, minf(8.0 * delta, 1.0))
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_len, minf(8.0 * delta, 1.0))
	if rig != null:
		var horiz := Vector2(velocity.x, velocity.z).length()
		rig.update_locomotion(horiz, is_on_floor(), aiming, sprinting, locked, flying, float(ix))
