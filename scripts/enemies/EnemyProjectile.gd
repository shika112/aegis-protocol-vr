class_name EnemyProjectile
extends Node3D
## High-visibility physical plasma bolt allowing true VR head/body dodging and cover blocking.

var velocity: Vector3 = Vector3.ZERO
var damage: float = 14.0
var life: float = 4.2
var bolt_color: Color = Color(1.0, 0.28, 0.20)

func setup(start_pos: Vector3, dir: Vector3, speed: float, dmg: float, col: Color = Color(1.0, 0.26, 0.18), scale_mult: float = 1.0) -> void:
	bolt_color = col
	damage = dmg
	velocity = dir.normalized() * speed

	var mesh_inst := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.045 * scale_mult, 0.045 * scale_mult, 0.34 * scale_mult)
	mesh_inst.mesh = bm
	mesh_inst.material_override = MaterialFactory.mat_neon(col, 2.8)
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_inst)

	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.038 * scale_mult
	sm.height = 0.076 * scale_mult
	core.mesh = sm
	core.position = Vector3(0, 0, -0.14 * scale_mult)
	core.material_override = MaterialFactory.mat_unshaded(Color(1.0, 0.92, 0.85))
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)

	add_to_group("enemy_projectiles")
	var up_ref := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	look_at_from_position(start_pos, start_pos + dir, up_ref)

func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return

	var next_pos := global_position + velocity * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, next_pos)
	# Collide with World Cover (Layer 1 -> bit 0) and PlayerHead/UpperTorso (Layer 8 -> bit 7)
	q.collision_mask = (1 << 0) | (1 << 7)
	q.collide_with_areas = true
	q.collide_with_bodies = true

	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var col: Object = hit["collider"]
		var hpos: Vector3 = hit["position"]
		if col and col.has_meta("player_rig"):
			var rig: Node = col.get_meta("player_rig")
			if is_instance_valid(rig) and rig.has_method("receive_enemy_damage"):
				rig.call("receive_enemy_damage", damage, global_position)
		else:
			VFXPool.spawn_impact_sparks(hpos, hit["normal"], bolt_color, 4, 3.8)
		queue_free()
		return

	global_position = next_pos
