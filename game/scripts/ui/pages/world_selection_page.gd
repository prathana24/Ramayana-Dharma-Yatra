class_name WorldSelectionPage
extends Control

## Free Exploration World Selection Page.
## Allows players to choose any of the 10 Bharatavarsha & Lanka destinations
## directly from the main lobby without requiring story progression.

signal explore_requested(dest_id: String)
signal back_requested()

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _DP := preload("res://scripts/ui/components/dharma_panel.gd")
const _DBTN := preload("res://scripts/ui/components/dharma_button.gd")

const DESTINATIONS := [
	{
		"id": "himalayan_frontier",
		"name": "Himalayan Frontier",
		"biome": "Alpine Barrier",
		"region_id": "himalayan_frontier",
		"target_id": "himalayan_frontier",
		"description": "Snow-crowned northern escarpment guarding the frontier beyond Kosala.",
	},
	{
		"id": "ayodhya_palace",
		"name": "Ayodhya Kingdom",
		"biome": "Royal Capital",
		"region_id": "ayodhya",
		"target_id": "ayodhya_palace",
		"description": "Sunlit sandstone and marble palace complex of King Dasharatha along the sacred Sarayu.",
	},
	{
		"id": "dandakaranya",
		"name": "Dandakaranya Forest",
		"biome": "Dense Forest",
		"region_id": "dandakaranya",
		"target_id": "chitrakoot_gate",
		"description": "Ancient forest hermitages, winding woodland trails, and wild valleys of Dandakaranya.",
	},
	{
		"id": "chitrakoot_sun_temple",
		"name": "Chitrakoot",
		"biome": "Forest Hills",
		"region_id": "dandakaranya",
		"target_id": "chitrakoot_sun_temple",
		"description": "Sacred Chitrakoot crags, Bharadwaja's hermitage, and sunlit hilltop sanctuaries.",
	},
	{
		"id": "panchavati_hermitage",
		"name": "Panchavati",
		"biome": "Banyan Grove",
		"region_id": "dandakaranya",
		"target_id": "panchavati_hermitage",
		"description": "Banyan clearing and thatched refuge where Rama, Sita, and Lakshmana dwelled.",
	},
	{
		"id": "godavari_bridge",
		"name": "Godavari River",
		"biome": "River Valley",
		"region_id": "dandakaranya",
		"target_id": "godavari_bridge",
		"description": "Crystal currents of the Godavari spanned by an ancient masonry bridge and waterfall gorge.",
	},
	{
		"id": "dhanushkodi_camp",
		"name": "Southern Coast",
		"biome": "Coastal Dunes",
		"region_id": "southern_coast",
		"target_id": "dhanushkodi_camp",
		"description": "Wind-swept dunes, Sugriva's coastal camps, and Dhanushkodi harbour facing Palk Strait.",
	},
	{
		"id": "ram_setu_center",
		"name": "Ram Setu",
		"biome": "Ocean Causeway",
		"region_id": "ram_setu",
		"target_id": "ram_setu_center",
		"description": "Monumental 1 km coral-and-sandstone causeway spanning Palk Strait toward Lanka.",
	},
	{
		"id": "lanka_fort_gate",
		"name": "Lanka",
		"biome": "Volcanic Island",
		"region_id": "lanka",
		"target_id": "lanka_fort_gate",
		"description": "Fortified island shores of Trikuta ringed by basalt sea bastions and volcanic cliffs.",
	},
	{
		"id": "ravana_court",
		"name": "Lanka Citadel",
		"biome": "Volcanic Citadel",
		"region_id": "lanka",
		"target_id": "ravana_court",
		"description": "Pillared golden court of Trikuta Citadel where Ravana holds sway.",
	},
]

var _selected_id: String = "ayodhya_palace"
var _card_panels: Dictionary = {}
var _detail_title: Label
var _detail_biome: Label
var _detail_desc: Label
var _detail_coords: Label
var _current_sel_lbl: Label
var _loading_overlay: PanelContainer
var _loading_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 74)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var root_hbox := HBoxContainer.new()
	root_hbox.add_theme_constant_override("separation", 18)
	margin.add_child(root_hbox)

	# Left: Scrollable list of 10 destinations
	var left_panel := _DP.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.65
	left_panel.setup_style(_PAL.INDIGO_PANEL, _PAL.GOLD, 10, 12)
	root_hbox.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_vbox)

	var hdr := Label.new()
	hdr.text = "FREE EXPLORATION  •  SELECT DESTINATION"
	hdr.add_theme_font_size_override("font_size", 14)
	hdr.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	left_vbox.add_child(hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vbox.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)

	for dest in DESTINATIONS:
		grid.add_child(_build_location_card(dest))

	# Right: Selected Destination Details + Actions
	var right_panel := _DP.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	right_panel.setup_style(_PAL.INDIGO_PANEL, _PAL.GOLD, 10, 16)
	root_hbox.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	right_panel.add_child(rv)

	_current_sel_lbl = Label.new()
	_current_sel_lbl.text = "CURRENTLY SELECTED"
	_current_sel_lbl.add_theme_font_size_override("font_size", 11)
	_current_sel_lbl.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
	rv.add_child(_current_sel_lbl)

	_detail_title = Label.new()
	_detail_title.add_theme_font_size_override("font_size", 22)
	_detail_title.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(_detail_title)

	_detail_biome = Label.new()
	_detail_biome.add_theme_font_size_override("font_size", 13)
	_detail_biome.add_theme_color_override("font_color", Color(0.56, 0.84, 0.92))
	rv.add_child(_detail_biome)

	_detail_coords = Label.new()
	_detail_coords.add_theme_font_size_override("font_size", 11)
	_detail_coords.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	rv.add_child(_detail_coords)

	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.add_theme_font_size_override("font_size", 13)
	_detail_desc.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(_detail_desc)

	var mode_note := Label.new()
	mode_note.text = "Free Exploration Mode: Travel directly to any region without altering story quest progression."
	mode_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_note.add_theme_font_size_override("font_size", 11)
	mode_note.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	rv.add_child(mode_note)

	var explore_btn := _DBTN.new()
	explore_btn.name = "ExploreWorldButton"
	explore_btn.configure("Explore World ->", true, _PAL.TYPE_BODY)
	explore_btn.custom_minimum_size = Vector2(0, 44)
	explore_btn.pressed.connect(_on_explore_pressed)
	rv.add_child(explore_btn)

	var back_btn := _DBTN.new()
	back_btn.name = "BackToLobbyButton"
	back_btn.configure("Back to Lobby", false, _PAL.TYPE_BODY)
	back_btn.custom_minimum_size = Vector2(0, 38)
	back_btn.pressed.connect(func(): back_requested.emit())
	rv.add_child(back_btn)

	_build_loading_overlay()
	_select_destination(_selected_id)


func _build_location_card(dest: Dictionary) -> PanelContainer:
	var did := str(dest["id"])
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_panel(card, Color(0.075, 0.085, 0.125, 0.92), UiTheme.GOLD_MUTED, 6)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 12)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 10)
	pad.add_theme_constant_override("margin_bottom", 10)
	card.add_child(pad)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pad.add_child(v)

	var title := Label.new()
	title.text = str(dest["name"])
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	v.add_child(title)

	var biome := Label.new()
	biome.text = "Biome: %s" % str(dest["biome"])
	biome.add_theme_font_size_override("font_size", 11)
	biome.add_theme_color_override("font_color", Color(0.56, 0.84, 0.92))
	v.add_child(biome)

	var desc := Label.new()
	desc.text = str(dest["description"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 11)
	desc.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	desc.custom_minimum_size = Vector2(0, 34)
	v.add_child(desc)

	var sel_btn := Button.new()
	sel_btn.text = "SELECT"
	sel_btn.custom_minimum_size = Vector2(0, 30)
	UiTheme.style_button(sel_btn, false)
	sel_btn.pressed.connect(func(): _select_destination(did))
	v.add_child(sel_btn)

	_card_panels[did] = {"card": card, "btn": sel_btn}
	return card


func _select_destination(did: String) -> void:
	_selected_id = did
	var chosen: Dictionary = DESTINATIONS[0]
	for d in DESTINATIONS:
		if str(d["id"]) == did:
			chosen = d
			break

	for k in _card_panels.keys():
		var entry: Dictionary = _card_panels[k]
		var card: PanelContainer = entry["card"]
		var btn: Button = entry["btn"]
		var is_sel: bool = (str(k) == did)
		UiTheme.style_panel(
			card,
			Color(0.14, 0.12, 0.08, 0.98) if is_sel else Color(0.075, 0.085, 0.125, 0.92),
			_PAL.GOLD_BRIGHT if is_sel else UiTheme.GOLD_MUTED,
			6
		)
		btn.text = "SELECTED" if is_sel else "SELECT"
		UiTheme.style_button(btn, is_sel)

	_detail_title.text = str(chosen["name"])
	_detail_biome.text = "Biome: %s" % str(chosen["biome"])
	_detail_desc.text = str(chosen["description"])
	_current_sel_lbl.text = "CURRENTLY SELECTED: %s" % str(chosen["name"]).to_upper()

	var target_id := str(chosen["target_id"])
	var lm := WorldConfig.get_landmark(target_id)
	if not lm.is_empty():
		var wp: Vector2 = lm.get("world_pos", Vector2.ZERO)
		_detail_coords.text = "Coordinates: (%.0f, %.0f)" % [wp.x, wp.y]
	else:
		var reg := WorldConfig.get_region(str(chosen["region_id"]))
		var c2: Vector2 = reg.get("center", Vector2.ZERO)
		_detail_coords.text = "Coordinates: (%.0f, %.0f)" % [c2.x, c2.y]


func _build_loading_overlay() -> void:
	_loading_overlay = PanelContainer.new()
	_loading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.visible = false
	UiTheme.style_panel(_loading_overlay, Color(0.03, 0.035, 0.055, 0.94), _PAL.GOLD_BRIGHT, 0)
	add_child(_loading_overlay)

	var center := CenterContainer.new()
	_loading_overlay.add_child(center)

	_loading_lbl = Label.new()
	_loading_lbl.text = "Traveling to Bharatavarsha..."
	_loading_lbl.add_theme_font_size_override("font_size", 24)
	_loading_lbl.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	center.add_child(_loading_lbl)


func _on_explore_pressed() -> void:
	var chosen_name := _detail_title.text
	var target_id := _selected_id
	for d in DESTINATIONS:
		if str(d["id"]) == _selected_id:
			target_id = str(d["target_id"])
			break
	if _loading_overlay != null:
		_loading_lbl.text = "Traveling to %s..." % chosen_name
		_loading_overlay.visible = true
	explore_requested.emit(target_id)
