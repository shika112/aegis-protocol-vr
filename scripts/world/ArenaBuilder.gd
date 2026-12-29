class_name ArenaBuilder
extends RefCounted
## Builds the Aegis Command Hub Facility (Armory, Meta Tech Upgrade Station, Live-Fire Range, Breach Gate)
## and Procedural Multi-Sector Tactical Combat Arenas optimized for Pico 4 90Hz stereo rendering.

static func build_hub_facility(parent: Node3D, main_ctrl: Node) -> Dictionary:
	var root := Node3D.new()
	root.name = "AegisCommandHub"
	parent.add_child(root)

	# 1. Main Architectural Shell (22m wide x 24m deep x 5.2m tall)
	var w := 22.0
	var d := 24.0
	var h := 5.2
	_build_room_box(root, w, d, h, Color(0.86, 0.90, 0.96), Color(0.22, 0.86, 1.0))

	# Overhead Industrial Directional + Warm/Cool Accent Lights
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	sun.light_color = Color(0.92, 0.96, 1.0)
	sun.light_energy = 0.95
	sun.shadow_enabled = false # Zero shadow-atlas pass overhead on standalone mobile VR!
	root.add_child(sun)

	_add_omni(root, Vector3(0, 4.3, -4.5), Color(0.65, 0.88, 1.0), 1.6, 18.0)
	_add_omni(root, Vector3(-6.8, 3.4, -1.5), Color(0.35, 0.85, 1.0), 1.3, 12.0)
	_add_omni(root, Vector3(6.8, 3.4, -4.0), Color(1.0, 0.75, 0.40), 1.2, 14.0)

	# 2. CENTER NORTH: Breach Deployment Portal & Mission Briefing Holo-Terminal (Z = -8.8)
	var gate_pos := Vector3(0, 0, -9.2)
	_add_static_box(root, Vector3(5.2, 0.22, 3.2), gate_pos + Vector3(0, 0.11, 0), MaterialFactory.mat_hazard(Vector3(6, 2, 1)))
	_add_static_box(root, Vector3(0.48, 3.8, 0.55), gate_pos + Vector3(-2.1, 1.9, -0.4), MaterialFactory.mat_dark_armor())
	_add_static_box(root, Vector3(0.48, 3.8, 0.55), gate_pos + Vector3(2.1, 1.9, -0.4), MaterialFactory.mat_dark_armor())
	_add_static_box(root, Vector3(4.8, 0.45, 0.62), gate_pos + Vector3(0, 3.95, -0.4), MaterialFactory.mat_dark_armor())
	# Glowing portal frame bars
	WeaponMeshBuilder._add_box(root, Vector3(0.08, 3.5, 0.12), gate_pos + Vector3(-1.82, 1.9, -0.4), MaterialFactory.mat_neon(Color(0.20, 0.90, 1.0), 2.8))
	WeaponMeshBuilder._add_box(root, Vector3(0.08, 3.5, 0.12), gate_pos + Vector3(1.82, 1.9, -0.4), MaterialFactory.mat_neon(Color(0.20, 0.90, 1.0), 2.8))
	WeaponMeshBuilder._add_box(root, Vector3(3.7, 0.08, 0.12), gate_pos + Vector3(0, 3.68, -0.4), MaterialFactory.mat_neon(Color(0.20, 0.90, 1.0), 2.8))

	var deploy_panel := HoloUI.make_panel_frame(root, Vector2(2.85, 1.72), Vector3(0, 1.88, -8.6), Color(0.22, 0.88, 1.0), 0.92)
	HoloUI.make_label(deploy_panel, "AEGIS PROTOCOL : BREACH | 神盾协议：突入", Vector3(0, 0.64, 0.016), 34, Color(0.32, 0.95, 1.0))
	var briefing_lbl := HoloUI.make_label(deploy_panel, "", Vector3(0, 0.31, 0.016), 23, Color(0.92, 0.97, 1.0))

	var diff_btn := HoloUI.make_button(deploy_panel, Vector2(1.22, 0.18), Vector3(-0.66, -0.04, 0.015), "", Callable(main_ctrl, "_hub_cycle_difficulty"), Color(1.0, 0.65, 0.20), 22)
	var reload_btn := HoloUI.make_button(deploy_panel, Vector2(1.22, 0.18), Vector3(0.66, -0.04, 0.015), "", Callable(main_ctrl, "_hub_toggle_reload_mode"), Color(0.35, 0.88, 1.0), 22)
	var res_btn := HoloUI.make_button(deploy_panel, Vector2(2.54, 0.18), Vector3(0, -0.27, 0.015), "", Callable(main_ctrl, "_hub_cycle_resolution"), Color(0.25, 0.96, 0.75), 22)
	HoloUI.make_button(deploy_panel, Vector2(2.54, 0.27), Vector3(0, -0.56, 0.015), "▶ 立即开始突入行动 [START BREACH RUN]", Callable(main_ctrl, "start_breach_run"), Color(0.22, 0.98, 0.56), 30)

	# 3. WEST WING: Armory Weapon Rack & Permanent Tech Upgrade Terminal (X = -5.8)
	var armory_pos := Vector3(-5.8, 0.0, -2.2)
	_add_static_box(root, Vector3(1.1, 0.96, 4.2), armory_pos + Vector3(0, 0.48, 0), MaterialFactory.mat_dark_armor())
	WeaponMeshBuilder._add_box(root, Vector3(0.05, 0.05, 4.24), armory_pos + Vector3(0.55, 0.95, 0), MaterialFactory.mat_neon(Color(0.22, 0.86, 1.0), 2.0))

	var armory_panel := HoloUI.make_panel_frame(root, Vector2(2.65, 1.45), Vector3(-6.4, 2.0, -2.2), Color(1.0, 0.68, 0.20), 0.90)
	armory_panel.rotation_degrees.y = 75.0
	HoloUI.make_label(armory_panel, "军火整备库 | TACTICAL ARMORY", Vector3(0, 0.54, 0.015), 30, Color(1.0, 0.76, 0.24))
	var wpn_status_lbl := HoloUI.make_label(armory_panel, "", Vector3(0, 0.28, 0.015), 21, Color(0.88, 0.95, 1.0))

	var wpn_ids := ["carbine", "shotgun", "smg"]
	var wpn_btns := {}
	for i in range(wpn_ids.size()):
		var wid: String = wpn_ids[i]
		var wspec: Dictionary = GameData.WEAPONS[wid]
		var z_off := -1.25 + float(i) * 1.25
		# Physical 3D weapon display model hovering on bench!
		var display_wpn := WeaponMeshBuilder.build_weapon_hierarchy(wid)["root"] as Node3D
		display_wpn.position = armory_pos + Vector3(0.05, 1.18, z_off)
		display_wpn.rotation_degrees = Vector3(0, 15.0, 0)
		(display_wpn.find_child("*Laser*", true, false))
		root.add_child(display_wpn)

		var y_btn := 0.02 - float(i) * 0.26
		wpn_btns[wid] = HoloUI.make_button(
			armory_panel,
			Vector2(2.35, 0.20),
			Vector3(0, y_btn, 0.015),
			"装备 " + str(wspec["name"]),
			Callable(main_ctrl, "_hub_select_weapon").bind(wid),
			wspec["muzzle_color"],
			22
		)

	# Meta-Progression Tech Terminal (X = -5.2, Z = -6.2, angled toward spawn)
	var tech_panel := HoloUI.make_panel_frame(root, Vector2(2.55, 1.60), Vector3(-5.0, 1.95, -6.4), Color(0.32, 0.95, 0.72), 0.92)
	tech_panel.rotation_degrees.y = 38.0
	HoloUI.make_label(tech_panel, "神盾永久科技升级 | AEGIS TECH LAB", Vector3(0, 0.62, 0.015), 28, Color(0.35, 1.0, 0.74))
	var cores_lbl := HoloUI.make_label(tech_panel, "可用神盾核心: 100", Vector3(0, 0.40, 0.015), 24, Color(1.0, 0.80, 0.24))

	var meta_keys := ["vital_armor", "mag_capacity", "ballistic_comp", "field_regen"]
	var meta_btns := {}
	for i in range(meta_keys.size()):
		var mid: String = meta_keys[i]
		var y_pos := 0.14 - float(i) * 0.25
		meta_btns[mid] = HoloUI.make_button(
			tech_panel,
			Vector2(2.32, 0.20),
			Vector3(0, y_pos, 0.015),
			"",
			Callable(main_ctrl, "_hub_buy_upgrade").bind(mid),
			Color(0.28, 0.92, 0.68),
			20
		)

	# 4. EAST WING: Live-Fire Tactical Shooting Range (X = +4.2 .. +9.5)
	# Shooting counter waist barrier
	_add_static_box(root, Vector3(0.45, 1.02, 6.4), Vector3(3.8, 0.51, -3.0), MaterialFactory.mat_hazard(Vector3(1, 1, 6)))
	_add_static_box(root, Vector3(0.55, 0.08, 6.5), Vector3(3.8, 1.04, -3.0), MaterialFactory.mat_dark_armor())

	var range_panel := HoloUI.make_panel_frame(root, Vector2(2.25, 1.05), Vector3(5.2, 2.35, -6.8), Color(1.0, 0.58, 0.20), 0.88)
	range_panel.rotation_degrees.y = -32.0
	HoloUI.make_label(range_panel, "实弹战术靶场 | LIVE-FIRE RANGE", Vector3(0, 0.34, 0.015), 26, Color(1.0, 0.72, 0.25))
	var range_stats_lbl := HoloUI.make_label(range_panel, "直接举枪射击右侧人形钢靶测试手感与双持压枪！\n命中: 0 | 爆头: 0 | 最近伤害: 0", Vector3(0, -0.08, 0.015), 20, Color(0.92, 0.96, 1.0))

	var t1 := InteractiveProps.ShootingRangeTarget.new()
	root.add_child(t1)
	t1.setup(Vector3(7.2, 0.0, -1.2), 0.0, 0.0)
	t1.rotation_degrees.y = -90.0

	var t2 := InteractiveProps.ShootingRangeTarget.new()
	root.add_child(t2)
	t2.setup(Vector3(8.4, 0.0, -3.2), 1.65, 1.6)
	t2.rotation_degrees.y = -90.0

	var t3 := InteractiveProps.ShootingRangeTarget.new()
	root.add_child(t3)
	t3.setup(Vector3(9.6, 0.0, -5.2), 0.0, 0.0)
	t3.rotation_degrees.y = -90.0

	for tgt in [t1, t2, t3]:
		tgt.target_hit.connect(Callable(main_ctrl, "_on_hub_range_target_hit"))

	return {
		"root": root,
		"spawn_pos": Vector3(0.0, 0.05, -5.0),
		"spawn_yaw": 0.0,
		"briefing_lbl": briefing_lbl,
		"diff_btn": diff_btn,
		"reload_btn": reload_btn,
		"res_btn": res_btn,
		"wpn_status_lbl": wpn_status_lbl,
		"wpn_btns": wpn_btns,
		"cores_lbl": cores_lbl,
		"meta_btns": meta_btns,
		"range_stats_lbl": range_stats_lbl
	}

# === PROCEDURAL MULTI-SECTOR COMBAT ARENAS ===

static func build_combat_room(parent: Node3D, room_index: int) -> Dictionary:
	var root := Node3D.new()
	root.name = "CombatArena_R%d" % room_index
	parent.add_child(root)

	var is_boss := (room_index >= GameData.TOTAL_ROOMS_PER_RUN)
	var sector := 1 if room_index <= 2 else (2 if not is_boss else 3)
	GameData.current_sector = sector

	var w := 26.0 if is_boss else 20.0
	var d := 30.0 if is_boss else 26.0
	var h := 6.2 if is_boss else 5.2

	var wall_tint := Color(0.82, 0.90, 0.98)
	var neon_col := Color(0.18, 0.88, 1.0)
	var sector_title := "第 01 扇区：低温收容实验室 | CRYO CONTAINMENT"
	if sector == 2:
		wall_tint = Color(0.58, 0.56, 0.54)
		neon_col = Color(1.0, 0.58, 0.14)
		sector_title = "第 02 扇区：重工军火测试机库 | ORDNANCE HANGAR"
	elif sector == 3:
		wall_tint = Color(0.38, 0.42, 0.50)
		neon_col = Color(1.0, 0.24, 0.18)
		sector_title = "第 03 扇区：中央聚变反应堆核心 | AEGIS REACTOR CORE"

	_build_room_box(root, w, d, h, wall_tint, neon_col)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 28.0, 0.0)
	sun.light_color = Color(0.88, 0.94, 1.0) if sector == 1 else (Color(1.0, 0.90, 0.78) if sector == 2 else Color(0.95, 0.85, 0.92))
	sun.light_energy = 0.92
	sun.shadow_enabled = false
	root.add_child(sun)

	_add_omni(root, Vector3(0, h - 0.8, -4.5), neon_col, 1.5, 20.0)
	_add_omni(root, Vector3(0, h - 0.8, 5.5), Color(0.75, 0.88, 1.0), 1.2, 18.0)

	var cover_points: Array[Vector3] = []
	var enemy_spawns: Array[Dictionary] = []

	# Player Entry Safe Cover Barricades near Z = +9.2
	_build_waist_cover(root, Vector3(-2.6, 0, 7.6), Vector3(2.2, 1.06, 0.55), neon_col)
	_build_waist_cover(root, Vector3(2.6, 0, 7.6), Vector3(2.2, 1.06, 0.55), neon_col)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_unix_time_from_system()) + room_index * 7919

	if is_boss:
		# Reactor Core Pillars & Ring Cover Layout for TITAN-09 Boss Fight
		for side_x in [-6.5, 6.5]:
			for z_p in [-4.5, 2.5]:
				_build_pillar_cover(root, Vector3(side_x, 0, z_p), h, neon_col)
				var cryo := InteractiveProps.DestructibleCanister.new()
				root.add_child(cryo)
				cryo.setup("cryo" if z_p > 0 else "fuel", Vector3(side_x * 0.72, 0, z_p + 1.2))

		_build_waist_cover(root, Vector3(-3.6, 0, 2.8), Vector3(2.5, 1.12, 0.6), neon_col)
		_build_waist_cover(root, Vector3(3.6, 0, 2.8), Vector3(2.5, 1.12, 0.6), neon_col)
		_build_waist_cover(root, Vector3(0.0, 0, -1.0), Vector3(3.0, 1.10, 0.65), neon_col)

		# Decorative Glowing Fusion Core Tubes along far back wall
		for cx in [-4.5, 4.5]:
			var tube := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.65
			cm.bottom_radius = 0.65
			cm.height = h
			tube.mesh = cm
			tube.position = Vector3(cx, h * 0.5, -d * 0.5 + 1.4)
			tube.material_override = MaterialFactory.mat_glass(Color(0.18, 0.85, 1.0, 0.35))
			root.add_child(tube)
			var core_rod := MeshInstance3D.new()
			var rcm := CylinderMesh.new()
			rcm.top_radius = 0.24
			rcm.bottom_radius = 0.24
			rcm.height = h
			core_rod.mesh = rcm
			core_rod.position = Vector3(cx, h * 0.5, -d * 0.5 + 1.4)
			core_rod.material_override = MaterialFactory.mat_neon(Color(0.22, 0.92, 1.0), 3.0)
			root.add_child(core_rod)

		enemy_spawns.append({"type": "boss", "pos": Vector3(0, 0, -8.5)})
	else:
		# Procedural Tactical Cover Matrix (3 rows of varied waist barriers, pillars & canisters)
		var layout_variant := rng.randi_range(0, 2)
		var row_zs := [3.2, -1.6, -6.2]
		for r_i in range(row_zs.size()):
			var rz: float = row_zs[r_i]
			var xs := [-4.8, 0.0, 4.8] if (r_i + layout_variant) % 2 == 0 else [-3.2, 3.2]
			for x_val in xs:
				var jx := float(x_val) + rng.randf_range(-0.55, 0.55)
				if rng.randf() < 0.28:
					_build_pillar_cover(root, Vector3(jx, 0, rz), h, neon_col)
				else:
					_build_waist_cover(root, Vector3(jx, 0, rz), Vector3(2.3, 1.08, 0.55), neon_col)
					# Register AI cover anchor behind obstacle relative to player entry (+Z)
					cover_points.append(Vector3(jx, 0.0, rz - 1.05))

		# Sector 1 Cryo Containment Tubes or Sector 2 Sniper Catwalk Platform!
		if sector == 1:
			for sx in [-7.6, 7.6]:
				for sz in [-4.5, 2.5]:
					var glass := MeshInstance3D.new()
					var gcm := CylinderMesh.new()
					gcm.top_radius = 0.58
					gcm.bottom_radius = 0.58
					gcm.height = 3.4
					glass.mesh = gcm
					glass.position = Vector3(sx, 1.7, sz)
					glass.material_override = MaterialFactory.mat_glass(Color(0.20, 0.88, 1.0, 0.30))
					root.add_child(glass)
					_add_static_box(root, Vector3(1.3, 0.25, 1.3), Vector3(sx, 0.125, sz), MaterialFactory.mat_dark_armor())
		else:
			# Elevated Sniper Catwalk at North End (Z = -9.6, Y = 1.85m)
			_add_static_box(root, Vector3(12.0, 1.85, 2.6), Vector3(0, 0.925, -9.8), MaterialFactory.mat_dark_armor())
			_add_static_box(root, Vector3(12.0, 0.55, 0.18), Vector3(0, 2.12, -8.55), MaterialFactory.mat_hazard(Vector3(8, 1, 1)))

		# Spawn Explosive Fuel & Cryo Canisters in tactical choke points
		for c_i in range(3):
			var can := InteractiveProps.DestructibleCanister.new()
			root.add_child(can)
			var c_kind := "cryo" if (sector == 1 and c_i % 2 == 0) else "fuel"
			var cx := rng.randf_range(-5.6, 5.6)
			var cz := rng.randf_range(-6.8, 2.2)
			can.setup(c_kind, Vector3(cx, 0.0, cz))

		# Compose Enemy Squad Roster scaled by room_index (Rooms 1..5)
		var count := 3 + room_index
		for e_i in range(count):
			var ex := rng.randf_range(-6.5, 6.5)
			var ez := rng.randf_range(-8.2, -1.8)
			var etype := "trooper"
			if room_index >= 2 and e_i == 1:
				etype = "enforcer"
			elif room_index >= 2 and e_i == 2:
				etype = "drone"
			elif sector == 2 and e_i == 0:
				etype = "sniper"
				ex = rng.randf_range(-4.2, 4.2)
				ez = -9.6 # Placed atop Sniper Catwalk!
			elif room_index >= 4 and e_i == 3:
				etype = "enforcer"

			var sy := 1.86 if (sector == 2 and etype == "sniper") else 0.0
			enemy_spawns.append({"type": etype, "pos": Vector3(ex, sy, ez)})

	# North Exit Breach Gate (Locked Red during combat -> Unlocked Green upon room clear)
	var exit_z := -d * 0.5 + 0.65
	var gate_frame := Node3D.new()
	gate_frame.position = Vector3(0, 0, exit_z)
	root.add_child(gate_frame)
	_add_static_box(gate_frame, Vector3(0.42, 3.4, 0.45), Vector3(-1.75, 1.7, 0), MaterialFactory.mat_dark_armor())
	_add_static_box(gate_frame, Vector3(0.42, 3.4, 0.45), Vector3(1.75, 1.7, 0), MaterialFactory.mat_dark_armor())
	_add_static_box(gate_frame, Vector3(3.92, 0.42, 0.48), Vector3(0, 3.55, 0), MaterialFactory.mat_dark_armor())

	var gate_barrier := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = Vector3(3.1, 3.3, 0.06)
	gate_barrier.mesh = gbm
	gate_barrier.position = Vector3(0, 1.68, 0)
	gate_barrier.material_override = MaterialFactory.mat_energy_shield(Color(1.0, 0.22, 0.18, 0.55))
	gate_frame.add_child(gate_barrier)

	var gate_label := HoloUI.make_label(gate_frame, "肃清区域敌军解锁气闸门\nCLEAR HOSTILES TO UNLOCK", Vector3(0, 2.35, 0.12), 26, Color(1.0, 0.42, 0.32))

	return {
		"root": root,
		"sector_title": sector_title,
		"is_boss": is_boss,
		"spawn_pos": Vector3(0.0, 0.05, d * 0.5 - 2.4),
		"spawn_yaw": 0.0,
		"cover_points": cover_points,
		"enemy_spawns": enemy_spawns,
		"gate_frame": gate_frame,
		"gate_barrier": gate_barrier,
		"gate_label": gate_label,
		"reward_anchor": Vector3(0.0, 0.0, exit_z + 4.2)
	}

static func build_perk_reward_pedestal(parent: Node3D, pos: Vector3, choices: Array[String], on_pick: Callable) -> Node3D:
	var root := Node3D.new()
	root.name = "PerkRewardTerminal"
	root.position = pos
	parent.add_child(root)

	HoloUI.make_label(root, "战术改装芯片补给 (三选一) | SELECT TACTICAL CHIP", Vector3(0, 2.28, 0), 26, Color(0.32, 0.96, 1.0), 0.0, HORIZONTAL_ALIGNMENT_CENTER, 0.0020)

	var spacing := 1.06
	var start_x := -spacing * float(choices.size() - 1) * 0.5
	for i in range(choices.size()):
		var pid: String = choices[i]
		var pinfo: Dictionary = GameData.PERKS[pid]
		var col: Color = pinfo["color"]
		var cur_stacks := GameData.get_perk_stacks(pid)
		var max_stacks := int(pinfo["max_stacks"])

		var card := HoloUI.make_panel_frame(root, Vector2(0.95, 1.22), Vector3(start_x + i * spacing, 1.48, 0), col, 0.93)
		card.rotation_degrees.y = (1 - i) * 10.0 # Gentle ergonomic curve toward VR player!

		HoloUI.make_label(card, "[%s] Lv.%d/%d" % [str(pinfo["rarity"]), cur_stacks + 1, max_stacks], Vector3(0, 0.45, 0.016), 22, col, 0.85, HORIZONTAL_ALIGNMENT_CENTER, 0.0015)
		HoloUI.make_label(card, str(pinfo["name"]), Vector3(0, 0.27, 0.016), 30, Color.WHITE, 0.86, HORIZONTAL_ALIGNMENT_CENTER, 0.0016)
		HoloUI.make_label(card, str(pinfo["desc"]), Vector3(0, -0.05, 0.016), 21, Color(0.88, 0.94, 1.0), 0.82, HORIZONTAL_ALIGNMENT_CENTER, 0.00145)
		HoloUI.make_button(card, Vector2(0.78, 0.18), Vector3(0, -0.43, 0.015), "装载芯片 [INSTALL]", on_pick.bind(pid), col, 24, 0.0015)

	return root

# === GEOMETRY HELPERS ===

static func _build_room_box(parent: Node3D, w: float, d: float, h: float, wall_tint: Color, neon_col: Color) -> void:
	# Floor
	_add_static_box(parent, Vector3(w, 0.4, d), Vector3(0, -0.2, 0), MaterialFactory.mat_lab_floor(Color(0.92, 0.96, 1.0), Vector3(w * 0.5, d * 0.5, 1)))
	# Ceiling
	_add_static_box(parent, Vector3(w, 0.4, d), Vector3(0, h + 0.2, 0), MaterialFactory.mat_dark_armor(Color(0.11, 0.14, 0.18)))
	# 4 Perimeter Walls
	var wall_mat_ns := MaterialFactory.mat_lab_wall(wall_tint, Vector3(w * 0.25, h * 0.4, 1))
	var wall_mat_ew := MaterialFactory.mat_lab_wall(wall_tint, Vector3(d * 0.25, h * 0.4, 1))
	_add_static_box(parent, Vector3(w, h, 0.4), Vector3(0, h * 0.5, -d * 0.5 - 0.2), wall_mat_ns)
	_add_static_box(parent, Vector3(w, h, 0.4), Vector3(0, h * 0.5, d * 0.5 + 0.2), wall_mat_ns)
	_add_static_box(parent, Vector3(0.4, h, d), Vector3(-w * 0.5 - 0.2, h * 0.5, 0), wall_mat_ew)
	_add_static_box(parent, Vector3(0.4, h, d), Vector3(w * 0.5 + 0.2, h * 0.5, 0), wall_mat_ew)

	# Ceiling industrial ribs & glowing neon light strips
	var neon_mat := MaterialFactory.mat_neon(neon_col, 2.2)
	var beam_mat := MaterialFactory.mat_dark_armor(Color(0.15, 0.18, 0.23))
	var num_ribs := int(d / 5.5)
	for i in range(num_ribs):
		var rz := -d * 0.5 + 3.0 + float(i) * 5.5
		WeaponMeshBuilder._add_box(parent, Vector3(w, 0.28, 0.36), Vector3(0, h - 0.14, rz), beam_mat)
		WeaponMeshBuilder._add_box(parent, Vector3(w * 0.62, 0.06, 0.16), Vector3(0, h - 0.30, rz), neon_mat)

	# Perimeter baseboard hazard trim
	var haz := MaterialFactory.mat_hazard(Vector3(12, 1, 1))
	WeaponMeshBuilder._add_box(parent, Vector3(w, 0.16, 0.06), Vector3(0, 0.08, -d * 0.5 + 0.03), haz)
	WeaponMeshBuilder._add_box(parent, Vector3(w, 0.16, 0.06), Vector3(0, 0.08, d * 0.5 - 0.03), haz)

static func _build_waist_cover(parent: Node3D, pos: Vector3, sz: Vector3, accent: Color) -> void:
	_add_static_box(parent, sz, pos + Vector3(0, sz.y * 0.5, 0), MaterialFactory.mat_dark_armor(Color(0.20, 0.24, 0.30)))
	WeaponMeshBuilder._add_box(parent, Vector3(sz.x + 0.04, 0.10, sz.z + 0.04), pos + Vector3(0, sz.y - 0.05, 0), MaterialFactory.mat_hazard(Vector3(3, 1, 1)))
	WeaponMeshBuilder._add_box(parent, Vector3(sz.x * 0.75, 0.04, sz.z + 0.05), pos + Vector3(0, sz.y * 0.55, 0), MaterialFactory.mat_neon(accent, 1.6))

static func _build_pillar_cover(parent: Node3D, pos: Vector3, h: float, accent: Color) -> void:
	_add_static_box(parent, Vector3(1.25, h, 1.25), pos + Vector3(0, h * 0.5, 0), MaterialFactory.mat_dark_armor(Color(0.18, 0.21, 0.26)))
	WeaponMeshBuilder._add_box(parent, Vector3(1.30, 0.08, 1.30), pos + Vector3(0, 1.45, 0), MaterialFactory.mat_neon(accent, 2.0))

static func _add_static_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = (1 << 0) # Layer 1: World
	sb.collision_mask = 0
	sb.position = pos
	parent.add_child(sb)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	return sb

static func _add_omni(parent: Node3D, pos: Vector3, col: Color, energy: float, rng_dist: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng_dist
	l.shadow_enabled = false
	parent.add_child(l)
	return l
