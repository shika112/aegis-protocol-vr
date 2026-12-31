extends Node
## Zero-GC pooled visual effects & active relic battlefield entities manager tuned for 90Hz standalone Pico 4.
## Drives tracers, casings, sparks, 3D floating damage labels, shockwaves, 3D X-Hitmarkers,
## plus relic constructs (fire/cryo/heal fields, orbital laser, black hole singularity, claymore mags, holo-turret, micro-missiles, bounty coins).

var _font: Font

class TracerItem:
	var node: MeshInstance3D
	var mat: StandardMaterial3D
	var life: float = 0.0
	var max_life: float = 0.075

class CasingItem:
	var node: MeshInstance3D
	var vel: Vector3
	var ang_vel: Vector3
	var life: float = 0.0
	var bounced: bool = false

class SparkParticle:
	var node: MeshInstance3D
	var vel: Vector3
	var life: float = 0.0
	var max_life: float = 0.35

class DamageLabelItem:
	var node: Label3D
	var vel: Vector3
	var life: float = 0.0
	var max_life: float = 0.65

class ShockwaveItem:
	var node: MeshInstance3D
	var mat: StandardMaterial3D
	var life: float = 0.0
	var max_life: float = 0.35
	var max_radius: float = 4.0
	var base_color: Color = Color.ORANGE

class HitmarkerItem:
	var root: Node3D
	var bars: Array[MeshInstance3D] = []
	var life: float = 0.0
	var max_life: float = 0.12
	var expand_mult: float = 1.0
	var base_scale: float = 0.04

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
var _hitmarkers: Array[HitmarkerItem] = []
var _hitmarker_idx: int = 0

var _active_pool_timer: float = 0.0

# Dynamic Relic Battlefield Entities (lightweight kinematic dictionaries, zero RigidBody solver cost)
var _ground_hazards: Array[Dictionary] = []   # fire_pool, cryo_field, heal_zone, orbital_laser, singularity
var _claymore_mags: Array[Dictionary] = []    # #04 cb_mag_claymore
var _holo_turrets: Array[Dictionary] = []     # #29 smg_holo_turret_mag
var _homing_missiles: Array[Dictionary] = []  # #26 smg_micro_swarm / #09 resonance needles
var _bounty_coins: Array[Dictionary] = []     # #39 sd_ricochet_coin_shot

var _container: Node3D
var _bolt_pool: Array = []
var _missile_node_pool: Array[MeshInstance3D] = []
var _hazard_root_pool: Array[Node3D] = []

func _ready() -> void:
	_font = HoloUI.get_font()
	_container = Node3D.new()
	_container.name = "VFXPoolContainer"
	add_child(_container)
	_build_pools()
	_build_bolt_pool()

func _build_pools() -> void:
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

	var casing_mesh := CylinderMesh.new()
	casing_mesh.top_radius = 0.0055
	casing_mesh.bottom_radius = 0.006
	casing_mesh.height = 0.024
	casing_mesh.radial_segments = 6
	var brass_mat := MaterialFactory.mat_brass()
	for i in range(24):
		var c := CasingItem.new()
		c.node = MeshInstance3D.new()
		c.node.mesh = casing_mesh
		c.node.material_override = brass_mat
		c.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.node.visible = false
		_container.add_child(c.node)
		_casings.append(c)

	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.026, 0.026, 0.072)
	var default_spark_mat := MaterialFactory.mat_unshaded(Color(1.0, 0.75, 0.25))
	for i in range(64):
		var sp := SparkParticle.new()
		sp.node = MeshInstance3D.new()
		sp.node.mesh = spark_mesh
		sp.node.material_override = default_spark_mat
		sp.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.node.visible = false
		_container.add_child(sp.node)
		_sparks.append(sp)

	for i in range(24):
		var dl := DamageLabelItem.new()
		dl.node = Label3D.new()
		if _font:
			dl.node.font = _font
		dl.node.font_size = 44
		dl.node.outline_size = 10
		dl.node.pixel_size = 0.0032
		dl.node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dl.node.no_depth_test = true
		dl.node.visible = false
		_container.add_child(dl.node)
		_labels.append(dl)

	var sphere_mesh := MaterialFactory.make_low_sphere(1.0, 14, 7)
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

	# 6. Stereoscopic 3D X-Hitmarkers (4 diagonal glowing ticks around impact point)
	var hm_bar := BoxMesh.new()
	hm_bar.size = Vector3(0.14, 0.42, 0.02)
	var hm_mat := MaterialFactory.mat_unshaded(Color.WHITE, true, 18, true)
	for i in range(16):
		var hm := HitmarkerItem.new()
		hm.root = Node3D.new()
		hm.root.visible = false
		_container.add_child(hm.root)
		for q_idx in range(4):
			var ang := deg_to_rad(45.0 + float(q_idx) * 90.0)
			var bar := MeshInstance3D.new()
			bar.mesh = hm_bar
			bar.material_override = hm_mat
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bar.rotation.z = -ang
			bar.position = Vector3(sin(ang) * 0.48, cos(ang) * 0.48, 0.0)
			hm.root.add_child(bar)
			hm.bars.append(bar)
		_hitmarkers.append(hm)

func _process(delta: float) -> void:
	if _active_pool_timer > 0.0:
		_active_pool_timer -= delta
		_tick_pooled_particles(delta)

	if not _ground_hazards.is_empty():
		_tick_ground_hazards(delta)
	if not _claymore_mags.is_empty():
		_tick_claymore_mags(delta)
	if not _holo_turrets.is_empty():
		_tick_holo_turrets(delta)
	if not _homing_missiles.is_empty():
		_tick_homing_missiles(delta)
	if not _bounty_coins.is_empty():
		_tick_bounty_coins(delta)

func _tick_pooled_particles(delta: float) -> void:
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
					AudioManager.play_3d("casing_drop", c.node.global_position, -11.0, 0.12)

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

	for hm in _hitmarkers:
		if hm.life > 0.0:
			hm.life -= delta
			if hm.life <= 0.0:
				hm.root.visible = false
			else:
				var prog := 1.0 - (hm.life / hm.max_life)
				var s := hm.base_scale * lerpf(0.75, hm.expand_mult, prog)
				hm.root.scale = Vector3(s, s, s)

func spawn_tracer(from_pos: Vector3, to_pos: Vector3, color: Color = Color(1.0, 0.78, 0.32, 0.92), duration: float = 0.07) -> void:
	var dist := from_pos.distance_to(to_pos)
	if dist < 0.08 or _tracers.is_empty():
		return
	_active_pool_timer = maxf(_active_pool_timer, duration + 0.1)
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
	_active_pool_timer = maxf(_active_pool_timer, 1.45)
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
	_active_pool_timer = maxf(_active_pool_timer, 0.45)
	var n := normal.normalized() if normal.length_squared() > 0.01 else Vector3.UP
	var shared_mat := MaterialFactory.mat_unshaded(color)
	for i in range(count):
		var sp := _sparks[_spark_idx]
		_spark_idx = (_spark_idx + 1) % _sparks.size()
		sp.node.global_position = pos + n * 0.03
		var jitter := Vector3(randf_range(-0.85, 0.85), randf_range(-0.5, 0.95), randf_range(-0.85, 0.85))
		sp.vel = (n + jitter).normalized() * randf_range(speed * 0.55, speed * 1.25)
		sp.max_life = randf_range(0.18, 0.36)
		sp.life = sp.max_life
		sp.node.material_override = shared_mat
		sp.node.scale = Vector3.ONE
		sp.node.visible = true

func spawn_damage_number(pos: Vector3, text: String, color: Color = Color.WHITE, is_crit: bool = false) -> void:
	if _labels.is_empty():
		return
	_active_pool_timer = maxf(_active_pool_timer, 0.85)
	var dl := _labels[_label_idx]
	_label_idx = (_label_idx + 1) % _labels.size()
	dl.node.global_position = pos + Vector3(randf_range(-0.12, 0.12), 0.12, randf_range(-0.12, 0.12))
	HoloUI.set_label_text(dl.node, text)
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
	_active_pool_timer = maxf(_active_pool_timer, duration + 0.1)
	var sw := _shockwaves[_shockwave_idx]
	_shockwave_idx = (_shockwave_idx + 1) % _shockwaves.size()
	sw.node.global_position = pos
	sw.max_radius = radius
	sw.base_color = color
	sw.max_life = duration
	sw.life = duration
	sw.node.scale = Vector3(0.2, 0.2, 0.2)
	sw.node.visible = true

## Style: 0=Normal White, 1=Shield Cyan, 2=Crit Gold, 3=Kill Crimson Burst (+ 2D crisp audio!)
func spawn_hitmarker(hit_pos: Vector3, cam_pos: Vector3, style: int = 0) -> void:
	if _hitmarkers.is_empty():
		return
	var col := Color(0.96, 0.98, 1.0, 0.92)
	var dur := 0.09
	var exp_m := 1.15
	if style == 1:
		col = Color(0.22, 0.92, 1.0, 0.95)
		AudioManager.play_2d("hitmarker_tick", -7.5, 1.15)
	elif style == 2:
		col = Color(1.0, 0.80, 0.18, 0.98)
		dur = 0.13
		exp_m = 1.40
		AudioManager.play_2d("hitmarker_crit", -3.5, 1.0)
	elif style == 3:
		col = Color(1.0, 0.22, 0.20, 1.0)
		dur = 0.18
		exp_m = 1.85
		AudioManager.play_2d("kill_confirm", -1.5, 1.05)
	else:
		AudioManager.play_2d("hitmarker_tick", -7.0, 1.0)

	_active_pool_timer = maxf(_active_pool_timer, dur + 0.08)
	var hm := _hitmarkers[_hitmarker_idx]
	_hitmarker_idx = (_hitmarker_idx + 1) % _hitmarkers.size()
	var dist := clampf(hit_pos.distance_to(cam_pos), 1.0, 32.0)
	hm.base_scale = dist * 0.022
	hm.expand_mult = exp_m
	hm.max_life = dur
	hm.life = dur
	var shared_m := MaterialFactory.mat_unshaded(col, true, 18, true)
	for b in hm.bars:
		b.material_override = shared_m
	hm.root.look_at_from_position(hit_pos, cam_pos, Vector3.UP)
	hm.root.visible = true

# ==============================================================================
# ACTIVE RELIC BATTLEFIELD CONSTRUCTS (GROUND FIELDS, ORBITAL BEAM, BLACK HOLE, TURRET, CLAYMORES, COINS)
# ==============================================================================

func spawn_ground_hazard(kind: String, pos: Vector3, radius: float, duration: float, dps: float) -> void:
	if _ground_hazards.size() >= 6:
		var oldest: Dictionary = _ground_hazards.pop_front()
		if is_instance_valid(oldest.get("node")):
			(oldest["node"] as Node3D).queue_free()

	var root: Node3D = _hazard_root_pool.pop_back() if not _hazard_root_pool.is_empty() else Node3D.new()
	if root.get_parent() == null:
		_container.add_child(root)
	root.visible = true
	var ground_p := Vector3(pos.x, 0.03, pos.z)
	if kind == "singularity":
		ground_p = pos + Vector3(0, 0.85, 0)
	root.global_position = ground_p

	var col := Color(1.0, 0.45, 0.12, 0.55)
	if kind == "cryo_field":
		col = Color(0.18, 0.88, 1.0, 0.52)
	elif kind == "heal_zone":
		col = Color(0.20, 0.98, 0.55, 0.48)
	elif kind == "orbital_laser":
		col = Color(0.28, 0.94, 1.0, 0.72)
	elif kind == "singularity":
		col = Color(0.58, 0.18, 1.0, 0.82)

	if kind == "singularity":
		var core := MeshInstance3D.new()
		core.mesh = MaterialFactory.make_low_sphere(0.45, 12, 6)
		core.material_override = MaterialFactory.mat_unshaded(Color(0.06, 0.02, 0.12, 0.96), true)
		root.add_child(core)
		var halo := WeaponMeshBuilder._make_holo_ring(1.15, col)
		root.add_child(halo)
	elif kind == "orbital_laser":
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius * 0.55
		cm.bottom_radius = radius * 0.75
		cm.height = 8.0
		cm.radial_segments = 12
		beam.mesh = cm
		beam.position = Vector3(0, 4.0, 0)
		beam.material_override = MaterialFactory.mat_unshaded(col, true)
		root.add_child(beam)
	else:
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.04
		cm.radial_segments = 16
		disc.mesh = cm
		disc.material_override = MaterialFactory.mat_unshaded(col, true)
		root.add_child(disc)

	_ground_hazards.append({
		"kind": kind, "node": root, "pos": ground_p,
		"radius": radius, "life": duration, "dps": dps, "tick": 0.0
	})

func _tick_ground_hazards(delta: float) -> void:
	for i in range(_ground_hazards.size() - 1, -1, -1):
		var h: Dictionary = _ground_hazards[i]
		h["life"] = float(h["life"]) - delta
		h["tick"] = float(h["tick"]) + delta
		var kind := str(h["kind"])
		var center: Vector3 = h["pos"]
		var rad := float(h["radius"])
		var node: Node3D = h["node"]

		if is_instance_valid(node) and kind == "singularity":
			node.rotate_y(delta * 5.0)
			# Pull enemies & enemy projectiles into the black hole!
			for e in GameData.active_enemies.duplicate():
				if is_instance_valid(e) and not (e is BossTitanMech):
					var e3 := e as Node3D
					var diff := center - e3.global_position
					var d := diff.length()
					if d > 0.4 and d <= rad:
						e3.global_position += diff.normalized() * (5.2 * delta)
			for p in VFXPool.get_active_enemy_bolts():
				if is_instance_valid(p) and (p as Node3D).global_position.distance_to(center) <= rad:
					p.queue_free()

		if kind == "orbital_laser":
			for p in VFXPool.get_active_enemy_bolts():
				if is_instance_valid(p):
					var pp := (p as Node3D).global_position
					if Vector2(pp.x - center.x, pp.z - center.z).length() <= rad:
						p.queue_free()

		if float(h["tick"]) >= 0.35:
			var dt_step := float(h["tick"])
			h["tick"] = 0.0
			var dps := float(h["dps"])
			if kind == "heal_zone":
				var main := get_tree().current_scene
				if main and is_instance_valid(main.get("player")):
					var pl: Node3D = main.get("player")
					if Vector2(pl.global_position.x - center.x, pl.global_position.z - center.z).length() <= rad:
						GameData.hp = minf(GameData.max_hp, GameData.hp + dps * dt_step)
						GameData.armor = minf(GameData.max_armor, GameData.armor + dps * 1.6 * dt_step)
						GameData.stats_changed.emit()
			else:
				for e in GameData.active_enemies.duplicate():
					if not is_instance_valid(e) or e.get("is_dead") == true:
						continue
					var ep := (e as Node3D).global_position
					var dist_2d := Vector2(ep.x - center.x, ep.z - center.z).length()
					if dist_2d <= rad:
						if kind == "cryo_field" and e.has_method("apply_cryo_freeze"):
							e.call("apply_cryo_freeze", 2.6)
						elif dps > 0.0 and e.has_method("apply_direct_perk_damage"):
							e.call("apply_direct_perk_damage", dps * dt_step, Color(1.0, 0.55, 0.18) if kind == "fire_pool" else Color(0.35, 0.92, 1.0))

		if float(h["life"]) <= 0.0:
			if kind == "singularity":
				# Secondary anti-matter collapse detonation!
				AudioManager.play_3d("explosion", center, 2.5, 0.05)
				spawn_shockwave(center, 5.8, Color(0.75, 0.25, 1.0), 0.40)
				for e in GameData.active_enemies.duplicate():
					if is_instance_valid(e) and (e as Node3D).global_position.distance_to(center) <= 6.2 and e.has_method("apply_explosion_damage"):
						e.call("apply_explosion_damage", 240.0, center)
			_recycle_hazard_root(node)
			_ground_hazards.remove_at(i)

func spawn_claymore_mag(start_pos: Vector3, vel: Vector3) -> void:
	if _claymore_mags.size() >= 3:
		var old: Dictionary = _claymore_mags.pop_front()
		if is_instance_valid(old.get("node")):
			(old["node"] as Node3D).queue_free()
	var n := WeaponMeshBuilder.build_loose_magazine_node("carbine")
	var ring := WeaponMeshBuilder._make_holo_ring(0.28, Color(1.0, 0.20, 0.16, 0.85))
	ring.rotation_degrees.x = 90.0
	n.add_child(ring)
	_container.add_child(n)
	n.global_position = start_pos
	_claymore_mags.append({"node": n, "vel": vel, "life": 10.0, "armed_age": 0.0})

func _tick_claymore_mags(delta: float) -> void:
	for i in range(_claymore_mags.size() - 1, -1, -1):
		var cm: Dictionary = _claymore_mags[i]
		cm["life"] = float(cm["life"]) - delta
		var n: Node3D = cm["node"]
		if not is_instance_valid(n) or float(cm["life"]) <= 0.0:
			if is_instance_valid(n):
				n.queue_free()
			_claymore_mags.remove_at(i)
			continue
		var v: Vector3 = cm["vel"]
		if n.global_position.y > 0.05:
			v.y -= 9.8 * delta
			n.global_position += v * delta
			cm["vel"] = v
		else:
			n.global_position.y = 0.04
			cm["armed_age"] = float(cm["armed_age"]) + delta
			var detonate := float(cm["armed_age"]) >= 2.2
			if not detonate:
				for e in GameData.active_enemies.duplicate():
					if is_instance_valid(e) and (e as Node3D).global_position.distance_to(n.global_position) <= 2.8:
						detonate = true
						break
			if detonate:
				var p := n.global_position
				AudioManager.play_3d("explosion", p, 1.5, 0.08)
				spawn_shockwave(p, 3.6, Color(1.0, 0.36, 0.16), 0.28)
				for e in GameData.active_enemies.duplicate():
					if is_instance_valid(e) and (e as Node3D).global_position.distance_to(p) <= 3.8 and e.has_method("apply_explosion_damage"):
						e.call("apply_explosion_damage", 155.0, p)
				n.queue_free()
				_claymore_mags.remove_at(i)

func spawn_holo_turret(pos: Vector3) -> void:
	for old in _holo_turrets:
		if is_instance_valid(old.get("node")):
			(old["node"] as Node3D).queue_free()
	_holo_turrets.clear()

	var root := Node3D.new()
	var w_mesh := WeaponMeshBuilder.build_weapon_hierarchy("smg")["root"] as Node3D
	w_mesh.scale = Vector3(0.88, 0.88, 0.88)
	root.add_child(w_mesh)
	var ring := WeaponMeshBuilder._make_holo_ring(0.22, Color(0.22, 0.95, 1.0, 0.80))
	ring.rotation_degrees.x = 90.0
	root.add_child(ring)
	_container.add_child(root)
	root.global_position = pos
	_holo_turrets.append({"node": root, "life": 5.6, "cd": 0.12})

func _tick_holo_turrets(delta: float) -> void:
	for i in range(_holo_turrets.size() - 1, -1, -1):
		var t: Dictionary = _holo_turrets[i]
		t["life"] = float(t["life"]) - delta
		t["cd"] = float(t["cd"]) - delta
		var n: Node3D = t["node"]
		if not is_instance_valid(n) or float(t["life"]) <= 0.0:
			if is_instance_valid(n):
				n.queue_free()
			_holo_turrets.remove_at(i)
			continue
		n.position.y += sin(Time.get_ticks_msec() * 0.008) * 0.0015
		if float(t["cd"]) <= 0.0:
			t["cd"] = 0.14
			var target := _find_closest_enemy(n.global_position, 17.0)
			if target:
				var aim_pt := target.global_position + Vector3(0, 1.15, 0)
				n.look_at(aim_pt, Vector3.UP)
				spawn_tracer(n.global_position, aim_pt, Color(0.25, 0.96, 1.0, 0.88), 0.06)
				AudioManager.play_3d("shot_smg", n.global_position, -7.0, 0.08)
				if target.has_method("apply_direct_perk_damage"):
					target.call("apply_direct_perk_damage", 14.0, Color(0.28, 0.94, 1.0))

func spawn_homing_micro_missiles(origin: Vector3, count: int, dmg: float, col: Color = Color(0.25, 0.94, 1.0)) -> void:
	var enemies := GameData.active_enemies.duplicate()
	if enemies.is_empty():
		return
	var mesh := MaterialFactory.make_low_sphere(0.055, 8, 4)
	var mat := MaterialFactory.mat_neon(col, 2.8)
	for i in range(count):
		var target: Node3D = enemies[i % enemies.size()] as Node3D
		if not is_instance_valid(target):
			continue
		var mi: MeshInstance3D = _missile_node_pool.pop_back() if not _missile_node_pool.is_empty() else MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.visible = true
		if mi.get_parent() == null:
			_container.add_child(mi)
		mi.global_position = origin
		var side_arc := Vector3(randf_range(-1.8, 1.8), randf_range(1.2, 2.4), randf_range(-1.8, 1.8))
		_homing_missiles.append({
			"node": mi, "start": origin, "ctrl": origin + side_arc,
			"target": target, "t": 0.0, "dur": randf_range(0.36, 0.52), "dmg": dmg, "col": col
		})

func _tick_homing_missiles(delta: float) -> void:
	for i in range(_homing_missiles.size() - 1, -1, -1):
		var m: Dictionary = _homing_missiles[i]
		m["t"] = float(m["t"]) + delta / float(m["dur"])
		var u := clampf(float(m["t"]), 0.0, 1.0)
		var mi: MeshInstance3D = m["node"]
		var tgt: Node3D = m["target"]
		var end_p: Vector3 = (tgt.global_position + Vector3(0, 1.15, 0)) if is_instance_valid(tgt) else (m["ctrl"] as Vector3)
		var p0: Vector3 = m["start"]
		var p1: Vector3 = m["ctrl"]
		var pos := (1.0 - u) * (1.0 - u) * p0 + 2.0 * (1.0 - u) * u * p1 + u * u * end_p
		if is_instance_valid(mi):
			mi.global_position = pos
		if u >= 1.0:
			spawn_impact_sparks(end_p, Vector3.UP, m["col"], 5, 4.5)
			if is_instance_valid(tgt) and tgt.has_method("apply_direct_perk_damage"):
				tgt.call("apply_direct_perk_damage", float(m["dmg"]), m["col"])
			_recycle_missile_node(mi)
			_homing_missiles.remove_at(i)

func spawn_bounty_coin(start_pos: Vector3, launch_vel: Vector3) -> void:
	var coin_root := Node3D.new()
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.085
	cm.bottom_radius = 0.085
	cm.height = 0.018
	cm.radial_segments = 12
	disc.mesh = cm
	disc.rotation_degrees.x = 90.0
	disc.material_override = MaterialFactory.mat_neon(Color(1.0, 0.82, 0.18), 3.2)
	coin_root.add_child(disc)

	var area := Area3D.new()
	area.collision_layer = (1 << 2) # Layer 3: EnemyHitbox so bullets hit the coin mid-air!
	area.collision_mask = 0
	area.set_meta("is_bounty_coin", true)
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.24 # Generous VR mid-air coin shooting hitbox!
	col.shape = sph
	area.add_child(col)
	coin_root.add_child(area)

	_container.add_child(coin_root)
	coin_root.global_position = start_pos
	AudioManager.play_2d("coin_chime", -2.0, 1.15)
	_bounty_coins.append({"node": coin_root, "area": area, "vel": launch_vel, "life": 2.1})

func trigger_bounty_coin_ricochet(area_hit: Area3D, base_dmg: float) -> void:
	var coin_pos := area_hit.global_position
	for i in range(_bounty_coins.size() - 1, -1, -1):
		if _bounty_coins[i]["area"] == area_hit:
			var n: Node3D = _bounty_coins[i]["node"]
			if is_instance_valid(n):
				n.queue_free()
			_bounty_coins.remove_at(i)
			break

	AudioManager.play_2d("coin_chime", 1.5, 1.45)
	spawn_impact_sparks(coin_pos, Vector3.UP, Color(1.0, 0.86, 0.2), 10, 6.5)

	var prev_pt := coin_pos
	var hit_count := 0
	for e in GameData.active_enemies.duplicate():
		if hit_count >= 3:
			break
		if not is_instance_valid(e) or e.get("is_dead") == true:
			continue
		var head_pt := (e as Node3D).global_position + Vector3(0, 1.52, 0)
		spawn_tracer(prev_pt, head_pt, Color(1.0, 0.85, 0.18, 0.98), 0.18)
		prev_pt = head_pt
		hit_count += 1
		if e.has_method("on_hitbox_shot"):
			e.call("on_hitbox_shot", "head", base_dmg * 1.45, 2.35, 1.5, head_pt, Vector3.UP, Vector3.FORWARD)

func _tick_bounty_coins(delta: float) -> void:
	for i in range(_bounty_coins.size() - 1, -1, -1):
		var bc: Dictionary = _bounty_coins[i]
		bc["life"] = float(bc["life"]) - delta
		var n: Node3D = bc["node"]
		if not is_instance_valid(n) or float(bc["life"]) <= 0.0:
			if is_instance_valid(n):
				n.queue_free()
			_bounty_coins.remove_at(i)
			continue
		var v: Vector3 = bc["vel"]
		v.y -= 3.8 * delta # Slow cinematic coin float!
		n.global_position += v * delta
		n.rotate_y(delta * 9.0)
		bc["vel"] = v

func _find_closest_enemy(from_p: Vector3, max_d: float) -> Node3D:
	var best: Node3D = null
	var bd := max_d
	for e in GameData.active_enemies.duplicate():
		if is_instance_valid(e) and e.get("is_dead") != true:
			var d := from_p.distance_to((e as Node3D).global_position)
			if d < bd:
				bd = d
				best = e as Node3D
	return best

func clear_all_active() -> void:
	_active_pool_timer = 0.0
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
	for hm in _hitmarkers:
		hm.life = 0.0
		hm.root.visible = false
	for b in _bolt_pool:
		if is_instance_valid(b) and b.active:
			b.deactivate()
	for item in _homing_missiles:
		_recycle_missile_node(item.get("node"))
	_homing_missiles.clear()
	for item in _ground_hazards:
		_recycle_hazard_root(item.get("node"))
	_ground_hazards.clear()
	for arr in [_claymore_mags, _holo_turrets, _bounty_coins]:
		for item in arr:
			if is_instance_valid(item.get("node")):
				(item["node"] as Node3D).queue_free()
		arr.clear()

func _build_bolt_pool() -> void:
	for i in range(48):
		var bolt := EnemyProjectile.new()
		bolt.pooled = true
		bolt.visible = false
		bolt.set_physics_process(false)
		_container.add_child(bolt)
		_bolt_pool.append(bolt)

func spawn_enemy_bolt(start_pos: Vector3, dir: Vector3, speed: float, dmg: float, col: Color, scale_mult: float = 1.0) -> Node3D:
	var bolt: Node3D = null
	for b in _bolt_pool:
		if is_instance_valid(b) and not b.active:
			bolt = b
			break
	if bolt == null:
		bolt = _bolt_pool[0]
	bolt.setup(start_pos, dir, speed, dmg, col, scale_mult)
	return bolt

func get_active_enemy_bolts() -> Array:
	var out: Array = []
	for b in _bolt_pool:
		if is_instance_valid(b) and b.active and not b.is_reflected:
			out.append(b)
	return out

func _recycle_missile_node(n: Variant) -> void:
	if is_instance_valid(n):
		(n as MeshInstance3D).visible = false
		_missile_node_pool.append(n)

func _recycle_hazard_root(n: Variant) -> void:
	if is_instance_valid(n):
		var root := n as Node3D
		for c in root.get_children():
			c.queue_free()
		root.visible = false
		_hazard_root_pool.append(root)
