class_name HouseInteriorManager
extends RefCounted

## Dynamic Streamed Interior Manager for Explorable Houses (B3).
## Spawns furnished rooms, swing doors, interior lighting, seeded loot containers
## (including empty crates, supplies, armour, weapons, bows & rare Divine arrows),
## and interior/doorway Asura guards ONLY within <= 78 m of the player,
## unloading them cleanly beyond 108 m.

const LOAD_RADIUS := 78.0
const UNLOAD_RADIUS := 108.0

const _HIDB := preload("res://scripts/systems/house_interior_db.gd")
const _LM := preload("res://scripts/systems/loot_manager.gd")
const _SCDB := preload("res://scripts/systems/survival_combat_db.gd")
const _WC := preload("res://scripts/systems/world_config.gd")

var active_houses: Dictionary = {} # house_id -> {"root": Node3D, "things": Array}
var door_open_state: Dictionary = {} # house_id -> bool
var spawned_guards: Dictionary = {} # house_id -> bool


func clear() -> void:
	for hid in active_houses.keys():
		var rec: Dictionary = active_houses[hid]
		var rn = rec.get("root")
		if rn != null and is_instance_valid(rn):
			rn.queue_free()
	active_houses.clear()


func shift_all(delta_shift: Vector3) -> void:
	for hid in active_houses.keys():
		var rec: Dictionary = active_houses[hid]
		var rn = rec.get("root")
		if rn != null and is_instance_valid(rn):
			(rn as Node3D).position -= delta_shift


func update(lp: Vector3, open_world: Node) -> void:
	if open_world == null:
		return
	var p2 := Vector2(lp.x, lp.z)

	# 1. Unload far interiors beyond UNLOAD_RADIUS
	var to_unload: Array[String] = []
	for hid in active_houses.keys():
		var rec: Dictionary = active_houses[hid]
		var hwp: Vector3 = rec.get("world_pos", Vector3.ZERO)
		if p2.distance_to(Vector2(hwp.x, hwp.z)) > UNLOAD_RADIUS:
			to_unload.append(str(hid))
	for hid in to_unload:
		_unload_house(hid, open_world)

	# 2. Load nearby interiors within LOAD_RADIUS
	for h in _HIDB.get_all_houses():
		var hid := str(h["id"])
		if active_houses.has(hid):
			continue
		var wp: Vector3 = h["world_pos"]
		if p2.distance_to(Vector2(wp.x, wp.z)) <= LOAD_RADIUS:
			_load_house(h, open_world)


func _unload_house(hid: String, open_world: Node) -> void:
	if not active_houses.has(hid):
		return
	var rec: Dictionary = active_houses[hid]
	var rn = rec.get("root")
	if rn != null and is_instance_valid(rn):
		rn.queue_free()
	var th_list: Array = rec.get("things", [])
	for th in th_list:
		open_world.extra_things.erase(th)
	active_houses.erase(hid)


func _load_house(h: Dictionary, open_world: Node) -> void:
	var hid := str(h["id"])
	var arch := str(h.get("archetype", "forest_hut"))
	var spec: Dictionary = _HIDB.get_archetype(arch)
	var wp: Vector3 = h["world_pos"]
	var yaw := float(h.get("yaw", 0.0))
	var sz: Vector3 = h.get("size", Vector3(7.2, 3.5, 6.8))
	var rooms := int(h.get("rooms", 1))
	var w := sz.x
	var h_y := sz.y
	var d := sz.z

	var h_root := Node3D.new()
	h_root.name = "Interior_%s" % hid
	var wc_al := open_world.get_node_or_null("/root/WorldConfig")
	h_root.position = wc_al.to_engine(wp) if wc_al != null else wp
	h_root.rotation.y = yaw
	open_world.entities_root.add_child(h_root)

	var basis_y := Basis(Vector3.UP, yaw)
	var house_things: Array = []

	# 1. Interactive Swing Door at front (+Z) threshold
	var door_hinge := Node3D.new()
	door_hinge.name = "DoorHinge"
	door_hinge.position = Vector3(-1.05, 0.15, d * 0.5 - 0.14)
	h_root.add_child(door_hinge)
	var is_open := bool(door_open_state.get(hid, false))
	door_hinge.rotation.y = (-PI * 0.48) if is_open else 0.0
	var door_leaf := Util.box(door_hinge, Vector3(1.05, 1.15, 0.0), Vector3(2.05, 2.25, 0.12), Color(0.46, 0.28, 0.14), true, 0.0, PbrLibrary.teak_wood())
	var door_col: CollisionShape3D = null
	for ch in door_leaf.get_children():
		if ch is CollisionShape3D:
			door_col = ch as CollisionShape3D
			break
	if door_col != null:
		door_col.disabled = is_open

	var door_lp := wp + basis_y * Vector3(0.0, 0.2, d * 0.5 + 0.35)
	var door_th := {}
	var lbl := str(h.get("label", "House"))
	door_th = {
		"logical_pos": door_lp,
		"text": ("Close Door (%s)" % lbl) if is_open else ("Open Door (%s)" % lbl),
		"fn": func():
			var nxt := not bool(door_open_state.get(hid, false))
			door_open_state[hid] = nxt
			door_hinge.rotation.y = (-PI * 0.48) if nxt else 0.0
			if door_col != null:
				door_col.disabled = nxt
			door_th["text"] = ("Close Door (%s)" % lbl) if nxt else ("Open Door (%s)" % lbl)
	}
	open_world.extra_things.append(door_th)
	house_things.append(door_th)

	# 2. Multi-room interior partition wall (with wide central inner doorway)
	if rooms >= 2:
		var part_w := maxf(0.9, (w - 2.4) * 0.5)
		Util.box(h_root, Vector3(-(part_w * 0.5 + 0.9), h_y * 0.48, -0.35), Vector3(part_w, h_y * 0.92, 0.20), Color(0.48, 0.34, 0.20), true, 0.0, PbrLibrary.teak_wood())
		Util.box(h_root, Vector3((part_w * 0.5 + 0.9), h_y * 0.48, -0.35), Vector3(part_w, h_y * 0.92, 0.20), Color(0.48, 0.34, 0.20), true, 0.0, PbrLibrary.teak_wood())

	# 3. Interior Furniture (table, shelves, storage racks, weapon racks, mat)
	var furn: Array = spec.get("furniture", ["table"])
	if "table" in furn or "broken_table" in furn:
		Util.box(h_root, Vector3(w * 0.24, 0.55, 0.95), Vector3(1.5, 0.14, 0.9), Color(0.42, 0.26, 0.12), true, 0.0, PbrLibrary.teak_wood())
		Util.box(h_root, Vector3(w * 0.24, 0.28, 0.95), Vector3(1.2, 0.48, 0.6), Color(0.35, 0.21, 0.10), false, 0.0, PbrLibrary.teak_wood())
	if "herb_shelf" in furn or "shelf" in furn or "ornate_shelf" in furn or "storage_rack" in furn:
		Util.box(h_root, Vector3(-w * 0.34, 1.05, -d * 0.32), Vector3(1.8, 1.8, 0.45), Color(0.44, 0.28, 0.15), true, 0.0, PbrLibrary.teak_wood())
	if "weapon_rack" in furn:
		Util.box(h_root, Vector3(w * 0.34, 1.15, -d * 0.32), Vector3(1.6, 1.9, 0.36), Color(0.24, 0.20, 0.24), true, 0.4, PbrLibrary.dark_basalt())
	if "mat" in furn:
		Util.box(h_root, Vector3(-w * 0.18, 0.18, 0.95), Vector3(1.8, 0.04, 1.2), Color(0.76, 0.38, 0.16), false, 0.0, PbrLibrary.textile("mat", Color(0.76, 0.38, 0.16)))

	# 4. Warm Interior Diya / Lantern Lighting (non-shadowed for RTX 3050 60+ FPS)
	var lc_arr: Array = spec.get("light_color", [1.0, 0.78, 0.42])
	var lcol := Color(float(lc_arr[0]), float(lc_arr[1]), float(lc_arr[2]))
	Util.sphere(h_root, Vector3(0.0, h_y - 0.55, 0.1), 0.16, lcol, 2.8)
	var omni := OmniLight3D.new()
	omni.position = Vector3(0.0, h_y - 0.7, 0.1)
	omni.light_color = lcol
	omni.light_energy = float(spec.get("light_energy", 1.35))
	omni.omni_range = 9.5
	omni.shadow_enabled = false
	h_root.add_child(omni)

	# 5. Seeded Interior Loot Containers (handles empty crates, supplies, armour, outfits, bows & Divine arrows)
	var num_crates := 2 if rooms >= 2 else 1
	var empty_ch := float(spec.get("empty_chance", 0.1))
	for ci in range(num_crates):
		var cid := "house_%s_box_%d" % [hid, ci]
		if cid in open_world._looted_containers:
			continue
		var local_c := Vector3(-w * 0.26 if ci == 0 else w * 0.26, 0.16, -d * 0.28)
		var crate_lp := wp + basis_y * local_c
		var is_armoury := arch in ["lanka_armoury_house", "asura_occupied_house"]
		var crate_col := Color(0.20, 0.18, 0.24) if is_armoury else Color(0.46, 0.28, 0.14)
		var crate_n := Util.box(h_root, local_c + Vector3(0, 0.30, 0), Vector3(0.95, 0.60, 0.65), crate_col, true, 0.2 if is_armoury else 0.0, PbrLibrary.dark_basalt() if is_armoury else PbrLibrary.teak_wood())
		var rolled: Dictionary = _LM.roll_loot(open_world._world_seed, cid, int(h.get("tier", 1)), str(h.get("container_type", "village_supply")))
		var is_empty_crate := false
		var th := {}
		th = {
			"logical_pos": crate_lp,
			"container_id": cid,
			"text": "Search Interior Chest (%s)" % lbl,
			"fn": func():
				open_world.extra_things.erase(th)
				house_things.erase(th)
				if not (cid in open_world._looted_containers):
					open_world._looted_containers.append(cid)
				if is_instance_valid(crate_n):
					crate_n.queue_free()
				if is_empty_crate:
					if open_world.hud != null:
						open_world.hud.toast("Searched chest — only dust and broken clay jars inside.", 2.6)
					return
				_grant_house_loot(rolled, crate_lp, open_world, lbl)
		}
		open_world.extra_things.append(th)
		house_things.append(th)

	# 6. Physical Visible Loot Objects on tables, shelves, and racks (non-empty in every house)
	_spawn_physical_house_loot(h_root, hid, wp, basis_y, w, d, arch, int(h.get("tier", 1)), int(h.get("hash", 1)), open_world, house_things)

	# 7. Guarded House Asura Defender (spawned once per house)
	var gk := str(h.get("guard_kind", ""))
	if gk != "" and not bool(spawned_guards.get(hid, false)):
		spawned_guards[hid] = true
		var guard_lp := wp + basis_y * Vector3(0.0, 0.2, 0.55 if arch == "lanka_armoury_house" else d * 0.5 + 2.2)
		open_world._spawn_enemy_logical(guard_lp, gk, "%s Guard" % lbl, false, int(h.get("hash", 99)))

	active_houses[hid] = {
		"root": h_root,
		"world_pos": wp,
		"things": house_things,
	}


func _spawn_physical_house_loot(h_root: Node3D, hid: String, wp: Vector3, basis_y: Basis, w: float, d: float, arch: String, tier: int, h_hash: int, open_world: Node, house_things: Array) -> void:
	var is_lanka := arch in ["lanka_armoury_house", "lanka_residential"]
	var is_armoury := arch in ["lanka_armoury_house", "asura_occupied_house", "supply_storehouse"]
	var spots := [
		Vector3(w * 0.24, 0.66, 0.95),
		Vector3(-w * 0.30, 0.22, -d * 0.10),
		Vector3(w * 0.30, 0.24, -d * 0.24),
	]
	var pool := [
		{"kind": "consumable", "id": "dandaka_fruits", "label": "Food", "qty": 2, "col": Color(0.88, 0.64, 0.22), "cat": "Food"},
		{"kind": "consumable", "id": "tulsi_herbal_wrap", "label": "Healing Herb", "qty": 2, "col": Color(0.24, 0.78, 0.36), "cat": "Healing"},
		{"kind": "arrow", "id": "ordinary", "label": "Arrow Bundle", "qty": 12, "col": Color(0.76, 0.56, 0.28), "cat": "Ammunition"},
	]
	if is_armoury or tier >= 2:
		pool.append({"kind": "arrow", "id": "fire", "label": "Fire Arrows", "qty": 5, "col": Color(0.96, 0.42, 0.14), "cat": "Ammunition"})
	if is_lanka or tier >= 3:
		pool.append({"kind": "arrow", "id": "piercing", "label": "Piercing Arrows", "qty": 5, "col": Color(0.45, 0.78, 0.96), "cat": "Ammunition"})
		pool.append({"kind": "item", "id": "ikshvaku_kavacha", "label": "Body Armour", "qty": 1, "col": Color(0.86, 0.72, 0.32), "cat": "Armour"})

	var count := 3 if is_armoury else 2
	for idx in range(count):
		var pick: Dictionary = pool[(h_hash + idx) % pool.size()]
		var pid := "phys_%s_%d" % [hid, idx]
		if pid in open_world._looted_containers:
			continue
		var local_p: Vector3 = spots[idx % spots.size()]
		var item_node := Node3D.new()
		item_node.position = local_p
		h_root.add_child(item_node)
		var col: Color = pick["col"]
		if str(pick["kind"]) == "arrow":
			Util.cyl(item_node, Vector3(0, 0.22, 0), 0.10, 0.44, col, false, 0.2, 0.4)
		elif str(pick["kind"]) == "item":
			Util.box(item_node, Vector3(0, 0.24, 0), Vector3(0.44, 0.48, 0.26), col, false, 0.35)
		else:
			Util.sphere(item_node, Vector3(0, 0.14, 0), 0.18, col, 0.8)

		var world_lp := wp + basis_y * local_p
		var th := {}
		th = {
			"logical_pos": world_lp,
			"qty": int(pick["qty"]),
			"cat": str(pick["cat"]),
			"text": "Pick up %s" % str(pick["label"]),
			"fn": func():
				if open_world.player != null and open_world.player.has_method("try_add_loot"):
					var res: Dictionary = open_world.player.try_add_loot(str(pick["kind"]), str(pick["id"]), int(pick["qty"]))
					if not bool(res.get("ok", false)):
						if open_world.nearby_loot_panel != null:
							open_world.nearby_loot_panel.show_capacity_warning("Backpack Full")
						if open_world.hud != null:
							open_world.hud.toast("Backpack Full — drop or use items first!", 2.4)
						return
				open_world.extra_things.erase(th)
				house_things.erase(th)
				if not (pid in open_world._looted_containers):
					open_world._looted_containers.append(pid)
				if is_instance_valid(item_node):
					item_node.queue_free()
				if open_world.hud != null:
					open_world.hud.toast("Picked up %s x%d" % [str(pick["label"]), int(pick["qty"])], 1.8)
		}
		open_world.extra_things.append(th)
		house_things.append(th)


func _grant_house_loot(rolled: Dictionary, drop_lp: Vector3, open_world: Node, lbl: String) -> void:
	var p = open_world.player
	if p == null or not is_instance_valid(p):
		return
	var parts: Array[String] = []
	var iid := str(rolled.get("item_id", ""))
	if iid != "":
		CampaignManager.unlock_item_reward(iid, open_world.hud)
		parts.append(iid.replace("_", " ").capitalize())
	var atype := str(rolled.get("arrow_type", "ordinary"))
	var acnt := int(rolled.get("arrows", 8))
	var added_arr: int = p.add_ammo(atype, acnt)
	if added_arr < acnt:
		open_world._spawn_ground_drop(drop_lp, "arrow", atype, acnt - added_arr)
	parts.append("+%d %s Arrows" % [acnt, atype.capitalize()])
	var bid := str(rolled.get("bow_id", ""))
	if bid != "":
		var ubows: Array = p.survival_state.get("unlocked_bows", [])
		if not (bid in ubows):
			ubows.append(bid)
			p.survival_state["unlocked_bows"] = ubows
			parts.append(str(_SCDB.get_bow_spec(bid).get("name", bid)))
	var cons: Dictionary = rolled.get("consumables", {})
	for raw_c in cons.keys():
		var c_id := str(raw_c)
		var qty := int(cons[raw_c])
		if p.add_consumable(c_id, qty):
			parts.append("%s x%d" % [str(_SCDB.get_consumable_spec(c_id).get("name", c_id)), qty])
		else:
			open_world._spawn_ground_drop(drop_lp, "consumable", c_id, qty)
	var aud := open_world.get_node_or_null("/root/Audio")
	if aud != null:
		aud.play_sfx("chest")
	if open_world.hud != null:
		open_world.hud.toast("%s: %s" % [lbl, ", ".join(parts)], 3.8)
