class_name TacticalEnemy
extends Node3D
## Tactical AI Combatant supporting 8 distinct VR combat archetypes:
## 1. "trooper": Cover-seeking rifleman with crouch-hide, lean-peek, telegraph flash, and 3-round burst
## 2. "enforcer": Energy-shield breacher advancing steadily with destructible/bypassable holo riot shield
## 3. "drone": Agile hovering aerial hunter drone strafing 3D space
## 4. "sniper": High-ground marksman with visible tracking laser sight & railgun telegraph
## 5. "berserker": High-speed zig-zagging twin-plasma-blade rusher forcing close-quarters target priority
## 6. "grenadier": Heavy ordnance specialist lobbing telegraphed plasma mortar globes over cover
## 7. "medic_drone": Hovering emerald support drone projecting shield/repair tether beams to nearby allies
## 8. "elite_warden": 1.32x Black-Gold Elite Commander with frontal shield, 3-way plasma fan, and phase-blink

signal defeated(enemy: TacticalEnemy, was_headshot: bool)

var archetype: String = "trooper"
var max_hp: float = 90.0
var hp: float = 90.0
var max_shield_hp: float = 0.0
var shield_hp: float = 0.0
var is_dead: bool = false
var is_bounty_target: bool = false

var target_player: Node3D = null
var cover_points: Array[Vector3] = []
var assigned_cover: Vector3 = Vector3.ZERO
var has_cover: bool = false

# Visual & articulated sub-nodes
var visual_root: Node3D
var head_node: Node3D
var muzzle_node: Marker3D
var telegraph_orb: MeshInstance3D
var shield_root: Node3D
var shield_area: Area3D
var sniper_laser: MeshInstance3D
var medic_beam: MeshInstance3D
var bounty_halo: MeshInstance3D
var cryo_shell: MeshInstance3D
var hp_bar_fill: MeshInstance3D
var shield_bar_fill: MeshInstance3D

# Tactical state machine
var _ai_timer: float = 0.8
var _burst_remaining: int = 0
var _burst_cooldown: float = 0.0
var _is_ducking: bool = false
var _strafe_phase: float = 0.0
var _sniper_charge: float = 0.0
var _sniper_locked_dir: Vector3 = Vector3.FORWARD
var _flinch_pitch: float = 0.0
var _stun_timer: float = 0.0
var _cryo_frozen_timer: float = 0.0
var _burn_dps: float = 0.0
var _burn_timer: float = 0.0
var _neuro_toxin_stacks: int = 0
var _toxin_tick_accum: float = 0.0
var _resonance_spikes: int = 0
var _flechette_embedded: bool = false
var _base_hover_y: float = 2.1
var _warden_blink_cd: float = 4.2
var _active_mortars: Array[Dictionary] = []

# Pre-allocated physics ray queries (Zero GC on Pico 4!)
var _move_query := PhysicsRayQueryParameters3D.new()
var _laser_query := PhysicsRayQueryParameters3D.new()

func _init() -> void:
	_move_query.collision_mask = (1 << 0)
	_laser_query.collision_mask = (1 << 0)

func setup_enemy(type_id: String, spawn_pos: Vector3, player_ref: Node3D, room_covers: Array[Vector3] = [], hp_scale: float = 1.0) -> void:
	archetype = type_id
	target_player = player_ref
	cover_points = room_covers
	add_to_group("enemies")
	_strafe_phase = randf() * TAU

	var diff_mult := GameData.get_difficulty_enemy_hp_mult() * hp_scale
	match archetype:
		"enforcer":
			max_hp = 125.0 * diff_mult
			max_shield_hp = 145.0 * diff_mult
		"drone":
			max_hp = 68.0 * diff_mult
			_base_hover_y = randf_range(1.85, 2.55)
		"sniper":
			max_hp = 82.0 * diff_mult
		"berserker":
			max_hp = 96.0 * diff_mult
		"grenadier":
			max_hp = 138.0 * diff_mult
		"medic_drone":
			max_hp = 78.0 * diff_mult
			max_shield_hp = 55.0 * diff_mult
			_base_hover_y = randf_range(2.05, 2.65)
		"elite_warden":
			max_hp = 310.0 * diff_mult
			max_shield_hp = 210.0 * diff_mult
		_:
			max_hp = 92.0 * diff_mult

	hp = max_hp
	shield_hp = max_shield_hp
	global_position = spawn_pos
	if archetype in ["drone", "medic_drone"]:
		global_position.y = _base_hover_y

	_build_visuals_and_hitboxes()
	_pick_tactical_cover()
	_ai_timer = randf_range(0.55, 1.35)

func mark_as_bounty_target() -> void:
	if is_bounty_target or not is_instance_valid(visual_root):
		return
	is_bounty_target = true
	bounty_halo = WeaponMeshBuilder._make_holo_ring(0.42, Color(1.0, 0.82, 0.16, 0.92))
	bounty_halo.rotation_degrees.x = 90.0
	bounty_halo.position = Vector3(0, 0.48 if archetype in ["drone", "medic_drone"] else 2.08, 0)
	visual_root.add_child(bounty_halo)

func _build_visuals_and_hitboxes() -> void:
	visual_root = Node3D.new()
	if archetype == "elite_warden":
		visual_root.scale = Vector3(1.28, 1.28, 1.28)
	add_child(visual_root)

	var armor_dark := MaterialFactory.mat_dark_armor(Color(0.14, 0.17, 0.22))
	var armor_plate := MaterialFactory.mat_lab_wall(Color(0.32, 0.36, 0.42), Vector3(1, 1, 1))
	var visor_col := Color(1.0, 0.26, 0.18)

	match archetype:
		"enforcer":
			visor_col = Color(0.18, 0.85, 1.0)
			armor_plate = MaterialFactory.mat_dark_armor(Color(0.20, 0.28, 0.36))
		"sniper":
			visor_col = Color(1.0, 0.15, 0.35)
			armor_plate = MaterialFactory.mat_dark_armor(Color(0.24, 0.16, 0.24))
		"drone":
			visor_col = Color(1.0, 0.55, 0.12)
		"berserker":
			visor_col = Color(1.0, 0.16, 0.08)
			armor_plate = MaterialFactory.mat_dark_armor(Color(0.28, 0.12, 0.12))
		"grenadier":
			visor_col = Color(1.0, 0.68, 0.14)
			armor_plate = MaterialFactory.mat_dark_armor(Color(0.26, 0.24, 0.18))
		"medic_drone":
			visor_col = Color(0.18, 1.0, 0.58)
			armor_plate = MaterialFactory.mat_lab_wall(Color(0.75, 0.92, 0.86), Vector3(1, 1, 1))
		"elite_warden":
			visor_col = Color(1.0, 0.78, 0.18)
			armor_plate = MaterialFactory.mat_dark_armor(Color(0.12, 0.11, 0.15))
			armor_dark = MaterialFactory.mat_neon(Color(0.88, 0.66, 0.16), 1.4)

	var mat_visor := MaterialFactory.mat_neon(visor_col, 2.6)

	if archetype in ["drone", "medic_drone"]:
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.44, 0.20, 0.46), Vector3.ZERO, armor_plate)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.22, 0.10, 0.12), Vector3(0, 0.0, -0.24), mat_visor)
		if archetype == "medic_drone":
			# Glowing medical cross emblem on top chassis + tether beam!
			WeaponMeshBuilder._add_box(visual_root, Vector3(0.26, 0.03, 0.08), Vector3(0, 0.11, 0), mat_visor)
			WeaponMeshBuilder._add_box(visual_root, Vector3(0.08, 0.03, 0.26), Vector3(0, 0.11, 0), mat_visor)
			medic_beam = MeshInstance3D.new()
			var mbm := BoxMesh.new()
			mbm.size = Vector3(0.028, 0.028, 1.0)
			medic_beam.mesh = mbm
			medic_beam.material_override = MaterialFactory.mat_unshaded(Color(0.20, 1.0, 0.58, 0.62), true)
			medic_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			medic_beam.visible = false
			add_child(medic_beam)

		for sx in [-0.28, 0.28]:
			var rotor := WeaponMeshBuilder._make_holo_ring(0.16, Color(visor_col.r, visor_col.g, visor_col.b, 0.75))
			rotor.rotation_degrees.x = 90.0
			rotor.position = Vector3(sx, 0.04, 0.0)
			visual_root.add_child(rotor)

		_add_hitbox(visual_root, "body", Vector3(0.52, 0.30, 0.50), Vector3.ZERO)
		_add_hitbox(visual_root, "head", Vector3(0.26, 0.20, 0.22), Vector3(0, 0.0, -0.22))
		muzzle_node = Marker3D.new()
		muzzle_node.position = Vector3(0, -0.08, -0.28)
		visual_root.add_child(muzzle_node)
		_build_overhead_bars(Vector3(0, 0.32, 0))
	else:
		# Bipedal Mechanical Tactical Combat Android
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.14, 0.78, 0.16), Vector3(-0.12, 0.39, 0), armor_dark)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.14, 0.78, 0.16), Vector3(0.12, 0.39, 0), armor_dark)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.36, 0.16, 0.22), Vector3(0, 0.84, 0), armor_dark)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.44, 0.50, 0.26), Vector3(0, 1.16, 0), armor_plate)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.20, 0.12, 0.28), Vector3(0, 1.22, 0), mat_visor)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.16, 0.18, 0.20), Vector3(-0.30, 1.32, 0), armor_plate)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.16, 0.18, 0.20), Vector3(0.30, 1.32, 0), armor_plate)

		if archetype == "berserker":
			# Twin Glowing Plasma Wrist Blades!
			for sx in [-0.32, 0.32]:
				WeaponMeshBuilder._add_box(visual_root, Vector3(0.10, 0.36, 0.12), Vector3(sx, 1.10, -0.14), armor_dark)
				WeaponMeshBuilder._add_box(visual_root, Vector3(0.03, 0.09, 0.62), Vector3(sx, 1.06, -0.44), mat_visor)
		elif archetype == "grenadier":
			# Heavy Drum Mortar Launcher + Back Ammo Pack
			WeaponMeshBuilder._add_box(visual_root, Vector3(0.34, 0.38, 0.18), Vector3(0, 1.22, 0.20), MaterialFactory.mat_hazard(Vector3(2, 2, 1)))
			WeaponMeshBuilder._add_box(visual_root, Vector3(0.16, 0.16, 0.62), Vector3(0.20, 1.20, -0.36), MaterialFactory.mat_gun_steel())
			WeaponMeshBuilder._add_cyl_z(visual_root, 0.09, 0.28, Vector3(0.20, 1.20, -0.58), mat_visor)
		else:
			WeaponMeshBuilder._add_box(visual_root, Vector3(0.11, 0.42, 0.12), Vector3(0.26, 1.12, -0.18), armor_dark)
			WeaponMeshBuilder._add_box(visual_root, Vector3(0.08, 0.10, 0.58), Vector3(0.18, 1.20, -0.36), MaterialFactory.mat_gun_steel())

		if archetype == "elite_warden":
			# Commander Shoulder Fin Crests
			WeaponMeshBuilder._add_box(visual_root, Vector3(0.08, 0.34, 0.24), Vector3(-0.36, 1.50, 0.04), mat_visor)
			WeaponMeshBuilder._add_box(visual_root, Vector3(0.08, 0.34, 0.24), Vector3(0.36, 1.50, 0.04), mat_visor)

		head_node = Node3D.new()
		head_node.position = Vector3(0, 1.56, 0)
		visual_root.add_child(head_node)
		WeaponMeshBuilder._add_box(head_node, Vector3(0.23, 0.25, 0.25), Vector3.ZERO, armor_plate)
		WeaponMeshBuilder._add_box(head_node, Vector3(0.24, 0.075, 0.14), Vector3(0, 0.02, -0.07), mat_visor)

		_add_hitbox(visual_root, "body", Vector3(0.48, 1.36, 0.34), Vector3(0, 0.72, 0))
		_add_hitbox(head_node, "head", Vector3(0.28, 0.30, 0.30), Vector3.ZERO)

		muzzle_node = Marker3D.new()
		muzzle_node.position = Vector3(0.18, 1.22, -0.68)
		visual_root.add_child(muzzle_node)

		if archetype in ["enforcer", "elite_warden"]:
			shield_root = Node3D.new()
			shield_root.position = Vector3(-0.08, 0.96, -0.46)
			visual_root.add_child(shield_root)

			var sh_col := Color(1.0, 0.76, 0.18, 0.65) if archetype == "elite_warden" else Color(0.15, 0.82, 1.0, 0.68)
			var sh_w := 0.66 if archetype == "elite_warden" else 0.76
			var sh_mesh := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = Vector3(sh_w, 1.24, 0.035)
			sh_mesh.mesh = sbm
			sh_mesh.material_override = MaterialFactory.mat_energy_shield(sh_col)
			shield_root.add_child(sh_mesh)

			WeaponMeshBuilder._add_box(shield_root, Vector3(sh_w + 0.02, 0.045, 0.05), Vector3(0, 0.62, 0), armor_dark)
			WeaponMeshBuilder._add_box(shield_root, Vector3(sh_w + 0.02, 0.045, 0.05), Vector3(0, -0.62, 0), armor_dark)

			shield_area = Area3D.new()
			shield_area.collision_layer = (1 << 3) # Layer 4: EnemyShield
			shield_area.collision_mask = 0
			shield_area.set_meta("hit_receiver", self)
			shield_area.set_meta("hit_zone", "shield")
			var scol := CollisionShape3D.new()
			var sbox := BoxShape3D.new()
			sbox.size = Vector3(sh_w, 1.24, 0.06)
			scol.shape = sbox
			shield_area.add_child(scol)
			shield_root.add_child(shield_area)

		if archetype == "sniper":
			sniper_laser = MeshInstance3D.new()
			var lbm := BoxMesh.new()
			lbm.size = Vector3(0.008, 0.008, 1.0)
			sniper_laser.mesh = lbm
			sniper_laser.material_override = MaterialFactory.mat_unshaded(Color(1.0, 0.12, 0.22, 0.72), true)
			sniper_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sniper_laser.visible = false
			add_child(sniper_laser)

		_build_overhead_bars(Vector3(0, 1.88, 0))

	telegraph_orb = MeshInstance3D.new()
	telegraph_orb.mesh = MaterialFactory.make_low_sphere(0.065, 8, 4)
	telegraph_orb.material_override = MaterialFactory.mat_neon(visor_col, 3.5)
	telegraph_orb.visible = false
	muzzle_node.add_child(telegraph_orb)

func _add_hitbox(parent: Node3D, zone: String, box_size: Vector3, pos: Vector3) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = (1 << 2) # Layer 3: EnemyHitbox
	area.collision_mask = 0
	area.position = pos
	area.set_meta("hit_receiver", self)
	area.set_meta("hit_zone", zone)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	area.add_child(col)
	parent.add_child(area)
	return area

func _build_overhead_bars(offset: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = offset
	visual_root.add_child(holder)

	var bg := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.54, 0.048, 0.01)
	bg.mesh = bm
	bg.material_override = MaterialFactory.mat_unshaded(Color(0.05, 0.07, 0.10, 0.85), true)
	holder.add_child(bg)

	hp_bar_fill = MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(0.52, 0.036, 0.014)
	hp_bar_fill.mesh = hbm
	var hp_col := Color(1.0, 0.78, 0.18) if archetype == "elite_warden" else Color(1.0, 0.28, 0.22)
	hp_bar_fill.material_override = MaterialFactory.mat_unshaded(hp_col)
	holder.add_child(hp_bar_fill)

	shield_bar_fill = MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(0.52, 0.024, 0.014)
	shield_bar_fill.mesh = sbm
	shield_bar_fill.position = Vector3(0, 0.042, 0)
	shield_bar_fill.material_override = MaterialFactory.mat_unshaded(Color(0.22, 0.88, 1.0))
	shield_bar_fill.visible = shield_hp > 0.0
	holder.add_child(shield_bar_fill)

func _pick_tactical_cover() -> void:
	if not (archetype in ["trooper", "grenadier"]) or cover_points.is_empty():
		has_cover = false
		return
	var best_pt := Vector3.ZERO
	var best_d := 999.0
	for pt in cover_points:
		var d := global_position.distance_to(pt)
		if d < best_d and d < 12.0:
			best_d = d
			best_pt = pt
	if best_d < 12.0:
		assigned_cover = best_pt
		has_cover = true

# === TACTICAL AI LOOP ===

func _physics_process(raw_delta: float) -> void:
	if is_dead:
		return

	var delta := raw_delta * GameData.enemy_time_scale

	if not _active_mortars.is_empty():
		_tick_grenadier_mortars(delta)

	# Plasma burn DoT
	if _burn_timer > 0.0:
		_burn_timer -= delta
		hp -= _burn_dps * delta
		_refresh_bars()
		if hp <= 0.0:
			_die(false)
			return

	# Neuro-Toxin DoT (#31 smg_neuro_toxin)
	if _neuro_toxin_stacks > 0:
		_toxin_tick_accum += delta
		if _toxin_tick_accum >= 0.5:
			var t_dt := _toxin_tick_accum
			_toxin_tick_accum = 0.0
			var tox_dmg := float(_neuro_toxin_stacks) * 4.5 * t_dt
			hp -= tox_dmg
			VFXPool.spawn_damage_number(global_position + Vector3(0, 1.35, 0), "毒-%d" % maxi(1, int(round(tox_dmg))), Color(0.28, 1.0, 0.45), false)
			_refresh_bars()
			if hp <= 0.0:
				_die(false)
				return

	_flinch_pitch = move_toward(_flinch_pitch, 0.0, delta * 3.5)
	visual_root.rotation.x = _flinch_pitch

	if is_instance_valid(bounty_halo):
		bounty_halo.rotate_z(delta * 2.8)

	# Cryo Stasis Freeze (#38 sd_cryo_stasis_nade)
	if _cryo_frozen_timer > 0.0:
		_cryo_frozen_timer -= delta
		if _cryo_frozen_timer <= 0.0 and is_instance_valid(cryo_shell):
			cryo_shell.visible = false
		telegraph_orb.visible = false
		if is_instance_valid(sniper_laser):
			sniper_laser.visible = false
		if is_instance_valid(medic_beam):
			medic_beam.visible = false
		return

	if _stun_timer > 0.0:
		_stun_timer -= delta
		telegraph_orb.visible = false
		if is_instance_valid(sniper_laser):
			sniper_laser.visible = false
		if is_instance_valid(medic_beam):
			medic_beam.visible = false
		return

	if not is_instance_valid(target_player):
		return

	var aim_pos := _get_target_aim_pos()
	var to_target := aim_pos - global_position
	var flat_to_target := Vector3(to_target.x, 0.0, to_target.z)
	var dist := flat_to_target.length()

	if flat_to_target.length_squared() > 0.01:
		var target_yaw := atan2(-flat_to_target.x, -flat_to_target.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, delta * (4.5 if archetype == "enforcer" else 7.8))

	if is_instance_valid(hp_bar_fill):
		var bar_holder := hp_bar_fill.get_parent() as Node3D
		var real_head := _get_player_head_pos()
		bar_holder.look_at(real_head, Vector3.UP)
		bar_holder.rotate_object_local(Vector3.UP, PI)

	var move_mult := 0.65 if _flechette_embedded else 1.0

	match archetype:
		"drone":
			_tick_drone(delta * move_mult, aim_pos, dist)
		"medic_drone":
			_tick_medic_drone(delta * move_mult, aim_pos, dist)
		"enforcer":
			_tick_enforcer(delta * move_mult, aim_pos, dist)
		"sniper":
			_tick_sniper(delta, aim_pos)
		"berserker":
			_tick_berserker(delta * move_mult, aim_pos, dist)
		"grenadier":
			_tick_grenadier(delta * move_mult, aim_pos, dist)
		"elite_warden":
			_tick_elite_warden(delta * move_mult, aim_pos, dist)
		_:
			_tick_trooper(delta * move_mult, aim_pos, dist)

func _tick_trooper(delta: float, aim_pos: Vector3, dist: float) -> void:
	if has_cover and Vector2(global_position.x - assigned_cover.x, global_position.z - assigned_cover.z).length() > 0.45:
		var dir := (assigned_cover - global_position)
		dir.y = 0.0
		_move_safely(dir.normalized() * 3.1 * delta)
		_set_crouch(false)
	else:
		_ai_timer -= delta
		if _is_ducking:
			_set_crouch(true)
			if _ai_timer <= 0.0:
				_is_ducking = false
				_ai_timer = 1.65
				_burst_remaining = 3
				_burst_cooldown = 0.35
				telegraph_orb.visible = true
		else:
			_set_crouch(false)
			if not has_cover:
				_strafe_phase += delta * 1.9
				var side := global_transform.basis.x * sin(_strafe_phase) * 1.6 * delta
				var push := (-global_transform.basis.z if dist > 9.5 else Vector3.ZERO) * 1.8 * delta
				_move_safely(side + push)

			if _burst_remaining > 0:
				_burst_cooldown -= delta
				if _burst_cooldown <= 0.0:
					telegraph_orb.visible = false
					_fire_plasma_bolt(aim_pos, 16.5, 11.0, Color(1.0, 0.30, 0.18))
					_burst_remaining -= 1
					_burst_cooldown = 0.24
			elif _ai_timer <= 0.0:
				if has_cover:
					_is_ducking = true
					_ai_timer = randf_range(0.95, 1.55)
				else:
					_ai_timer = randf_range(1.2, 1.8)
					_burst_remaining = 3
					_burst_cooldown = 0.38
					telegraph_orb.visible = true

func _tick_enforcer(delta: float, aim_pos: Vector3, dist: float) -> void:
	if dist > 3.4:
		var adv := -global_transform.basis.z * (2.15 if shield_hp > 0.0 else 3.2) * delta
		_move_safely(adv)
	_ai_timer -= delta
	if _ai_timer <= 0.30 and _ai_timer > 0.0:
		telegraph_orb.visible = true
	if _ai_timer <= 0.0:
		telegraph_orb.visible = false
		_fire_plasma_bolt(aim_pos, 14.5, 13.5, Color(0.22, 0.85, 1.0))
		_ai_timer = randf_range(1.55, 2.2)

func _tick_drone(delta: float, aim_pos: Vector3, dist: float) -> void:
	_strafe_phase += delta * 2.4
	var side := global_transform.basis.x * cos(_strafe_phase) * 3.2 * delta
	var radial := (-global_transform.basis.z if dist > 8.5 else (global_transform.basis.z if dist < 4.5 else Vector3.ZERO)) * 2.0 * delta
	_move_safely(side + radial)
	global_position.y = _base_hover_y + sin(_strafe_phase * 1.5) * 0.28

	_ai_timer -= delta
	if _ai_timer <= 0.25 and _ai_timer > 0.0:
		telegraph_orb.visible = true
	if _ai_timer <= 0.0:
		telegraph_orb.visible = false
		_fire_plasma_bolt(aim_pos, 19.0, 9.5, Color(1.0, 0.58, 0.14))
		_ai_timer = randf_range(1.25, 1.85)

func _tick_medic_drone(delta: float, aim_pos: Vector3, dist: float) -> void:
	_strafe_phase += delta * 2.1
	var side := global_transform.basis.x * sin(_strafe_phase) * 2.6 * delta
	var keep_back := (global_transform.basis.z if dist < 8.0 else Vector3.ZERO) * 2.0 * delta
	_move_safely(side + keep_back)
	global_position.y = _base_hover_y + cos(_strafe_phase * 1.4) * 0.24

	# Find nearest allied combatant within 10m to repair & shield-boost!
	var ally: TacticalEnemy = null
	var best_score := -1.0
	for n in get_tree().get_nodes_in_group("enemies"):
		if n == self or not (n is TacticalEnemy) or not is_instance_valid(n):
			continue
		var te := n as TacticalEnemy
		if te.is_dead or te.archetype == "medic_drone":
			continue
		var d := global_position.distance_to(te.global_position)
		if d <= 10.5:
			var missing := (te.max_hp - te.hp) + (40.0 if te.shield_hp <= 5.0 else 0.0)
			if missing > best_score:
				best_score = missing
				ally = te

	if is_instance_valid(ally) and is_instance_valid(medic_beam):
		var start_p := global_position + Vector3(0, -0.05, 0)
		var end_p := ally.global_position + (Vector3.ZERO if ally.archetype == "drone" else Vector3(0, 1.15, 0))
		var beam_len := start_p.distance_to(end_p)
		if beam_len > 0.15:
			medic_beam.visible = true
			var mid := (start_p + end_p) * 0.5
			var bdir := (end_p - start_p).normalized()
			var up_ref := Vector3.UP if absf(bdir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
			medic_beam.look_at_from_position(mid, end_p, up_ref)
			medic_beam.scale = Vector3(1.0, 1.0, beam_len)
		ally.hp = minf(ally.max_hp, ally.hp + 14.0 * delta)
		if ally.max_shield_hp <= 0.0:
			ally.max_shield_hp = 40.0
		ally.shield_hp = minf(ally.max_shield_hp, ally.shield_hp + 12.0 * delta)
		ally._refresh_bars()
	else:
		if is_instance_valid(medic_beam):
			medic_beam.visible = false
		_ai_timer -= delta
		if _ai_timer <= 0.0:
			_fire_plasma_bolt(aim_pos, 16.5, 8.5, Color(0.20, 1.0, 0.58))
			_ai_timer = 1.85

func _tick_berserker(delta: float, aim_pos: Vector3, dist: float) -> void:
	_strafe_phase += delta * 6.2
	if dist > 2.05:
		var fwd := -global_transform.basis.z * 4.75 * delta
		var zig := global_transform.basis.x * sin(_strafe_phase) * 2.85 * delta
		_move_safely(fwd + zig)
		telegraph_orb.visible = dist < 3.6
	else:
		_ai_timer -= delta
		telegraph_orb.visible = true
		if _ai_timer <= 0.0:
			_ai_timer = 1.15
			telegraph_orb.visible = false
			var strike_pos := global_position + (-global_transform.basis.z) * 1.1 + Vector3(0, 1.1, 0)
			AudioManager.play_3d("shot_shotgun", strike_pos, -1.0, 0.15)
			VFXPool.spawn_shockwave(strike_pos, 1.8, Color(1.0, 0.22, 0.12), 0.20)
			if strike_pos.distance_to(aim_pos) <= 2.45 and is_instance_valid(target_player) and target_player.has_method("receive_enemy_damage"):
				target_player.call("receive_enemy_damage", 16.0, global_position)

func _tick_grenadier(delta: float, aim_pos: Vector3, dist: float) -> void:
	if has_cover and Vector2(global_position.x - assigned_cover.x, global_position.z - assigned_cover.z).length() > 0.6:
		var dir := (assigned_cover - global_position)
		dir.y = 0.0
		_move_safely(dir.normalized() * 2.4 * delta)
	elif dist < 5.5:
		_move_safely(global_transform.basis.z * 1.8 * delta)

	_ai_timer -= delta
	if _ai_timer <= 0.45 and _ai_timer > 0.0:
		telegraph_orb.visible = true
	if _ai_timer <= 0.0:
		telegraph_orb.visible = false
		_ai_timer = randf_range(2.6, 3.4)
		_launch_grenadier_mortar(aim_pos)

func _launch_grenadier_mortar(aim_pos: Vector3) -> void:
	var land_pos := Vector3(aim_pos.x + randf_range(-0.75, 0.75), 0.04, aim_pos.z + randf_range(-0.75, 0.75))
	var ring := WeaponMeshBuilder._make_holo_ring(1.65, Color(1.0, 0.42, 0.12, 0.85))
	ring.rotation_degrees.x = 90.0
	get_parent().add_child(ring)
	ring.global_position = land_pos

	var orb := MeshInstance3D.new()
	orb.mesh = MaterialFactory.make_low_sphere(0.11, 8, 4)
	orb.material_override = MaterialFactory.mat_neon(Color(1.0, 0.55, 0.12), 3.2)
	get_parent().add_child(orb)
	var start_p := muzzle_node.global_position
	orb.global_position = start_p
	AudioManager.play_3d("grenade_pin", start_p, 1.5, 0.08)
	_active_mortars.append({"start": start_p, "end": land_pos, "t": 0.0, "dur": 1.35, "ring": ring, "orb": orb})

func _tick_grenadier_mortars(delta: float) -> void:
	for i in range(_active_mortars.size() - 1, -1, -1):
		var m: Dictionary = _active_mortars[i]
		m["t"] = float(m["t"]) + delta / float(m["dur"])
		var u := clampf(float(m["t"]), 0.0, 1.0)
		var p0: Vector3 = m["start"]
		var p2: Vector3 = m["end"]
		var p1 := (p0 + p2) * 0.5 + Vector3(0, 3.6, 0)
		var pos := (1.0 - u) * (1.0 - u) * p0 + 2.0 * (1.0 - u) * u * p1 + u * u * p2
		if is_instance_valid(m["orb"]):
			(m["orb"] as Node3D).global_position = pos
		if is_instance_valid(m["ring"]):
			var s := 0.88 + 0.14 * sin(u * 22.0)
			(m["ring"] as Node3D).scale = Vector3(s, s, s)
		if u >= 1.0:
			if is_instance_valid(m["orb"]):
				(m["orb"] as Node3D).queue_free()
			if is_instance_valid(m["ring"]):
				(m["ring"] as Node3D).queue_free()
			AudioManager.play_3d("explosion", p2, 1.0, 0.08)
			VFXPool.spawn_shockwave(p2, 1.85, Color(1.0, 0.45, 0.14), 0.28)
			var p_head := _get_player_head_pos()
			if Vector2(p_head.x - p2.x, p_head.z - p2.z).length() <= 1.70 and is_instance_valid(target_player) and target_player.has_method("receive_enemy_damage"):
				target_player.call("receive_enemy_damage", 18.0, p2)
			_active_mortars.remove_at(i)

func _tick_elite_warden(delta: float, aim_pos: Vector3, dist: float) -> void:
	if dist > 4.5:
		_move_safely(-global_transform.basis.z * 2.35 * delta)
	_warden_blink_cd -= delta
	if _warden_blink_cd <= 0.0:
		_warden_blink_cd = 4.4
		var side_sign := 1.0 if randf() < 0.5 else -1.0
		var blink_step := global_transform.basis.x * (2.6 * side_sign)
		var old_p := global_position + Vector3(0, 1.1, 0)
		_move_safely(blink_step)
		VFXPool.spawn_tracer(old_p, global_position + Vector3(0, 1.1, 0), Color(1.0, 0.80, 0.20, 0.90), 0.18)

	_ai_timer -= delta
	if _ai_timer <= 0.35 and _ai_timer > 0.0:
		telegraph_orb.visible = true
	if _ai_timer <= 0.0:
		telegraph_orb.visible = false
		_ai_timer = randf_range(1.65, 2.25)
		# 3-Way Horizontal Fan Plasma Volley (encourages ducking or lateral VR step!)
		for yaw_deg in [-11.0, 0.0, 11.0]:
			var base_dir := (aim_pos - muzzle_node.global_position).normalized()
			var fan_dir := base_dir.rotated(Vector3.UP, deg_to_rad(yaw_deg))
			_fire_plasma_bolt(muzzle_node.global_position + fan_dir * 10.0, 16.5, 13.5, Color(1.0, 0.76, 0.18), 1.18)

func _tick_sniper(delta: float, aim_pos: Vector3) -> void:
	var chest_aim := aim_pos + Vector3(0.0, -0.22, 0.0)
	if _sniper_charge > 0.0:
		_sniper_charge -= delta
		if _sniper_charge > 0.22:
			_sniper_locked_dir = (chest_aim - muzzle_node.global_position).normalized()
		var max_beam_dist := maxf(1.0, muzzle_node.global_position.distance_to(chest_aim) - 0.55)
		_update_sniper_laser_visual(muzzle_node.global_position, muzzle_node.global_position + _sniper_locked_dir * max_beam_dist)
		if _sniper_charge <= 0.0:
			sniper_laser.visible = false
			telegraph_orb.visible = false
			_fire_plasma_bolt(muzzle_node.global_position + _sniper_locked_dir * 12.0, 26.5, 24.0, Color(1.0, 0.12, 0.35), 1.35)
			_ai_timer = randf_range(2.3, 3.1)
	else:
		_ai_timer -= delta
		if _ai_timer <= 0.0:
			_sniper_charge = 1.35
			telegraph_orb.visible = true
			sniper_laser.visible = true
			_sniper_locked_dir = (chest_aim - muzzle_node.global_position).normalized()
			var max_beam_dist := maxf(1.0, muzzle_node.global_position.distance_to(chest_aim) - 0.55)
			_update_sniper_laser_visual(muzzle_node.global_position, muzzle_node.global_position + _sniper_locked_dir * max_beam_dist)
			AudioManager.play_3d("sniper_charge", muzzle_node.global_position, 1.5, 0.02)

func _update_sniper_laser_visual(start_p: Vector3, end_p: Vector3) -> void:
	if not is_instance_valid(sniper_laser):
		return
	_laser_query.from = start_p
	_laser_query.to = end_p
	var hit := get_world_3d().direct_space_state.intersect_ray(_laser_query)
	if not hit.is_empty():
		end_p = hit["position"]
	var d := start_p.distance_to(end_p)
	var mid := (start_p + end_p) * 0.5
	var dir := (end_p - start_p).normalized()
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	sniper_laser.look_at_from_position(mid, end_p, up_ref)
	var thickness := lerpf(1.25, 0.45, clampf(_sniper_charge / 1.35, 0.0, 1.0))
	sniper_laser.scale = Vector3(thickness, thickness, d)

func _set_crouch(crouching: bool) -> void:
	var target_scale_y := 0.62 if crouching else 1.0
	visual_root.scale.y = lerpf(visual_root.scale.y, target_scale_y, 0.22)

func _move_safely(step: Vector3) -> void:
	if step.length_squared() < 0.00001:
		return
	var origin := global_position + Vector3(0, 0.6, 0)
	_move_query.from = origin
	_move_query.to = origin + step.normalized() * (step.length() + 0.45)
	if get_world_3d().direct_space_state.intersect_ray(_move_query).is_empty():
		global_position += step

func _fire_plasma_bolt(aim_target: Vector3, speed: float, dmg: float, col: Color, scale_mult: float = 1.0) -> void:
	var start_pos := muzzle_node.global_position
	var dir := (aim_target - start_pos).normalized()
	dir = (dir + Vector3(randf_range(-0.022, 0.022), randf_range(-0.018, 0.018), randf_range(-0.022, 0.022))).normalized()

	var bolt := EnemyProjectile.new()
	get_parent().add_child(bolt)
	bolt.setup(start_pos, dir, speed, dmg, col, scale_mult)
	AudioManager.play_3d("enemy_fire", start_pos, -1.0, 0.06)

func _get_target_aim_pos() -> Vector3:
	# Holo Decoy (#46 uni_holo_decoy) taunts enemy fire!
	var decoys := get_tree().get_nodes_in_group("player_decoys")
	if not decoys.is_empty() and is_instance_valid(decoys[0]):
		return (decoys[0] as Node3D).global_position + Vector3(0, 1.35, 0)
	return _get_player_head_pos()

func _get_player_head_pos() -> Vector3:
	if is_instance_valid(target_player) and target_player.get("xr_camera") != null:
		return (target_player.get("xr_camera") as Node3D).global_position
	return target_player.global_position + Vector3(0, 1.5, 0)

# === DAMAGE, RELIC STATUS EFFECTS & HITBOX CALLBACKS ===

func on_hitbox_shot(zone: String, base_dmg: float, hs_mult: float, weapon_shield_mult: float, hit_pos: Vector3, hit_normal: Vector3, _ray_dir: Vector3) -> Dictionary:
	if is_dead:
		return {"killed": false, "crit": false, "shield": false}

	if zone == "shield" and shield_hp > 0.0:
		var ap_stacks := GameData.get_perk_stacks("armor_piercer")
		var sh_mult := weapon_shield_mult * (2.2 if ap_stacks > 0 else 1.0)
		var sh_dmg := base_dmg * sh_mult
		shield_hp = maxf(0.0, shield_hp - sh_dmg)
		VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(0.22, 0.90, 1.0), 6, 5.2)
		VFXPool.spawn_damage_number(hit_pos, "护盾 -%d" % int(round(sh_dmg)), Color(0.28, 0.92, 1.0), false)

		if ap_stacks > 0:
			hp -= base_dmg * (0.35 * ap_stacks)

		if shield_hp <= 0.0:
			_on_shield_shattered(hit_pos)
		else:
			AudioManager.play_3d("shield_hit", hit_pos, 0.0, 0.06)

		_refresh_bars()
		if hp <= 0.0:
			_die(false)
			return {"killed": true, "crit": false, "shield": true}
		return {"killed": false, "crit": false, "shield": true}

	# Cryo Stasis (#38 sd_cryo_stasis_nade): frozen enemies take critical headshot multiplier on ANY body zone!
	var is_head := (zone == "head") or (_cryo_frozen_timer > 0.0)
	var final_dmg := base_dmg * (hs_mult if is_head else 1.0)
	hp -= final_dmg
	_flinch_pitch = -0.18 if is_head else -0.09

	if is_head:
		AudioManager.play_3d("hit_headshot", hit_pos, 1.5, 0.03)
		VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(1.0, 0.78, 0.22), 9, 6.5)
		VFXPool.spawn_damage_number(hit_pos, "暴击 %d!" % int(round(final_dmg)), Color(1.0, 0.78, 0.18), true)
	else:
		AudioManager.play_3d("hit_armor", hit_pos, 0.0, 0.06)
		VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(1.0, 0.55, 0.22), 5, 4.6)
		VFXPool.spawn_damage_number(hit_pos, "%d" % int(round(final_dmg)), Color(0.95, 0.97, 1.0), false)

	_refresh_bars()
	if hp <= 0.0:
		_die(is_head)
		return {"killed": true, "crit": is_head, "shield": false}
	return {"killed": false, "crit": is_head, "shield": false}

func _on_shield_shattered(break_pos: Vector3) -> void:
	AudioManager.play_3d("shield_break", break_pos, 1.5, 0.04)
	VFXPool.spawn_shockwave(break_pos, 1.8, Color(0.2, 0.9, 1.0), 0.25)
	if is_instance_valid(shield_root):
		shield_root.queue_free()
	# Shotgun Shield Shatter Nova (#17 sg_shield_shatter_nova)
	if GameData.has_relic("sg_shield_shatter_nova"):
		VFXPool.spawn_shockwave(break_pos, 5.5, Color(0.25, 0.96, 1.0), 0.35)
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e.get("is_dead") != true and (e as Node3D).global_position.distance_to(break_pos) <= 5.5:
				if e.has_method("apply_emp_stun"):
					e.call("apply_emp_stun", 2.0, 165.0)

func strip_all_shields() -> void:
	if shield_hp > 0.0:
		shield_hp = 0.0
		_on_shield_shattered(global_position + Vector3(0, 1.1, 0))
		_refresh_bars()

func apply_cryo_freeze(duration: float) -> void:
	if is_dead:
		return
	_cryo_frozen_timer = maxf(_cryo_frozen_timer, duration)
	if not is_instance_valid(cryo_shell) and is_instance_valid(visual_root):
		cryo_shell = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.58, 0.42, 0.58) if archetype in ["drone", "medic_drone"] else Vector3(0.62, 1.78, 0.48)
		cryo_shell.mesh = bm
		cryo_shell.position = Vector3.ZERO if archetype in ["drone", "medic_drone"] else Vector3(0, 0.89, 0)
		cryo_shell.material_override = MaterialFactory.mat_unshaded(Color(0.20, 0.90, 1.0, 0.42), true)
		visual_root.add_child(cryo_shell)
	if is_instance_valid(cryo_shell):
		cryo_shell.visible = true

func apply_flechette_embed() -> void:
	_flechette_embedded = true

func try_detonate_flechette() -> void:
	if _flechette_embedded and not is_dead:
		_flechette_embedded = false
		VFXPool.spawn_impact_sparks(global_position + Vector3(0, 1.2, 0), Vector3.UP, Color(1.0, 0.45, 0.16), 8, 6.0)
		apply_direct_perk_damage(95.0, Color(1.0, 0.55, 0.18))

func add_resonance_spike() -> bool:
	if is_dead:
		return false
	_resonance_spikes += 1
	if _resonance_spikes >= 5:
		_resonance_spikes = 0
		VFXPool.spawn_shockwave(global_position + Vector3(0, 1.2, 0), 2.1, Color(0.82, 0.36, 1.0), 0.24)
		apply_direct_perk_damage(115.0, Color(0.86, 0.42, 1.0))
		return true
	return false

func add_neuro_toxin(stacks: int) -> void:
	_neuro_toxin_stacks = clampi(_neuro_toxin_stacks + stacks, 0, 12)

func apply_direct_perk_damage(dmg: float, col: Color) -> void:
	if is_dead:
		return
	hp -= dmg
	VFXPool.spawn_damage_number(global_position + Vector3(0, 1.4, 0), "%d" % int(round(dmg)), col, false)
	_refresh_bars()
	if hp <= 0.0:
		_die(false)

func apply_explosion_damage(dmg: float, _blast_origin: Vector3) -> void:
	if is_dead:
		return
	if _flechette_embedded:
		_flechette_embedded = false
		dmg += 95.0
	if shield_hp > 0.0:
		shield_hp = maxf(0.0, shield_hp - dmg * 0.90)
		if shield_hp <= 0.0:
			_on_shield_shattered(global_position + Vector3(0, 1.1, 0))
	hp -= dmg
	_flinch_pitch = -0.32
	VFXPool.spawn_damage_number(global_position + Vector3(0, 1.5, 0), "爆破 %d!" % int(round(dmg)), Color(1.0, 0.55, 0.18), true)
	_refresh_bars()
	if hp <= 0.0:
		_die(false)

func apply_plasma_burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_timer = maxf(_burn_timer, duration)

func apply_emp_stun(duration: float, emp_dmg: float = 0.0) -> void:
	if is_dead:
		return
	_stun_timer = maxf(_stun_timer, duration)
	if shield_hp > 0.0 and emp_dmg > 20.0:
		strip_all_shields()
	if emp_dmg > 0.0:
		apply_direct_perk_damage(emp_dmg, Color(0.28, 0.90, 1.0))

func _refresh_bars() -> void:
	if is_instance_valid(hp_bar_fill):
		var r := clampf(hp / maxf(1.0, max_hp), 0.001, 1.0)
		hp_bar_fill.scale.x = r
		hp_bar_fill.position.x = -0.52 * (1.0 - r) * 0.5
	if is_instance_valid(shield_bar_fill):
		shield_bar_fill.visible = shield_hp > 0.0
		var sr := clampf(shield_hp / maxf(1.0, max_shield_hp), 0.001, 1.0)
		shield_bar_fill.scale.x = sr
		shield_bar_fill.position.x = -0.52 * (1.0 - sr) * 0.5

func _die(was_headshot: bool) -> void:
	if is_dead:
		return
	is_dead = true
	for m in _active_mortars:
		if is_instance_valid(m.get("orb")):
			(m["orb"] as Node3D).queue_free()
		if is_instance_valid(m.get("ring")):
			(m["ring"] as Node3D).queue_free()
	_active_mortars.clear()
	if is_instance_valid(medic_beam):
		medic_beam.queue_free()

	var center := global_position + (Vector3.ZERO if archetype in ["drone", "medic_drone"] else Vector3(0, 1.1, 0))
	AudioManager.play_3d("enemy_down", center, 0.5, 0.08)
	VFXPool.spawn_impact_sparks(center, Vector3.UP, Color(1.0, 0.62, 0.18), 12, 6.8)
	VFXPool.spawn_shockwave(center, 1.4, Color(1.0, 0.45, 0.15), 0.24)

	# Neuro-Toxin Death Plague Cloud (#31 smg_neuro_toxin)
	if _neuro_toxin_stacks > 0 and GameData.has_relic("smg_neuro_toxin"):
		VFXPool.spawn_shockwave(center, 4.5, Color(0.25, 1.0, 0.45), 0.34)
		for e in get_tree().get_nodes_in_group("enemies"):
			if e != self and is_instance_valid(e) and e.get("is_dead") != true and (e as Node3D).global_position.distance_to(center) <= 4.5:
				if e.has_method("add_neuro_toxin"):
					e.call("add_neuro_toxin", _neuro_toxin_stacks)

	# Bounty Scanner (#48 uni_bounty_scanner) reward burst!
	if is_bounty_target:
		GameData.run_credits += 35
		GameData.add_overcharge_armor(25.0)
		if is_instance_valid(target_player) and target_player.get("active_weapon") != null:
			(target_player.get("active_weapon") as VRWeapon).instant_refill_and_chamber()
		GameData.combat_message.emit("🎯 悬赏高危目标已歼灭！(+35 ₵ & 弹匣满膛)", Color(1.0, 0.82, 0.18))

	var score_val := 320 if archetype == "elite_warden" else (160 if archetype != "trooper" else 100)
	GameData.on_enemy_killed(was_headshot, score_val, global_position)
	defeated.emit(self, was_headshot)
	queue_free()
