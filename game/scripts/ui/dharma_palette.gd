class_name DharmaPalette
extends RefCounted

## Data-Driven Stage C Palette, Typography Scale, Font Loader & Rarity Visual Spec.
## Supports Cinzel / Rajdhani / Noto Sans Devanagari in res://assets/fonts/ with
## automatic built-in SystemFont fallback behind the centralized Theme.

const INDIGO_DEEP := Color("#0B1026")
const INDIGO_MID := Color("#151B3A")
const INDIGO_PANEL := Color(0.055, 0.075, 0.165, 0.90)
const INDIGO_ELEVATED := Color(0.090, 0.118, 0.245, 0.94)

const SAFFRON := Color("#FF9933")
const GOLD := Color("#D4AF37")
const GOLD_BRIGHT := Color("#F4D36A")
const VERMILION := Color("#C1272D")
const PARCHMENT := Color("#F4E9D0")
const PARCHMENT_MUTED := Color("#BFB7A4")
const RIVER_TEAL := Color("#2FB8AC")

const STAT_POS := Color("#4BE08A")
const STAT_NEG := Color("#FF645E")
const LOCK_TINT := Color(0.55, 0.57, 0.64, 0.72)

const TYPE_TITLE := 28
const TYPE_HEADING := 20
const TYPE_ITEM_NAME := 15
const TYPE_STAT_NUM := 15
const TYPE_BODY := 14
const TYPE_CAPTION := 12

const RARITY_SPECS := {
	"Common": {
		"color": Color("#9BA4B5"),
		"bg_top": Color(0.14, 0.16, 0.22, 0.92),
		"bg_bot": Color(0.07, 0.09, 0.14, 0.96),
		"shape": "circle",
	},
	"Rare": {
		"color": Color("#4EA8FF"),
		"bg_top": Color(0.09, 0.18, 0.34, 0.92),
		"bg_bot": Color(0.06, 0.09, 0.18, 0.96),
		"shape": "diamond",
	},
	"Epic": {
		"color": Color("#BD73FF"),
		"bg_top": Color(0.18, 0.11, 0.32, 0.92),
		"bg_bot": Color(0.07, 0.07, 0.17, 0.96),
		"shape": "triangle",
	},
	"Divine": {
		"color": Color("#D4AF37"),
		"bg_top": Color(0.24, 0.18, 0.07, 0.92),
		"bg_bot": Color(0.08, 0.09, 0.18, 0.96),
		"shape": "hexagon",
	},
	"Mythic": {
		"color": Color("#E04248"),
		"bg_top": Color(0.28, 0.08, 0.11, 0.92),
		"bg_bot": Color(0.08, 0.07, 0.16, 0.96),
		"shape": "star",
	},
}

static var _font_cache: Dictionary = {}
static var _missing_fonts_reported := false


static func get_rarity_spec(rarity: String) -> Dictionary:
	return RARITY_SPECS.get(rarity, RARITY_SPECS["Common"])


static func _find_font_file(prefixes: Array[String]) -> Font:
	var dir := DirAccess.open("res://assets/fonts")
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and (fname.ends_with(".ttf") or fname.ends_with(".otf")):
				var lower := fname.to_lower()
				for p in prefixes:
					if p in lower:
						var res := load("res://assets/fonts/" + fname)
						if res is Font:
							return res as Font
			fname = dir.get_next()
		dir.list_dir_end()
	return null


static func has_custom_fonts() -> bool:
	return DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets/fonts"))


static func get_title_font() -> Font:
	if _font_cache.has("title"):
		return _font_cache["title"] as Font
	var f := _find_font_file(["cinzel"])
	if f == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Cinzel", "Georgia", "Palatino Linotype", "Segoe UI"])
		sf.font_weight = 700
		sf.oversampling = 2.0
		var dev := get_devanagari_font()
		if dev != null:
			sf.fallbacks = [dev]
		f = sf
		if not _missing_fonts_reported:
			_missing_fonts_reported = true
	_font_cache["title"] = f
	return f


static func get_body_font() -> Font:
	if _font_cache.has("body"):
		return _font_cache["body"] as Font
	var f := _find_font_file(["rajdhani"])
	if f == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Rajdhani", "Segoe UI", "Calibri", "Arial"])
		sf.font_weight = 500
		sf.oversampling = 2.0
		var dev := get_devanagari_font()
		if dev != null:
			sf.fallbacks = [dev]
		f = sf
	_font_cache["body"] = f
	return f


static func get_devanagari_font() -> Font:
	if _font_cache.has("devanagari"):
		return _font_cache["devanagari"] as Font
	var f := _find_font_file(["devanagari", "noto"])
	if f == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Noto Sans Devanagari", "Nirmala UI", "Mangal"])
		sf.oversampling = 2.0
		f = sf
	_font_cache["devanagari"] = f
	return f
