extends Control

## Main Menu & Full-Page Navigation Hub for Ramayana: Dharma Yatra.
## HOME renders the sunlit Ayodhya Courtyard 3D Lobby (`LobbyWorld`);
## all other 8 sections open as dedicated full-screen pages managed by `PageNavigator`.

const SERVER := "http://127.0.0.1:8000"
const _WSP := preload("res://scripts/ui/pages/world_selection_page.gd")

var svc: SubViewportContainer
var sv: SubViewport
var lobby_world: LobbyWorld

var home_view: Control
var navigator: PageNavigator
var nav_btns := {}
var active_tab := "HOME"
var _active_page_ctrl: Control

var _status_label: Label
var _hero_badge_lbl: Label
var _dharma_lbl: Label
var _dest_lbl: Label
var _dragging := false
var _ai_text := "Offline (Fallback Dialogue Active)"
var _http_health: HTTPRequest
var _http_dev: HTTPRequest


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var audio := get_node_or_null("/root/Audio")
	if audio != null and audio.has_method("start_music"):
		audio.start_music("menu")

	_http_health = HTTPRequest.new()
	add_child(_http_health)
	_http_health.request_completed.connect(_on_health)

	_http_dev = HTTPRequest.new()
	add_child(_http_dev)
	_http_dev.request_completed.connect(_on_dev)

	# 1. Dedicated Home View (Ayodhya 3D Courtyard Lobby + Home Chrome)
	home_view = Control.new()
	home_view.name = "HomeView"
	home_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(home_view)

	svc = SubViewportContainer.new()
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_view.add_child(svc)

	sv = SubViewport.new()
	sv.own_world_3d = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.msaa_3d = Viewport.MSAA_4X
	svc.add_child(sv)

	lobby_world = LobbyWorld.new()
	sv.add_child(lobby_world)

	var gfx := get_node_or_null("/root/Graphics")
	if gfx != null and lobby_world._lobby_env != null:
		gfx.apply_to_environment(lobby_world._lobby_env)
		gfx.apply_all()

	var gm := get_node_or_null("/root/Game")
	if gm != null:
		lobby_world.set_hero(str(gm.selected_character))

	_build_home_top_bar()
	_build_home_nav_rail()
	_build_home_hero_card()

	# 2. Dedicated Full-Page Navigator Chrome (handles Campaign, Missions, Character, Inventory, World Map, Profile, Achievements, Settings)
	navigator = PageNavigator.new()
	navigator.setup(home_view)
	navigator.navigate_requested.connect(_show_tab)
	add_child(navigator)

	_show_tab("HOME")
	_check_ai_health()

	var cmd_all := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if "--autowalk-test" in cmd_all:
		call_deferred("_boot_autowalk_open_world")


func _boot_autowalk_open_world() -> void:
	Game.start_open_world("ayodhya_palace")


func _build_home_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 14
	bar.offset_right = -14
	bar.offset_top = 12
	bar.offset_bottom = 68
	UiTheme.style_panel(bar, Color(0.055, 0.062, 0.088, 0.88), UiTheme.GOLD_BORDER, 4)
	home_view.add_child(bar)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 16)
	pad.add_theme_constant_override("margin_right", 16)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	bar.add_child(pad)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	pad.add_child(row)

	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(brand)

	var title := Label.new()
	title.text = "RAMAYANA : DHARMA YATRA"
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	brand.add_child(title)

	var sub := Label.new()
	sub.text = "Ayodhya Royal Courtyard  •  Cinematic Open-World Action-Adventure"
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	brand.add_child(sub)

	_status_label = Label.new()
	_status_label.text = "AI Sages: Checking..."
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color(0.64, 0.78, 0.86))
	row.add_child(_status_label)

	_dharma_lbl = Label.new()
	_dharma_lbl.add_theme_font_size_override("font_size", 13)
	_dharma_lbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	row.add_child(_dharma_lbl)

	var map_quick := Button.new()
	map_quick.text = "World Map"
	map_quick.custom_minimum_size = Vector2(116, 36)
	UiTheme.style_button(map_quick)
	map_quick.pressed.connect(func(): _show_tab("WORLD_MAP"))
	row.add_child(map_quick)

	if SaveManager.has_save():
		var cont_btn := Button.new()
		cont_btn.text = "Continue Journey"
		cont_btn.custom_minimum_size = Vector2(148, 36)
		UiTheme.style_button(cont_btn)
		cont_btn.pressed.connect(func(): Game.continue_saved_journey())
		row.add_child(cont_btn)

	var play_btn := Button.new()
	play_btn.text = "Enter Bharatavarsha ->"
	play_btn.custom_minimum_size = Vector2(182, 36)
	UiTheme.style_button(play_btn, true)
	play_btn.pressed.connect(func(): Game.start_open_world(""))
	row.add_child(play_btn)


func _build_home_nav_rail() -> void:
	var rail_panel := PanelContainer.new()
	rail_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	rail_panel.offset_left = 18
	rail_panel.offset_right = 248
	rail_panel.offset_top = 84
	rail_panel.offset_bottom = 664
	UiTheme.style_panel(rail_panel, Color(0.055, 0.062, 0.088, 0.88), UiTheme.GOLD_BORDER, 4)
	home_view.add_child(rail_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 12)
	rail_panel.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)

	var h := Label.new()
	h.text = "REALM NAVIGATION"
	h.add_theme_font_size_override("font_size", 11)
	h.add_theme_color_override("font_color", UiTheme.GOLD_MUTED)
	v.add_child(h)

	var items := [
		["HOME", "Home Courtyard"],
		["CAMPAIGN", "Story Campaign"],
		["WORLD_SELECTION", "World Selection"],
		["MISSIONS", "Missions"],
		["CHARACTER", "Character Selection"],
		["INVENTORY", "Inventory & Gear"],
		["WORLD_MAP", "World Map Atlas"],
		["PROFILE", "Warrior Profile"],
		["ACHIEVEMENTS", "Achievements"],
		["SETTINGS", "Settings"],
	]
	for spec in items:
		var tid: String = spec[0]
		var b := Button.new()
		b.text = spec[1]
		b.custom_minimum_size = Vector2(0, 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiTheme.style_button(b, tid == "HOME")
		b.pressed.connect(func(): _show_tab(tid))
		v.add_child(b)
		nav_btns[tid] = b

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)

	var quit_btn := Button.new()
	quit_btn.text = "Quit Game"
	quit_btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_button(quit_btn)
	quit_btn.pressed.connect(func(): get_tree().quit())
	v.add_child(quit_btn)


func _build_home_hero_card() -> void:
	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	card.offset_left = -360
	card.offset_right = -20
	card.offset_top = -170
	card.offset_bottom = -20
	UiTheme.style_panel(card, Color(0.055, 0.062, 0.088, 0.86), UiTheme.GOLD_BORDER, 4)
	home_view.add_child(card)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 16)
	m.add_theme_constant_override("margin_top", 12)
	m.add_theme_constant_override("margin_bottom", 12)
	card.add_child(m)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)

	_hero_badge_lbl = Label.new()
	_hero_badge_lbl.add_theme_font_size_override("font_size", 15)
	_hero_badge_lbl.add_theme_color_override("font_color", UiTheme.GOLD_BRIGHT)
	v.add_child(_hero_badge_lbl)

	_dest_lbl = Label.new()
	_dest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dest_lbl.add_theme_font_size_override("font_size", 12)
	_dest_lbl.add_theme_color_override("font_color", UiTheme.TEXT_IVORY)
	v.add_child(_dest_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	var ch_btn := Button.new()
	ch_btn.text = "Change Hero"
	ch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(ch_btn)
	ch_btn.pressed.connect(func(): _show_tab("CHARACTER"))
	row.add_child(ch_btn)

	var gear_btn := Button.new()
	gear_btn.text = "Outfits & Gear"
	gear_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_button(gear_btn)
	gear_btn.pressed.connect(func(): _show_tab("INVENTORY"))
	row.add_child(gear_btn)


func _refresh_home_badges() -> void:
	var gm := get_node_or_null("/root/Game")
	var prof: Dictionary = gm.profile if (gm != null and gm.get("profile") is Dictionary) else SaveManager.load_profile()
	var cid := str(gm.selected_character if gm != null else prof.get("selected_character", "rama"))
	var cprof := CharacterDatabase.get_character(cid)
	var dest_id := str(prof.get("active_destination", "sarayu_ghat"))
	var dlm := WorldMapData.get_landmark(dest_id)
	var dest_txt := str(dlm.get("name", "Sarayu River Ghats")) if not dlm.is_empty() else "Open Exploration"

	if _hero_badge_lbl != null:
		_hero_badge_lbl.text = "%s  •  Level %d" % [str(cprof.get("name", "Lord Rama")), int(prof.get("level", 1))]
	if _dharma_lbl != null:
		_dharma_lbl.text = "Dharma: %d  |  Divya: %d" % [int(prof.get("currency", 250)), int(prof.get("divya_tokens", 3))]
	if _dest_lbl != null:
		_dest_lbl.text = "Active Destination: %s\nWeapon: %s" % [dest_txt, str(cprof.get("weapon", "Kodanda Bow"))]


func _show_tab(tab: String) -> void:
	var next_tab := tab.to_upper()
	active_tab = next_tab

	for k in nav_btns.keys():
		UiTheme.style_button(nav_btns[k], k == next_tab)

	var is_home := (next_tab == "HOME")
	if sv != null:
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_home else SubViewport.UPDATE_DISABLED
	if lobby_world != null:
		lobby_world.visible = is_home
		lobby_world.set_panel_open(false)
		lobby_world.set_preview_mode(false)
		if is_home:
			var gm := get_node_or_null("/root/Game")
			if gm != null:
				lobby_world.set_hero(str(gm.selected_character))
				if gm.get("profile") is Dictionary:
					lobby_world.refresh_hero_equipment(InventoryDatabase.get_equipped_slots(gm.profile))

	if is_home:
		_active_page_ctrl = null
		navigator.show_page("HOME", null)
		_refresh_home_badges()
		return

	var page: Control = null
	match next_tab:
		"PROFILE":
			var pp := ProfilePage.new()
			pp.open_page_requested.connect(_show_tab)
			page = pp
		"INVENTORY":
			var ip := InventoryPage.new()
			ip.equipment_updated.connect(func(slots: Dictionary):
				if lobby_world != null:
					lobby_world.refresh_hero_equipment(slots)
				navigator.refresh_header()
			)
			page = ip
		"CHARACTER":
			var cp := CharacterPage.new()
			cp.hero_selected.connect(func(cid: String):
				if lobby_world != null:
					lobby_world.set_hero(cid)
				navigator.refresh_header()
			)
			cp.launch_chapter_requested.connect(func(sc: String): Game.start_open_world(sc))
			cp.open_page_requested.connect(_show_tab)
			page = cp
		"CAMPAIGN":
			var cmp := CampaignPage.new()
			cmp.launch_campaign_requested.connect(func(sc: String, hero_id: String, dest_id: String):
				_prepare_launch(hero_id, dest_id, sc)
			)
			cmp.open_world_map_requested.connect(func(dest_id: String):
				_set_active_destination(dest_id)
				_show_tab("WORLD_MAP")
			)
			page = cmp
		"MISSIONS":
			var mp := MissionsPage.new()
			mp.start_mission_requested.connect(func(sc: String, hero_id: String, dest_id: String):
				_prepare_launch(hero_id, dest_id, sc)
			)
			mp.track_on_map_requested.connect(func(dest_id: String):
				_set_active_destination(dest_id)
				_show_tab("WORLD_MAP")
			)
			page = mp
		"WORLD_MAP":
			var wmv := WorldMapView.new()
			wmv.setup(false, true, "OpenWorld")
			wmv.travel_to_region_requested.connect(func(sc: String, dest_id: String):
				Game.start_open_world(dest_id if dest_id != "" else sc)
			)
			page = wmv
		"WORLD_SELECTION":
			var wsp := _WSP.new()
			wsp.explore_requested.connect(func(target_id: String):
				Game.start_open_world_free(target_id)
			)
			wsp.back_requested.connect(func():
				_show_tab("HOME")
			)
			page = wsp
		"ACHIEVEMENTS":
			page = AchievementsPage.new()
		"SETTINGS":
			var sp := SettingsPage.new()
			sp.set_ai_status(_ai_text)
			sp.ai_device_switch_requested.connect(_switch_ai_device)
			page = sp
		_:
			active_tab = "HOME"
			navigator.show_page("HOME", null)
			return

	_active_page_ctrl = page
	navigator.show_page(next_tab, page)


## Preserved compatibility method for automated Character showcase checks
func _show_character_details(cid: String) -> void:
	if lobby_world != null:
		lobby_world.set_hero(cid, true)
	if _active_page_ctrl is CharacterPage:
		(_active_page_ctrl as CharacterPage).preview_hero(cid)


func _set_active_destination(dest_id: String) -> void:
	var gm := get_node_or_null("/root/Game")
	if gm != null and gm.get("profile") is Dictionary:
		gm.profile["active_destination"] = dest_id
		SaveManager.save_profile(gm.profile)


func _prepare_launch(hero_id: String, dest_id: String, sc: String) -> void:
	var gm := get_node_or_null("/root/Game")
	if gm != null:
		if hero_id != "" and gm.has_method("set_character"):
			gm.set_character(hero_id)
		if dest_id != "" and gm.get("profile") is Dictionary:
			gm.profile["active_destination"] = dest_id
			SaveManager.save_profile(gm.profile)
		gm.start_open_world(dest_id if dest_id != "" else sc)
		return
	Game.go(sc)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and active_tab != "HOME":
			_show_tab("HOME")
			get_viewport().set_input_as_handled()
			return
	if active_tab == "HOME":
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event is InputEventMouseMotion and _dragging and lobby_world != null:
			lobby_world.set_preview_mode(true)
			lobby_world.add_orbit_drag(event.relative.x, event.relative.y)


func _check_ai_health() -> void:
	if _http_health != null:
		_http_health.request(SERVER + "/health")


func _on_health(_r, code, _h, body: PackedByteArray) -> void:
	if code == 200:
		var j = JSON.parse_string(body.get_string_from_utf8())
		if j is Dictionary:
			_ai_text = "AI Online  •  Device: %s" % str(j.get("device", "auto"))
			if _status_label != null:
				_status_label.text = _ai_text
			if _active_page_ctrl is SettingsPage:
				(_active_page_ctrl as SettingsPage).set_ai_status(_ai_text)
			return
	_ai_text = "AI Daemon Offline (Using Fallback Sacred Wisdom)"
	if _status_label != null:
		_status_label.text = _ai_text


func _switch_ai_device(mode: String) -> void:
	if _http_dev != null:
		_http_dev.request(SERVER + "/device", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify({"device": mode}))


func _on_dev(_r, code, _h, body: PackedByteArray) -> void:
	if code == 200:
		_check_ai_health()
	else:
		_ai_text = "AI Device switch failed (Code %d)" % code
		if _active_page_ctrl is SettingsPage:
			(_active_page_ctrl as SettingsPage).set_ai_status(_ai_text)
