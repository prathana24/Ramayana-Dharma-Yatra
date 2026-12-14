class_name MountConfig
extends Resource

## Data-driven configuration preset for rideable mounts (Horse & Royal Elephant).
## Allows tuning speeds, turning, jump, safe dismount radius, water restrictions & camera modes cleanly.

@export var kind_id := "horse"
@export var display_name := "Sindhu War Horse"
@export var walk_speed := 10.8
@export var gallop_speed := 19.0
@export var can_gallop := true
@export var can_jump := true
@export var jump_velocity := 8.6
@export var turn_rate := 4.2
@export var acceleration := 24.0
@export var deceleration := 16.0
@export var capsule_radius := 0.65
@export var capsule_height := 2.0
@export var seat_height := 1.56
@export var dismount_offset_m := 1.65
@export var max_water_depth_level := -1.25
@export var max_slope_deg := 38.0
@export var camera_distances: Array[float] = [7.0, 9.6, 5.2]
@export var camera_shake_amp := 0.0
@export var restrictions_note := ""


static func for_kind(kind_val: int) -> MountConfig:
	var cfg := MountConfig.new()
	if kind_val == 1: # MountActor.Kind.ELEPHANT
		cfg.kind_id = "elephant"
		cfg.display_name = "Royal Elephant"
		cfg.walk_speed = 5.8
		cfg.gallop_speed = 5.8
		cfg.can_gallop = false
		cfg.can_jump = false
		cfg.jump_velocity = 0.0
		cfg.turn_rate = 1.65
		cfg.acceleration = 9.0
		cfg.deceleration = 11.0
		cfg.capsule_radius = 1.35
		cfg.capsule_height = 3.2
		cfg.seat_height = 2.98
		cfg.dismount_offset_m = 2.4
		cfg.max_water_depth_level = -0.35
		cfg.max_slope_deg = 20.0
		cfg.camera_distances = [8.8, 12.2, 6.8]
		cfg.camera_shake_amp = 0.055
		cfg.restrictions_note = "Heavy tusker cannot climb steep slopes (>20°), gallop, jump cliffs, or wade into deep rivers."
	else:
		cfg.kind_id = "horse"
		cfg.display_name = "Sindhu War Horse"
		cfg.walk_speed = 10.8
		cfg.gallop_speed = 19.0
		cfg.can_gallop = true
		cfg.can_jump = true
		cfg.jump_velocity = 8.6
		cfg.turn_rate = 4.2
		cfg.acceleration = 24.0
		cfg.deceleration = 15.0
		cfg.capsule_radius = 0.65
		cfg.capsule_height = 2.0
		cfg.seat_height = 1.56
		cfg.dismount_offset_m = 1.65
		cfg.max_water_depth_level = -1.25
		cfg.max_slope_deg = 38.0
		cfg.camera_distances = [7.0, 9.6, 5.2]
		cfg.camera_shake_amp = 0.0
		cfg.restrictions_note = "Agile war-steed: [Shift] Gallop and [Space] Jump obstacles."
	return cfg
