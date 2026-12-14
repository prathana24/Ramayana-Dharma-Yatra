class_name CharacterRig
extends Node3D

## Reusable rigged GLB character wrapper with AnimationPlayer + AnimationTree
## state machine for Ramayana: Dharma Yatra.

@export var model_scene: PackedScene
@export var model_yaw_offset: float = 0.0

var model_root: Node3D
var anim_player: AnimationPlayer
var anim_tree: AnimationTree
var state_machine: AnimationNodeStateMachinePlayback
var skeleton: Skeleton3D
var current_state := "Idle"
var _orig_surface_mats: Dictionary = {}
var _equip_attachments: Array[Node] = []
var _last_equipped_slots: Dictionary = {}

const STATE_ANIM_MAP := {
	"Idle": "Idle",
	"Walk": "Walk",
	"Run": "Jog_Fwd",
	"Sprint": "Sprint",
	"Jump": "Jump",
	"Talk": "Idle_Talking",
	"Attack": "Sword_Attack",
	"BowAim": "Bow_Aim",
	"BowShoot": "Bow_Shoot",
	"GadaAttack": "Gada_Attack",
	"PowerfulLeap": "Powerful_Leap",
	"RavanaSummon": "Ravana_Summon",
	"Takeoff": "Takeoff",
	"FlyFlap": "Fly_Flap",
	"Glide": "Glide",
	"BankLeft": "Bank_Left",
	"BankRight": "Bank_Right",
	"AerialAttack": "Aerial_Attack",
	"Hit": "Hit_Chest",
	"Death": "Death01",
	"Sit": "Sitting_Idle",
	"Crouch": "Crouch_Idle",
	"Interact": "Interact",
}

const LOOP_ANIMS := [
	"Idle",
	"Idle_Talking",
	"Walk",
	"Jog_Fwd",
	"Sprint",
	"Jump",
	"Bow_Aim",
	"Fly_Flap",
	"Glide",
	"Bank_Left",
	"Bank_Right",
	"Sitting_Idle",
	"Crouch_Idle",
]


func _ready() -> void:
	if model_scene != null:
		setup_model(model_scene.instantiate())


func setup_model(inst: Node3D) -> void:
	if model_root != null:
		model_root.queue_free()
	model_root = inst
	# Both MPFB2+UAL glTF and Quaternius glTF face +Z in Godot; keep local forward +Z aligned cleanly.
	model_root.rotation.y = model_yaw_offset
	add_child(model_root)

	anim_player = _find_node(model_root, AnimationPlayer) as AnimationPlayer
	skeleton = _find_node(model_root, Skeleton3D) as Skeleton3D
	if anim_player != null:
		_configure_loop_modes()
		_build_animation_tree()
	if not _last_equipped_slots.is_empty():
		apply_equipment(_last_equipped_slots)


func _find_node(root_node: Node, type_class) -> Node:
	if is_instance_of(root_node, type_class):
		return root_node
	for child in root_node.get_children():
		var found := _find_node(child, type_class)
		if found != null:
			return found
	return null


func _configure_loop_modes() -> void:
	for anim_name in anim_player.get_animation_list():
		if anim_name in LOOP_ANIMS:
			var anim := anim_player.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR


func _build_animation_tree() -> void:
	if anim_tree != null:
		anim_tree.queue_free()
	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	add_child(anim_tree)
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)

	var sm := AnimationNodeStateMachine.new()
	var added_states: Array[String] = []
	for state_name in STATE_ANIM_MAP.keys():
		var clip: String = STATE_ANIM_MAP[state_name]
		if anim_player.has_animation(clip):
			var node := AnimationNodeAnimation.new()
			node.animation = clip
			sm.add_node(state_name, node)
			added_states.append(state_name)

	# Connect Start -> Idle
	if "Idle" in added_states:
		var start_tr := AnimationNodeStateMachineTransition.new()
		start_tr.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
		sm.add_transition("Start", "Idle", start_tr)

	# Connect bidirectional locomotion & action transitions with smooth xfade
	var locomotion := ["Idle", "Walk", "Run", "Sprint", "Jump", "Talk", "BowAim", "FlyFlap", "Glide", "BankLeft", "BankRight", "Sit", "Crouch"]
	for a in locomotion:
		if not (a in added_states):
			continue
		for b in locomotion:
			if a == b or not (b in added_states):
				continue
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = 0.16
			sm.add_transition(a, b, tr)

	var oneshots := ["Attack", "BowShoot", "GadaAttack", "PowerfulLeap", "RavanaSummon", "Takeoff", "AerialAttack", "Hit", "Interact"]
	for act in oneshots:
		if not (act in added_states):
			continue
		for src in ["Idle", "Walk", "Run", "Sprint", "BowAim", "FlyFlap", "Glide"]:
			if src in added_states:
				var tr_in := AnimationNodeStateMachineTransition.new()
				tr_in.xfade_time = 0.08
				sm.add_transition(src, act, tr_in)
		if "Idle" in added_states:
			var tr_out := AnimationNodeStateMachineTransition.new()
			tr_out.xfade_time = 0.15
			tr_out.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_AT_END
			tr_out.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
			sm.add_transition(act, "Idle", tr_out)

	if "Death" in added_states:
		for src in ["Idle", "Walk", "Run", "Sprint", "Hit", "Attack", "BowAim", "GadaAttack", "FlyFlap", "Glide"]:
			if src in added_states:
				var tr_d := AnimationNodeStateMachineTransition.new()
				tr_d.xfade_time = 0.12
				sm.add_transition(src, "Death", tr_d)

	anim_tree.tree_root = sm
	anim_tree.active = true
	state_machine = anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	if state_machine != null and "Idle" in added_states:
		state_machine.start("Idle")
		current_state = "Idle"


func has_state(state_name: String) -> bool:
	if anim_tree != null and anim_tree.tree_root is AnimationNodeStateMachine:
		return (anim_tree.tree_root as AnimationNodeStateMachine).has_node(state_name)
	return false


func travel(state_name: String) -> void:
	if state_machine == null or current_state == state_name:
		return
	if has_state(state_name):
		state_machine.travel(state_name)
		current_state = state_name


func trigger_action(state_name: String) -> void:
	if state_machine == null:
		return
	var target := state_name
	if not has_state(target):
		if target in ["GadaAttack", "RavanaSummon", "AerialAttack", "BowShoot"]:
			target = "Attack"
		elif target == "PowerfulLeap":
			target = "Jump"
	if has_state(target):
		state_machine.travel(target)
		current_state = target


func update_locomotion(horiz_speed: float, on_floor: bool, is_aiming: bool, is_sprinting: bool, is_talking: bool = false, is_flying: bool = false, bank_dir: float = 0.0) -> void:
	if current_state in ["Attack", "BowShoot", "GadaAttack", "PowerfulLeap", "RavanaSummon", "AerialAttack", "Takeoff", "Hit", "Death"]:
		if state_machine != null and state_machine.get_current_node() == "Idle":
			current_state = "Idle"
		else:
			return
	if is_flying:
		if bank_dir < -0.45 and has_state("BankLeft"):
			travel("BankLeft")
		elif bank_dir > 0.45 and has_state("BankRight"):
			travel("BankRight")
		elif is_sprinting and has_state("Glide"):
			travel("Glide")
		elif has_state("FlyFlap"):
			travel("FlyFlap")
		else:
			travel("Sprint")
	elif not on_floor:
		travel("Jump")
	elif is_talking:
		travel("Talk")
	elif is_aiming and has_state("BowAim"):
		travel("BowAim")
	elif horiz_speed > 9.0 and is_sprinting:
		travel("Sprint")
	elif horiz_speed > 4.5:
		travel("Run")
	elif horiz_speed > 0.35:
		travel("Walk")
	else:
		travel("Idle")


func _cache_original_materials() -> void:
	if model_root == null or not _orig_surface_mats.is_empty():
		return
	for n in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var mats: Array[Material] = []
		for si in range(mi.mesh.get_surface_count()):
			var om := mi.get_active_material(si)
			mats.append(om)
		_orig_surface_mats[mi.get_instance_id()] = mats


func _clear_equipment_visuals() -> void:
	for n in _equip_attachments:
		if is_instance_valid(n):
			var p := n.get_parent()
			if p != null:
				p.remove_child(n)
			n.queue_free()
	_equip_attachments.clear()
	if model_root == null:
		return
	for n in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		mi.visible = true
		var key := mi.get_instance_id()
		if _orig_surface_mats.has(key):
			var mats: Array = _orig_surface_mats[key]
			for si in range(mini(mats.size(), mi.mesh.get_surface_count())):
				mi.set_surface_override_material(si, null)


func _tint_matching_meshes(name_tokens: Array[String], color: Color, roughness: float = -1.0, metallic: float = -1.0, emission_color: Color = Color.BLACK, emission_strength: float = 0.0) -> void:
	if model_root == null:
		return
	for n in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var lname := mi.name.to_lower()
		var matched := false
		for tok in name_tokens:
			if tok in lname:
				matched = true
				break
		if not matched:
			continue
		var key := mi.get_instance_id()
		var orig_list: Array = _orig_surface_mats.get(key, [])
		for si in range(mi.mesh.get_surface_count()):
			var base_m: Material = orig_list[si] if si < orig_list.size() else mi.mesh.surface_get_material(si)
			var mat := base_m.duplicate() as StandardMaterial3D if base_m is StandardMaterial3D else StandardMaterial3D.new()
			if mat == null:
				continue
			if mat.albedo_texture != null:
				# Blend toward target hue while preserving woven fabric texture detail
				mat.albedo_color = mat.albedo_color.lerp(color, 0.72)
			else:
				mat.albedo_color = color
			if roughness >= 0.0:
				mat.roughness = roughness
			if metallic >= 0.0:
				mat.metallic = metallic
			if emission_strength > 0.0:
				mat.emission_enabled = true
				mat.emission = emission_color
				mat.emission_energy_multiplier = emission_strength
			mi.set_surface_override_material(si, mat)


func _make_bone_attach(bone_names: Array[String], node_name: String) -> BoneAttachment3D:
	if skeleton == null:
		return null
	var chosen := ""
	for bn in bone_names:
		if skeleton.find_bone(bn) != -1:
			chosen = bn
			break
	if chosen == "":
		return null
	var ba := BoneAttachment3D.new()
	ba.name = node_name
	ba.bone_name = chosen
	skeleton.add_child(ba)
	_equip_attachments.append(ba)
	return ba


func _equip_mat(color: Color, metallic: float = 0.85, roughness: float = 0.25, emission: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emit_e
	return m


func _attach_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func apply_equipment(equipped_slots: Dictionary) -> void:
	_last_equipped_slots = equipped_slots.duplicate(true)
	if model_root == null:
		return
	_cache_original_materials()
	_clear_equipment_visuals()

	var is_jatayu := skeleton != null and skeleton.find_bone("beak_lower") != -1

	# 1. OUTFIT: cloth tinting across dhoti/angavastram/langot/cape or golden plumage
	var outfit_id := str(equipped_slots.get("outfit", ""))
	if outfit_id != "":
		var item := InventoryDatabase.get_item(outfit_id)
		if not item.is_empty():
			var vis: Dictionary = item.get("visual", {})
			var c: Color = vis.get("cloth_color", Color(0.84, 0.44, 0.12))
			var trim: Color = vis.get("trim_color", Color(0.95, 0.78, 0.28))
			var rough: float = float(vis.get("cloth_roughness", 0.65))
			_tint_matching_meshes(["dhoti", "angavastram", "langot", "cape"], c, rough)
			if is_jatayu:
				_tint_matching_meshes(["golden_plumage"], c.lerp(trim, 0.45), rough, 0.2)

	# 2. ARMOUR: modulate armour meshes + sculpt shoulder pauldrons & chest medallion
	var armour_id := str(equipped_slots.get("armour", ""))
	if armour_id != "":
		var item := InventoryDatabase.get_item(armour_id)
		if not item.is_empty():
			var vis: Dictionary = item.get("visual", {})
			var pc: Color = vis.get("primary_color", Color(0.88, 0.68, 0.24))
			var tc: Color = vis.get("trim_color", pc)
			var met := float(vis.get("metallic", 0.88))
			var rough := float(vis.get("roughness", 0.26))
			_tint_matching_meshes(["kavacha", "pauldron", "harness", "bracer"], pc, rough, met)
			var pmat := _equip_mat(pc, met, rough)
			var tmat := _equip_mat(tc, 0.92, 0.22)
			var torso := _make_bone_attach(["spine_03", "spine_02"], "EquipArmourChest")
			if torso != null:
				var crest := CylinderMesh.new()
				crest.top_radius = 0.085
				crest.bottom_radius = 0.095
				crest.height = 0.025
				_attach_mesh(torso, crest, tmat, Vector3(0.0, 0.08, 0.125 if not is_jatayu else 0.18), Vector3(90, 0, 0))
			for side_data in [["upperarm_l", -1.0], ["upperarm_r", 1.0], ["wing_upper_l", -1.0], ["wing_upper_r", 1.0]]:
				var arm := _make_bone_attach([side_data[0]], "EquipPauldron_" + side_data[0])
				if arm != null:
					var cap := SphereMesh.new()
					cap.radius = 0.095
					cap.height = 0.11
					_attach_mesh(arm, cap, pmat, Vector3(0.0, 0.02, 0.0), Vector3(0, 0, float(side_data[1]) * 18.0))

	# 3. CROWN: modulate crown gems/gold + sculptural BoneAttachment3D diadem crest
	var crown_id := str(equipped_slots.get("crown", ""))
	if crown_id != "":
		var item := InventoryDatabase.get_item(crown_id)
		if not item.is_empty():
			var vis: Dictionary = item.get("visual", {})
			var cc: Color = vis.get("color", Color(0.98, 0.78, 0.24))
			var gc: Color = vis.get("gem_color", Color(0.92, 0.18, 0.22))
			var kind := str(vis.get("mesh_kind", "surya_diadem"))
			_tint_matching_meshes(["crown", "headring"], cc, 0.22, 0.94)
			var head_ba := _make_bone_attach(["head"], "EquipCrownHead")
			if head_ba != null:
				var gmat := _equip_mat(cc, 0.94, 0.20)
				var jmat := _equip_mat(gc, 0.35, 0.12, gc, 0.45)
				var head_y := 0.14 if is_jatayu else 0.185
				var band := CylinderMesh.new()
				band.top_radius = 0.108 if kind != "hermit_jata" else 0.102
				band.bottom_radius = 0.112
				band.height = 0.036 if kind == "hermit_jata" else 0.052
				_attach_mesh(head_ba, band, gmat, Vector3(0.0, head_y, 0.0))
				if kind == "surya_diadem" or kind == "lanka_crown":
					var spire_h := 0.12 if kind == "lanka_crown" else 0.085
					var spire := CylinderMesh.new()
					spire.top_radius = 0.012
					spire.bottom_radius = 0.042
					spire.height = spire_h
					_attach_mesh(head_ba, spire, gmat, Vector3(0.0, head_y + spire_h * 0.5 + 0.01, 0.075))
				var gem := SphereMesh.new()
				gem.radius = 0.022
				gem.height = 0.038
				_attach_mesh(head_ba, gem, jmat, Vector3(0.0, head_y + 0.02, 0.112))

	# 4. WEAPON: modulate native bow/gada/blade OR swap visible hand weapon when foreign weapon equipped
	var weap_id := str(equipped_slots.get("weapon", ""))
	if weap_id != "":
		var item := InventoryDatabase.get_item(weap_id)
		var vis: Dictionary = {}
		if not item.is_empty():
			vis = item.get("visual", {})
		elif weap_id == "tapasvi_ash_bow":
			vis = {"mesh_kind": "kodanda_bow", "color": Color(0.46, 0.30, 0.16), "glow_color": Color(0.25, 0.18, 0.10), "glow_strength": 0.0}
		elif weap_id == "indrajit_celestial_bow":
			vis = {"mesh_kind": "kodanda_bow", "color": Color(0.28, 0.92, 0.96), "glow_color": Color(0.32, 0.96, 1.0), "glow_strength": 1.1}
		if not vis.is_empty():
			var wc: Color = vis.get("color", Color(0.92, 0.72, 0.24))
			var glow: Color = vis.get("glow_color", wc)
			var g_e := float(vis.get("glow_strength", 0.35))
			var wkind := str(vis.get("mesh_kind", "kodanda_bow"))
			var native_hit := false
			if wkind in ["kodanda_bow", "agneyastra_bow"]:
				_tint_matching_meshes(["kodandabow", "herobow", "quiver"], wc, 0.28, 0.72, glow, g_e * 0.65)
				native_hit = _has_any_mesh(["kodandabow", "herobow"])
			elif wkind == "suvarna_gada":
				_tint_matching_meshes(["suvarna_gada"], wc, 0.22, 0.94, glow, g_e * 0.5)
				native_hit = _has_any_mesh(["suvarna_gada"])
			elif wkind == "chandrahas_sword":
				_tint_matching_meshes(["chandrahas"], wc, 0.18, 0.96, glow, g_e * 0.5)
				native_hit = _has_any_mesh(["chandrahas"])

			if not native_hit and not is_jatayu:
				var hand := _make_bone_attach(["hand_r"], "EquipWeaponHand")
				if hand != null:
					var hilt_mat := _equip_mat(Color(0.28, 0.16, 0.08), 0.15, 0.65)
					var w_mat := _equip_mat(wc, 0.94, 0.20, glow, g_e * 0.55)
					if wkind == "suvarna_gada":
						var shaft := CylinderMesh.new()
						shaft.top_radius = 0.018
						shaft.bottom_radius = 0.016
						shaft.height = 0.78
						_attach_mesh(hand, shaft, hilt_mat, Vector3(0.0, 0.30, 0.02), Vector3(85, 0, 0))
						var head_orb := SphereMesh.new()
						head_orb.radius = 0.13
						head_orb.height = 0.24
						_attach_mesh(hand, head_orb, w_mat, Vector3(0.0, 0.04, 0.68), Vector3(85, 0, 0))
					elif wkind == "chandrahas_sword":
						var grip := CylinderMesh.new()
						grip.top_radius = 0.016
						grip.bottom_radius = 0.016
						grip.height = 0.22
						_attach_mesh(hand, grip, hilt_mat, Vector3(0.0, 0.0, 0.04), Vector3(82, 0, 0))
						var blade := BoxMesh.new()
						blade.size = Vector3(0.018, 0.86, 0.065)
						_attach_mesh(hand, blade, w_mat, Vector3(0.0, 0.05, 0.50), Vector3(82, 0, 0))
					else:
						var bow_arc := BoxMesh.new()
						bow_arc.size = Vector3(0.025, 1.18, 0.045)
						_attach_mesh(hand, bow_arc, w_mat, Vector3(0.0, 0.04, 0.05), Vector3(12, 0, 8))

	# 5. ORNAMENT / ACCESSORY: chest collar / amulet medallion
	var acc_id := str(equipped_slots.get("accessory", ""))
	if acc_id != "":
		var item := InventoryDatabase.get_item(acc_id)
		if not item.is_empty():
			var vis: Dictionary = item.get("visual", {})
			var ac: Color = vis.get("color", Color(0.96, 0.78, 0.26))
			var gc: Color = vis.get("gem_color", Color(0.95, 0.90, 0.78))
			_tint_matching_meshes(["hara", "mala", "ornaments", "bindu"], ac, 0.26, 0.85)
			var collar_ba := _make_bone_attach(["neck_01", "spine_03"], "EquipAccessoryNeck")
			if collar_ba != null:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.085
				ring.outer_radius = 0.106
				_attach_mesh(collar_ba, ring, _equip_mat(ac, 0.90, 0.24), Vector3(0.0, 0.0, 0.01), Vector3(22, 0, 0))
				var pendant := SphereMesh.new()
				pendant.radius = 0.024
				pendant.height = 0.042
				_attach_mesh(collar_ba, pendant, _equip_mat(gc, 0.4, 0.15, gc, 0.45), Vector3(0.0, -0.04, 0.11))

	# 6. RELIC: subtle sacred shoulder/back crest halo
	var relic_id := str(equipped_slots.get("relic", ""))
	if relic_id != "":
		var item := InventoryDatabase.get_item(relic_id)
		if not item.is_empty():
			var vis: Dictionary = item.get("visual", {})
			var rc: Color = vis.get("color", Color(1.0, 0.80, 0.26))
			var relic_ba := _make_bone_attach(["spine_03"], "EquipRelicHalo")
			if relic_ba != null:
				var halo := TorusMesh.new()
				halo.inner_radius = 0.24
				halo.outer_radius = 0.262
				_attach_mesh(relic_ba, halo, _equip_mat(rc, 0.92, 0.18, rc, 0.65), Vector3(0.0, 0.22, -0.15), Vector3(90, 0, 0))


func _has_any_mesh(tokens: Array[String]) -> bool:
	if model_root == null:
		return false
	for n in model_root.find_children("*", "MeshInstance3D", true, false):
		var lname := n.name.to_lower()
		for tok in tokens:
			if tok in lname:
				return true
	return false
