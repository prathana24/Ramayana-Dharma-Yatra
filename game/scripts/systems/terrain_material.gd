class_name TerrainMaterial
extends RefCounted

## Single-Pass Multi-Layer Triplanar Terrain Splat Shader (RTX 3050 optimized).
## Blends: (1) Grass Meadow / Canopy Floor, (2) Forest Humus Soil,
## (3) Steep Fractured Granite Cliff (slope-based), (4) Damp Riverbank Mud / Sand (elevation-based),
## plus macro color variation to eliminate repeating pattern tiling!

static var _cache: Dictionary = {}


static func build_region_terrain(biome: String = "forest", water_level: float = -0.4, road_half_width: float = 0.0) -> ShaderMaterial:
	var key := "%s_%.2f_%.1f" % [biome, water_level, road_half_width]
	if _cache.has(key):
		return _cache[key]

	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D grass_diff : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_diff : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_rough : filter_linear_mipmap_anisotropic;
uniform sampler2D soil_rough : filter_linear_mipmap_anisotropic;
uniform sampler2D rock_diff : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_nor : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_rough : filter_linear_mipmap_anisotropic;
uniform sampler2D mud_diff : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mud_rough : filter_linear_mipmap_anisotropic;

uniform float water_level = -0.4;
uniform float road_half_w = 0.0;
uniform float tex_scale = 0.14;
uniform int biome_mode = 0; // 0=forest, 1=ayodhya, 2=coast, 3=lanka

varying vec3 w_pos;
varying vec3 w_norm;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec4 triplanar_sample(sampler2D tex, vec3 pos, vec3 n, float sc) {
	vec3 bw = abs(n);
	bw = pow(bw, vec3(3.0));
	bw /= max(bw.x + bw.y + bw.z, 0.0001);
	return texture(tex, pos.zy * sc) * bw.x + texture(tex, pos.xz * sc) * bw.y + texture(tex, pos.xy * sc) * bw.z;
}

void fragment() {
	vec2 uv_a = w_pos.xz * tex_scale;
	// Rotated second UV scale to break visible tiling across large open hills
	vec2 uv_b = vec2(w_pos.x * 0.866 - w_pos.z * 0.5, w_pos.x * 0.5 + w_pos.z * 0.866) * (tex_scale * 0.43) + vec2(17.3, 9.1);

	float macro_lo = vnoise(w_pos.xz * 0.011);
	float macro_mid = vnoise(w_pos.xz * 0.037);
	float macro_hi = vnoise(w_pos.xz * 0.11);
	float macro = macro_lo * 0.48 + macro_mid * 0.34 + macro_hi * 0.18;
	float tile_blend = smoothstep(0.25, 0.75, vnoise(w_pos.xz * 0.023 + vec2(4.2, -3.7)));

	vec3 g_col = mix(texture(grass_diff, uv_a).rgb, texture(grass_diff, uv_b).rgb, tile_blend * 0.55);
	vec3 s_col = mix(texture(soil_diff, uv_a * 1.25).rgb, texture(soil_diff, uv_b * 1.15).rgb, tile_blend * 0.5);
	vec3 r_col = triplanar_sample(rock_diff, w_pos, w_norm, tex_scale * 0.85).rgb;
	vec3 m_col = texture(mud_diff, uv_a * 1.1).rgb;

	vec3 g_n = mix(texture(grass_nor, uv_a).rgb, texture(grass_nor, uv_b).rgb, tile_blend * 0.45);
	vec3 s_n = mix(texture(soil_nor, uv_a * 1.25).rgb, texture(soil_nor, uv_b * 1.15).rgb, tile_blend * 0.45);
	vec3 r_n = triplanar_sample(rock_nor, w_pos, w_norm, tex_scale * 0.85).rgb;
	float g_rough = mix(texture(grass_rough, uv_a).r, texture(grass_rough, uv_b).r, tile_blend * 0.5);
	float s_rough = mix(texture(soil_rough, uv_a * 1.25).r, texture(soil_rough, uv_b * 1.15).r, tile_blend * 0.5);
	float r_rough = triplanar_sample(rock_rough, w_pos, w_norm, tex_scale * 0.85).r;
	float m_rough = texture(mud_rough, uv_a * 1.1).r;

	float slope = clamp(1.0 - w_norm.y, 0.0, 1.0);
	float rock_mask = smoothstep(0.16, 0.42, slope);
	float mud_mask = 1.0 - smoothstep(water_level - 0.35, water_level + 1.15, w_pos.y);
	float soil_patch = smoothstep(0.46, 0.70, macro);
	if (road_half_w > 0.1) {
		float rmask = 1.0 - smoothstep(road_half_w - 1.2, road_half_w + 1.5, abs(w_pos.x));
		soil_patch = max(soil_patch, rmask * 0.92);
	}

	vec3 albedo;
	vec3 nrm;
	float terrain_rough = mix(g_rough, s_rough, soil_patch * 0.85);

	if (biome_mode == 0) {
		// Dandakaranya realistic Indian forest floor: muted moss-olive greens, damp humus earth, exposed granite
		float forest_soil = smoothstep(0.56, 0.78, macro_mid * 0.6 + macro_hi * 0.4);
		float damp_patch = smoothstep(0.50, 0.76, vnoise(w_pos.xz * 0.019 + vec2(-11.4, 6.8)));
		float leaf_litter = smoothstep(0.60, 0.84, vnoise(w_pos.xz * 0.065 + vec2(3.1, 8.2)));
		float elev_tint = smoothstep(4.0, 26.0, w_pos.y);

		vec3 moss_green = g_col * vec3(0.50, 0.66, 0.36);
		vec3 deep_canopy = g_col * vec3(0.32, 0.46, 0.26);
		vec3 humus_soil = s_col * vec3(0.52, 0.42, 0.30);
		vec3 dry_litter = s_col * vec3(0.62, 0.50, 0.34);

		vec3 floor_col = mix(moss_green, deep_canopy, damp_patch * 0.72);
		floor_col = mix(floor_col, humus_soil, forest_soil * 0.62);
		floor_col = mix(floor_col, dry_litter, leaf_litter * 0.28);
		floor_col = mix(floor_col, floor_col * vec3(0.86, 0.92, 0.84), elev_tint * 0.45);

		albedo = floor_col;
		nrm = mix(g_n, s_n, forest_soil * 0.75);
		terrain_rough = mix(g_rough, s_rough, forest_soil * 0.75);

		rock_mask = max(smoothstep(0.11, 0.34, slope), smoothstep(0.68, 0.86, macro_lo) * smoothstep(0.06, 0.16, slope) * 0.7);
		r_col *= vec3(0.76, 0.75, 0.72);
	} else {
		albedo = mix(g_col * vec3(0.95, 1.00, 0.90), s_col, soil_patch * 0.85);
		nrm = mix(g_n, s_n, soil_patch * 0.85);
	}

	if (biome_mode == 2) {
		float sand_h = smoothstep(3.8, 0.4, w_pos.y);
		albedo = mix(albedo, m_col, sand_h);
	} else if (biome_mode == 3) {
		albedo = mix(r_col * vec3(0.68, 0.56, 0.52), g_col * vec3(0.65, 0.78, 0.52), smoothstep(0.55, 0.82, macro));
	}

	albedo = mix(albedo, m_col * (biome_mode == 0 ? vec3(0.58, 0.52, 0.44) : vec3(1.0)), mud_mask * 0.92);
	albedo = mix(albedo, r_col, rock_mask);
	nrm = mix(nrm, r_n, rock_mask);
	terrain_rough = mix(terrain_rough, r_rough, rock_mask);
	terrain_rough = mix(terrain_rough, m_rough, mud_mask * 0.92);

	float tint_var = mix(0.82, 1.12, vnoise(w_pos.xz * 0.017));
	ALBEDO = albedo * tint_var;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = (biome_mode == 0) ? mix(1.05, 1.45, rock_mask) : mix(0.85, 1.35, rock_mask);
	ROUGHNESS = clamp(terrain_rough, 0.26, 0.98);
	METALLIC = 0.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("grass_diff", load("res://assets/textures/lobby/grass_ground/grass_ground_diff_1k.png"))
	mat.set_shader_parameter("grass_nor", load("res://assets/textures/lobby/grass_ground/grass_ground_nor_gl_1k.png"))
	mat.set_shader_parameter("grass_rough", load("res://assets/textures/lobby/grass_ground/grass_ground_rough_1k.png"))
	mat.set_shader_parameter("soil_diff", load("res://assets/textures/overhaul/forest_soil/forest_soil_diff.png"))
	mat.set_shader_parameter("soil_nor", load("res://assets/textures/overhaul/forest_soil/forest_soil_nor.png"))
	mat.set_shader_parameter("soil_rough", load("res://assets/textures/overhaul/forest_soil/forest_soil_rough.png"))

	if biome == "lanka":
		mat.set_shader_parameter("rock_diff", load("res://assets/textures/overhaul/lanka_basalt/lanka_basalt_diff.png"))
		mat.set_shader_parameter("rock_nor", load("res://assets/textures/overhaul/lanka_basalt/lanka_basalt_nor.png"))
		mat.set_shader_parameter("rock_rough", load("res://assets/textures/overhaul/lanka_basalt/lanka_basalt_rough.png"))
		mat.set_shader_parameter("mud_diff", load("res://assets/textures/overhaul/wet_mud/wet_mud_diff.png"))
		mat.set_shader_parameter("mud_rough", load("res://assets/textures/overhaul/wet_mud/wet_mud_rough.png"))
		mat.set_shader_parameter("biome_mode", 3)
	elif biome == "coast":
		mat.set_shader_parameter("rock_diff", load("res://assets/textures/overhaul/granite_cliff/granite_cliff_diff.png"))
		mat.set_shader_parameter("rock_nor", load("res://assets/textures/overhaul/granite_cliff/granite_cliff_nor.png"))
		mat.set_shader_parameter("rock_rough", load("res://assets/textures/overhaul/granite_cliff/granite_cliff_rough.png"))
		mat.set_shader_parameter("mud_diff", load("res://assets/textures/overhaul/shore_sand/shore_sand_diff.png"))
		mat.set_shader_parameter("mud_rough", load("res://assets/textures/overhaul/shore_sand/shore_sand_rough.png"))
		mat.set_shader_parameter("biome_mode", 2)
	else:
		mat.set_shader_parameter("rock_diff", load("res://assets/textures/overhaul/granite_cliff/granite_cliff_diff.png"))
		mat.set_shader_parameter("rock_nor", load("res://assets/textures/overhaul/granite_cliff/granite_cliff_nor.png"))
		mat.set_shader_parameter("rock_rough", load("res://assets/textures/overhaul/granite_cliff/granite_cliff_rough.png"))
		mat.set_shader_parameter("mud_diff", load("res://assets/textures/overhaul/wet_mud/wet_mud_diff.png"))
		mat.set_shader_parameter("mud_rough", load("res://assets/textures/overhaul/wet_mud/wet_mud_rough.png"))
		mat.set_shader_parameter("biome_mode", 1 if biome == "ayodhya" else 0)

	mat.set_shader_parameter("water_level", water_level)
	mat.set_shader_parameter("road_half_w", road_half_width)
	_cache[key] = mat
	return mat
