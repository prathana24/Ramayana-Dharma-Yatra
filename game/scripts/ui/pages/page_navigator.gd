class_name PageNavigator
extends Control

## Full-Screen Multi-Page Navigation Controller.
## Replaces stacked popups with dedicated full-screen pages + consistent Top Bar,
## Back controls, Breadcrumbs, Player Currency display, and smooth fade transitions.

signal navigate_requested(page_id: String)

const _PAL := preload("res://scripts/ui/dharma_palette.gd")
const _TF := preload("res://scripts/ui/dharma_theme_factory.gd")
const _DP := preload("res://scripts/ui/components/dharma_panel.gd")
const _DBTN := preload("res://scripts/ui/components/dharma_button.gd")
const _DTAB := preload("res://scripts/ui/components/dharma_tab.gd")
const _CHIP := preload("res://scripts/ui/components/chip_counter.gd")

const PAGE_TITLES := {
	"HOME": "AYODHYA COURTYARD",
	"CAMPAIGN": "STORY CAMPAIGN CHRONICLES",
	"MISSIONS": "MISSIONS & EXPEDITIONS",
	"CHARACTER": "HERO SELECTION STUDIO",
	"INVENTORY": "ROYAL ARMOURY & OUTFITS",
	"WORLD_MAP": "UNIFIED WORLD ATLAS",
	"WORLD_SELECTION": "FREE EXPLORATION  •  WORLD SELECTION",
	"PROFILE": "WARRIOR PROFILE & CHRONICLE",
	"ACHIEVEMENTS": "ACHIEVEMENTS & SACRED TITLES",
	"SETTINGS": "SYSTEM & GRAPHICS SETTINGS",
}

var _page_host: Control
var _header_bar: PanelContainer
var _title_label: Label
var _nav_tabs: Control
var _hero_chip: Control
var _dharma_chip: Control
var _divya_chip: Control
var _hero_pill: Label
var _dharma_pill: Label
var _divya_pill: Label
var _current_page_id := "HOME"
var _active_page: Control
var _home_view: Control


func setup(home_view: Control) -> void:
	_home_view = home_view


func _ready() -> void:
	theme = _TF.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_page_host = Control.new()
	_page_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page_host)

	# Unified Top Navigation Chrome with DharmaPanel, DharmaTabBar & Animated ChipCounters
	var dp := _DP.new()
	_header_bar = dp
	_header_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_header_bar.offset_left = 14
	_header_bar.offset_right = -14
	_header_bar.offset_top = 8
	_header_bar.offset_bottom = 60
	_header_bar.visible = false
	add_child(_header_bar)
	dp.setup_style(_PAL.INDIGO_PANEL, _PAL.GOLD, 6, 8)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_header_bar.add_child(hbox)

	var back_btn := _DBTN.new()
	back_btn.name = "BackHomeButton"
	back_btn.configure("<- Home [Esc]", false, _PAL.TYPE_CAPTION)
	back_btn.custom_minimum_size = Vector2(118, 34)
	back_btn.pressed.connect(func(): navigate_requested.emit("HOME"))
	hbox.add_child(back_btn)

	_title_label = Label.new()
	_title_label.text = "PAGE"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.clip_text = true
	_title_label.add_theme_font_override("font", _PAL.get_title_font())
	_title_label.add_theme_font_size_override("font_size", _PAL.TYPE_HEADING)
	_title_label.add_theme_color_override("font_color", _PAL.GOLD_BRIGHT)
	hbox.add_child(_title_label)

	var tabs := _DTAB.new()
	tabs.tab_min_width = 72
	_nav_tabs = tabs
	hbox.add_child(tabs)
	tabs.set_tabs([
		["CAMPAIGN", "Campaign"],
		["MISSIONS", "Missions"],
		["CHARACTER", "Heroes"],
		["INVENTORY", "Armoury"],
		["WORLD_MAP", "Atlas"],
		["PROFILE", "Profile"],
	], "INVENTORY")
	tabs.tab_selected.connect(func(pid: String): navigate_requested.emit(pid))

	var hc := _CHIP.new()
	hc.setup_chip("hero", "Hero", Color("#7CD8FF"))
	hbox.add_child(hc)
	_hero_chip = hc
	_hero_pill = hc._lbl

	var dc := _CHIP.new()
	dc.setup_chip("dharma", "Dharma", _PAL.GOLD_BRIGHT)
	hbox.add_child(dc)
	_dharma_chip = dc
	_dharma_pill = dc._lbl

	var vc := _CHIP.new()
	vc.setup_chip("divya", "Divya", Color("#D8A6FF"))
	hbox.add_child(vc)
	_divya_chip = vc
	_divya_pill = vc._lbl


func refresh_header() -> void:
	var gnode := get_node_or_null("/root/Game")
	var prof: Dictionary = gnode.get("profile") if (gnode != null and gnode.get("profile") is Dictionary) else SaveManager.load_profile()
	var cid := str(gnode.get("selected_character") if gnode != null else prof.get("selected_character", "rama"))
	var cprof := CharacterDatabase.get_character(cid)
	if _hero_chip != null:
		_hero_chip.call("set_text_value", str(cprof.get("name", cid.capitalize())).replace("Lord ", ""))
	if _dharma_chip != null:
		_dharma_chip.call("set_numeric_value", int(prof.get("currency", 250)), true)
	if _divya_chip != null:
		_divya_chip.call("set_numeric_value", int(prof.get("divya_tokens", 3)), true)


func show_page(page_id: String, page_control: Control = null) -> void:
	_current_page_id = page_id
	if _active_page != null and is_instance_valid(_active_page):
		if _active_page.get_parent() == _page_host:
			_page_host.remove_child(_active_page)
		_active_page.queue_free()
		_active_page = null

	var is_home := (page_id == "HOME")
	if _home_view != null:
		_home_view.visible = is_home
	_header_bar.visible = not is_home
	_title_label.text = PAGE_TITLES.get(page_id, page_id)
	if _nav_tabs != null:
		_nav_tabs.call("set_active_tab", page_id, true)
	refresh_header()

	if not is_home and page_control != null:
		page_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page_control.modulate.a = 0.0
		_page_host.add_child(page_control)
		_active_page = page_control
		var tw := create_tween()
		tw.tween_property(page_control, "modulate:a", 1.0, 0.16)
