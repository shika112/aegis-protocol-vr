class_name TacticalGrenade
extends Node3D
## M67-X Plasma Frag Grenade with pin-pull armed countdown, VR throw assist, bounce physics, and cluster sub-munitions.

var is_held: bool = false
var is_armed: bool = false
var is_sub_munition: bool = false
var fuse_timer: float = 2.35
var velocity: Vector3 = Vector3.ZERO
var angular_vel: Vector3 = Vector3.ZERO
var _beep_accum: float = 0.0
var _visual_parts: Dictionary = {}

func _ready() -> void:
	_visual_parts = WeaponMeshBuilder.build_grenade_mesh()
	add_child(_visual_parts["root"])
	if is_sub_munition:
		scale = Vector3(0.62, 0.62, 0.62)

func arm_pin() -> void:
	if is_armed:
		return
	is_armed = true
	AudioManager.play_3d("grenade_pin", global_position, 0.0, 0.04)
	var band: MeshInstance3D = _visual_parts["band"]
	band.material_override = MaterialFactory.mat_neon(Color(1.0, 0.25, 0.16), 3.0)

func release_throw(throw_vel: Vector3) -> void:
	is_held = false
	if not is_armed:
		arm_pin()
	# VR ergonomic throw boost: amplify lateral throw momentum slightly so throwing behind cover feels natural
	velocity = throw_vel * 1.32 + Vector3(0, 1.15, 0)
	angular_vel = Vector3(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0), randf_range(-10.0, 10.0))

func _physics_process(delta: float) -> void:
	if is_armed:
		fuse_timer -= delta
		_beep_accum += delta
		var beep_interval := clampf(fuse_timer * 0.22, 0.08, 0.42)
		if not is_sub_munition and _beep_accum >= beep_interval:
			_beep_accum = 0.0
			AudioManager.play_3d("grenade_beep", global_position, -3.0, 0.02)
		if fuse_timer <= 0.0:
			_detonate()
			return

	if not is_held:
		velocity.y -= 11.5 * delta
		var next_pos := global_position + velocity * delta
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(global_position, next_pos)
		q.collision_mask = (1 << 0) # World geometry bounce
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var n: Vector3 = hit["normal"]
			global_position = (hit["position"] as Vector3) + n * 0.04
			velocity = velocity.bounce(n) * 0.46
			angular_vel *= 0.6
		else:
			global_position = next_pos
		rotation += angular_vel * delta

func _detonate() -> void:
	var pos := global_position
	var blast_radius := 3.1 if is_sub_munition else 5.4
	var max_dmg := 95.0 if is_sub_munition else 210.0

	AudioManager.play_3d("explosion", pos, 2.5 if not is_sub_munition else -1.5, 0.08)
	VFXPool.spawn_shockwave(pos, blast_radius, Color(1.0, 0.48, 0.14), 0.36)
	VFXPool.spawn_impact_sparks(pos, Vector3.UP, Color(1.0, 0.65, 0.2), 14 if not is_sub_munition else 7, 8.5)

	# Damage all enemies & destructibles in blast radius (bypasses frontal riot shields!)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.get("is_dead") == true:
			continue
		var e3 := enemy as Node3D
		var d := pos.distance_to(e3.global_position + Vector3(0, 0.9, 0))
		if d <= blast_radius and enemy.has_method("apply_explosion_damage"):
			var falloff := clampf(1.0 - (d / blast_radius) * 0.65, 0.35, 1.0)
			enemy.call("apply_explosion_damage", max_dmg * falloff, pos)

	for prop in get_tree().get_nodes_in_group("destructibles"):
		if is_instance_valid(prop) and prop.has_method("trigger_detonation"):
			var p3 := prop as Node3D
			if pos.distance_to(p3.global_position) <= blast_radius * 0.9:
				prop.call_deferred("trigger_detonation")

	# Cluster Frag Perk: spawn 4 secondary plasma sub-munitions!
	if not is_sub_munition:
		var cluster_lv := GameData.get_perk_stacks("cluster_frag")
		if cluster_lv > 0 and is_inside_tree():
			var count := 4
			for i in range(count):
				var angle := (TAU / float(count)) * float(i) + randf_range(-0.2, 0.2)
				var sub := TacticalGrenade.new()
				sub.is_sub_munition = true
				sub.is_held = false
				sub.is_armed = true
				sub.fuse_timer = randf_range(0.42, 0.62)
				get_parent().add_child(sub)
				sub.global_position = pos + Vector3(0, 0.25, 0)
				sub.velocity = Vector3(cos(angle) * 4.2, 4.6, sin(angle) * 4.2)

	queue_free()
