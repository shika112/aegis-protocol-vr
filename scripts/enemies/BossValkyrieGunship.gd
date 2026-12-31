class_name BossValkyrieGunship
extends Node3D
## Final Boss Option B: VALKYRIE-X 苍穹女武神重型浮空战机
## Multi-phase Aerial VTOL Assault Gunship testing vertical 3D VR aiming & spatial mobility:
## - Destructible Left & Right Vector Turbofan Engine Nacelles (banking aerial strafing!)
## - Sweeping Ground Laser Carpet Bombing Runs
## - Crash-Hover Ventral Bomb-Bay Doors exposing the 3.2x Critical Anti-Gravity Reactor Core!

signal boss_defeated

var max_hp: float = 1620.0
var hp: float = 1620.0
var left_engine_hp: float = 250.0
var right_engine_hp: float = 250.0
var is_dead: bool = false
var target_player: Node3D = null

var visual_root: Node3D
var left_nacelle: Node3D
var right_nacelle: Node3D
var bay_door_left: Node3D
var bay_door_right: Node3D
var core_mesh: MeshInstance3D
var core_hitbox: Area3D
var boss_hp_bar: MeshInstance3D
var boss_status_label: Label3D

enum Phase { AERIAL_STRAFE, LASER_CARPET, VENTRAL_CORE_EXPOSED }
var _phase: Phase = Phase.AERIAL_STRAFE
var _phase_timer: float = 3.6
var _fire_accum: float = 0.0
var _flight_t: float = 0.0
var _anchor_pos: Vector3 = Vector3.ZERO
var _stun_timer: float = 0.0
var _cryo_frozen_timer: float = 0.0
var _burn_dps: float = 0.0
var _burn_timer: float = 0.0
var _neuro_toxin_stacks: int = 0
var _toxin_accum: float = 0.0
var _resonance_spikes: int = 0
var _flechette_embedded: bool = false
var _carpet_lines: Array[Dictionary] = []

func setup_boss(spawn_pos: Vector3, player_ref: Node3D) -> void:
	target_player = player_ref
	_anchor_pos = Vector3(spawn_pos.x, 3.6, spawn_pos.z)
	global_position = _anchor_pos
	add_to_group("enemies")
	GameData.register_enemy(self)
	add_to_group("bosses")
	var diff := GameData.get_difficulty_enemy_hp_mult()
	max_hp = 1620.0 * diff
	hp = max_hp
	left_engine_hp = 250.0 * diff
	right_engine_hp = 250.0 * diff
	_build_gunship_geometry()

func _build_gunship_geometry() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)

	var mat_stealth := MaterialFactory.mat_dark_armor(Color(0.12, 0.15, 0.22))
	var mat_wing := MaterialFactory.mat_lab_wall(Color(0.28, 0.34, 0.44), Vector3(2, 1, 1))
	var mat_cyan := MaterialFactory.mat_neon(Color(0.18, 0.92, 1.0), 3.2)
	var mat_violet := MaterialFactory.mat_neon(Color(0.82, 0.28, 1.0), 3.6)
	var mat_hazard := MaterialFactory.mat_hazard(Vector3(2, 1, 1))

	# Sleek Forward-Swept VTOL Gunship Fuselage & Armored Cockpit
	WeaponMeshBuilder._add_box(visual_root, Vector3(1.18, 0.68, 2.85), Vector3(0, 0.0, 0.15), mat_stealth)
	WeaponMeshBuilder._add_box(visual_root, Vector3(0.82, 0.42, 1.25), Vector3(0, 0.14, -1.35), mat_wing)
	WeaponMeshBuilder._add_box(visual_root, Vector3(0.68, 0.22, 0.62), Vector3(0, 0.24, -1.45), mat_cyan) # Glowing canopy!
	# Twin Vertical Tail Stabilizers
	WeaponMeshBuilder._add_box(visual_root, Vector3(0.10, 0.72, 0.85), Vector3(-0.48, 0.56, 1.15), mat_wing)
	WeaponMeshBuilder._add_box(visual_root, Vector3(0.10, 0.72, 0.85), Vector3(0.48, 0.56, 1.15), mat_wing)
	# Swept Wings
	WeaponMeshBuilder._add_box(visual_root, Vector3(3.60, 0.14, 0.92), Vector3(0, 0.12, -0.05), mat_wing)

	_add_hitbox(visual_root, "hull", Vector3(1.30, 0.78, 2.90), Vector3(0, 0.0, 0.10))
	_add_hitbox(visual_root, "cockpit", Vector3(0.82, 0.44, 0.95), Vector3(0, 0.20, -1.38))

	# Nose Twin Autocannons
	WeaponMeshBuilder._add_cyl_z(visual_root, 0.045, 0.85, Vector3(-0.26, -0.18, -1.95), MaterialFactory.mat_gun_steel())
	WeaponMeshBuilder._add_cyl_z(visual_root, 0.045, 0.85, Vector3(0.26, -0.18, -1.95), MaterialFactory.mat_gun_steel())

	# Destructible Left & Right Vector Turbofan Engine Nacelles
	left_nacelle = _build_engine_nacelle(-1.92, mat_stealth, mat_cyan, "left_engine")
	right_nacelle = _build_engine_nacelle(1.92, mat_stealth, mat_cyan, "right_engine")

	# Ventral Anti-Gravity Reactor Core & Bomb-Bay Doors
	core_mesh = MeshInstance3D.new()
	core_mesh.mesh = MaterialFactory.make_low_sphere(0.32, 12, 6)
	core_mesh.position = Vector3(0, -0.32, -0.25)
	core_mesh.material_override = mat_violet
	visual_root.add_child(core_mesh)

	core_hitbox = _add_hitbox(visual_root, "core", Vector3(0.68, 0.56, 0.68), Vector3(0, -0.38, -0.25))
	core_hitbox.monitorable = false

	bay_door_left = Node3D.new()
	bay_door_left.position = Vector3(-0.24, -0.38, -0.25)
	visual_root.add_child(bay_door_left)
	WeaponMeshBuilder._add_box(bay_door_left, Vector3(0.46, 0.08, 0.95), Vector3.ZERO, mat_hazard)

	bay_door_right = Node3D.new()
	bay_door_right.position = Vector3(0.24, -0.38, -0.25)
	visual_root.add_child(bay_door_right)
	WeaponMeshBuilder._add_box(bay_door_right, Vector3(0.46, 0.08, 0.95), Vector3.ZERO, mat_hazard)

	# Floating Boss Holo Health Bar
	var bar_root := Node3D.new()
	bar_root.position = Vector3(0, 1.25, -0.2)
	add_child(bar_root)
	boss_status_label = HoloUI.make_label(bar_root, "VALKYRIE-X 苍穹女武神重型浮空战机", Vector3(0, 0.20, 0), 34, Color(0.28, 0.92, 1.0))
	boss_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED

	var bg := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.85, 0.10, 0.02)
	bg.mesh = bm
	bg.material_override = MaterialFactory.mat_unshaded(Color(0.05, 0.07, 0.10, 0.90), true)
	bar_root.add_child(bg)

	boss_hp_bar = MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(1.80, 0.076, 0.03)
	boss_hp_bar.mesh = fbm
	boss_hp_bar.material_override = MaterialFactory.mat_neon(Color(0.24, 0.88, 1.0), 2.2)
	bar_root.add_child(boss_hp_bar)

func _build_engine_nacelle(x_pos: float, mat_hull: Material, mat_glow: Material, zone_name: String) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(x_pos, 0.05, -0.05)
	visual_root.add_child(n)
	WeaponMeshBuilder._add_box(n, Vector3(0.56, 0.56, 1.15), Vector3.ZERO, mat_hull)
	var ring := WeaponMeshBuilder._make_holo_ring(0.32, Color(0.20, 0.95, 1.0, 0.90))
	ring.position = Vector3(0, 0, -0.58)
	n.add_child(ring)
	var thruster := WeaponMeshBuilder._make_holo_ring(0.34, Color(0.20, 0.95, 1.0, 0.85))
	thruster.rotation_degrees.x = 90.0
	thruster.position = Vector3(0, -0.30, 0.0)
	n.add_child(thruster)
	var core_blk := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.36, 0.36, 0.36)
	core_blk.mesh = bm
	core_blk.material_override = mat_glow
	n.add_child(core_blk)
	_add_hitbox(n, zone_name, Vector3(0.66, 0.66, 1.22), Vector3.ZERO)
	return n

func _add_hitbox(parent: Node3D, zone: String, sz: Vector3, pos: Vector3) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = (1 << 2)
	a.collision_mask = 0
	a.position = pos
	a.set_meta("hit_receiver", self)
	a.set_meta("hit_zone", zone)
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = sz
	c.shape = b
	a.add_child(c)
	parent.add_child(a)
	return a

func _physics_process(raw_delta: float) -> void:
	if is_dead:
		return

	var delta := raw_delta * GameData.enemy_time_scale
	if not _carpet_lines.is_empty():
		_tick_carpet_lines(delta)

	if _burn_timer > 0.0:
		_burn_timer -= delta
		hp -= _burn_dps * delta
		_refresh_boss_bar()
		if hp <= 0.0:
			_die()
			return

	if _neuro_toxin_stacks > 0:
		_toxin_accum += delta
		if _toxin_accum >= 0.5:
			var t_dt := _toxin_accum
			_toxin_accum = 0.0
			hp -= float(_neuro_toxin_stacks) * 6.0 * t_dt
			_refresh_boss_bar()
			if hp <= 0.0:
				_die()
				return

	if _cryo_frozen_timer > 0.0:
		_cryo_frozen_timer -= delta * 1.4
		return
	if _stun_timer > 0.0:
		_stun_timer -= delta
		return
	if not is_instance_valid(target_player):
		return

	var p_head := (target_player.get("xr_camera") as Node3D).global_position if target_player.get("xr_camera") else target_player.global_position + Vector3(0, 1.5, 0)

	# 3D VTOL Banking Figure-Eight Flight Trajectory
	var engines_alive := (1 if left_engine_hp > 0.0 else 0) + (1 if right_engine_hp > 0.0 else 0)
	var spd_mult := 0.45 + 0.30 * float(engines_alive)
	_flight_t += delta * 1.25 * spd_mult

	var target_alt := 2.05 if _phase == Phase.VENTRAL_CORE_EXPOSED else (3.35 + 0.45 * sin(_flight_t * 1.7))
	var target_x := _anchor_pos.x + sin(_flight_t) * (5.6 * spd_mult)
	var target_z := _anchor_pos.z + cos(_flight_t * 0.5) * 1.8
	var prev_x := global_position.x
	global_position = global_position.lerp(Vector3(target_x, target_alt, target_z), minf(1.0, delta * 3.2))

	var vx := (global_position.x - prev_x) / maxf(0.001, delta)
	visual_root.rotation.z = lerpf(visual_root.rotation.z, clampf(-vx * 0.08, -0.38, 0.38), delta * 6.0)

	var to_p := p_head - global_position
	if Vector2(to_p.x, to_p.z).length_squared() > 0.01:
		var yaw := atan2(-to_p.x, -to_p.z)
		rotation.y = lerp_angle(rotation.y, yaw, delta * 3.4)

	_phase_timer -= delta
	match _phase:
		Phase.AERIAL_STRAFE:
			_set_bay_doors_open(false, delta)
			_fire_accum += delta
			var fire_cd := 0.19 if engines_alive > 0 else 0.28
			if _fire_accum >= fire_cd:
				_fire_accum = 0.0
				_fire_twin_autocannon(p_head)
			if _phase_timer <= 0.0:
				_phase = Phase.LASER_CARPET
				_phase_timer = 2.4
				_spawn_laser_carpet_strikes(p_head)

		Phase.LASER_CARPET:
			_set_bay_doors_open(false, delta)
			if _phase_timer <= 0.0:
				_phase = Phase.VENTRAL_CORE_EXPOSED
				_phase_timer = 4.8
				HoloUI.set_label_text(boss_status_label, "VALKYRIE-X [低空悬停 — 机腹反重力核心暴露!!]")
				boss_status_label.modulate = Color(0.88, 0.42, 1.0)
				AudioManager.play_3d("shield_break", core_mesh.global_position, 1.5, 0.1)

		Phase.VENTRAL_CORE_EXPOSED:
			_set_bay_doors_open(true, delta)
			core_mesh.scale = Vector3.ONE * (1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.018))
			if _phase_timer <= 0.0:
				_phase = Phase.AERIAL_STRAFE
				_phase_timer = 4.0
				HoloUI.set_label_text(boss_status_label, "VALKYRIE-X 苍穹女武神重型浮空战机")
				boss_status_label.modulate = Color(0.28, 0.92, 1.0)

func _set_bay_doors_open(open_state: bool, delta: float) -> void:
	var tx := 0.56 if open_state else 0.24
	bay_door_left.position.x = lerpf(bay_door_left.position.x, -tx, delta * 8.0)
	bay_door_right.position.x = lerpf(bay_door_right.position.x, tx, delta * 8.0)
	core_hitbox.monitorable = open_state

func _fire_twin_autocannon(p_head: Vector3) -> void:
	var side_x := -0.26 if (int(Time.get_ticks_msec() / 150) % 2 == 0) else 0.26
	var muz := visual_root.to_global(Vector3(side_x, -0.18, -2.35))
	var spread := Vector3(randf_range(-0.05, 0.05), randf_range(-0.04, 0.04), randf_range(-0.05, 0.05))
	var dir := ((p_head - muz).normalized() + spread).normalized()
	VFXPool.spawn_enemy_bolt(muz, dir, 18.5, 11.5, Color(0.22, 0.90, 1.0), 1.2)
	AudioManager.play_3d("enemy_fire", muz, 0.0, 0.08)

func _spawn_laser_carpet_strikes(p_head: Vector3) -> void:
	for i in range(3):
		var z_line := p_head.z + float(i - 1) * 2.4
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(14.0, 0.05, 1.35)
		bar.mesh = bm
		bar.material_override = MaterialFactory.mat_unshaded(Color(0.85, 0.20, 1.0, 0.55), true)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_parent().add_child(bar)
		bar.global_position = Vector3(0.0, 0.04, z_line)
		_carpet_lines.append({"z": z_line, "timer": 1.25 + float(i) * 0.28, "node": bar})
	AudioManager.play_3d("sniper_charge", global_position, 2.5, 0.05)

func _tick_carpet_lines(delta: float) -> void:
	for i in range(_carpet_lines.size() - 1, -1, -1):
		var cl: Dictionary = _carpet_lines[i]
		cl["timer"] = float(cl["timer"]) - delta
		var n: Node3D = cl["node"]
		if float(cl["timer"]) <= 0.0:
			var z_val := float(cl["z"])
			if is_instance_valid(n):
				n.queue_free()
			var blast_p := Vector3(0.0, 0.2, z_val)
			AudioManager.play_3d("explosion", blast_p, 1.8, 0.06)
			for x_p in [-4.0, 0.0, 4.0]:
				VFXPool.spawn_shockwave(Vector3(x_p, 0.2, z_val), 2.2, Color(0.78, 0.25, 1.0), 0.28)
			if is_instance_valid(target_player):
				var p_pos := (target_player.get("xr_camera") as Node3D).global_position if target_player.get("xr_camera") else target_player.global_position
				if absf(p_pos.z - z_val) <= 0.95 and absf(p_pos.x) <= 7.2 and target_player.has_method("receive_enemy_damage"):
					target_player.call("receive_enemy_damage", 20.0, blast_p)
			_carpet_lines.remove_at(i)

func on_hitbox_shot(zone: String, base_dmg: float, hs_mult: float, _shield_mult: float, hit_pos: Vector3, hit_normal: Vector3, _dir: Vector3) -> Dictionary:
	if is_dead:
		return {"killed": false, "crit": false, "shield": false}

	var is_crit := (_cryo_frozen_timer > 0.0)
	var mult := 0.78
	if zone == "core":
		is_crit = true
		mult = hs_mult * 1.55
	elif zone == "cockpit":
		is_crit = true
		mult = hs_mult * 1.05
	elif zone == "left_engine" and left_engine_hp > 0.0:
		is_crit = true
		mult = 1.65
		left_engine_hp -= base_dmg * mult
		if left_engine_hp <= 0.0 and is_instance_valid(left_nacelle):
			_shatter_engine(left_nacelle, hit_pos)
	elif zone == "right_engine" and right_engine_hp > 0.0:
		is_crit = true
		mult = 1.65
		right_engine_hp -= base_dmg * mult
		if right_engine_hp <= 0.0 and is_instance_valid(right_nacelle):
			_shatter_engine(right_nacelle, hit_pos)

	var dmg := base_dmg * mult
	hp -= dmg

	if is_crit:
		AudioManager.play_3d("hit_headshot", hit_pos, 1.5, 0.04)
		VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(0.32, 0.95, 1.0), 8, 6.5)
		VFXPool.spawn_damage_number(hit_pos, "弱点 %d!" % int(round(dmg)), Color(0.35, 0.96, 1.0), true)
	else:
		AudioManager.play_3d("hit_armor", hit_pos, -1.0, 0.06)
		VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(0.85, 0.88, 0.95), 4, 4.2)
		VFXPool.spawn_damage_number(hit_pos, "%d" % int(round(dmg)), Color(0.85, 0.90, 0.96), false)

	_refresh_boss_bar()
	if hp <= 0.0:
		_die()
		return {"killed": true, "crit": is_crit, "shield": false}
	return {"killed": false, "crit": is_crit, "shield": false}

func _shatter_engine(nacelle: Node3D, hit_pos: Vector3) -> void:
	AudioManager.play_3d("explosion", hit_pos, 1.8, 0.05)
	VFXPool.spawn_shockwave(hit_pos, 2.5, Color(0.25, 0.92, 1.0), 0.32)
	nacelle.queue_free()
	_force_crash_hover()
	if GameData.has_relic("sg_shield_shatter_nova"):
		apply_direct_perk_damage(165.0, Color(0.25, 0.95, 1.0))

func _force_crash_hover() -> void:
	_phase = Phase.VENTRAL_CORE_EXPOSED
	_phase_timer = 5.4
	HoloUI.set_label_text(boss_status_label, "VALKYRIE-X [矢量引擎炸毁 — 失速迫降核心暴露!]")
	boss_status_label.modulate = Color(1.0, 0.78, 0.20)

func strip_all_shields() -> void:
	_force_crash_hover()

func apply_cryo_freeze(duration: float) -> void:
	_cryo_frozen_timer = maxf(_cryo_frozen_timer, duration * 0.5)

func apply_flechette_embed() -> void:
	_flechette_embedded = true

func try_detonate_flechette() -> void:
	if _flechette_embedded and not is_dead:
		_flechette_embedded = false
		apply_direct_perk_damage(95.0, Color(1.0, 0.55, 0.18))

func add_resonance_spike() -> bool:
	if is_dead:
		return false
	_resonance_spikes += 1
	if _resonance_spikes >= 5:
		_resonance_spikes = 0
		apply_direct_perk_damage(115.0, Color(0.86, 0.42, 1.0))
		return true
	return false

func add_neuro_toxin(stacks: int) -> void:
	_neuro_toxin_stacks = clampi(_neuro_toxin_stacks + stacks, 0, 12)

func apply_direct_perk_damage(dmg: float, col: Color) -> void:
	if is_dead:
		return
	hp -= dmg
	VFXPool.spawn_damage_number(global_position + Vector3(0, 0.8, 0), "%d" % int(round(dmg)), col, false)
	_refresh_boss_bar()
	if hp <= 0.0:
		_die()

func apply_explosion_damage(dmg: float, _origin: Vector3) -> void:
	if is_dead:
		return
	if _flechette_embedded:
		_flechette_embedded = false
		dmg += 95.0
	hp -= dmg * 1.25
	VFXPool.spawn_damage_number(global_position + Vector3(0, 0.9, 0), "重爆 %d!" % int(round(dmg * 1.25)), Color(1.0, 0.55, 0.15), true)
	_refresh_boss_bar()
	if hp <= 0.0:
		_die()

func apply_plasma_burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_timer = maxf(_burn_timer, duration)

func apply_emp_stun(duration: float, emp_dmg: float = 0.0) -> void:
	_stun_timer = maxf(_stun_timer, duration * 0.45)
	if emp_dmg > 0.0:
		apply_direct_perk_damage(emp_dmg, Color(0.28, 0.90, 1.0))

func _refresh_boss_bar() -> void:
	if is_instance_valid(boss_hp_bar):
		var r := clampf(hp / maxf(1.0, max_hp), 0.001, 1.0)
		boss_hp_bar.scale.x = r
		boss_hp_bar.position.x = -1.80 * (1.0 - r) * 0.5

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	GameData.unregister_enemy(self)
	for cl in _carpet_lines:
		if is_instance_valid(cl["node"]):
			(cl["node"] as Node3D).queue_free()
	_carpet_lines.clear()

	var center := global_position
	AudioManager.play_3d("explosion", center, 3.5, 0.02)
	VFXPool.spawn_shockwave(center, 7.2, Color(0.28, 0.92, 1.0), 0.55)
	VFXPool.spawn_impact_sparks(center, Vector3.UP, Color(0.45, 0.95, 1.0), 26, 10.5)
	GameData.on_enemy_killed(true, 1400, global_position)
	boss_defeated.emit()
	queue_free()
