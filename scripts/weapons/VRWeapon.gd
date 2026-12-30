class_name VRWeapon
extends Node3D
## Full VR tactical weapon controller supporting:
## - Single & two-handed foregrip stabilization with spring-damper physical recoil
## - Realistic magazine ejection, magnetic magwell insertion, bolt lock & charging handle / bolt release
## - Upper-chest holster 1.35s auto-reload & quickdraw rail execution
## - All 56 weapon-specific & universal mechanic-driven Relics + stereoscopic 3D X-Hitmarkers + zero-GC ray queries

signal fired(weapon_id: String, ammo_remaining: int)
signal haptic_requested(is_offhand: bool, amplitude: float, duration: float)
signal weapon_killed_enemy(weapon_id: String, was_crit: bool)

var weapon_id: String = "carbine"
var spec: Dictionary = {}
var parts: Dictionary = {}

# Ammunition & mechanical state
var max_mag: int = 30
var ammo_in_mag: int = 30
var mag_inserted: bool = true
var chambered: bool = true
var bolt_locked_open: bool = false

# Timing, holster auto-reload & trigger state
var _fire_cooldown: float = 0.0
var _trigger_was_pressed: bool = false
var _muzzle_flash_timer: float = 0.0
var _quick_reload_timer: float = 0.0
var _holster_reload_accum: float = 0.0
var _time_since_last_shot: float = 5.0

# Spring-damper physical recoil
var _recoil_offset: Vector3 = Vector3.ZERO
var _recoil_vel: Vector3 = Vector3.ZERO
var _recoil_angles: Vector3 = Vector3.ZERO
var _recoil_ang_vel: Vector3 = Vector3.ZERO
var _slide_kick: float = 0.0

# Two-hand & player locomotion state (updated by VRPlayerRig)
var is_two_handed: bool = false
var is_holstered: bool = false
var player_move_grace_timer: float = 0.0
var player_camera_pos: Vector3 = Vector3(0, 1.65, 0)

# Weapon-specific Relic state trackers
var _shot_counter: int = 0
var _hit_counter: int = 0
var _metronome_burst_idx: int = 0
var _tactical_twin_charges: int = 0
var _underbarrel_gl_ready: bool = false
var _gauss_chain_active: bool = false
var _boss_crit_streak: int = 0
var _laser_lock_target: Object = null
var _laser_lock_time: float = 0.0
var _smg_spool_shots: int = 0
var _smg_tagged_target: Node3D = null
var _smg_tagged_timer: float = 0.0
var _hellfire_heat_stacks: int = 0
var _hellfire_double_shots: int = 0
var _quickdraw_ready: bool = false
var _quickdraw_timer: float = 0.0
var _pistol_burst_remaining: int = 0
var _pistol_burst_timer: float = 0.0
var _pistol_burst_target: Object = null
var _pistol_burst_hits_on_target: int = 0

# Pre-allocated physics ray queries (zero per-frame allocations on Pico 4!)
var _ray_query := PhysicsRayQueryParameters3D.new()
var _laser_query := PhysicsRayQueryParameters3D.new()

# Dropped empty mags (lightweight kinematic fall)
var _dropped_mags: Array[Dictionary] = []

func _init() -> void:
	var mask := (1 << 0) | (1 << 2) | (1 << 3)
	_ray_query.collision_mask = mask
	_ray_query.collide_with_areas = true
	_ray_query.collide_with_bodies = true
	_laser_query.collision_mask = mask
	_laser_query.collide_with_areas = true
	_laser_query.collide_with_bodies = true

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
	_holster_reload_accum = 0.0
	_shot_counter = 0
	_hit_counter = 0
	_smg_spool_shots = 0
	_pistol_burst_remaining = 0
	_update_visual_state()

func refresh_stats_from_upgrades() -> void:
	var prev_max := max_mag
	max_mag = GameData.get_effective_mag_size(weapon_id)
	if mag_inserted and chambered and not bolt_locked_open and (ammo_in_mag >= prev_max or ammo_in_mag > max_mag):
		ammo_in_mag = max_mag
	_update_visual_state()

func set_holstered(holstered: bool) -> void:
	is_holstered = holstered
	_holster_reload_accum = 0.0
	_pistol_burst_remaining = 0
	if parts.has("laser_beam"):
		(parts["laser_beam"] as Node3D).visible = false
		(parts["laser_dot"] as Node3D).visible = false
	if parts.has("foregrip_ring"):
		(parts["foregrip_ring"] as Node3D).visible = false
	if parts.has("mag_funnel_ring"):
		(parts["mag_funnel_ring"] as Node3D).visible = (not mag_inserted) and (not is_holstered)

func notify_quickdraw() -> void:
	if weapon_id == "pistol":
		if GameData.has_relic("sd_quickdraw_rail"):
			_quickdraw_ready = true
			_quickdraw_timer = 3.6
		if GameData.has_relic("sd_ricochet_coin_shot"):
			_toss_bounty_coin()

func instant_refill_and_chamber() -> void:
	max_mag = GameData.get_effective_mag_size(weapon_id)
	mag_inserted = true
	ammo_in_mag = max_mag
	chambered = true
	bolt_locked_open = false
	_update_visual_state()

func add_printed_ammo(amount: int) -> void:
	if mag_inserted and ammo_in_mag < max_mag:
		ammo_in_mag = mini(max_mag, ammo_in_mag + amount)
		if ammo_in_mag > 0:
			chambered = true
			bolt_locked_open = false
		_update_visual_state()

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

	if player_move_grace_timer > 0.0:
		player_move_grace_timer = maxf(0.0, player_move_grace_timer - delta)
	if _smg_tagged_timer > 0.0:
		_smg_tagged_timer = maxf(0.0, _smg_tagged_timer - delta)
	if _quickdraw_timer > 0.0:
		_quickdraw_timer -= delta
		if _quickdraw_timer <= 0.0:
			_quickdraw_ready = false

	# Short-circuit holstered weapon (zero recoil/laser physics cost!) + 1.35s Holster Auto-Reload!
	if is_holstered:
		if not mag_inserted or not chambered or bolt_locked_open or ammo_in_mag < max_mag:
			_holster_reload_accum += delta
			if _holster_reload_accum >= 1.35:
				_holster_reload_accum = 0.0
				instant_refill_and_chamber()
				AudioManager.play_3d("mag_in", global_position, -5.0, 0.04, &"Weapons")
		if not _dropped_mags.is_empty():
			_tick_dropped_mags(delta)
		return

	_time_since_last_shot += delta
	if _time_since_last_shot > 0.25:
		_metronome_burst_idx = 0
		_smg_spool_shots = 0

	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)

	# Fan the Hammer (#41 sd_fan_the_hammer) 3-round pistol burst follow-up shots
	if _pistol_burst_remaining > 0:
		_pistol_burst_timer -= delta
		if _pistol_burst_timer <= 0.0:
			_pistol_burst_remaining -= 1
			_pistol_burst_timer = 0.048
			_fire_single_discharge(true)

	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer -= delta
		if _muzzle_flash_timer <= 0.0 and parts.has("muzzle_flash"):
			(parts["muzzle_flash"] as Node3D).visible = false

	# Quick reload timer animation
	if _quick_reload_timer > 0.0:
		_quick_reload_timer -= delta
		_slide_kick = sin(clampf(1.0 - _quick_reload_timer / 0.42, 0.0, 1.0) * PI) * 0.045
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

	if not _dropped_mags.is_empty():
		_tick_dropped_mags(delta)

	_update_laser_sight(delta)

func _tick_dropped_mags(delta: float) -> void:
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

func update_trigger_input(trigger_value: float, _delta: float) -> void:
	if is_holstered or parts.is_empty():
		return
	var trig_pivot: Node3D = parts["trigger_pivot"]
	trig_pivot.rotation_degrees.x = -trigger_value * 26.0

	var pressed := trigger_value >= 0.62
	var automatic := bool(spec.get("automatic", false))
	if weapon_id == "shotgun" and GameData.carnage_auto_shotgun_timer > 0.0:
		automatic = true

	if pressed:
		if automatic:
			if _fire_cooldown <= 0.0:
				try_fire()
		else:
			if not _trigger_was_pressed and _fire_cooldown <= 0.0:
				try_fire()
	elif trigger_value < 0.35:
		_trigger_was_pressed = false
		_smg_spool_shots = 0

	if pressed:
		_trigger_was_pressed = true

func try_fire() -> bool:
	if _quick_reload_timer > 0.0 or is_holstered:
		return false

	if not chambered or ammo_in_mag <= 0:
		AudioManager.play_3d("dry_fire", global_position, -2.0, 0.04, &"Weapons")
		haptic_requested.emit(false, 0.22, 0.025)
		_fire_cooldown = 0.18
		if str(GameData.settings.get("reload_mode", "realistic")) == "quick":
			start_quick_reload()
		return false

	var interval := GameData.get_fire_rate_interval(weapon_id)
	# SMG Vortex Spool (#30): ramp fire rate up to +65% during continuous trigger hold!
	if weapon_id == "smg" and GameData.has_relic("smg_vortex_spool"):
		var spool_ratio := clampf(float(_smg_spool_shots) / 14.0, 0.0, 1.0)
		interval /= (1.0 + 0.65 * spool_ratio)
	if GameData.overlord_stacks >= 1:
		interval *= 0.88
	_fire_cooldown = maxf(0.028, interval)

	# Pistol Fan the Hammer (#41): initiate 3-round burst!
	if weapon_id == "pistol" and GameData.has_relic("sd_fan_the_hammer") and not GameData.has_relic("sd_judgement_handcannon"):
		_pistol_burst_target = null
		_pistol_burst_hits_on_target = 0
		_pistol_burst_remaining = mini(2, ammo_in_mag - 1)
		_pistol_burst_timer = 0.048

	return _fire_single_discharge(false)

func _fire_single_discharge(is_burst_followup: bool) -> bool:
	if not chambered or ammo_in_mag <= 0:
		_pistol_burst_remaining = 0
		return false

	_shot_counter += 1
	_time_since_last_shot = 0.0
	if weapon_id == "smg":
		_smg_spool_shots += 1
	if weapon_id == "shotgun" and GameData.has_relic("sg_hellfire_pump_nova"):
		_hellfire_heat_stacks = mini(8, _hellfire_heat_stacks + 1)

	var is_full_mag_first_shot := (ammo_in_mag == max_mag)

	# Legacy Overclock Bolt or Carbine Tactical Chamber (#03 cb_tactical_chamber) twin-shot!
	var oc_stacks := GameData.get_perk_stacks("overclock_bolt")
	var free_twin_shot := (oc_stacks > 0 and randf() < minf(0.65, 0.28 * oc_stacks))
	if weapon_id == "carbine" and _tactical_twin_charges > 0:
		_tactical_twin_charges -= 1
		free_twin_shot = true

	if not free_twin_shot:
		ammo_in_mag -= 1

	var hit_empty_mag := false
	if ammo_in_mag <= 0:
		ammo_in_mag = 0
		chambered = false
		bolt_locked_open = true
		hit_empty_mag = true

	var muzzle: Marker3D = parts["muzzle_marker"]
	var eject: Marker3D = parts["eject_marker"]
	var pitch_shift := 0.045
	AudioManager.play_3d("shot_" + weapon_id, muzzle.global_position, 0.0, pitch_shift, &"Weapons")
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

	# Physical recoil calculation (locked to zero after 12 shots with SMG Vortex Spool #30 or zero vertical kick on Fan the Hammer #41!)
	var rec_mult := GameData.get_recoil_multiplier()
	if is_two_handed:
		rec_mult *= float(spec["two_hand_recoil_mult"])
	if weapon_id == "smg" and GameData.has_relic("smg_vortex_spool") and _smg_spool_shots >= 12:
		rec_mult = 0.0
	var kick: Vector3 = spec["recoil_kick"]
	_recoil_vel += kick * (14.5 * rec_mult)
	var pitch := float(spec["recoil_pitch"]) * rec_mult
	if is_burst_followup and GameData.has_relic("sd_fan_the_hammer"):
		pitch *= 0.15
	var yaw := randf_range(-1.0, 1.0) * float(spec["recoil_yaw"]) * rec_mult
	_recoil_ang_vel += Vector3(pitch * 15.0, yaw * 15.0, randf_range(-0.12, 0.12) * rec_mult)

	# Determine shot modifiers from active Relics
	var forward_dir := -muzzle.global_transform.basis.z.normalized()
	var base_dmg := float(spec["damage"]) * GameData.get_weapon_damage_multiplier(weapon_id)
	if GameData.reload_damage_buff_timer > 0.0:
		base_dmg *= 1.25
	var hs_mult := float(spec["headshot_mult"]) + 0.65 * float(GameData.get_perk_stacks("headhunter"))
	var total_pellets := int(spec.get("pellets", 1))
	var spread_deg := float(spec.get("spread_deg", 1.0)) * GameData.get_recoil_multiplier()
	if is_two_handed:
		spread_deg *= float(spec.get("two_hand_spread_mult", 0.5))

	var shot_flags := {
		"pierce_shield": false,
		"pierce_world": false,
		"explosive_radius": 0.0,
		"explosive_dmg": 0.0,
		"stagger": false,
		"is_gauss": false,
		"full_mag_first": is_full_mag_first_shot,
		"tracer_color": spec["muzzle_color"],
		"crouch_emp_bonus": false
	}

	# Universal Crouch Aegis (#45): first shot after crouch charge deals +60 EMP shield-breaker!
	if GameData.crouch_charge_ready:
		GameData.crouch_charge_ready = false
		base_dmg += 60.0
		shot_flags["pierce_shield"] = true
		shot_flags["crouch_emp_bonus"] = true
		shot_flags["tracer_color"] = Color(0.25, 0.96, 1.0, 0.98)

	# Universal Overlord Exo-Link Tier 5 (#56): all rounds gain 1.8m plasma explosion!
	if GameData.overlord_stacks >= 5:
		shot_flags["explosive_radius"] = maxf(float(shot_flags["explosive_radius"]), 1.8)
		shot_flags["explosive_dmg"] = maxf(float(shot_flags["explosive_dmg"]), base_dmg * 0.65)

	# --- CARBINE EXCLUSIVE MECHANICS ---
	if weapon_id == "carbine":
		if GameData.has_relic("cb_burst_metronome"):
			_metronome_burst_idx += 1
			if _metronome_burst_idx == 3:
				shot_flags["pierce_shield"] = true
				shot_flags["explosive_radius"] = maxf(float(shot_flags["explosive_radius"]), 1.8)
				shot_flags["explosive_dmg"] = base_dmg * 1.35
				shot_flags["tracer_color"] = Color(0.32, 0.95, 1.0, 0.98)
		if GameData.has_relic("cb_laser_targeter") and _laser_lock_time >= 0.4 and is_instance_valid(_laser_lock_target):
			spread_deg = 0.0
		if GameData.has_relic("cb_penetrating_sabot") and is_two_handed:
			shot_flags["pierce_world"] = true
			shot_flags["pierce_shield"] = true
		if GameData.has_relic("cb_holo_smartlock") and is_two_handed and (_shot_counter % 3 == 0):
			var lock_head := _find_cone_enemy_head(muzzle.global_position, forward_dir, 7.5)
			if lock_head != Vector3.ZERO:
				forward_dir = (lock_head - muzzle.global_position).normalized()
				spread_deg = 0.0
				shot_flags["tracer_color"] = Color(0.88, 0.42, 1.0, 0.98)
		if _underbarrel_gl_ready and GameData.has_relic("cb_underbarrel_gl"):
			_underbarrel_gl_ready = false
			_launch_underbarrel_40mm(muzzle.global_position, forward_dir)
		if GameData.has_relic("cb_gauss_overdrive") and (_gauss_chain_active or (_shot_counter % 6 == 0)):
			_gauss_chain_active = false
			base_dmg *= 2.60
			spread_deg = 0.0
			shot_flags["is_gauss"] = true
			shot_flags["pierce_shield"] = true
			shot_flags["pierce_world"] = true
			shot_flags["stagger"] = true
			shot_flags["tracer_color"] = Color(0.28, 0.98, 1.0, 1.0)

	# --- SHOTGUN EXCLUSIVE MECHANICS ---
	elif weapon_id == "shotgun":
		if GameData.has_relic("sg_sonic_deflector"):
			_emit_shotgun_sonic_cone(muzzle.global_position, forward_dir)
		if GameData.has_relic("sg_adaptive_choke"):
			if is_two_handed:
				total_pellets = 1
				spread_deg = 0.0
				base_dmg = float(spec["damage"]) * 8.0 * 1.15 * GameData.get_weapon_damage_multiplier(weapon_id)
				hs_mult = maxf(hs_mult, 2.4)
				shot_flags["pierce_shield"] = true
				shot_flags["tracer_color"] = Color(0.28, 0.95, 1.0, 1.0)
			else:
				total_pellets = 12
				spread_deg = 6.2
		if _hellfire_double_shots > 0:
			_hellfire_double_shots -= 1
			total_pellets *= 2
			shot_flags["tracer_color"] = Color(1.0, 0.36, 0.12, 0.98)

	# --- SMG EXCLUSIVE MECHANICS ---
	elif weapon_id == "smg":
		if GameData.has_relic("smg_kinetic_feeder") and player_move_grace_timer > 0.0:
			spread_deg = 0.0
		if GameData.has_relic("smg_vortex_spool") and _smg_spool_shots >= 12:
			spread_deg = 0.0
		if GameData.has_relic("smg_phase_bolt") and player_move_grace_timer > 0.0:
			shot_flags["phase_shield_pierce"] = true
		if GameData.has_relic("smg_tracer_tag") and _smg_tagged_timer > 0.0 and is_instance_valid(_smg_tagged_target) and _smg_tagged_target.get("is_dead") != true:
			var to_tag := ((_smg_tagged_target.global_position + Vector3(0, 1.2, 0)) - muzzle.global_position).normalized()
			if rad_to_deg(acos(clampf(forward_dir.dot(to_tag), -1.0, 1.0))) <= 12.5:
				forward_dir = to_tag
				spread_deg *= 0.25
		if GameData.has_relic("smg_twin_viper_drone"):
			var cadence := 3 if is_two_handed else 2
			if _shot_counter % cadence == 0:
				_fire_wingman_viper_beam(muzzle.global_position, forward_dir, base_dmg * 0.95)

	# --- PISTOL EXCLUSIVE MECHANICS ---
	elif weapon_id == "pistol":
		if GameData.has_relic("sd_judgement_handcannon"):
			base_dmg = 135.0 * GameData.get_weapon_damage_multiplier(weapon_id)
			shot_flags["explosive_radius"] = maxf(float(shot_flags["explosive_radius"]), 2.2)
			shot_flags["explosive_dmg"] = 75.0
			shot_flags["tracer_color"] = Color(1.0, 0.55, 0.16, 1.0)
		if _quickdraw_ready and GameData.has_relic("sd_quickdraw_rail"):
			_quickdraw_ready = false
			base_dmg *= 2.80
			shot_flags["pierce_shield"] = true
			shot_flags["stagger"] = true
			shot_flags["tracer_color"] = Color(0.28, 0.98, 1.0, 1.0)

	if free_twin_shot:
		total_pellets += 1

	# Shotgun Flak Cannon Core (#21 sg_flak_cannon_core): proximity airburst flak shell!
	if weapon_id == "shotgun" and GameData.has_relic("sg_flak_cannon_core"):
		_fire_flak_airburst_shell(muzzle.global_position, forward_dir, base_dmg, shot_flags)
	else:
		var pellet_hits_by_enemy := {}
		var center_impact_pos := Vector3.ZERO
		for p_i in range(total_pellets):
			var dir := _apply_cone_spread(forward_dir, spread_deg if p_i > 0 or total_pellets > 1 else spread_deg * 0.45)
			var hit_info := _fire_ballistic_ray(muzzle.global_position, dir, base_dmg, hs_mult, free_twin_shot, shot_flags)
			if p_i == 0 and hit_info.has("pos"):
				center_impact_pos = hit_info["pos"]
			if hit_info.has("enemy") and is_instance_valid(hit_info["enemy"]):
				var e_obj: Object = hit_info["enemy"]
				pellet_hits_by_enemy[e_obj] = int(pellet_hits_by_enemy.get(e_obj, 0)) + 1

		# Shotgun multi-pellet post-shot hooks
		if weapon_id == "shotgun" and center_impact_pos != Vector3.ZERO:
			if GameData.has_relic("sg_dragons_breath"):
				VFXPool.spawn_ground_hazard("fire_pool", center_impact_pos, 2.2, 4.0, 28.0)
			if is_full_mag_first_shot and GameData.has_relic("sg_gravity_grapple"):
				_apply_gravity_grapple(center_impact_pos, 5.2)
		if weapon_id == "shotgun" and GameData.has_relic("sg_flechette_bleed"):
			for e_obj in pellet_hits_by_enemy.keys():
				if int(pellet_hits_by_enemy[e_obj]) >= 4 and is_instance_valid(e_obj) and e_obj.has_method("apply_flechette_embed"):
					e_obj.call("apply_flechette_embed")

	# SMG Lightning Storm Core (#33): hitting 0 ammo triggers 0.12s auto-reload & room-wide thunderstrike!
	if hit_empty_mag and weapon_id == "smg" and GameData.has_relic("smg_lightning_storm_core"):
		_trigger_smg_thunderstorm_finale(muzzle.global_position)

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

func _fire_ballistic_ray(origin: Vector3, dir: Vector3, base_dmg: float, hs_mult: float, is_overclock: bool, shot_flags: Dictionary) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var end_pos := origin + dir * 65.0
	var mask := (1 << 0) | (1 << 2) | (1 << 3)
	if bool(shot_flags.get("pierce_shield", false)):
		mask = (1 << 0) | (1 << 2) # Bypass Layer 4 Riot Shield completely!

	_ray_query.from = origin
	_ray_query.to = end_pos
	_ray_query.collision_mask = mask
	_ray_query.exclude = []

	var hit := space.intersect_ray(_ray_query)
	var tracer_col: Color = Color(0.28, 0.95, 1.0, 0.95) if is_overclock else (shot_flags.get("tracer_color", spec["muzzle_color"]) as Color)

	if hit.is_empty():
		VFXPool.spawn_tracer(origin, end_pos, tracer_col, 0.14 if bool(shot_flags.get("is_gauss", false)) else 0.07)
		return {}

	var hit_pos: Vector3 = hit["position"]
	var hit_normal: Vector3 = hit["normal"]
	var collider: Object = hit["collider"]
	VFXPool.spawn_tracer(origin, hit_pos, tracer_col, 0.15 if bool(shot_flags.get("is_gauss", false)) else 0.07)

	# 1. Mid-Air Bounty Coin Ricochet (#39 sd_ricochet_coin_shot)
	if collider is Area3D and collider.has_meta("is_bounty_coin"):
		VFXPool.trigger_bounty_coin_ricochet(collider as Area3D, base_dmg)
		VFXPool.spawn_hitmarker(hit_pos, player_camera_pos, 2)
		return {"pos": hit_pos}

	# 2. Mid-Air Shootable Grenade Airburst (#37 sd_deadeye_shoot_nade)
	if collider is Area3D and collider.has_meta("is_shootable_grenade"):
		var nade: Node = collider.get_meta("grenade_node")
		if is_instance_valid(nade) and nade.has_method("on_midair_shot"):
			nade.call("on_midair_shot")
			VFXPool.spawn_hitmarker(hit_pos, player_camera_pos, 3)
		return {"pos": hit_pos}

	var hit_enemy: Object = null
	if collider and collider.has_method("on_ballistic_hit"):
		var result: Dictionary = collider.call("on_ballistic_hit", base_dmg, hs_mult, float(spec.get("shield_mult", 1.0)), hit_pos, hit_normal, dir)
		hit_enemy = collider
		_handle_post_hit_perks(collider, origin, hit_pos, base_dmg, result, shot_flags)
	elif collider and collider.has_meta("hit_receiver"):
		var recv: Node = collider.get_meta("hit_receiver")
		if is_instance_valid(recv) and recv.has_method("on_hitbox_shot"):
			var zone: String = str(collider.get_meta("hit_zone", "body"))
			# SMG Phase Bolt (#27): 70% damage pierces riot shields while moving!
			if zone == "shield" and bool(shot_flags.get("phase_shield_pierce", false)) and recv.has_method("apply_direct_perk_damage"):
				recv.call("apply_direct_perk_damage", base_dmg * 0.70, Color(0.32, 0.96, 1.0))
			var result: Dictionary = recv.call("on_hitbox_shot", zone, base_dmg, hs_mult, float(spec.get("shield_mult", 1.0)), hit_pos, hit_normal, dir)
			hit_enemy = recv
			_handle_post_hit_perks(recv, origin, hit_pos, base_dmg, result, shot_flags)
	else:
		# World / Cover surface impact
		VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(1.0, 0.78, 0.35), 5, 4.8)
		var rico_stacks := GameData.get_perk_stacks("ricochet_core")
		if weapon_id == "carbine" and GameData.has_relic("cb_ricochet_beacon"):
			_try_smart_ricochet(hit_pos, hit_normal, base_dmg * 0.85, true)
		elif weapon_id == "shotgun" and GameData.has_relic("sg_ricochet_flak"):
			_try_smart_ricochet(hit_pos, hit_normal, base_dmg * 0.80, false)
		elif rico_stacks > 0:
			_try_smart_ricochet(hit_pos, hit_normal, base_dmg * (0.65 + 0.15 * rico_stacks), false)

	# Explosive bullet payload (Metronome 3rd shot / Judgement Handcannon / Overlord Tier 5)
	var exp_rad := float(shot_flags.get("explosive_radius", 0.0))
	if exp_rad > 0.05:
		var exp_dmg := float(shot_flags.get("explosive_dmg", base_dmg))
		VFXPool.spawn_shockwave(hit_pos, exp_rad, tracer_col, 0.22)
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e != hit_enemy and e.get("is_dead") != true:
				if (e as Node3D).global_position.distance_to(hit_pos) <= exp_rad and e.has_method("apply_explosion_damage"):
					e.call("apply_explosion_damage", exp_dmg, hit_pos)

	# Penetrating Sabot (#05) / Gauss Overdrive (#11): pierce thin cover or first enemy!
	if bool(shot_flags.get("pierce_world", false)):
		var step_origin := hit_pos + dir * 0.65
		_ray_query.from = step_origin
		_ray_query.to = step_origin + dir * 40.0
		if collider is CollisionObject3D:
			_ray_query.exclude = [(collider as CollisionObject3D).get_rid()]
		var hit2 := space.intersect_ray(_ray_query)
		if not hit2.is_empty():
			var hp2: Vector3 = hit2["position"]
			var col2: Object = hit2["collider"]
			VFXPool.spawn_tracer(step_origin, hp2, tracer_col, 0.12)
			if col2 and col2.has_meta("hit_receiver"):
				var recv2: Node = col2.get_meta("hit_receiver")
				if is_instance_valid(recv2) and recv2 != hit_enemy and recv2.has_method("on_hitbox_shot"):
					var z2 := str(col2.get_meta("hit_zone", "body"))
					var res2: Dictionary = recv2.call("on_hitbox_shot", z2, base_dmg * 0.85, hs_mult, 1.2, hp2, hit2["normal"], dir)
					_handle_post_hit_perks(recv2, origin, hp2, base_dmg * 0.85, res2, {"is_gauss": shot_flags.get("is_gauss", false)})

	return {"pos": hit_pos, "enemy": hit_enemy}

func _handle_post_hit_perks(target_enemy: Object, fire_origin: Vector3, hit_pos: Vector3, base_dmg: float, result: Dictionary, shot_flags: Dictionary) -> void:
	var killed := bool(result.get("killed", false))
	var was_crit := bool(result.get("crit", false))
	var hit_shield := bool(result.get("shield", false))
	_hit_counter += 1

	# Stereoscopic 3D X-Hitmarker + 2D crisp audio!
	var hm_style := 3 if killed else (2 if was_crit else (1 if hit_shield else 0))
	VFXPool.spawn_hitmarker(hit_pos, player_camera_pos, hm_style)

	if bool(shot_flags.get("stagger", false)) and not killed and is_instance_valid(target_enemy) and target_enemy.has_method("apply_emp_stun"):
		target_enemy.call("apply_emp_stun", 1.35)

	# Standing inside Nanite Heal Zone (#51) grants bonus plasma burn!
	var burn_stacks := GameData.get_perk_stacks("plasma_burn")
	if weapon_id == "carbine" and GameData.has_relic("cb_laser_targeter") and target_enemy == _laser_lock_target:
		burn_stacks += 1
	if not killed and burn_stacks > 0 and is_instance_valid(target_enemy) and target_enemy.has_method("apply_plasma_burn"):
		target_enemy.call("apply_plasma_burn", 18.0 * float(burn_stacks), 3.5)

	# Carbine Post-Hit Relics
	if weapon_id == "carbine":
		if GameData.has_relic("cb_underbarrel_gl") and (_hit_counter % 8 == 0):
			_underbarrel_gl_ready = true
		if GameData.has_relic("cb_resonance_spike") and is_instance_valid(target_enemy) and target_enemy.has_method("add_resonance_spike"):
			var burst_triggered := bool(target_enemy.call("add_resonance_spike"))
			if burst_triggered:
				VFXPool.spawn_homing_micro_missiles(hit_pos, 3, 48.0, Color(0.85, 0.38, 1.0))
		if GameData.has_relic("cb_orbital_laser_link"):
			var summon_orbital := (killed and was_crit)
			if not summon_orbital and was_crit and (target_enemy is BossTitanMech or (is_instance_valid(target_enemy) and target_enemy.is_in_group("bosses"))):
				_boss_crit_streak += 1
				if _boss_crit_streak >= 4:
					_boss_crit_streak = 0
					summon_orbital = true
			if summon_orbital:
				VFXPool.spawn_ground_hazard("orbital_laser", hit_pos, 2.2, 4.2, 65.0)
		if killed and bool(shot_flags.get("is_gauss", false)):
			_gauss_chain_active = true

	# Shotgun Post-Hit Relics
	elif weapon_id == "shotgun":
		var dist := fire_origin.distance_to(hit_pos)
		if dist <= 6.2 and GameData.has_relic("sg_breach_momentum"):
			GameData.add_overcharge_armor(4.0)
		if dist <= 7.0 and is_instance_valid(target_enemy) and target_enemy.has_method("try_detonate_flechette"):
			target_enemy.call("try_detonate_flechette")
		if killed and dist <= 8.5 and GameData.has_relic("sg_carnage_autoloader"):
			ammo_in_mag = mini(max_mag, ammo_in_mag + 2)
			mag_inserted = true
			chambered = true
			bolt_locked_open = false
			GameData.carnage_auto_shotgun_timer = 2.5
			_update_visual_state()

	# SMG Post-Hit Relics
	elif weapon_id == "smg":
		if GameData.has_relic("smg_tracer_tag") and (_shot_counter % 5 == 0) and is_instance_valid(target_enemy) and target_enemy is Node3D:
			_smg_tagged_target = target_enemy as Node3D
			_smg_tagged_timer = 4.0
		if GameData.has_relic("smg_static_discharge") and (_hit_counter % 8 == 0):
			_chain_arc_from(hit_pos, 2, 42.0, target_enemy)
		if GameData.has_relic("smg_micro_swarm") and (_hit_counter % 10 == 0):
			VFXPool.spawn_homing_micro_missiles(fire_origin + Vector3(0, 0.08, 0), 2, 46.0, Color(0.25, 0.94, 1.0))
		if killed and was_crit and GameData.has_relic("smg_rewind_mag"):
			ammo_in_mag = mini(max_mag, ammo_in_mag + 16)
			chambered = true
			bolt_locked_open = false
			GameData.armor = minf(GameData.max_armor, GameData.armor + 20.0)
			GameData.stats_changed.emit()
			_update_visual_state()
		if not killed and GameData.has_relic("smg_neuro_toxin") and is_instance_valid(target_enemy) and target_enemy.has_method("add_neuro_toxin"):
			target_enemy.call("add_neuro_toxin", 1)
		if GameData.has_relic("smg_lightning_storm_core") and randf() < 0.35:
			_chain_arc_from(hit_pos, 3, 38.0, target_enemy)

	# Pistol Post-Hit Relics
	elif weapon_id == "pistol":
		if GameData.has_relic("sd_fan_the_hammer"):
			if _pistol_burst_target == null or _pistol_burst_target == target_enemy:
				_pistol_burst_target = target_enemy
				_pistol_burst_hits_on_target += 1
				if _pistol_burst_hits_on_target == 3 and is_instance_valid(target_enemy) and target_enemy.has_method("apply_direct_perk_damage"):
					VFXPool.spawn_shockwave(hit_pos, 1.6, Color(1.0, 0.72, 0.2), 0.20)
					target_enemy.call("apply_direct_perk_damage", 120.0, Color(1.0, 0.80, 0.22))
		if killed and was_crit and GameData.has_relic("sd_judgement_handcannon"):
			ammo_in_mag = mini(max_mag, ammo_in_mag + 2)
			chambered = true
			bolt_locked_open = false
			GameData.hand_cannon_buff_timer = 5.0
			_update_visual_state()

	# Legacy Headhunter / Arc Rounds compatibility
	if killed and was_crit:
		var hh := GameData.get_perk_stacks("headhunter")
		if hh > 0 and mag_inserted:
			ammo_in_mag = mini(max_mag, ammo_in_mag + 3 * hh)
			chambered = true
			bolt_locked_open = false
			_update_visual_state()

	var arc := GameData.get_perk_stacks("arc_rounds")
	if arc > 0:
		_chain_arc_from(hit_pos, 1, base_dmg * (0.45 + 0.20 * float(arc)), target_enemy)

	if killed:
		weapon_killed_enemy.emit(weapon_id, was_crit)

func _chain_arc_from(hit_pos: Vector3, max_targets: int, arc_dmg: float, exclude_obj: Object) -> void:
	var hit_so_far := 0
	for n in get_tree().get_nodes_in_group("enemies"):
		if hit_so_far >= max_targets:
			break
		if n == exclude_obj or not is_instance_valid(n) or n.get("is_dead") == true:
			continue
		var enemy_node := n as Node3D
		var target_pos := enemy_node.global_position + Vector3(0, 1.15, 0)
		if hit_pos.distance_to(target_pos) <= 5.4:
			hit_so_far += 1
			VFXPool.spawn_tracer(hit_pos, target_pos, Color(0.2, 0.92, 1.0, 0.98), 0.14)
			VFXPool.spawn_impact_sparks(target_pos, Vector3.UP, Color(0.2, 0.92, 1.0), 5, 5.0)
			if enemy_node.has_method("apply_direct_perk_damage"):
				enemy_node.call("apply_direct_perk_damage", arc_dmg, Color(0.25, 0.92, 1.0))

func _try_smart_ricochet(hit_pos: Vector3, hit_normal: Vector3, rico_dmg: float, stagger_shield: bool) -> void:
	var nearest := _find_nearest_enemy(hit_pos, 9.8, null)
	if nearest and nearest.has_method("apply_direct_perk_damage"):
		var target_pos: Vector3 = nearest.global_position + Vector3(0, 1.15, 0)
		if (target_pos - hit_pos).dot(hit_normal) > -0.35:
			VFXPool.spawn_tracer(hit_pos, target_pos, Color(1.0, 0.55, 0.15, 0.95), 0.11)
			VFXPool.spawn_impact_sparks(target_pos, Vector3.UP, Color(1.0, 0.65, 0.2), 5, 5.0)
			nearest.call("apply_direct_perk_damage", rico_dmg, Color(1.0, 0.72, 0.22))
			if stagger_shield and nearest.has_method("apply_emp_stun"):
				nearest.call("apply_emp_stun", 1.1)

func _find_nearest_enemy(from_pos: Vector3, max_dist: float, exclude_obj: Object) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for n in get_tree().get_nodes_in_group("enemies"):
		if n == exclude_obj or not is_instance_valid(n) or n.get("is_dead") == true:
			continue
		var enemy_node := n as Node3D
		var d := from_pos.distance_to(enemy_node.global_position + Vector3(0, 1.0, 0))
		if d < best_d:
			best_d = d
			best = enemy_node
	return best

func _find_cone_enemy_head(origin: Vector3, forward: Vector3, max_angle_deg: float) -> Vector3:
	var best_pt := Vector3.ZERO
	var best_cos := cos(deg_to_rad(max_angle_deg))
	for n in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(n) or n.get("is_dead") == true:
			continue
		var e := n as Node3D
		var head_pt := e.global_position + Vector3(0, 1.54, 0)
		var dir := (head_pt - origin).normalized()
		var c := forward.dot(dir)
		if c > best_cos:
			best_cos = c
			best_pt = head_pt
	return best_pt

func _launch_underbarrel_40mm(origin: Vector3, forward: Vector3) -> void:
	var g := TacticalGrenade.new()
	g.is_sub_munition = true
	g.is_held = false
	g.is_armed = true
	g.fuse_timer = 0.75
	get_tree().current_scene.add_child(g)
	g.global_position = origin + forward * 0.15
	g.velocity = forward * 16.5 + Vector3(0, 2.2, 0)
	AudioManager.play_3d("grenade_pin", origin, 1.5, 0.1)

func _emit_shotgun_sonic_cone(origin: Vector3, forward: Vector3) -> void:
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if not is_instance_valid(p):
			continue
		var p3 := p as Node3D
		var to_p := p3.global_position - origin
		var d := to_p.length()
		if d <= 4.2 and d > 0.05 and forward.dot(to_p / d) >= 0.45:
			if d <= 2.5 and p.has_method("reflect_to_sender"):
				p.call("reflect_to_sender", forward)
			else:
				VFXPool.spawn_impact_sparks(p3.global_position, forward, Color(0.3, 0.95, 1.0), 4, 4.0)
				p.queue_free()

func _apply_gravity_grapple(center: Vector3, radius: float) -> void:
	VFXPool.spawn_shockwave(center, radius * 0.85, Color(0.65, 0.28, 1.0), 0.24)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not (e is BossTitanMech) and not e.is_in_group("bosses") and e.get("is_dead") != true:
			var e3 := e as Node3D
			var diff := Vector3(center.x - e3.global_position.x, 0.0, center.z - e3.global_position.z)
			var d := diff.length()
			if d > 0.6 and d <= radius:
				e3.global_position += diff * 0.58

func _fire_flak_airburst_shell(origin: Vector3, forward: Vector3, pellet_dmg: float, shot_flags: Dictionary) -> void:
	var burst_dist := 9.0
	var nearest := _find_nearest_enemy(origin, 16.0, null)
	if nearest:
		burst_dist = clampf(origin.distance_to(nearest.global_position + Vector3(0, 1.1, 0)) - 0.55, 1.6, 15.0)
	var burst_pt := origin + forward * burst_dist
	VFXPool.spawn_tracer(origin, burst_pt, Color(1.0, 0.65, 0.18, 0.98), 0.10)
	VFXPool.spawn_shockwave(burst_pt, 2.6, Color(1.0, 0.52, 0.15), 0.22)
	AudioManager.play_3d("explosion", burst_pt, -3.5, 0.15)
	var flak_flags := shot_flags.duplicate()
	flak_flags["pierce_shield"] = true
	for i in range(14):
		var shard_dir := _apply_cone_spread(forward, 34.0)
		_fire_ballistic_ray(burst_pt, shard_dir, pellet_dmg * 0.85, 1.8, false, flak_flags)

func _fire_wingman_viper_beam(origin: Vector3, forward: Vector3, beam_dmg: float) -> void:
	var drone_pos := player_camera_pos + Vector3(-0.28, 0.12, -0.15)
	var target := _find_nearest_enemy(origin + forward * 6.0, 16.0, null)
	if target == null:
		target = _find_nearest_enemy(drone_pos, 14.0, null)
	if target and target.has_method("apply_direct_perk_damage"):
		var aim_pt := target.global_position + Vector3(0, 1.25, 0)
		VFXPool.spawn_tracer(drone_pos, aim_pt, Color(0.22, 0.96, 1.0, 0.95), 0.09)
		target.call("apply_direct_perk_damage", beam_dmg, Color(0.28, 0.94, 1.0))

func _trigger_smg_thunderstorm_finale(origin: Vector3) -> void:
	instant_refill_and_chamber()
	VFXPool.spawn_shockwave(origin, 5.0, Color(0.25, 0.94, 1.0), 0.28)
	AudioManager.play_3d("explosion", origin, -1.0, 0.2)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.get("is_dead") != true and e.has_method("apply_direct_perk_damage"):
			var ep := (e as Node3D).global_position + Vector3(0, 1.3, 0)
			VFXPool.spawn_tracer(ep + Vector3(0, 4.5, 0), ep, Color(0.30, 0.96, 1.0, 1.0), 0.20)
			e.call("apply_direct_perk_damage", 95.0, Color(0.30, 0.96, 1.0))

func _toss_bounty_coin() -> void:
	var muzzle: Marker3D = parts["muzzle_marker"]
	var fwd := -muzzle.global_transform.basis.z.normalized()
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()
	VFXPool.spawn_bounty_coin(muzzle.global_position + fwd * 0.35 + Vector3(0, 0.12, 0), fwd * 3.2 + Vector3(0, 2.5, 0))

# === REALISTIC & QUICK RELOAD API ===

func eject_magazine() -> bool:
	if _quick_reload_timer > 0.0:
		return false
	var prev_ammo := ammo_in_mag
	if str(GameData.settings.get("reload_mode", "realistic")) == "quick":
		_on_mag_discarded_relics(prev_ammo)
		return start_quick_reload()

	if not mag_inserted:
		return false
	mag_inserted = false
	ammo_in_mag = 1 if chambered else 0
	AudioManager.play_3d("mag_out", global_position, 0.0, 0.04, &"Weapons")
	haptic_requested.emit(false, 0.42, 0.04)

	if not _on_mag_discarded_relics(prev_ammo):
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

func _on_mag_discarded_relics(prev_ammo: int) -> bool:
	var mag_pos := get_magwell_world_pos()
	var fwd := -global_transform.basis.z.normalized()
	if weapon_id == "carbine" and prev_ammo <= 8 and GameData.has_relic("cb_mag_claymore"):
		VFXPool.spawn_claymore_mag(mag_pos, fwd * 4.2 + Vector3(0, 1.4, 0))
		return true
	if weapon_id == "smg" and prev_ammo <= 15 and GameData.has_relic("smg_holo_turret_mag"):
		VFXPool.spawn_holo_turret(global_position + fwd * 0.65 + Vector3(0, 0.15, 0))
		return true
	if weapon_id == "pistol" and GameData.has_relic("sd_ricochet_coin_shot"):
		_toss_bounty_coin()
	return false

func try_insert_physical_magazine(mag_world_pos: Vector3) -> bool:
	if mag_inserted or _quick_reload_timer > 0.0:
		return false
	var radius := 0.155 * (1.0 + 0.65 * float(GameData.get_perk_stacks("mag_funnel")))
	if mag_world_pos.distance_to(get_magwell_world_pos()) > radius:
		return false

	var was_tactical_reload := chambered and not bolt_locked_open
	mag_inserted = true
	ammo_in_mag = max_mag
	AudioManager.play_3d("mag_in", global_position, 0.5, 0.03, &"Weapons")
	haptic_requested.emit(false, 0.68, 0.06)
	haptic_requested.emit(true, 0.55, 0.05)

	if was_tactical_reload:
		if weapon_id == "carbine" and GameData.has_relic("cb_tactical_chamber"):
			_tactical_twin_charges = 6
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
	if chambered and ammo_in_mag > 0 and weapon_id == "carbine" and GameData.has_relic("cb_tactical_chamber"):
		_tactical_twin_charges = 6
	_quick_reload_timer = 0.42
	AudioManager.play_3d("mag_out", global_position, -1.0, 0.04, &"Weapons")
	haptic_requested.emit(false, 0.45, 0.04)
	if parts.has("ammo_label"):
		var lbl: Label3D = parts["ammo_label"]
		HoloUI.set_label_text(lbl, "LOAD")
		lbl.modulate = Color(1.0, 0.72, 0.2)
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
	# Shotgun Hellfire Pump Nova (#22 sg_hellfire_pump_nova)
	if weapon_id == "shotgun" and GameData.has_relic("sg_hellfire_pump_nova") and _hellfire_heat_stacks > 0:
		var heat := _hellfire_heat_stacks
		_hellfire_heat_stacks = 0
		_hellfire_double_shots = 2
		var p := global_position
		VFXPool.spawn_shockwave(p, 6.5, Color(1.0, 0.35, 0.12), 0.36)
		AudioManager.play_3d("explosion", p, 0.5, 0.12)
		for proj in get_tree().get_nodes_in_group("enemy_projectiles"):
			if is_instance_valid(proj) and (proj as Node3D).global_position.distance_to(p) <= 6.5:
				proj.queue_free()
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e.get("is_dead") != true and (e as Node3D).global_position.distance_to(p) <= 6.5:
				if e.has_method("apply_explosion_damage"):
					e.call("apply_explosion_damage", 45.0 + float(heat) * 22.0, p)

func _update_visual_state() -> void:
	if parts.is_empty():
		return
	(parts["mag_visual"] as Node3D).visible = mag_inserted
	(parts["mag_funnel_ring"] as Node3D).visible = (not mag_inserted) and (not is_holstered)

	var lbl: Label3D = parts["ammo_label"]
	if not mag_inserted:
		HoloUI.set_label_text(lbl, "NO MAG")
		lbl.modulate = Color(1.0, 0.35, 0.22)
	elif bolt_locked_open or not chambered:
		HoloUI.set_label_text(lbl, "RACK" if ammo_in_mag > 0 else "00")
		lbl.modulate = Color(1.0, 0.58, 0.16) if ammo_in_mag > 0 else Color(1.0, 0.25, 0.22)
	else:
		HoloUI.set_label_text(lbl, "%02d" % ammo_in_mag)
		if ammo_in_mag <= int(ceil(max_mag * 0.26)):
			lbl.modulate = Color(1.0, 0.65, 0.18)
		else:
			lbl.modulate = Color(0.28, 0.94, 1.0)

func _update_laser_sight(delta: float = 0.016) -> void:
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

	_laser_query.from = start_pos
	_laser_query.to = end_pos
	var hit := get_world_3d().direct_space_state.intersect_ray(_laser_query)

	var dist := max_len
	if not hit.is_empty():
		end_pos = hit["position"]
		dist = start_pos.distance_to(end_pos)
		dot.visible = true
		dot.global_position = end_pos + (hit["normal"] as Vector3) * 0.012
		var col: Object = hit["collider"]
		var hit_recv: Object = col.get_meta("hit_receiver") if (col and col.has_meta("hit_receiver")) else col
		if hit_recv and is_instance_valid(hit_recv) and hit_recv.is_in_group("enemies"):
			if _laser_lock_target == hit_recv:
				_laser_lock_time += delta
			else:
				_laser_lock_target = hit_recv
				_laser_lock_time = delta
		else:
			_laser_lock_time = maxf(0.0, _laser_lock_time - delta * 2.0)
	else:
		dot.visible = false
		_laser_lock_time = maxf(0.0, _laser_lock_time - delta * 2.0)

	beam.visible = dist > 0.05
	if beam.visible:
		var mid := (start_pos + end_pos) * 0.5
		var up_ref := Vector3.UP if absf(forward.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		beam.look_at_from_position(mid, end_pos, up_ref)
		beam.scale = Vector3(1.0, 1.0, dist)
