class_name WaterMaterial
extends RefCounted

## Unified Physical Water Shader Library for Rivers, Waterfalls, and Ocean Coastlines.
## Calibrated for RTX 3050 6 GB VRAM without heavy screen-space refraction bottlenecks.

static var _cache: Dictionary = {}


static func river_material() -> ShaderMaterial:
	if _cache.has("river"):
		return _cache["river"]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D norm_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 shallow_col : source_color = vec4(0.11, 0.34, 0.38, 0.84);
uniform vec4 deep_col : source_color = vec4(0.04, 0.16, 0.24, 0.94);

varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(wpos.x * 0.65 + TIME * 1.9) * 0.025 + cos(wpos.z * 0.75 - TIME * 1.4) * 0.02;
}
void fragment() {
	vec2 uv1 = wpos.xz * 0.09 + vec2(TIME * 0.075, TIME * 0.015);
	vec2 uv2 = wpos.xz * 0.16 + vec2(TIME * 0.045, -TIME * 0.035);
	vec3 n1 = texture(norm_tex, uv1).rgb;
	vec3 n2 = texture(norm_tex, uv2).rgb;
	vec3 nblend = normalize(n1 + n2 - vec3(0.5, 0.5, 0.0));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	float bank_fade = smoothstep(7.5, 3.0, abs(VERTEX.z));
	vec3 col = mix(shallow_col.rgb, deep_col.rgb, clamp(bank_fade + fres * 0.4, 0.0, 1.0));
	ALBEDO = col;
	NORMAL_MAP = nblend;
	NORMAL_MAP_DEPTH = 0.75;
	ROUGHNESS = 0.07;
	METALLIC = 0.18;
	SPECULAR = 0.85;
	ALPHA = mix(0.76, 0.95, fres * 0.5 + bank_fade * 0.5);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("norm_tex", PbrLibrary._noise_tex("river_ripple", 0.07, 4, true, 1.8))
	_cache["river"] = sm
	return sm


static func waterfall_material() -> ShaderMaterial:
	if _cache.has("waterfall"):
		return _cache["waterfall"]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

uniform sampler2D streak_tex : filter_linear_mipmap_anisotropic;
void fragment() {
	float v_flow = UV.y * 3.0 - TIME * 2.6;
	float s1 = texture(streak_tex, vec2(UV.x * 4.5, v_flow)).r;
	float s2 = texture(streak_tex, vec2(UV.x * 7.2 + 0.3, v_flow * 1.45)).r;
	float edge = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x);
	float foam = smoothstep(0.32, 0.72, s1 * 0.62 + s2 * 0.56);
	vec3 base = vec3(0.18, 0.58, 0.76);
	vec3 crest = vec3(0.95, 0.98, 1.0);
	ALBEDO = mix(base, crest, foam);
	ROUGHNESS = 0.18;
	ALPHA = clamp(mix(0.68, 0.96, foam) * edge, 0.0, 1.0);
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("streak_tex", PbrLibrary._noise_tex("wf_streak", 0.08, 4, false, 1.0))
	_cache["waterfall"] = sm
	return sm


static func ocean_material() -> ShaderMaterial:
	if _cache.has("ocean"):
		return _cache["ocean"]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D norm_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 deep_color : source_color = vec4(0.02, 0.17, 0.30, 0.96);
uniform vec4 shallow_color : source_color = vec4(0.09, 0.42, 0.52, 0.88);
uniform float shore_z = 14.0;

varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(wpos.x * 0.14 + TIME * 1.35) * 0.20;
	float w2 = cos(wpos.z * 0.18 - TIME * 1.05) * 0.16;
	VERTEX.y += w1 + w2;
}
void fragment() {
	vec2 uv1 = wpos.xz * 0.045 + vec2(TIME * 0.025, TIME * 0.015);
	vec2 uv2 = wpos.xz * 0.095 - vec2(TIME * 0.020, TIME * 0.032);
	vec3 nblend = normalize(texture(norm_tex, uv1).rgb + texture(norm_tex, uv2).rgb - vec3(0.5, 0.5, 0.0));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.4);
	// Organic broken shoreline surf (no hard straight horizontal white ribbon!)
	float near_north = smoothstep(shore_z - 14.0, shore_z + 2.5, wpos.z);
	float near_south = smoothstep(-36.0, -48.0, wpos.z);
	float shallow = clamp(max(near_north, near_south), 0.0, 1.0);
	float surf_wave = sin(wpos.z * 0.72 + sin(wpos.x * 0.24) * 1.8 - TIME * 2.0) * 0.5 + 0.5;
	float noise_break = nblend.x * 0.65 + nblend.y * 0.35;
	float foam = smoothstep(0.58, 0.88, surf_wave * noise_break * shallow * 1.45);
	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, clamp(shallow * 0.76 + fres * 0.35, 0.0, 1.0));
	ALBEDO = mix(water_col, vec3(0.88, 0.94, 0.97), foam * 0.68);
	NORMAL_MAP = nblend;
	NORMAL_MAP_DEPTH = 0.85;
	METALLIC = 0.14;
	ROUGHNESS = mix(0.08, 0.34, foam);
	SPECULAR = 0.85;
	ALPHA = mix(0.84, 0.97, clamp(fres + foam * 0.2, 0.0, 1.0));
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("norm_tex", PbrLibrary._noise_tex("ocean_ripple_v2", 0.06, 4, true, 1.8))
	_cache["ocean"] = sm
	return sm
