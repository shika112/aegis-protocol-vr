extends Node
## Procedural industrial sci-fi PBR texture, shared material & low-poly primitive factory optimized for Pico 4 90Hz.

var _cache := {}
var _textures := {}
var _low_sphere: SphereMesh
var _unit_box: BoxMesh

func _ready() -> void:
	_low_sphere = SphereMesh.new()
	_low_sphere.radius = 1.0
	_low_sphere.height = 2.0
	_low_sphere.radial_segments = 8
	_low_sphere.rings = 4
	_build_procedural_textures()

func shared_unit_sphere() -> SphereMesh:
	return _low_sphere

func shared_unit_box() -> BoxMesh:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	return _unit_box

func make_low_sphere(radius: float, segs: int = 8, rings_cnt: int = 4) -> SphereMesh:
	var key := "sph_%s_%d_%d" % [str(snapped(radius, 0.001)), segs, rings_cnt]
	if _cache.has(key):
		return _cache[key]
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segs
	sm.rings = rings_cnt
	_cache[key] = sm
	return sm

func _build_procedural_textures() -> void:
	var sz := 256
	var floor_alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var floor_h := PackedFloat32Array()
	floor_h.resize(sz * sz)

	for y in range(sz):
		for x in range(sz):
			var border := (x < 3 or x >= sz - 3 or y < 3 or y >= sz - 3)
			var sub_border := (absi(x - 128) <= 1 or absi(y - 128) <= 1)
			var hex_checker := (((x / 16) + (y / 16)) % 2 == 0)
			var micro_tread := (((x + y) % 8) < 2) and hex_checker
			var base_v := 0.178 if hex_checker else 0.156
			if micro_tread:
				base_v += 0.014
			var h := 0.58 if hex_checker else 0.48

			if border:
				base_v = 0.075
				h = 0.10
			elif sub_border:
				base_v = 0.105
				h = 0.24

			for bx in [18, 110, 146, 238]:
				if absi(x - bx) <= 6:
					for by in [18, 110, 146, 238]:
						if absi(y - by) <= 6:
							var d := Vector2(x - bx, y - by).length()
							if d < 5.2:
								base_v = 0.28 if d < 3.8 else 0.11
								h = 0.88 if d < 3.8 else 0.22

			floor_alb.set_pixel(x, y, Color(base_v * 0.92, base_v * 0.98, base_v * 1.08, 1.0))
			floor_h[y * sz + x] = h

	floor_alb.generate_mipmaps()
	_textures["floor_albedo"] = ImageTexture.create_from_image(floor_alb)
	_textures["floor_normal"] = _height_to_normal_tex(floor_h, sz, 2.4)

	var wall_alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var wall_h := PackedFloat32Array()
	wall_h.resize(sz * sz)
	for y in range(sz):
		for x in range(sz):
			var seam_v := (x < 3 or x >= sz - 3)
			var seam_h := (y < 3 or y >= sz - 3 or absi(y - 64) <= 1 or absi(y - 192) <= 1)
			var rib := (y > 92 and y < 164 and (y % 16 < 5))
			var v := 0.74
			var h := 0.56
			if seam_v or seam_h:
				v = 0.34
				h = 0.10
			elif rib:
				v = 0.63
				h = 0.36
			wall_alb.set_pixel(x, y, Color(v * 0.94, v * 0.97, v * 1.02, 1.0))
			wall_h[y * sz + x] = h

	wall_alb.generate_mipmaps()
	_textures["wall_albedo"] = ImageTexture.create_from_image(wall_alb)
	_textures["wall_normal"] = _height_to_normal_tex(wall_h, sz, 2.6)

	var haz := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var stripe := ((x + y) / 16) % 2 == 0
			if stripe:
				haz.set_pixel(x, y, Color(0.96, 0.58, 0.09, 1.0))
			else:
				haz.set_pixel(x, y, Color(0.09, 0.10, 0.12, 1.0))
	haz.generate_mipmaps()
	_textures["hazard_albedo"] = ImageTexture.create_from_image(haz)

	var gsz := 64
	var gun_h := PackedFloat32Array()
	gun_h.resize(gsz * gsz)
	for y in range(gsz):
		for x in range(gsz):
			var d1 := sin(float(x + y) * 0.785)
			var d2 := sin(float(x - y) * 0.785)
			gun_h[y * gsz + x] = 0.5 + 0.25 * d1 * d2
	_textures["gun_normal"] = _height_to_normal_tex(gun_h, gsz, 1.45)

	var ssz := 128
	var sh_img := Image.create(ssz, ssz, false, Image.FORMAT_RGBA8)
	for y in range(ssz):
		for x in range(ssz):
			var gx := absf(fmod(float(x), 32.0) - 16.0)
			var gy := absf(fmod(float(y + ((x / 32) % 2) * 16), 32.0) - 16.0)
			var edge := maxf(gx, gy * 0.866 + gx * 0.5)
			var alpha := 0.86 if edge > 13.0 else 0.20
			sh_img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	sh_img.generate_mipmaps()
	_textures["shield_grid"] = ImageTexture.create_from_image(sh_img)

func _height_to_normal_tex(heights: PackedFloat32Array, sz: int, strength: float) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var ym := (y - 1 + sz) % sz
		var yp := (y + 1) % sz
		for x in range(sz):
			var xm := (x - 1 + sz) % sz
			var xp := (x + 1) % sz
			var dx := (heights[y * sz + xp] - heights[y * sz + xm]) * strength
			var dy := (heights[yp * sz + x] - heights[ym * sz + x]) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func mat_lab_floor(tint: Color = Color(1, 1, 1, 1), uv_scale: Vector3 = Vector3(12, 12, 1)) -> StandardMaterial3D:
	var key := "floor_" + tint.to_html() + "_" + str(uv_scale)
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = tint
	m.albedo_texture = _textures.get("floor_albedo")
	m.normal_enabled = true
	m.normal_texture = _textures.get("floor_normal")
	m.normal_scale = 0.90
	m.metallic = 0.35
	m.roughness = 0.42
	m.uv1_scale = uv_scale
	_cache[key] = m
	return m

func mat_lab_wall(tint: Color = Color(0.82, 0.86, 0.92), uv_scale: Vector3 = Vector3(4, 2, 1)) -> StandardMaterial3D:
	var key := "wall_" + tint.to_html() + "_" + str(uv_scale)
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = tint
	m.albedo_texture = _textures.get("wall_albedo")
	m.normal_enabled = true
	m.normal_texture = _textures.get("wall_normal")
	m.normal_scale = 0.95
	m.metallic = 0.25
	m.roughness = 0.48
	m.uv1_scale = uv_scale
	_cache[key] = m
	return m

func mat_dark_armor(tint: Color = Color(0.16, 0.19, 0.24)) -> StandardMaterial3D:
	var key := "armor_" + tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = _textures.get("wall_normal")
	m.normal_scale = 0.45
	m.metallic = 0.68
	m.roughness = 0.34
	m.uv1_scale = Vector3(2, 2, 1)
	_cache[key] = m
	return m

func mat_hazard(uv_scale: Vector3 = Vector3(4, 1, 1)) -> StandardMaterial3D:
	var key := "hazard_" + str(uv_scale)
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_texture = _textures.get("hazard_albedo")
	m.metallic = 0.15
	m.roughness = 0.52
	m.uv1_scale = uv_scale
	_cache[key] = m
	return m

func mat_gun_steel() -> StandardMaterial3D:
	if _cache.has("gun_steel"):
		return _cache["gun_steel"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.28, 0.31, 0.36)
	m.metallic = 0.86
	m.roughness = 0.26
	_cache["gun_steel"] = m
	return m

func mat_gun_dark_receiver() -> StandardMaterial3D:
	if _cache.has("gun_receiver"):
		return _cache["gun_receiver"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.12, 0.14, 0.17)
	m.metallic = 0.75
	m.roughness = 0.33
	_cache["gun_receiver"] = m
	return m

func mat_gun_polymer(tint: Color = Color(0.08, 0.09, 0.11)) -> StandardMaterial3D:
	var key := "gun_poly_" + tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = _textures.get("gun_normal")
	m.normal_scale = 0.65
	m.metallic = 0.12
	m.roughness = 0.68
	m.uv1_scale = Vector3(6, 6, 1)
	_cache[key] = m
	return m

func mat_brass() -> StandardMaterial3D:
	if _cache.has("brass"):
		return _cache["brass"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.72, 0.28)
	m.metallic = 0.92
	m.roughness = 0.22
	_cache["brass"] = m
	return m

func mat_neon(color: Color, energy: float = 2.2, render_prio: int = 0) -> StandardMaterial3D:
	var key := "neon_%s_%s_%d" % [color.to_html(), str(snapped(energy, 0.1)), render_prio]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	m.render_priority = render_prio
	_cache[key] = m
	return m

func mat_unshaded(color: Color, transparent: bool = false, render_prio: int = 0, no_depth: bool = false) -> StandardMaterial3D:
	var key := "unsh_%s_%s_%d_%s" % [color.to_html(), str(transparent), render_prio, str(no_depth)]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.no_depth_test = no_depth
	if transparent or color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = render_prio
	_cache[key] = m
	return m

func mat_glass(tint: Color = Color(0.35, 0.72, 0.95, 0.24)) -> StandardMaterial3D:
	var key := "glass_" + tint.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = tint
	m.metallic = 0.25
	m.roughness = 0.08
	# Closed glass cylinders use CULL_BACK to cut transparent pixel overdraw in half on Pico 4!
	m.cull_mode = BaseMaterial3D.CULL_BACK
	_cache[key] = m
	return m

func mat_energy_shield(color: Color = Color(0.15, 0.78, 1.0, 0.65)) -> StandardMaterial3D:
	var key := "eshield_" + color.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	m.albedo_texture = _textures.get("shield_grid")
	m.emission_enabled = true
	m.emission = Color(color.r, color.g, color.b, 1.0)
	m.emission_energy_multiplier = 1.65
	m.uv1_scale = Vector3(4, 6, 1)
	_cache[key] = m
	return m
