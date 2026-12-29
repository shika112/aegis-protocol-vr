class_name VRWeapon
extends Node3D
## Full VR tactical weapon controller supporting:
## - Single & two-handed foregrip stabilization with spring-damper physical recoil
## - Realistic magazine ejection, magnetic magwell insertion, bolt lock & charging handle / bolt release
## - Optional one-button / hip-drop quick-reload mode
## - Roguelite perk ballistics: chain lightning arcs, smart wall ricochets, armor piercing, plasma burn, overclock double-shot

signal fired(weapon_id: String, ammo_remaining: int)
signal haptic_requested(is_offhand: bool, amplitude: float, duration: float)

var weapon_id: String = "carbine"
var spec: Dictionary = {}
var parts: Dictionary = {}

# Ammunition & mechanical state
var max_mag: int = 30
var ammo_in_mag: int = 30
var mag_inserted: bool = true
var chambered: bool = true
var bolt_locked_open: bool = false

# Timing & trigger state
var _fire_cooldown: float = 0.0
var _trigger_was_pressed: bool = false
var _muzzle_flash_timer: float = 0.0
var _quick_reload_timer: float = 0.0

# Spring-damper physical recoil
var _recoil_offset: Vector3 = Vector3.ZERO
var _recoil_vel: Vector3 = Vector3.ZERO
var _recoil_angles: Vector3 = Vector3.ZERO
var _recoil_ang_vel: Vector3 = Vector3.ZERO
var _slide_kick: float = 0.0

# Two-hand stabilization state
var is_two_handed: bool = false
var is_holstered: bool = false

# Dropped empty mags (lightweight kinematic fall)
var _dropped_mags: Array[Dictionary] = []

func setup_weapon(new_weapon_id: String) -> void:
	weapon_id = new_weapon_id
	spec = GameData.WEAPONS[weapon_id]
	for child in get_children():
		child.queue_free()
	parts = WeaponMeshBuilder.build_weapon_hierarchy(weapon_id)
	add_child(parts["root"])

	max_mag = GameData.get_effective_mag_size(weapon_id)
	ammo_in_mag = max_mag
	mag_inserted = true
	chambered = true
	bolt_locked_open = false
	_slide_kick = 0.0
	_quick_reload_timer = 0.0
	_update_visual_state()

func refresh_stats_from_upgrades() -> void:
	max_mag = GameData.get_effective_mag_size(weapon_id)
	if mag_inserted and chambered and not bolt_locked_open:
		ammo_in_mag = max_mag
	_update_visual_state()

func set_holstered(holstered: bool) -> void:
	is_holstered = holstered
	if parts.has("laser_beam"):
		parts["laser_beam"].visible = false
		parts["laser_dot"].visible = false
	if parts.has("foregrip_ring"):
		parts["foregrip_ring"].visible = false

func get_foregrip_world_pos() -> Vector3:
	if parts.has("foregrip_marker"):
		return (parts["foregrip_marker"] as Marker3D).global_position
	return global_position

func get_magwell_world_pos() -> Vector3:
	if parts.has("mag_well"):
		return (parts["mag_well"] as Marker3D).global_position
	return global_position

func get_slide_world_pos() -> Vector3:
	if parts.has("slide_node"):
		return (parts["slide_node"] as Node3D).global_position
	return global_position

func show_foregrip_hint(visible_hint: bool) -> void:
	if parts.has("foregrip_ring"):
		(parts["foregrip_ring"] as Node3D).visible = visible_hint and not is_holstered

func _process(delta: float) -> void:
	if parts.is_empty():
		return

	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)

	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer -= delta
		if _muzzle_flash_timer <= 0.0 and parts.has("muzzle_flash"):
			(parts["muzzle_flash"] as Node3D).visible = false

	# Quick reload timer animation
	if _quick_reload_timer > 0.0:
		_quick_reload_timer -= delta
		_slide_kick = sin( clampf(1.0 - _quick_reload_timer / 0.42, 0.0, 1.0) * PI ) * 0.045
		if _quick_reload_timer <= 0.0:
			_complete_full_reload()

	# Second-order spring-damper recoil recovery
	var stiffness := 240.0 if is_two_handed else 155.0
	var damping := 24.0 if is_two_handed else 17.5
	_recoil_vel += (-_recoil_offset * stiffness - _recoil_vel * damping) * delta
	_recoil_offset += _recoil_vel * delta

	_recoil_ang_vel += (-_recoil_angles * stiffness - _recoil_ang_vel * damping) * delta
	_recoil_angles += _recoil_ang_vel * delta

	var vis_root: Node3D = parts["root"]
	vis_root.position = _recoil_offset
	vis_root.rotation = _recoil_angles

	# Reciprocating bolt / slide animation
	var slide_node: Node3D = parts["slide_node"]
	var rest_pos: Vector3 = parts["slide_rest_pos"]
	if bolt_locked_open and _quick_reload_timer <= 0.0:
		_slide_kick = lerpf(_slide_kick, 0.046, delta * 25.0)
	elif _quick_reload_timer <= 0.0:
		_slide_kick = move_toward(_slide_kick, 0.0, delta * 0.48)
	slide_node.position = rest_pos + Vector3(0.0, 0.0, _slide_kick)

	# Update dropped empty magazines
	for i in range(_dropped_mags.size() - 1, -1, -1):
		var dm: Dictionary = _dropped_mags[i]
		dm["life"] = float(dm["life"]) - delta
		var n: Node3D = dm["node"]
		if float(dm["life"]) <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			_dropped_mags.remove_at(i)
		else:
			var v: Vector3 = dm["vel"]
			v.y -= 9.8 * delta
			n.global_position += v * delta
			n.rotation += (dm["ang"] as Vector3) * delta
			if n.global_position.y < 0.03:
				n.global_position.y = 0.03
				v = Vector3(v.x * 0.4, absf(v.y) * 0.25, v.z * 0.4)
			dm["vel"] = v

	# Update under-barrel tactical laser sight
	_update_laser_sight()

func update_trigger_input(trigger_value: float, delta: float) -> void:
	if is_holstered or parts.is_empty():
		return
	var trig_pivot: Node3D = parts["trigger_pivot"]
	trig_pivot.rotation_degrees.x = -trigger_value * 26.0

	var pressed := trigger_value >= 0.62
	var automatic := bool(spec.get("automatic", false))

	if pressed:
		if automatic:
			if _fire_cooldown <= 0.0:
				try_fire()
		else:
			if not _trigger_was_pressed and _fire_cooldown <= 0.0:
				try_fire()
	elif trigger_value < 0.35:
		_trigger_was_pressed = false

	if pressed:
		_trigger_was_pressed = true

func try_fire() -> bool:
	if _quick_reload_timer > 0.0 or is_holstered:
		return false

	if not chambered or ammo_in_mag <= 0:
		# Empty click! In quick reload mode, automatically initiate quick reload!
		AudioManager.play_3d("dry_fire", global_position, -2.0, 0.04, &"Weapons")
		haptic_requested.emit(false, 0.22, 0.025)
		_fire_cooldown = 0.18
		if str(GameData.settings.get("reload_mode", "realistic")) == "quick":
			start_quick_reload()
		return false

	_fire_cooldown = GameData.get_fire_rate_interval(weapon_id)

	# Overclock Bolt perk: chance for free ammo + twin shot
	var oc_stacks := GameData.get_perk_stacks("overclock_bolt")
	var free_twin_shot := (oc_stacks > 0 and randf() < minf(0.65, 0.28 * oc_stacks))
	if not free_twin_shot:
		ammo_in_mag -= 1

	if ammo_in_mag <= 0:
		ammo_in_mag = 0
		chambered = false
		bolt_locked_open = true

	# Audio, muzzle flash, brass casing & haptics
	var muzzle: Marker3D = parts["muzzle_marker"]
	var eject: Marker3D = parts["eject_marker"]
	AudioManager.play_3d("shot_" + weapon_id, muzzle.global_position, 0.0, 0.045, &"Weapons")
	AudioManager.pulse_combat_intensity()

	var mf: Node3D = parts["muzzle_flash"]
	mf.visible = true
	mf.rotation.z = randf() * TAU
	_muzzle_flash_timer = 0.042
	_slide_kick = 0.048

	VFXPool.spawn_casing(eject.global_position, global_transform.basis.x, global_transform.basis.y)

	var h_amp := float(spec["haptic_amp"])
	var h_dur := float(spec["haptic_dur"])
	haptic_requested.emit(false, h_amp, h_dur)
	if is_two_handed:
		haptic_requested.emit(true, h_amp * 0.65, h_dur)

	# Apply physical recoil impulse
	var rec_mult := GameData.get_recoil_multiplier()
	if is_two_handed:
		rec_mult *= float(spec["two_hand_recoil_mult"])
	var kick: Vector3 = spec["recoil_kick"]
	_recoil_vel += kick * (14.5 * rec_mult)
	var pitch := float(spec["recoil_pitch"]) * rec_mult
	var yaw := randf_range(-1.0, 1.0) * float(spec["recoil_yaw"]) * rec_mult
	_recoil_ang_vel += Vector3(pitch * 15.0, yaw * 15.0, randf_range(-0.12, 0.12) * rec_mult)

	# Cast ballistic rays (pellets + optional overclock twin shot)
	var total_pellets := int(spec.get("pellets", 1))
	if free_twin_shot:
		total_pellets += 1

	var spread_deg := float(spec.get("spread_deg", 1.0)) * GameData.get_recoil_multiplier()
	if is_two_handed:
		spread_deg *= float(spec.get("two_hand_spread_mult", 0.5))

	var base_dmg := float(spec["damage"]) * GameData.get_weapon_damage_multiplier()
	var hs_mult := float(spec["headshot_mult"]) + 0.65 * float(GameData.get_perk_stacks("headhunter"))
	var forward_dir := -muzzle.global_transform.basis.z.normalized()

	for p_i in range(total_pellets):
		var dir := _apply_cone_spread(forward_dir, spread_deg if p_i > 0 or total_pellets > 1 else spread_deg * 0.45)
		_fire_ballistic_ray(muzzle.global_position, dir, base_dmg, hs_mult, free_twin_shot)

	_update_visual_state()
	fired.emit(weapon_id, ammo_in_mag)
	return true

func _apply_cone_spread(dir: Vector3, max_deg: float) -> Vector3:
	if max_deg <= 0.02:
		return dir
	var rad := deg_to_rad(max_deg) * sqrt(randf())
	var phi := randf() * TAU
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var right := dir.cross(up).normalized()
	var real_up := right.cross(dir).normalized()
	return (dir + right * (cos(phi) * sin(rad)) + real_up * (sin(phi) * sin(rad))).normalized()

func _fire_ballistic_ray(origin: Vector3, dir: Vector3, base_dmg: float, hs_mult: float, is_overclock: bool) -> void:
	var space := get_world_3d().direct_space_state
	var end_pos := origin + dir * 65.0
	var query := PhysicsRayQueryParameters3D.create(origin, end_pos)
	# Collide with World (1), EnemyHitbox (3 -> bit 4), EnemyShield (4 -> bit 8)
	query.collision_mask = (1 << 0) | (1 << 2) | (1 << 3)
	query.collide_with_areas = true
	query.collide_with_bodies = true

	var hit := space.intersect_ray(query)
	var tracer_col: Color = Color(0.28, 0.95, 1.0, 0.95) if is_overclock else spec["muzzle_color"]

	if hit.is_empty():
		VFXPool.spawn_tracer(origin, end_pos, tracer_col)
		return

	var hit_pos: Vector3 = hit["position"]
	var hit_normal: Vector3 = hit["normal"]
	var collider: Object = hit["collider"]
	VFXPool.spawn_tracer(origin, hit_pos, tracer_col)

	if collider and collider.has_method("on_ballistic_hit"):
		var result: Dictionary = collider.call("on_ballistic_hit", base_dmg, hs_mult, float(spec.get("shield_mult", 1.0)), hit_pos, hit_normal, dir)
		_handle_post_hit_perks(collider, hit_pos, base_dmg, result)
	elif collider and collider.has_meta("hit_receiver"):
		var recv: Node = collider.get_meta("hit_receiver")
		if is_instance_valid(recv) and recv.has_method("on_hitbox_shot"):
			var zone: String = str(collider.get_meta("hit_zone", "body"))
			var result: Dictionary = recv.call("on_hitbox_shot", zone, base_dmg, hs_mult, float(spec.get("shield_mult", 1.0)), hit_pos, hit_normal, dir)
			_handle_post_hit_perks(recv, hit_pos, base_dmg, result)
	else:
		# World / Cover surface impact
		VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(1.0, 0.78, 0.35), 5, 4.8)
		# Smart Ricochet Core perk!
		var rico_stacks := GameData.get_perk_stacks("ricochet_core")
		if rico_stacks > 0:
			_try_smart_ricochet(hit_pos, hit_normal, base_dmg * (0.65 + 0.15 * rico_stacks))

func _handle_post_hit_perks(target_enemy: Object, hit_pos: Vector3, base_dmg: float, result: Dictionary) -> void:
	var killed := bool(result.get("killed", false))
	var was_crit := bool(result.get("crit", false))

	# Headhunter ammo refund on weakpoint kill
	if killed and was_crit:
		var hh := GameData.get_perk_stacks("headhunter")
		if hh > 0 and mag_inserted:
			ammo_in_mag = mini(max_mag, ammo_in_mag + 3 * hh)
			chambered = true
			bolt_locked_open = false
			_update_visual_state()

	# Plasma Burn DoT
	var burn := GameData.get_perk_stacks("plasma_burn")
	if not killed and burn > 0 and is_instance_valid(target_enemy) and target_enemy.has_method("apply_plasma_burn"):
		target_enemy.call("apply_plasma_burn", 18.0 * burn, 3.5)

	# Arc Rounds Chain Lightning
	var arc := GameData.get_perk_stacks("arc_rounds")
	if arc > 0:
		var nearest := _find_nearest_enemy(hit_pos, 5.2, target_enemy)
		if nearest and nearest.has_method("apply_direct_perk_damage"):
			var arc_target_pos: Vector3 = nearest.global_position + Vector3(0, 1.15, 0)
			VFXPool.spawn_tracer(hit_pos, arc_target_pos, Color(0.2, 0.92, 1.0, 0.98), 0.14)
			VFXPool.spawn_impact_sparks(arc_target_pos, Vector3.UP, Color(0.2, 0.92, 1.0), 6, 5.5)
			nearest.call("apply_direct_perk_damage", base_dmg * (0.45 + 0.20 * arc), Color(0.25, 0.92, 1.0))

func _try_smart_ricochet(hit_pos: Vector3, hit_normal: Vector3, rico_dmg: float) -> void:
	var nearest := _find_nearest_enemy(hit_pos, 9.5, null)
	if nearest and nearest.has_method("apply_direct_perk_damage"):
		var target_pos: Vector3 = nearest.global_position + Vector3(0, 1.15, 0)
		if (target_pos - hit_pos).dot(hit_normal) > -0.25:
			VFXPool.spawn_tracer(hit_pos, target_pos, Color(1.0, 0.55, 0.15, 0.95), 0.11)
			VFXPool.spawn_impact_sparks(target_pos, Vector3.UP, Color(1.0, 0.65, 0.2), 5, 5.0)
			nearest.call("apply_direct_perk_damage", rico_dmg, Color(1.0, 0.72, 0.22))

func _find_nearest_enemy(from_pos: Vector3, max_dist: float, exclude_obj: Object) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group("enemies"):
		if n == exclude_obj or not is_instance_valid(n):
			continue
		if n.get("is_dead") == true:
			continue
		var enemy_node := n as Node3D
		var d := from_pos.distance_to(enemy_node.global_position + Vector3(0, 1.0, 0))
		if d < best_d:
			best_d = d
			best = enemy_node
	return best

# === REALISTIC & QUICK RELOAD API ===

func eject_magazine() -> bool:
	if _quick_reload_timer > 0.0:
		return false
	if str(GameData.settings.get("reload_mode", "realistic")) == "quick":
		return start_quick_reload()

	if not mag_inserted:
		return false
	mag_inserted = false
	ammo_in_mag = 1 if chambered else 0 # Keep tactical round in chamber if not empty!
	AudioManager.play_3d("mag_out", global_position, 0.0, 0.04, &"Weapons")
	haptic_requested.emit(false, 0.42, 0.04)

	# Spawn falling empty magazine
	var drop_mag := WeaponMeshBuilder.build_loose_magazine_node(weapon_id)
	get_tree().current_scene.add_child(drop_mag)
	drop_mag.global_transform = (parts["mag_visual"] as Node3D).global_transform
	_dropped_mags.append({
		"node": drop_mag,
		"vel": -global_transform.basis.y * 1.4 + global_transform.basis.z * 0.25,
		"ang": Vector3(randf_range(-7.0, 7.0), randf_range(-4.0, 4.0), randf_range(-7.0, 7.0)),
		"life": 1.6
	})

	_update_visual_state()
	return true

func try_insert_physical_magazine(mag_world_pos: Vector3) -> bool:
	if mag_inserted or _quick_reload_timer > 0.0:
		return false
	var radius := 0.145 * (1.0 + 0.65 * float(GameData.get_perk_stacks("mag_funnel")))
	if mag_world_pos.distance_to(get_magwell_world_pos()) > radius:
		return false

	mag_inserted = true
	ammo_in_mag = max_mag
	AudioManager.play_3d("mag_in", global_position, 0.5, 0.03, &"Weapons")
	haptic_requested.emit(false, 0.68, 0.06)
	haptic_requested.emit(true, 0.55, 0.05)

	# If a round was still chambered (tactical reload), ready to fire immediately!
	if chambered and not bolt_locked_open:
		_trigger_reload_perk_buff()

	_update_visual_state()
	return true

func rack_bolt_or_slide_release() -> bool:
	if _quick_reload_timer > 0.0:
		return false
	if mag_inserted and ammo_in_mag > 0 and (bolt_locked_open or not chambered):
		bolt_locked_open = false
		chambered = true
		_slide_kick = 0.052
		AudioManager.play_3d("bolt_rack", global_position, 1.0, 0.03, &"Weapons")
		haptic_requested.emit(false, 0.75, 0.065)
		_trigger_reload_perk_buff()
		_update_visual_state()
		return true
	return false

func start_quick_reload() -> bool:
	if _quick_reload_timer > 0.0:
		return false
	if mag_inserted and chambered and not bolt_locked_open and ammo_in_mag >= max_mag:
		return false
	_quick_reload_timer = 0.42
	AudioManager.play_3d("mag_out", global_position, -1.0, 0.04, &"Weapons")
	haptic_requested.emit(false, 0.45, 0.04)
	if parts.has("ammo_label"):
		(parts["ammo_label"] as Label3D).text = "LOAD"
		(parts["ammo_label"] as Label3D).modulate = Color(1.0, 0.72, 0.2)
	return true

func _complete_full_reload() -> void:
	mag_inserted = true
	ammo_in_mag = max_mag
	chambered = true
	bolt_locked_open = false
	AudioManager.play_3d("bolt_rack", global_position, 0.5, 0.03, &"Weapons")
	haptic_requested.emit(false, 0.70, 0.06)
	_trigger_reload_perk_buff()
	_update_visual_state()

func _trigger_reload_perk_buff() -> void:
	if GameData.get_perk_stacks("mag_funnel") > 0:
		GameData.reload_damage_buff_timer = 4.0

func _update_visual_state() -> void:
	if parts.is_empty():
		return
	(parts["mag_visual"] as Node3D).visible = mag_inserted
	(parts["mag_funnel_ring"] as Node3D).visible = (not mag_inserted) and (not is_holstered)

	var lbl: Label3D = parts["ammo_label"]
	if not mag_inserted:
		lbl.text = "NO MAG"
		lbl.modulate = Color(1.0, 0.35, 0.22)
	elif bolt_locked_open or not chambered:
		lbl.text = "RACK" if ammo_in_mag > 0 else "00"
		lbl.modulate = Color(1.0, 0.58, 0.16) if ammo_in_mag > 0 else Color(1.0, 0.25, 0.22)
	else:
		lbl.text = "%02d" % ammo_in_mag
		if ammo_in_mag <= int(ceil(max_mag * 0.26)):
			lbl.modulate = Color(1.0, 0.65, 0.18)
		else:
			lbl.modulate = Color(0.28, 0.94, 1.0)

func _update_laser_sight() -> void:
	var beam: MeshInstance3D = parts["laser_beam"]
	var dot: MeshInstance3D = parts["laser_dot"]
	if is_holstered or not bool(GameData.settings.get("laser_sight", true)):
		beam.visible = false
		dot.visible = false
		return

	var emitter: Marker3D = parts["laser_emitter"]
	var start_pos := emitter.global_position
	var forward := -emitter.global_transform.basis.z.normalized()
	var max_len := 28.0
	var end_pos := start_pos + forward * max_len

	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(start_pos, end_pos)
	q.collision_mask = (1 << 0) | (1 << 2) | (1 << 3)
	q.collide_with_areas = true
	var hit := space.intersect_ray(q)

	var dist := max_len
	if not hit.is_empty():
		end_pos = hit["position"]
		dist = start_pos.distance_to(end_pos)
		dot.visible = true
		dot.global_position = end_pos + (hit["normal"] as Vector3) * 0.012
	else:
		dot.visible = false

	beam.visible = dist > 0.05
	if beam.visible:
		var mid := (start_pos + end_pos) * 0.5
		var up_ref := Vector3.UP if absf(forward.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		beam.look_at_from_position(mid, end_pos, up_ref)
		beam.scale = Vector3(1.0, 1.0, dist)
