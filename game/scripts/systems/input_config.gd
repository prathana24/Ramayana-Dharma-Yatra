extends Node

## Authoritative InputMap configuration & control bindings for Ramayana: Dharma Yatra.
## Supports remapping, UI binding display, and shared on-foot / mounted actions.

const ACTION_DEFS := {
	"move_forward": [KEY_W],
	"move_backward": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"sprint": [KEY_SHIFT],
	"jump": [KEY_SPACE],
	"dive": [KEY_Q, KEY_CTRL],
	"dodge": [KEY_C],
	"attack_light": [KEY_F],
	"block": [KEY_B],
	"special_astra": [KEY_V],
	"interact": [KEY_E],
	"mount_dismount": [KEY_E],
	"camera_toggle": [KEY_C],
	"journal_toggle": [KEY_J],
	"tracker_toggle": [KEY_TAB],
	"world_map_toggle": [KEY_M],
	"minimap_zoom": [KEY_N],
	"debug_overlay": [KEY_F3],
	"pause_toggle": [KEY_ESCAPE],
}

const MOUSE_BUTTON_DEFS := {
	"attack_light": MOUSE_BUTTON_LEFT,
	"aim_bow": MOUSE_BUTTON_RIGHT,
}


func _ready() -> void:
	ensure_actions()


func ensure_actions() -> void:
	for action_name in ACTION_DEFS.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var existing := InputMap.action_get_events(action_name)
		if existing.is_empty():
			for kc in ACTION_DEFS[action_name]:
				var ev := InputEventKey.new()
				ev.physical_keycode = kc
				ev.keycode = kc
				InputMap.action_add_event(action_name, ev)
	for action_name in MOUSE_BUTTON_DEFS.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var has_mb := false
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_DEFS[action_name]:
				has_mb = true
				break
		if not has_mb:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_DEFS[action_name]
			InputMap.action_add_event(action_name, mb)


func rebind_key(action_name: String, keycode: int) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for ev in InputMap.action_get_events(action_name).duplicate():
		if ev is InputEventKey:
			InputMap.action_erase_event(action_name, ev)
	var kev := InputEventKey.new()
	kev.keycode = keycode
	kev.physical_keycode = keycode
	InputMap.action_add_event(action_name, kev)


func get_key_label(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return "?"
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var code: int = ev.keycode if ev.keycode != 0 else ev.physical_keycode
			return OS.get_keycode_string(code)
	return "?"


static func get_controls_reference() -> Dictionary:
	return {
		"on_foot": [
			["W / A / S / D", "Move relative to camera"],
			["Shift", "Sprint (consumes stamina & hunger)"],
			["Space", "Jump"],
			["Left Click / F", "Melee Strike / Shoot Bow when aiming"],
			["Right Click (Hold)", "Aim Kodanda / Ash / Vajra Bow"],
			["R", "Reload Quiver from Reserve"],
			["1-4 / T", "Select Arrow Type (Ordinary / Fire / Piercing / Divine)"],
			["U", "Switch Equipped Bow"],
			["H / G", "Timed Herbal Heal [H] / Eat Provisions [G]"],
			["C / B", "Dodge Roll / Guard Block"],
			["E", "Open/Close House Doors, Loot Chests, Speak, or Mount"],
		],
		"horse": [
			["W / S", "Ride Forward / Slow & Reverse"],
			["A / D", "Turn Left / Right"],
			["Shift", "Gallop (faster speed tier)"],
			["Space", "Leap over obstacles & rocks"],
			["C", "Cycle Mounted Camera View (Standard / Close / Wide)"],
			["E", "Dismount cleanly onto nearby ground"],
		],
		"elephant": [
			["W / S", "March Forward / Slow & Reverse"],
			["A / D", "Heavy Turn Left / Right"],
			["C", "Cycle Elevated Howdah Camera View"],
			["E", "Dismount cleanly (Elephant cannot gallop, jump, or cross deep water)"],
		],
		"ui": [
			["I", "Open / Close Field Bag & Equipment Inventory"],
			["M", "Full-Screen World Map Atlas (Click to set Custom Marker)"],
			["N / K", "Cycle Minimap Zoom / Toggle Round or Square"],
			["J", "Open / Close Mission Journal"],
			["F3", "Toggle Open-World Streaming & Floating-Origin Debug HUD"],
			["F5", "Open Demo Stage Jump Menu"],
			["Esc", "Pause / Back"],
		],
	}
