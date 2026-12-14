class_name ProgressionDatabase
extends RefCounted

## Canonical Ramayana campaign chapters, multi-category missions, achievements, and player titles.
## Strictly preserves historical story chronology across all five playable perspectives.

const CAMPAIGN_CHAPTERS := [
	{
		"id": "ch1_ayodhya",
		"timeline": 1,
		"hero_id": "rama",
		"title": "I. Ayodhya & Sacred Exile",
		"subtitle": "Leaving the golden gates of Kosala for honour and truth.",
		"region_id": "ayodhya",
		"map_scene": "Ayodhya",
		"destination_id": "ayodhya_palace",
		"level_key": "ayodhya",
		"prereq": [],
		"objectives": ["Seek Dasharatha's blessing at the Royal Courtyard", "Inspect the Sarayu Riverfront Patrol", "Cross the Southern City Gate into Vanavas"],
		"reward_xp": 150,
		"reward_dharma": 120,
	},
	{
		"id": "ch2_panchavati",
		"timeline": 2,
		"hero_id": "lakshmana",
		"title": "II. Guardian of Panchavati",
		"subtitle": "Defending the forest hermitage amidst Dandakaranya's shadows.",
		"region_id": "vanavas",
		"map_scene": "Vanavas",
		"destination_id": "panchavati_hermitage",
		"level_key": "panchavati",
		"prereq": ["Ayodhya"],
		"objectives": ["Patrol the perimeter around Panchavati", "Warn Sita at the riverside hermitage", "Track Ravana's aerial trail south"],
		"reward_xp": 180,
		"reward_dharma": 140,
	},
	{
		"id": "ch3_jatayu_flight",
		"timeline": 3,
		"hero_id": "jatayu",
		"title": "III. The Last Flight of Courage",
		"subtitle": "Jatayu rises above Dandakaranya to intercept the Pushpaka Vimana.",
		"region_id": "vanavas",
		"map_scene": "Vanavas",
		"destination_id": "jatayu_cliff",
		"level_key": "jatayu_flight",
		"prereq": [],
		"objectives": ["Spot the flying chariot above the canopy", "Intercept Ravana's Pushpaka Vimana", "Relay the southern trail to Rama and Lakshmana"],
		"reward_xp": 200,
		"reward_dharma": 180,
	},
	{
		"id": "ch4_hanuman_lanka",
		"timeline": 4,
		"hero_id": "hanuman",
		"title": "IV. Leap Across the Ocean & Ashoka Vatika",
		"subtitle": "Before the bridge is built, Maruti crosses the sea to find Mata Sita.",
		"region_id": "lanka",
		"map_scene": "Lanka",
		"destination_id": "ashoka_vatika",
		"level_key": "hanuman_lanka",
		"prereq": [],
		"objectives": ["Soar from Mahendragiri Peak across Palk Strait", "Slip past Lanka's Northern Fort Gate", "Locate Sita in Ashoka Vatika & deliver the Chudamani signet"],
		"reward_xp": 240,
		"reward_dharma": 220,
	},
	{
		"id": "ch5_ram_setu",
		"timeline": 5,
		"hero_id": "rama",
		"title": "V. Architects of Ram Setu",
		"subtitle": "Raising the monumental floating stone bridge across the roaring strait.",
		"region_id": "ram_setu",
		"map_scene": "Ram Setu",
		"destination_id": "ram_setu_center",
		"level_key": "ram_setu",
		"prereq": ["ayodhya"],
		"objectives": ["Meet Nala & the Vanara builders at Dhanushkodi", "Collect and place floating sacred stones", "Escort the vanguard across to Lanka's shore"],
		"reward_xp": 260,
		"reward_dharma": 250,
	},
	{
		"id": "ch6_ravana_citadel",
		"timeline": 6,
		"hero_id": "ravana",
		"title": "VI. Citadel of Trikuta",
		"subtitle": "Witness the golden splendour and gathering storm within Lanka's court.",
		"region_id": "lanka",
		"map_scene": "Lanka",
		"destination_id": "ravana_court",
		"level_key": "ravana_court",
		"prereq": [],
		"objectives": ["Inspect Lanka's outer bastion walls", "Preside over the Royal Court of Trikuta", "Prepare the northern defences before the siege"],
		"reward_xp": 250,
		"reward_dharma": 200,
	},
	{
		"id": "ch7_lanka_finale",
		"timeline": 7,
		"hero_id": "rama",
		"title": "VII. Triumph of Dharma at Lanka",
		"subtitle": "Break the obsidian gates, defeat Lanka's commanders, and confront Ravana.",
		"region_id": "lanka",
		"map_scene": "Lanka",
		"destination_id": "ravana_court",
		"level_key": "lanka",
		"prereq": ["ram_setu"],
		"objectives": ["Breach the Fortress Gate of Lanka", "Protect Ashoka Vatika's approach", "Defeat the King of Lanka in final duel"],
		"reward_xp": 400,
		"reward_dharma": 380,
	},
]

const MISSIONS := [
	{
		"id": "m_ayodhya_blessing",
		"title": "Royal Farewell at Kosala Courtyard",
		"category": "Main",
		"hero_id": "rama",
		"timeline": 1,
		"region_id": "ayodhya",
		"map_scene": "Ayodhya",
		"destination_id": "ayodhya_palace",
		"prereq": [],
		"summary": "Confer with ministers and sages in Ayodhya's terrace palace before departing into the forest.",
		"objectives": ["Speak with Vasishtha at the Palace Pillar", "Equip your Kodanda Bow", "Head toward the Sarayu River Gate"],
		"reward_xp": 100,
		"reward_dharma": 90,
		"unlock_item": "ayodhya_royal_silk",
	},
	{
		"id": "m_sarayu_exploration",
		"title": "Survey the Sarayu Ghats",
		"category": "Exploration",
		"hero_id": "all",
		"timeline": 1,
		"region_id": "ayodhya",
		"map_scene": "Ayodhya",
		"destination_id": "sarayu_ghat",
		"prereq": [],
		"summary": "Explore the stone steps and lotus lanterns along the northern riverbanks of Ayodhya.",
		"objectives": ["Reach the Sarayu River Ghat marker", "Light the ceremonial courtyard lamps", "Survey the caravan road south"],
		"reward_xp": 80,
		"reward_dharma": 75,
		"unlock_item": "",
	},
	{
		"id": "m_lakshmana_watch",
		"title": "Night Watch of Dandakaranya",
		"category": "Character",
		"hero_id": "lakshmana",
		"timeline": 2,
		"region_id": "vanavas",
		"map_scene": "Vanavas",
		"destination_id": "panchavati_hermitage",
		"prereq": [],
		"summary": "Stand sentinel along the perimeter of Panchavati and drive back prowling forest marauders.",
		"objectives": ["Traverse the forest perimeter trail", "Repel 4 forest scouts", "Return safely to the hermitage hearth"],
		"reward_xp": 130,
		"reward_dharma": 110,
		"unlock_item": "chandrahas_blade",
	},
	{
		"id": "m_jatayu_skies",
		"title": "Cry Above the Canopy",
		"category": "Character",
		"hero_id": "jatayu",
		"timeline": 3,
		"region_id": "vanavas",
		"map_scene": "Vanavas",
		"destination_id": "jatayu_cliff",
		"prereq": [],
		"summary": "Glide swiftly from Jatayu's Ridge to intercept Ravana's golden flying chariot above the trees.",
		"objectives": ["Ascend above Dandakaranya Ridge", "Close distance on the flying chariot", "Strike the chariot's wing guard"],
		"reward_xp": 160,
		"reward_dharma": 150,
		"unlock_item": "vayu_feather_charm",
	},
	{
		"id": "m_hanuman_vatika",
		"title": "Search for Ashoka Vatika",
		"category": "Character",
		"hero_id": "hanuman",
		"timeline": 4,
		"region_id": "lanka",
		"map_scene": "Lanka",
		"destination_id": "ashoka_vatika",
		"prereq": [],
		"summary": "Navigate Lanka's moonlit avenues and citadel gardens to bring Rama's signet ring to Mata Sita.",
		"objectives": ["Slip past Lanka's Northern Gate", "Locate the quiet grove of Ashoka Vatika", "Deliver the Chudamani message & evade patrols"],
		"reward_xp": 210,
		"reward_dharma": 200,
		"unlock_item": "indigo_kundala",
	},
	{
		"id": "m_setu_construction",
		"title": "Bind the Southern Strait",
		"category": "Main",
		"hero_id": "rama",
		"timeline": 5,
		"region_id": "ram_setu",
		"map_scene": "Ram Setu",
		"destination_id": "ram_setu_center",
		"prereq": [],
		"summary": "Oversee the placement of floating sacred boulders across Ram Setu so the Vanara host may march south.",
		"objectives": ["Report to the Southern Coast camp", "Align 5 sacred causeway pillars", "Defeat coastal scouts disrupting construction"],
		"reward_xp": 240,
		"reward_dharma": 225,
		"unlock_item": "vanara_vajra_guard",
	},
	{
		"id": "m_mount_discovery",
		"title": "Ashva & Gaja Royal Stables",
		"category": "Side",
		"hero_id": "all",
		"timeline": 1,
		"region_id": "ayodhya",
		"map_scene": "Ayodhya",
		"destination_id": "royal_stables",
		"prereq": [],
		"summary": "Inspect the war-steed and royal elephant enclosures at Ayodhya's eastern courtyard before marching south.",
		"objectives": ["Visit the Royal Stables marker", "Inspect steed and caparisoned elephant readiness", "Unlock mount supply routes"],
		"reward_xp": 95,
		"reward_dharma": 85,
		"unlock_item": "",
	},
	{
		"id": "m_ravana_sanctum",
		"title": "Garrison of Trikuta Citadel",
		"category": "Character",
		"hero_id": "ravana",
		"timeline": 6,
		"region_id": "lanka",
		"map_scene": "Lanka",
		"destination_id": "ravana_court",
		"prereq": [],
		"summary": "Command Lanka's fortress defences and summon the royal vanguard along the golden citadel bridge.",
		"objectives": ["Tour the Fortified Wall ramparts", "Assemble the royal guard", "Return to Ravana's Golden Court"],
		"reward_xp": 200,
		"reward_dharma": 175,
		"unlock_item": "lanka_obsidian_regalia",
	},
	{
		"id": "m_lanka_siege",
		"title": "Final Confrontation at Lanka",
		"category": "Main",
		"hero_id": "rama",
		"timeline": 7,
		"region_id": "lanka",
		"map_scene": "Lanka",
		"destination_id": "ravana_court",
		"prereq": [],
		"summary": "Storm Lanka's fortress gates, overcome the citadel guard, and defeat Ravana to restore Dharma.",
		"objectives": ["Breach Lanka's Southern Bastion", "Navigate the inner citadel streets", "Vanquish Ravana in the Royal Court"],
		"reward_xp": 420,
		"reward_dharma": 400,
		"unlock_item": "dashagriva_kireeta",
	},
]

const ACHIEVEMENTS := [
	{
		"id": "ach_path_dharma",
		"title": "Path of Dharma",
		"description": "Complete your first story mission in Ayodhya and uphold righteousness.",
		"reward_dharma": 50,
		"reward_divya": 1,
		"grant_title": "Prince of Ayodhya",
		"check_type": "missions_completed",
		"target": 1,
	},
	{
		"id": "ach_first_mission",
		"title": "First Step into Vanavas",
		"description": "Complete at least 1 mission across any hero campaign.",
		"reward_dharma": 100,
		"reward_divya": 1,
		"grant_title": "Walker of the Exile",
		"check_type": "missions_completed",
		"target": 1,
	},
	{
		"id": "ach_bridge_builder",
		"title": "Architect of Ram Setu",
		"description": "Complete the Ram Setu coastal crossing campaign.",
		"reward_dharma": 200,
		"reward_divya": 2,
		"grant_title": "Setu-Bandha",
		"check_type": "completed_level",
		"target": "ram_setu",
	},
	{
		"id": "ach_victor_lanka",
		"title": "Victor of Lanka",
		"description": "Defeat Ravana and restore Sita's honour in the Citadel of Lanka.",
		"reward_dharma": 450,
		"reward_divya": 4,
		"grant_title": "Lanka-Vijayi",
		"check_type": "bosses_defeated",
		"target": 1,
	},
	{
		"id": "ach_cartographer",
		"title": "Cartographer of Bharatavarsha",
		"description": "Explore 3 or more regions on the unified Ramayana World Map.",
		"reward_dharma": 150,
		"reward_divya": 2,
		"grant_title": "Pathfinder of Dharma",
		"check_type": "regions_explored",
		"target": 3,
	},
	{
		"id": "ach_warrior_elite",
		"title": "Vanquisher of Rakshasas",
		"description": "Defeat 10 enemies across Dandakaranya, Ram Setu, and Lanka.",
		"reward_dharma": 180,
		"reward_divya": 2,
		"grant_title": "Kodanda Striker",
		"check_type": "enemies_defeated",
		"target": 10,
	},
	{
		"id": "ach_collector",
		"title": "Keeper of the Royal Treasury",
		"description": "Hold at least 10 unlocked items across outfits, weapons, crowns, and relics.",
		"reward_dharma": 120,
		"reward_divya": 1,
		"grant_title": "Armoury Guardian",
		"check_type": "unlocked_items",
		"target": 10,
	},
]


static func evaluate_achievement(ach: Dictionary, profile: Dictionary) -> Dictionary:
	var ctype: String = str(ach.get("check_type", "missions_completed"))
	var target = ach.get("target", 1)
	var cur := 0
	var tgt_num := 1
	var unlocked := false
	match ctype:
		"always":
			cur = 0
			tgt_num = 1
			unlocked = false
		"missions_completed":
			cur = int(profile.get("missions_completed", 0))
			tgt_num = int(target)
			unlocked = cur >= tgt_num
		"bosses_defeated":
			cur = int(profile.get("bosses_defeated", 0))
			tgt_num = int(target)
			unlocked = cur >= tgt_num
		"enemies_defeated":
			cur = int(profile.get("enemies_defeated", 0))
			tgt_num = int(target)
			unlocked = cur >= tgt_num
		"completed_level":
			var lvls: Array = profile.get("completed_levels", [])
			unlocked = str(target) in lvls
			cur = 1 if unlocked else 0
			tgt_num = 1
		"regions_explored":
			var regs: Array = profile.get("explored_regions", ["ayodhya"])
			cur = regs.size()
			tgt_num = int(target)
			unlocked = cur >= tgt_num
		"unlocked_items":
			var items: Array = profile.get("unlocked_items", [])
			cur = items.size()
			tgt_num = int(target)
			unlocked = cur >= tgt_num
	# Also honour explicitly saved achievement titles
	var saved_achs: Array = profile.get("achievements", [])
	if ach["title"] in saved_achs:
		unlocked = true
		cur = tgt_num
	return {"unlocked": unlocked, "current": mini(cur, tgt_num), "target": tgt_num}


static func get_available_titles(profile: Dictionary) -> Array[String]:
	var titles: Array[String] = []
	for t in profile.get("titles", ["Prince of Ayodhya", "Seeker of Dharma"]):
		var ts := str(t)
		if not (ts in titles):
			titles.append(ts)
	for ach in ACHIEVEMENTS:
		var ev := evaluate_achievement(ach, profile)
		if bool(ev["unlocked"]):
			var gt := str(ach.get("grant_title", ""))
			if gt != "" and not (gt in titles):
				titles.append(gt)
	return titles


static func is_chapter_unlocked(ch: Dictionary, profile: Dictionary) -> bool:
	var completed: Array = profile.get("completed_levels", [])
	var comp_l: Array[String] = []
	for c in completed:
		comp_l.append(str(c).to_lower().replace(" ", "_"))
	var reqs: Array = ch.get("prereq", [])
	for r in reqs:
		if not (str(r).to_lower().replace(" ", "_") in comp_l):
			return false
	return true
