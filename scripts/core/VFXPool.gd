extends Node
## Zero-GC pooled visual effects manager tuned for 72Hz/90Hz standalone Pico 4 performance.

var _font: Font

# Pooled Tracers
class TracerItem:
	var node: MeshInstance3D
	var mat: StandardMaterial3D
	var life: float = 0.0
	var max_life: float = 0.075

# Pooled Brass Casings (lightweight kinematic bounce, zero RigidBody solver overhead)
class CasingItem:
	var node: MeshInstance3D
	var vel: Vector3
	var ang_vel: Vector3
	var life: float = 0.0
	var bounced: bool = false

# Pooled Spark/Shard Bursts
class SparkParticle:
	var node: MeshInstance3D
	var vel: Vector3
	var life: float = 0.0
	var max_life: float = 0.35

# Pooled Floating 3D Damage Labels
class DamageLabelItem:
	var node: Label3D
	var vel: Vector3
	var life: float = 0.0
	var max_life: float = 0.65

# Pooled Shockwave Spheres
class ShockwaveItem:
	var node: MeshInstance3D
	var mat: StandardMaterial3D
	var life: float = 0.0
	var max_life: float = 0.35
	var max_radius: float = 4.0
	var base_color: Color = Color.ORANGE

var _tracers: Array[TracerItem] = []
var _tracer_idx: int = 0

var _casings: Array[CasingItem] = []
var _casing_idx: int = 0

var _sparks: Array[SparkParticle] = []
var _spark_idx: int = 0

var _labels: Array[DamageLabelItem] = []
var _label_idx: int = 0

var _shockwaves: Array[ShockwaveItem] = []
var _shockwave_idx: int = 0

var _container: Node3D

func _ready() -> void:
	_font = load("res://assets/fonts/NotoSansSC-Bold.ttf") as Font
	_container = Node3D.new()
	_container.name = "VFXPoolContainer"
	add_child(_container)
	_build_pools()

func _build_pools() -> void:
	# 1. Tracers (unit Z=1 box scaled per shot)
	var tracer_mesh := BoxMesh.new()
	tracer_mesh.size = Vector3(0.014, 0.014, 1.0)
	for i in range(44):
		var item := TracerItem.new()
		item.mat = StandardMaterial3D.new()
		item.mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		item.mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		item.mat.albedo_color = Color(1.0, 0.78, 0.32, 0.9)
		item.node = MeshInstance3D.new()
		item.node.mesh = tracer_mesh
		item.node.material_override = item.mat
		item.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.node.visible = false
		_container.add_child(item.node)
		_tracers.append(item)

	# 2. Brass Shell Casings
	var casing_mesh := CylinderMesh.new()
	casing_mesh.top_radius = 0.0055
	casing_mesh.bottom_radius = 0.006
	casing_mesh.height = 0.024
	casing_mesh.radial_segments = 6
	var brass_mat := MaterialFactory.mat_brass()
	for i in range(28):
		var c := CasingItem.new()
		c.node = MeshInstance3D.new()
		c.node.mesh = casing_mesh
		c.node.material_override = brass_mat
		c.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.node.visible = false
		_container.add_child(c.node)
		_casings.append(c)

	# 3. Sparks & Armor Shards
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.028, 0.028, 0.075)
	for i in range(72):
		var sp := SparkParticle.new()
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_color = Color(1.0, 0.75, 0.25)
		sp.node = MeshInstance3D.new()
		sp.node.mesh = spark_mesh
		sp.node.material_override = smat
		sp.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.node.visible = false
		_container.add_child(sp.node)
		_sparks.append(sp)

	# 4. Floating 3D Damage Labels
	for i in range(28):
		var dl := DamageLabelItem.new()
		dl.node = Label3D.new()
		if _font:
			dl.node.font = _font
		dl.node.font_size = 42
		dl.node.outline_size = 10
		dl.node.pixel_size = 0.0032
		dl.node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dl.node.no_depth_test = true
		dl.node.visible = false
		_container.add_child(dl.node)
		_labels.append(dl)

	# 5. Expanding Shockwaves / Explosions
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = 1.0
	sphere_mesh.height = 2.0
	sphere_mesh.radial_segments = 16
	sphere_mesh.rings = 8
	for i in range(14):
		var sw := ShockwaveItem.new()
		sw.mat = StandardMaterial3D.new()
		sw.mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sw.mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sw.mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		sw.node = MeshInstance3D.new()
		sw.node.mesh = sphere_mesh
		sw.node.material_override = sw.mat
		sw.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sw.node.visible = false
		_container.add_child(sw.node)
		_shockwaves.append(sw)

func _process(delta: float) -> void:
	for tr in _tracers:
		if tr.life > 0.0:
			tr.life -= delta
			if tr.life <= 0.0:
				tr.node.visible = false
			else:
				var ratio := tr.life / tr.max_life
				tr.mat.albedo_color.a = ratio * 0.92
				tr.node.scale.x = ratio
				tr.node.scale.y = ratio

	for c in _casings:
		if c.life > 0.0:
			c.life -= delta
			if c.life <= 0.0:
				c.node.visible = false
			else:
				c.vel.y -= 9.8 * delta
				c.node.global_position += c.vel * delta
				c.node.rotation += c.ang_vel * delta
				if not c.bounced and c.node.global_position.y <= 0.02:
					c.node.global_position.y = 0.02
					c.vel.y = absf(c.vel.y) * 0.38
					c.vel.x *= 0.6
					c.vel.z *= 0.6
					c.bounced = true
					AudioManager.play_3d("casing_drop", c.node.global_position, -10.0, 0.12)

	for sp in _sparks:
		if sp.life > 0.0:
			sp.life -= delta
			if sp.life <= 0.0:
				sp.node.visible = false
			else:
				sp.vel.y -= 8.5 * delta
				var next_pos := sp.node.global_position + sp.vel * delta
				if sp.vel.length_squared() > 0.01:
					sp.node.look_at_from_position(next_pos, next_pos + sp.vel, Vector3.UP)
				else:
					sp.node.global_position = next_pos
				var s := sp.life / sp.max_life
				sp.node.scale = Vector3(s, s, s)

	for dl in _labels:
		if dl.life > 0.0:
			dl.life -= delta
			if dl.life <= 0.0:
				dl.node.visible = false
			else:
				dl.node.global_position += dl.vel * delta
				dl.vel *= (1.0 - 2.4 * delta)
				var alpha := clampf(dl.life / (dl.max_life * 0.45), 0.0, 1.0)
				dl.node.modulate.a = alpha
				dl.node.outline_modulate.a = alpha

	for sw in _shockwaves:
		if sw.life > 0.0:
			sw.life -= delta
			if sw.life <= 0.0:
				sw.node.visible = false
			else:
				var p := 1.0 - (sw.life / sw.max_life)
				var r := lerpf(0.25, sw.max_radius, 1.0 - pow(1.0 - p, 2.5))
				sw.node.scale = Vector3(r, r, r)
				sw.mat.albedo_color = Color(sw.base_color.r, sw.base_color.g, sw.base_color.b, (1.0 - p) * 0.62)

func spawn_tracer(from_pos: Vector3, to_pos: Vector3, color: Color = Color(1.0, 0.78, 0.32, 0.92), duration: float = 0.07) -> void:
	var dist := from_pos.distance_to(to_pos)
	if dist < 0.08 or _tracers.is_empty():
		return
	var tr := _tracers[_tracer_idx]
	_tracer_idx = (_tracer_idx + 1) % _tracers.size()
	tr.max_life = duration
	tr.life = duration
	tr.mat.albedo_color = color
	tr.node.visible = true
	var mid := (from_pos + to_pos) * 0.5
	var dir := (to_pos - from_pos).normalized()
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
	tr.node.look_at_from_position(mid, to_pos, up_ref)
	tr.node.scale = Vector3(1.0, 1.0, dist)

func spawn_casing(eject_pos: Vector3, right_dir: Vector3, up_dir: Vector3) -> void:
	if _casings.is_empty():
		return
	var c := _casings[_casing_idx]
	_casing_idx = (_casing_idx + 1) % _casings.size()
	c.node.global_position = eject_pos
	c.node.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	c.vel = right_dir * randf_range(1.6, 2.5) + up_dir * randf_range(1.4, 2.2)
	c.ang_vel = Vector3(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0), randf_range(-18.0, 18.0))
	c.bounced = false
	c.life = 1.35
	c.node.visible = true

func spawn_impact_sparks(pos: Vector3, normal: Vector3, color: Color = Color(1.0, 0.76, 0.28), count: int = 6, speed: float = 5.2) -> void:
	if _sparks.is_empty():
		return
	var n := normal.normalized() if normal.length_squared() > 0.01 else Vector3.UP
	for i in range(count):
		var sp := _sparks[_spark_idx]
		_spark_idx = (_spark_idx + 1) % _sparks.size()
		sp.node.global_position = pos + n * 0.03
		var jitter := Vector3(randf_range(-0.85, 0.85), randf_range(-0.5, 0.95), randf_range(-0.85, 0.85))
		sp.vel = (n + jitter).normalized() * randf_range(speed * 0.55, speed * 1.25)
		sp.max_life = randf_range(0.18, 0.36)
		sp.life = sp.max_life
		(sp.node.material_override as StandardMaterial3D).albedo_color = color
		sp.node.scale = Vector3.ONE
		sp.node.visible = true

func spawn_damage_number(pos: Vector3, text: String, color: Color = Color.WHITE, is_crit: bool = false) -> void:
	if _labels.is_empty():
		return
	var dl := _labels[_label_idx]
	_label_idx = (_label_idx + 1) % _labels.size()
	dl.node.global_position = pos + Vector3(randf_range(-0.12, 0.12), 0.12, randf_range(-0.12, 0.12))
	dl.node.text = text
	dl.node.modulate = color
	dl.node.outline_modulate = Color(0.04, 0.05, 0.08, 1.0)
	dl.node.pixel_size = 0.0044 if is_crit else 0.0031
	dl.vel = Vector3(randf_range(-0.25, 0.25), 1.35 if is_crit else 0.95, randf_range(-0.25, 0.25))
	dl.max_life = 0.78 if is_crit else 0.58
	dl.life = dl.max_life
	dl.node.visible = true

func spawn_shockwave(pos: Vector3, radius: float = 4.2, color: Color = Color(1.0, 0.48, 0.14), duration: float = 0.34) -> void:
	if _shockwaves.is_empty():
		return
	var sw := _shockwaves[_shockwave_idx]
	_shockwave_idx = (_shockwave_idx + 1) % _shockwaves.size()
	sw.node.global_position = pos
	sw.max_radius = radius
	sw.base_color = color
	sw.max_life = duration
	sw.life = duration
	sw.node.scale = Vector3(0.2, 0.2, 0.2)
	sw.node.visible = true

func clear_all_active() -> void:
	for tr in _tracers:
		tr.life = 0.0
		tr.node.visible = false
	for c in _casings:
		c.life = 0.0
		c.node.visible = false
	for sp in _sparks:
		sp.life = 0.0
		sp.node.visible = false
	for dl in _labels:
		dl.life = 0.0
		dl.node.visible = false
	for sw in _shockwaves:
		sw.life = 0.0
		sw.node.visible = false
