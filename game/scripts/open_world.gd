class_name OpenWorldScene
extends Node3D

const _FR := preload("res://scripts/systems/faction_rules.gd")
const _PDB := preload("res://scripts/systems/poi_database.gd")
const _LM := preload("res://scripts/systems/loot_manager.gd")
const _RMM := preload("res://scripts/systems/region_mood_manager.gd")
const _MEM := preload("res://scripts/systems/map_event_manager.gd")
const _SCDB := preload("res://scripts/systems/survival_combat_db.gd")
const _LC := preload("res://scripts/entities/lakshmana_companion.gd")
const _BM := preload("res://scripts/ui/bag_modal.gd")
const _NLP := preload("res://scripts/ui/nearby_loot_panel.gd")
const _HIM := preload("res://scripts/systems/house_interior_manager.gd")
const _HIDB := preload("res://scripts/systems/house_interior_db.gd")

## Unified 12 km x 20 km Continuous Open World of Bharatavarsha.
## Hosts 512m streamed chunks, floating-origin coordinate shifting,
## region-based ambient lighting/sky transitions, persistent mounts, NPCs,
## Rakshasa patrols, natural world boundaries, Save v3 integration & F3 telemetry.

const AMBIENT_PRESETS := {
	"himalayan_frontier": {"top": Color(0.22, 0.36, 0.62), "hor": Color(0.76, 0.84, 0.94), "sun": Color(0.92, 0.95, 1.00), "fog": 0.0014, "amb": 0.78},
	"ayodhya": {"top": Color(0.26, 0.50, 0.82), "hor": Color(0.72, 0.80, 0.90), "sun": Color(1.00, 0.95, 0.84), "fog": 0.0009, "amb": 0.72},
	"dandakaranya": {"top": Color(0.20, 0.44, 0.66), "hor": Color(0.56, 0.68, 0.58), "sun": Color(0.96, 0.92, 0.76), "fog": 0.0013, "amb": 0.66},
	"southern_coast": {"top": Color(0.22, 0.54, 0.86), "hor": Color(0.76, 0.84, 0.88), "sun": Color(1.00, 0.96, 0.86), "fog": 0.0008, "amb": 0.75},
	"ram_setu": {"top": Color(0.18, 0.52, 0.88), "hor": Color(0.72, 0.86, 0.92), "sun": Color(1.00, 0.97, 0.88), "fog": 0.0007, "amb": 0.78},
	"lanka": {"top": Color(0.26, 0.22, 0.36), "hor": Color(0.68, 0.48, 0.36), "sun": Color(1.00, 0.80, 0.56), "fog": 0.0012, "amb": 0.62},
}

var chunks_root: Node3D
var entities_root: Node3D
var player: Player
var hud: Hud
var streamer: WorldStreamer
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var pause_panel: PanelContainer
var controls_panel: PanelContainer
var demo_panel: PanelContainer
var tutorial_panel: PanelContainer
var _tut_title_lbl: Label
var _tut_body_lbl: Label
var debug_panel: PanelContainer
var debug_label: Label

var mounts: Array[MountActor] = []
var enemies: Array[EnemyActor] = []
var enemy_logical_homes: Array[Vector3] = []
var friendly_npcs: Array = [] # {node: Node3D, faction: String, name: String, logical_pos: Vector3}
var things: Array = []        # {logical_pos: Vector3, text: String, fn: Callable}
var extra_things: Array = []  # {logical_pos: Vector3, text: String, fn: Callable}
var projectiles: Array = []   # {node: Node3D, vel: Vector3, dmg: float, life: float, from_player: bool}

var _last_safe_logical_pos := WorldConfig.START_LOGICAL_POS
var _prev_logical_pos := WorldConfig.START_LOGICAL_POS
var _has_prev_lp := false
var _boundary_toast_cd := 0.0
var _faction_warn_cd := 0.0
var _discovery_cd := 0.0
var _autosave_cd := 45.0
var _current_region_id := "ayodhya"
var demo_jumps_used: Array[String] = []
var _world_seed: int = 108108
var _looted_containers: Array[String] = []
var _ravana_boss: EnemyActor = null
var _map_events: _MEM = null
var lakshmana_companion: Node3D = null
var bag_modal: Control = null
var nearby_loot_panel: Control = null
var _loot_scan_cd := 0.0
var house_interiors: _HIM = null
var _house_tick := 0.0
var _last_checkpoint: Dictionary = {}
var _victory_panel: PanelContainer = null
var _defeat_panel: PanelContainer = null
var _boss_warn_shown := false
var _ravana_p3_hint_cd := 0.0
var _checkpoint_cd := 45.0
var _fire_rain_visual: Node3D = null
var _supply_drop_visual: Node3D = null
var _waypoint_beacon: Node3D
var _waypoint_label: Label3D

# Telemetry counters (exposed in F3 Debug HUD & automated traversal reports)
var fall_restore_count := 0
var delta_violation_count := 0
var max_observed_step_delta := 0.0
var _current_sun_color := Color(1.0, 0.95, 0.84)
var _current_fog_color := Color(0.72, 0.80, 0.90)
var _current_fog_density := 0.0009

# Automated Full-Continent Traversal Harness (--autowalk-test)
var autowalk_active := false
var _aw_idx := 0
var _aw_waypoints: Array = []
var _aw_log_rows: Array[String] = []
var _aw_regions_seen: Array[String] = []
var _aw_frame_count := 0
var _aw_peak_chunks := 0
var _aw_stuck_timer := 0.0
var _aw_last_check_xz := Vector2.ZERO
var _aw_start_msec := 0
var _aw_quick := false
var _aw_timescale := 16.0
var _aw_frame_times_ms: Array[float] = []
var _aw_last_frame_usec := 0
var _aw_peak_chunk_ms := 0.0
var _aw_start_mem_mb := 0.0
var _aw_screenshots: Array[String] = []
var _aw_snapped_regions: Array[String] = []


func _ready() -> void:
	chunks_root = Node3D.new()
	chunks_root.name = "ChunksRoot"
	add_child(chunks_root)

	entities_root = Node3D.new()
	entities_root.name = "EntitiesRoot"
	add_child(entities_root)

	_setup_atmosphere()

	streamer = WorldStreamer.new()
	streamer.name = "WorldStreamer"
	add_child(streamer)
	streamer.region_entered.connect(_on_region_entered)

	# Resolve spawn logical position cleanly (Save / Pending Target / Ayodhya Palace)
	var spawn_lp := WorldConfig.START_LOGICAL_POS
	var save_data: Dictionary = {}
	var gm := get_node_or_null("/root/Game")
	if gm != null:
		if gm.get("pending_spawn_logical") is Vector3 and gm.pending_spawn_logical != Vector3.INF:
			spawn_lp = gm.pending_spawn_logical
			gm.pending_spawn_logical = Vector3.INF
		if gm.get("pending_save_data") is Dictionary and not gm.pending_save_data.is_empty():
			save_data = gm.pending_save_data.duplicate(true)
			gm.pending_save_data = {}

	var gy := WorldConfig.terrain_height(spawn_lp.x, spawn_lp.z)
	if absf(spawn_lp.y - gy) > 8.0 or spawn_lp.y < gy - 0.2:
		spawn_lp.y = maxf(gy, -0.4) + 0.45

	WorldConfig.reset_origin(spawn_lp)
	_last_safe_logical_pos = spawn_lp
	_prev_logical_pos = spawn_lp

	streamer.initialize_open_world(chunks_root)
	streamer.ensure_immediate_chunk_sync(spawn_lp)

	player = Player.new()
	player.position = WorldConfig.to_engine(spawn_lp)
	entities_root.add_child(player)

	hud = Hud.new()
	add_child(hud)
	player.damaged.connect(func(_amt): hud.flash_damage())
	player.died.connect(_on_player_died)
	player.attacked.connect(_on_player_attacked)
	player.special_attacked.connect(_on_player_special)
	hud.pause_requested.connect(_toggle_pause)
	hud.reload_requested.connect(_trigger_arrow_reload)
	_build_pause_menu()
	_build_controls_modal()
	_build_demo_shortcut_menu()
	_build_mount_tutorial_popup()
	_build_debug_overlay()
	_build_waypoint_beacon()

	if not save_data.is_empty():
		_world_seed = int(save_data.get("world_seed", 108108))
		if _world_seed == 0:
			_world_seed = 108108
		_looted_containers.clear()
		for lc_id in save_data.get("looted_containers", []):
			_looted_containers.append(str(lc_id))
	else:
		_world_seed = (int(Time.get_unix_time_from_system()) & 0x7FFFF) + 100000
		_looted_containers.clear()

	_populate_world_content(save_data)

	if not save_data.is_empty():
		_apply_save_data(save_data)
	else:
		player.init_survival_state({})
		var cmd_boot := OS.get_cmdline_args() + OS.get_cmdline_user_args()
		var mm_boot := get_node_or_null("/root/MissionManager")
		if mm_boot != null and not ("--autowalk-test" in cmd_boot) and (gm == null or str(gm.selected_character) == "rama"):
			if mm_boot.has_method("activate_vanvas_story_start"):
				mm_boot.activate_vanvas_story_start()

	_build_bag_modal()
	_build_ending_overlays()
	house_interiors = _HIM.new()
	house_interiors.update(spawn_lp, self)
	_capture_checkpoint()

	var reg := WorldConfig.get_region_at_logical(spawn_lp)
	_current_region_id = str(reg.get("id", "dandakaranya"))
	_apply_region_atmosphere(_current_region_id, 1.0)
	if hud != null:
		hud.set_objective(_build_objective_text())
		if not save_data.is_empty():
			hud.toast("Entered %s" % str(reg.get("name", "Vanvas Forest")), 3.2)

	var ic := get_node_or_null("/root/InputConfig")
	if ic != null and ic.has_method("ensure_actions"):
		ic.ensure_actions()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	var cmd_all := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if "--autowalk-test" in cmd_all:
		_init_autowalk_test()


func _setup_atmosphere() -> void:
	Util.environment(self, Color(0.26, 0.50, 0.82), Color(0.72, 0.80, 0.90), 0.72, Color(1.0, 0.95, 0.84), 0.0009)
	for c in get_children():
		if c is WorldEnvironment:
			world_env = c as WorldEnvironment
		elif c is DirectionalLight3D and (c as DirectionalLight3D).shadow_enabled:
			sun_light = c as DirectionalLight3D


func _apply_region_atmosphere(_rid: String, weight: float) -> void:
	var m: Dictionary = _RMM.sample_mood_at(WorldConfig.logical_player_pos.z)
	_current_sun_color = _current_sun_color.lerp(m["sun_color"] as Color, weight)
	_current_fog_color = _current_fog_color.lerp(m["fog_color"] as Color, weight)
	_current_fog_density = lerpf(_current_fog_density, float(m["fog_density"]), weight)
	if sun_light != null:
		sun_light.light_color = _current_sun_color
		sun_light.light_energy = lerpf(sun_light.light_energy, float(m["sun_energy"]), weight)
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		env.fog_light_color = _current_fog_color
		env.fog_density = _current_fog_density
		env.ambient_light_color = env.ambient_light_color.lerp(m["ambient_color"] as Color, weight)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, float(m["ambient_energy"]), weight)
		env.tonemap_exposure = lerpf(env.tonemap_exposure, float(m["exposure"]), weight)
		env.adjustment_enabled = true
		env.adjustment_contrast = lerpf(env.adjustment_contrast, float(m["contrast"]), weight)
		env.adjustment_saturation = lerpf(env.adjustment_saturation, float(m["saturation"]), weight)
		if env.sky != null:
			var smat := env.sky.sky_material
			if smat is ShaderMaterial:
				var shm := smat as ShaderMaterial
				var cur_top: Variant = shm.get_shader_parameter("mood_top")
				var cur_hor: Variant = shm.get_shader_parameter("mood_horizon")
				var tcol: Color = cur_top if cur_top is Color else (m["sky_top"] as Color)
				var hcol: Color = cur_hor if cur_hor is Color else (m["sky_horizon"] as Color)
				shm.set_shader_parameter("mood_top", tcol.lerp(m["sky_top"] as Color, weight))
				shm.set_shader_parameter("mood_horizon", hcol.lerp(m["sky_horizon"] as Color, weight))
				var cur_mix := float(shm.get_shader_parameter("mood_mix"))
				shm.set_shader_parameter("mood_mix", lerpf(cur_mix, float(m["sky_tint_strength"]), weight))
			elif smat is ProceduralSkyMaterial:
				var psky := smat as ProceduralSkyMaterial
				psky.sky_top_color = psky.sky_top_color.lerp(m["sky_top"] as Color, weight)
				psky.sky_horizon_color = psky.sky_horizon_color.lerp(m["sky_horizon"] as Color, weight)
				psky.ground_horizon_color = psky.sky_horizon_color


func _on_region_entered(rid: String, reg: Dictionary) -> void:
	if rid == _current_region_id:
		return
	_current_region_id = rid
	if hud != null and rid != "himalayan_frontier":
		hud.toast("Entering Region: %s" % str(reg.get("name", rid.capitalize())), 3.6)


func _build_objective_text() -> String:
	var gm := get_node_or_null("/root/Game")
	var dest_id := str(gm.profile.get("active_destination", "sarayu_ghat")) if (gm != null and gm.get("profile") is Dictionary) else "sarayu_ghat"
	var lm := WorldMapData.get_landmark(dest_id)
	if not lm.is_empty():
		var dist_m := Vector2(WorldConfig.logical_player_pos.x, WorldConfig.logical_player_pos.z).distance_to(lm["world_pos"])
		return "Destination: %s (%s)" % [str(lm["name"]), WorldMapData.format_distance(dist_m)]
	return "Explore Bharatavarsha seamlessly from Ayodhya to Lanka"


func _populate_world_content(save_data: Dictionary) -> void:
	# 1. Persistent Mounts (use saved positions if continuing, else default stables/camps)
	var saved_mounts = save_data.get("world_mounts", [])
	if saved_mounts is Array and not saved_mounts.is_empty():
		for sm in saved_mounts:
			if not (sm is Dictionary):
				continue
			var pos_arr = sm.get("logical_pos", [54.0, 0.2, -7140.0])
			var lp := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
			var mk := MountActor.Kind.ELEPHANT if str(sm.get("kind", "horse")) == "elephant" else MountActor.Kind.HORSE
			_spawn_persistent_mount(lp, mk, float(sm.get("yaw", 0.0)))
	else:
		_spawn_persistent_mount(Vector3(18.0, 0.0, -7160.0), MountActor.Kind.HORSE, 0.4)
		_spawn_persistent_mount(Vector3(54.0, 0.0, -7140.0), MountActor.Kind.HORSE, 0.0)
		_spawn_persistent_mount(Vector3(46.0, 0.0, -7146.0), MountActor.Kind.ELEPHANT, -0.3)
		_spawn_persistent_mount(Vector3(-28.0, 0.0, -6242.0), MountActor.Kind.HORSE, 0.1)
		_spawn_persistent_mount(Vector3(-28.0, 0.0, -4605.0), MountActor.Kind.HORSE, 0.2)
		_spawn_persistent_mount(Vector3(38.0, 0.0, -3410.0), MountActor.Kind.ELEPHANT, -0.15)
		_spawn_persistent_mount(Vector3(14.0, 0.0, -2785.0), MountActor.Kind.HORSE, 0.0)
		_spawn_persistent_mount(Vector3(-95.0, 0.0, 2650.0), MountActor.Kind.ELEPHANT, 0.2)
		_spawn_persistent_mount(Vector3(-18.0, 0.0, 2995.0), MountActor.Kind.HORSE, 0.0)

	# 2. Story NPCs & Dialogue Interactables + Collectibles across 12 km x 20 km continent
	_spawn_npc(Vector3(-12.0, 0.0, -7208.0), "res://assets/characters/sage.glb", "Sage Vasishtha", "Speak with Sage Vasishtha", func():
		hud.open_chat("vasishtha", "Sage Vasishtha")
		_notify_mm_talk("vasishtha")
	, "friendly_npc")
	_spawn_npc(Vector3(10.0, 0.0, -7210.0), "res://assets/characters/king.glb", "King Dasharatha", "Speak with King Dasharatha", func():
		hud.open_chat("dasharatha", "King Dasharatha")
		_notify_mm_talk("dasharatha")
	, "friendly_npc")
	_spawn_npc(Vector3(-12.0, 0.0, -7305.0), "res://assets/characters/citizen.glb", "Sarayu Ferryman", "Seek Sarayu Blessings", func():
		hud.toast("Sarayu's sacred waters restore your vigour. +1 Dharma!", 3.2)
		Game.add_dharma(1)
		_notify_mm_interact("sarayu_blessing")
	, "peaceful_villager")
	_spawn_npc(Vector3(18.0, 0.0, -5748.0), "res://assets/characters/citizen.glb", "Nishada Raja Guha", "Speak with Guha", func():
		hud.open_chat("guha", "Nishada Raja Guha")
		_notify_mm_talk("guha")
	, "peaceful_villager")
	_spawn_npc(Vector3(-92.0, 0.0, -4546.0), "res://assets/characters/sage.glb", "Rishi Bharadwaja", "Seek Sage Bharadwaja's Counsel", func():
		hud.toast("Bharadwaja: Follow the forest path south toward the Godavari & Panchavati.", 4.5)
	, "friendly_npc")
	_spawn_npc(Vector3(-82.0, 0.0, -3448.0), "res://assets/characters/sage.glb", "Sage Agastya", "Speak with Sage Agastya", func():
		hud.open_chat("agastya", "Sage Agastya")
		_notify_mm_talk("agastya")
	, "friendly_npc")
	var gm_story := get_node_or_null("/root/Game")
	var hero_story := str(gm_story.selected_character) if gm_story != null else "rama"
	if hero_story == "lakshmana":
		_spawn_npc(Vector3(-8.0, 0.0, -2796.0), "res://assets/characters/sita.glb", "Mata Sita", "Speak with Mata Sita", func():
			hud.open_chat("sita", "Mata Sita")
			_notify_mm_talk("sita")
		, "friendly_npc")
	else:
		_spawn_inscription(Vector3(-8.0, 0.0, -2796.0), "Panchavati Ashram Trail", "Ravana carried Mata Sita south toward Lanka. Follow the southern trail through Kishkindha to Ram Setu!")
	var gm := get_node_or_null("/root/Game")
	var hero_id := str(gm.selected_character) if gm != null else "rama"
	if hero_id == "rama":
		var l_base := WorldConfig.logical_player_pos + Vector3(3.2, 0.0, 2.2)
		var l_gy := WorldConfig.terrain_height(l_base.x, l_base.z)
		var l_lp := Vector3(l_base.x, maxf(l_gy, 0.0), l_base.z)
		lakshmana_companion = _LC.spawn_companion(entities_root, WorldConfig.to_engine(l_lp))
		lakshmana_companion.fire_projectile.connect(func(origin: Vector3, vel: Vector3, dmg: float, col: Color):
			_spawn_projectile(origin, vel, dmg, col, true)
		)
	else:
		_spawn_npc(Vector3(8.0, 0.0, -2796.0), "res://assets/characters/lakshmana.glb", "Lakshmana", "Speak with Lakshmana", func():
			hud.open_chat("lakshmana", "Lakshmana")
		, "friendly_npc")
	_spawn_npc(Vector3(308.0, 0.0, -2676.0), "res://scenes/characters/jatayu.tscn", "Jatayu", "Speak with Jatayu", func():
		hud.open_chat("jatayu", "Jatayu")
	, "friendly_npc")
	_spawn_npc(Vector3(92.0, 0.0, -1096.0), "res://assets/characters/sage.glb", "Mata Shabari", "Speak with Mata Shabari", func():
		hud.open_chat("shabari", "Mata Shabari")
		_notify_mm_talk("shabari")
	, "friendly_npc")
	_spawn_npc(Vector3(-118.0, 0.0, 454.0), "res://assets/characters/hanuman.glb", "Hanuman", "Speak with Hanuman", func():
		hud.open_chat("hanuman", "Hanuman")
		_notify_mm_talk("hanuman")
	, "friendly_npc")
	_spawn_npc(Vector3(-90.0, 0.0, 2652.0), "res://assets/characters/vanara.glb", "King Sugriva", "Speak with King Sugriva", func():
		hud.toast("Sugriva: The Vanara host awaits your march across Dhanushkodi & Ram Setu.", 4.2)
		_notify_mm_interact("sugriva_ally")
	, "friendly_npc")
	_spawn_npc(Vector3(8.0, 0.0, 3022.0), "res://assets/characters/vanara.glb", "Architect Nala", "Inspect Ram Setu Span", func():
		hud.toast("Nala: Walk straight south (+Z) onto the 1 km Ram Setu causeway to reach Lanka!", 4.2)
		_notify_mm_interact("nala_inspect")
	, "friendly_npc")
	_spawn_npc(Vector3(916.0, 0.0, 6754.0), "res://assets/characters/sita.glb", "Mata Sita (Ashoka Vatika)", "Reassure Mata Sita", func():
		hud.open_chat("sita", "Mata Sita")
		_notify_mm_talk("sita")
		Game.add_dharma(2)
	, "friendly_npc")

	# Sacred Forest Herbs for Journey to Panchavati (Step 5)
	for hpos in [Vector3(18.0, 0.0, -2840.0), Vector3(-24.0, 0.0, -2825.0), Vector3(12.0, 0.0, -2810.0)]:
		_spawn_collectible(hpos, "vanavas_herb", "Gather Sacred Panchavati Herb")

	# 3. Treasure Chests, Seeded Tiered POI Containers & Inscriptions across every region
	_spawn_chest(Vector3(-18.0, 0.0, -7145.0), "ayodhya_courtyard_cache", "surya_kavacha", 120, 3, "bastion_chest")
	_spawn_chest(Vector3(24.0, 0.0, -2782.0), "panchavati_reliquary", "dandaka_hunter_garb", 180, 3, "bastion_chest")
	_spawn_chest(Vector3(-14.0, 0.0, 3600.0), "ram_setu_offering", "setu_crest", 220, 3, "bastion_chest")
	_spawn_chest(Vector3(932.0, 0.0, 6742.0), "ashoka_vatika_seal", "chudamani_signet", 350, 4, "asura_armoury_vault")
	for lspec in _LM.build_world_container_specs():
		_spawn_chest(lspec["pos"], str(lspec["id"]), "", 0, int(lspec["tier"]), str(lspec["container_type"]))

	_spawn_inscription(Vector3(0.0, 0.0, -6806.0), "Kosala Southern Gate", "Beyond these sandstone piers lies the long southward forest trail toward Chitrakoot and Panchavati.")
	_notify_scroll_bind(extra_things[extra_things.size() - 1], "kosala_edict")
	_spawn_inscription(Vector3(0.0, 0.0, -2884.0), "Godavari Crossing", "Five great banyans shelter the Panchavati clearing ahead.")
	_spawn_inscription(Vector3(0.0, 0.0, 3105.0), "Ram Setu North Approach", "A thousand-metre floating coral causeway bridges the mainland to Trikuta.")
	# Environmental Story Clues (B3 emergent discovery — no opening exposition)
	_spawn_inscription(Vector3(-45.0, 0.0, -4580.0), "Torn Saffron Silk", "A strip of golden-edged silk caught on thorn branches, pointing southward.")
	_notify_scroll_bind(extra_things[extra_things.size() - 1], "sita_trail_clue")
	_spawn_inscription(Vector3(22.0, 0.0, -3420.0), "Shattered Chariot Bough", "Splintered timber and scorched earth mark a sudden aerial struggle.")
	_notify_scroll_bind(extra_things[extra_things.size() - 1], "sita_trail_clue")
	_spawn_inscription(Vector3(-12.0, 0.0, -2710.0), "Fallen Eagle Plume", "A great crimson-stained feather points toward the southern ocean and Lanka.")
	_notify_scroll_bind(extra_things[extra_things.size() - 1], "sita_trail_clue")

	# 4. Enemy Patrols, Chokepoint Outposts, Tier-4 Danger POI Garrisons & Ravana Boss Encounter
	_spawn_enemy_logical(Vector3(35.0, 0.0, -3950.0), "rakshasa", "Dandaka Scout", false, 11)
	_spawn_enemy_logical(Vector3(-28.0, 0.0, -2720.0), "armed_asura", "Panchavati Armed Asura", false, 22)
	_spawn_enemy_logical(Vector3(34.0, 0.0, -2695.0), "archer", "Maricha's Watcher", false, 23)
	_spawn_enemy_logical(Vector3(18.0, 0.0, -900.0), "giant", "Forest Rakshasa Guard", false, 34)
	_spawn_enemy_logical(Vector3(8.0, 0.0, 3385.0), "rakshasa", "Setu Bridge Marauder", false, 38)
	_spawn_enemy_logical(Vector3(-8.0, 0.0, 3610.0), "archer", "Setu Causeway Bowman", false, 39)
	_spawn_enemy_logical(Vector3(6.0, 0.0, 3845.0), "shield_guard", "Setu Bastion Shield Guard", false, 40)
	_spawn_enemy_logical(Vector3(-14.0, 0.0, 4245.0), "shield_guard", "Sea Bastion Shield Guard", false, 45)
	_spawn_enemy_logical(Vector3(18.0, 0.0, 4255.0), "archer", "Harbour Marksman", false, 46)
	_spawn_enemy_logical(Vector3(-42.0, 0.0, 5480.0), "armed_asura", "Lanka West Patrol", false, 51)
	_spawn_enemy_logical(Vector3(44.0, 0.0, 5600.0), "shield_guard", "Lanka Bazaar Enforcer", false, 52)
	_spawn_enemy_logical(Vector3(10.0, 0.0, 5215.0), "commander", "Indrajit's Vanguard", false, 57)
	var sp_filter := _SCDB.hero_spawn_filter(hero_id)
	if bool(sp_filter.get("spawn_ravana", false)):
		_ravana_boss = _spawn_enemy_logical(Vector3(0.0, 0.0, 6118.0), "ravana", "Ravana, King of Lanka", true, 99)
		_ravana_boss.phase_changed.connect(func(new_phase: int):
			if new_phase == 2:
				var rlp := WorldConfig.to_logical(_ravana_boss.global_position)
				_spawn_enemy_logical(rlp + Vector3(-14.0, 0.0, 10.0), "armed_asura", "Citadel Honor Guard", false, 991)
				_spawn_enemy_logical(rlp + Vector3(14.0, 0.0, 10.0), "archer", "Citadel Marksman", false, 992)
				if hud != null:
					hud.toast("Phase II — Ravana Summons His Citadel Guard!", 4.2)
			elif new_phase == 3:
				if hud != null:
					hud.toast("Phase III — Maya Barrier Active! Only Divine Astra Arrows [4] can defeat Ravana!", 5.0)
		)
		_ravana_boss.defeated.connect(func(_ea):
			_spawn_npc(Vector3(0.0, 0.0, 6138.0), "res://assets/characters/sita.glb", "Mata Sita", "Speak with Mata Sita", func():
				hud.toast("Mata Sita: Dharma has triumphed at last, Raghava.", 4.5)
			, "friendly_npc")
			_show_victory_overlay()
		)

	# Chokepoint Hostile Outpost Guards (flanking road passes outside Ayodhya/Ram Setu)
	var poi_seed := 200
	for poi in _PDB.get_chokepoints():
		var pid := str(poi.get("id", ""))
		if pid in ["dandaka_forest_pass", "panchavati_ridge_gap", "coast_road_pass", "indrajit_citadel_gate"]:
			var wp: Vector2 = poi["world_pos"]
			_spawn_enemy_logical(Vector3(wp.x - 13.0, 0.0, wp.y + 8.0), "rakshasa", "%s Sentry" % str(poi["name"]), false, poi_seed)
			_spawn_enemy_logical(Vector3(wp.x + 13.0, 0.0, wp.y - 8.0), "archer", "%s Lookout" % str(poi["name"]), false, poi_seed + 1)
			poi_seed += 2

	# Tier-4 Danger POIs ("Hot Drops") — stronger enemy garrisons flanking the fort courtyard
	for dp in _PDB.get_danger_pois():
		var did := str(dp.get("id", ""))
		if did == "ravana_court":
			continue
		var dwp: Vector2 = dp["world_pos"]
		var side := -1.0 if (int(absf(dwp.y)) % 2 == 0) else 1.0
		var base_x := dwp.x + (side * 20.0 if absf(dwp.x - WorldConfig.road_center_x(dwp.y)) < 28.0 else 0.0)
		_spawn_enemy_logical(Vector3(base_x, 0.0, dwp.y + 8.0), "commander", "%s Champion" % str(dp["name"]), false, poi_seed)
		_spawn_enemy_logical(Vector3(base_x + 7.5, 0.0, dwp.y - 6.0), "giant", "%s Crusher" % str(dp["name"]), false, poi_seed + 1)
		_spawn_enemy_logical(Vector3(base_x - 7.5, 0.0, dwp.y - 6.0), "archer", "%s Marksman" % str(dp["name"]), false, poi_seed + 2)
		poi_seed += 3


func _spawn_persistent_mount(lp: Vector3, mk: int, yaw_rad: float) -> MountActor:
	var gy := WorldConfig.terrain_height(lp.x, lp.z)
	var settled := Vector3(lp.x, maxf(gy, -0.4) + 0.15, lp.z)
	var m := MountActor.spawn_mount(entities_root, WorldConfig.to_engine(settled), mk, yaw_rad)
	m.mount_warning.connect(func(txt: String):
		if hud != null:
			hud.toast(txt, 2.8)
	)
	m.camera_mode_changed.connect(func(dist_m: float):
		if hud != null:
			hud.toast("Mounted Camera: %.1f m" % dist_m, 1.8)
	)
	m.rider_mounted.connect(_on_hero_mounted)
	mounts.append(m)
	return m


func _on_hero_mounted(m: MountActor) -> void:
	if m == null:
		return
	var k := m.kind_name()
	var gm := get_node_or_null("/root/Game")
	var seen: Array = []
	if gm != null and gm.get("profile") is Dictionary:
		seen = gm.profile.get("seen_mount_tutorials", [])
	if k in seen:
		return
	seen.append(k)
	if gm != null and gm.get("profile") is Dictionary:
		gm.profile["seen_mount_tutorials"] = seen
		SaveManager.save_profile(gm.profile)
	if tutorial_panel != null:
		_tut_title_lbl.text = "FIRST RIDE: %s CONTROLS" % ("ROYAL ELEPHANT" if k == "elephant" else "SINDHU WAR HORSE")
		if k == "elephant":
			_tut_body_lbl.text = "[W / S] March Forward / Reverse\n[A / D] Heavy Turn\n[C] Cycle Howdah Camera View\n[E] Safely Dismount onto Dry Ground\nNote: Heavy tuskers cannot gallop, jump cliffs, or wade into deep water."
		else:
			_tut_body_lbl.text = "[W / S] Ride Forward / Reverse\n[A / D] Steer\n[Shift] Gallop Fast\n[Space] Jump Obstacles\n[C] Cycle Camera Distance\n[E] Safely Dismount"
		tutorial_panel.visible = true


func _spawn_npc(lp: Vector3, glb_path: String, display_name: String, prompt: String, fn: Callable, faction_id: String = "friendly_npc") -> void:
	var gy := WorldConfig.terrain_height(lp.x, lp.z)
	var grounded := Vector3(lp.x, maxf(gy, 0.0), lp.z)
	var npc_node: Node3D = null
	if glb_path.ends_with(".tscn") and ResourceLoader.exists(glb_path):
		var holder := Node3D.new()
		holder.position = WorldConfig.to_engine(grounded)
		var ps := load(glb_path) as PackedScene
		if ps != null:
			holder.add_child(ps.instantiate())
		var l := Label3D.new()
		l.text = display_name
		l.position.y = 2.6
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 42
		l.outline_size = 12
		l.modulate = Color(1.0, 0.94, 0.72)
		holder.add_child(l)
		entities_root.add_child(holder)
		npc_node = holder
	else:
		npc_node = NpcCharacter.spawn(entities_root, WorldConfig.to_engine(grounded), glb_path, display_name, 0.0, 1.0, faction_id)
	friendly_npcs.append({"node": npc_node, "faction": faction_id, "name": display_name, "logical_pos": grounded})
	things.append({"logical_pos": grounded, "text": prompt, "fn": fn})


func _notify_mm_talk(npc_id_str: String) -> void:
	var mm := get_node_or_null("/root/MissionManager")
	if mm != null:
		mm.notify_talk(npc_id_str)


func _notify_mm_interact(interact_id_str: String) -> void:
	var mm := get_node_or_null("/root/MissionManager")
	if mm != null:
		mm.notify_interact(interact_id_str)


func _notify_scroll_bind(th: Dictionary, interact_id_str: String) -> void:
	var orig_fn: Callable = th["fn"]
	th["fn"] = func():
		orig_fn.call()
		_notify_mm_interact(interact_id_str)


func _spawn_collectible(lp: Vector3, kind_id: String, prompt_txt: String) -> void:
	# [PLACEHOLDER_herb_pickup] Tracked in docs/NEEDS_ASSETS.md
	var gy := WorldConfig.terrain_height(lp.x, lp.z)
	var grounded := Vector3(lp.x, maxf(gy, 0.0), lp.z)
	var orb := Util.sphere(entities_root, WorldConfig.to_engine(grounded + Vector3(0, 0.45, 0)), 0.35, Color(0.32, 0.96, 0.48), 1.8)
	var th := {}
	th = {"logical_pos": grounded, "text": prompt_txt, "fn": func():
		extra_things.erase(th)
		if is_instance_valid(orb):
			orb.queue_free()
		var mm := get_node_or_null("/root/MissionManager")
		if mm != null:
			mm.notify_collect(kind_id, 1)
		if hud != null:
			hud.toast("Collected %s!" % prompt_txt.replace("Gather ", ""), 2.5)
	}
	extra_things.append(th)


func _spawn_chest(lp: Vector3, cid: String, item_id: String, coins: int, tier: int = 2, container_type: String = "market_crate") -> void:
	if cid in _looted_containers:
		return
	var gy := WorldConfig.terrain_height(lp.x, lp.z)
	var grounded := Vector3(lp.x, maxf(gy, 0.0), lp.z)
	var ep := WorldConfig.to_engine(grounded)
	# Tier-distinct chest placeholder styling (PLACEHOLDER_loot_crate_t1..t4 tracked in docs/NEEDS_ASSETS.md)
	var body_col := Color(0.42, 0.25, 0.12)
	var body_mat: Material = PbrLibrary.teak_wood()
	var trim_col := Color(0.76, 0.56, 0.24)
	var trim_mat: Material = PbrLibrary.antique_bronze()
	if tier >= 4:
		body_col = Color(0.16, 0.14, 0.20)
		body_mat = PbrLibrary.dark_basalt()
		trim_col = Color(0.95, 0.30, 0.18)
		trim_mat = PbrLibrary.burnished_gold(0.65)
	elif tier == 3:
		body_col = Color(0.62, 0.52, 0.36)
		body_mat = PbrLibrary.carved_sandstone()
		trim_col = Color(0.95, 0.76, 0.26)
		trim_mat = PbrLibrary.burnished_gold(0.25)
	var box_n := Util.box(entities_root, ep + Vector3(0, 0.35, 0), Vector3(1.1, 0.7, 0.75), body_col, true, 0.0, body_mat)
	Util.box(box_n, Vector3(0, 0.36, 0), Vector3(1.15, 0.14, 0.78), trim_col, false, 0.4 if tier >= 4 else 0.15, trim_mat)
	WorldStreamer.apply_distance_culling(box_n, 0.0, 180.0)

	var rolled: Dictionary = _LM.roll_loot(_world_seed, cid, tier, container_type, item_id)
	var eff_coins: int = coins if coins > 0 else int(rolled.get("dharma", 30))
	var eff_item: String = item_id if item_id != "" else str(rolled.get("item_id", ""))
	var eff_heal: int = int(rolled.get("healing", 20))
	var eff_arrows: int = int(rolled.get("arrows", 8))
	var eff_arrow_type: String = str(rolled.get("arrow_type", "ordinary"))
	var eff_bow: String = str(rolled.get("bow_id", ""))
	var eff_cons: Dictionary = rolled.get("consumables", {})
	var prompt_name := "%s (T%d)" % [str(rolled.get("display_name", "Treasure Chest")), int(rolled.get("tier", tier))]

	var th := {}
	th = {"logical_pos": grounded, "container_id": cid, "rolled_loot": rolled, "text": "Open %s" % prompt_name, "fn": func():
		extra_things.erase(th)
		if not (cid in _looted_containers):
			_looted_containers.append(cid)
		var gnode := get_node_or_null("/root/Game")
		if gnode != null:
			gnode.award_xp(45 + tier * 20, eff_coins)
		if eff_item != "":
			CampaignManager.unlock_item_reward(eff_item, hud)
		var extra_parts: Array[String] = []
		if player != null and is_instance_valid(player):
			player.heal(float(eff_heal))
			var added_arr := player.add_ammo(eff_arrow_type, eff_arrows)
			if added_arr < eff_arrows:
				_spawn_ground_drop(grounded + Vector3(0.8, 0.0, 0.5), "arrow", eff_arrow_type, eff_arrows - added_arr)
			if eff_bow != "":
				var obows: Array = player.survival_state.get("unlocked_bows", [])
				if not (eff_bow in obows):
					obows.append(eff_bow)
					player.survival_state["unlocked_bows"] = obows
					extra_parts.append(str(_SCDB.get_bow_spec(eff_bow).get("name", eff_bow)))
			for raw_c in eff_cons.keys():
				var c_id := str(raw_c)
				var qty := int(eff_cons[raw_c])
				if not player.add_consumable(c_id, qty):
					_spawn_ground_drop(grounded + Vector3(-0.8, 0.0, 0.5), "consumable", c_id, qty)
				else:
					extra_parts.append("%s x%d" % [str(_SCDB.get_consumable_spec(c_id).get("name", c_id)), qty])
			player.refresh_equipment_from_profile()
		var aud := get_node_or_null("/root/Audio")
		if aud != null:
			aud.play_sfx("chest")
		if is_instance_valid(box_n):
			box_n.queue_free()
		if hud != null:
			var it_msg := (" • %s" % eff_item.replace("_", " ").capitalize()) if eff_item != "" else ""
			var sup_msg := (" • " + ", ".join(extra_parts)) if not extra_parts.is_empty() else ""
			hud.toast("%s: +%d %s Arrows, +%d HP%s%s" % [prompt_name, eff_arrows, eff_arrow_type.capitalize(), eff_heal, it_msg, sup_msg], 3.8)
	}
	extra_things.append(th)


func _spawn_enemy_loot_drop(lp: Vector3, drop_id: String, tier: int) -> void:
	if drop_id in _looted_containers:
		return
	var ep := WorldConfig.to_engine(lp)
	var drop_orb := Util.sphere(entities_root, ep + Vector3(0, 0.45, 0), 0.32, Color(0.95, 0.36, 0.18), 2.0)
	var rolled: Dictionary = _LM.roll_loot(_world_seed, drop_id, tier, "camp_footlocker")
	var th := {}
	th = {"logical_pos": lp, "container_id": drop_id, "text": "Collect Asura Spoils (T%d)" % tier, "fn": func():
		extra_things.erase(th)
		if not (drop_id in _looted_containers):
			_looted_containers.append(drop_id)
		var gm := get_node_or_null("/root/Game")
		if gm != null:
			gm.award_xp(30, int(rolled.get("dharma", 25)))
		if str(rolled.get("item_id", "")) != "":
			CampaignManager.unlock_item_reward(str(rolled["item_id"]), hud)
		var atype := str(rolled.get("arrow_type", "ordinary"))
		var acnt := int(rolled.get("arrows", 8))
		if player != null and is_instance_valid(player):
			player.heal(float(rolled.get("healing", 15)))
			var added := player.add_ammo(atype, acnt)
			if added < acnt:
				_spawn_ground_drop(lp + Vector3(0.6, 0.0, 0.4), "arrow", atype, acnt - added)
			var cons_d: Dictionary = rolled.get("consumables", {})
			for raw_c in cons_d.keys():
				var cid := str(raw_c)
				var qty := int(cons_d[raw_c])
				if not player.add_consumable(cid, qty):
					_spawn_ground_drop(lp + Vector3(-0.6, 0.0, 0.4), "consumable", cid, qty)
		if is_instance_valid(drop_orb):
			drop_orb.queue_free()
		if hud != null:
			hud.toast("Asura Spoils: +%d %s Arrows, +%d HP" % [acnt, atype.capitalize(), int(rolled.get("healing", 15))], 3.2)
	}
	extra_things.append(th)


func _spawn_ground_drop(lp: Vector3, kind: String, item_id: String, qty: int) -> void:
	var gy := WorldConfig.terrain_height(lp.x, lp.z)
	var grounded := Vector3(lp.x, maxf(gy, 0.0), lp.z)
	var ep := WorldConfig.to_engine(grounded)
	var orb := Util.sphere(entities_root, ep + Vector3(0, 0.35, 0), 0.26, Color(0.95, 0.78, 0.28), 2.2)
	var lbl_txt := "Pick up %s x%d" % [item_id.replace("_", " ").capitalize(), qty]
	var th := {}
	th = {"logical_pos": grounded, "text": lbl_txt, "fn": func():
		if player == null or not is_instance_valid(player):
			return
		var took := false
		if kind == "arrow":
			took = player.add_ammo(item_id, qty) > 0
		elif kind == "consumable":
			took = player.add_consumable(item_id, qty)
		elif kind == "gear":
			CampaignManager.unlock_item_reward(item_id, hud)
			took = true
		if not took:
			if hud != null:
				hud.toast("Bag full! Drop something in Bag [I] first.", 2.6)
			return
		extra_things.erase(th)
		if is_instance_valid(orb):
			orb.queue_free()
		if hud != null:
			hud.toast("Picked up %s x%d" % [item_id.replace("_", " ").capitalize(), qty], 2.2)
	}
	extra_things.append(th)


func _spawn_inscription(lp: Vector3, title: String, lore: String) -> void:
	var gy := WorldConfig.terrain_height(lp.x, lp.z)
	var grounded := Vector3(lp.x, maxf(gy, 0.0), lp.z)
	var ep := WorldConfig.to_engine(grounded)
	var pillar := Util.box(entities_root, ep + Vector3(0, 1.0, 0), Vector3(0.95, 2.0, 0.35), Color(0.74, 0.65, 0.48), true, 0.0, PbrLibrary.carved_sandstone())
	Util.box(pillar, Vector3(0, 0.85, 0), Vector3(1.05, 0.18, 0.42), Color(0.90, 0.70, 0.24), false, 0.25, PbrLibrary.burnished_gold(0.2))
	extra_things.append({"logical_pos": grounded, "text": "Read Inscription: " + title, "fn": func():
		hud.toast("%s — %s" % [title, lore], 6.0)
	})


func _spawn_enemy_logical(lp: Vector3, kind: String, title_lbl: String, is_boss_flag: bool, seed_v: int) -> EnemyActor:
	var gy := WorldConfig.terrain_height(lp.x, lp.z)
	var grounded := Vector3(lp.x, maxf(gy, 0.0), lp.z)
	var reg := WorldConfig.get_region_at_logical(grounded)
	var ea := EnemyActor.spawn_enemy(entities_root, WorldConfig.to_engine(grounded), kind, title_lbl, is_boss_flag, seed_v)
	ea.region_difficulty_mult = _SCDB.get_region_difficulty_mult(str(reg.get("id", "dandakaranya")))
	if not is_boss_flag:
		ea.max_hp *= ea.region_difficulty_mult
		ea.hp = ea.max_hp
		ea.attack_dmg *= ea.region_difficulty_mult
	ea.hit_player.connect(func(dmg: float):
		if player != null and is_instance_valid(player):
			player.take_damage(dmg)
	)
	ea.fire_projectile.connect(func(origin: Vector3, vel: Vector3, dmg: float, col: Color):
		_spawn_projectile(origin, vel, dmg, col, false)
	)
	ea.defeated.connect(func(defeated_ea: EnemyActor):
		var gnode := get_node_or_null("/root/Game")
		var is_free := gnode != null and bool(gnode.get("free_exploration_mode"))
		var mm := get_node_or_null("/root/MissionManager")
		if mm != null and not is_free:
			mm.notify_enemy_defeated(defeated_ea.archetype, defeated_ea.is_boss)
		if gnode != null:
			if defeated_ea.is_boss:
				gnode.record_boss_kill()
				if defeated_ea == _ravana_boss and defeated_ea.archetype == "ravana" and not is_free:
					hud.toast("Ravana Defeated! Dharma Restored across Bharatavarsha!", 5.0)
				else:
					hud.toast("%s Defeated!" % defeated_ea.display_name, 3.6)
			else:
				gnode.record_enemy_kill()
		if _FR.can_player_attack(defeated_ea.faction):
			var drop_lp := WorldConfig.to_logical(defeated_ea.global_position)
			var drop_tier := 4 if defeated_ea.is_boss else (3 if defeated_ea.archetype in ["commander", "giant"] else 2)
			var drop_id := "asura_%s_%d" % [defeated_ea.archetype, seed_v]
			_spawn_enemy_loot_drop(drop_lp, drop_id, drop_tier)
	)
	enemies.append(ea)
	enemy_logical_homes.append(grounded)
	return ea


func _spawn_projectile(origin: Vector3, vel: Vector3, dmg: float, col: Color, from_player: bool, arrow_id: String = "ordinary", armor_pen: float = 0.0, burn_dps: float = 0.0, burn_s: float = 0.0) -> void:
	var bolt := Util.sphere(entities_root, origin, 0.22, col, 2.6)
	projectiles.append({
		"node": bolt, "vel": vel, "dmg": dmg, "life": 2.4, "from_player": from_player,
		"arrow_id": arrow_id, "armor_pen": armor_pen, "burn_dps": burn_dps, "burn_s": burn_s,
	})


func _on_player_attacked() -> void:
	if player == null:
		return
	var p_pos := player.global_position
	var fwd := Vector3(sin(player.body.rotation.y), 0.0, cos(player.body.rotation.y)).normalized() if player.body != null else Vector3(0, 0, -1)
	if player.aiming:
		var shot: Dictionary = player.consume_active_arrow()
		if not bool(shot.get("ok", false)):
			if hud != null:
				hud.toast("Out of %s arrows! Press [R] to reload or [1-4] to switch." % player.get_active_arrow().capitalize(), 2.4)
			return
		var col: Color = shot.get("color", player.get_astra_color())
		var dmg := player.get_attack_damage(float(shot.get("damage", 26.0)))
		var spd := float(shot.get("speed", 34.0))
		_spawn_projectile(
			p_pos + Vector3(0, 1.45, 0),
			-Basis(Vector3.UP, player.yaw).z * spd,
			dmg, col, true,
			str(shot.get("arrow_id", "ordinary")),
			float(shot.get("armor_pen", 0.0)),
			float(shot.get("burn_dps", 0.0)),
			float(shot.get("burn_s", 0.0))
		)
		return
	var hit_hostile := false
	for ea in enemies:
		if is_instance_valid(ea) and ea.ai_state != EnemyActor.State.DEFEATED and _FR.can_damage("rama", ea.faction):
			var d := ea.global_position.distance_to(p_pos)
			if d <= 4.2:
				ea.apply_damage(player.get_attack_damage(22.0), fwd, 0.0, 0.0, 0.0, "melee")
				hit_hostile = true
	if not hit_hostile:
		for fentry in friendly_npcs:
			var fnode := fentry.get("node") as Node3D
			var f_id := str(fentry.get("faction", "friendly_npc"))
			if is_instance_valid(fnode) and _FR.is_protected_friendly(f_id) and fnode.global_position.distance_to(p_pos) <= 4.0:
				if _faction_warn_cd <= 0.0 and hud != null:
					_faction_warn_cd = 2.0
					hud.toast("Maryada Dharma: Peaceful villagers & allies cannot be attacked.", 2.6)
				break


func _on_player_special(origin: Vector3, dir: Vector3, power: float, col: Color) -> void:
	_spawn_projectile(origin, dir * 28.0, power, col, true)


func _rebase_world_to_logical(target_lp: Vector3) -> void:
	var old_offset := WorldConfig.origin_offset
	WorldConfig.reset_origin(target_lp)
	var delta_origin := WorldConfig.origin_offset - old_offset
	if delta_origin.length_squared() > 0.01:
		if house_interiors != null:
			house_interiors.shift_all(delta_origin)
		for c in entities_root.get_children():
			if c != player and c is Node3D:
				var n3 := c as Node3D
				n3.position -= delta_origin
				n3.force_update_transform()
				if n3 is CollisionObject3D:
					PhysicsServer3D.body_set_state((n3 as CollisionObject3D).get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, n3.global_transform)
		for ea in enemies:
			if is_instance_valid(ea):
				ea._home_pos -= delta_origin
				ea._patrol_target -= delta_origin
	streamer.initialize_open_world(chunks_root)
	for ch in chunks_root.get_children():
		ch.queue_free()
	streamer.ensure_immediate_chunk_sync(target_lp)
	_has_prev_lp = false
	_prev_logical_pos = target_lp
	_last_safe_logical_pos = target_lp
	player.global_position = WorldConfig.to_engine(target_lp)
	player.force_update_transform()
	PhysicsServer3D.body_set_state(player.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, player.global_transform)


func _capture_checkpoint() -> void:
	if player == null or not is_instance_valid(player):
		return
	var lp := WorldConfig.to_logical(player.global_position)
	_last_checkpoint = {
		"logical_pos": [lp.x, lp.y, lp.z],
		"player_hp": maxf(player.hp, player.max_hp * 0.65),
		"survival_state": player.export_survival_state().duplicate(true),
		"companion_state": lakshmana_companion.export_state() if (lakshmana_companion != null and is_instance_valid(lakshmana_companion)) else {},
	}


func _on_player_died() -> void:
	_show_defeat_overlay()


func _restore_from_checkpoint() -> void:
	if _defeat_panel != null:
		_defeat_panel.visible = false
	var lp := WorldConfig.logical_player_pos
	var reg := WorldConfig.get_region_at_logical(lp)
	var respawn_lp := lp
	if _last_checkpoint.get("logical_pos") is Array and (_last_checkpoint["logical_pos"] as Array).size() >= 3:
		var arr: Array = _last_checkpoint["logical_pos"]
		respawn_lp = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		if _last_checkpoint.get("survival_state") is Dictionary:
			player.init_survival_state(_last_checkpoint["survival_state"])
		if lakshmana_companion != null and is_instance_valid(lakshmana_companion) and _last_checkpoint.get("companion_state") is Dictionary:
			lakshmana_companion.import_state(_last_checkpoint["companion_state"])
		player.hp = float(_last_checkpoint.get("player_hp", player.max_hp))
	else:
		var gy := WorldConfig.terrain_height(lp.x, lp.z)
		respawn_lp = Vector3(lp.x, maxf(gy, 0.0) + 0.5, lp.z)
		player.hp = player.max_hp
	player._dead = false
	player.velocity = Vector3.ZERO
	_rebase_world_to_logical(respawn_lp)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if hud != null:
		hud.toast("Restored at last checkpoint (%s)." % str(reg.get("name", "Field Camp")), 3.5)


func _build_ending_overlays() -> void:
	if hud == null:
		return
	for spec in [
		["victory", "DHARMA RESTORED — VICTORY", "Ravana has fallen beneath the Divine Astra.\nMata Sita is freed, and peace returns to Bharatavarsha.", "Continue Exploring", true],
		["defeat", "RAMA HAS FALLEN", "Darkness gathers over the battlefield.\nRise again from your last saved camp — your satchel remains intact.", "Retry from Checkpoint", false],
	]:
		var is_vic := bool(spec[4])
		var p := PanelContainer.new()
		p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		p.custom_minimum_size = Vector2(540, 310)
		p.grow_horizontal = Control.GROW_DIRECTION_BOTH
		p.grow_vertical = Control.GROW_DIRECTION_BOTH
		p.visible = false
		UiTheme.style_panel(p, UiTheme.BG_NAVY, UiTheme.GOLD_BORDER, 20)
		hud.add_child(p)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 14)
		p.add_child(vb)

		var tl := Label.new()
		tl.text = str(spec[1])
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.add_theme_font_size_override("font_size", 26)
		tl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT if is_vic else Color(0.95, 0.34, 0.28))
		vb.add_child(tl)

		var body_l := Label.new()
		body_l.text = str(spec[2])
		body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body_l.add_theme_font_size_override("font_size", 15)
		body_l.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
		vb.add_child(body_l)

		var primary_b := Button.new()
		primary_b.text = str(spec[3])
		UiTheme.style_button(primary_b, true)
		if is_vic:
			primary_b.pressed.connect(func():
				p.visible = false
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			)
		else:
			primary_b.pressed.connect(_restore_from_checkpoint)
		vb.add_child(primary_b)

		var menu_b := Button.new()
		menu_b.text = "Return to Main Menu"
		UiTheme.style_button(menu_b)
		menu_b.pressed.connect(func():
			var gnode := get_node_or_null("/root/Game")
			if gnode != null:
				gnode.menu()
		)
		vb.add_child(menu_b)

		if is_vic:
			_victory_panel = p
		else:
			_defeat_panel = p


func _show_victory_overlay() -> void:
	if _victory_panel != null:
		_victory_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_defeat_overlay() -> void:
	if _defeat_panel != null:
		_defeat_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _nearest_thing():
	if player == null:
		return null
	if player.mounted_on != null:
		return {"logical_pos": WorldConfig.logical_player_pos, "text": "Dismount [E]", "fn": func(): player.mounted_on.dismount()}
	var best = null
	var bd := 4.0
	for m in mounts:
		if is_instance_valid(m) and m.rider == null:
			var ml := WorldConfig.to_logical(m.global_position)
			var dm := WorldConfig.logical_player_pos.distance_to(ml)
			if dm < 4.5 and dm < bd + 0.6:
				bd = dm
				var cap_m := m
				best = {"logical_pos": ml, "text": "Mount " + ("Royal Elephant" if m.is_heavy_mount() else "War Horse"), "fn": func(): cap_m.interact_with(player)}
	if lakshmana_companion != null and is_instance_valid(lakshmana_companion):
		var llp := WorldConfig.to_logical(lakshmana_companion.global_position)
		var dl := WorldConfig.logical_player_pos.distance_to(llp)
		if dl < bd:
			bd = dl
			var downed_flag := bool(lakshmana_companion.get("knocked_down"))
			best = {"logical_pos": llp, "text": "Help Lakshmana Up!" if downed_flag else "Speak with Lakshmana", "fn": func():
				if bool(lakshmana_companion.get("knocked_down")):
					lakshmana_companion.revive()
					if hud != null:
						hud.toast("Lakshmana rises back beside you.", 2.4)
				else:
					hud.open_chat("lakshmana", "Lakshmana")
			}
	for t in things:
		var d := WorldConfig.logical_player_pos.distance_to(t["logical_pos"])
		if d < bd:
			bd = d
			best = t
	for t in extra_things:
		var d := WorldConfig.logical_player_pos.distance_to(t["logical_pos"])
		if d < bd:
			bd = d
			best = t
	return best


func _physics_process(delta: float) -> void:
	if player == null or not is_inside_tree():
		return

	var active_body: CharacterBody3D = player.mounted_on if (player.mounted_on != null and is_instance_valid(player.mounted_on)) else player
	var lp := WorldConfig.to_logical(active_body.global_position)
	WorldConfig.logical_player_pos = lp

	# 1. Monitor per-frame continuity invariant (no silent jumps)
	if _has_prev_lp:
		var step_d := lp.distance_to(_prev_logical_pos)
		max_observed_step_delta = maxf(max_observed_step_delta, step_d)
		var max_allowed := (maxf(active_body.velocity.length(), 18.0) * maxf(delta, 0.016) * 1.5) + 2.5
		if step_d > max_allowed and step_d > 4.0:
			delta_violation_count += 1
			push_warning("OpenWorld Continuity Warning: step delta=%.2f m (allowed %.2f m)" % [step_d, max_allowed])
	_prev_logical_pos = lp
	_has_prev_lp = true

	# 2. Asynchronous chunk streaming + guaranteed collision ahead of movement
	streamer.update_streaming(lp, active_body.velocity, hud)
	var look_ahead := lp + Vector3(active_body.velocity.x, 0.0, active_body.velocity.z) * 0.25
	if not streamer.has_collision_at(look_ahead.x, look_ahead.z):
		active_body.velocity.x *= 0.2
		active_body.velocity.z *= 0.2
		streamer.ensure_chunk_ready_if_missing(look_ahead)

	# 3. Natural World Boundaries (pushback + message, NEVER reset or teleport)
	_boundary_toast_cd = maxf(0.0, _boundary_toast_cd - delta)
	var bres := WorldConfig.check_boundary_pushback(lp.x, lp.z)
	if bool(bres.get("blocked", false)):
		var pdir: Vector2 = bres["push_dir"]
		var pvec := Vector3(pdir.x, 0.0, pdir.y)
		var outward_spd := Vector3(active_body.velocity.x, 0.0, active_body.velocity.z).dot(-pvec)
		if outward_spd > 0.0:
			active_body.velocity += pvec * (outward_spd + 7.5)
		else:
			active_body.velocity += pvec * 5.0
		if _boundary_toast_cd <= 0.0 and hud != null:
			_boundary_toast_cd = 2.2
			hud.toast(str(bres.get("reason", "Journey ends here. Find another route.")), 2.8)

	# 4. Safe Ground Tracking & Non-Teleporting Fall Failsafe (restores on SAME XZ, logs & counts as test failure!)
	var gh := WorldConfig.terrain_height(lp.x, lp.z)
	if active_body.is_on_floor() and lp.y >= gh - 1.5:
		_last_safe_logical_pos = lp
	elif lp.y < gh - 8.5 or lp.y < -20.0:
		fall_restore_count += 1
		streamer.ensure_chunk_ready_if_missing(lp)
		var safe_y := _raycast_ground_y(active_body.global_position.x, active_body.global_position.z, maxf(gh, -0.4) + 0.6)
		active_body.global_position = WorldConfig.to_engine(Vector3(lp.x, safe_y, lp.z))
		active_body.velocity.y = 0.0
		if player.mounted_on == active_body:
			player.global_position = active_body.get_seat_global_position()
		print("OpenWorld: Safety ground restore #%d at same XZ (%.1f, %.1f, %.1f) [HP & Mission preserved]" % [fall_restore_count, lp.x, safe_y, lp.z])

	# 5. Floating-Origin Rebase (> 2,000 m from engine origin)
	var ep := player.global_position
	if absf(ep.x) > WorldConfig.FLOATING_ORIGIN_THRESHOLD or absf(ep.z) > WorldConfig.FLOATING_ORIGIN_THRESHOLD:
		_perform_floating_origin_shift(ep)

	if autowalk_active:
		_step_autowalk(delta, lp)


func _init_autowalk_test() -> void:
	autowalk_active = true
	_aw_quick = false
	_aw_timescale = 16.0
	var all_args := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for arg in all_args:
		var a := str(arg)
		if a == "--quick":
			_aw_quick = true
		elif a.begins_with("--timescale="):
			_aw_timescale = clampf(float(a.substr(12)), 1.0, 32.0)
	Engine.time_scale = _aw_timescale
	Engine.max_physics_steps_per_frame = maxi(8, ceili(_aw_timescale * 1.25))
	Engine.max_fps = 0
	_aw_idx = 0
	var start_gy := WorldConfig.terrain_height(0.0, -7168.0)
	_rebase_world_to_logical(Vector3(0.0, maxf(start_gy, 0.0) + 0.45, -7168.0))
	_aw_frame_count = 0
	_aw_peak_chunks = streamer.get_loaded_chunk_count()
	_aw_start_msec = Time.get_ticks_msec()
	_aw_last_frame_usec = Time.get_ticks_usec()
	_aw_frame_times_ms.clear()
	_aw_peak_chunk_ms = 0.0
	_aw_start_mem_mb = float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
	_aw_screenshots.clear()
	_aw_snapped_regions.clear()
	_aw_last_check_xz = Vector2(WorldConfig.logical_player_pos.x, WorldConfig.logical_player_pos.z)
	_aw_regions_seen = ["ayodhya"]
	if debug_panel != null:
		debug_panel.visible = true
	var full_wps := [
		["Ayodhya Courtyard", Vector2(0.0, -7168.0)],
		["Kosala South Gate", Vector2(12.0, -6800.0)],
		["Tamasa Village", Vector2(-28.0, -6250.0)],
		["Shringaverapura Crossing", Vector2(20.0, -5750.0)],
		["Chitrakoot Gate (Dandakaranya Entry)", Vector2(-50.0, -5100.0)],
		["Bharadwaja Hermitage", Vector2(-95.0, -4550.0)],
		["Sage Agastya Ashram", Vector2(-85.0, -3450.0)],
		["Godavari North Bridge Approach", Vector2(0.0, -2950.0)],
		["Godavari Stone Bridge", Vector2(0.0, -2890.0)],
		["Panchavati Hermitage", Vector2(18.0, -2800.0)],
		["Shabari Retreat", Vector2(95.0, -1100.0)],
		["Pampa Lotus Crossing", Vector2(-55.0, -350.0)],
		["Kishkindha Muster", Vector2(-120.0, 450.0)],
		["Mahendragiri Foothills", Vector2(85.0, 1150.0)],
		["Sugriva Coastal Camp", Vector2(-95.0, 2650.0)],
		["Dhanushkodi Bridgehead", Vector2(0.0, 3020.0)],
		["Ram Setu Causeway Midspan", Vector2(0.0, 3600.0)],
		["Lanka Northern Sea Gate", Vector2(14.0, 4220.0)],
		["Trikuta Citadel Avenue", Vector2(35.0, 5200.0)],
		["Ravana Golden Citadel", Vector2(18.0, 6100.0)],
		["Ashoka Vatika Sanctuary", Vector2(920.0, 6750.0)],
	]
	_aw_waypoints = full_wps.slice(0, 6) if _aw_quick else full_wps
	_aw_log_rows.clear()
	_aw_log_rows.append("| Waypoint | Logical Pos (m) | Region | Origin Shifts | Loaded Chunks | Delta Violations | Fall Restores |")
	_aw_log_rows.append("|---|---|---|---|---|---|---|")
	print("AUTOWALK TEST STARTED (%s, timescale=%.1fx): %d waypoints" % ["QUICK" if _aw_quick else "FULL", _aw_timescale, _aw_waypoints.size()])


func _step_autowalk(delta: float, lp: Vector3) -> void:
	_aw_frame_count += 1
	var now_usec := Time.get_ticks_usec()
	var frame_dt_ms := float(now_usec - _aw_last_frame_usec) / 1000.0
	_aw_last_frame_usec = now_usec
	if _aw_frame_count > 3 and frame_dt_ms > 0.01:
		_aw_frame_times_ms.append(frame_dt_ms)
		if streamer.did_commit_this_frame:
			_aw_peak_chunk_ms = maxf(_aw_peak_chunk_ms, frame_dt_ms)
	_aw_peak_chunks = maxi(_aw_peak_chunks, streamer.get_loaded_chunk_count())
	var reg_id := str(WorldConfig.get_region_at_logical(lp).get("id", ""))
	if reg_id != "" and not (reg_id in _aw_regions_seen):
		_aw_regions_seen.append(reg_id)
	if DisplayServer.get_name() != "headless" and reg_id != "" and not (reg_id in _aw_snapped_regions):
		_aw_snapped_regions.append(reg_id)
		var shot_dir := ProjectSettings.globalize_path("res://..") + "/test_results/screenshots"
		DirAccess.make_dir_recursive_absolute(shot_dir)
		var spath := "%s/aw_region_%s.png" % [shot_dir, reg_id]
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.save_png(spath)
			_aw_screenshots.append(spath)
	if _aw_frame_count > 120000:
		_finish_autowalk_test()
		return

	if _aw_idx >= _aw_waypoints.size():
		_finish_autowalk_test()
		return

	var wp_pair: Array = _aw_waypoints[_aw_idx]
	var wp_name: String = str(wp_pair[0])
	var target2: Vector2 = wp_pair[1]
	var cur2 := Vector2(lp.x, lp.z)
	var to_t := target2 - cur2

	if to_t.length() <= 14.0:
		var row := "| %s | (%.1f, %.1f, %.1f) | %s | %d | %d | %d | %d |" % [
			wp_name, lp.x, lp.y, lp.z, reg_id,
			WorldConfig.origin_shifts_count, streamer.get_loaded_chunk_count(),
			delta_violation_count, fall_restore_count
		]
		_aw_log_rows.append(row)
		print("AUTOWALK REACHED [%d/%d]: %s @ (%.1f, %.1f) region=%s shifts=%d chunks=%d" % [
			_aw_idx + 1, _aw_waypoints.size(), wp_name, lp.x, lp.z, reg_id, WorldConfig.origin_shifts_count, streamer.get_loaded_chunk_count()
		])
		_aw_idx += 1
		_aw_stuck_timer = 0.0
		if _aw_idx >= _aw_waypoints.size():
			_finish_autowalk_test()
			return
		target2 = (_aw_waypoints[_aw_idx] as Array)[1]
		to_t = target2 - cur2

	var dir2 := to_t.normalized()
	# Skirt physical pillar obstacles smoothly if horizontal movement stalls
	if _aw_frame_count % 30 == 0:
		var moved := cur2.distance_to(_aw_last_check_xz)
		_aw_last_check_xz = cur2
		if moved < 1.2:
			_aw_stuck_timer += 0.5
		else:
			_aw_stuck_timer = 0.0
	if _aw_stuck_timer > 0.4:
		var perp := Vector2(-dir2.y, dir2.x)
		var side_sign := 1.0 if (int(_aw_stuck_timer * 2.0) % 2 == 0) else -1.0
		dir2 = (-dir2 * 0.18 + perp * side_sign).normalized()

	player.external_move_world_dir = dir2
	player.external_sprint = player.stamina > 20.0
	var desired_yaw := atan2(-dir2.x, -dir2.y)
	player._target_yaw = desired_yaw
	player.yaw = lerp_angle(player.yaw, desired_yaw, 0.25)

	# Guard against enemy attacks draining HP during continuous traversal audit
	player.hp = player.max_hp


func _finish_autowalk_test() -> void:
	autowalk_active = false
	Engine.time_scale = 1.0
	Engine.max_physics_steps_per_frame = 8
	player.external_move_world_dir = Vector2.ZERO
	player.external_sprint = false
	var elapsed_s := float(Time.get_ticks_msec() - _aw_start_msec) / 1000.0
	var out_dir := ProjectSettings.globalize_path("res://..") + "/test_results"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var rpt_path := out_dir + "/autowalk_report.md"
	var min_regions := 2 if _aw_quick else 5
	var ok := (delta_violation_count == 0 and fall_restore_count == 0 and _aw_regions_seen.size() >= min_regions)
	var avg_ms := 0.0
	var one_pct_low_fps := 0.0
	var peak_ms := 0.0
	if not _aw_frame_times_ms.is_empty():
		var sorted_ms := _aw_frame_times_ms.duplicate()
		sorted_ms.sort()
		var sum_ms := 0.0
		for v in sorted_ms:
			sum_ms += float(v)
		avg_ms = sum_ms / float(sorted_ms.size())
		peak_ms = float(sorted_ms[sorted_ms.size() - 1])
		var p99_idx := clampi(int(floorf(float(sorted_ms.size()) * 0.99)), 0, sorted_ms.size() - 1)
		one_pct_low_fps = 1000.0 / maxf(0.01, float(sorted_ms[p99_idx]))
	var end_mem_mb := float(OS.get_static_memory_usage()) / (1024.0 * 1024.0)
	var mem_growth := end_mem_mb - _aw_start_mem_mb
	var start_wp: Array = _aw_waypoints[0] if not _aw_waypoints.is_empty() else ["Start", Vector2.ZERO]
	var end_wp: Array = _aw_waypoints[_aw_waypoints.size() - 1] if not _aw_waypoints.is_empty() else ["End", Vector2.ZERO]
	var shot_note := ", ".join(_aw_screenshots) if not _aw_screenshots.is_empty() else "Headless run: live viewport screenshots not available in headless mode (captured via rendered RTX 3050 run)."
	var body := (
		"# Ramayana: Dharma Yatra — Continuous Autowalk Verification Report\n\n" +
		"- **Status:** %s\n" % ("PASS" if ok else "FAIL") +
		"- **Mode:** %s (timescale=%.1fx, rendered=%s)\n" % ["QUICK" if _aw_quick else "FULL", _aw_timescale, str(DisplayServer.get_name() != "headless")] +
		"- **Route:** %s %s -> %s %s\n" % [str(start_wp[0]), str(start_wp[1]), str(end_wp[0]), str(end_wp[1])] +
		"- **Total Physics Frames Simulated:** %d\n" % _aw_frame_count +
		"- **Wall-Clock Run Time:** %.2f s\n" % elapsed_s +
		"- **Regions Traversed (%d):** %s\n" % [_aw_regions_seen.size(), ", ".join(_aw_regions_seen)] +
		"- **Floating-Origin Shifts Completed:** %d\n" % WorldConfig.origin_shifts_count +
		"- **Peak Loaded Chunks:** %d\n" % _aw_peak_chunks +
		"- **Avg Tick Frame Time / Implied Sim Rate:** %.2f ms (1%% low %.1f Hz)\n" % [avg_ms, one_pct_low_fps] +
		"- **Peak Frame Time / Peak Chunk-Transition Frame:** %.2f ms / %.2f ms\n" % [peak_ms, _aw_peak_chunk_ms] +
		"- **Chunk Commit Avg / Max Time:** %.2f ms / %.2f ms (%d commits)\n" % [streamer.get_avg_chunk_load_ms(), streamer.max_commit_ms, streamer.commits_count] +
		"- **Static Memory Start / End / Growth:** %.1f MB -> %.1f MB (%+.1f MB)\n" % [_aw_start_mem_mb, end_mem_mb, mem_growth] +
		"- **Streaming Collision Misses:** %d\n" % streamer.streaming_miss_count +
		"- **Max Single-Frame Step Delta:** %.3f m\n" % max_observed_step_delta +
		"- **Delta Continuity Violations (> max_speed * dt * 1.5):** %d\n" % delta_violation_count +
		"- **Fall Safety Restores Needed (Counts as FAIL if > 0):** %d\n" % fall_restore_count +
		"- **Screenshots:** %s\n\n" % shot_note +
		"## Waypoint Telemetry\n\n" + "\n".join(_aw_log_rows) + "\n"
	)
	var f := FileAccess.open(rpt_path, FileAccess.WRITE)
	if f != null:
		f.store_string(body)
		f.close()
	print("AUTOWALK REPORT WRITTEN: ", rpt_path)
	print("AUTOWALK RESULT: %s (frames=%d, shifts=%d, max_step=%.3fm, violations=%d, falls=%d)" % [
		"OK" if ok else "FAILED", _aw_frame_count, WorldConfig.origin_shifts_count, max_observed_step_delta, delta_violation_count, fall_restore_count
	])
	get_tree().quit(0 if ok else 1)


func _raycast_ground_y(ex: float, ez: float, fallback_y: float) -> float:
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3(ex, 160.0, ez), Vector3(ex, -40.0, ez), 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			return float((hit["position"] as Vector3).y) + 0.55
	return fallback_y


func _perform_floating_origin_shift(ep: Vector3) -> void:
	var shift := Vector3(
		roundf(ep.x / WorldConfig.CHUNK_SIZE) * WorldConfig.CHUNK_SIZE,
		0.0,
		roundf(ep.z / WorldConfig.CHUNK_SIZE) * WorldConfig.CHUNK_SIZE
	)
	if shift.length_squared() < 1.0:
		return
	for c in entities_root.get_children():
		if c is Node3D:
			var n3 := c as Node3D
			n3.position -= shift
			n3.force_update_transform()
			if n3 is CollisionObject3D:
				PhysicsServer3D.body_set_state((n3 as CollisionObject3D).get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, n3.global_transform)
	for ea in enemies:
		if is_instance_valid(ea):
			ea._home_pos -= shift
			ea._patrol_target -= shift
	streamer.shift_active_chunks(shift)
	WorldConfig.shift_origin(shift)
	if house_interiors != null:
		house_interiors.shift_all(shift)
	_prev_logical_pos = WorldConfig.to_logical((player.mounted_on if player.mounted_on != null else player).global_position)


func _process(delta: float) -> void:
	if player == null:
		return

	var gfx := get_node_or_null("/root/Graphics")
	if hud != null and gfx != null:
		hud.visible = gfx.hud_visible or hud.chatting or (pause_panel != null and pause_panel.visible) or (demo_panel != null and demo_panel.visible)
	_faction_warn_cd = maxf(0.0, _faction_warn_cd - delta)
	_ravana_p3_hint_cd = maxf(0.0, _ravana_p3_hint_cd - delta)
	_loot_scan_cd -= delta
	if _loot_scan_cd <= 0.0:
		_loot_scan_cd = 0.2
		_refresh_nearby_loot()
	var bag_open := (bag_modal != null and bag_modal.visible)
	var ending_open := (_victory_panel != null and _victory_panel.visible) or (_defeat_panel != null and _defeat_panel.visible)
	player.locked = hud.chatting or bag_open or ending_open or (pause_panel != null and pause_panel.visible) or (demo_panel != null and demo_panel.visible) or (hud.has_method("is_world_map_open") and hud.is_world_map_open()) or (hud.has_method("is_journal_open") and hud.is_journal_open())

	var lp := WorldConfig.logical_player_pos
	_apply_region_atmosphere(_current_region_id, clampf(delta * 1.4, 0.0, 1.0))

	# Update HUD, GuidanceSystem & Maps with 1:1 Logical World Coordinates!
	var t = _nearest_thing()
	var prompt := ("\n[E] " + str(t["text"])) if (t != null and not hud.chatting) else ""
	var reg := WorldConfig.get_region_at_logical(lp)
	var vel_xz := Vector2(player.velocity.x, player.velocity.z)
	if player.mounted_on != null:
		vel_xz = Vector2(player.mounted_on.velocity.x, player.mounted_on.velocity.z)
	var gs := get_node_or_null("/root/GuidanceSystem")
	var gsnap: Dictionary = gs.update_tick(delta, lp, player.yaw, vel_xz) if gs != null else {}
	if not gsnap.is_empty():
		hud.apply_guidance_snapshot(gsnap)
		_update_waypoint_beacon(gsnap, lp)
	else:
		hud.set_objective(_build_objective_text())
	_update_context_hint(t, lp)
	hud.set_health(player.hp, player.max_hp, player.stamina, player.max_stamina)
	var active_bow_id := player.get_active_bow()
	var active_arr_id := player.get_active_arrow()
	var bow_spec := _SCDB.get_bow_spec(active_bow_id)
	var arr_spec := _SCDB.get_arrow_spec(active_arr_id)
	hud.set_survival_combat_status({
		"hunger": player.hunger,
		"max_hunger": player.max_hunger,
		"heal_count": player.get_consumable_count("heal"),
		"food_count": player.get_consumable_count("food"),
		"healing_active": player.healing_active,
		"healing_elapsed": player.healing_elapsed,
		"healing_duration": player.healing_duration,
		"bow_name": str(bow_spec.get("name", active_bow_id)),
		"arrow_id": active_arr_id,
		"arrow_short": str(arr_spec.get("short", active_arr_id.to_upper())),
		"loaded": player.get_loaded_arrows(active_arr_id),
		"reserve": player.get_reserve_arrows(active_arr_id),
	})
	var h_warn := " • HUNGRY!" if player.hunger <= 25.0 else ""
	hud.info.text = "%s%s\nHP %.0f/%.0f  |  Hunger %.0f%%  |  (%.0f, %.0f) m%s" % [
		str(reg.get("name", "Vanvas Forest")), h_warn, player.hp, player.max_hp, player.hunger, lp.x, lp.z, prompt
	]

	var map_things: Array = []
	for th in things:
		var ep := WorldConfig.to_engine(th["logical_pos"])
		map_things.append({"pos": ep, "text": th["text"]})
	var map_extras: Array = []
	for eth in extra_things:
		var ep := WorldConfig.to_engine(eth["logical_pos"])
		map_extras.append({"pos": ep, "text": eth["text"]})
	# Pass engine_pos? Note hud.update_navigation converts via scene_to_world_xz("OpenWorld", pos) == XZ,
	# so pass WorldConfig.logical_player_pos directly!
	var nav_things: Array = []
	for th in things:
		nav_things.append({"pos": th["logical_pos"], "text": th["text"]})
	var nav_extras: Array = []
	for eth in extra_things:
		nav_extras.append({"pos": eth["logical_pos"], "text": eth["text"]})
	for ea in enemies:
		if is_instance_valid(ea) and ea.ai_state != EnemyActor.State.DEFEATED:
			var elp := WorldConfig.to_logical(ea.global_position)
			if absf(elp.x - lp.x) < 420.0 and absf(elp.z - lp.z) < 420.0:
				nav_extras.append({"pos": elp, "text": ea.display_name, "threat": true})
	for m in mounts:
		if is_instance_valid(m) and m != player.mounted_on:
			var mlp := WorldConfig.to_logical(m.global_position)
			if absf(mlp.x - lp.x) < 600.0 and absf(mlp.z - lp.z) < 600.0:
				nav_extras.append({"pos": mlp, "text": m.kind_name().capitalize(), "mount": true})
	_step_map_events(delta, lp)
	if _map_events != null:
		for evm in _map_events.get_map_markers():
			var mp2: Vector2 = evm["pos"]
			nav_extras.append({
				"pos": Vector3(mp2.x, WorldConfig.terrain_height(mp2.x, mp2.y), mp2.y),
				"text": str(evm.get("label", "")),
				"kind": str(evm.get("kind", "")),
				"radius_m": float(evm.get("radius_m", 42.0)),
				"warning": bool(evm.get("warning", false)),
			})
	if (not autowalk_active) or (_aw_frame_count % 30 == 0):
		hud.update_navigation("OpenWorld", lp, player.yaw, nav_things, nav_extras)

	# Landmark auto-discovery, Mission travel step triggers & autosave timer
	_discovery_cd -= delta
	if _discovery_cd <= 0.0:
		_discovery_cd = 0.7
		var mm := get_node_or_null("/root/MissionManager")
		if mm != null:
			mm.notify_position(lp)
		var p2 := Vector2(lp.x, lp.z)
		for lm in WorldConfig.LANDMARKS:
			if p2.distance_to(lm["world_pos"]) <= 52.0:
				CampaignManager.discover_landmark(str(lm["id"]), hud)

	# Update Lakshmana AI companion, streamed house interiors & periodic safe checkpoint
	_house_tick -= delta
	if house_interiors != null and _house_tick <= 0.0:
		_house_tick = 0.25
		house_interiors.update(lp, self)
	if lakshmana_companion != null and is_instance_valid(lakshmana_companion):
		lakshmana_companion.update_companion(delta, player, enemies, WorldConfig)
		var lclp := WorldConfig.to_logical(lakshmana_companion.global_position)
		var lgy := WorldConfig.terrain_height(lclp.x, lclp.z)
		lakshmana_companion.global_position.y = lerpf(lakshmana_companion.global_position.y, maxf(lgy, 0.0), minf(12.0 * delta, 1.0))

	_checkpoint_cd -= delta
	if _checkpoint_cd <= 0.0:
		_checkpoint_cd = 60.0
		var in_danger := false
		for ea_chk in enemies:
			if is_instance_valid(ea_chk) and ea_chk.ai_state != EnemyActor.State.DEFEATED and ea_chk.global_position.distance_to(player.global_position) < 26.0:
				in_danger = true
				break
		if not in_danger and not player._dead:
			_capture_checkpoint()

	# Update nearby Enemies (<= 95 m) + Boss bar for Ravana
	for ea in enemies:
		if not is_instance_valid(ea) or ea.ai_state == EnemyActor.State.DEFEATED:
			continue
		var el := WorldConfig.to_logical(ea.global_position)
		if el.distance_to(lp) <= 95.0:
			ea.update_ai(delta, player.global_position)
			var egy := WorldConfig.terrain_height(el.x, el.z)
			ea.global_position.y = lerpf(ea.global_position.y, egy, minf(12.0 * delta, 1.0))

	if is_instance_valid(_ravana_boss) and _ravana_boss.ai_state != EnemyActor.State.DEFEATED:
		var rdist := _ravana_boss.global_position.distance_to(player.global_position)
		if rdist < 135.0 and not _boss_warn_shown:
			_boss_warn_shown = true
			_capture_checkpoint()
			if hud != null:
				hud.toast("Approaching Ravana's Citadel! Prepare Armour [I], Herbs [H], & Divine Arrows [4]. (Checkpoint Saved)", 5.0)
		if rdist < 58.0:
			var ph_txt := "III" if _ravana_boss.phase >= 3 else ("II" if _ravana_boss.phase == 2 else "I")
			hud.set_boss_health(_ravana_boss.hp, _ravana_boss.max_hp, "Ravana — King of Lanka (Phase %s)" % ph_txt)
		else:
			hud.set_boss_health(0.0, 0.0)
	else:
		hud.set_boss_health(0.0, 0.0)

	# Projectiles update
	var rem_proj: Array = []
	for pr in projectiles:
		var node_raw = pr.get("node", null)
		if not is_instance_valid(node_raw):
			continue
		var node := node_raw as Node3D
		pr["life"] = float(pr["life"]) - delta
		if float(pr["life"]) <= 0.0:
			node.queue_free()
			continue
		node.global_position += (pr["vel"] as Vector3) * delta
		var hit := false
		if bool(pr["from_player"]):
			for ea in enemies:
				if is_instance_valid(ea) and ea.ai_state != EnemyActor.State.DEFEATED and _FR.can_damage("rama", ea.faction):
					if node.global_position.distance_to(ea.global_position + Vector3(0, 1.2, 0)) < 1.65:
						ea.apply_damage(
							float(pr["dmg"]),
							(pr["vel"] as Vector3).normalized(),
							float(pr.get("armor_pen", 0.0)),
							float(pr.get("burn_dps", 0.0)),
							float(pr.get("burn_s", 0.0)),
							str(pr.get("arrow_id", "ordinary"))
						)
						hit = true
						break
			if not hit:
				for fentry in friendly_npcs:
					var fnode_raw = fentry.get("node", null)
					if is_instance_valid(fnode_raw) and _FR.is_protected_friendly(str(fentry.get("faction", "friendly_npc"))):
						var fnode := fnode_raw as Node3D
						if node.global_position.distance_to(fnode.global_position + Vector3(0, 1.1, 0)) < 1.45:
							hit = true # Dispel harmlessly against peaceful NPC/villager
							if _faction_warn_cd <= 0.0 and hud != null:
								_faction_warn_cd = 2.0
								hud.toast("Maryada Dharma: Peaceful villagers & allies cannot be attacked.", 2.6)
							break
		else:
			if node.global_position.distance_to(player.global_position + Vector3(0, 1.0, 0)) < 1.25:
				player.take_damage(float(pr["dmg"]))
				hit = true
			elif lakshmana_companion != null and is_instance_valid(lakshmana_companion) and not bool(lakshmana_companion.get("knocked_down")):
				if node.global_position.distance_to(lakshmana_companion.global_position + Vector3(0, 1.0, 0)) < 1.25:
					lakshmana_companion.apply_damage(float(pr["dmg"]))
					hit = true
		if hit:
			node.queue_free()
		else:
			rem_proj.append(pr)
	projectiles = rem_proj

	_update_debug_overlay(lp, reg)

	_autosave_cd -= delta
	if _autosave_cd <= 0.0:
		_autosave_cd = 60.0
		save_current_progress(false)


func save_current_progress(show_toast: bool = true) -> bool:
	if player == null:
		return false
	var lp := WorldConfig.to_logical(player.global_position)
	var reg := WorldConfig.get_region_at_logical(lp)
	var wm_arr: Array = []
	for m in mounts:
		if is_instance_valid(m):
			var mlp := WorldConfig.to_logical(m.global_position)
			wm_arr.append({"kind": m.kind_name(), "logical_pos": [mlp.x, mlp.y, mlp.z], "yaw": m.rotation.y})
	var gm := get_node_or_null("/root/Game")
	var mm := get_node_or_null("/root/MissionManager")
	var ok := SaveManager.save_game({
		"map_name": "OpenWorld",
		"region_id": str(reg.get("id", "ayodhya")),
		"selected_character": str(gm.selected_character) if gm != null else "rama",
		"dharma": Game.dharma,
		"player_hp": player.hp,
		"logical_pos": [lp.x, lp.y, lp.z],
		"player_yaw": player.yaw,
		"mounted_kind": player.mounted_on.kind_name() if player.mounted_on != null else "",
		"world_mounts": wm_arr,
		"discovered_landmarks": gm.profile.get("discovered_landmarks", []) if (gm != null and gm.get("profile") is Dictionary) else [],
		"explored_regions": gm.profile.get("explored_regions", []) if (gm != null and gm.get("profile") is Dictionary) else [],
		"discovered_cells": gm.profile.get("discovered_cells", []) if (gm != null and gm.get("profile") is Dictionary) else [],
		"world_seed": _world_seed,
		"looted_containers": _looted_containers.duplicate(),
		"mission_state": mm.export_state() if mm != null else {},
		"survival_state": player.export_survival_state(),
		"companion_state": lakshmana_companion.export_state() if (lakshmana_companion != null and is_instance_valid(lakshmana_companion)) else {},
		"checkpoint_state": _last_checkpoint.duplicate(true),
	})
	if ok and show_toast and hud != null:
		hud.toast("Progress Saved (%s)." % str(reg.get("name", "Bharatavarsha")), 2.6)
	return ok


func _apply_save_data(d: Dictionary) -> void:
	Game.dharma = int(d.get("dharma", Game.dharma))
	var mm := get_node_or_null("/root/MissionManager")
	if mm != null and d.get("mission_state") is Dictionary and not (d["mission_state"] as Dictionary).is_empty():
		mm.import_state(d["mission_state"])
	if d.get("discovered_cells") is Array and Game.get("profile") is Dictionary:
		Game.profile["discovered_cells"] = (d["discovered_cells"] as Array).duplicate()
	if player != null:
		player.init_survival_state(d.get("survival_state", {}))
	if lakshmana_companion != null and is_instance_valid(lakshmana_companion) and d.get("companion_state") is Dictionary:
		lakshmana_companion.import_state(d["companion_state"])
	if d.get("checkpoint_state") is Dictionary and not (d["checkpoint_state"] as Dictionary).is_empty():
		_last_checkpoint = (d["checkpoint_state"] as Dictionary).duplicate(true)
	if d.has("player_hp") and player != null:
		player.hp = clampf(float(d["player_hp"]), 15.0, player.max_hp)
	if d.has("player_yaw") and player != null:
		player.yaw = float(d["player_yaw"])
		player._target_yaw = player.yaw
	var mk := str(d.get("mounted_kind", ""))
	if mk != "" and player != null:
		var best_m: MountActor = null
		var bd := 8.0
		for m in mounts:
			if is_instance_valid(m) and m.kind_name() == mk:
				var dist_m := m.global_position.distance_to(player.global_position)
				if dist_m < bd:
					bd = dist_m
					best_m = m
		if best_m == null:
			var kind_e := MountActor.Kind.ELEPHANT if mk == "elephant" else MountActor.Kind.HORSE
			best_m = _spawn_persistent_mount(WorldConfig.logical_player_pos + Vector3(1.5, 0, 0), kind_e, player.yaw)
		best_m.mount(player)


func _build_waypoint_beacon() -> void:
	# [PLACEHOLDER_waypoint_beacon] Tracked in docs/NEEDS_ASSETS.md
	_waypoint_beacon = Node3D.new()
	_waypoint_beacon.name = "WaypointBeacon"
	_waypoint_beacon.visible = false
	entities_root.add_child(_waypoint_beacon)
	var pillar := Util.cyl(_waypoint_beacon, Vector3(0, 14.0, 0), 0.32, 28.0, Color(1.0, 0.84, 0.28), false, 1.8)
	var mi := pillar.get_child(0) as MeshInstance3D
	if mi != null and mi.material_override is StandardMaterial3D:
		var m := mi.material_override as StandardMaterial3D
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = 0.24
	Util.sphere(_waypoint_beacon, Vector3(0, 3.2, 0), 0.65, Color(1.0, 0.88, 0.34), 2.8)
	_waypoint_label = Label3D.new()
	_waypoint_label.position = Vector3(0, 4.6, 0)
	_waypoint_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_waypoint_label.font_size = 52
	_waypoint_label.outline_size = 14
	_waypoint_label.modulate = Color(1.0, 0.90, 0.42)
	_waypoint_label.no_depth_test = true
	_waypoint_beacon.add_child(_waypoint_label)


func _update_waypoint_beacon(gsnap: Dictionary, player_lp: Vector3) -> void:
	if _waypoint_beacon == null:
		return
	var has_t: bool = bool(gsnap.get("has_target", false))
	var dist_m: float = float(gsnap.get("distance_m", 0.0))
	if not has_t or dist_m <= 10.0:
		_waypoint_beacon.visible = false
		return
	_waypoint_beacon.visible = true
	var t_lp: Vector3 = gsnap.get("target_pos", Vector3.ZERO)
	# Clamp display distance to 240m in player's direction if very far so the sky marker remains visible
	var dir_v := Vector3(t_lp.x - player_lp.x, 0.0, t_lp.z - player_lp.z)
	var show_lp := t_lp
	if dir_v.length() > 240.0:
		var flat := dir_v.normalized() * 240.0
		var sx := player_lp.x + flat.x
		var sz := player_lp.z + flat.z
		show_lp = Vector3(sx, WorldConfig.terrain_height(sx, sz), sz)
	_waypoint_beacon.global_position = WorldConfig.to_engine(show_lp)
	if _waypoint_label != null:
		_waypoint_label.text = "%s\n%s" % [str(gsnap.get("target_name", "Objective")), str(gsnap.get("distance_text", ""))]


func _update_context_hint(nearest_t, player_lp: Vector3) -> void:
	if hud == null:
		return
	if hud.chatting:
		hud.set_context_hint("dialogue")
	elif player.mounted_on != null:
		hud.set_context_hint("mounted_elephant" if player.mounted_on.is_heavy_mount() else "mounted_horse")
	elif nearest_t != null:
		hud.set_context_hint("interact", str(nearest_t.get("text", "Interact")))
	else:
		var in_combat := false
		for ea in enemies:
			if is_instance_valid(ea) and ea.ai_state in [EnemyActor.State.ALERT, EnemyActor.State.CHASE, EnemyActor.State.ATTACK]:
				if WorldConfig.to_logical(ea.global_position).distance_to(player_lp) < 28.0:
					in_combat = true
					break
		hud.set_context_hint("combat" if in_combat else "on_foot")


func _build_debug_overlay() -> void:
	debug_panel = PanelContainer.new()
	debug_panel.position = Vector2(16, 128)
	debug_panel.custom_minimum_size = Vector2(390, 0)
	debug_panel.visible = false
	UiTheme.style_panel(debug_panel, Color(0.04, 0.06, 0.09, 0.86), UiTheme.GOLD_BORDER, 10)
	hud.add_child(debug_panel)

	debug_label = Label.new()
	debug_label.add_theme_font_size_override("font_size", 12)
	debug_label.add_theme_color_override("font_color", Color(0.86, 0.96, 0.88))
	debug_panel.add_child(debug_label)


func _update_debug_overlay(lp: Vector3, reg: Dictionary) -> void:
	if debug_panel == null or not debug_panel.visible or debug_label == null:
		return
	var ep := player.global_position
	var fps := Engine.get_frames_per_second()
	var frame_ms := 1000.0 / maxf(1.0, float(fps))
	debug_label.text = (
		"F3 OPEN-WORLD TELEMETRY\n" +
		"Logical Pos: (%.1f, %.2f, %.1f) m\n" +
		"Engine Pos:  (%.1f, %.2f, %.1f) m\n" +
		"Origin Off:  (%.0f, 0, %.0f)  [Shifts: %d]\n" +
		"Region:      %s (%s)\n" +
		"Chunks:      %d loaded  |  %d pending\n" +
		"FPS / Frame: %d FPS (%.1f ms)  |  VRAM: %.0f MB\n" +
		"Safety:      Restores=%d | DeltaViolations=%d (Max=%.2fm)"
	) % [
		lp.x, lp.y, lp.z,
		ep.x, ep.y, ep.z,
		WorldConfig.origin_offset.x, WorldConfig.origin_offset.z, WorldConfig.origin_shifts_count,
		str(reg.get("name", "?")), str(reg.get("id", "?")),
		streamer.get_loaded_chunk_count(), streamer.get_pending_chunk_count(),
		fps, frame_ms, float(OS.get_static_memory_usage()) / (1024.0 * 1024.0),
		fall_restore_count, delta_violation_count, max_observed_step_delta,
	]


func _build_pause_menu() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_panel.custom_minimum_size = Vector2(390, 380)
	pause_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pause_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	pause_panel.visible = false
	UiTheme.style_panel(pause_panel, UiTheme.BG_CHARCOAL, UiTheme.GOLD_BORDER, 18)
	hud.add_child(pause_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pause_panel.add_child(vb)

	var lbl := Label.new()
	lbl.text = "PAUSED — DHARMA YATRA"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(lbl)

	var res := Button.new()
	res.text = "Resume Journey"
	UiTheme.style_button(res, true)
	res.pressed.connect(_toggle_pause)
	vb.add_child(res)

	var save_btn := Button.new()
	save_btn.text = "Save Journey Progress"
	UiTheme.style_button(save_btn)
	save_btn.pressed.connect(func():
		save_current_progress(true)
	)
	vb.add_child(save_btn)

	var j_btn := Button.new()
	j_btn.text = "Mission Journal [J]"
	UiTheme.style_button(j_btn)
	j_btn.pressed.connect(func():
		pause_panel.visible = false
		hud.toggle_journal(true)
	)
	vb.add_child(j_btn)

	var ctrl_btn := Button.new()
	ctrl_btn.text = "Controls & Mount Guide"
	UiTheme.style_button(ctrl_btn)
	ctrl_btn.pressed.connect(func():
		if controls_panel != null:
			pause_panel.visible = false
			controls_panel.visible = true
	)
	vb.add_child(ctrl_btn)

	var demo_btn := Button.new()
	demo_btn.text = "Demo Shortcuts [F5]"
	UiTheme.style_button(demo_btn)
	demo_btn.pressed.connect(func():
		pause_panel.visible = false
		get_tree().paused = false
		_toggle_demo_menu(true)
	)
	vb.add_child(demo_btn)

	var gfx := get_node_or_null("/root/Graphics")
	var gfx_btn := Button.new()
	gfx_btn.text = "Graphics: " + (gfx.preset_name() if gfx != null else "HIGH")
	UiTheme.style_button(gfx_btn)
	gfx_btn.pressed.connect(func():
		if gfx != null:
			gfx.cycle_preset()
			gfx_btn.text = "Graphics: " + gfx.preset_name()
	)
	vb.add_child(gfx_btn)

	var ev_btn := Button.new()
	ev_btn.text = "Map Events: " + ("ON" if (gfx != null and bool(gfx.get("map_events_enabled"))) else "OFF")
	UiTheme.style_button(ev_btn)
	ev_btn.pressed.connect(func():
		if gfx != null:
			gfx.map_events_enabled = not bool(gfx.map_events_enabled)
			gfx.save_settings()
			ev_btn.text = "Map Events: " + ("ON" if gfx.map_events_enabled else "OFF")
	)
	vb.add_child(ev_btn)

	var audio := get_node_or_null("/root/Audio")
	var aud_btn := Button.new()
	aud_btn.text = "Audio: " + ("MUTED" if (audio != null and audio.muted) else "ON")
	UiTheme.style_button(aud_btn)
	aud_btn.pressed.connect(func():
		if audio != null:
			audio.set_muted(not audio.muted)
			aud_btn.text = "Audio: " + ("MUTED" if audio.muted else "ON")
	)
	vb.add_child(aud_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Save & Return to Main Lobby"
	UiTheme.style_button(menu_btn)
	menu_btn.pressed.connect(func():
		save_current_progress(false)
		Game.menu()
	)
	vb.add_child(menu_btn)

	var exit_btn := Button.new()
	exit_btn.text = "Save & Exit Game"
	UiTheme.style_button(exit_btn)
	exit_btn.pressed.connect(func():
		save_current_progress(false)
		get_tree().paused = false
		get_tree().quit()
	)
	vb.add_child(exit_btn)


func _ensure_map_events() -> _MEM:
	if _map_events == null:
		_map_events = _MEM.new()
	return _map_events


func _step_map_events(delta: float, lp: Vector3) -> void:
	var mem: _MEM = _ensure_map_events()
	var gfx := get_node_or_null("/root/Graphics")
	var enabled: bool = _MEM.is_events_enabled(gfx)
	var fr_spec: Dictionary = mem.get_spec().get("fire_rain", {})
	var boss_dist_limit := float(fr_spec.get("boss_suppress_distance_m", 160.0))
	var near_boss := (hud != null and hud.boss_box != null and hud.boss_box.visible)
	if not near_boss:
		for ea in enemies:
			if is_instance_valid(ea) and ea.ai_state != EnemyActor.State.DEFEATED and ea.is_boss:
				if WorldConfig.to_logical(ea.global_position).distance_to(lp) <= boss_dist_limit:
					near_boss = true
					break
	var in_dialogue := hud != null and hud.chatting
	var suppressed := in_dialogue or near_boss or autowalk_active

	var res: Dictionary = mem.tick(delta, enabled, suppressed, Vector2(lp.x, lp.z))
	if bool(res.get("started_warning", false)) and hud != null:
		hud.toast("WARNING: Asura Fire-Rain incoming! Clear the marked crimson circle!", 3.8)
	if bool(res.get("started_burn", false)) and hud != null:
		hud.toast("Asura Fire-Rain erupting! Hostiles & hero inside take fire damage!", 3.4)
	if bool(res.get("ended_fire", false)):
		_clear_fire_rain_visual()

	# Sync Supply Drop collection & expiry cleanly
	if mem.drop_active and mem.drop_id in _looted_containers:
		mem.drop_active = false
		mem.drop_id = ""
		_clear_supply_drop_visual()
	var spawn_drop: Dictionary = res.get("spawn_drop", {})
	if not spawn_drop.is_empty():
		_materialize_supply_drop(spawn_drop)
	var exp_drop := str(res.get("expired_drop_id", ""))
	if exp_drop != "":
		_clear_supply_drop_visual()
		for i in range(extra_things.size() - 1, -1, -1):
			if str((extra_things[i] as Dictionary).get("container_id", "")) == exp_drop:
				extra_things.remove_at(i)

	# Visuals + NPC Flee + Equal Fire-Rain Damage to Hero & Hostiles
	if mem.fire_active:
		_update_fire_rain_visual(mem.fire_center, mem.fire_radius, mem.fire_warning)
		var flee_speed := float(fr_spec.get("flee_speed_mps", 5.2))
		var safe_r: float = float(mem.fire_radius) + 16.0
		for fn_entry in friendly_npcs:
			if not (fn_entry is Dictionary):
				continue
			var nnode: Variant = fn_entry.get("node")
			if nnode == null or not is_instance_valid(nnode):
				continue
			var nlp: Vector3 = fn_entry["logical_pos"]
			var v2 := Vector2(nlp.x - mem.fire_center.x, nlp.z - mem.fire_center.y)
			if v2.length() < safe_r:
				var dir2 := v2.normalized() if v2.length() > 0.1 else Vector2(1.0, 0.0)
				var next2 := Vector2(nlp.x, nlp.z) + dir2 * flee_speed * delta
				var ny := maxf(WorldConfig.terrain_height(next2.x, next2.y), 0.15)
				var new_lp := Vector3(next2.x, ny, next2.y)
				fn_entry["logical_pos"] = new_lp
				(nnode as Node3D).global_position = WorldConfig.to_engine(new_lp)
	else:
		_clear_fire_rain_visual()

	var dmg := float(res.get("fire_damage_tick", 0.0))
	if dmg > 0.0 and mem.fire_active and (not mem.fire_warning):
		if Vector2(lp.x, lp.z).distance_to(mem.fire_center) <= mem.fire_radius and player != null:
			player.take_damage(dmg, true)
		for ea in enemies:
			if is_instance_valid(ea) and ea.ai_state != EnemyActor.State.DEFEATED:
				var elp := WorldConfig.to_logical(ea.global_position)
				if Vector2(elp.x, elp.z).distance_to(mem.fire_center) <= mem.fire_radius:
					ea.apply_damage(dmg, Vector3.UP, 1.0, 0.0, 0.0, "fire")


func _materialize_supply_drop(drop_info: Dictionary) -> void:
	var dp2: Vector2 = drop_info["pos"]
	var did := str(drop_info["id"])
	var tier := int(drop_info.get("tier", 4))
	var lp := Vector3(dp2.x, 0.0, dp2.y)
	_spawn_chest(lp, did, "", 0, tier, str(drop_info.get("container_type", "drop_crate")))
	_clear_supply_drop_visual()
	if entities_root != null:
		# [PLACEHOLDER_divine_supply_drop] Tracked in docs/NEEDS_ASSETS.md
		_supply_drop_visual = Node3D.new()
		_supply_drop_visual.name = "PLACEHOLDER_divine_supply_drop"
		var gy := WorldConfig.terrain_height(dp2.x, dp2.y)
		_supply_drop_visual.position = WorldConfig.to_engine(Vector3(dp2.x, gy, dp2.y))
		entities_root.add_child(_supply_drop_visual)
		var beam := Util.cyl(_supply_drop_visual, Vector3(0.0, 12.0, 0.0), 0.36, 24.0, Color(0.18, 0.72, 0.68), false, 2.2)
		var bm := beam.get_child(0) as MeshInstance3D
		if bm != null and bm.material_override is StandardMaterial3D:
			var sm := bm.material_override as StandardMaterial3D
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color.a = 0.28
	if hud != null:
		hud.toast("Divine Supply Drop landed nearby! Marked on Map & Minimap.", 4.2)


func _clear_supply_drop_visual() -> void:
	if _supply_drop_visual != null and is_instance_valid(_supply_drop_visual):
		_supply_drop_visual.queue_free()
	_supply_drop_visual = null


func _update_fire_rain_visual(center_w: Vector2, rad: float, warning: bool) -> void:
	if entities_root == null:
		return
	if _fire_rain_visual == null or not is_instance_valid(_fire_rain_visual):
		# [PLACEHOLDER_fire_rain_zone] Tracked in docs/NEEDS_ASSETS.md
		_fire_rain_visual = Node3D.new()
		_fire_rain_visual.name = "PLACEHOLDER_fire_rain_zone"
		entities_root.add_child(_fire_rain_visual)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = maxf(2.0, rad - 1.1)
		tm.outer_radius = rad
		ring.mesh = tm
		ring.position.y = 0.45
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.88, 0.18, 0.12, 0.75)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.28, 0.14)
		mat.emission_energy_multiplier = 2.0
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.material_override = mat
		_fire_rain_visual.add_child(ring)
	var gy := WorldConfig.terrain_height(center_w.x, center_w.y)
	_fire_rain_visual.position = WorldConfig.to_engine(Vector3(center_w.x, gy, center_w.y))
	var rmesh := _fire_rain_visual.get_child(0) as MeshInstance3D
	if rmesh != null and rmesh.material_override is StandardMaterial3D:
		var m := rmesh.material_override as StandardMaterial3D
		m.emission = Color(1.0, 0.62, 0.16) if warning else Color(1.0, 0.22, 0.12)
		m.emission_energy_multiplier = 1.4 if warning else 2.8


func _clear_fire_rain_visual() -> void:
	if _fire_rain_visual != null and is_instance_valid(_fire_rain_visual):
		_fire_rain_visual.queue_free()
	_fire_rain_visual = null


func _build_controls_modal() -> void:
	controls_panel = PanelContainer.new()
	controls_panel.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	controls_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	controls_panel.custom_minimum_size = Vector2(640, 520)
	controls_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	controls_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	controls_panel.visible = false
	UiTheme.style_panel(controls_panel, UiTheme.BG_NAVY, UiTheme.GOLD_BORDER, 18)
	hud.add_child(controls_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	controls_panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "CONTROLS & MOUNT GUIDE"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)

	var body := RichTextLabel.new()
	body.fit_content = true
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_font_size_override("normal_font_size", 14)
	var cref: Dictionary = preload("res://scripts/systems/input_config.gd").get_controls_reference()
	var lines := ""
	for sec in [["On Foot Exploration & Combat", "on_foot"], ["War Horse Controls", "horse"], ["Royal Elephant Controls", "elephant"], ["Navigation, Maps & UI", "ui"]]:
		lines += "[b]%s[/b]\n" % str(sec[0])
		for pair in cref.get(sec[1], []):
			lines += "  •  %s  —  %s\n" % [str(pair[0]), str(pair[1])]
		lines += "\n"
	body.bbcode_enabled = true
	body.text = lines
	sc.add_child(body)

	var back_btn := Button.new()
	back_btn.text = "Back to Pause Menu"
	UiTheme.style_button(back_btn, true)
	back_btn.pressed.connect(func():
		controls_panel.visible = false
		pause_panel.visible = true
	)
	vb.add_child(back_btn)


# [STAGE-A DEMO SHORTCUT FEATURE — Manual F5 Menu Only, Never Auto-Triggered]
func _build_demo_shortcut_menu() -> void:
	demo_panel = PanelContainer.new()
	demo_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	demo_panel.custom_minimum_size = Vector2(460, 470)
	demo_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	demo_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	demo_panel.visible = false
	UiTheme.style_panel(demo_panel, UiTheme.BG_NAVY, UiTheme.GOLD_BORDER, 18)
	hud.add_child(demo_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	demo_panel.add_child(vb)

	var hdr := Label.new()
	hdr.text = "DEMO SHORTCUTS [F5]"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(hdr)

	var sub := Label.new()
	sub.text = "Explicit developer/demo chapter jumps with synced mission, gear & full health.\nNever triggered automatically during normal play."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	vb.add_child(sub)

	for spec in [
		["forest", "1. Forest Start"],
		["mid_forest_geared", "2. Mid-Forest (Geared)"],
		["ram_setu", "3. Ram Setu Start"],
		["lanka", "4. Lanka Gates"],
		["ravana_arena", "5. Ravana Boss Arena"],
	]:
		var key_id: String = spec[0]
		var btn := Button.new()
		btn.text = spec[1]
		UiTheme.style_button(btn, key_id == "ravana_arena")
		btn.pressed.connect(func(): trigger_demo_shortcut(key_id))
		vb.add_child(btn)

	var cls := Button.new()
	cls.text = "Cancel [F5 / Esc]"
	UiTheme.style_button(cls)
	cls.pressed.connect(func(): _toggle_demo_menu(false))
	vb.add_child(cls)


func _toggle_demo_menu(force_state = null) -> void:
	if demo_panel == null:
		return
	var target: bool = (not demo_panel.visible) if force_state == null else bool(force_state)
	demo_panel.visible = target
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if target else Input.MOUSE_MODE_CAPTURED


func trigger_demo_shortcut(preset_key: String) -> bool:
	var mm := get_node_or_null("/root/MissionManager")
	if mm == null or player == null:
		return false
	if player.mounted_on != null and player.mounted_on.has_method("dismount"):
		player.mounted_on.dismount()
	var info_d: Dictionary = mm.setup_demo_state_for_region(preset_key)
	var lm_id := str(info_d.get("landmark_id", "ayodhya_palace"))
	var target_lp: Vector3 = WorldConfig.get_landmark_pos3d(lm_id)
	target_lp.y = maxf(WorldConfig.terrain_height(target_lp.x, target_lp.z), 0.0) + 0.5
	player.hp = player.max_hp
	player.stamina = player.max_stamina
	player.hunger = player.max_hunger
	player._dead = false
	player.velocity = Vector3.ZERO
	# Populate realistic gear, bows & arrows per blueprint F5 state
	var st_demo: Dictionary = _SCDB.create_default_state()
	if preset_key in ["mid_forest_geared", "ram_setu", "lanka", "ravana_arena"]:
		st_demo["arrows_reserve"]["fire"] = 12
		st_demo["arrows_reserve"]["piercing"] = 12
		st_demo["arrows_loaded"]["ordinary"] = 18
	if preset_key in ["lanka", "ravana_arena"]:
		st_demo["arrows_reserve"]["divine"] = 8
		st_demo["unlocked_bows"] = ["tapasvi_ash_bow", "kodanda_bow", "indrajit_celestial_bow"]
		st_demo["active_bow"] = "indrajit_celestial_bow" if preset_key == "ravana_arena" else "kodanda_bow"
	player.init_survival_state(st_demo)
	player.refresh_equipment_from_profile()
	if preset_key == "ravana_arena":
		target_lp.z = 6092.0
	_rebase_world_to_logical(target_lp)
	_capture_checkpoint()
	var reg := WorldConfig.get_region_at_logical(target_lp)
	_current_region_id = str(reg.get("id", "ayodhya"))
	demo_jumps_used.append(preset_key)
	print("[DEMO SHORTCUT F5] Loaded '%s' -> landmark=%s region=%s logical=(%.1f, %.1f, %.1f) mission=%s hp=%.0f" % [
		preset_key, lm_id, _current_region_id, target_lp.x, target_lp.y, target_lp.z, str(info_d.get("mission_id", "")), player.hp
	])
	if hud != null:
		hud.toast("Demo Shortcut [F5]: Started at %s" % preset_key.replace("_", " ").capitalize(), 3.2)
	_toggle_demo_menu(false)
	return true


func _build_mount_tutorial_popup() -> void:
	tutorial_panel = PanelContainer.new()
	tutorial_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	tutorial_panel.offset_left = -410
	tutorial_panel.offset_right = -18
	tutorial_panel.offset_top = -255
	tutorial_panel.offset_bottom = -64
	tutorial_panel.visible = false
	UiTheme.style_panel(tutorial_panel, Color(0.06, 0.08, 0.12, 0.94), UiTheme.GOLD_BORDER, 14)
	hud.add_child(tutorial_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	tutorial_panel.add_child(vb)

	_tut_title_lbl = Label.new()
	_tut_title_lbl.add_theme_font_size_override("font_size", 14)
	_tut_title_lbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	vb.add_child(_tut_title_lbl)

	_tut_body_lbl = Label.new()
	_tut_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tut_body_lbl.add_theme_font_size_override("font_size", 12)
	_tut_body_lbl.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	vb.add_child(_tut_body_lbl)

	var ok_btn := Button.new()
	ok_btn.text = "Dismiss [Esc / Click]"
	UiTheme.style_button(ok_btn, true)
	ok_btn.pressed.connect(func():
		tutorial_panel.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)
	vb.add_child(ok_btn)


func _toggle_pause() -> void:
	if pause_panel == null:
		Game.menu()
		return
	if controls_panel != null and controls_panel.visible:
		controls_panel.visible = false
		pause_panel.visible = true
		return
	var will_pause := not pause_panel.visible
	pause_panel.visible = will_pause
	get_tree().paused = will_pause
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if will_pause else Input.MOUSE_MODE_CAPTURED


func _build_bag_modal() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 14
	add_child(layer)
	bag_modal = _BM.new()
	layer.add_child(bag_modal)
	bag_modal.bind_player(player)
	bag_modal.bag_closed.connect(func():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)
	bag_modal.item_dropped.connect(func(kind: String, item_id: String, qty: int):
		var fwd := Vector3(sin(player.body.rotation.y), 0.0, cos(player.body.rotation.y)).normalized() if (player != null and player.body != null) else Vector3(0, 0, 1)
		_spawn_ground_drop(WorldConfig.logical_player_pos + fwd * 1.8, kind, item_id, qty)
		if hud != null:
			hud.toast("Dropped %s x%d onto ground." % [item_id.replace("_", " ").capitalize(), qty], 2.0)
	)
	bag_modal.equipment_changed.connect(func():
		if hud != null:
			hud.toast("Equipment updated.", 1.8)
	)
	nearby_loot_panel = _NLP.new()
	layer.add_child(nearby_loot_panel)
	nearby_loot_panel.pickup_requested.connect(func(entry: Dictionary):
		var fn = entry.get("fn")
		if fn is Callable:
			(fn as Callable).call()
		_refresh_nearby_loot()
		if bag_modal != null and bag_modal.visible and bag_modal.has_method("refresh"):
			bag_modal.refresh()
	)


func _refresh_nearby_loot() -> void:
	if nearby_loot_panel == null or player == null:
		return
	if (bag_modal != null and bag_modal.visible) or (pause_panel != null and pause_panel.visible):
		nearby_loot_panel.visible = false
		return
	var lp := WorldConfig.logical_player_pos
	var entries: Array[Dictionary] = []
	for th in extra_things:
		if not (th is Dictionary):
			continue
		var txt := str(th.get("text", ""))
		if not ("Loot" in txt or "Search" in txt or "Pick" in txt or "Supply" in txt or "Chest" in txt or "Crate" in txt or "Arrow" in txt or "Herb" in txt):
			continue
		var tlp: Vector3 = th.get("logical_pos", Vector3.INF)
		if tlp != Vector3.INF and tlp.distance_to(lp) <= 6.5:
			entries.append({
				"label": txt.replace("[E] ", "").replace("Pick up ", "").replace("Loot ", ""),
				"qty": int(th.get("qty", 1)),
				"cat": "Supply",
				"fn": th.get("fn"),
			})
	nearby_loot_panel.set_entries(entries)


func _trigger_arrow_reload() -> void:
	if player != null and player.reload_quiver():
		hud.toast("Quiver reloaded (%s: %d/%d)" % [player.get_active_arrow().capitalize(), player.get_loaded_arrows(), player.get_reserve_arrows()], 1.8)
	else:
		hud.toast("Quiver full or no reserve arrows.", 1.6)


func _toggle_bag_modal(force_open: Variant = null) -> void:
	if bag_modal == null:
		return
	var next := (not bag_modal.visible) if force_open == null else bool(force_open)
	bag_modal.visible = next
	if next:
		bag_modal.bind_player(player)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if hud == null or hud.chatting:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			if debug_panel != null:
				debug_panel.visible = not debug_panel.visible
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_F5 and (pause_panel == null or not pause_panel.visible):
			_toggle_demo_menu()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_ESCAPE:
			if bag_modal != null and bag_modal.visible:
				_toggle_bag_modal(false)
				get_viewport().set_input_as_handled()
				return
			if demo_panel != null and demo_panel.visible:
				_toggle_demo_menu(false)
				get_viewport().set_input_as_handled()
				return
			if hud.is_journal_open():
				hud.toggle_journal(false)
				get_viewport().set_input_as_handled()
				return
			if hud.is_world_map_open():
				hud.toggle_world_map(false)
				get_viewport().set_input_as_handled()
				return
			if tutorial_panel != null and tutorial_panel.visible:
				tutorial_panel.visible = false
				get_viewport().set_input_as_handled()
				return
			_toggle_pause()
			get_viewport().set_input_as_handled()
		elif (event.keycode == KEY_I or event.keycode == KEY_B) and (pause_panel == null or not pause_panel.visible):
			_toggle_bag_modal()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F and nearby_loot_panel != null and nearby_loot_panel.visible and (pause_panel == null or not pause_panel.visible) and (bag_modal == null or not bag_modal.visible):
			nearby_loot_panel.trigger_selected_pickup()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R and (pause_panel == null or not pause_panel.visible) and (bag_modal == null or not bag_modal.visible):
			_trigger_arrow_reload()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4] and (pause_panel == null or not pause_panel.visible):
			var idx_map := {KEY_1: "ordinary", KEY_2: "fire", KEY_3: "piercing", KEY_4: "divine"}
			var aid: String = idx_map[event.keycode]
			if player != null and player.set_active_arrow(aid):
				hud.toast("Arrow: %s (%d/%d)" % [aid.capitalize(), player.get_loaded_arrows(aid), player.get_reserve_arrows(aid)], 1.6)
			else:
				hud.toast("No %s arrows in quiver or reserve." % aid.capitalize(), 1.6)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_T and (pause_panel == null or not pause_panel.visible):
			if player != null:
				var next_a := player.switch_arrow_next()
				hud.toast("Arrow: %s (%d/%d)" % [next_a.capitalize(), player.get_loaded_arrows(), player.get_reserve_arrows()], 1.6)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_U and (pause_panel == null or not pause_panel.visible):
			if player != null:
				var next_b := player.switch_bow_next()
				hud.toast("Bow: %s" % str(_SCDB.get_bow_spec(next_b).get("name", next_b)), 1.6)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_H and (pause_panel == null or not pause_panel.visible):
			if player != null and player.start_timed_heal():
				hud.toast("Applying herbs... (stand still)", 2.0)
			elif hud != null:
				hud.toast("Cannot heal right now (full HP or no healing items).", 1.8)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_G and (pause_panel == null or not pause_panel.visible):
			if player != null and player.consume_food():
				hud.toast("Ate provisions! Hunger %.0f%%" % player.hunger, 1.8)
			elif hud != null:
				hud.toast("No food provisions in bag.", 1.6)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_J and (pause_panel == null or not pause_panel.visible):
			hud.toggle_journal()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_M and (pause_panel == null or not pause_panel.visible):
			hud.toggle_world_map()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_N and (pause_panel == null or not pause_panel.visible):
			hud.cycle_minimap_zoom()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_K and (pause_panel == null or not pause_panel.visible):
			hud.toggle_minimap_shape()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_TAB and (pause_panel == null or not pause_panel.visible):
			var gs := get_node_or_null("/root/GuidanceSystem")
			if gs != null:
				gs.toggle_tracker_expanded()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_E and (pause_panel == null or not pause_panel.visible) and not hud.is_world_map_open():
			var t = _nearest_thing()
			if t != null:
				t["fn"].call()
				get_viewport().set_input_as_handled()
