class_name TacticalEnemy
extends Node3D
## Tactical AI Combatant supporting 4 distinct archetypes:
## - "trooper": Cover-seeking rifleman with crouch-hide, lean-peek, telegraph flash, and 3-round burst
## - "enforcer": Energy-shield breacher advancing steadily with destructible/bypassable holo riot shield
## - "drone": Agile hovering aerial drone strafing 3D space with twin pulse cannons
## - "sniper": Long-range high-ground marksman with visible tracking laser sight & charge-up telegraph

signal defeated(enemy: TacticalEnemy, was_headshot: bool)

var archetype: String = "trooper"
var max_hp: float = 90.0
var hp: float = 90.0
var max_shield_hp: float = 0.0
var shield_hp: float = 0.0
var is_dead: bool = false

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
var _burn_dps: float = 0.0
var _burn_timer: float = 0.0
var _base_hover_y: float = 2.1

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
		_:
			max_hp = 92.0 * diff_mult

	hp = max_hp
	shield_hp = max_shield_hp
	global_position = spawn_pos
	if archetype == "drone":
		global_position.y = _base_hover_y

	_build_visuals_and_hitboxes()
	_pick_tactical_cover()
	_ai_timer = randf_range(0.55, 1.35)

func _build_visuals_and_hitboxes() -> void:
	visual_root = Node3D.new()
	add_child(visual_root)

	var armor_dark := MaterialFactory.mat_dark_armor(Color(0.14, 0.17, 0.22))
	var armor_plate := MaterialFactory.mat_lab_wall(Color(0.32, 0.36, 0.42), Vector3(1, 1, 1))
	var visor_col := Color(1.0, 0.26, 0.18)
	if archetype == "enforcer":
		visor_col = Color(0.18, 0.85, 1.0)
		armor_plate = MaterialFactory.mat_dark_armor(Color(0.20, 0.28, 0.36))
	elif archetype == "sniper":
		visor_col = Color(1.0, 0.15, 0.35)
		armor_plate = MaterialFactory.mat_dark_armor(Color(0.24, 0.16, 0.24))
	elif archetype == "drone":
		visor_col = Color(1.0, 0.55, 0.12)

	var mat_visor := MaterialFactory.mat_neon(visor_col, 2.6)

	if archetype == "drone":
		# Hovering Quad-Rotor Tactical Hunter Drone
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.42, 0.20, 0.46), Vector3.ZERO, armor_plate)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.22, 0.10, 0.12), Vector3(0, 0.0, -0.24), mat_visor) # Optic eye!
		for sx in [-0.28, 0.28]:
			var rotor := WeaponMeshBuilder._make_holo_ring(0.16, Color(1.0, 0.58, 0.16, 0.75))
			rotor.rotation_degrees.x = 90.0
			rotor.position = Vector3(sx, 0.04, 0.0)
			visual_root.add_child(rotor)

		_add_hitbox(visual_root, "body", Vector3(0.50, 0.30, 0.50), Vector3.ZERO)
		_add_hitbox(visual_root, "head", Vector3(0.26, 0.20, 0.22), Vector3(0, 0.0, -0.22))
		muzzle_node = Marker3D.new()
		muzzle_node.position = Vector3(0, -0.08, -0.28)
		visual_root.add_child(muzzle_node)
		_build_overhead_bars(Vector3(0, 0.32, 0))
	else:
		# Bipedal Mechanical Tactical Combat Android (1.74m tall)
		# Legs
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.14, 0.78, 0.16), Vector3(-0.12, 0.39, 0), armor_dark)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.14, 0.78, 0.16), Vector3(0.12, 0.39, 0), armor_dark)
		# Pelvis & Armored Torso
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.36, 0.16, 0.22), Vector3(0, 0.84, 0), armor_dark)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.44, 0.50, 0.26), Vector3(0, 1.16, 0), armor_plate)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.20, 0.12, 0.28), Vector3(0, 1.22, 0), mat_visor) # Glowing chest core slit
		# Shoulders & Arms holding Rifle
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.16, 0.18, 0.20), Vector3(-0.30, 1.32, 0), armor_plate)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.16, 0.18, 0.20), Vector3(0.30, 1.32, 0), armor_plate)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.11, 0.42, 0.12), Vector3(0.26, 1.12, -0.18), armor_dark)
		WeaponMeshBuilder._add_box(visual_root, Vector3(0.08, 0.10, 0.58), Vector3(0.18, 1.20, -0.36), MaterialFactory.mat_gun_steel())

		# Helmet & Glowing Tactical Visor
		head_node = Node3D.new()
		head_node.position = Vector3(0, 1.56, 0)
		visual_root.add_child(head_node)
		WeaponMeshBuilder._add_box(head_node, Vector3(0.23, 0.25, 0.25), Vector3.ZERO, armor_plate)
		WeaponMeshBuilder._add_box(head_node, Vector3(0.24, 0.075, 0.14), Vector3(0, 0.02, -0.07), mat_visor)

		# Separate Head & Body Hitboxes for precise VR headshot satisfaction!
		_add_hitbox(visual_root, "body", Vector3(0.48, 1.36, 0.34), Vector3(0, 0.72, 0))
		_add_hitbox(head_node, "head", Vector3(0.28, 0.30, 0.30), Vector3.ZERO)

		muzzle_node = Marker3D.new()
		muzzle_node.position = Vector3(0.18, 1.22, -0.68)
		visual_root.add_child(muzzle_node)

		# Enforcer Frontal Energy Riot Shield (leaves small tactical peek gap on top-right & feet!)
		if archetype == "enforcer":
			shield_root = Node3D.new()
			shield_root.position = Vector3(-0.08, 0.96, -0.46)
			visual_root.add_child(shield_root)

			var sh_mesh := MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = Vector3(0.76, 1.28, 0.035)
			sh_mesh.mesh = sbm
			sh_mesh.material_override = MaterialFactory.mat_energy_shield(Color(0.15, 0.82, 1.0, 0.68))
			shield_root.add_child(sh_mesh)

			# Solid top/bottom emitter bars
			WeaponMeshBuilder._add_box(shield_root, Vector3(0.78, 0.045, 0.05), Vector3(0, 0.64, 0), armor_dark)
			WeaponMeshBuilder._add_box(shield_root, Vector3(0.78, 0.045, 0.05), Vector3(0, -0.64, 0), armor_dark)

			shield_area = Area3D.new()
			shield_area.collision_layer = (1 << 3) # Layer 4: EnemyShield
			shield_area.collision_mask = 0
			shield_area.set_meta("hit_receiver", self)
			shield_area.set_meta("hit_zone", "shield")
			var scol := CollisionShape3D.new()
			var sbox := BoxShape3D.new()
			sbox.size = Vector3(0.76, 1.28, 0.06)
			scol.shape = sbox
			shield_area.add_child(scol)
			shield_root.add_child(shield_area)

		# Sniper Tracking Laser Beam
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

	# Telegraph muzzle charge sphere
	telegraph_orb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.065
	sm.height = 0.13
	telegraph_orb.mesh = sm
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
	bm.size = Vector3(0.52, 0.048, 0.01)
	bg.mesh = bm
	bg.material_override = MaterialFactory.mat_unshaded(Color(0.05, 0.07, 0.10, 0.85), true)
	holder.add_child(bg)

	hp_bar_fill = MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(0.50, 0.036, 0.014)
	hp_bar_fill.mesh = hbm
	hp_bar_fill.material_override = MaterialFactory.mat_unshaded(Color(1.0, 0.28, 0.22))
	holder.add_child(hp_bar_fill)

	if max_shield_hp > 0.0:
		shield_bar_fill = MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.50, 0.024, 0.014)
		shield_bar_fill.mesh = sbm
		shield_bar_fill.position = Vector3(0, 0.042, 0)
		shield_bar_fill.material_override = MaterialFactory.mat_unshaded(Color(0.22, 0.88, 1.0))
		holder.add_child(shield_bar_fill)

func _pick_tactical_cover() -> void:
	if archetype != "trooper" or cover_points.is_empty():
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

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Plasma burn DoT
	if _burn_timer > 0.0:
		_burn_timer -= delta
		hp -= _burn_dps * delta
		_refresh_bars()
		if hp <= 0.0:
			_die(false)
			return

	_flinch_pitch = move_toward(_flinch_pitch, 0.0, delta * 3.5)
	visual_root.rotation.x = _flinch_pitch

	if _stun_timer > 0.0:
		_stun_timer -= delta
		telegraph_orb.visible = false
		if is_instance_valid(sniper_laser):
			sniper_laser.visible = false
		return

	if not is_instance_valid(target_player):
		return

	var player_head_pos := _get_player_head_pos()
	var to_player := player_head_pos - global_position
	var flat_to_player := Vector3(to_player.x, 0.0, to_player.z)
	var dist := flat_to_player.length()

	if flat_to_player.length_squared() > 0.01:
		var target_yaw := atan2(-flat_to_player.x, -flat_to_player.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, delta * (4.5 if archetype == "enforcer" else 7.5))

	# Overhead bar billboard toward player
	if is_instance_valid(hp_bar_fill):
		var bar_holder := hp_bar_fill.get_parent() as Node3D
		bar_holder.look_at(player_head_pos, Vector3.UP)
		bar_holder.rotate_object_local(Vector3.UP, PI)

	match archetype:
		"drone":
			_tick_drone(delta, player_head_pos, dist)
		"enforcer":
			_tick_enforcer(delta, player_head_pos, dist)
		"sniper":
			_tick_sniper(delta, player_head_pos)
		_:
			_tick_trooper(delta, player_head_pos, dist)

func _tick_trooper(delta: float, player_head: Vector3, dist: float) -> void:
	# Move toward assigned cover or strafe tactically
	if has_cover and Vector2(global_position.x - assigned_cover.x, global_position.z - assigned_cover.z).length() > 0.45:
		var dir := (assigned_cover - global_position)
		dir.y = 0.0
		_move_safely(dir.normalized() * 3.1 * delta)
		_set_crouch(false)
	else:
		# Cover duck & peek cycle!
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
					_fire_plasma_bolt(player_head, 16.5, 11.0, Color(1.0, 0.30, 0.18))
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

func _tick_enforcer(delta: float, player_head: Vector3, dist: float) -> void:
	if dist > 3.4:
		var adv := -global_transform.basis.z * (2.15 if shield_hp > 0.0 else 3.2) * delta
		_move_safely(adv)
	_ai_timer -= delta
	if _ai_timer <= 0.30 and _ai_timer > 0.0:
		telegraph_orb.visible = true
	if _ai_timer <= 0.0:
		telegraph_orb.visible = false
		_fire_plasma_bolt(player_head, 14.5, 13.5, Color(0.22, 0.85, 1.0))
		_ai_timer = randf_range(1.55, 2.2)

func _tick_drone(delta: float, player_head: Vector3, dist: float) -> void:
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
		_fire_plasma_bolt(player_head, 19.0, 9.5, Color(1.0, 0.58, 0.14))
		_ai_timer = randf_range(1.25, 1.85)

func _tick_sniper(delta: float, player_head: Vector3) -> void:
	var chest_aim := player_head + Vector3(0.0, -0.22, 0.0)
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
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(start_p, end_p)
	q.collision_mask = (1 << 0)
	var hit := space.intersect_ray(q)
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
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + step.normalized() * (step.length() + 0.45))
	q.collision_mask = (1 << 0)
	if space.intersect_ray(q).is_empty():
		global_position += step

func _fire_plasma_bolt(aim_target: Vector3, speed: float, dmg: float, col: Color, scale_mult: float = 1.0) -> void:
	var start_pos := muzzle_node.global_position
	var dir := (aim_target - start_pos).normalized()
	# Slight natural dispersion
	dir = (dir + Vector3(randf_range(-0.022, 0.022), randf_range(-0.018, 0.018), randf_range(-0.022, 0.022))).normalized()

	var bolt := EnemyProjectile.new()
	get_parent().add_child(bolt)
	bolt.setup(start_pos, dir, speed, dmg, col, scale_mult)
	AudioManager.play_3d("enemy_fire", start_pos, -1.0, 0.06)

func _get_player_head_pos() -> Vector3:
	if is_instance_valid(target_player) and target_player.get("xr_camera") != null:
		return (target_player.get("xr_camera") as Node3D).global_position
	return target_player.global_position + Vector3(0, 1.5, 0)

# === DAMAGE & HITBOX CALLBACKS ===

func on_hitbox_shot(zone: String, base_dmg: float, hs_mult: float, weapon_shield_mult: float, hit_pos: Vector3, hit_normal: Vector3, _ray_dir: Vector3) -> Dictionary:
	if is_dead:
		return {"killed": false, "crit": false}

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
			AudioManager.play_3d("shield_break", hit_pos, 1.5, 0.04)
			VFXPool.spawn_shockwave(hit_pos, 1.8, Color(0.2, 0.9, 1.0), 0.25)
			if is_instance_valid(shield_root):
				shield_root.queue_free()
		else:
			AudioManager.play_3d("shield_hit", hit_pos, 0.0, 0.06)

		_refresh_bars()
		if hp <= 0.0:
			_die(false)
			return {"killed": true, "crit": false}
		return {"killed": false, "crit": false}

	var is_head := (zone == "head")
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
		return {"killed": true, "crit": is_head}
	return {"killed": false, "crit": is_head}

func apply_direct_perk_damage(dmg: float, col: Color) -> void:
	if is_dead:
		return
	hp -= dmg
	VFXPool.spawn_damage_number(global_position + Vector3(0, 1.4, 0), "%d" % int(round(dmg)), col, false)
	_refresh_bars()
	if hp <= 0.0:
		_die(false)

func apply_explosion_damage(dmg: float, blast_origin: Vector3) -> void:
	if is_dead:
		return
	if shield_hp > 0.0:
		shield_hp = maxf(0.0, shield_hp - dmg * 0.85)
		if shield_hp <= 0.0 and is_instance_valid(shield_root):
			shield_root.queue_free()
	hp -= dmg
	_flinch_pitch = -0.32
	VFXPool.spawn_damage_number(global_position + Vector3(0, 1.5, 0), "爆破 %d!" % int(round(dmg)), Color(1.0, 0.55, 0.18), true)
	_refresh_bars()
	if hp <= 0.0:
		_die(false)

func apply_plasma_burn(dps: float, duration: float) -> void:
	_burn_dps = maxf(_burn_dps, dps)
	_burn_timer = maxf(_burn_timer, duration)

func apply_emp_stun(duration: float, emp_dmg: float) -> void:
	if is_dead:
		return
	_stun_timer = maxf(_stun_timer, duration)
	if shield_hp > 0.0:
		shield_hp = 0.0
		if is_instance_valid(shield_root):
			shield_root.queue_free()
	apply_direct_perk_damage(emp_dmg, Color(0.28, 0.90, 1.0))

func _refresh_bars() -> void:
	if is_instance_valid(hp_bar_fill):
		var r := clampf(hp / maxf(1.0, max_hp), 0.001, 1.0)
		hp_bar_fill.scale.x = r
		hp_bar_fill.position.x = -0.50 * (1.0 - r) * 0.5
	if is_instance_valid(shield_bar_fill):
		shield_bar_fill.visible = shield_hp > 0.0
		var sr := clampf(shield_hp / maxf(1.0, max_shield_hp), 0.001, 1.0)
		shield_bar_fill.scale.x = sr
		shield_bar_fill.position.x = -0.50 * (1.0 - sr) * 0.5

func _die(was_headshot: bool) -> void:
	if is_dead:
		return
	is_dead = true
	var center := global_position + (Vector3.ZERO if archetype == "drone" else Vector3(0, 1.1, 0))
	AudioManager.play_3d("enemy_down", center, 0.5, 0.08)
	VFXPool.spawn_impact_sparks(center, Vector3.UP, Color(1.0, 0.62, 0.18), 12, 6.8)
	VFXPool.spawn_shockwave(center, 1.4, Color(1.0, 0.45, 0.15), 0.24)
	GameData.on_enemy_killed(was_headshot, 150 if archetype != "trooper" else 100)
	defeated.emit(self, was_headshot)
	queue_free()
