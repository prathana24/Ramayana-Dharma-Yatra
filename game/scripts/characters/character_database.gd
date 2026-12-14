class_name CharacterDatabase
extends RefCounted
## Data-driven registry for playable characters, extensible for future roster additions.

const ROSTER_ORDER := ["rama", "lakshmana", "hanuman", "ravana", "jatayu"]

const CHARACTERS := {
	"rama": {
		"id": "rama",
		"name": "Lord Rama",
		"title": "THE PRINCE OF AYODHYA",
		"role": "Maryada Purushottam  •  Master Archer",
		"weapon": "Kodanda Bow & Arrows",
		"intro": "Where righteousness falters, Dharma rises. Bearer of the Kodanda, the prince of Ayodhya begins a journey that tests devotion, duty, and destiny.",
		"abilities": [
			"Kodanda Charged Volleys",
			"Close-Quarter Blade Strikes",
			"Agneyastra & Divine Focus",
		],
		"scene_path": "res://scenes/characters/rama.tscn",
		"walk_speed": 6.2,
		"sprint_speed": 10.2,
		"jump_vel": 7.8,
		"max_health": 120.0,
		"can_fly": false,
		"attack_anim": "BowShoot",
		"showcase_anim": "BowAim",
		"showcase_distance": 3.35,
		"gameplay_camera_distance": 4.6,
		"capsule_radius": 0.36,
		"capsule_height": 1.82,
		"accent_color": Color(0.95, 0.72, 0.25),
		"stats": {"Power": 92, "Agility": 85, "Resolve": 100},
	},
	"lakshmana": {
		"id": "lakshmana",
		"name": "Lakshmana",
		"title": "THE GUARDIAN OF EXILE",
		"role": "Fierce Protector  •  Bow & Khadga",
		"weapon": "Saranga Bow & Khadga Blade",
		"intro": "Bound by unyielding loyalty and vigilant courage, Lakshmana walks beside his brother through deep forests and shadowed fortresses alike.",
		"abilities": [
			"Rapid Precision Archery",
			"Khadga Close-Combat Slash",
			"Steadfast Guardian Watch",
		],
		"scene_path": "res://scenes/characters/lakshmana.tscn",
		"walk_speed": 6.6,
		"sprint_speed": 10.8,
		"jump_vel": 8.2,
		"max_health": 115.0,
		"can_fly": false,
		"attack_anim": "BowShoot",
		"showcase_anim": "BowAim",
		"showcase_distance": 3.35,
		"gameplay_camera_distance": 4.6,
		"capsule_radius": 0.35,
		"capsule_height": 1.78,
		"accent_color": Color(0.24, 0.78, 0.46),
		"stats": {"Power": 86, "Agility": 94, "Resolve": 96},
	},
	"hanuman": {
		"id": "hanuman",
		"name": "Hanuman",
		"title": "THE SON OF VAYU",
		"role": "Vanara Hero  •  Strength & Devotion",
		"weapon": "Suvarna Gada",
		"intro": "Unmatched in strength and boundless in devotion, the mighty son of Vayu stands ready to leap across mountains and oceans.",
		"abilities": [
			"Suvarna Gada Shockwave Smash",
			"Vayuputra Long-Distance Leap",
			"Agile Vanara Mobility",
		],
		"scene_path": "res://scenes/characters/hanuman.tscn",
		"walk_speed": 7.4,
		"sprint_speed": 12.6,
		"jump_vel": 11.8,
		"max_health": 150.0,
		"can_fly": false,
		"attack_anim": "GadaAttack",
		"showcase_anim": "GadaAttack",
		"showcase_distance": 3.60,
		"gameplay_camera_distance": 4.9,
		"capsule_radius": 0.40,
		"capsule_height": 1.94,
		"accent_color": Color(0.98, 0.42, 0.14),
		"stats": {"Power": 98, "Agility": 96, "Resolve": 100},
	},
	"ravana": {
		"id": "ravana",
		"name": "Ravana",
		"title": "THE EMPEROR OF LANKA",
		"role": "Ten-Headed Sovereign  •  Antagonist Perspective",
		"weapon": "Chandrahas Royal Blade",
		"intro": "Master of vast armies, ancient knowledge, and skyward chariots. His towering ambition sets the great conflict across worlds into motion.",
		"abilities": [
			"Chandrahas Crescent Slash",
			"Rakshasa Maya Conjuration",
			"Sovereign Battle Command",
		],
		"scene_path": "res://scenes/characters/ravana.tscn",
		"walk_speed": 5.8,
		"sprint_speed": 9.4,
		"jump_vel": 7.5,
		"max_health": 180.0,
		"can_fly": false,
		"attack_anim": "Attack",
		"showcase_anim": "RavanaSummon",
		"showcase_distance": 4.05,
		"gameplay_camera_distance": 5.3,
		"capsule_radius": 0.45,
		"capsule_height": 2.08,
		"accent_color": Color(0.84, 0.18, 0.22),
		"stats": {"Power": 99, "Agility": 76, "Resolve": 92},
	},
	"jatayu": {
		"id": "jatayu",
		"name": "Jatayu",
		"title": "THE LAST FLIGHT OF COURAGE",
		"role": "Divine Aerial Guardian  •  Flight & Sky Strike",
		"weapon": "Iron Talons & Great Wings",
		"intro": "Ancient guardian of the forest skies. When innocent life is carried away into danger, Jatayu takes flight against impossible odds.",
		"abilities": [
			"Sustained Eagle Winged Flight",
			"High-Speed Glide & Aerial Banking",
			"Talon Dive Interception Strike",
		],
		"scene_path": "res://scenes/characters/jatayu.tscn",
		"walk_speed": 5.0,
		"sprint_speed": 18.5,
		"jump_vel": 10.5,
		"max_health": 135.0,
		"can_fly": true,
		"attack_anim": "AerialAttack",
		"showcase_anim": "FlyFlap",
		"showcase_distance": 5.30,
		"gameplay_camera_distance": 7.4,
		"capsule_radius": 0.62,
		"capsule_height": 1.88,
		"accent_color": Color(0.38, 0.72, 0.96),
		"stats": {"Power": 88, "Agility": 99, "Resolve": 100},
	},
}


static func get_roster_ids() -> Array:
	return ROSTER_ORDER.duplicate()


static func has_character(char_id: String) -> bool:
	return CHARACTERS.has(char_id.to_lower())


static func get_character(char_id: String) -> Dictionary:
	var cid := char_id.to_lower()
	if CHARACTERS.has(cid):
		return CHARACTERS[cid]
	return CHARACTERS["rama"]


static func get_scene_path(char_id: String) -> String:
	return String(get_character(char_id).get("scene_path", "res://scenes/characters/rama.tscn"))
