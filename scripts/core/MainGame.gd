extends Node3D
## Master Game Director orchestrating Hub Facility, 6-Room Roguelite Breach Campaign,
## 3-Choice Perk Terminals, Boss Encounter, World Tactical Banners, and Run Debriefing.

var player: VRPlayerRig
var stage_container: Node3D
var debrief_panel: Node3D = null
var perk_pedestal: Node3D = null

# Hub UI references
var _hub_refs: Dictionary = {}
# Active combat room references
var _room_refs: Dictionary = {}
var _alive_enemies: int = 0
var _gate_unlocked: bool = false
var _transition_lock: bool = false

# World-space non-intrusive tactical notification banner attached gently in front of player view
var _banner_root: Node3D
var _banner_label: Label3D
var _banner_timer: float = 0.0

func _ready() -> void:
	stage_container = Node3D.new()
	stage_container.name = "StageContainer"
	add_child(stage_container)

	player = VRPlayerRig.new()
	player.name = "VRPlayerRig"
	add_child(player)
	player.player_died.connect(_on_player_died)

	_build_tactical_banner()

	GameData.settings_changed.connect(_refresh_hub_ui)
	GameData.stats_changed.connect(_refresh_hub_ui)
	GameData.weapon_unlocked_or_upgraded.connect(_refresh_hub_ui)
	GameData.combat_message.connect(show_tactical_banner)

	return_to_hub()

func _build_tactical_banner() -> void:
	_banner_root = Node3D.new()
	_banner_root.visible = false
	add_child(_banner_root)
	_banner_label = HoloUI.make_label(_banner_root, "", Vector3.ZERO, 30, Color(0.32, 0.95, 1.0))
	_banner_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_banner_label.no_depth_test = true

func show_tactical_banner(text: String, col: Color = Color(0.32, 0.95, 1.0), duration: float = 2.8) -> void:
	if not is_instance_valid(_banner_label) or not is_instance_valid(player):
		return
	_banner_label.text = text
	_banner_label.modulate = col
	_banner_timer = duration
	_banner_root.visible = true
	var cam := player.xr_camera
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	_banner_root.global_position = cam.global_position + fwd * 2.8 + Vector3(0, 0.52, 0)

func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_root.visible = false
		else:
			_banner_label.modulate.a = clampf(_banner_timer / 0.5, 0.0, 1.0)

	# Check physical walk-through of unlocked North Exit Breach Gate!
	if GameData.in_run and _gate_unlocked and not _transition_lock and _room_refs.has("gate_frame"):
		var gf: Node3D = _room_refs["gate_frame"]
		if is_instance_valid(gf):
			var p_pos := player.xr_camera.global_position
			if Vector2(p_pos.x - gf.global_position.x, p_pos.z - gf.global_position.z).length() < 1.65:
				advance_to_next_room()

func _unhandled_key_input(event: InputEvent) -> void:
	if player.is_xr_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F1:
				return_to_hub()
			KEY_F2:
				start_breach_run()
			KEY_F3:
				start_breach_run_at_room(3)
			KEY_F4:
				start_breach_run_at_room(GameData.TOTAL_ROOMS_PER_RUN)

# === HUB FACILITY MANAGEMENT ===

func return_to_hub() -> void:
	_transition_lock = true
	GameData.in_run = false
	GameData.recalculate_player_max_stats(true)
	_clear_stage()

	_hub_refs = ArenaBuilder.build_hub_facility(stage_container, self)
	player.reload_all_weapons_full()
	player.equip_slot(false)
	player.teleport_player_to(_hub_refs["spawn_pos"], _hub_refs["spawn_yaw"])

	_refresh_hub_ui()
	show_tactical_banner("神盾地下整备基地 | 左侧选枪升级 · 右侧靶场试射 · 前方突入行动", Color(0.32, 0.94, 1.0), 4.0)
	_transition_lock = false

func _refresh_hub_ui() -> void:
	if _hub_refs.is_empty() or not is_instance_valid(_hub_refs.get("root")):
		return

	var wspec: Dictionary = GameData.WEAPONS[GameData.selected_primary_id]
	var brief_lbl: Label3D = _hub_refs["briefing_lbl"]
	brief_lbl.text = "当前主武器: %s (弹匣 %d发)  |  副武器: P-226 哨兵手枪\n生涯突入: %d 次  |  胜利通关: %d 次  |  最高战绩: %d 分" % [
		str(wspec["name"]),
		GameData.get_effective_mag_size(GameData.selected_primary_id),
		GameData.total_runs,
		GameData.victories,
		GameData.best_score
	]

	HoloUI.set_button_text(_hub_refs["diff_btn"], "行动难度: " + GameData.get_difficulty_name())
	var r_mode := str(GameData.settings.get("reload_mode", "realistic"))
	HoloUI.set_button_text(_hub_refs["reload_btn"], "换弹模式: " + ("拟真手动抓匣" if r_mode == "realistic" else "一键战术快换"))
	if _hub_refs.has("res_btn"):
		HoloUI.set_button_text(_hub_refs["res_btn"], "VR 渲染画质: " + player.get_render_scale_label() + " [点击切换]")

	var wpn_lbl: Label3D = _hub_refs["wpn_status_lbl"]
	wpn_lbl.text = str(wspec["desc"])

	var wpn_btns: Dictionary = _hub_refs["wpn_btns"]
	for wid in wpn_btns.keys():
		var prefix := "★ [已装备] " if wid == GameData.selected_primary_id else "装备 "
		HoloUI.set_button_text(wpn_btns[wid], prefix + str(GameData.WEAPONS[wid]["name"]))

	var cores_lbl: Label3D = _hub_refs["cores_lbl"]
	cores_lbl.text = "可用神盾核心 (AEGIS CORES): %d" % GameData.aegis_cores

	var meta_btns: Dictionary = _hub_refs["meta_btns"]
	for mid in meta_btns.keys():
		var info: Dictionary = GameData.META_UPGRADES[mid]
		var lv: int = int(GameData.meta_levels.get(mid, 0))
		var max_lv: int = int(info["max_level"])
		if lv >= max_lv:
			HoloUI.set_button_text(meta_btns[mid], "%s [已满级 Lv.%d]" % [str(info["name"]), lv])
		else:
			var cost := GameData.get_meta_upgrade_cost(mid)
			HoloUI.set_button_text(meta_btns[mid], "%s Lv.%d/%d [升级 -%d核心]" % [str(info["name"]), lv, max_lv, cost])

func _hub_cycle_difficulty() -> void:
	var nxt := (int(GameData.settings.get("difficulty", 1)) % 3) + 1
	GameData.update_setting("difficulty", nxt)

func _hub_toggle_reload_mode() -> void:
	var nxt := "quick" if str(GameData.settings.get("reload_mode", "realistic")) == "realistic" else "realistic"
	GameData.update_setting("reload_mode", nxt)

func _hub_cycle_resolution() -> void:
	player.cycle_render_scale()
	_refresh_hub_ui()

func _hub_select_weapon(wid: String) -> void:
	player.switch_primary_weapon_model(wid)
	_refresh_hub_ui()

func _hub_buy_upgrade(upgrade_id: String) -> void:
	if GameData.try_purchase_meta_upgrade(upgrade_id):
		AudioManager.play_2d("ui_upgrade", 0.5, 1.0)
		_refresh_hub_ui()
	else:
		AudioManager.play_2d("dry_fire", 0.0, 0.85)

func _on_hub_range_target_hit(_dmg: float, _is_hs: bool) -> void:
	if _hub_refs.is_empty() or not is_instance_valid(_hub_refs.get("range_stats_lbl")):
		return
	var hs_rate := int(round(100.0 * float(GameData.range_headshots) / maxf(1.0, float(GameData.range_hits))))
	(_hub_refs["range_stats_lbl"] as Label3D).text = "命中总数: %d  |  精准爆头: %d (%d%%)\n最近单发伤害: %d  |  累计总输出: %d" % [
		GameData.range_hits,
		GameData.range_headshots,
		hs_rate,
		int(round(GameData.range_last_damage)),
		int(round(GameData.range_total_damage))
	]

# === ROGUELITE BREACH CAMPAIGN FLOW ===

func start_breach_run() -> void:
	GameData.start_new_run()
	player.reload_all_weapons_full()
	player.equip_slot(false)
	_load_combat_room(1)

func start_breach_run_at_room(room_idx: int) -> void:
	GameData.start_new_run()
	GameData.current_room_index = room_idx
	player.reload_all_weapons_full()
	player.equip_slot(false)
	_load_combat_room(room_idx)

func advance_to_next_room() -> void:
	if _transition_lock:
		return
	_transition_lock = true
	var next_idx := GameData.current_room_index + 1
	if next_idx > GameData.TOTAL_ROOMS_PER_RUN:
		_show_run_debrief(true)
		_transition_lock = false
		return
	GameData.current_room_index = next_idx
	_load_combat_room(next_idx)
	_transition_lock = false

func _load_combat_room(room_idx: int) -> void:
	_clear_stage()
	_gate_unlocked = false
	_alive_enemies = 0

	_room_refs = ArenaBuilder.build_combat_room(stage_container, room_idx)
	player.teleport_player_to(_room_refs["spawn_pos"], _room_refs["spawn_yaw"])

	var room_root: Node3D = _room_refs["root"]
	var covers: Array[Vector3] = _room_refs["cover_points"]
	var spawns: Array[Dictionary] = _room_refs["enemy_spawns"]
	var hp_scale := 1.0 + float(room_idx - 1) * 0.12

	for sp in spawns:
		var etype := str(sp["type"])
		var epos: Vector3 = sp["pos"]
		if etype == "boss":
			var boss := BossTitanMech.new()
			room_root.add_child(boss)
			boss.setup_boss(epos, player)
			boss.boss_defeated.connect(_on_boss_defeated)
			_alive_enemies += 1
		else:
			var enemy := TacticalEnemy.new()
			room_root.add_child(enemy)
			enemy.setup_enemy(etype, epos, player, covers, hp_scale)
			enemy.defeated.connect(_on_regular_enemy_defeated)
			_alive_enemies += 1

	AudioManager.pulse_combat_intensity()
	if bool(_room_refs["is_boss"]):
		show_tactical_banner("⚠ 终极决战 | TITAN-09 审判者机甲 — 击毁双肩发生器或攻击胸口暴露核心！", Color(1.0, 0.36, 0.22), 4.5)
	else:
		show_tactical_banner("区域 %d/%d | %s — 敌军数量: %d" % [
			room_idx, GameData.TOTAL_ROOMS_PER_RUN, str(_room_refs["sector_title"]), _alive_enemies
		], Color(0.32, 0.95, 1.0), 3.4)

func _on_regular_enemy_defeated(_enemy: TacticalEnemy, _was_hs: bool) -> void:
	_alive_enemies = maxi(0, _alive_enemies - 1)
	if _alive_enemies == 0 and GameData.in_run and GameData.hp > 0.0:
		_handle_room_cleared()

func _on_boss_defeated() -> void:
	_alive_enemies = 0
	if GameData.in_run and GameData.hp > 0.0:
		AudioManager.play_2d("room_clear", 1.5, 1.0)
		GameData.on_room_cleared()
		GameData.finish_run(true)
		_show_run_debrief(true)

func _handle_room_cleared() -> void:
	AudioManager.play_2d("room_clear", 1.0, 1.0)
	GameData.on_room_cleared()
	player.reload_all_weapons_full()

	var choices := GameData.roll_perk_choices(3)
	if choices.is_empty():
		_unlock_exit_gate()
	else:
		show_tactical_banner("区域肃清！护甲与弹药已补满 — 请在前方选择一项战术改装芯片", Color(0.28, 1.0, 0.62), 3.8)
		perk_pedestal = ArenaBuilder.build_perk_reward_pedestal(
			_room_refs["root"],
			_room_refs["reward_anchor"],
			choices,
			Callable(self, "_on_perk_selected")
		)

func _on_perk_selected(perk_id: String) -> void:
	AudioManager.play_2d("ui_upgrade", 0.5, 1.05)
	GameData.add_perk(perk_id)
	player.reload_all_weapons_full()
	if is_instance_valid(perk_pedestal):
		perk_pedestal.queue_free()
		perk_pedestal = null
	_unlock_exit_gate()

func _unlock_exit_gate() -> void:
	_gate_unlocked = true
	if _room_refs.has("gate_barrier") and is_instance_valid(_room_refs["gate_barrier"]):
		var gb: MeshInstance3D = _room_refs["gate_barrier"]
		gb.material_override = MaterialFactory.mat_energy_shield(Color(0.18, 0.98, 0.55, 0.42))
	if _room_refs.has("gate_label") and is_instance_valid(_room_refs["gate_label"]):
		var gl: Label3D = _room_refs["gate_label"]
		gl.text = "气闸门已解锁 — 走入传送门或点击下方按钮突入下一区"
		gl.modulate = Color(0.28, 1.0, 0.62)
	if _room_refs.has("gate_frame") and is_instance_valid(_room_refs["gate_frame"]):
		HoloUI.make_button(
			_room_refs["gate_frame"],
			Vector2(2.2, 0.34),
			Vector3(0, 1.45, 0.14),
			"▶ 突入下一区域 [BREACH SECTOR %d/%d]" % [GameData.current_room_index + 1, GameData.TOTAL_ROOMS_PER_RUN],
			Callable(self, "advance_to_next_room"),
			Color(0.22, 0.98, 0.58),
			26
		)

func _on_player_died() -> void:
	if not GameData.in_run:
		GameData.recalculate_player_max_stats(true)
		return
	GameData.finish_run(false)
	# Clear remaining enemy projectiles & freeze hostiles
	for p in get_tree().get_nodes_in_group("enemy_projectiles"):
		if is_instance_valid(p):
			p.queue_free()
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.set_physics_process(false)
	_show_run_debrief(false)

func _show_run_debrief(victory: bool) -> void:
	if is_instance_valid(debrief_panel):
		debrief_panel.queue_free()

	var cam := player.xr_camera
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	var pos := cam.global_position + fwd * 1.65 + Vector3(0, -0.05, 0)

	var accent := Color(0.24, 0.98, 0.58) if victory else Color(1.0, 0.32, 0.24)
	debrief_panel = HoloUI.make_panel_frame(stage_container, Vector2(1.78, 1.16), pos, accent, 0.95)
	debrief_panel.look_at_from_position(pos, cam.global_position, Vector3.UP)
	debrief_panel.rotate_object_local(Vector3.UP, PI)

	var title := "★ 神盾协议执行成功 — 反应堆核心已夺回！ ★" if victory else "✖ 特工生命体征中断 — 突入行动失败 ✖"
	HoloUI.make_label(debrief_panel, title, Vector3(0, 0.40, 0.016), 28, accent, 1.66, HORIZONTAL_ALIGNMENT_CENTER, 0.00155)

	var summary := "推进区域: %d / %d   |   行动难度: %s\n歼灭敌军: %d   |   弱点爆头: %d   |   行动评分: %d\n本局回收神盾核心: +%d CORES (当前总计: %d)" % [
		GameData.current_room_index,
		GameData.TOTAL_ROOMS_PER_RUN,
		GameData.get_difficulty_name(),
		GameData.run_kills,
		GameData.run_headshots,
		GameData.run_score,
		GameData.run_cores_earned,
		GameData.aegis_cores
	]
	HoloUI.make_label(debrief_panel, summary, Vector3(0, 0.06, 0.016), 23, Color(0.92, 0.96, 1.0), 1.64, HORIZONTAL_ALIGNMENT_CENTER, 0.0015)

	HoloUI.make_button(debrief_panel, Vector2(0.74, 0.17), Vector3(-0.42, -0.35, 0.016), "返回基地升级 [HUB]", Callable(self, "return_to_hub"), Color(0.25, 0.88, 1.0), 23, 0.0015)
	HoloUI.make_button(debrief_panel, Vector2(0.74, 0.17), Vector3(0.42, -0.35, 0.016), "再次立即突入 [RETRY]", Callable(self, "start_breach_run"), Color(0.24, 0.96, 0.58), 23, 0.0015)

	if not player.is_xr_active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _clear_stage() -> void:
	VFXPool.clear_all_active()
	_hub_refs.clear()
	_room_refs.clear()
	debrief_panel = null
	perk_pedestal = null
	for child in stage_container.get_children():
		child.queue_free()
