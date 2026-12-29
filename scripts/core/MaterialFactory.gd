extends Node
## Procedural industrial sci-fi PBR texture & material factory optimized for Pico 4 GL Compatibility.

var _cache := {}
var _textures := {}

func _ready() -> void:
	_build_procedural_textures()

func _build_procedural_textures() -> void:
	# 1. Lab Floor Grid + Normal Map (128x128 seamless industrial tiles with bolts)
	var sz := 128
	var floor_alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var floor_h := PackedFloat32Array()
	floor_h.resize(sz * sz)

	for y in range(sz):
		for x in range(sz):
			var border := (x < 2 or x >= sz - 2 or y < 2 or y >= sz - 2)
			var sub_border := (x == 64 or y == 64)
			var hex_checker := (((x / 8) + (y / 8)) % 2 == 0)
			var base_v := 0.17 if hex_checker else 0.155
			var h := 0.55 if hex_checker else 0.48

			if border:
				base_v = 0.08
				h = 0.12
			elif sub_border:
				base_v = 0.11
				h = 0.25

			# Corner bolts
			for bx in [10, 54, 74, 118]:
				for by in [10, 54, 74, 118]:
					var d := Vector2(x - bx, y - by).length()
					if d < 3.2:
						base_v = 0.26
						h = 0.85

			floor_alb.set_pixel(x, y, Color(base_v * 0.92, base_v * 0.98, base_v * 1.08, 1.0))
			floor_h[y * sz + x] = h

	floor_alb.generate_mipmaps()
	_textures["floor_albedo"] = ImageTexture.create_from_image(floor_alb)
	_textures["floor_normal"] = _height_to_normal_tex(floor_h, sz, 2.2)

	# 2. Modular Lab Wall Panel + Normal Map
	var wall_alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var wall_h := PackedFloat32Array()
	wall_h.resize(sz * sz)
	for y in range(sz):
		for x in range(sz):
			var seam_v := (x < 2 or x >= sz - 2)
			var seam_h := (y < 2 or y >= sz - 2 or y == 32 or y == 96)
			var rib := (y > 46 and y < 82 and (y % 8 < 3))
			var v := 0.72
			var h := 0.55
			if seam_v or seam_h:
				v = 0.36
				h = 0.12
			elif rib:
				v = 0.64
				h = 0.38
			wall_alb.set_pixel(x, y, Color(v * 0.94, v * 0.97, v * 1.02, 1.0))
			wall_h[y * sz + x] = h

	wall_alb.generate_mipmaps()
	_textures["wall_albedo"] = ImageTexture.create_from_image(wall_alb)
	_textures["wall_normal"] = _height_to_normal_tex(wall_h, sz, 2.4)

	# 3. Industrial Hazard Diagonal Stripes
	var haz := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var stripe := ((x + y) / 8) % 2 == 0
			if stripe:
				haz.set_pixel(x, y, Color(0.95, 0.58, 0.10, 1.0))
			else:
				haz.set_pixel(x, y, Color(0.10, 0.11, 0.13, 1.0))
	haz.generate_mipmaps()
	_textures["hazard_albedo"] = ImageTexture.create_from_image(haz)

	# 4. Knurled Gun Polymer / Brushed Metal Micro-Normal
	var gsz := 64
	var gun_h := PackedFloat32Array()
	gun_h.resize(gsz * gsz)
	for y in range(gsz):
		for x in range(gsz):
			var d1 := sin(float(x + y) * 0.785)
			var d2 := sin(float(x - y) * 0.785)
			gun_h[y * gsz + x] = 0.5 + 0.25 * d1 * d2
	_textures["gun_normal"] = _height_to_normal_tex(gun_h, gsz, 1.35)

	# 5. Hexagonal Energy Shield Grid
	var ssz := 64
	var sh_img := Image.create(ssz, ssz, false, Image.FORMAT_RGBA8)
	for y in range(ssz):
		for x in range(ssz):
			var gx := absf(fmod(float(x), 16.0) - 8.0)
			var gy := absf(fmod(float(y + ((x / 16) % 2) * 8), 16.0) - 8.0)
			var edge := maxf(gx, gy * 0.866 + gx * 0.5)
			var alpha := 0.82 if edge > 6.3 else 0.22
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
	m.albedo_color = tint
	m.albedo_texture = _textures.get("floor_albedo")
	m.normal_enabled = true
	m.normal_texture = _textures.get("floor_normal")
	m.normal_scale = 0.85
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
	m.albedo_color = tint
	m.albedo_texture = _textures.get("wall_albedo")
	m.normal_enabled = true
	m.normal_texture = _textures.get("wall_normal")
	m.normal_scale = 0.9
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

func mat_neon(color: Color, energy: float = 2.2) -> StandardMaterial3D:
	var key := "neon_" + color.to_html() + "_" + str(snapped(energy, 0.1))
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.2
	_cache[key] = m
	return m

func mat_unshaded(color: Color, transparent: bool = false) -> StandardMaterial3D:
	var key := "unshaded_" + color.to_html() + "_" + str(transparent)
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if transparent or color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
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
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache[key] = m
	return m

func mat_energy_shield(color: Color = Color(0.15, 0.78, 1.0, 0.65)) -> StandardMaterial3D:
	var key := "eshield_" + color.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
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
