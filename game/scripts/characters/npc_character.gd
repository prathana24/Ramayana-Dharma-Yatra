class_name NpcCharacter
extends Node3D

## Spawns a rigged GLB character with optional overhead Label3D and animation helpers.

var rig: CharacterRig
var label: Label3D
var faction := "friendly_npc"


static func spawn(parent: Node, pos: Vector3, glb_path: String, label_text: String = "", yaw: float = 0.0, char_scale: float = 1.0, faction_id: String = "friendly_npc") -> NpcCharacter:
	var npc := NpcCharacter.new()
	npc.faction = faction_id
	npc.position = pos
	npc.rotation.y = yaw
	npc.scale = Vector3.ONE * char_scale
	parent.add_child(npc)

	var scene: PackedScene = load(glb_path)
	if scene != null:
		var rig_node := CharacterRig.new()
		rig_node.model_scene = scene
		npc.add_child(rig_node)
		npc.rig = rig_node

	if label_text != "":
		var l := Label3D.new()
		l.text = label_text
		l.position.y = 2.25
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 42
		l.outline_size = 12
		l.modulate = Color(1.0, 0.94, 0.72)
		npc.add_child(l)
		npc.label = l

	return npc


func set_talking(talking: bool) -> void:
	if rig != null:
		rig.travel("Talk" if talking else "Idle")


func play_action(action_name: String) -> void:
	if rig != null:
		rig.trigger_action(action_name)


func update_move(speed: float) -> void:
	if rig != null:
		rig.update_locomotion(speed, true, false, false, false)
