class_name Util


static func mat(c: Color, emis: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emis
	return m


static func _add(parent: Node, mesh: Mesh, pos: Vector3, c: Color, shape: Shape3D, emis: float, custom_mat: Material = null) -> Node3D:
	var holder: Node3D
	if shape != null:
		holder = StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = shape
		holder.add_child(cs)
	else:
		holder = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = custom_mat if custom_mat != null else mat(c, emis)
	holder.add_child(mi)
	holder.position = pos
	parent.add_child(holder)
	return holder


static func box(parent: Node, pos: Vector3, size: Vector3, c: Color, solid: bool = true, emis: float = 0.0, custom_mat: Material = null) -> Node3D:
	var m := BoxMesh.new()
	m.size = size
	var s: Shape3D = null
	if solid:
		var b := BoxShape3D.new()
		b.size = size
		s = b
	return _add(parent, m, pos, c, s, emis, custom_mat)


static func cyl(parent: Node, pos: Vector3, radius: float, height: float, c: Color, solid: bool = true, emis: float = 0.0, taper: float = 1.0, custom_mat: Material = null) -> Node3D:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius * taper
	m.height = height
	var s: Shape3D = null
	if solid:
		var cs := CylinderShape3D.new()
		cs.radius = radius
		cs.height = height
		s = cs
	return _add(parent, m, pos, c, s, emis, custom_mat)


static func sphere(parent: Node, pos: Vector3, r: float, c: Color, emis: float = 0.0, custom_mat: Material = null) -> Node3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	return _add(parent, m, pos, c, null, emis, custom_mat)


static func person(parent: Node, pos: Vector3, body_c: Color, label_text: String) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var bm := CapsuleMesh.new()
	bm.radius = 0.4
	bm.height = 1.7
	var bi := MeshInstance3D.new()
	bi.mesh = bm
	bi.material_override = mat(body_c)
	bi.position.y = 0.85
	n.add_child(bi)
	sphere(n, Vector3(0, 2.0, 0), 0.28, Color(0.87, 0.66, 0.48))
	if label_text != "":
		var l := Label3D.new()
		l.text = label_text
		l.position.y = 2.7
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 48
		l.outline_size = 14
		n.add_child(l)
	return n


static func tree(parent: Node, pos: Vector3, crown: Color) -> void:
	cyl(parent, pos + Vector3(0, 1.5, 0), 0.4, 3.0, Color(0.4, 0.26, 0.12), true, 0.0, 0.78, PbrLibrary.palm_bark())
	sphere(parent, pos + Vector3(0, 4.2, 0), 2.4, crown, 0.0, PbrLibrary.foliage(crown))


static func environment(parent: Node, top: Color, horizon: Color, ambient: float = 0.6, sun_col: Color = Color(1, 0.95, 0.85), fog_density: float = 0.0020) -> void:
	var sky := Sky.new()
	var hdr_path := "res://assets/environments/sky/sunflowers_puresky_2k.hdr"
	if ResourceLoader.exists(hdr_path):
		var sh := Shader.new()
		sh.code = """shader_type sky;
uniform sampler2D source_panorama : filter_linear, source_color, hint_default_black;
uniform vec4 mood_top : source_color = vec4(0.28, 0.50, 0.80, 1.0);
uniform vec4 mood_horizon : source_color = vec4(0.90, 0.78, 0.56, 1.0);
uniform float mood_mix : hint_range(0.0, 1.0) = 0.30;
uniform float energy_mult : hint_range(0.1, 2.0) = 0.78;
void sky() {
	vec3 dir = normalize(EYEDIR);
	float u = atan(dir.z, dir.x) / (2.0 * PI) + 0.5;
	float v = acos(clamp(dir.y, -1.0, 1.0)) / PI;
	vec3 pano = texture(source_panorama, vec2(u, v)).rgb * energy_mult;
	float h_mix = clamp(pow(clamp(dir.y, 0.0, 1.0), 0.52), 0.0, 1.0);
	vec3 grad = mix(mood_horizon.rgb, mood_top.rgb, h_mix);
	float hor_band = exp(-max(dir.y, 0.0) * 6.5) * 0.14;
	vec3 col = mix(pano, grad, mood_mix);
	col += mood_horizon.rgb * hor_band;
	COLOR = col;
}"""
		var smat := ShaderMaterial.new()
		smat.shader = sh
		smat.set_shader_parameter("source_panorama", load(hdr_path))
		smat.set_shader_parameter("mood_top", top)
		smat.set_shader_parameter("mood_horizon", horizon)
		smat.set_shader_parameter("mood_mix", 0.30 if top.b >= top.r else 0.58)
		smat.set_shader_parameter("energy_mult", 0.78 if sun_col.g > 0.78 else 0.56)
		sky.sky_material = smat
	else:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = top
		sky_mat.sky_horizon_color = horizon
		sky_mat.sky_curve = 0.08
		sky_mat.ground_horizon_color = horizon
		sky_mat.ground_bottom_color = horizon.darkened(0.45)
		sky_mat.ground_curve = 0.04
		sky_mat.sun_angle_max = 28.0
		sky_mat.sun_curve = 0.06
		sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = ambient
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.30
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = horizon.lerp(Color(0.76, 0.83, 0.92), 0.38)
	env.fog_density = minf(fog_density, 0.0020)
	env.fog_aerial_perspective = 0.34
	env.fog_sun_scatter = 0.18
	env.fog_sky_affect = 0.10
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.09
	env.adjustment_saturation = 1.05
	var gfx := parent.get_node_or_null("/root/Graphics")
	if gfx != null and gfx.has_method("apply_to_environment"):
		gfx.apply_to_environment(env)
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "MainSunLight"
	sun.light_color = sun_col
	sun.light_energy = 1.50
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.48
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_pancake_size = 20.0
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 1.25
	sun.directional_shadow_max_distance = 190.0
	sun.rotation_degrees = Vector3(-33, -38, 0)
	parent.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.light_color = top.lightened(0.28)
	fill.light_energy = 0.14
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-32, 145, 0)
	parent.add_child(fill)
	var probe := ReflectionProbe.new()
	probe.size = Vector3(180, 60, 180)
	probe.position = Vector3(0, 15, 0)
	probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	parent.add_child(probe)
