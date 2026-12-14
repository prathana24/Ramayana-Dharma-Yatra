extends Node

## Data-Driven Stepped Mission State Machine Autoload for Ramayana: Dharma Yatra.
## Supports sequential stepped objectives (TravelTo, TalkTo, Interact, Collect, Defeat, Explore),
## strict chronological prerequisites, out-of-order immunity (no auto-complete skips),
## idempotent reward claims, GuidanceSystem synchronization & Save v3 persistence.

signal mission_started(mission_id: String)
signal step_completed(mission_id: String, step_index: int)
signal mission_completed(mission_id: String, reward: Dictionary)
signal journal_updated

const _WC := preload("res://scripts/systems/world_config.gd")
const _WMD := preload("res://scripts/systems/world_map_data.gd")

const STEPPED_MISSIONS := [
	{
		"id": "m_vanvas_trail",
		"title": "MAIN MISSION: RESCUE SITA MAA",
		"category": "Main",
		"hero_id": "rama",
		"timeline": 1,
		"region_id": "dandakaranya",
		"prereq": [],
		"summary": "Ravana has abducted Sita Maa and taken her to Lanka. Journey through the forests, survive dangerous enemies, prepare your weapons and supplies, reach Lanka, defeat Ravana and rescue Sita Maa.",
		"reward_xp": 500,
		"reward_dharma": 400,
		"unlock_item": "ayodhya_royal_silk",
		"steps": [
			{"id": "rescue_sita_maa", "type": "Defeat", "target": "ravana", "landmark_id": "ravana_court", "required_count": 1, "text": "Rescue Sita Maa from Ravana in Lanka", "radius_m": 65.0},
		],
	},
	{
		"id": "m_ayodhya_blessing",
		"title": "Royal Farewell at Kosala",
		"category": "Main",
		"hero_id": "rama",
		"timeline": 1,
		"region_id": "ayodhya",
		"prereq": [],
		"summary": "Confer with Ayodhya's royal elders at the palace courtyard before stepping past the southern gate into Vanavas.",
		"reward_xp": 120,
		"reward_dharma": 100,
		"unlock_item": "ayodhya_royal_silk",
		"steps": [
			{"id": "talk_vasishtha", "type": "TalkTo", "target": "vasishtha", "landmark_id": "ayodhya_palace", "text": "Speak with Sage Vasishtha at Ayodhya Courtyard", "radius_m": 18.0},
			{"id": "talk_dasharatha", "type": "TalkTo", "target": "dasharatha", "landmark_id": "ayodhya_palace", "text": "Receive King Dasharatha's farewell counsel", "radius_m": 18.0},
			{"id": "visit_sarayu", "type": "TravelTo", "target": "sarayu_ghat", "landmark_id": "sarayu_ghat", "text": "Survey the Sarayu River Ghats north of the palace", "radius_m": 32.0},
			{"id": "leave_kosala_gate", "type": "TravelTo", "target": "kosala_south_gate", "landmark_id": "kosala_south_gate", "text": "March south through the Kosala Southern Gate", "radius_m": 34.0},
		],
	},
	{
		"id": "m_journey_to_panchavati",
		"title": "Journey to Panchavati",
		"category": "Main",
		"hero_id": "rama",
		"timeline": 2,
		"region_id": "dandakaranya",
		"prereq": ["m_ayodhya_blessing"],
		"summary": "Travel the 4.4 km pilgrimage road south from Kosala through Chitrakoot, hermitages, forest ambushes, and the Godavari bridge to establish Panchavati Ashram.",
		"reward_xp": 260,
		"reward_dharma": 220,
		"unlock_item": "dandaka_hunter_garb",
		"steps": [
			{"id": "reach_tamasa", "type": "TravelTo", "target": "tamasa_village", "landmark_id": "tamasa_village", "text": "Follow the southern road to Tamasa Pilgrim Village", "radius_m": 42.0},
			{"id": "meet_guha", "type": "TalkTo", "target": "guha", "landmark_id": "shringaverapura", "text": "Speak with Nishada Raja Guha at Shringaverapura Crossing", "radius_m": 24.0},
			{"id": "bharadwaja_rest", "type": "TravelTo", "target": "bharadwaja_ashram", "landmark_id": "bharadwaja_ashram", "text": "Enter Chitrakoot hills and reach Bharadwaja Hermitage", "radius_m": 45.0},
			{"id": "talk_agastya", "type": "TalkTo", "target": "agastya", "landmark_id": "agastya_sanctuary", "text": "Seek Sage Agastya's counsel on the forest trail", "radius_m": 24.0},
			{"id": "gather_herbs", "type": "Collect", "target": "vanavas_herb", "landmark_id": "panchavati_hermitage", "required_count": 3, "text": "Gather 3 Sacred Panchavati Herbs north of Godavari Bridge", "radius_m": 32.0},
			{"id": "defend_panchavati", "type": "Defeat", "target": "any", "landmark_id": "panchavati_hermitage", "required_count": 1, "text": "Defeat Rakshasa Marauders threatening the clearing", "radius_m": 55.0},
			{"id": "establish_panchavati", "type": "TravelTo", "target": "panchavati_hermitage", "landmark_id": "panchavati_hermitage", "text": "Cross Godavari Bridge & reach Panchavati Hermitage", "radius_m": 36.0},
		],
	},
	{
		"id": "m_sarayu_exploration",
		"title": "Survey of Sacred Kosala",
		"category": "Exploration",
		"hero_id": "all",
		"timeline": 1,
		"region_id": "ayodhya",
		"prereq": [],
		"summary": "Explore Ayodhya's stables, temples, and sacred ghats along the Sarayu riverbank.",
		"reward_xp": 110,
		"reward_dharma": 95,
		"unlock_item": "surya_kavacha",
		"steps": [
			{"id": "inspect_stables", "type": "TravelTo", "target": "royal_stables", "landmark_id": "royal_stables", "text": "Inspect the Ashva & Gaja Royal Stables", "radius_m": 34.0},
			{"id": "visit_gurukul", "type": "TravelTo", "target": "ayodhya_temple", "landmark_id": "ayodhya_temple", "text": "Visit Vasishtha Gurukul Temple east of the palace", "radius_m": 36.0},
			{"id": "seek_ferryman", "type": "Interact", "target": "sarayu_blessing", "landmark_id": "sarayu_ghat", "text": "Seek the Sarayu Ferryman's blessing on the ghats", "radius_m": 24.0},
			{"id": "read_south_edict", "type": "Interact", "target": "kosala_edict", "landmark_id": "kosala_south_gate", "text": "Read the Southern Gate stone edict", "radius_m": 26.0},
		],
	},
	{
		"id": "m_panchavati_patrol",
		"title": "Guardian of Panchavati",
		"category": "Main",
		"hero_id": "lakshmana",
		"timeline": 3,
		"region_id": "dandakaranya",
		"prereq": [],
		"summary": "Patrol Godavari's crossings, protect Mata Sita's hermitage, and trace Rakshasa scouts across Dandakaranya.",
		"reward_xp": 210,
		"reward_dharma": 180,
		"unlock_item": "lakshmana_vamsha_armour",
		"steps": [
			{"id": "cross_godavari", "type": "TravelTo", "target": "godavari_bridge", "landmark_id": "godavari_bridge", "text": "Patrol the Godavari Stone Bridge", "radius_m": 34.0},
			{"id": "speak_sita", "type": "TalkTo", "target": "sita", "landmark_id": "panchavati_hermitage", "text": "Check upon Mata Sita at Panchavati Hermitage", "radius_m": 24.0},
			{"id": "clear_scouts", "type": "Defeat", "target": "any", "landmark_id": "panchavati_hermitage", "required_count": 2, "text": "Repel 2 Rakshasa scouts prowling Panchavati", "radius_m": 60.0},
			{"id": "visit_jatayu_ridge", "type": "TravelTo", "target": "jatayu_cliff", "landmark_id": "jatayu_cliff", "text": "Climb to Jatayu's High Crags east of the clearing", "radius_m": 40.0},
		],
	},
	{
		"id": "m_jatayu_interception",
		"title": "The Last Flight of Courage",
		"category": "Main",
		"hero_id": "jatayu",
		"timeline": 4,
		"region_id": "dandakaranya",
		"prereq": [],
		"summary": "Rise from Jatayu's crags, patrol Dandakaranya's southern skies, and mark the Pushpaka Vimana's flight corridor.",
		"reward_xp": 220,
		"reward_dharma": 190,
		"unlock_item": "chudamani_signet",
		"steps": [
			{"id": "launch_crags", "type": "TravelTo", "target": "jatayu_cliff", "landmark_id": "jatayu_cliff", "text": "Survey the valley from Jatayu's High Crags", "radius_m": 38.0},
			{"id": "fly_panchavati", "type": "TravelTo", "target": "panchavati_hermitage", "landmark_id": "panchavati_hermitage", "text": "Glide westward toward Panchavati clearing", "radius_m": 45.0},
			{"id": "spot_abduction_path", "type": "TravelTo", "target": "shabari_ashram", "landmark_id": "shabari_ashram", "text": "Follow the southern trail toward Shabari's Forest Retreat", "radius_m": 50.0},
			{"id": "relay_token", "type": "TalkTo", "target": "shabari", "landmark_id": "shabari_ashram", "text": "Leave witness counsel at Shabari's sanctuary", "radius_m": 28.0},
		],
	},
	{
		"id": "m_hanuman_ashoka_vatika",
		"title": "Messenger to Ashoka Vatika",
		"category": "Main",
		"hero_id": "hanuman",
		"timeline": 5,
		"region_id": "lanka",
		"prereq": [],
		"summary": "Scout Palk Strait from Mahendragiri, cross to Trikuta's outer bastion, and reassure Mata Sita inside Ashoka Vatika.",
		"reward_xp": 280,
		"reward_dharma": 250,
		"unlock_item": "hanuman_gada",
		"steps": [
			{"id": "mahendragiri_lookout", "type": "TravelTo", "target": "mahendragiri_peak", "landmark_id": "mahendragiri_peak", "text": "Ascend Mahendragiri Launch Ridge overlooking the sea", "radius_m": 45.0},
			{"id": "cross_strait", "type": "TravelTo", "target": "ram_setu_center", "landmark_id": "ram_setu_center", "text": "Cross Palk Strait via the central span", "radius_m": 45.0},
			{"id": "infiltrate_lanka", "type": "TravelTo", "target": "lanka_fort_gate", "landmark_id": "lanka_fort_gate", "text": "Reach Lanka's Northern Sea Gate", "radius_m": 45.0},
			{"id": "locate_sita", "type": "TravelTo", "target": "ashoka_vatika", "landmark_id": "ashoka_vatika", "text": "Locate Ashoka Vatika Sanctuary in eastern Lanka", "radius_m": 42.0},
			{"id": "deliver_signet", "type": "TalkTo", "target": "sita", "landmark_id": "ashoka_vatika", "text": "Deliver Rama's message to Mata Sita", "radius_m": 24.0},
		],
	},
	{
		"id": "m_ram_setu_causeway",
		"title": "Architects of Ram Setu",
		"category": "Main",
		"hero_id": "rama",
		"timeline": 6,
		"region_id": "ram_setu",
		"prereq": ["m_journey_to_panchavati"],
		"summary": "Rally the Vanara army at Kishkindha and Sugriva's Camp, march down Dhanushkodi beach, and cross the 1 km Ram Setu causeway to Lanka.",
		"reward_xp": 300,
		"reward_dharma": 260,
		"unlock_item": "setu_crest",
		"steps": [
			{"id": "muster_kishkindha", "type": "TalkTo", "target": "hanuman", "landmark_id": "kishkindha_camp", "text": "Rendezvous with Hanuman at Kishkindha Vanara Muster", "radius_m": 36.0},
			{"id": "meet_sugriva", "type": "Interact", "target": "sugriva_ally", "landmark_id": "sugriva_camp", "text": "Consult King Sugriva at the Coastal Encampment", "radius_m": 32.0},
			{"id": "dhanushkodi_inspect", "type": "Interact", "target": "nala_inspect", "landmark_id": "dhanushkodi_camp", "text": "Inspect Architect Nala's causeway head at Dhanushkodi", "radius_m": 34.0},
			{"id": "march_ram_setu", "type": "TravelTo", "target": "ram_setu_center", "landmark_id": "ram_setu_center", "text": "March south onto the 1 km Ram Setu Causeway Midspan", "radius_m": 45.0},
			{"id": "land_on_lanka", "type": "TravelTo", "target": "lanka_fort_gate", "landmark_id": "lanka_fort_gate", "text": "Touch Trikuta's shore at Lanka Northern Sea Gate", "radius_m": 48.0},
		],
	},
	{
		"id": "m_ravana_citadel",
		"title": "Sovereign of Trikuta",
		"category": "Main",
		"hero_id": "ravana",
		"timeline": 6,
		"region_id": "lanka",
		"prereq": [],
		"summary": "Survey Lanka's fortified bastions, royal citadel avenues, and southern cliffs as the gathering army nears Trikuta.",
		"reward_xp": 240,
		"reward_dharma": 210,
		"unlock_item": "lanka_obsidian_regalia",
		"steps": [
			{"id": "inspect_sea_gate", "type": "TravelTo", "target": "lanka_fort_gate", "landmark_id": "lanka_fort_gate", "text": "Inspect the Northern Sea Gate battlements", "radius_m": 45.0},
			{"id": "survey_bazaar", "type": "TravelTo", "target": "trikuta_bazaar", "landmark_id": "trikuta_bazaar", "text": "Walk Trikuta Citadel Avenue", "radius_m": 45.0},
			{"id": "command_court", "type": "TravelTo", "target": "ravana_court", "landmark_id": "ravana_court", "text": "Preside over Ravana's Golden Citadel Court", "radius_m": 45.0},
			{"id": "southern_cliffs", "type": "TravelTo", "target": "lanka_south_cliffs", "landmark_id": "lanka_south_cliffs", "text": "Survey the Southern Sea Cliffs lookout", "radius_m": 55.0},
		],
	},
	{
		"id": "m_lanka_siege",
		"title": "Dharma Triumphant at Lanka",
		"category": "Main",
		"hero_id": "rama",
		"timeline": 7,
		"region_id": "lanka",
		"prereq": ["m_ram_setu_causeway"],
		"summary": "Assault Lanka's sea bastion, break the outer commander along Trikuta Avenue, vanquish Ravana in his court, and liberate Mata Sita.",
		"reward_xp": 500,
		"reward_dharma": 450,
		"unlock_item": "dashagriva_kireeta",
		"steps": [
			{"id": "breach_bastion", "type": "Defeat", "target": "any", "landmark_id": "lanka_fort_gate", "required_count": 2, "text": "Defeat Sea Bastion sentries guarding Lanka's Northern Gate", "radius_m": 60.0},
			{"id": "clear_trikuta_ave", "type": "TravelTo", "target": "trikuta_bazaar", "landmark_id": "trikuta_bazaar", "text": "Advance up Trikuta Citadel Avenue toward the inner court", "radius_m": 48.0},
			{"id": "storm_citadel", "type": "TravelTo", "target": "ravana_court", "landmark_id": "ravana_court", "text": "Enter Ravana's Golden Citadel throne plaza", "radius_m": 48.0},
			{"id": "defeat_ravana", "type": "Defeat", "target": "ravana", "landmark_id": "ravana_court", "required_count": 1, "text": "Defeat Ravana in final combat", "radius_m": 70.0},
			{"id": "liberate_sita", "type": "TravelTo", "target": "ashoka_vatika", "landmark_id": "ashoka_vatika", "text": "Reunite with Mata Sita at Ashoka Vatika Sanctuary", "radius_m": 40.0},
		],
	},
]

var active_mission_id := "m_ayodhya_blessing"
var mission_states: Dictionary = {} # m_id -> {status: "locked"|"available"|"active"|"completed", step_index: int, step_progress: int, reward_claimed: bool}


func _ready() -> void:
	reset_to_default()


func reset_to_default() -> void:
	mission_states.clear()
	for m in STEPPED_MISSIONS:
		var mid := str(m["id"])
		mission_states[mid] = {
			"status": "available",
			"step_index": 0,
			"step_progress": 0,
			"reward_claimed": false,
		}
	_recompute_unlocks()
	set_active_mission("m_ayodhya_blessing")


func activate_vanvas_story_start() -> void:
	if mission_states.has("m_vanvas_trail"):
		set_active_mission("m_vanvas_trail")


func _recompute_unlocks() -> void:
	for m in STEPPED_MISSIONS:
		var mid := str(m["id"])
		var st: Dictionary = mission_states.get(mid, {"status": "locked", "step_index": 0, "step_progress": 0, "reward_claimed": false})
		if str(st.get("status", "")) == "completed" or str(st.get("status", "")) == "active":
			mission_states[mid] = st
			continue
		var ok := true
		for pre in m.get("prereq", []):
			var pst: Dictionary = mission_states.get(str(pre), {})
			if str(pst.get("status", "")) != "completed":
				ok = false
				break
		st["status"] = "available" if ok else "locked"
		mission_states[mid] = st


static func get_mission_def(mission_id: String) -> Dictionary:
	for m in STEPPED_MISSIONS:
		if str(m["id"]) == mission_id:
			return m
	return {}


func is_mission_unlocked(mission_id: String) -> bool:
	var st: Dictionary = mission_states.get(mission_id, {})
	return str(st.get("status", "locked")) != "locked"


func is_mission_completed(mission_id: String) -> bool:
	var st: Dictionary = mission_states.get(mission_id, {})
	return str(st.get("status", "locked")) == "completed"


func set_active_mission(mission_id: String) -> bool:
	var def := get_mission_def(mission_id)
	if def.is_empty():
		return false
	var st: Dictionary = mission_states.get(mission_id, {})
	if str(st.get("status", "locked")) == "locked":
		return false
	# Pause previous active mission back to available if unfinished
	if active_mission_id != "" and active_mission_id != mission_id:
		var old_st: Dictionary = mission_states.get(active_mission_id, {})
		if str(old_st.get("status", "")) == "active":
			old_st["status"] = "available"
			mission_states[active_mission_id] = old_st

	active_mission_id = mission_id
	if str(st.get("status", "")) != "completed":
		st["status"] = "active"
		mission_states[mission_id] = st
	_sync_profile_destination()
	mission_started.emit(mission_id)
	journal_updated.emit()
	return true


func _sync_profile_destination() -> void:
	var step := get_current_step()
	var lm_id := str(step.get("landmark_id", ""))
	if lm_id != "":
		var gm := get_node_or_null("/root/Game")
		if gm != null and gm.get("profile") is Dictionary:
			gm.profile["active_destination"] = lm_id
			SaveManager.save_profile(gm.profile)


func get_current_step(mission_id: String = "") -> Dictionary:
	var mid := mission_id if mission_id != "" else active_mission_id
	var def := get_mission_def(mid)
	if def.is_empty():
		return {}
	var st: Dictionary = mission_states.get(mid, {})
	var idx := clampi(int(st.get("step_index", 0)), 0, maxi(0, (def["steps"] as Array).size() - 1))
	return (def["steps"] as Array)[idx]


func get_mission_state(mission_id: String) -> Dictionary:
	return mission_states.get(mission_id, {"status": "locked", "step_index": 0, "step_progress": 0, "reward_claimed": false})


func get_guidance_payload() -> Dictionary:
	if active_mission_id == "":
		return {"has_active": false}
	var def := get_mission_def(active_mission_id)
	var st := get_mission_state(active_mission_id)
	if def.is_empty() or str(st.get("status", "")) == "completed":
		return {"has_active": false}
	var steps: Array = def["steps"]
	var idx := clampi(int(st.get("step_index", 0)), 0, steps.size() - 1)
	var cur: Dictionary = steps[idx]
	var req := int(cur.get("required_count", 1))
	var prog := int(st.get("step_progress", 0))
	var label := str(cur.get("text", ""))
	if req > 1:
		label += " (%d/%d)" % [mini(prog, req), req]
	var next_arr: Array[String] = []
	for ni in range(idx + 1, mini(idx + 3, steps.size())):
		next_arr.append(str((steps[ni] as Dictionary).get("text", "")))
	var lm_id := str(cur.get("landmark_id", ""))
	var lm := _WC.get_landmark(lm_id)
	var tgt_pos := _WC.get_landmark_pos3d(lm_id) if not lm.is_empty() else Vector3.INF
	var tgt_name := str(lm.get("name", str(cur.get("target", "Objective"))))
	return {
		"has_active": true,
		"mission_id": active_mission_id,
		"title": str(def.get("title", "")),
		"step_index": idx + 1,
		"total_steps": steps.size(),
		"step_text": label,
		"next_steps": next_arr,
		"target_pos": tgt_pos,
		"target_name": tgt_name,
		"landmark_id": lm_id,
	}


func notify_position(player_lp: Vector3) -> void:
	if active_mission_id == "":
		return
	var def := get_mission_def(active_mission_id)
	var st := get_mission_state(active_mission_id)
	if def.is_empty() or str(st.get("status", "")) != "active":
		return
	var steps: Array = def["steps"]
	var idx := int(st.get("step_index", 0))
	if idx < 0 or idx >= steps.size():
		return
	var cur: Dictionary = steps[idx]
	var stype := str(cur.get("type", ""))
	if stype in ["TravelTo", "Explore"]:
		var lm_id := str(cur.get("target", cur.get("landmark_id", "")))
		var lm := _WC.get_landmark(lm_id)
		if lm.is_empty():
			lm = _WMD.get_landmark(lm_id)
		if not lm.is_empty():
			var d := Vector2(player_lp.x, player_lp.z).distance_to(lm["world_pos"])
			if d <= float(cur.get("radius_m", 35.0)):
				_advance_step(active_mission_id)


func notify_talk(npc_id: String) -> void:
	_check_event_step("TalkTo", npc_id, 1)


func notify_interact(interact_id: String) -> void:
	_check_event_step("Interact", interact_id, 1)


func notify_collect(item_kind: String, qty: int = 1) -> void:
	_check_event_step("Collect", item_kind, qty)


func notify_enemy_defeated(archetype: String, _is_boss_flag: bool = false) -> void:
	if active_mission_id == "":
		return
	var cur := get_current_step(active_mission_id)
	if str(cur.get("type", "")) == "Defeat":
		var tgt := str(cur.get("target", "any"))
		if tgt == "any" or tgt == archetype:
			_increment_step_progress(active_mission_id, 1)


func _check_event_step(expected_type: String, payload_id: String, qty: int) -> void:
	if active_mission_id == "":
		return
	var st := get_mission_state(active_mission_id)
	if str(st.get("status", "")) != "active":
		return
	var cur := get_current_step(active_mission_id)
	if str(cur.get("type", "")) == expected_type and str(cur.get("target", "")) == payload_id:
		_increment_step_progress(active_mission_id, qty)


func _increment_step_progress(mission_id: String, qty: int) -> void:
	var def := get_mission_def(mission_id)
	var st := get_mission_state(mission_id)
	if def.is_empty() or str(st.get("status", "")) != "active":
		return
	var steps: Array = def["steps"]
	var idx := int(st.get("step_index", 0))
	if idx < 0 or idx >= steps.size():
		return
	var cur: Dictionary = steps[idx]
	var req := maxi(1, int(cur.get("required_count", 1)))
	st["step_progress"] = int(st.get("step_progress", 0)) + qty
	mission_states[mission_id] = st
	if int(st["step_progress"]) >= req:
		_advance_step(mission_id)
	else:
		journal_updated.emit()


func _advance_step(mission_id: String) -> void:
	var def := get_mission_def(mission_id)
	var st := get_mission_state(mission_id)
	if def.is_empty():
		return
	var steps: Array = def["steps"]
	var idx := int(st.get("step_index", 0))
	step_completed.emit(mission_id, idx)

	if idx + 1 < steps.size():
		st["step_index"] = idx + 1
		st["step_progress"] = 0
		mission_states[mission_id] = st
		_sync_profile_destination()
		var gs := get_node_or_null("/root/GuidanceSystem")
		if gs != null:
			gs.queue_notification("Objective Updated: %s" % str((steps[idx + 1] as Dictionary).get("text", "")), 3.4, "step")
		journal_updated.emit()
		return

	# Final step completed -> Complete Mission cleanly & grant idempotent rewards!
	st["status"] = "completed"
	st["step_progress"] = 1
	mission_states[mission_id] = st
	_grant_mission_reward_once(mission_id, def, st)
	_recompute_unlocks()

	# Auto-activate next unlocked follow-up mission in chronological sequence if available
	var next_mid := ""
	for m in STEPPED_MISSIONS:
		var cid := str(m["id"])
		if str(get_mission_state(cid).get("status", "")) == "available" and mission_id in (m.get("prereq", []) as Array):
			next_mid = cid
			break
	if next_mid != "":
		set_active_mission(next_mid)
	else:
		active_mission_id = ""
	journal_updated.emit()


func _grant_mission_reward_once(mission_id: String, def: Dictionary, st: Dictionary) -> void:
	if bool(st.get("reward_claimed", false)):
		return
	st["reward_claimed"] = true
	mission_states[mission_id] = st
	var xp := int(def.get("reward_xp", 100))
	var dharma_c := int(def.get("reward_dharma", 100))
	var item_u := str(def.get("unlock_item", ""))
	var gm := get_node_or_null("/root/Game")
	if gm != null and gm.get("profile") is Dictionary:
		gm.profile["missions_completed"] = int(gm.profile.get("missions_completed", 0)) + 1
		var completed: Array = gm.profile.get("completed_missions_list", [])
		if not (mission_id in completed):
			completed.append(mission_id)
			gm.profile["completed_missions_list"] = completed
		if item_u != "":
			var unlocked: Array = gm.profile.get("unlocked_items", [])
			if not (item_u in unlocked):
				unlocked.append(item_u)
				gm.profile["unlocked_items"] = unlocked
		gm.award_xp(xp, dharma_c)
	var gs := get_node_or_null("/root/GuidanceSystem")
	if gs != null:
		gs.queue_notification("Mission Completed: %s (+%d XP, +%d Dharma)" % [str(def["title"]), xp, dharma_c], 4.5, "mission")
	mission_completed.emit(mission_id, {"xp": xp, "dharma": dharma_c, "item": item_u})


func export_state() -> Dictionary:
	return {
		"active_mission_id": active_mission_id,
		"mission_states": mission_states.duplicate(true),
	}


func import_state(d: Dictionary) -> void:
	reset_to_default()
	if d.is_empty():
		return
	var ms = d.get("mission_states", {})
	if ms is Dictionary:
		for k in ms.keys():
			if mission_states.has(k) and ms[k] is Dictionary:
				mission_states[k] = (ms[k] as Dictionary).duplicate(true)
	if mission_states.has("m_vanvas_trail"):
		var vst: Dictionary = mission_states["m_vanvas_trail"]
		if str(vst.get("status", "")) != "completed":
			vst["step_index"] = 0
			vst["step_progress"] = 0
			mission_states["m_vanvas_trail"] = vst
	_recompute_unlocks()
	var amid := str(d.get("active_mission_id", ""))
	if amid != "" and is_mission_unlocked(amid):
		set_active_mission(amid)
	journal_updated.emit()


# [STAGE-A DEMO SHORTCUT FEATURE — Called strictly from manual F5 Demo Menu]
func setup_demo_state_for_region(preset_key: String) -> Dictionary:
	reset_to_default()
	var presets := {
		"ayodhya": {"landmark_id": "ayodhya_palace", "completed": [], "active": "m_ayodhya_blessing", "step_idx": 0, "items": ["kodanda_bow"]},
		"forest": {"landmark_id": "chitrakoot_gate", "completed": [], "active": "m_vanvas_trail", "step_idx": 0, "items": ["kodanda_bow"]},
		"mid_forest_geared": {"landmark_id": "panchavati_hermitage", "completed": [], "active": "m_vanvas_trail", "step_idx": 1, "items": ["kodanda_bow", "dandaka_hunter_garb", "surya_kavacha", "tapasvi_jatabandha"]},
		"panchavati": {"landmark_id": "panchavati_hermitage", "completed": ["m_ayodhya_blessing"], "active": "m_journey_to_panchavati", "step_idx": 5, "items": ["kodanda_bow", "ayodhya_royal_silk"]},
		"southern_coast": {"landmark_id": "sugriva_camp", "completed": ["m_ayodhya_blessing", "m_journey_to_panchavati"], "active": "m_ram_setu_causeway", "step_idx": 1, "items": ["kodanda_bow", "ayodhya_royal_silk", "dandaka_hunter_garb"]},
		"ram_setu": {"landmark_id": "ram_setu_center", "completed": [], "active": "m_vanvas_trail", "step_idx": 2, "items": ["kodanda_bow", "ayodhya_royal_silk", "dandaka_hunter_garb", "surya_kavacha"]},
		"lanka": {"landmark_id": "lanka_fort_gate", "completed": ["m_ayodhya_blessing", "m_journey_to_panchavati", "m_ram_setu_causeway"], "active": "m_lanka_siege", "step_idx": 0, "items": ["kodanda_bow", "ayodhya_royal_silk", "dandaka_hunter_garb", "setu_crest", "surya_kavacha", "chudamani_signet"]},
		"ravana_arena": {"landmark_id": "ravana_court", "completed": [], "active": "m_vanvas_trail", "step_idx": 4, "items": ["kodanda_bow", "ayodhya_royal_silk", "surya_kavacha", "dashagriva_kireeta", "chudamani_signet"]},
		"ashoka_vatika": {"landmark_id": "ashoka_vatika", "completed": ["m_ayodhya_blessing", "m_journey_to_panchavati", "m_ram_setu_causeway"], "active": "m_lanka_siege", "step_idx": 4, "items": ["kodanda_bow", "ayodhya_royal_silk", "dandaka_hunter_garb", "setu_crest"]},
	}
	var cfg: Dictionary = presets.get(preset_key, presets["ayodhya"])
	for cid in cfg.get("completed", []):
		var cst: Dictionary = mission_states.get(cid, {})
		cst["status"] = "completed"
		cst["reward_claimed"] = true
		mission_states[cid] = cst
	_recompute_unlocks()
	var act_id := str(cfg.get("active", "m_ayodhya_blessing"))
	set_active_mission(act_id)
	var ast: Dictionary = mission_states.get(act_id, {})
	ast["step_index"] = clampi(int(cfg.get("step_idx", 0)), 0, maxi(0, (get_mission_def(act_id).get("steps", []) as Array).size() - 1))
	ast["step_progress"] = 0
	mission_states[act_id] = ast
	var gm := get_node_or_null("/root/Game")
	if gm != null and gm.get("profile") is Dictionary:
		var unlocked: Array = gm.profile.get("unlocked_items", [])
		for it_id in cfg.get("items", []):
			if not (it_id in unlocked):
				unlocked.append(it_id)
		gm.profile["unlocked_items"] = unlocked
	_sync_profile_destination()
	journal_updated.emit()
	return {"landmark_id": str(cfg["landmark_id"]), "mission_id": act_id, "step_index": ast["step_index"]}
