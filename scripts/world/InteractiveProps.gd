class_name InteractiveProps
extends RefCounted
## Destructible Explosive/Cryo Canisters & Live-Fire Shooting Range Steel Targets.

class DestructibleCanister extends StaticBody3D:
	var kind: String = "fuel" # "fuel" | "cryo"
	var hp: float = 45.0
	var exploded: bool = false

	func setup(canister_kind: String, pos: Vector3) -> void:
		kind = canister_kind
		position = pos
		collision_layer = (1 << 0) | (1 << 2) # Blocks world movement & receives weapon raycasts!
		collision_mask = 0
		add_to_group("destructibles")

		var col := CollisionShape3D.new()
		var cyl_s := CylinderShape3D.new()
		cyl_s.radius = 0.28
		cyl_s.height = 1.05
		col.shape = cyl_s
		col.position = Vector3(0, 0.525, 0)
		add_child(col)

		var is_cryo := (kind == "cryo")
		var body_col := Color(0.14, 0.34, 0.48) if is_cryo else Color(0.55, 0.14, 0.10)
		var glow_col := Color(0.20, 0.90, 1.0) if is_cryo else Color(1.0, 0.48, 0.12)

		var mesh_i := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.26
		cm.bottom_radius = 0.27
		cm.height = 1.02
		cm.radial_segments = 14
		mesh_i.mesh = cm
		mesh_i.position = Vector3(0, 0.51, 0)
		mesh_i.material_override = MaterialFactory.mat_dark_armor(body_col)
		add_child(mesh_i)

		var band := MeshInstance3D.new()
		var bcm := CylinderMesh.new()
		bcm.top_radius = 0.275
		bcm.bottom_radius = 0.275
		bcm.height = 0.16
		bcm.radial_segments = 14
		band.mesh = bcm
		band.position = Vector3(0, 0.58, 0)
		band.material_override = MaterialFactory.mat_neon(glow_col, 2.4)
		add_child(band)

		var cap := MeshInstance3D.new()
		var ccm := CylinderMesh.new()
		ccm.top_radius = 0.16
		ccm.bottom_radius = 0.24
		ccm.height = 0.12
		ccm.radial_segments = 12
		cap.mesh = ccm
		cap.position = Vector3(0, 1.06, 0)
		cap.material_override = MaterialFactory.mat_hazard(Vector3(2, 1, 1))
		add_child(cap)

	func on_ballistic_hit(base_dmg: float, _hs_mult: float, _sh_mult: float, hit_pos: Vector3, hit_normal: Vector3, _dir: Vector3) -> Dictionary:
		if exploded:
			return {"killed": false, "crit": false}
		hp -= base_dmg
		VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(0.25, 0.9, 1.0) if kind == "cryo" else Color(1.0, 0.6, 0.15), 5, 5.0)
		AudioManager.play_3d("hit_armor", hit_pos, -1.0, 0.08)
		if hp <= 0.0:
			trigger_detonation()
			return {"killed": true, "crit": false}
		return {"killed": false, "crit": false}

	func trigger_detonation() -> void:
		if exploded:
			return
		exploded = true
		var center := global_position + Vector3(0, 0.55, 0)
		var is_cryo := (kind == "cryo")
		var radius := 5.2
		var col := Color(0.18, 0.88, 1.0) if is_cryo else Color(1.0, 0.45, 0.12)

		AudioManager.play_3d("emp_blast" if is_cryo else "explosion", center, 2.5, 0.05)
		VFXPool.spawn_shockwave(center, radius, col, 0.38)
		VFXPool.spawn_impact_sparks(center, Vector3.UP, col, 16, 9.0)

		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(enemy) or enemy.get("is_dead") == true:
				continue
			var epos := (enemy as Node3D).global_position + Vector3(0, 0.9, 0)
			var d := center.distance_to(epos)
			if d <= radius:
				var falloff := clampf(1.0 - (d / radius) * 0.55, 0.4, 1.0)
				if is_cryo and enemy.has_method("apply_emp_stun"):
					enemy.call("apply_emp_stun", 3.0, 105.0 * falloff)
				elif enemy.has_method("apply_explosion_damage"):
					enemy.call("apply_explosion_damage", 195.0 * falloff, center)

		# Chain-detonate nearby canisters!
		for prop in get_tree().get_nodes_in_group("destructibles"):
			if prop != self and is_instance_valid(prop) and not prop.get("exploded"):
				if center.distance_to((prop as Node3D).global_position) <= 4.2:
					prop.call_deferred("trigger_detonation")

		queue_free()


class ShootingRangeTarget extends Node3D:
	signal target_hit(damage: float, is_headshot: bool)

	var move_speed: float = 0.0
	var move_range: float = 2.2
	var _base_x: float = 0.0
	var _phase: float = 0.0
	var _knockdown_timer: float = 0.0
	var pivot: Node3D

	func setup(pos: Vector3, lateral_speed: float = 0.0, lateral_range: float = 2.0) -> void:
		position = pos
		_base_x = pos.x
		move_speed = lateral_speed
		move_range = lateral_range
		_phase = randf() * TAU

		# Rail pedestal
		WeaponMeshBuilder._add_box(self, Vector3(0.46, 0.12, 0.36), Vector3(0, 0.06, 0), MaterialFactory.mat_dark_armor())

		pivot = Node3D.new()
		pivot.position = Vector3(0, 0.12, 0)
		add_child(pivot)

		var steel := MaterialFactory.mat_lab_wall(Color(0.24, 0.29, 0.36), Vector3(1, 1, 1))
		var bullseye_red := MaterialFactory.mat_neon(Color(1.0, 0.26, 0.20), 2.2)
		var bullseye_cyan := MaterialFactory.mat_neon(Color(0.20, 0.88, 1.0), 1.8)

		# Post + Torso Plate + Head Plate
		WeaponMeshBuilder._add_box(pivot, Vector3(0.08, 0.65, 0.06), Vector3(0, 0.32, 0), MaterialFactory.mat_gun_steel())
		WeaponMeshBuilder._add_box(pivot, Vector3(0.46, 0.64, 0.05), Vector3(0, 0.94, 0), steel)
		WeaponMeshBuilder._add_box(pivot, Vector3(0.18, 0.22, 0.06), Vector3(0, 0.98, 0.005), bullseye_cyan)
		WeaponMeshBuilder._add_box(pivot, Vector3(0.24, 0.26, 0.05), Vector3(0, 1.42, 0), steel)
		WeaponMeshBuilder._add_box(pivot, Vector3(0.12, 0.12, 0.06), Vector3(0, 1.42, 0.005), bullseye_red)

		_add_zone("body", Vector3(0.48, 0.66, 0.10), Vector3(0, 0.94, 0))
		_add_zone("head", Vector3(0.26, 0.28, 0.10), Vector3(0, 1.42, 0))

	func _add_zone(zone: String, sz: Vector3, pos: Vector3) -> void:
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
		pivot.add_child(a)

	func _process(delta: float) -> void:
		if move_speed > 0.01 and _knockdown_timer <= 0.0:
			_phase += delta * move_speed
			position.x = _base_x + sin(_phase) * move_range

		if _knockdown_timer > 0.0:
			_knockdown_timer -= delta
			pivot.rotation.x = lerpf(pivot.rotation.x, -PI * 0.46, delta * 18.0)
		else:
			pivot.rotation.x = lerpf(pivot.rotation.x, 0.0, delta * 12.0)

	func on_hitbox_shot(zone: String, base_dmg: float, hs_mult: float, _sh_mult: float, hit_pos: Vector3, hit_normal: Vector3, _dir: Vector3) -> Dictionary:
		if _knockdown_timer > 0.0:
			return {"killed": false, "crit": false}
		var is_head := (zone == "head")
		var dmg := base_dmg * (hs_mult if is_head else 1.0)

		GameData.range_hits += 1
		if is_head:
			GameData.range_headshots += 1
		GameData.range_last_damage = dmg
		GameData.range_total_damage += dmg

		if is_head:
			AudioManager.play_3d("hit_headshot", hit_pos, 1.0, 0.03)
			VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(1.0, 0.8, 0.2), 8, 6.0)
			VFXPool.spawn_damage_number(hit_pos, "靶心 %d!" % int(round(dmg)), Color(1.0, 0.78, 0.18), true)
			_knockdown_timer = 1.15
		else:
			AudioManager.play_3d("hit_armor", hit_pos, 0.0, 0.05)
			VFXPool.spawn_impact_sparks(hit_pos, hit_normal, Color(0.25, 0.9, 1.0), 5, 4.5)
			VFXPool.spawn_damage_number(hit_pos, "%d" % int(round(dmg)), Color(0.92, 0.98, 1.0), false)

		target_hit.emit(dmg, is_head)
		return {"killed": is_head, "crit": is_head}
