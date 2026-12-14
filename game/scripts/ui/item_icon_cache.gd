class_name ItemIconCache
extends Node

## In-Engine Wargear Icon Generator & Disk Cache (`user://icon_cache/<id>_v2.png`).
## Renders 3D SubViewport previews of weapons/crowns/armour/ornaments/relics/outfits
## under fixed three-point lighting in real GPU runs, and draws crisp 96x96 procedural
## `PLACEHOLDER_icon_<cat>` glyphs cleanly for consumables or headless verification.

const CACHE_DIR := "user://icon_cache"
const ICON_SIZE := 96
const _PAL := preload("res://scripts/ui/dharma_palette.gd")

static var _mem_cache: Dictionary = {}


static func get_icon_sync_or_placeholder(item: Dictionary) -> Texture2D:
	var iid := str(item.get("id", ""))
	if iid == "":
		return null
	if _mem_cache.has(iid):
		return _mem_cache[iid] as Texture2D

	var cache_path := "%s/%s_v2.png" % [CACHE_DIR, iid]
	if FileAccess.file_exists(cache_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(cache_path))
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_mem_cache[iid] = tex
			return tex

	var proc_tex := _draw_procedural_icon(item)
	_mem_cache[iid] = proc_tex
	return proc_tex


static func ensure_icon_rendered_async(host: Node, item: Dictionary, on_ready: Callable) -> void:
	var iid := str(item.get("id", ""))
	if iid == "":
		return
	var cache_path := "%s/%s_v2.png" % [CACHE_DIR, iid]
	if FileAccess.file_exists(cache_path):
		var tex := get_icon_sync_or_placeholder(item)
		if on_ready.is_valid():
			on_ready.call(tex)
		return

	var vis: Dictionary = item.get("visual", {})
	var mesh_kind := str(vis.get("mesh_kind", ""))
	if DisplayServer.get_name() == "headless" or mesh_kind == "none":
		var ptex := get_icon_sync_or_placeholder(item)
		if mesh_kind == "none":
			_save_tex_to_cache(cache_path, ptex)
		if on_ready.is_valid():
			on_ready.call(ptex)
		return

	# Live GPU SubViewport Capture (96x96 fixed lighting 3D asset preview)
	var sv := SubViewport.new()
	sv.size = Vector2i(ICON_SIZE, ICON_SIZE)
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.msaa_3d = Viewport.MSAA_4X
	host.add_child(sv)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.65, 0.72)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	sv.add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.94, 0.82)
	key.light_energy = 2.0
	key.position = Vector3(2.2, 2.8, 3.0)
	sv.add_child(key)
	key.look_at(Vector3.ZERO, Vector3.UP)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.95, 0.78, 0.36)
	rim.light_energy = 1.4
	rim.position = Vector3(-2.0, 1.5, -2.5)
	sv.add_child(rim)
	rim.look_at(Vector3.ZERO, Vector3.UP)

	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.position = Vector3(0.32, 0.24, 1.42)
	sv.add_child(cam)
	cam.look_at(Vector3.ZERO, Vector3.UP)
	cam.current = true

	var prop := _build_3d_preview_mesh(item)
	sv.add_child(prop)

	await host.get_tree().process_frame
	await host.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	sv.queue_free()

	if img != null and not img.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
		img.save_png(ProjectSettings.globalize_path(cache_path))
		var tex := ImageTexture.create_from_image(img)
		_mem_cache[iid] = tex
		if on_ready.is_valid():
			on_ready.call(tex)
	else:
		var fallback := get_icon_sync_or_placeholder(item)
		if on_ready.is_valid():
			on_ready.call(fallback)


static func _save_tex_to_cache(cache_path: String, tex: Texture2D) -> void:
	if tex == null:
		return
	var img := tex.get_image()
	if img != null and not img.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
		img.save_png(ProjectSettings.globalize_path(cache_path))


static func _mat(albedo: Color, metallic: float = 0.7, rough: float = 0.25, glow: Color = Color.BLACK, g_str: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = rough
	if g_str > 0.05:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = g_str
	return m


static func _build_3d_preview_mesh(item: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.rotation_degrees = Vector3(8.0, -24.0, 10.0)
	var slot := str(item.get("slot", "weapon"))
	var vis: Dictionary = item.get("visual", {})

	match slot:
		"outfit":
			var c_cloth: Color = vis.get("cloth_color", _PAL.SAFFRON)
			var c_trim: Color = vis.get("trim_color", _PAL.GOLD)
			var rgh := float(vis.get("cloth_roughness", 0.65))
			var torso := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.22
			bm.bottom_radius = 0.30
			bm.height = 0.56
			torso.mesh = bm
			torso.material_override = _mat(c_cloth, 0.06, rgh)
			root.add_child(torso)
			var sash := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.11, 0.62, 0.44)
			sash.mesh = sm
			sash.rotation_degrees = Vector3(0, 0, -22.0)
			sash.material_override = _mat(c_trim, 0.78, 0.28)
			root.add_child(sash)
		"armour":
			var pc: Color = vis.get("primary_color", _PAL.GOLD)
			var met := float(vis.get("metallic", 0.88))
			var rgh := float(vis.get("roughness", 0.26))
			var chest := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.42, 0.46, 0.24)
			chest.mesh = cm
			chest.material_override = _mat(pc, met, rgh)
			root.add_child(chest)
			for sgn in [-1.0, 1.0]:
				var pdr := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.16
				sp.height = 0.22
				pdr.mesh = sp
				pdr.position = Vector3(sgn * 0.26, 0.18, 0.0)
				pdr.material_override = _mat(pc.lightened(0.12), met, rgh)
				root.add_child(pdr)
		"crown":
			var cc: Color = vis.get("color", _PAL.GOLD)
			var gc: Color = vis.get("gem_color", _PAL.VERMILION)
			var band := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.26
			bm.bottom_radius = 0.28
			bm.height = 0.16
			band.mesh = bm
			band.position.y = -0.08
			band.material_override = _mat(cc, 0.94, 0.20)
			root.add_child(band)
			var spire := MeshInstance3D.new()
			var spm := CylinderMesh.new()
			spm.top_radius = 0.03
			spm.bottom_radius = 0.12
			spm.height = 0.34
			spire.mesh = spm
			spire.position.y = 0.12
			spire.material_override = _mat(cc, 0.94, 0.20)
			root.add_child(spire)
			var gem := MeshInstance3D.new()
			var gm := SphereMesh.new()
			gm.radius = 0.075
			gm.height = 0.15
			gem.mesh = gm
			gem.position = Vector3(0.0, -0.04, 0.27)
			gem.material_override = _mat(gc, 0.25, 0.10, gc, 0.85)
			root.add_child(gem)
		"weapon":
			var wc: Color = vis.get("color", _PAL.GOLD)
			var glow: Color = vis.get("glow_color", wc)
			var ge := float(vis.get("glow_strength", 0.4))
			var wk := str(vis.get("mesh_kind", "kodanda_bow"))
			if wk == "suvarna_gada":
				var shaft := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.03
				cyl.bottom_radius = 0.025
				cyl.height = 0.65
				shaft.mesh = cyl
				shaft.position.y = -0.10
				shaft.material_override = _mat(Color(0.32, 0.18, 0.08), 0.2, 0.5)
				root.add_child(shaft)
				var orb := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.19
				sp.height = 0.34
				orb.mesh = sp
				orb.position.y = 0.20
				orb.material_override = _mat(wc, 0.94, 0.20, glow, ge)
				root.add_child(orb)
			elif wk == "chandrahas_sword":
				var grip := MeshInstance3D.new()
				var gc := CylinderMesh.new()
				gc.top_radius = 0.03
				gc.bottom_radius = 0.03
				gc.height = 0.20
				grip.mesh = gc
				grip.position.y = -0.25
				grip.material_override = _mat(_PAL.GOLD, 0.88, 0.25)
				root.add_child(grip)
				var blade := MeshInstance3D.new()
				var bx := BoxMesh.new()
				bx.size = Vector3(0.06, 0.62, 0.02)
				blade.mesh = bx
				blade.position.y = 0.12
				blade.material_override = _mat(wc, 0.96, 0.16, glow, ge)
				root.add_child(blade)
			elif "quiver" in wk or "agni" in str(item.get("id", "")):
				# Embossed Quiver + Feathered Astra Arrows
				var qbody := MeshInstance3D.new()
				var qm := CylinderMesh.new()
				qm.top_radius = 0.11
				qm.bottom_radius = 0.085
				qm.height = 0.48
				qbody.mesh = qm
				qbody.rotation_degrees = Vector3(0, 0, -18)
				qbody.material_override = _mat(Color(0.38, 0.16, 0.08), 0.35, 0.48, glow, ge * 0.4)
				root.add_child(qbody)
				for idx in [-1, 0, 1]:
					var ash := MeshInstance3D.new()
					var am := CylinderMesh.new()
					am.top_radius = 0.015
					am.bottom_radius = 0.015
					am.height = 0.56
					ash.mesh = am
					ash.position = Vector3(float(idx) * 0.045 - 0.04, 0.14, 0.0)
					ash.rotation_degrees = Vector3(0, 0, -18 + float(idx) * 6.0)
					ash.material_override = _mat(wc, 0.9, 0.2, glow, ge)
					root.add_child(ash)
			else:
				# Curved Traditional Bow Arc + Glowing String + Arrow
				for seg in range(7):
					var frac := float(seg) / 6.0
					var ang := lerpf(-1.18, 1.18, frac)
					var next_a := ang
					var limb := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 0.024
					cm.bottom_radius = 0.028
					cm.height = 0.15
					limb.mesh = cm
					limb.position = Vector3(cos(ang) * 0.26 - 0.12, sin(ang) * 0.34, 0.0)
					limb.rotation_degrees = Vector3(0, 0, rad_to_deg(next_a))
					limb.material_override = _mat(wc, 0.88, 0.22, glow, ge)
					root.add_child(limb)
				var string_l := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.014, 0.62, 0.014)
				string_l.mesh = bm
				string_l.position.x = -0.02
				string_l.material_override = _mat(Color(0.96, 0.92, 0.78), 0.1, 0.4, glow, 0.35)
				root.add_child(string_l)
				var arr := MeshInstance3D.new()
				var acm := CylinderMesh.new()
				acm.top_radius = 0.012
				acm.bottom_radius = 0.012
				acm.height = 0.56
				arr.mesh = acm
				arr.rotation_degrees = Vector3(0, 0, -90)
				arr.position = Vector3(0.06, 0.0, 0.02)
				arr.material_override = _mat(_PAL.GOLD_BRIGHT, 0.92, 0.20, glow, ge)
				root.add_child(arr)
		"accessory":
			var ac: Color = vis.get("color", _PAL.GOLD)
			var gc: Color = vis.get("gem_color", _PAL.PARCHMENT)
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.22
			tm.outer_radius = 0.28
			ring.mesh = tm
			ring.rotation_degrees = Vector3(62, 0, 0)
			ring.material_override = _mat(ac, 0.9, 0.22)
			root.add_child(ring)
			var center_gem := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.095
			sp.height = 0.19
			center_gem.mesh = sp
			center_gem.position = Vector3(0, -0.14, 0.18)
			center_gem.material_override = _mat(gc, 0.25, 0.12, gc, 0.65)
			root.add_child(center_gem)
		_:
			# Relic Sun-Halo / Aura emblem
			var rc: Color = vis.get("color", _PAL.GOLD)
			var gc: Color = vis.get("gem_color", _PAL.SAFFRON)
			var halo := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.27
			tm.outer_radius = 0.33
			halo.mesh = tm
			halo.material_override = _mat(rc, 0.92, 0.20, gc, 0.75)
			root.add_child(halo)
			var core := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.11
			sp.height = 0.22
			core.mesh = sp
			core.material_override = _mat(gc, 0.3, 0.15, gc, 0.95)
			root.add_child(core)
	return root


static func _draw_procedural_icon(item: Dictionary) -> Texture2D:
	# [PLACEHOLDER_icon_<category>] Clean anti-aliased vector glyph fallback
	var img := Image.create(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var spec: Dictionary = _PAL.get_rarity_spec(str(item.get("rarity", "Common")))
	var base_col: Color = spec["color"]
	var accent: Color = _PAL.GOLD_BRIGHT
	var vis: Dictionary = item.get("visual", {})
	if vis.has("cloth_color"):
		base_col = vis["cloth_color"]
	elif vis.has("color"):
		base_col = vis["color"]
	elif vis.has("primary_color"):
		base_col = vis["primary_color"]
	var slot := str(item.get("slot", "weapon"))

	# Draw soft glowing medallion disk + category silhouette
	var center := Vector2(ICON_SIZE * 0.5, ICON_SIZE * 0.5)
	for py in range(ICON_SIZE):
		for px in range(ICON_SIZE):
			var p := Vector2(px, py)
			var d := p.distance_to(center)
			var col := Color(0, 0, 0, 0)
			if d < 38.0 and d > 34.0:
				col = Color(accent.r, accent.g, accent.b, 0.55)
			elif d <= 34.0:
				var glow := clampf(1.0 - (d / 34.0), 0.0, 1.0)
				col = Color(base_col.r, base_col.g, base_col.b, 0.16 * glow)

			# Crisp geometric silhouette per slot category
			var rel := p - center
			match slot:
				"weapon":
					if absf(rel.length() - 22.0) < 3.5 and rel.x > -8.0:
						col = base_col
					elif absf(rel.x + 8.0) < 1.8 and absf(rel.y) < 22.0:
						col = _PAL.PARCHMENT
				"crown":
					if rel.y > 4.0 and rel.y < 14.0 and absf(rel.x) < 20.0:
						col = base_col
					elif rel.y <= 4.0 and rel.y > -18.0 and (absf(rel.x) < 5.0 - rel.y * 0.15 or absf(absf(rel.x) - 14.0) < 3.5):
						col = accent
				"armour":
					if absf(rel.x) < 18.0 - maxf(0.0, rel.y) * 0.35 and rel.y > -16.0 and rel.y < 20.0:
						col = base_col
				"outfit":
					if absf(rel.x) < 12.0 + maxf(0.0, rel.y) * 0.35 and absf(rel.y) < 22.0:
						col = base_col
					if absf(rel.x * 0.7 - rel.y * 0.5) < 3.5 and absf(rel.y) < 20.0:
						col = accent
				"accessory":
					if absf(rel.length() - 16.0) < 3.5:
						col = base_col
					if Vector2(rel.x, rel.y - 16.0).length() < 5.5:
						col = _PAL.RIVER_TEAL
				"relic":
					if absf(rel.length() - 20.0) < 3.0 or rel.length() < 7.0:
						col = accent
				_:
					# Consumable Elixir Flask / Lotus leaf
					if Vector2(rel.x, rel.y - 5.0).length() < 15.0 or (absf(rel.x) < 5.0 and rel.y > -20.0 and rel.y <= 0.0):
						col = _PAL.RIVER_TEAL if "somarasa" in str(item.get("id", "")) else _PAL.SAFFRON
					if absf(rel.x) < 7.0 and rel.y > -22.0 and rel.y < -17.0:
						col = _PAL.GOLD
			if col.a > 0.0:
				img.set_pixel(px, py, col)
	return ImageTexture.create_from_image(img)
