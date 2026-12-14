class_name DharmaBackdrop
extends Control

## Animated Mythology Backdrop: Midnight Indigo gradient, vignette, translucent lotus mandala,
## diagonal gold light sweep & subtle drifting ember particles (zero-cost in headless).

const _PAL := preload("res://scripts/ui/dharma_palette.gd")

var _phase := 0.0
var _sweep_x := -0.4
var _canvas: Control
var _particles: GPUParticles2D


class _MandalaCanvas extends Control:
	var owner_bg: DharmaBackdrop

	func _draw() -> void:
		if owner_bg == null or size.x < 10.0 or size.y < 10.0:
			return
		# Subtle lotus-mandala sacred geometry centered quietly behind panels
		var c := Vector2(size.x * 0.52, size.y * 0.50)
		var base_r := minf(size.x, size.y) * 0.38
		var rot := owner_bg._phase * 0.045
		var ring_col := Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.055)
		draw_arc(c, base_r, 0.0, TAU, 72, ring_col, 1.5, true)
		draw_arc(c, base_r * 0.72, 0.0, TAU, 64, Color(_PAL.SAFFRON.r, _PAL.SAFFRON.g, _PAL.SAFFRON.b, 0.045), 1.2, true)
		draw_arc(c, base_r * 1.18, 0.0, TAU, 80, Color(_PAL.RIVER_TEAL.r, _PAL.RIVER_TEAL.g, _PAL.RIVER_TEAL.b, 0.04), 1.0, true)
		for i in range(16):
			var a := rot + float(i) * (TAU / 16.0)
			var p1 := c + Vector2(cos(a), sin(a)) * (base_r * 0.35)
			var p2 := c + Vector2(cos(a), sin(a)) * base_r
			draw_line(p1, p2, Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.04), 1.0, true)
			var pa := a + 0.14
			var pb := a - 0.14
			var tip := c + Vector2(cos(a), sin(a)) * (base_r * 0.94)
			draw_line(c + Vector2(cos(pa), sin(pa)) * (base_r * 0.72), tip, ring_col, 1.0, true)
			draw_line(c + Vector2(cos(pb), sin(pb)) * (base_r * 0.72), tip, ring_col, 1.0, true)

		# Diagonal soft gold light sweep
		var sx := owner_bg._sweep_x * size.x
		var sw := size.x * 0.22
		var poly := PackedVector2Array([
			Vector2(sx, 0),
			Vector2(sx + sw, 0),
			Vector2(sx + sw - size.y * 0.35, size.y),
			Vector2(sx - size.y * 0.35, size.y),
		])
		draw_colored_polygon(poly, Color(_PAL.SAFFRON.r, _PAL.SAFFRON.g, _PAL.SAFFRON.b, 0.025))

		# Edge vignette darkening
		var vig := Color(0.02, 0.03, 0.08, 0.42)
		draw_rect(Rect2(0, 0, size.x, 42), vig, true)
		draw_rect(Rect2(0, size.y - 48, size.x, 48), vig, true)
		draw_rect(Rect2(0, 0, 44, size.y), Color(0.02, 0.03, 0.08, 0.30), true)
		draw_rect(Rect2(size.x - 44, 0, 44, size.y), Color(0.02, 0.03, 0.08, 0.30), true)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true

	# Deep midnight indigo vertical gradient
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	grad.colors = PackedColorArray([_PAL.INDIGO_DEEP, _PAL.INDIGO_MID, Color(0.035, 0.048, 0.125, 1.0)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.15, 0.0)
	gtex.fill_to = Vector2(0.85, 1.0)
	var tr := TextureRect.new()
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.texture = gtex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)

	_canvas = _MandalaCanvas.new()
	_canvas.owner_bg = self
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)

	if DisplayServer.get_name() != "headless":
		_spawn_embers()


func _spawn_embers() -> void:
	_particles = GPUParticles2D.new()
	_particles.amount = 22
	_particles.lifetime = 6.5
	_particles.preprocess = 2.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(960.0, 540.0, 0.0)
	pm.direction = Vector3(0.18, -1.0, 0.0)
	pm.spread = 22.0
	pm.initial_velocity_min = 12.0
	pm.initial_velocity_max = 32.0
	pm.gravity = Vector3(0.0, -4.0, 0.0)
	pm.scale_min = 1.6
	pm.scale_max = 3.8
	var cgrad := Gradient.new()
	cgrad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	cgrad.colors = PackedColorArray([
		Color(_PAL.GOLD_BRIGHT.r, _PAL.GOLD_BRIGHT.g, _PAL.GOLD_BRIGHT.b, 0.0),
		Color(_PAL.SAFFRON.r, _PAL.SAFFRON.g, _PAL.SAFFRON.b, 0.42),
		Color(_PAL.GOLD.r, _PAL.GOLD.g, _PAL.GOLD.b, 0.0),
	])
	var ctex := GradientTexture1D.new()
	ctex.gradient = cgrad
	pm.color_ramp = ctex
	_particles.process_material = pm
	# Tiny soft radial ember dot texture
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	for py in range(8):
		for px in range(8):
			var d := Vector2(px - 3.5, py - 3.5).length() / 3.8
			var a := clampf(1.0 - d * d, 0.0, 1.0)
			img.set_pixel(px, py, Color(1.0, 0.85, 0.42, a))
	_particles.texture = ImageTexture.create_from_image(img)
	_particles.position = Vector2(960.0, 540.0)
	add_child(_particles)


func _process(delta: float) -> void:
	_phase += delta
	_sweep_x += delta * 0.09
	if _sweep_x > 1.55:
		_sweep_x = -0.45
	if _canvas != null:
		_canvas.queue_redraw()
	if _particles != null:
		_particles.position = size * 0.5
