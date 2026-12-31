class_name ArenaBuilder
extends RefCounted
## Builds the Aegis Command Hub Facility, 5 Distinct Tactical Combat Terrains + Boss Arena,
## Black Market Shop Room, Safe-Room Plasma Campfire, Quantum Anomaly Random Event Room,
## 3/4-Choice Relic Terminals, and Room-Exit Branching Map Command Tables (Pico 4 90Hz optimized).

static func build_hub_facility(parent: Node3D, main_ctrl: Node) -> Dictionary:
	var root := Node3D.new()
	root.name = "AegisCommandHub"
	parent.add_child(root)

	var w := 22.0
	var d := 24.0
	var h := 5.2
	_build_room_box(root, w, d, h, Color(0.86, 0.90, 0.96), Color(0.22, 0.86, 1.0))

	# Pico 4 Adreno 650 Lighting Budget: 1 DirectionalLight3D + 1 Central Accent OmniLight3D (zero shadow pass!)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -32.0, 0.0)
	sun.light_color = Color(0.93, 0.97, 1.0)
	sun.light_energy = 1.08
	sun.shadow_enabled = false
	root.add_child(sun)

	_add_omni(root, Vector3(0, 4.2, -4.5), Color(0.65, 0.88, 1.0), 1.45, 16.0)

	# 2. CENTER NORTH: Breach Deployment Portal & Mission Briefing Holo-Terminal (Z = -8.6)
	var gate_pos := Vector3(0, 0, -9.2)
	_add_static_box(root, Vector3(5.2, 0.22, 3.2), gate_pos + Vector3(0, 0.11, 0), MaterialFactory.mat_hazard(Vector3(6, 2, 1)))
	_add_static_box(root, Vector3(0.48, 3.8, 0.55), gate_pos + Vector3(-2.1, 1.9, -0.4), MaterialFactory.mat_dark_armor())
	_add_static_box(root, Vector3(0.48, 3.8, 0.55), gate_pos + Vector3(2.1, 1.9, -0.4), MaterialFactory.mat_dark_armor())
	_add_static_box(root, Vector3(4.8, 0.45, 0.62), gate_pos + Vector3(0, 3.95, -0.4), MaterialFactory.mat_dark_armor())
	WeaponMeshBuilder._add_box(root, Vector3(0.08, 3.5, 0.12), gate_pos + Vector3(-1.82, 1.9, -0.4), MaterialFactory.mat_neon(Color(0.20, 0.90, 1.0), 2.8))
	WeaponMeshBuilder._add_box(root, Vector3(0.08, 3.5, 0.12), gate_pos + Vector3(1.82, 1.9, -0.4), MaterialFactory.mat_neon(Color(0.20, 0.90, 1.0), 2.8))
	WeaponMeshBuilder._add_box(root, Vector3(3.7, 0.08, 0.12), gate_pos + Vector3(0, 3.68, -0.4), MaterialFactory.mat_neon(Color(0.20, 0.90, 1.0), 2.8))

	var deploy_panel := HoloUI.make_panel_frame(root, Vector2(2.92, 1.88), Vector3(0, 1.92, -8.6), Color(0.22, 0.88, 1.0), 0.92)
	HoloUI.make_label(deploy_panel, "AEGIS PROTOCOL : BREACH v2.0 | 神盾协议：突入", Vector3(0, 0.72, 0.016), 33, Color(0.32, 0.95, 1.0))
	var briefing_lbl := HoloUI.make_label(deploy_panel, "", Vector3(0, 0.40, 0.016), 22, Color(0.92, 0.97, 1.0))

	var diff_btn := HoloUI.make_button(deploy_panel, Vector2(1.26, 0.17), Vector3(-0.67, 0.08, 0.015), "", Callable(main_ctrl, "_hub_cycle_difficulty"), Color(1.0, 0.65, 0.20), 21)
	var reload_btn := HoloUI.make_button(deploy_panel, Vector2(1.26, 0.17), Vector3(0.67, 0.08, 0.015), "", Callable(main_ctrl, "_hub_toggle_reload_mode"), Color(0.35, 0.88, 1.0), 21)
	var stance_btn := HoloUI.make_button(deploy_panel, Vector2(1.26, 0.17), Vector3(-0.67, -0.14, 0.015), "", Callable(main_ctrl, "_hub_toggle_stance_mode"), Color(1.0, 0.80, 0.24), 21)
	var res_btn := HoloUI.make_button(deploy_panel, Vector2(1.26, 0.17), Vector3(0.67, -0.14, 0.015), "", Callable(main_ctrl, "_hub_cycle_resolution"), Color(0.25, 0.96, 0.75), 21)
	HoloUI.make_button(deploy_panel, Vector2(2.60, 0.27), Vector3(0, -0.45, 0.015), "▶ 立即开启分支星图突入 [START SPIRE BREACH]", Callable(main_ctrl, "start_breach_run"), Color(0.22, 0.98, 0.56), 29)
	HoloUI.make_label(deploy_panel, "提示：脱战时左手【翻转手心向上】即可展开 3D 战术分支星图！右胸快拔配枪 · 左手按 X/抓握抛物线投雷", Vector3(0, -0.72, 0.016), 17, Color(0.68, 0.88, 1.0))

	# 3. WEST WING: Armory Weapon Rack & Permanent Tech Upgrade Terminal (X = -5.8)
	var armory_pos := Vector3(-5.8, 0.0, -2.2)
	_add_static_box(root, Vector3(1.1, 0.96, 4.2), armory_pos + Vector3(0, 0.48, 0), MaterialFactory.mat_dark_armor())
	WeaponMeshBuilder._add_box(root, Vector3(0.05, 0.05, 4.24), armory_pos + Vector3(0.55, 0.95, 0), MaterialFactory.mat_neon(Color(0.22, 0.86, 1.0), 2.0))

	var armory_panel := HoloUI.make_panel_frame(root, Vector2(2.65, 1.48), Vector3(-6.4, 2.0, -2.2), Color(1.0, 0.68, 0.20), 0.90)
	armory_panel.rotation_degrees.y = 75.0
	HoloUI.make_label(armory_panel, "军火整备库 (专属藏品池) | TACTICAL ARMORY", Vector3(0, 0.54, 0.015), 28, Color(1.0, 0.76, 0.24))
	var wpn_status_lbl := HoloUI.make_label(armory_panel, "", Vector3(0, 0.28, 0.015), 20, Color(0.88, 0.95, 1.0), 2.45)

	var wpn_ids := ["carbine", "shotgun", "smg"]
	var wpn_btns := {}
	for i in range(wpn_ids.size()):
		var wid: String = wpn_ids[i]
		var wspec: Dictionary = GameData.WEAPONS[wid]
		var z_off := -1.25 + float(i) * 1.25
		var display_wpn := WeaponMeshBuilder.build_weapon_hierarchy(wid)["root"] as Node3D
		display_wpn.position = armory_pos + Vector3(0.05, 1.18, z_off)
		display_wpn.rotation_degrees = Vector3(0, 15.0, 0)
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

	# Meta-Progression Tech Terminal
	var tech_panel := HoloUI.make_panel_frame(root, Vector2(2.55, 1.60), Vector3(-5.0, 1.95, -6.4), Color(0.32, 0.95, 0.72), 0.92)
	tech_panel.rotation_degrees.y = 38.0
	HoloUI.make_label(tech_panel, "神盾永久科技升级 | AEGIS TECH LAB", Vector3(0, 0.62, 0.015), 28, Color(0.35, 1.0, 0.74))
	var cores_lbl := HoloUI.make_label(tech_panel, "可用神盾核心: 120", Vector3(0, 0.40, 0.015), 24, Color(1.0, 0.80, 0.24))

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

	# 4. EAST WING: Live-Fire Tactical Shooting Range
	_add_static_box(root, Vector3(0.45, 1.02, 6.4), Vector3(3.8, 0.51, -3.0), MaterialFactory.mat_hazard(Vector3(1, 1, 6)))
	_add_static_box(root, Vector3(0.55, 0.08, 6.5), Vector3(3.8, 1.04, -3.0), MaterialFactory.mat_dark_armor())

	var range_panel := HoloUI.make_panel_frame(root, Vector2(2.25, 1.05), Vector3(5.2, 2.35, -6.8), Color(1.0, 0.58, 0.20), 0.88)
	range_panel.rotation_degrees.y = -32.0
	HoloUI.make_label(range_panel, "实弹战术靶场 | LIVE-FIRE RANGE", Vector3(0, 0.34, 0.015), 26, Color(1.0, 0.72, 0.25))
	var range_stats_lbl := HoloUI.make_label(range_panel, "举枪射击人形钢靶或按左手 X 试投抛物线手雷！\n命中: 0 | 爆头: 0 | 最近伤害: 0", Vector3(0, -0.08, 0.015), 20, Color(0.92, 0.96, 1.0))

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
		"stance_btn": stance_btn,
		"res_btn": res_btn,
		"wpn_status_lbl": wpn_status_lbl,
		"wpn_btns": wpn_btns,
		"cores_lbl": cores_lbl,
		"meta_btns": meta_btns,
		"range_stats_lbl": range_stats_lbl
	}

# ==============================================================================
# 5 DISTINCT TACTICAL COMBAT TERRAINS + BOSS ARENA
# ==============================================================================

static func build_combat_room(parent: Node3D, room_index: int, node_data: Dictionary = {}) -> Dictionary:
	var root := Node3D.new()
	root.name = "CombatArena_R%d" % room_index
	parent.add_child(root)

	var ntype := str(node_data.get("type", "BOSS" if room_index >= GameData.TOTAL_ROOMS_PER_RUN else "COMBAT"))
	var is_boss := (ntype == "BOSS") or (room_index >= GameData.TOTAL_ROOMS_PER_RUN)
	var is_elite := (ntype == "ELITE")
	var terrain := str(node_data.get("terrain", ""))
	if terrain.is_empty():
		var t_list: Array = BranchingMapGenerator.TERRAINS
		terrain = "boss_arena" if is_boss else str(t_list[(room_index - 1) % t_list.size()])
	var boss_kind := str(node_data.get("boss_kind", "titan_mech"))

	var sector := int(node_data.get("sector", 1 if room_index <= 3 else (2 if not is_boss else 3)))
	GameData.current_sector = sector

	var w := 26.0 if is_boss else (22.0 if terrain in ["two_tier_hangar", "centrifuge_ring"] else 20.0)
	var d := 30.0 if is_boss else 26.0
	var h := 6.6 if is_boss else (5.8 if terrain == "two_tier_hangar" else 5.2)

	var wall_tint := Color(0.82, 0.90, 0.98)
	var neon_col := Color(0.18, 0.88, 1.0)
	var terrain_title := "低温收容实验室 | CRYO CONTAINMENT"

	match terrain:
		"split_bridge":
			wall_tint = Color(0.50, 0.56, 0.66)
			neon_col = Color(0.22, 0.96, 0.72)
			terrain_title = "双桥电浆深渊釜 | SPLIT PLASMA BRIDGE"
		"two_tier_hangar":
			wall_tint = Color(0.58, 0.56, 0.54)
			neon_col = Color(1.0, 0.58, 0.14)
			terrain_title = "双层立体军械机库 | TWO-TIER HANGAR"
		"killhouse_maze":
			wall_tint = Color(0.68, 0.74, 0.82)
			neon_col = Color(0.42, 0.76, 1.0)
			terrain_title = "防弹玻璃战术迷宫 | ARMORED KILLHOUSE"
		"centrifuge_ring":
			wall_tint = Color(0.48, 0.44, 0.58)
			neon_col = Color(0.82, 0.38, 1.0)
			terrain_title = "环形粒子离心核心 | CENTRIFUGE RING"
		"boss_arena":
			wall_tint = Color(0.38, 0.42, 0.50)
			neon_col = Color(1.0, 0.24, 0.18) if boss_kind == "titan_mech" else Color(0.24, 0.90, 1.0)
			terrain_title = "中央聚变反应堆穹顶 | AEGIS REACTOR DOME"
	if is_elite:
		neon_col = Color(0.92, 0.38, 1.0)
		terrain_title = "【精英猎杀区】" + terrain_title

	_build_room_box(root, w, d, h, wall_tint, neon_col)
	_setup_optimized_room_lights(root, h, neon_col)

	var cover_points: Array[Vector3] = []
	var enemy_spawns: Array[Dictionary] = []

	# Entry Safe Cover Barricades near Z = +8.2
	_build_waist_cover(root, Vector3(-2.8, 0, 8.0), Vector3(2.2, 1.06, 0.55), neon_col)
	_build_waist_cover(root, Vector3(2.8, 0, 8.0), Vector3(2.2, 1.06, 0.55), neon_col)

	var rng := RandomNumberGenerator.new()
	rng.seed = int(Time.get_unix_time_from_system()) + room_index * 7919

	if is_boss:
		for side_x in [-6.5, 6.5]:
			for z_p in [-4.5, 2.5]:
				_build_pillar_cover(root, Vector3(side_x, 0, z_p), h, neon_col)
				var cryo := InteractiveProps.DestructibleCanister.new()
				root.add_child(cryo)
				cryo.setup("cryo" if z_p > 0 else "fuel", Vector3(side_x * 0.72, 0, z_p + 1.2))

		_build_waist_cover(root, Vector3(-3.8, 0, 2.8), Vector3(2.5, 1.12, 0.6), neon_col)
		_build_waist_cover(root, Vector3(3.8, 0, 2.8), Vector3(2.5, 1.12, 0.6), neon_col)
		_build_waist_cover(root, Vector3(0.0, 0, -0.8), Vector3(3.0, 1.10, 0.65), neon_col)

		for cx in [-4.8, 4.8]:
			_build_glowing_reactor_column(root, Vector3(cx, 0, -d * 0.5 + 1.4), h, neon_col)

		enemy_spawns.append({"type": "boss", "boss_kind": boss_kind, "pos": Vector3(0, 0, -8.2)})
	else:
		_populate_terrain_architecture(root, terrain, w, d, h, neon_col, cover_points, rng)

		# Spawn Explosive Fuel & Cryo Canisters
		for c_i in range(3):
			var can := InteractiveProps.DestructibleCanister.new()
			root.add_child(can)
			var c_kind := "cryo" if (c_i % 2 == 0) else "fuel"
			can.setup(c_kind, Vector3(rng.randf_range(-5.5, 5.5), 0.0, rng.randf_range(-6.5, 2.2)))

		enemy_spawns = _compose_squad_spawns(rng, room_index, terrain, is_elite)

	var gate_dict := _build_north_exit_gate(root, d, true)

	return {
		"root": root,
		"room_kind": "ELITE" if is_elite else ("BOSS" if is_boss else "COMBAT"),
		"terrain": terrain,
		"sector_title": terrain_title,
		"is_boss": is_boss,
		"is_elite": is_elite,
		"boss_kind": boss_kind,
		"spawn_pos": Vector3(0.0, 0.05, d * 0.5 - 2.4),
		"spawn_yaw": 0.0,
		"cover_points": cover_points,
		"enemy_spawns": enemy_spawns,
		"gate_frame": gate_dict["gate_frame"],
		"gate_barrier": gate_dict["gate_barrier"],
		"gate_label": gate_dict["gate_label"],
		"reward_anchor": Vector3(0.0, 0.0, gate_dict["exit_z"] + 4.5),
		"map_table_anchor": Vector3(0.0, 0.0, gate_dict["exit_z"] + 2.4)
	}

static func _populate_terrain_architecture(root: Node3D, terrain: String, _w: float, _d: float, h: float, neon_col: Color, cover_points: Array[Vector3], rng: RandomNumberGenerator) -> void:
	match terrain:
		"split_bridge":
			# Glowing Sub-Floor Plasma Chasm Pit in Center + Twin Flank Bridges & Center Crossover!
			var plasma_pit := MeshInstance3D.new()
			var pbm := BoxMesh.new()
			pbm.size = Vector3(6.8, 0.05, 8.6)
			plasma_pit.mesh = pbm
			plasma_pit.position = Vector3(0, 0.02, -1.2)
			plasma_pit.material_override = MaterialFactory.mat_neon(Color(0.16, 0.92, 0.72), 2.2)
			root.add_child(plasma_pit)
			# Safety Waist Guardrails around central reactor pit (blocks walking into pit while allowing crossfire!)
			_build_waist_cover(root, Vector3(0, 0, 3.2), Vector3(5.6, 1.04, 0.45), neon_col)
			_build_waist_cover(root, Vector3(0, 0, -5.6), Vector3(5.6, 1.04, 0.45), neon_col)
			_build_waist_cover(root, Vector3(-3.4, 0, -1.2), Vector3(0.45, 1.04, 8.2), neon_col)
			_build_waist_cover(root, Vector3(3.4, 0, -1.2), Vector3(0.45, 1.04, 8.2), neon_col)
			for sx in [-6.4, 6.4]:
				_build_waist_cover(root, Vector3(sx, 0, 1.8), Vector3(2.2, 1.08, 0.55), neon_col)
				_build_waist_cover(root, Vector3(sx, 0, -3.8), Vector3(2.2, 1.08, 0.55), neon_col)
				cover_points.append(Vector3(sx, 0.0, -4.8))
			cover_points.append(Vector3(-1.8, 0.0, -6.6))
			cover_points.append(Vector3(1.8, 0.0, -6.6))

		"two_tier_hangar":
			# Twin Left & Right Upper Sniper Mezzanine Balconies (Y = 1.85m) leaving a clean 4.6m central breach corridor to the North Gate!
			for side_sign: float in [-1.0, 1.0]:
				var bx: float = side_sign * 5.6
				_add_static_box(root, Vector3(6.2, 1.85, 3.6), Vector3(bx, 0.925, -9.2), MaterialFactory.mat_dark_armor())
				_add_static_box(root, Vector3(5.8, 0.88, 0.22), Vector3(bx, 2.28, -7.5), MaterialFactory.mat_hazard(Vector3(5, 1, 1)))
				var ramp := _add_static_box(root, Vector3(2.2, 0.24, 5.2), Vector3(side_sign * 7.8, 0.92, -5.2), MaterialFactory.mat_hazard(Vector3(2, 5, 1)))
				ramp.rotation_degrees.x = 21.5
			# Lower Hangar Crate Clusters
			for pos in [Vector3(-3.6, 0, 2.6), Vector3(3.6, 0, 2.6), Vector3(0.0, 0, -1.2), Vector3(-3.8, 0, -4.2), Vector3(3.8, 0, -4.2)]:
				_build_waist_cover(root, pos, Vector3(2.3, 1.10, 0.65), neon_col)
				cover_points.append(pos + Vector3(0, 0, -1.1))

		"killhouse_maze":
			# CQB Partition Walls with Framed Bulletproof Armored Glass Sight-Windows!
			var partitions := [Vector3(-4.0, 0, 3.0), Vector3(3.6, 0, 1.2), Vector3(-2.6, 0, -2.5), Vector3(4.2, 0, -4.8), Vector3(0.0, 0, -6.6)]
			for p in partitions:
				_build_glass_killhouse_wall(root, p, neon_col)
				cover_points.append(p + Vector3(0, 0, -1.1))

		"centrifuge_ring":
			# Giant Central Cylindrical Centrifuge Hub + Radial Cover Fins
			_build_glowing_reactor_column(root, Vector3(0, 0, -1.5), h, neon_col, 1.75)
			_add_static_box(root, Vector3(3.4, h, 3.4), Vector3(0, h * 0.5, -1.5), MaterialFactory.mat_glass(Color(0.75, 0.35, 1.0, 0.22)))
			for ang_deg in [35.0, 145.0, 215.0, 325.0]:
				var rad := deg_to_rad(ang_deg)
				var fp := Vector3(cos(rad) * 5.2, 0, -1.5 + sin(rad) * 5.2)
				_build_waist_cover(root, fp, Vector3(2.4, 1.08, 0.58), neon_col)
				cover_points.append(fp + Vector3(0, 0, -1.05))
			_build_waist_cover(root, Vector3(0, 0, -7.4), Vector3(2.8, 1.08, 0.58), neon_col)
			cover_points.append(Vector3(0, 0, -8.5))

		_:
			# cryo_lab default classic tactical matrix + side cryo tubes
			var row_zs := [3.0, -1.6, -6.2]
			for r_i in range(row_zs.size()):
				var rz: float = row_zs[r_i]
				var xs := [-4.6, 0.0, 4.6] if (r_i % 2 == 0) else [-3.2, 3.2]
				for x_val in xs:
					var jx := float(x_val) + rng.randf_range(-0.45, 0.45)
					if r_i == 1 and absf(jx) > 3.5:
						_build_pillar_cover(root, Vector3(jx, 0, rz), h, neon_col)
					else:
						_build_waist_cover(root, Vector3(jx, 0, rz), Vector3(2.3, 1.08, 0.55), neon_col)
						cover_points.append(Vector3(jx, 0.0, rz - 1.05))
			for sx in [-7.6, 7.6]:
				for sz in [-4.5, 2.5]:
					_build_glowing_reactor_column(root, Vector3(sx, 0, sz), 3.4, neon_col, 0.58)

static func _compose_squad_spawns(rng: RandomNumberGenerator, room_index: int, terrain: String, is_elite: bool) -> Array[Dictionary]:
	var spawns: Array[Dictionary] = []
	if is_elite:
		# High-intensity Elite Warden encounter!
		spawns.append({"type": "elite_warden", "pos": Vector3(0.0, 0.0, -7.4)})
		if room_index >= 6:
			spawns.append({"type": "elite_warden", "pos": Vector3(3.8, 0.0, -6.6)})
		spawns.append({"type": "medic_drone", "pos": Vector3(-3.6, 2.3, -6.8)})
		spawns.append({"type": "berserker", "pos": Vector3(-4.8, 0.0, -3.5)})
		spawns.append({"type": "sniper" if terrain == "two_tier_hangar" else "grenadier", "pos": Vector3(3.6, 1.88 if terrain == "two_tier_hangar" else 0.0, -9.2)})
		return spawns

	var count := clampi(3 + int(ceil(float(room_index) * 0.75)), 4, 8)
	var roster_pool: Array[String] = ["trooper", "trooper", "drone"]
	if room_index >= 2:
		roster_pool.append_array(["enforcer", "berserker"])
	if room_index >= 3:
		roster_pool.append_array(["grenadier", "sniper"])
	if room_index >= 4:
		roster_pool.append("medic_drone")

	for e_i in range(count):
		var etype := roster_pool[(e_i + rng.randi_range(0, roster_pool.size() - 1)) % roster_pool.size()]
		if terrain == "two_tier_hangar" and e_i == 0:
			etype = "sniper"
		elif e_i == 1 and room_index >= 3:
			etype = "berserker" if (room_index % 2 == 1) else "grenadier"
		elif e_i == count - 1 and room_index >= 4:
			etype = "medic_drone"

		var ex := rng.randf_range(-6.4, 6.4)
		var ez := rng.randf_range(-8.4, -2.0)
		if terrain == "split_bridge" and absf(ex) < 3.6 and ez > -5.5:
			ex = -5.8 if ex < 0.0 else 5.8
		elif terrain == "centrifuge_ring" and Vector2(ex, ez + 1.5).length() < 2.6:
			ex = -5.2 if ex < 0.0 else 5.2

		var sy := 0.0
		if terrain == "two_tier_hangar" and etype in ["sniper", "grenadier"]:
			ex = (-5.6 if (e_i % 2 == 0) else 5.6) + rng.randf_range(-1.4, 1.4)
			ez = -9.1
			sy = 1.88
		spawns.append({"type": etype, "pos": Vector3(ex, sy, ez)})
	return spawns

# ==============================================================================
# NON-COMBAT SLAY-THE-SPIRE ROOMS: SHOP, CAMPFIRE, AND RANDOM EVENT
# ==============================================================================

static func build_shop_room(parent: Node3D, main_ctrl: Node, shop_items: Array[Dictionary], reroll_cost: int) -> Dictionary:
	var root := Node3D.new()
	root.name = "BlackMarketShopRoom"
	parent.add_child(root)

	var w := 18.0
	var d := 20.0
	var h := 4.8
	_build_room_box(root, w, d, h, Color(0.28, 0.30, 0.38), Color(1.0, 0.76, 0.18))
	_setup_optimized_room_lights(root, h, Color(1.0, 0.78, 0.24))

	# Black Market Vendor Counter & Holo Banner
	_add_static_box(root, Vector3(7.6, 1.02, 1.1), Vector3(0, 0.51, -2.2), MaterialFactory.mat_dark_armor())
	WeaponMeshBuilder._add_box(root, Vector3(7.68, 0.06, 1.14), Vector3(0, 1.02, -2.2), MaterialFactory.mat_neon(Color(1.0, 0.78, 0.20), 2.4))

	var header := HoloUI.make_panel_frame(root, Vector2(3.4, 0.52), Vector3(0, 2.72, -2.4), Color(1.0, 0.78, 0.20), 0.92)
	var credits_lbl := HoloUI.make_label(header, "", Vector3(0, 0, 0.015), 28, Color(1.0, 0.84, 0.25), 3.2)

	var cards_holder := Node3D.new()
	cards_holder.name = "ShopCardsHolder"
	root.add_child(cards_holder)

	var item_btns: Array[Dictionary] = []
	var spacing := 1.04
	var start_x := -spacing * float(shop_items.size() - 1) * 0.5
	for i in range(shop_items.size()):
		var entry: Dictionary = shop_items[i]
		var rid := str(entry["id"])
		var rinfo: Dictionary = RelicCatalog.RELICS[rid]
		var col := RelicCatalog.get_relic_color(rid)
		var is_sale := bool(entry.get("sale", false))
		var card := HoloUI.make_panel_frame(cards_holder, Vector2(0.96, 1.24), Vector3(start_x + float(i) * spacing, 1.66, -2.1), col, 0.94)
		card.rotation_degrees.y = float(2 - i) * 6.5

		var tag_txt := ("🔥特惠6折 · " if is_sale else "") + "%s · %s" % [RelicCatalog.RARITY_NAMES_ZH.get(rinfo["rarity"], ""), RelicCatalog.POOL_NAMES_ZH.get(rinfo["pool"], "")]
		HoloUI.make_label(card, tag_txt, Vector3(0, 0.47, 0.016), 19, Color(1.0, 0.82, 0.20) if is_sale else col, 0.88, HORIZONTAL_ALIGNMENT_CENTER, 0.0014)
		HoloUI.make_label(card, str(rinfo["name"]), Vector3(0, 0.28, 0.016), 27, Color.WHITE, 0.88, HORIZONTAL_ALIGNMENT_CENTER, 0.0015)
		HoloUI.make_label(card, str(rinfo["desc"]), Vector3(0, -0.05, 0.016), 20, Color(0.88, 0.94, 1.0), 0.84, HORIZONTAL_ALIGNMENT_CENTER, 0.0014)
		var buy_btn := HoloUI.make_button(card, Vector2(0.82, 0.18), Vector3(0, -0.44, 0.016), "", Callable(main_ctrl, "_shop_buy_relic").bind(i), col, 22, 0.00145)
		item_btns.append({"btn": buy_btn, "card": card})

	# Right-Side Tactical Support Services Kiosk
	var svc_panel := HoloUI.make_panel_frame(root, Vector2(1.85, 1.10), Vector3(3.6, 1.65, 0.4), Color(0.24, 0.94, 0.68), 0.92)
	svc_panel.rotation_degrees.y = -48.0
	HoloUI.make_label(svc_panel, "战地后勤服务 | FIELD SERVICES", Vector3(0, 0.39, 0.015), 25, Color(0.32, 0.98, 0.72))
	var heal_btn := HoloUI.make_button(svc_panel, Vector2(1.65, 0.19), Vector3(0, 0.14, 0.015), "", Callable(main_ctrl, "_shop_buy_service").bind("heal"), Color(0.24, 0.96, 0.58), 21)
	var armor_btn := HoloUI.make_button(svc_panel, Vector2(1.65, 0.19), Vector3(0, -0.10, 0.015), "", Callable(main_ctrl, "_shop_buy_service").bind("max_armor"), Color(0.24, 0.88, 1.0), 21)
	var reroll_btn := HoloUI.make_button(svc_panel, Vector2(1.65, 0.19), Vector3(0, -0.34, 0.015), "刷新货架 [REROLL -₵%d]" % reroll_cost, Callable(main_ctrl, "_shop_reroll"), Color(1.0, 0.76, 0.22), 21)

	var gate_dict := _build_north_exit_gate(root, d, false)

	return {
		"root": root,
		"room_kind": "SHOP",
		"spawn_pos": Vector3(0.0, 0.05, 3.6),
		"spawn_yaw": 0.0,
		"credits_lbl": credits_lbl,
		"item_btns": item_btns,
		"heal_btn": heal_btn,
		"armor_btn": armor_btn,
		"reroll_btn": reroll_btn,
		"gate_frame": gate_dict["gate_frame"],
		"gate_barrier": gate_dict["gate_barrier"],
		"gate_label": gate_dict["gate_label"],
		"map_table_anchor": Vector3(-2.6, 0.0, 0.2)
	}

static func build_campfire_room(parent: Node3D, main_ctrl: Node) -> Dictionary:
	var root := Node3D.new()
	root.name = "SafeRoomCampfire"
	parent.add_child(root)

	var w := 16.0
	var d := 18.0
	var h := 4.8
	_build_room_box(root, w, d, h, Color(0.32, 0.42, 0.40), Color(0.24, 0.96, 0.62))
	_setup_optimized_room_lights(root, h, Color(1.0, 0.68, 0.28))

	# Central Glowing Plasma Thermal Campfire Hearth!
	var hearth := Node3D.new()
	hearth.position = Vector3(0, 0, -0.8)
	root.add_child(hearth)
	_add_static_box(hearth, Vector3(1.6, 0.32, 1.6), Vector3(0, 0.16, 0), MaterialFactory.mat_dark_armor())
	var flame_core := MeshInstance3D.new()
	flame_core.mesh = MaterialFactory.make_low_sphere(0.42, 12, 6)
	flame_core.position = Vector3(0, 0.68, 0)
	flame_core.material_override = MaterialFactory.mat_neon(Color(1.0, 0.56, 0.14), 3.4)
	hearth.add_child(flame_core)
	var ring := WeaponMeshBuilder._make_holo_ring(0.75, Color(0.24, 0.98, 0.62, 0.85))
	ring.rotation_degrees.x = 90.0
	ring.position = Vector3(0, 0.36, 0)
	hearth.add_child(ring)

	# 3-Choice Campfire Terminal behind Hearth
	var panel := HoloUI.make_panel_frame(root, Vector2(2.75, 1.38), Vector3(0, 1.85, -2.5), Color(0.24, 0.98, 0.62), 0.93)
	HoloUI.make_label(panel, "🔥 安全屋纳米篝火终端 (三选一) | TACTICAL SAFE-ROOM", Vector3(0, 0.50, 0.016), 28, Color(0.35, 1.0, 0.68))
	var desc_lbl := HoloUI.make_label(panel, "当前状态：生命 %d/%d | 护甲 %d/%d | 枪械精校 Lv.%d" % [
		int(ceil(GameData.hp)), int(GameData.max_hp), int(ceil(GameData.armor)), int(GameData.max_armor), GameData.run_weapon_calibrate_level
	], Vector3(0, 0.28, 0.016), 21, Color(0.90, 0.96, 1.0))

	var b_rest := HoloUI.make_button(panel, Vector2(2.45, 0.20), Vector3(0, 0.03, 0.016), "🔥 【纳米休整】回复 45% 最大生命值 + 赋予 +25 过载护甲", Callable(main_ctrl, "_on_campfire_choice").bind("rest"), Color(0.24, 0.98, 0.58), 22)
	var b_cal := HoloUI.make_button(panel, Vector2(2.45, 0.20), Vector3(0, -0.22, 0.016), "🔧 【武器精校】主副武器永久伤害 +18% & 弹匣容量 +20%", Callable(main_ctrl, "_on_campfire_choice").bind("calibrate"), Color(0.25, 0.88, 1.0), 22)
	var b_trans := HoloUI.make_button(panel, Vector2(2.45, 0.20), Vector3(0, -0.47, 0.016), "⚗ 【芯片升华】将身上 1 件最低阶藏品重铸升级为更高稀有度！", Callable(main_ctrl, "_on_campfire_choice").bind("transmute"), Color(1.0, 0.58, 0.18), 22)

	var gate_dict := _build_north_exit_gate(root, d, false)

	return {
		"root": root,
		"room_kind": "CAMPFIRE",
		"spawn_pos": Vector3(0.0, 0.05, 3.2),
		"spawn_yaw": 0.0,
		"panel": panel,
		"desc_lbl": desc_lbl,
		"choice_btns": [b_rest, b_cal, b_trans],
		"gate_frame": gate_dict["gate_frame"],
		"gate_barrier": gate_dict["gate_barrier"],
		"gate_label": gate_dict["gate_label"],
		"map_table_anchor": Vector3(0.0, 0.0, -4.6)
	}

static func build_event_room(parent: Node3D, main_ctrl: Node, event_def: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "AnomalyEventRoom"
	parent.add_child(root)

	var w := 18.0
	var d := 22.0
	var h := 5.0
	_build_room_box(root, w, d, h, Color(0.38, 0.36, 0.52), Color(0.58, 0.45, 1.0))
	_setup_optimized_room_lights(root, h, Color(0.62, 0.52, 1.0))

	# Floating Quantum Anomaly Monolith + Side Cover (in case player triggers Dormant Elite Warden ambush!)
	_build_waist_cover(root, Vector3(-3.0, 0, 3.4), Vector3(2.2, 1.06, 0.55), Color(0.58, 0.45, 1.0))
	_build_waist_cover(root, Vector3(3.0, 0, 3.4), Vector3(2.2, 1.06, 0.55), Color(0.58, 0.45, 1.0))

	var monolith := Node3D.new()
	monolith.position = Vector3(0, 1.65, -4.4)
	root.add_child(monolith)
	var cube := WeaponMeshBuilder._add_box(monolith, Vector3(0.68, 0.68, 0.68), Vector3.ZERO, MaterialFactory.mat_neon(Color(0.62, 0.38, 1.0), 2.8))
	cube.rotation_degrees = Vector3(35.0, 45.0, 0.0)

	var panel := HoloUI.make_panel_frame(root, Vector2(2.85, 1.52), Vector3(0, 1.82, -2.0), Color(0.55, 0.68, 1.0), 0.94)
	HoloUI.make_label(panel, "❓ " + str(event_def["title"]), Vector3(0, 0.56, 0.016), 27, Color(0.68, 0.82, 1.0), 2.65)
	HoloUI.make_label(panel, str(event_def["desc"]), Vector3(0, 0.28, 0.016), 21, Color(0.90, 0.95, 1.0), 2.60)

	var choices: Array = event_def["choices"]
	for i in range(choices.size()):
		var ch: Dictionary = choices[i]
		var y_p := -0.04 - float(i) * 0.23
		HoloUI.make_button(
			panel,
			Vector2(2.58, 0.19),
			Vector3(0, y_p, 0.016),
			str(ch["label"]),
			Callable(main_ctrl, "_on_event_choice").bind(str(ch["action"])),
			ch.get("color", Color(0.32, 0.88, 1.0)),
			20
		)

	var gate_dict := _build_north_exit_gate(root, d, true)

	return {
		"root": root,
		"room_kind": "EVENT",
		"spawn_pos": Vector3(0.0, 0.05, 4.8),
		"spawn_yaw": 0.0,
		"event_panel": panel,
		"cover_points": [Vector3(-3.0, 0, -5.0), Vector3(3.0, 0, -5.0)],
		"gate_frame": gate_dict["gate_frame"],
		"gate_barrier": gate_dict["gate_barrier"],
		"gate_label": gate_dict["gate_label"],
		"reward_anchor": Vector3(0.0, 0.0, -3.5),
		"map_table_anchor": Vector3(0.0, 0.0, -6.8)
	}

# ==============================================================================
# RELIC DRAFT TERMINAL (3 OR 4 CHOICES) & ROOM-EXIT HOLOGRAPHIC MAP TABLE
# ==============================================================================

static func build_perk_reward_pedestal(parent: Node3D, pos: Vector3, choices: Array[String], on_pick: Callable) -> Node3D:
	var root := Node3D.new()
	root.name = "PerkRewardTerminal"
	root.position = pos
	parent.add_child(root)

	var title_str := "神盾战术藏品终端 (%d选1) | SELECT TACTICAL RELIC" % choices.size()
	HoloUI.make_label(root, title_str, Vector3(0, 2.34, 0), 26, Color(0.32, 0.96, 1.0), 0.0, HORIZONTAL_ALIGNMENT_CENTER, 0.0020)

	var spacing := 0.96 if choices.size() >= 4 else 1.06
	var start_x := -spacing * float(choices.size() - 1) * 0.5
	var mid_idx := float(choices.size() - 1) * 0.5

	for i in range(choices.size()):
		var pid: String = choices[i]
		if not RelicCatalog.RELICS.has(pid):
			continue
		var pinfo: Dictionary = RelicCatalog.RELICS[pid]
		var col := RelicCatalog.get_relic_color(pid)
		var rar_zh := str(RelicCatalog.RARITY_NAMES_ZH.get(pinfo["rarity"], pinfo["rarity"]))
		var pool_zh := str(RelicCatalog.POOL_NAMES_ZH.get(pinfo["pool"], pinfo["pool"]))

		var card := HoloUI.make_panel_frame(root, Vector2(0.92, 1.26), Vector3(start_x + float(i) * spacing, 1.50, 0), col, 0.94)
		card.rotation_degrees.y = (mid_idx - float(i)) * 9.0

		HoloUI.make_label(card, "[%s · %s]" % [rar_zh, pool_zh], Vector3(0, 0.47, 0.016), 20, col, 0.84, HORIZONTAL_ALIGNMENT_CENTER, 0.00145)
		HoloUI.make_label(card, str(pinfo["name"]), Vector3(0, 0.28, 0.016), 28, Color.WHITE, 0.85, HORIZONTAL_ALIGNMENT_CENTER, 0.00155)
		HoloUI.make_label(card, str(pinfo["desc"]), Vector3(0, -0.05, 0.016), 20, Color(0.88, 0.94, 1.0), 0.80, HORIZONTAL_ALIGNMENT_CENTER, 0.0014)
		HoloUI.make_button(card, Vector2(0.78, 0.18), Vector3(0, -0.45, 0.015), "装载藏品 [INSTALL]", on_pick.bind(pid), col, 23, 0.0015)

	return root

static func build_exit_map_table(parent: Node3D, pos: Vector3, on_select_node: Callable) -> PalmMapHUD:
	var table_map := PalmMapHUD.new()
	table_map.name = "RoomExitMapTable"
	parent.add_child(table_map)
	table_map.setup_map_view(false)
	table_map.position = pos + Vector3(0, 1.52, 0)
	table_map.scale = Vector3(3.4, 3.4, 3.4)
	table_map.map_node_selected.connect(on_select_node)
	return table_map

# === GEOMETRY & LIGHTING HELPERS ===

static func _setup_optimized_room_lights(root: Node3D, h: float, accent_col: Color) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 28.0, 0.0)
	sun.light_color = Color(0.91, 0.95, 1.0)
	sun.light_energy = 1.06
	sun.shadow_enabled = false
	root.add_child(sun)
	_add_omni(root, Vector3(0, h - 0.8, -2.5), accent_col, 1.35, 14.0)

static func _build_north_exit_gate(root: Node3D, d: float, locked_initially: bool) -> Dictionary:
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
	var b_col := Color(1.0, 0.22, 0.18, 0.55) if locked_initially else Color(0.18, 0.98, 0.55, 0.42)
	gate_barrier.material_override = MaterialFactory.mat_energy_shield(b_col)
	gate_frame.add_child(gate_barrier)

	var lbl_txt := "肃清区域敌军解锁星图跃迁\nCLEAR HOSTILES TO UNLOCK" if locked_initially else "左手【翻转手心向上】或在星图台选择下一节点"
	var lbl_col := Color(1.0, 0.42, 0.32) if locked_initially else Color(0.28, 1.0, 0.62)
	var gate_label := HoloUI.make_label(gate_frame, lbl_txt, Vector3(0, 2.45, 0.12), 25, lbl_col)

	return {
		"exit_z": exit_z,
		"gate_frame": gate_frame,
		"gate_barrier": gate_barrier,
		"gate_label": gate_label
	}

static func _build_glass_killhouse_wall(parent: Node3D, pos: Vector3, accent: Color) -> void:
	var dark := MaterialFactory.mat_dark_armor(Color(0.20, 0.24, 0.30))
	# Bottom solid barrier (0..1.05m), Top header (2.1..2.5m), Left/Right pillars, and Armored Glass Window!
	_add_static_box(parent, Vector3(3.2, 1.05, 0.36), pos + Vector3(0, 0.525, 0), dark)
	_add_static_box(parent, Vector3(3.2, 0.36, 0.36), pos + Vector3(0, 2.32, 0), dark)
	_add_static_box(parent, Vector3(0.45, 1.10, 0.36), pos + Vector3(-1.375, 1.60, 0), dark)
	_add_static_box(parent, Vector3(0.45, 1.10, 0.36), pos + Vector3(1.375, 1.60, 0), dark)
	_add_static_box(parent, Vector3(2.30, 1.10, 0.10), pos + Vector3(0, 1.60, 0), MaterialFactory.mat_glass(Color(0.25, 0.85, 1.0, 0.28)))
	WeaponMeshBuilder._add_box(parent, Vector3(3.24, 0.05, 0.40), pos + Vector3(0, 1.05, 0), MaterialFactory.mat_neon(accent, 1.8))

static func _build_glowing_reactor_column(parent: Node3D, pos: Vector3, col_h: float, col: Color, radius: float = 0.62) -> void:
	var tube := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = col_h
	cm.radial_segments = 16
	tube.mesh = cm
	tube.position = pos + Vector3(0, col_h * 0.5, 0)
	tube.material_override = MaterialFactory.mat_glass(Color(col.r, col.g, col.b, 0.30))
	parent.add_child(tube)

	var rod := MeshInstance3D.new()
	var rcm := CylinderMesh.new()
	rcm.top_radius = radius * 0.38
	rcm.bottom_radius = radius * 0.38
	rcm.height = col_h
	rcm.radial_segments = 12
	rod.mesh = rcm
	rod.position = pos + Vector3(0, col_h * 0.5, 0)
	rod.material_override = MaterialFactory.mat_neon(col, 2.8)
	parent.add_child(rod)
	_add_static_box(parent, Vector3(radius * 2.1, 0.26, radius * 2.1), pos + Vector3(0, 0.13, 0), MaterialFactory.mat_dark_armor())

static func _build_room_box(parent: Node3D, w: float, d: float, h: float, wall_tint: Color, neon_col: Color) -> void:
	_add_static_box(parent, Vector3(w, 0.4, d), Vector3(0, -0.2, 0), MaterialFactory.mat_lab_floor(Color(0.92, 0.96, 1.0), Vector3(w * 0.5, d * 0.5, 1)))
	_add_static_box(parent, Vector3(w, 0.4, d), Vector3(0, h + 0.2, 0), MaterialFactory.mat_dark_armor(Color(0.11, 0.14, 0.18)))
	var wall_mat_ns := MaterialFactory.mat_lab_wall(wall_tint, Vector3(w * 0.25, h * 0.4, 1))
	var wall_mat_ew := MaterialFactory.mat_lab_wall(wall_tint, Vector3(d * 0.25, h * 0.4, 1))
	_add_static_box(parent, Vector3(w, h, 0.4), Vector3(0, h * 0.5, -d * 0.5 - 0.2), wall_mat_ns)
	_add_static_box(parent, Vector3(w, h, 0.4), Vector3(0, h * 0.5, d * 0.5 + 0.2), wall_mat_ns)
	_add_static_box(parent, Vector3(0.4, h, d), Vector3(-w * 0.5 - 0.2, h * 0.5, 0), wall_mat_ew)
	_add_static_box(parent, Vector3(0.4, h, d), Vector3(w * 0.5 + 0.2, h * 0.5, 0), wall_mat_ew)

	var neon_mat := MaterialFactory.mat_neon(neon_col, 2.2)
	var beam_mat := MaterialFactory.mat_dark_armor(Color(0.15, 0.18, 0.23))
	var num_ribs := maxi(0, int(d / 5.5))
	if num_ribs > 0:
		var beam_mm := MultiMesh.new()
		beam_mm.transform_format = MultiMesh.TRANSFORM_3D
		beam_mm.mesh = MaterialFactory.shared_unit_box()
		beam_mm.instance_count = num_ribs
		var neon_mm := MultiMesh.new()
		neon_mm.transform_format = MultiMesh.TRANSFORM_3D
		neon_mm.mesh = MaterialFactory.shared_unit_box()
		neon_mm.instance_count = num_ribs
		for i in range(num_ribs):
			var rz := -d * 0.5 + 3.0 + float(i) * 5.5
			beam_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, 0.28, 0.36)), Vector3(0, h - 0.14, rz)))
			neon_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w * 0.62, 0.06, 0.16)), Vector3(0, h - 0.30, rz)))
		for pair in [[beam_mm, beam_mat], [neon_mm, neon_mat]]:
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = pair[0]
			mmi.material_override = pair[1]
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mmi)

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
	sb.collision_layer = (1 << 0)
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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
