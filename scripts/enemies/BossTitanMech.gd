class_name BossTitanMech
extends Node3D
## Final Boss Option A: TITAN-09 JUDICATOR Heavy Siege Mech
## Multi-phase VR Boss featuring destructible Shoulder Pylons, Gatling Sweep, Telegraphed Mortars,
## Sliding Chest Armor Hatch revealing the 3.0x Critical Reactor Core, and full v2.0 Relic status compatibility.

signal boss_defeated

var max_hp: float = 1750.0
var hp: float = 1750.0
var left_pylon_hp: float = 280.0
var right_pylon_hp: float = 280.0
var is_dead: bool = false
var target_player: Node3D = null

var visual_root: Node3D
var torso_pivot: Node3D
var gatling_barrel: Node3D
var left_pylon_node: Node3D
var right_pylon_node: Node3D
var chest_door_left: Node3D
var chest_door_right: Node3D
var core_hitbox: Area3D
var core_mesh: MeshInstance3D
var boss_hp_bar: MeshInstance3D
var boss_status_label: Label3D

enum Phase { GATLING_SWEEP, MORTAR_SALVO, CORE_EXPOSED }
var _phase: Phase = Phase.GATLING_SWEEP
var _phase_timer: float = 3.2
var _fire_accum: float = 0.0
var _walk_cycle: float = 0.0
var _stun_timer: float = 0.0
var _cryo_frozen_timer: float = 0.0
var _burn_dps: float = 0.0
var _burn_timer: float = 0.0
var _neuro_toxin_stacks: int = 0
var _toxin_accum: float = 0.0
var _resonance_spikes: int = 0
var _flechette_embedded: bool = false
var _active_mortars: Array[Dictionary] = []
var _move_query := PhysicsRayQueryParameters3D.new()

func _init() -> void:
	_move_query.collision_mask = (1 << 0)

func setup_boss(spawn_pos: Vector3, player_ref: Node3D) -> void:
	target_player = player_ref
	global_position = spawn_pos
	add_to_group("enemies")
	GameData.register_enemy(self)
	add_to_group("bosses")
	var diff := GameData.get_difficulty_enemy_hp_mult()
	max_hp = 1750.0 * diff
	hp = max_hp
	left_pylon_hp = 270.0 * diff
	right_pylon_hp = 270.0 * diff
	_build_mech_geometry()

func _build_mech_geometry() -> void:
	visual_root = Node3D.new()
	visual_root.scale = Vector3(1.22, 1.22, 1.22)
	add_child(visual_root)

	var mat_hull := MaterialFactory.mat_dark_armor(Color(0.16, 0.18, 0.23))
	var mat_heavy := MaterialFactory.mat_lab_wall(Color(0.36, 0.39, 0.45), Vector3(2, 2, 1))
	var mat_hazard := MaterialFactory.mat_hazard(Vector3(2, 1, 1))
	var mat_red := MaterialFactory.mat_neon(Color(1.0, 0.22, 0.14), 3.0)
	var mat_amber := MaterialFactory.mat_neon(Color(1.0, 0.65, 0.12), 2.8)

	for sx in [-0.58, 0.58]:
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.42, 0.18, 0.62), Vector3(sx, 0.09, 0), mat_hull)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.32, 1.25, 0.38), Vector3(sx, 0.75, 0.05), mat_heavy)

	WeaponMeshBuilder._add_box(visual_root, Vector3(1.25, 0.32, 0.75), Vector3(0, 1.42, 0), mat_hull)
	_add_hitbox(visual_root, "armor", Vector3(1.55, 1.50, 0.80), Vector3(0, 0.78, 0))

	torso_pivot = Node3D.new()
	torso_pivot.position = Vector3(0, 1.62, 0)
	visual_root.add_child(torso_pivot)

	WeaponMeshBuilder._add_box(torso_pivot, Vector3(1.48, 1.25, 0.92), Vector3(0, 0.64, 0), mat_heavy)
	WeaponMeshBuilder._add_box(torso_pivot, Vector3(1.52, 0.16, 0.96), Vector3(0, 0.12, 0), mat_hazard)
	WeaponMeshBuilder._add_box(torso_pivot, Vector3(0.56, 0.32, 0.48), Vector3(0, 1.38, -0.15), mat_hull)
	WeaponMeshBuilder._add_box(torso_pivot, Vector3(0.48, 0.10, 0.12), Vector3(0, 1.38, -0.38), mat_red)
	_add_hitbox(torso_pivot, "armor", Vector3(1.48, 1.32, 0.92), Vector3(0, 0.66, 0))
	_add_hitbox(torso_pivot, "head", Vector3(0.54, 0.34, 0.48), Vector3(0, 1.38, -0.15))

	core_mesh = MeshInstance3D.new()
	core_mesh.mesh = MaterialFactory.make_low_sphere(0.28, 12, 6)
	core_mesh.position = Vector3(0, 0.68, -0.36)
	core_mesh.material_override = MaterialFactory.mat_neon(Color(1.0, 0.36, 0.08), 4.2)
	torso_pivot.add_child(core_mesh)

	core_hitbox = _add_hitbox(torso_pivot, "core", Vector3(0.56, 0.56, 0.38), Vector3(0, 0.68, -0.44))
	core_hitbox.monitorable = false

	chest_door_left = Node3D.new()
	chest_door_left.position = Vector3(-0.18, 0.68, -0.48)
	torso_pivot.add_child(chest_door_left)
	WeaponMeshBuilder._add_box(chest_door_left, Vector3(0.36, 0.58, 0.08), Vector3.ZERO, mat_hazard)

	chest_door_right = Node3D.new()
	chest_door_right.position = Vector3(0.18, 0.68, -0.48)
	torso_pivot.add_child(chest_door_right)
	WeaponMeshBuilder._add_box(chest_door_right, Vector3(0.36, 0.58, 0.08), Vector3.ZERO, mat_hazard)

	left_pylon_node = Node3D.new()
	left_pylon_node.position = Vector3(-0.88, 1.36, 0.0)
	torso_pivot.add_child(left_pylon_node)
	WeaponMeshBuilder._add_box(left_pylon_node, Vector3(0.36, 0.44, 0.46), Vector3.ZERO, mat_hull)
	WeaponMeshBuilder._add_box(left_pylon_node, Vector3(0.24, 0.28, 0.50), Vector3.ZERO, mat_amber)
	_add_hitbox(left_pylon_node, "left_pylon", Vector3(0.42, 0.48, 0.52), Vector3.ZERO)

	right_pylon_node = Node3D.new()
	right_pylon_node.position = Vector3(0.88, 1.36, 0.0)
	torso_pivot.add_child(right_pylon_node)
	WeaponMeshBuilder._add_box(right_pylon_node, Vector3(0.36, 0.44, 0.46), Vector3.ZERO, mat_hull)
	WeaponMeshBuilder._add_box(right_pylon_node, Vector3(0.24, 0.28, 0.50), Vector3.ZERO, mat_amber)
	_add_hitbox(right_pylon_node, "right_pylon", Vector3(0.42, 0.48, 0.52), Vector3.ZERO)

	gatling_barrel = Node3D.new()
	gatling_barrel.position = Vector3(0.98, 0.62, -0.55)
	torso_pivot.add_child(gatling_barrel)
	WeaponMeshBuilder._add_box(gatling_barrel, Vector3(0.30, 0.30, 0.55), Vector3(0, 0, 0.22), mat_hull)
	for angle in [0, 90, 180, 270]:
		var rad := deg_to_rad(float(angle))
		WeaponMeshBuilder._add_cyl_z(gatling_barrel, 0.036, 0.85, Vector3(cos(rad) * 0.08, sin(rad) * 0.08, -0.35), MaterialFactory.mat_gun_steel())

	var mortar_arm := Node3D.new()
	mortar_arm.position = Vector3(-0.98, 0.62, -0.45)
	torso_pivot.add_child(mortar_arm)
	WeaponMeshBuilder._add_box(mortar_arm, Vector3(0.34, 0.36, 0.85), Vector3.ZERO, mat_hull)
	WeaponMeshBuilder._add_cyl_z(mortar_arm, 0.11, 0.65, Vector3(0, 0, -0.45), mat_red)

	var bar_root := Node3D.new()
	bar_root.position = Vector3(0, 2.15, 0)
	torso_pivot.add_child(bar_root)
	boss_status_label = HoloUI.make_label(bar_root, "TITAN-09 审判者重装机甲", Vector3(0, 0.20, 0), 34, Color(1.0, 0.38, 0.24))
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
	boss_hp_bar.material_override = MaterialFactory.mat_neon(Color(1.0, 0.24, 0.18), 2.0)
	bar_root.add_child(boss_hp_bar)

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
	_update_mortars(delta)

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
	var to_p := p_head - global_position
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	if flat.length_squared() > 0.01:
		var yaw := atan2(-flat.x, -flat.z)
		rotation.y = lerp_angle(rotation.y, yaw, delta * 2.2)

	_walk_cycle += delta * 1.1
	var strafe := global_transform.basis.x * sin(_walk_cycle) * 1.15 * delta
	_move_query.from = global_position + Vector3(0, 1.2, 0)
	_move_query.to = global_position + Vector3(0, 1.2, 0) + strafe.normalized() * 1.4
	if get_world_3d().direct_space_state.intersect_ray(_move_query).is_empty():
		global_position += strafe

	_phase_timer -= delta
	match _phase:
		Phase.GATLING_SWEEP:
			_set_core_doors_open(false, delta)
			gatling_barrel.rotate_z(delta * 14.0)
			_fire_accum += delta
			var fire_rate := 0.20 if (left_pylon_hp > 0.0 or right_pylon_hp > 0.0) else 0.28
			if _fire_accum >= fire_rate:
				_fire_accum = 0.0
				_fire_gatling_bolt(p_head)
			if _phase_timer <= 0.0:
				_phase = Phase.MORTAR_SALVO
				_phase_timer = 2.4
				_spawn_telegraphed_mortars(p_head)

		Phase.MORTAR_SALVO:
			_set_core_doors_open(false, delta)
			if _phase_timer <= 0.0:
				_phase = Phase.CORE_EXPOSED
				_phase_timer = 4.6
				HoloUI.set_label_text(boss_status_label, "TITAN-09 [反应堆过热核心暴露!!]")
				boss_status_label.modulate = Color(1.0, 0.78, 0.18)
				AudioManager.play_3d("shield_break", core_mesh.global_position, 1.5, 0.1)

		Phase.CORE_EXPOSED:
			_set_core_doors_open(true, delta)
			core_mesh.scale = Vector3.ONE * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.015))
			if _phase_timer <= 0.0:
				_phase = Phase.GATLING_SWEEP
				_phase_timer = 3.8
				HoloUI.set_label_text(boss_status_label, "TITAN-09 审判者重装机甲")
				boss_status_label.modulate = Color(1.0, 0.38, 0.24)

func _set_core_doors_open(open_state: bool, delta: float) -> void:
	var target_x := 0.48 if open_state else 0.18
	chest_door_left.position.x = lerpf(chest_door_left.position.x, -target_x, delta * 8.0)
	chest_door_right.position.x = lerpf(chest_door_right.position.x, target_x, delta * 8.0)
	core_hitbox.monitorable = open_state

func _fire_gatling_bolt(p_head: Vector3) -> void:
	var muz := gatling_barrel.global_position + (-gatling_barrel.global_transform.basis.z) * 0.75
	var spread := Vector3(randf_range(-0.08, 0.08), randf_range(-0.04, 0.04), randf_range(-0.08, 0.08))
	var dir := ((p_head - muz).normalized() + spread).normalized()
	VFXPool.spawn_enemy_bolt(muz, dir, 16.0, 12.0, Color(1.0, 0.38, 0.12), 1.25)
	AudioManager.play_3d("enemy_fire", muz, 0.0, 0.08)

func _spawn_telegraphed_mortars(p_head: Vector3) -> void:
	var count := 2 if (left_pylon_hp <= 0.0 and right_pylon_hp <= 0.0) else 3
	for i in range(count):
		var offset := Vector3.ZERO if i == 0 else Vector3(randf_range(-3.2, 3.2), 0, randf_range(-3.2, 3.2))
		var ground_pos := Vector3(p_head.x + offset.x, 0.04, p_head.z + offset.z)
		var ring := WeaponMeshBuilder._make_holo_ring(1.85, Color(1.0, 0.18, 0.14, 0.85))
		ring.rotation_degrees.x = 90.0
		get_parent().add_child(ring)
		ring.global_position = ground_pos
		_active_mortars.append({"pos": ground_pos, "timer": 1.45 + i * 0.25, "ring": ring})
	AudioManager.play_3d("sniper_charge", global_position + Vector3(0, 2.2, 0), 2.5, 0.05)

func _update_mortars(delta: float) -> void:
	for i in range(_active_mortars.size() - 1, -1, -1):
		var m: Dictionary = _active_mortars[i]
		m["timer"] = float(m["timer"]) - delta
		var ring: Node3D = m["ring"]
		if is_instance_valid(ring):
			var pulse := 0.85 + 0.15 * sin(float(m["timer"]) * 24.0)
			ring.scale = Vector3(pulse, pulse, pulse)
		if float(m["timer"]) <= 0.0:
			var pos: Vector3 = m["pos"]
			if is_instance_valid(ring):
				ring.queue_free()
			AudioManager.play_3d("explosion", pos, 2.0, 0.06)
			VFXPool.spawn_shockwave(pos, 2.1, Color(1.0, 0.32, 0.12), 0.32)
			VFXPool.spawn_impact_sparks(pos, Vector3.UP, Color(1.0, 0.52, 0.15), 10, 7.5)
			if is_instance_valid(target_player):
				var p_pos := (target_player.get("xr_camera") as Node3D).global_position if target_player.get("xr_camera") else target_player.global_position
				var flat_d := Vector2(p_pos.x - pos.x, p_pos.z - pos.z).length()
				if flat_d <= 1.85 and target_player.has_method("receive_enemy_damage"):
					target_player.call("receive_enemy_damage", 22.0, pos)
			_active_mortars.remove_at(i)

func on_hitbox_shot(zone: String, base_dmg: float, hs_mult: float, _shield_mult: float, hit_pos: Vector3, hit_normal: Vector3, _dir: Vector3) -> Dictionary:
	if is_dead:
		return {"killed": false, "crit": false, "shield": false}

	var is_crit := (_cryo_frozen_timer > 0.0)
	var mult := 0.75
	if GameData.get_perk_stacks("armor_piercer") > 0:
		mult = 1.15

	if zone == "core":
		is_crit = true
		mult = hs_mult * 1.45
	elif zone == "head":
		is_crit = true
		mult = hs_mult * 0.95
	elif zone == "left_pylon" and left_pylon_hp > 0.0:
		is_crit = true
		mult = 1.65
		left_pylon_hp -= base_dmg * mult
		if left_pylon_hp <= 0.0 and is_instance_valid(left_pylon_node):
			_shatter_pylon(left_pylon_node, hit_pos)
	elif zone == "right_pylon" and right_pylon_hp > 0.0:
		is_crit = true
		mult = 1.65
		right_pylon_hp -= base_dmg * mult
		if right_pylon_hp <= 0.0 and is_instance_valid(right_pylon_node):
			_shatter_pylon(right_pylon_node, hit_pos)

	var dmg := base_dmg * mult
	hp -= dmg

	if is_crit:
		AudioManager.play_3d("hit_headshot", hit_pos, 1.5, 0.04)
		VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(1.0, 0.78, 0.2), 8, 6.5)
		VFXPool.spawn_damage_number(hit_pos, "核心弱点 %d!" % int(round(dmg)), Color(1.0, 0.78, 0.18), true)
	else:
		AudioManager.play_3d("hit_armor", hit_pos, -1.0, 0.06)
		VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(0.85, 0.88, 0.95), 4, 4.2)
		VFXPool.spawn_damage_number(hit_pos, "%d" % int(round(dmg)), Color(0.85, 0.90, 0.96), false)

	_refresh_boss_bar()
	if hp <= 0.0:
		_die()
		return {"killed": true, "crit": is_crit, "shield": false}
	return {"killed": false, "crit": is_crit, "shield": false}

func _shatter_pylon(pylon: Node3D, hit_pos: Vector3) -> void:
	AudioManager.play_3d("explosion", hit_pos, 1.5, 0.05)
	VFXPool.spawn_shockwave(hit_pos, 2.4, Color(1.0, 0.55, 0.15), 0.3)
	pylon.queue_free()
	_force_core_stagger()
	if GameData.has_relic("sg_shield_shatter_nova"):
		apply_direct_perk_damage(165.0, Color(0.25, 0.95, 1.0))

func _force_core_stagger() -> void:
	_phase = Phase.CORE_EXPOSED
	_phase_timer = 5.2
	HoloUI.set_label_text(boss_status_label, "TITAN-09 [护甲发生器损毁 - 核心暴露!]")
	boss_status_label.modulate = Color(1.0, 0.78, 0.18)

func strip_all_shields() -> void:
	_force_core_stagger()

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
	VFXPool.spawn_damage_number(global_position + Vector3(0, 2.5, 0), "%d" % int(round(dmg)), col, false)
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
	VFXPool.spawn_damage_number(global_position + Vector3(0, 2.6, 0), "重爆 %d!" % int(round(dmg * 1.25)), Color(1.0, 0.55, 0.15), true)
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
	for m in _active_mortars:
		if is_instance_valid(m["ring"]):
			(m["ring"] as Node3D).queue_free()
	_active_mortars.clear()

	var center := global_position + Vector3(0, 1.8, 0)
	AudioManager.play_3d("explosion", center, 3.5, 0.02)
	VFXPool.spawn_shockwave(center, 6.8, Color(1.0, 0.52, 0.12), 0.55)
	VFXPool.spawn_impact_sparks(center, Vector3.UP, Color(1.0, 0.75, 0.2), 26, 10.5)
	GameData.on_enemy_killed(true, 1400, global_position)
	boss_defeated.emit()
	queue_free()
