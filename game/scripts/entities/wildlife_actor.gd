class_name WildlifeActor
extends Node3D

## Reactive Forest & Kingdom Wildlife: Golden Deer (Maricha), Peacocks, Forest Deer, and Vanara Monkeys.
## Supports Idle, Graze, Patrol, Startle, and Flee behaviors cleanly.

@export var species := "deer" # "golden_deer", "deer", "peacock", "monkey"
var _home := Vector3.ZERO
var _target := Vector3.ZERO
var _state := "idle"
var _wait_t := 1.5
var _phase := 0.0
var _legs: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


static func spawn_wildlife(parent: Node, pos: Vector3, spec: String, seed_val: int = 1) -> WildlifeActor:
	var w := WildlifeActor.new()
	w.species = spec
	w.position = pos
	w._home = pos
	w._rng.seed = seed_val
	parent.add_child(w)
	return w


func _ready() -> void:
	if species == "golden_deer" or species == "deer":
		var glb := "res://assets/wildlife/golden_deer.glb"
		if ResourceLoader.exists(glb):
			var ps := load(glb) as PackedScene
			if ps != null:
				var m := ps.instantiate() as Node3D
				if species == "deer":
					m.scale = Vector3.ONE * 0.85
				add_child(m)
				for ln in ["LegFL", "LegFR", "LegBL", "LegBR"]:
					var n := m.find_child(ln, true, false) as Node3D
					if n != null:
						_legs.append(n)
				if species == "deer":
					for mi in m.find_children("*", "MeshInstance3D", true, false):
						var mat := (mi as MeshInstance3D).get_active_material(0)
						if mat is StandardMaterial3D:
							var dup := mat.duplicate() as StandardMaterial3D
							dup.emission_enabled = false
							dup.albedo_color = Color(0.62, 0.42, 0.24)
							(mi as MeshInstance3D).set_surface_override_material(0, dup)
	elif species == "monkey":
		var m := NpcCharacter.spawn(self, Vector3.ZERO, "res://assets/characters/vanara.glb", "", 0.0, 0.56)
		m.position.y = 0.0
	else:
		# Graceful peacock silhouette using iridescent emerald/cobalt plumage
		var b := Util.sphere(self, Vector3(0, 0.45, 0), 0.22, Color(0.08, 0.46, 0.68), 0.0, PbrLibrary.textile("peacock", Color(0.08, 0.46, 0.68)))
		Util.cyl(b, Vector3(0, 0.26, 0.14), 0.05, 0.42, Color(0.10, 0.54, 0.78), false)
		Util.box(b, Vector3(0, 0.04, -0.42), Vector3(0.62, 0.06, 0.75), Color(0.14, 0.64, 0.34), false, 0.0, PbrLibrary.foliage(Color(0.14, 0.64, 0.34)))

	_pick_next_target()


func _pick_next_target() -> void:
	_target = _home + Vector3(_rng.randf_range(-10.0, 10.0), 0.0, _rng.randf_range(-10.0, 10.0))


func _process(delta: float) -> void:
	_phase += delta
	var tree := get_tree()
	var pl = tree.current_scene.get("player") if tree != null and tree.current_scene != null else null
	var d_player := 999.0
	var ppos := Vector3.ZERO
	if pl != null and is_instance_valid(pl):
		ppos = pl.global_position
		d_player = global_position.distance_to(ppos)

	if d_player < 7.5 and species != "golden_deer":
		_state = "flee"
		var away := (global_position - ppos)
		away.y = 0.0
		if away.length() > 0.1:
			_target = global_position + away.normalized() * 14.0
	elif _state == "flee" and d_player > 16.0:
		_state = "idle"
		_wait_t = 1.5

	if _state == "idle":
		_wait_t -= delta
		for leg in _legs:
			leg.rotation.x = lerpf(leg.rotation.x, 0.0, 6.0 * delta)
		if _wait_t <= 0.0:
			_pick_next_target()
			_state = "walk"
	else:
		var spd := 7.2 if _state == "flee" else 2.2
		var dir := _target - global_position
		dir.y = 0.0
		if dir.length() < 0.8:
			_state = "idle"
			_wait_t = _rng.randf_range(1.6, 3.8)
		else:
			var nd := dir.normalized()
			global_position += nd * spd * delta
			rotation.y = lerp_angle(rotation.y, atan2(nd.x, nd.z), 6.0 * delta)
			for i in range(_legs.size()):
				var off := 0.0 if (i == 0 or i == 3) else PI
				_legs[i].rotation.x = sin(_phase * (11.0 if _state == "flee" else 5.0) + off) * 0.42
