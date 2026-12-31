class_name EnemyProjectile
extends Node3D
## High-visibility physical plasma bolt allowing true VR head/body dodging, cover blocking,
## localized Chrono-Graze bullet-time detection (#49), and Shotgun Sonic Deflection (#12).

static var _unit_box_mesh: BoxMesh
static var _unit_core_mesh: SphereMesh

var velocity: Vector3 = Vector3.ZERO
var damage: float = 14.0
var life: float = 4.2
var bolt_color: Color = Color(1.0, 0.28, 0.20)
var is_reflected: bool = false
var pooled: bool = false
var active: bool = false
var _graze_checked: bool = false
var _visual_holder: Node3D
var _mesh_inst: MeshInstance3D
var _ray_query := PhysicsRayQueryParameters3D.new()

func setup(start_pos: Vector3, dir: Vector3, speed: float, dmg: float, col: Color = Color(1.0, 0.26, 0.18), scale_mult: float = 1.0) -> void:
	bolt_color = col
	damage = dmg
	velocity = dir.normalized() * speed

	if _unit_box_mesh == null:
		_unit_box_mesh = BoxMesh.new()
		_unit_box_mesh.size = Vector3(0.045, 0.045, 0.34)
	if _unit_core_mesh == null:
		_unit_core_mesh = MaterialFactory.make_low_sphere(0.038, 8, 4)

	if _visual_holder == null:
		_visual_holder = Node3D.new()
		add_child(_visual_holder)
		_mesh_inst = MeshInstance3D.new()
		_mesh_inst.mesh = _unit_box_mesh
		_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_holder.add_child(_mesh_inst)
		var core := MeshInstance3D.new()
		core.mesh = _unit_core_mesh
		core.position = Vector3(0, 0, -0.14)
		core.material_override = MaterialFactory.mat_unshaded(Color(1.0, 0.92, 0.85))
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_holder.add_child(core)
	_visual_holder.scale = Vector3(scale_mult, scale_mult, scale_mult)
	_mesh_inst.material_override = MaterialFactory.mat_neon(col, 2.8)
	life = 4.2
	is_reflected = false
	_graze_checked = false
	active = true
	visible = true
	set_physics_process(true)

	_ray_query.collision_mask = (1 << 0) | (1 << 7)
	_ray_query.collide_with_areas = true
	_ray_query.collide_with_bodies = true

	add_to_group("enemy_projectiles")
	var safe_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var up_ref := Vector3.UP if absf(safe_dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	look_at_from_position(start_pos, start_pos + safe_dir, up_ref)

func deactivate() -> void:
	active = false
	if is_in_group("enemy_projectiles"):
		remove_from_group("enemy_projectiles")
	if pooled:
		visible = false
		set_physics_process(false)
	else:
		queue_free()

func reflect_to_sender(aim_forward: Vector3) -> void:
	if is_reflected:
		return
	is_reflected = true
	remove_from_group("enemy_projectiles")
	var spd := maxf(24.0, velocity.length() * 1.55)
	var refl_dir := (-velocity.normalized() * 0.65 + aim_forward.normalized() * 0.35).normalized()
	velocity = refl_dir * spd
	damage *= 3.5
	life = 2.5
	bolt_color = Color(0.25, 0.96, 1.0)
	_ray_query.collision_mask = (1 << 0) | (1 << 2) # World + EnemyHitbox!
	var up_ref := Vector3.UP if absf(refl_dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	look_at(global_position + refl_dir, up_ref)
	AudioManager.play_3d("shield_hit", global_position, 1.5, 0.15)

func _physics_process(delta: float) -> void:
	var dt := delta if is_reflected else (delta * GameData.enemy_time_scale)
	life -= dt
	if life <= 0.0:
		deactivate()
		return

	var prev_pos := global_position
	var next_pos := prev_pos + velocity * dt
	_ray_query.from = prev_pos
	_ray_query.to = next_pos

	var hit := get_world_3d().direct_space_state.intersect_ray(_ray_query)
	if not hit.is_empty():
		var col: Object = hit["collider"]
		var hpos: Vector3 = hit["position"]
		if is_reflected:
			if col and col.has_meta("hit_receiver"):
				var recv: Node = col.get_meta("hit_receiver")
				if is_instance_valid(recv) and recv.has_method("apply_direct_perk_damage"):
					recv.call("apply_direct_perk_damage", damage, Color(0.28, 0.96, 1.0))
			VFXPool.spawn_impact_sparks(hpos, hit["normal"], bolt_color, 5, 4.8)
		else:
			if col and col.has_meta("player_rig"):
				var rig: Node = col.get_meta("player_rig")
				if is_instance_valid(rig) and rig.has_method("receive_enemy_damage"):
					rig.call("receive_enemy_damage", damage, prev_pos)
			else:
				VFXPool.spawn_impact_sparks(hpos, hit["normal"], bolt_color, 4, 3.8)
		deactivate()
		return

	# Check Graze Chrono Bullet-Time (#49 uni_graze_chrono) when bolt passes within 0.58m of player head!
	if not is_reflected and not _graze_checked and GameData.has_relic("uni_graze_chrono"):
		var main := get_tree().current_scene
		if main and is_instance_valid(main.get("player")):
			var pl: Node = main.get("player")
			var cam: Node3D = pl.get("xr_camera")
			if is_instance_valid(cam):
				var head_p := cam.global_position
				var seg := next_pos - prev_pos
				var seg_len_sq := seg.length_squared()
				if seg_len_sq > 0.00001:
					var t := clampf((head_p - prev_pos).dot(seg) / seg_len_sq, 0.0, 1.0)
					var closest := prev_pos + seg * t
					if closest.distance_to(head_p) <= 0.58 and (next_pos - head_p).dot(velocity) > 0.0:
						_graze_checked = true
						GameData.trigger_graze_bullet_time()

	global_position = next_pos
