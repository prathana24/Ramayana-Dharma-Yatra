class_name PbrLibrary
extends RefCounted

## AAA Cached PBR Material Library (v2 Visual Overhaul).
## Wires genuine Poly Haven 1K textures (sandstone, red sandstone, marble, terracotta, grass)
## and overhaul terrain/foliage/basalt/wood textures with proper roughness, metallic, normal & AO response.

static var _cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func _load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path]
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		_tex_cache[path] = t
		return t
	return null


static func make_mapped_pbr(
	key: String,
	diff_path: String,
	nor_path: String,
	rough_path: String,
	ao_path: String = "",
	tint: Color = Color.WHITE,
	rough_val: float = 0.85,
	metallic: float = 0.0,
	uv_scale: float = 0.25,
	normal_scale: float = 0.85,
	triplanar: bool = true
) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough_val
	m.metallic = metallic
	m.uv1_triplanar = triplanar
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE * uv_scale

	var d_tex := _load_tex(diff_path)
	if d_tex != null:
		m.albedo_texture = d_tex
	var n_tex := _load_tex(nor_path)
	if n_tex != null:
		m.normal_enabled = true
		m.normal_texture = n_tex
		m.normal_scale = normal_scale
	var r_tex := _load_tex(rough_path)
	if r_tex != null:
		m.roughness_texture = r_tex
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	if ao_path != "":
		var a_tex := _load_tex(ao_path)
		if a_tex != null:
			m.ao_enabled = true
			m.ao_texture = a_tex
			m.ao_light_affect = 0.65
	_cache[key] = m
	return m


static func _noise_tex(key: String, freq: float, octaves: int, as_normal: bool, bump_strength: float = 2.0, size: int = 256) -> NoiseTexture2D:
	var cache_key := "%s_%s_%d" % [key, str(as_normal), size]
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key]
	var noise := FastNoiseLite.new()
	noise.seed = key.hash()
	noise.frequency = freq
	noise.fractal_octaves = octaves
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var tex := NoiseTexture2D.new()
	tex.width = size
	tex.height = size
	tex.seamless = true
	tex.noise = noise
	if as_normal:
		tex.as_normal_map = true
		tex.bump_strength = bump_strength
	_tex_cache[cache_key] = tex
	return tex


static func make_pbr(
	key: String,
	albedo: Color,
	roughness: float = 0.75,
	metallic: float = 0.0,
	freq: float = 0.04,
	normal_scale: float = 0.55,
	uv_scale: float = 1.0,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	m.metallic = metallic
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	m.normal_enabled = true
	m.normal_texture = _noise_tex(key, freq, 4, true, 2.2)
	m.normal_scale = normal_scale
	m.roughness_texture = _noise_tex(key + "_r", freq * 1.4, 3, false)
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = albedo
		m.emission_energy_multiplier = emission_energy
	_cache[key] = m
	return m


# --- Genuine Poly Haven Mapped Ancient Indian Architecture Materials ---

static func sandstone() -> StandardMaterial3D:
	var b := "res://assets/textures/lobby/large_sandstone_blocks_01/large_sandstone_blocks_01"
	return make_mapped_pbr("ph_sandstone", b + "_diff_1k.png", b + "_nor_gl_1k.png", b + "_rough_1k.png", b + "_ao_1k.png", Color(0.95, 0.90, 0.82), 0.92, 0.0, 0.16, 0.95)


static func carved_sandstone() -> StandardMaterial3D:
	var b := "res://assets/textures/lobby/red_sandstone_tiles/red_sandstone_tiles"
	return make_mapped_pbr("ph_red_sandstone", b + "_diff_1k.png", b + "_nor_gl_1k.png", b + "_rough_1k.png", b + "_ao_1k.png", Color(0.96, 0.88, 0.80), 0.88, 0.0, 0.22, 1.05)


static func ivory_marble() -> StandardMaterial3D:
	var b := "res://assets/textures/lobby/marble_01/marble_01"
	return make_mapped_pbr("ph_marble", b + "_diff_1k.png", b + "_nor_gl_1k.png", b + "_rough_1k.png", b + "_ao_1k.png", Color(0.96, 0.95, 0.92), 0.42, 0.02, 0.22, 0.45)


static func cobble_road() -> StandardMaterial3D:
	var b := "res://assets/textures/lobby/patterned_terracotta_tiling/patterned_terracotta_tiling"
	return make_mapped_pbr("ph_cobble", b + "_diff_1k.png", b + "_nor_gl_1k.png", b + "_rough_1k.png", b + "_ao_1k.png", Color(0.88, 0.82, 0.72), 0.92, 0.0, 0.32, 0.95)


static func dark_basalt() -> StandardMaterial3D:
	var b := "res://assets/textures/overhaul/lanka_basalt/lanka_basalt"
	return make_mapped_pbr("ov_basalt", b + "_diff.png", b + "_nor.png", b + "_rough.png", "", Color(0.88, 0.86, 0.88), 0.82, 0.06, 0.22, 1.15)


static func volcanic_stone() -> StandardMaterial3D:
	var b := "res://assets/textures/overhaul/lanka_basalt/lanka_basalt"
	return make_mapped_pbr("ov_volcanic", b + "_diff.png", b + "_nor.png", b + "_rough.png", "", Color(0.68, 0.56, 0.52), 0.88, 0.04, 0.20, 1.1)


static func granite_cliff() -> StandardMaterial3D:
	var b := "res://assets/textures/overhaul/granite_cliff/granite_cliff"
	return make_mapped_pbr("ov_granite", b + "_diff.png", b + "_nor.png", b + "_rough.png", "", Color.WHITE, 0.86, 0.02, 0.14, 1.25)


# --- Metals & Ornaments (realistic brushed metallic sheen, never neon yellow) ---

static func burnished_gold(emis: float = 0.0) -> StandardMaterial3D:
	var key := "burnished_gold_v2_%.2f" % emis
	return make_pbr(key, Color(0.76, 0.58, 0.24), 0.36, 0.86, 0.05, 0.35, 0.6, emis)


static func antique_bronze() -> StandardMaterial3D:
	return make_pbr("antique_bronze_v2", Color(0.42, 0.31, 0.18), 0.44, 0.80, 0.06, 0.45, 0.6)


static func dark_iron() -> StandardMaterial3D:
	return make_pbr("dark_iron_v2", Color(0.20, 0.19, 0.22), 0.46, 0.86, 0.06, 0.5, 0.7)


# --- Natural Terrain, Sand, Bark & Textiles ---

static func teak_wood() -> StandardMaterial3D:
	var b := "res://assets/textures/overhaul/bark_tropical/bark_tropical"
	return make_mapped_pbr("ov_teak", b + "_diff.png", b + "_nor.png", b + "_rough.png", "", Color(0.86, 0.68, 0.52), 0.80, 0.0, 0.45, 0.8)


static func palm_bark() -> StandardMaterial3D:
	var b := "res://assets/textures/overhaul/bark_tropical/bark_tropical"
	return make_mapped_pbr("ov_bark", b + "_diff.png", b + "_nor.png", b + "_rough.png", "", Color.WHITE, 0.92, 0.0, 0.40, 1.0)


static func lush_grass() -> StandardMaterial3D:
	var b := "res://assets/textures/lobby/grass_ground/grass_ground"
	return make_mapped_pbr("ph_grass", b + "_diff_1k.png", b + "_nor_gl_1k.png", b + "_rough_1k.png", b + "_ao_1k.png", Color(0.84, 0.88, 0.74), 0.96, 0.0, 0.14, 0.85)


static func forest_soil() -> StandardMaterial3D:
	var b := "res://assets/textures/overhaul/forest_soil/forest_soil"
	return make_mapped_pbr("ov_soil", b + "_diff.png", b + "_nor.png", b + "_rough.png", "", Color.WHITE, 0.92, 0.0, 0.22, 0.95)


static func shore_sand() -> StandardMaterial3D:
	var b := "res://assets/textures/overhaul/shore_sand/shore_sand"
	return make_mapped_pbr("ov_sand", b + "_diff.png", b + "_nor.png", b + "_rough.png", "", Color.WHITE, 0.88, 0.0, 0.18, 0.75)


static func foliage(c: Color) -> StandardMaterial3D:
	var key := "foliage_%s" % c.to_html(false)
	return make_pbr(key, c, 0.86, 0.0, 0.1, 0.5, 0.6)


static func textile(key: String, c: Color) -> StandardMaterial3D:
	return make_pbr("tex_" + key + "_" + c.to_html(false), c, 0.84, 0.0, 0.18, 0.45, 1.2)


static func ocean_water() -> StandardMaterial3D:
	if _cache.has("ocean_water_v2"):
		return _cache["ocean_water_v2"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.04, 0.34, 0.50, 0.84)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.09
	m.metallic = 0.22
	m.normal_enabled = true
	m.normal_texture = _noise_tex("ocean_wave_v2", 0.06, 4, true, 1.8)
	m.normal_scale = 0.55
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.08, 0.08, 0.08)
	m.rim_enabled = true
	m.rim = 0.32
	m.rim_tint = 0.55
	_cache["ocean_water_v2"] = m
	return m
