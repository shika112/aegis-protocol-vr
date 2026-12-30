class_name TacticalGrenade
extends Node3D
## M67-X Plasma Frag Grenade with pin-pull armed countdown, hybrid VR throw trajectory fidelity,
## mid-air shootable airburst hitbox, magnetic EMP sticky gel, cryo/singularity/napalm relic payloads, and zero-GC raycast.

const GRAVITY_Y := 11.5

var is_held: bool = false
var is_armed: bool = false
var is_sub_munition: bool = false
var is_phantom_twin: bool = false
var fuse_timer: float = 2.35
var velocity: Vector3 = Vector3.ZERO
var angular_vel: Vector3 = Vector3.ZERO
var _beep_accum: float = 0.0
var _visual_parts: Dictionary = {}
var _stuck_target: Node3D = null
var _stuck_offset: Vector3 = Vector3.ZERO
var _detonated: bool = false
var _shoot_area: Area3D
var _ray_query := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	_visual_parts = WeaponMeshBuilder.build_grenade_mesh()
	add_child(_visual_parts["root"])
	_ray_query.collision_mask = (1 << 0)
	_ray_query.collide_with_bodies = true
	_ray_query.collide_with_areas = false

	if is_sub_munition:
		scale = Vector3(0.62, 0.62, 0.62)
	else:
		# Shootable mid-air hitbox on Layer 3 (EnemyHitbox) for Deadeye Airburst (#37 sd_deadeye_shoot_nade)!
		_shoot_area = Area3D.new()
		_shoot_area.collision_layer = (1 << 2)
		_shoot_area.collision_mask = 0
		_shoot_area.monitoring = false
		_shoot_area.monitorable = false
		_shoot_area.set_meta("is_shootable_grenade", true)
		_shoot_area.set_meta("grenade_node", self)
		var cs := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.24
		cs.shape = sph
		_shoot_area.add_child(cs)
		add_child(_shoot_area)

func arm_pin() -> void:
	if is_armed:
		return
	is_armed = true
	AudioManager.play_3d("grenade_pin", global_position, 0.0, 0.04)
	var band: MeshInstance3D = _visual_parts["band"]
	var col := Color(0.25, 0.92, 1.0) if GameData.has_relic("sd_cryo_stasis_nade") else (Color(0.75, 0.22, 1.0) if GameData.has_relic("sd_singularity_nade") else Color(1.0, 0.25, 0.16))
	band.material_override = MaterialFactory.mat_neon(col, 3.0)

## Exact launch velocity API matching VRPlayerRig's live parabolic trajectory preview 1:1
func release_throw_direct(exact_launch_vel: Vector3) -> void:
	is_held = false
	if not is_armed:
		arm_pin()
	velocity = exact_launch_vel
	angular_vel = Vector3(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0), randf_range(-10.0, 10.0))
	if _shoot_area:
		_shoot_area.monitorable = true

## Backward-compatible raw controller velocity throw helper
func release_throw(throw_vel: Vector3) -> void:
	release_throw_direct(throw_vel * 1.32 + Vector3(0, 1.15, 0))

func on_midair_shot() -> void:
	if _detonated or is_held:
		return
	var deadeye := GameData.has_relic("sd_deadeye_shoot_nade")
	if deadeye:
		GameData.grenades = mini(GameData.max_grenades, GameData.grenades + 1)
		GameData.stats_changed.emit()
		GameData.combat_message.emit("💥 凌空热核瞬爆 AIRBURST! (+1 手雷返还)", Color(1.0, 0.78, 0.20))
	_detonate(deadeye)

func _physics_process(delta: float) -> void:
	if _detonated:
		return
	if is_armed:
		fuse_timer -= delta
		_beep_accum += delta
		var beep_interval := clampf(fuse_timer * 0.22, 0.08, 0.42)
		if not is_sub_munition and _beep_accum >= beep_interval:
			_beep_accum = 0.0
			AudioManager.play_3d("grenade_beep", global_position, -3.0, 0.02)
		if fuse_timer <= 0.0:
			_detonate(false)
			return

	if is_held:
		return

	if is_instance_valid(_stuck_target) and _stuck_target.get("is_dead") != true:
		global_position = _stuck_target.global_position + _stuck_offset
		return

	# Sticky EMP Gel (#35 sd_sticky_emp_gel): magnetically snap onto nearby enemy within 1.4m!
	if not is_sub_munition and GameData.has_relic("sd_sticky_emp_gel"):
		for e in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e.get("is_dead") != true:
				var e3 := e as Node3D
				var center := e3.global_position + Vector3(0, 1.1, 0)
				if global_position.distance_to(center) <= 1.4:
					_stuck_target = e3
					_stuck_offset = (global_position - e3.global_position).limit_length(0.55)
					if _stuck_offset.y < 0.6:
						_stuck_offset.y = 1.05
					fuse_timer = minf(fuse_timer, 0.55)
					AudioManager.play_3d("mag_in", global_position, 1.5, 0.05)
					return

	velocity.y -= GRAVITY_Y * delta
	var next_pos := global_position + velocity * delta
	_ray_query.from = global_position
	_ray_query.to = next_pos
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray_query)
	if not hit.is_empty():
		var n: Vector3 = hit["normal"]
		global_position = (hit["position"] as Vector3) + n * 0.04
		velocity = velocity.bounce(n) * 0.46
		angular_vel *= 0.6
	else:
		global_position = next_pos
	rotation += angular_vel * delta

func _detonate(is_thermonuclear_airburst: bool = false) -> void:
	if _detonated:
		return
	_detonated = true
	var pos := global_position
	var blast_radius := 3.1 if is_sub_munition else (8.2 if is_thermonuclear_airburst else 5.4)
	var max_dmg := 95.0 if is_sub_munition else (380.0 if is_thermonuclear_airburst else 210.0)
	var wave_col := Color(1.0, 0.85, 0.22) if is_thermonuclear_airburst else Color(1.0, 0.48, 0.14)
	if not is_sub_munition and GameData.has_relic("sd_cryo_stasis_nade"):
		wave_col = Color(0.22, 0.90, 1.0)
	elif not is_sub_munition and GameData.has_relic("sd_singularity_nade"):
		wave_col = Color(0.68, 0.22, 1.0)

	AudioManager.play_3d("explosion", pos, 3.2 if is_thermonuclear_airburst else (2.5 if not is_sub_munition else -1.5), 0.08)
	VFXPool.spawn_shockwave(pos, blast_radius, wave_col, 0.42 if is_thermonuclear_airburst else 0.36)
	VFXPool.spawn_impact_sparks(pos, Vector3.UP, wave_col, 16 if not is_sub_munition else 7, 9.0)

	var strip_shields := (not is_sub_munition) and GameData.has_relic("sd_sticky_emp_gel")

	# Damage all enemies & destructibles in blast radius (bypasses frontal riot shields!)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.get("is_dead") == true:
			continue
		var e3 := enemy as Node3D
		var d := pos.distance_to(e3.global_position + Vector3(0, 0.9, 0))
		if d <= blast_radius:
			if strip_shields and enemy.has_method("strip_all_shields"):
				enemy.call("strip_all_shields")
			if enemy.has_method("apply_explosion_damage"):
				var falloff := 1.0 if strip_shields else clampf(1.0 - (d / blast_radius) * 0.65, 0.35, 1.0)
				enemy.call("apply_explosion_damage", max_dmg * falloff, pos)

	for prop in get_tree().get_nodes_in_group("destructibles"):
		if is_instance_valid(prop) and prop.has_method("trigger_detonation"):
			var p3 := prop as Node3D
			if pos.distance_to(p3.global_position) <= blast_radius * 0.95:
				prop.call_deferred("trigger_detonation")

	# Relic Battlefield Payloads on primary grenade detonation!
	if not is_sub_munition and is_inside_tree():
		if GameData.has_relic("sd_cryo_stasis_nade"):
			VFXPool.spawn_ground_hazard("cryo_field", pos, 4.8, 2.8, 0.0)
		if GameData.has_relic("sd_singularity_nade"):
			VFXPool.spawn_ground_hazard("singularity", pos, 7.5, 1.8, 48.0)

		var cluster_napalm := GameData.has_relic("sd_cluster_napalm")
		var legacy_cluster := GameData.get_perk_stacks("cluster_frag") > 0
		if cluster_napalm:
			VFXPool.spawn_ground_hazard("fire_pool", pos, 3.8, 4.5, 34.0)
		if cluster_napalm or legacy_cluster:
			var count := 5 if cluster_napalm else 4
			for i in range(count):
				var angle := (TAU / float(count)) * float(i) + randf_range(-0.2, 0.2)
				var sub := TacticalGrenade.new()
				sub.is_sub_munition = true
				sub.is_held = false
				sub.is_armed = true
				sub.fuse_timer = randf_range(0.42, 0.62)
				get_parent().add_child(sub)
				sub.global_position = pos + Vector3(0, 0.25, 0)
				sub.velocity = Vector3(cos(angle) * 4.4, 4.8, sin(angle) * 4.4)

	queue_free()
