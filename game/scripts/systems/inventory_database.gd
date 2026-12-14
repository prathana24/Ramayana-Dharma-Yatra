class_name InventoryDatabase
extends RefCounted

## Data-driven equipment, outfits, weapons, crowns, ornaments, relics, and consumables
## for Ramayana: Dharma Yatra. All visual slots map directly onto CharacterRig.apply_equipment().

const CATEGORIES := [
	"All",
	"Outfits",
	"Armour",
	"Weapons",
	"Crowns",
	"Ornaments",
	"Relics",
	"Consumables",
]

const RARITY_COLORS := {
	"Common": Color(0.68, 0.72, 0.78),
	"Rare": Color(0.32, 0.68, 0.96),
	"Epic": Color(0.76, 0.44, 0.96),
	"Divine": Color(0.98, 0.78, 0.24),
	"Mythic": Color(1.0, 0.42, 0.24),
}

const ITEMS := [
	# ---------------- OUTFITS ----------------
	{
		"id": "vanavasa_garb_saffron",
		"name": "Saffron Pitambara",
		"category": "Outfits",
		"slot": "outfit",
		"rarity": "Rare",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 4, "DEF": 8, "SPD": 6, "DHARMA": 14},
		"description": "Sacred saffron bark-silk garments worn in noble exile along the Sarayu and Dandakaranya.",
		"visual": {"cloth_color": Color(0.84, 0.44, 0.12), "trim_color": Color(0.94, 0.76, 0.26), "cloth_roughness": 0.72},
	},
	{
		"id": "ayodhya_royal_silk",
		"name": "Ayodhya Rajavastra",
		"category": "Outfits",
		"slot": "outfit",
		"rarity": "Divine",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 8, "DEF": 12, "SPD": 5, "DHARMA": 22},
		"description": "Ceremonial crimson-and-gold woven silk of the Ikshvaku dynasty woven in the royal loom of Kosala.",
		"visual": {"cloth_color": Color(0.66, 0.14, 0.18), "trim_color": Color(0.98, 0.80, 0.30), "cloth_roughness": 0.46},
	},
	{
		"id": "emerald_panchavati_dhoti",
		"name": "Panchavati Vana-Vastra",
		"category": "Outfits",
		"slot": "outfit",
		"rarity": "Epic",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 6, "DEF": 10, "SPD": 12, "DHARMA": 16},
		"description": "Light emerald forest-dyed cloth offering silent footing among bamboo groves and thorny ravines.",
		"visual": {"cloth_color": Color(0.14, 0.44, 0.28), "trim_color": Color(0.86, 0.74, 0.34), "cloth_roughness": 0.68},
	},
	{
		"id": "lanka_obsidian_regalia",
		"name": "Swarna-Lanka Robes",
		"category": "Outfits",
		"slot": "outfit",
		"rarity": "Mythic",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 16, "DEF": 14, "SPD": 4, "DHARMA": 12},
		"description": "Obsidian-violet silk shot with burnished Lankan gold thread suited for Trikuta's sovereign courts.",
		"visual": {"cloth_color": Color(0.24, 0.12, 0.34), "trim_color": Color(0.98, 0.72, 0.22), "cloth_roughness": 0.42},
	},
	# ---------------- ARMOUR ----------------
	{
		"id": "dharma_kavacha",
		"name": "Ikshvaku Kavacha",
		"category": "Armour",
		"slot": "armour",
		"rarity": "Rare",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 4, "DEF": 18, "SPD": -1, "DHARMA": 10},
		"description": "Etched bronze-and-gold chest harness with winged pauldrons forged by Ayodhya's master armourers.",
		"visual": {"mesh_kind": "pauldron_chest", "primary_color": Color(0.86, 0.66, 0.24), "metallic": 0.88, "roughness": 0.28},
	},
	{
		"id": "vanara_vajra_guard",
		"name": "Vayu Shoulder Guard",
		"category": "Armour",
		"slot": "armour",
		"rarity": "Epic",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 10, "DEF": 22, "SPD": 6, "DHARMA": 14},
		"description": "Sun-kissed brass armplates and shoulder crest empowering high-impact strikes and aerial leaps.",
		"visual": {"mesh_kind": "vanara_armguard", "primary_color": Color(0.96, 0.68, 0.20), "metallic": 0.92, "roughness": 0.24},
	},
	{
		"id": "rakshasa_scale_mail",
		"name": "Trikuta Obsidian Cuirass",
		"category": "Armour",
		"slot": "armour",
		"rarity": "Divine",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 12, "DEF": 28, "SPD": 0, "DHARMA": 18},
		"description": "Heavy blackened gold-filigree cuirass embossed with ruby inlays from Lanka's royal citadel.",
		"visual": {"mesh_kind": "rakshasa_cuirass", "primary_color": Color(0.32, 0.26, 0.34), "trim_color": Color(0.98, 0.78, 0.24), "metallic": 0.94, "roughness": 0.22},
	},
	# ---------------- WEAPONS ----------------
	{
		"id": "kodanda_bow",
		"name": "Kodanda Bow",
		"category": "Weapons",
		"slot": "weapon",
		"rarity": "Divine",
		"starter": true,
		"heroes": ["rama", "lakshmana"],
		"stats": {"ATK": 28, "DEF": 6, "SPD": 8, "DHARMA": 25},
		"description": "Sacred recurve bow of unbending resolve. Releases radiant solar shafts capable of piercing illusion.",
		"visual": {"mesh_kind": "kodanda_bow", "color": Color(0.88, 0.68, 0.22), "glow_color": Color(1.0, 0.84, 0.35), "glow_strength": 0.55},
	},
	{
		"id": "divya_arrows",
		"name": "Agneyastra Quiver",
		"category": "Weapons",
		"slot": "weapon",
		"rarity": "Epic",
		"starter": true,
		"heroes": ["rama", "lakshmana"],
		"stats": {"ATK": 24, "DEF": 4, "SPD": 10, "DHARMA": 20},
		"description": "Feathered astral quiver brimming with fire-infused shafts tuned for rapid battlefield volleys.",
		"visual": {"mesh_kind": "agneyastra_bow", "color": Color(0.94, 0.40, 0.16), "glow_color": Color(1.0, 0.45, 0.14), "glow_strength": 0.85},
	},
	{
		"id": "hanuman_gada",
		"name": "Suvarna Gada",
		"category": "Weapons",
		"slot": "weapon",
		"rarity": "Divine",
		"starter": true,
		"heroes": ["hanuman"],
		"stats": {"ATK": 36, "DEF": 12, "SPD": 2, "DHARMA": 24},
		"description": "Golden celestial mace of Maruti whose shockwaves shatter fortress gates and demonic formations.",
		"visual": {"mesh_kind": "suvarna_gada", "color": Color(0.98, 0.76, 0.22), "glow_color": Color(1.0, 0.72, 0.20), "glow_strength": 0.65},
	},
	{
		"id": "chandrahas_blade",
		"name": "Chandrahas Crescent Blade",
		"category": "Weapons",
		"slot": "weapon",
		"rarity": "Mythic",
		"starter": true,
		"heroes": ["ravana", "lakshmana", "all"],
		"stats": {"ATK": 38, "DEF": 10, "SPD": 6, "DHARMA": 22},
		"description": "Crescent steel scimitar tempered in northern fire, roaring with silver-blue crescent arcs.",
		"visual": {"mesh_kind": "chandrahas_sword", "color": Color(0.84, 0.90, 0.98), "glow_color": Color(0.45, 0.78, 1.0), "glow_strength": 0.70},
	},
	# ---------------- CROWNS ----------------
	{
		"id": "surya_mukuta",
		"name": "Suryavanshi Mukuta",
		"category": "Crowns",
		"slot": "crown",
		"rarity": "Divine",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 6, "DEF": 10, "SPD": 2, "DHARMA": 26},
		"description": "Spired golden crown forged with lotus petals and a central ruby crest symbolizing solar lineage.",
		"visual": {"mesh_kind": "surya_diadem", "color": Color(0.98, 0.78, 0.24), "gem_color": Color(0.92, 0.16, 0.20)},
	},
	{
		"id": "tapasvi_jatabandha",
		"name": "Vanavasa Circlet",
		"category": "Crowns",
		"slot": "crown",
		"rarity": "Rare",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 4, "DEF": 8, "SPD": 8, "DHARMA": 18},
		"description": "Humble copper-gold fillet interwoven with sacred kusha grass from Chitrakoot's riverbanks.",
		"visual": {"mesh_kind": "hermit_jata", "color": Color(0.76, 0.46, 0.20), "gem_color": Color(0.32, 0.82, 0.56)},
	},
	{
		"id": "dashagriva_kireeta",
		"name": "Trikuta Sovereign Crown",
		"category": "Crowns",
		"slot": "crown",
		"rarity": "Mythic",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 14, "DEF": 12, "SPD": 0, "DHARMA": 20},
		"description": "Towering multi-tiered crown set with sapphire and garnet reliefs of Lanka's southern spire.",
		"visual": {"mesh_kind": "lanka_crown", "color": Color(0.96, 0.74, 0.20), "gem_color": Color(0.26, 0.62, 0.98)},
	},
	# ---------------- ORNAMENTS ----------------
	{
		"id": "rudraksha_mala",
		"name": "Sacred Rudraksha Torc",
		"category": "Ornaments",
		"slot": "accessory",
		"rarity": "Rare",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 2, "DEF": 8, "SPD": 4, "DHARMA": 16},
		"description": "Sacred prayer beads clasped in gold, steadying mind and breath during prolonged bow draw.",
		"visual": {"mesh_kind": "rudraksha_beads", "color": Color(0.56, 0.28, 0.14), "gem_color": Color(0.94, 0.74, 0.24)},
	},
	{
		"id": "chudamani_signet",
		"name": "Chudamani Sun-Collar",
		"category": "Ornaments",
		"slot": "accessory",
		"rarity": "Divine",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 8, "DEF": 10, "SPD": 6, "DHARMA": 24},
		"description": "Radiant golden necklet inlaid with pearls symbolizing unbreakable loyalty and remembrance.",
		"visual": {"mesh_kind": "kundala_torc", "color": Color(0.98, 0.80, 0.28), "gem_color": Color(0.95, 0.92, 0.82)},
	},
	{
		"id": "indigo_kundala",
		"name": "Neela-Mani Amulet",
		"category": "Ornaments",
		"slot": "accessory",
		"rarity": "Epic",
		"starter": false,
		"heroes": ["all"],
		"stats": {"ATK": 10, "DEF": 12, "SPD": 4, "DHARMA": 18},
		"description": "Deep sapphire medallion carved in southern workshops to ward against illusions in battle.",
		"visual": {"mesh_kind": "rakshasa_amulet", "color": Color(0.24, 0.56, 0.96), "gem_color": Color(0.96, 0.76, 0.24)},
	},
	# ---------------- RELICS ----------------
	{
		"id": "agneyastra_seal",
		"name": "Astra Sun-Halo",
		"category": "Relics",
		"slot": "relic",
		"rarity": "Divine",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 14, "DEF": 4, "SPD": 6, "DHARMA": 28},
		"description": "Orbiting celestial halo emblem granted by sage Vishwamitra to channel sacred astra strikes.",
		"visual": {"mesh_kind": "aura_halo", "color": Color(1.0, 0.80, 0.26), "gem_color": Color(1.0, 0.52, 0.16)},
	},
	{
		"id": "vayu_feather_charm",
		"name": "Pavana Flight Talisman",
		"category": "Relics",
		"slot": "relic",
		"rarity": "Epic",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 8, "DEF": 6, "SPD": 16, "DHARMA": 20},
		"description": "Wind-blessed emblem radiating teal eddies that quicken sprints and long-distance leaps.",
		"visual": {"mesh_kind": "wind_halo", "color": Color(0.32, 0.86, 0.92), "gem_color": Color(0.84, 0.98, 1.0)},
	},
	# ---------------- CONSUMABLES ----------------
	{
		"id": "sanjeevani_draught",
		"name": "Sanjeevani Elixir",
		"category": "Consumables",
		"slot": "consumable",
		"rarity": "Divine",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 0, "DEF": 0, "SPD": 0, "DHARMA": 35},
		"description": "Fragrant mountain herb restorative harvested from Dronagiri. Restores full vitality in combat.",
		"visual": {"mesh_kind": "none"},
	},
	{
		"id": "somarasa_tonic",
		"name": "Vanavas Focus Draught",
		"category": "Consumables",
		"slot": "consumable",
		"rarity": "Rare",
		"starter": true,
		"heroes": ["all"],
		"stats": {"ATK": 10, "DEF": 0, "SPD": 10, "DHARMA": 12},
		"description": "Herbal forest infusion sharpens reflexes and stamina regeneration during sustained exploration.",
		"visual": {"mesh_kind": "none"},
	},
]


static func get_item(item_id: String) -> Dictionary:
	for item in ITEMS:
		if item["id"] == item_id:
			return item
	return {}


static func get_items_by_category(cat: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in ITEMS:
		if cat == "All" or item["category"] == cat:
			out.append(item)
	return out


static func is_item_unlocked(item_id: String, profile: Dictionary) -> bool:
	var item := get_item(item_id)
	if item.is_empty():
		return false
	if bool(item.get("starter", false)):
		return true
	var unlocked: Array = profile.get("unlocked_items", [])
	return item_id in unlocked


static func get_rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, Color(0.75, 0.78, 0.84))


static func get_equipped_slots(profile: Dictionary) -> Dictionary:
	var raw = profile.get("equipped_slots", {})
	var out: Dictionary = raw.duplicate(true) if raw is Dictionary else {}
	if not out.has("outfit"):
		out["outfit"] = "vanavasa_garb_saffron"
	if not out.has("weapon"):
		out["weapon"] = str(profile.get("equipped_weapon", "kodanda_bow"))
	if not out.has("crown"):
		out["crown"] = "surya_mukuta"
	if not out.has("armour"):
		out["armour"] = "dharma_kavacha"
	if not out.has("accessory"):
		out["accessory"] = "rudraksha_mala"
	if not out.has("relic"):
		out["relic"] = "agneyastra_seal"
	return out


static func compute_loadout_totals(profile: Dictionary) -> Dictionary:
	var totals := {"ATK": 0, "DEF": 0, "SPD": 0, "DHARMA": 0}
	var slots := get_equipped_slots(profile)
	for slot_name in slots.keys():
		var item := get_item(str(slots[slot_name]))
		if item.is_empty():
			continue
		var st: Dictionary = item.get("stats", {})
		for k in totals.keys():
			totals[k] = int(totals[k]) + int(st.get(k, 0))
	return totals
