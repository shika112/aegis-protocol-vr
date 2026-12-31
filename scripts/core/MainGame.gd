extends Node3D
## Master Game Director (v2.0) orchestrating Hub Facility, 9-Floor Slay-the-Spire Branching Campaign,
## Combat & Elite Arenas (5 Terrains, 8 Enemy Archetypes, Dual Final Bosses),
## Black Market Shop, Safe-Room Campfire, 8 Interactive Random Events, and Palm-Up / Table 3D Map Navigation.

var player: VRPlayerRig
var stage_container: Node3D
var debrief_panel: Node3D = null
var perk_pedestal: Node3D = null
var exit_map_table: PalmMapHUD = null

var _hub_refs: Dictionary = {}
var _room_refs: Dictionary = {}
var _alive_enemies: int = 0
var _gate_unlocked: bool = false
var _transition_lock: bool = false
var _current_node_is_elite: bool = false
var _event_ambush_active: bool = false

# Black Market Shop session state
var _shop_items: Array[Dictionary] = []
var _shop_reroll_count: int = 0
var _shop_heal_bought: bool = false
var _shop_armor_bought: bool = false

# World-space non-intrusive tactical notification banner
var _banner_root: Node3D
var _banner_label: Label3D
var _banner_timer: float = 0.0

# v2.1 [PERF] logger (debug / --perf-log only)
var _perf_enabled: bool = OS.is_debug_build() or "--perf-log" in OS.get_cmdline_user_args()
var _perf_samples: Array[float] = []
var _perf_timer: float = 0.0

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
	HoloUI.set_label_text(_banner_label, text)
	_banner_label.modulate = col
	_banner_timer = duration
	_banner_root.visible = true
	var cam := player.xr_camera
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	_banner_root.global_position = cam.global_position + fwd * 2.8 + Vector3(0, 0.80, 0)

func _process(delta: float) -> void:
	_perf_tick(delta)
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_root.visible = false
		else:
			_banner_label.modulate.a = clampf(_banner_timer / 0.5, 0.0, 1.0)

	# Physical walk-through of unlocked North Exit Breach Gate auto-advances along default branch!
	if GameData.in_run and _gate_unlocked and not _transition_lock and _room_refs.has("gate_frame"):
		var gf: Node3D = _room_refs["gate_frame"]
		if is_instance_valid(gf):
			var p_pos := player.xr_camera.global_position
			if Vector2(p_pos.x - gf.global_position.x, p_pos.z - gf.global_position.z).length() < 1.55:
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
				start_breach_run_at_room(4)
			KEY_F4:
				start_breach_run_at_room(GameData.TOTAL_ROOMS_PER_RUN)

# === HUB FACILITY MANAGEMENT ===

func return_to_hub() -> void:
	_transition_lock = true
	GameData.in_run = false
	GameData.is_room_combat_active = false
	GameData.recalculate_player_max_stats(true)
	_clear_stage()

	_hub_refs = ArenaBuilder.build_hub_facility(stage_container, self)
	player.reload_all_weapons_full()
	player.equip_slot(false)
	player.teleport_player_to(_hub_refs["spawn_pos"], _hub_refs["spawn_yaw"])

	_refresh_hub_ui()
	show_tactical_banner("神盾地下整备基地 | 左侧选枪升级 · 中央设坐姿/站姿与开启分支星图 · 右侧靶场试射", Color(0.32, 0.94, 1.0), 4.2)
	_transition_lock = false

func _refresh_hub_ui() -> void:
	if _hub_refs.is_empty() or not is_instance_valid(_hub_refs.get("root")):
		return

	var wspec: Dictionary = GameData.WEAPONS[GameData.selected_primary_id]
	var brief_lbl: Label3D = _hub_refs["briefing_lbl"]
	HoloUI.set_label_text(brief_lbl, "当前主武器: %s (弹匣 %d发)  |  右胸快拔配枪: P-226 哨兵\n生涯突入: %d 次  |  通关: %d 次  |  最高战绩: %d 分  |  最高连杀: %d" % [
		str(wspec["name"]),
		GameData.get_effective_mag_size(GameData.selected_primary_id),
		GameData.total_runs,
		GameData.victories,
		GameData.best_score,
		GameData.best_combo
	])

	HoloUI.set_button_text(_hub_refs["diff_btn"], "行动难度: " + GameData.get_difficulty_name())
	var r_mode := str(GameData.settings.get("reload_mode", "realistic"))
	HoloUI.set_button_text(_hub_refs["reload_btn"], "换弹模式: " + ("拟真手动抓匣" if r_mode == "realistic" else "一键战术快换"))
	if _hub_refs.has("stance_btn"):
		var st_txt := "坐姿游玩 (一键蹲伏开启)" if player.is_seated_mode() else "站立游玩 (1:1 真实空间)"
		HoloUI.set_button_text(_hub_refs["stance_btn"], "游玩姿态: " + st_txt)
	if _hub_refs.has("res_btn"):
		HoloUI.set_button_text(_hub_refs["res_btn"], "VR 画质: " + player.get_render_scale_label())

	HoloUI.set_label_text(_hub_refs["wpn_status_lbl"], str(wspec["desc"]))

	var wpn_btns: Dictionary = _hub_refs["wpn_btns"]
	for wid in wpn_btns.keys():
		var prefix := "★ [已装备] " if wid == GameData.selected_primary_id else "装备 "
		HoloUI.set_button_text(wpn_btns[wid], prefix + str(GameData.WEAPONS[wid]["name"]))

	HoloUI.set_label_text(_hub_refs["cores_lbl"], "可用神盾核心 (AEGIS CORES): %d" % GameData.aegis_cores)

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

func _hub_toggle_stance_mode() -> void:
	player.toggle_stance_mode()
	_refresh_hub_ui()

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
	HoloUI.set_label_text(_hub_refs["range_stats_lbl"], "命中总数: %d  |  精准爆头: %d (%d%%)\n最近单发伤害: %d  |  累计总输出: %d" % [
		GameData.range_hits,
		GameData.range_headshots,
		hs_rate,
		int(round(GameData.range_last_damage)),
		int(round(GameData.range_total_damage))
	])

# ==============================================================================
# SLAY-THE-SPIRE 9-FLOOR BRANCHING CAMPAIGN FLOW
# ==============================================================================

func start_breach_run() -> void:
	GameData.start_new_run()
	GameData.map_graph = BranchingMapGenerator.generate_campaign_map()
	player.reload_all_weapons_full()
	player.equip_slot(false)
	# Enter central Floor 0 node and let player branch across all 9 floors from there!
	var start_floor: Array = GameData.map_graph[0]
	var start_node: Dictionary = start_floor[mini(1, start_floor.size() - 1)]
	travel_to_map_node(str(start_node["id"]))

func start_breach_run_at_room(room_idx: int, force_type: String = "", force_boss_kind: String = "") -> void:
	GameData.start_new_run()
	GameData.map_graph = BranchingMapGenerator.generate_campaign_map()
	var clamped_f := clampi(room_idx - 1, 0, GameData.map_graph.size() - 1)
	var floor_arr: Array = GameData.map_graph[clamped_f]
	var chosen_node: Dictionary = floor_arr[0]
	if not force_type.is_empty():
		chosen_node["type"] = force_type
	if not force_boss_kind.is_empty():
		chosen_node["boss_kind"] = force_boss_kind
	player.reload_all_weapons_full()
	player.equip_slot(false)
	travel_to_map_node(str(chosen_node["id"]))

## Validates & executes travel to a connected branching map node (via Palm-Up 3D Map or Room-Exit Map Table)
func travel_to_map_node(node_id: String) -> bool:
	if _transition_lock or GameData.is_room_combat_active:
		return false
	var node_data := BranchingMapGenerator.find_node(GameData.map_graph, node_id)
	if node_data.is_empty():
		return false

	# If player is already on a node, ensure target is a valid connected forward branch (unless jumping via debug/start)
	if not GameData.current_map_node_id.is_empty():
		var avail := BranchingMapGenerator.get_available_next_node_ids(GameData.map_graph, GameData.current_map_node_id)
		if not avail.is_empty() and not avail.has(node_id):
			return false

	_transition_lock = true
	GameData.current_map_node_id = node_id
	if not GameData.visited_map_node_ids.has(node_id):
		GameData.visited_map_node_ids.append(node_id)
	GameData.current_room_index = int(node_data["floor"]) + 1
	GameData.current_sector = int(node_data.get("sector", 1))
	GameData.on_room_entered()
	GameData.stats_changed.emit()
	GameData.map_updated.emit()

	var ntype := str(node_data["type"])
	match ntype:
		"SHOP":
			_load_shop_encounter()
		"CAMPFIRE":
			_load_campfire_encounter()
		"EVENT":
			_load_event_encounter()
		_:
			_load_combat_encounter(GameData.current_room_index, node_data)

	_transition_lock = false
	return true

## Fallback linear/default branch advance when walking physically through the North Exit Breach Gate
func advance_to_next_room() -> void:
	if _transition_lock or GameData.is_room_combat_active:
		return
	var avail := BranchingMapGenerator.get_available_next_node_ids(GameData.map_graph, GameData.current_map_node_id)
	if not avail.is_empty():
		travel_to_map_node(avail[0])
		return

	_transition_lock = true
	var next_idx := GameData.current_room_index + 1
	if next_idx > GameData.TOTAL_ROOMS_PER_RUN:
		_show_run_debrief(true)
		_transition_lock = false
		return
	GameData.current_room_index = next_idx
	_load_combat_encounter(next_idx, {})
	_transition_lock = false

# ==============================================================================
# 1. COMBAT, ELITE & DUAL-BOSS ENCOUNTERS
# ==============================================================================

func _load_combat_encounter(room_idx: int, node_data: Dictionary) -> void:
	_clear_stage()
	_gate_unlocked = false
	_alive_enemies = 0
	_event_ambush_active = false
	GameData.is_room_combat_active = true

	_room_refs = ArenaBuilder.build_combat_room(stage_container, room_idx, node_data)
	_current_node_is_elite = bool(_room_refs.get("is_elite", false))
	player.teleport_player_to(_room_refs["spawn_pos"], _room_refs["spawn_yaw"])

	var room_root: Node3D = _room_refs["root"]
	var covers: Array[Vector3] = _room_refs["cover_points"]
	var spawns: Array[Dictionary] = _room_refs["enemy_spawns"]
	var hp_scale := 1.0 + float(room_idx - 1) * 0.11

	var strongest_enemy: TacticalEnemy = null
	for sp in spawns:
		var etype := str(sp["type"])
		var epos: Vector3 = sp["pos"]
		if etype == "boss":
			var b_kind := str(sp.get("boss_kind", _room_refs.get("boss_kind", "titan_mech")))
			if b_kind == "valkyrie_gunship":
				var gunship := BossValkyrieGunship.new()
				room_root.add_child(gunship)
				gunship.setup_boss(epos, player)
				gunship.boss_defeated.connect(_on_boss_defeated)
			else:
				var mech := BossTitanMech.new()
				room_root.add_child(mech)
				mech.setup_boss(epos, player)
				mech.boss_defeated.connect(_on_boss_defeated)
			_alive_enemies += 1
		else:
			var enemy := TacticalEnemy.new()
			room_root.add_child(enemy)
			enemy.setup_enemy(etype, epos, player, covers, hp_scale)
			enemy.defeated.connect(_on_regular_enemy_defeated)
			_alive_enemies += 1
			if strongest_enemy == null or enemy.max_hp > strongest_enemy.max_hp:
				strongest_enemy = enemy

	# Universal Bounty Scanner (#48 uni_bounty_scanner): mark strongest hostile in room!
	if GameData.has_relic("uni_bounty_scanner") and is_instance_valid(strongest_enemy):
		strongest_enemy.mark_as_bounty_target()

	AudioManager.pulse_combat_intensity()
	if bool(_room_refs["is_boss"]):
		var b_name := "VALKYRIE-X 苍穹女武神浮空战机 — 击毁双侧矢量引擎迫降并轰击机腹核心！" if str(_room_refs.get("boss_kind")) == "valkyrie_gunship" else "TITAN-09 审判者重装机甲 — 击毁双肩发生器并轰击胸口暴露核心！"
		show_tactical_banner("⚠ 终极首领决战 | " + b_name, Color(1.0, 0.36, 0.22), 4.8)
	else:
		show_tactical_banner("第 %d/%d 层 | %s — 敌军: %d" % [
			room_idx, GameData.TOTAL_ROOMS_PER_RUN, str(_room_refs["sector_title"]), _alive_enemies
		], Color(0.88, 0.45, 1.0) if _current_node_is_elite else Color(0.32, 0.95, 1.0), 3.4)

func _on_regular_enemy_defeated(_enemy: TacticalEnemy, _was_hs: bool) -> void:
	_alive_enemies = maxi(0, _alive_enemies - 1)
	if _alive_enemies == 0 and GameData.in_run and GameData.hp > 0.0:
		if _event_ambush_active:
			_on_event_ambush_victory()
		else:
			_handle_room_cleared()

func _on_boss_defeated() -> void:
	_alive_enemies = 0
	if GameData.in_run and GameData.hp > 0.0:
		AudioManager.play_2d("room_clear", 1.5, 1.0)
		GameData.on_room_cleared(true)
		GameData.finish_run(true)
		_show_run_debrief(true)

func _handle_room_cleared() -> void:
	AudioManager.play_2d("room_clear", 1.0, 1.0)
	GameData.on_room_cleared(_current_node_is_elite)
	player.reload_all_weapons_full()

	var choices := GameData.roll_perk_choices(-1, _current_node_is_elite)
	if choices.is_empty():
		_unlock_exit_and_spawn_map_table()
	else:
		show_tactical_banner("区域肃清！信用点 +₵ 已入账 — 请装载一件战术藏品，随后左手翻掌查看星图", Color(0.28, 1.0, 0.62), 4.0)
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
	_unlock_exit_and_spawn_map_table()

# ==============================================================================
# 2. BLACK MARKET SHOP ENCOUNTER
# ==============================================================================

func _load_shop_encounter() -> void:
	_clear_stage()
	GameData.is_room_combat_active = false
	_shop_reroll_count = 0
	_shop_heal_bought = false
	_shop_armor_bought = false
	if GameData.has_relic("uni_blackmarket_vip"):
		GameData.run_credits += 40
		GameData.stats_changed.emit()

	_roll_shop_inventory()
	_room_refs = ArenaBuilder.build_shop_room(stage_container, self, _shop_items, _get_shop_reroll_cost())
	player.reload_all_weapons_full()
	player.teleport_player_to(_room_refs["spawn_pos"], _room_refs["spawn_yaw"])
	_refresh_shop_ui()
	_unlock_exit_and_spawn_map_table()
	show_tactical_banner("🛒 暗网黑市军火店 | 选购专属战术藏品与后勤强化，随时翻开左手星图跃迁下一层", Color(1.0, 0.80, 0.22), 4.2)

func _roll_shop_inventory() -> void:
	_shop_items.clear()
	var vip := GameData.has_relic("uni_blackmarket_vip")
	var picks := GameData.roll_perk_choices(4, false)
	var high_pick := GameData.roll_perk_choices(1, true, "", "RARE")
	if not high_pick.is_empty() and not picks.has(high_pick[0]):
		picks.append(high_pick[0])
	else:
		var extra := GameData.roll_perk_choices(5, true)
		for eid in extra:
			if not picks.has(eid) and picks.size() < 5:
				picks.append(eid)

	var sale_idx := randi_range(0, maxi(0, picks.size() - 1))
	for i in range(picks.size()):
		var rid := picks[i]
		var is_sale := (i == sale_idx)
		_shop_items.append({
			"id": rid,
			"sale": is_sale,
			"price": RelicCatalog.get_shop_price(rid, vip, is_sale),
			"sold": false
		})

func _get_shop_reroll_cost() -> int:
	if GameData.has_relic("uni_blackmarket_vip") and _shop_reroll_count == 0:
		return 0
	return 30 + _shop_reroll_count * 20

func _refresh_shop_ui() -> void:
	if _room_refs.is_empty() or str(_room_refs.get("room_kind")) != "SHOP":
		return
	var vip := GameData.has_relic("uni_blackmarket_vip")
	HoloUI.set_label_text(_room_refs["credits_lbl"], "🛒 暗网黑市 | 可用战术信用点: ₵%d %s" % [
		GameData.run_credits, "(VIP 75折特权已激活)" if vip else ""
	])
	var btns: Array = _room_refs["item_btns"]
	for i in range(mini(btns.size(), _shop_items.size())):
		var entry: Dictionary = _shop_items[i]
		var btn: Area3D = btns[i]["btn"]
		if bool(entry["sold"]) or GameData.has_relic(str(entry["id"])):
			HoloUI.set_button_text(btn, "✓ 已购入装载 [SOLD]")
		else:
			HoloUI.set_button_text(btn, "购买装载 [-₵%d]" % int(entry["price"]))

	var heal_cost := 28 if vip else 38
	var ar_cost := 42 if vip else 55
	HoloUI.set_button_text(_room_refs["heal_btn"], "✓ 纳米修复完成" if _shop_heal_bought else ("纳米紧急修复 +45 HP [-₵%d]" % heal_cost))
	HoloUI.set_button_text(_room_refs["armor_btn"], "✓ 插板扩容完成" if _shop_armor_bought else ("外骨骼最大护甲 +20 [-₵%d]" % ar_cost))
	HoloUI.set_button_text(_room_refs["reroll_btn"], "刷新黑市货架 [-₵%d]" % _get_shop_reroll_cost())
	GameData.map_updated.emit()

func _shop_buy_relic(idx: int) -> void:
	if idx < 0 or idx >= _shop_items.size():
		return
	var entry: Dictionary = _shop_items[idx]
	var rid := str(entry["id"])
	var price := int(entry["price"])
	if bool(entry["sold"]) or GameData.has_relic(rid) or GameData.run_credits < price:
		AudioManager.play_2d("dry_fire", 0.0, 0.85)
		return
	GameData.run_credits -= price
	entry["sold"] = true
	AudioManager.play_2d("ui_upgrade", 0.5, 1.08)
	GameData.add_perk(rid)
	player.reload_all_weapons_full()
	_refresh_shop_ui()

func _shop_buy_service(kind: String) -> void:
	var vip := GameData.has_relic("uni_blackmarket_vip")
	if kind == "heal":
		var cost := 28 if vip else 38
		if _shop_heal_bought or GameData.run_credits < cost:
			AudioManager.play_2d("dry_fire", 0.0, 0.85)
			return
		GameData.run_credits -= cost
		_shop_heal_bought = true
		GameData.hp = minf(GameData.max_hp, GameData.hp + 45.0)
		GameData.stats_changed.emit()
		AudioManager.play_2d("ui_upgrade", 0.5, 1.05)
	elif kind == "max_armor":
		var cost := 42 if vip else 55
		if _shop_armor_bought or GameData.run_credits < cost:
			AudioManager.play_2d("dry_fire", 0.0, 0.85)
			return
		GameData.run_credits -= cost
		_shop_armor_bought = true
		GameData.run_bonus_max_armor += 20.0
		GameData.recalculate_player_max_stats(false)
		GameData.armor = GameData.max_armor
		GameData.stats_changed.emit()
		AudioManager.play_2d("ui_upgrade", 0.5, 1.05)
	_refresh_shop_ui()

func _shop_reroll() -> void:
	var cost := _get_shop_reroll_cost()
	if GameData.run_credits < cost:
		AudioManager.play_2d("dry_fire", 0.0, 0.85)
		return
	GameData.run_credits -= cost
	_shop_reroll_count += 1
	var p_pos := player.global_position
	_clear_stage()
	_roll_shop_inventory()
	_room_refs = ArenaBuilder.build_shop_room(stage_container, self, _shop_items, _get_shop_reroll_cost())
	player.global_position = p_pos
	_refresh_shop_ui()
	_unlock_exit_and_spawn_map_table()
	AudioManager.play_2d("ui_upgrade", 0.0, 1.15)

# ==============================================================================
# 3. SAFE-ROOM CAMPFIRE ENCOUNTER
# ==============================================================================

func _load_campfire_encounter() -> void:
	_clear_stage()
	GameData.is_room_combat_active = false
	_room_refs = ArenaBuilder.build_campfire_room(stage_container, self)
	player.reload_all_weapons_full()
	player.teleport_player_to(_room_refs["spawn_pos"], _room_refs["spawn_yaw"])
	show_tactical_banner("🔥 安全屋战术篝火 | 请选择【纳米休整】【武器精校】或【芯片升华】", Color(0.28, 1.0, 0.65), 4.0)

func _on_campfire_choice(action: String) -> void:
	if _room_refs.has("panel") and is_instance_valid(_room_refs["panel"]):
		(_room_refs["panel"] as Node3D).queue_free()
	AudioManager.play_2d("ui_upgrade", 0.8, 1.08)

	match action:
		"rest":
			GameData.hp = minf(GameData.max_hp, GameData.hp + GameData.max_hp * 0.45)
			GameData.armor = GameData.max_armor
			GameData.add_overcharge_armor(25.0)
			GameData.stats_changed.emit()
			show_tactical_banner("🔥 纳米休整完成：生命大幅恢复并获得 +25 过载护甲！请翻开左手星图继续推进", Color(0.25, 1.0, 0.62), 3.8)
			_unlock_exit_and_spawn_map_table()
		"calibrate":
			GameData.run_weapon_calibrate_level += 1
			player.reload_all_weapons_full()
			GameData.stats_changed.emit()
			show_tactical_banner("🔧 武器精校 Lv.%d 完成：伤害 +18%% & 弹匣扩容 +20%%！请翻开左手星图继续推进" % GameData.run_weapon_calibrate_level, Color(0.28, 0.92, 1.0), 3.8)
			_unlock_exit_and_spawn_map_table()
		"transmute":
			_execute_relic_transmute(false)

func _execute_relic_transmute(high_tier_guarantee: bool) -> void:
	var lowest_id := ""
	var lowest_rank := 99
	for rid in GameData.active_perks.keys():
		if RelicCatalog.RELICS.has(rid):
			var r_rank := RelicCatalog._rarity_rank(str(RelicCatalog.RELICS[rid]["rarity"]))
			if r_rank < lowest_rank:
				lowest_rank = r_rank
				lowest_id = str(rid)

	var target_min_rar := "EPIC" if high_tier_guarantee else "RARE"
	if not lowest_id.is_empty():
		GameData.active_perks.erase(lowest_id)
		if lowest_rank >= 2:
			target_min_rar = "LEGENDARY"
		elif lowest_rank == 1:
			target_min_rar = "EPIC"
		GameData.perks_changed.emit()
	elif high_tier_guarantee:
		GameData.hp = maxf(5.0, GameData.hp - 18.0)
		GameData.stats_changed.emit()
	else:
		target_min_rar = "COMMON"

	var choices := GameData.roll_perk_choices(3, true, "", target_min_rar)
	if choices.is_empty():
		_unlock_exit_and_spawn_map_table()
	else:
		perk_pedestal = ArenaBuilder.build_perk_reward_pedestal(
			_room_refs["root"],
			Vector3(0, 0, -2.5),
			choices,
			Callable(self, "_on_perk_selected")
		)

# ==============================================================================
# 4. QUANTUM ANOMALY RANDOM EVENT ENCOUNTER (8 EVENTS)
# ==============================================================================

func _load_event_encounter() -> void:
	_clear_stage()
	GameData.is_room_combat_active = false
	_event_ambush_active = false
	var ev_idx := randi_range(0, RelicCatalog.EVENTS.size() - 1)
	var ev_def: Dictionary = RelicCatalog.EVENTS[ev_idx]
	_room_refs = ArenaBuilder.build_event_room(stage_container, self, ev_def)
	player.reload_all_weapons_full()
	player.teleport_player_to(_room_refs["spawn_pos"], _room_refs["spawn_yaw"])
	show_tactical_banner("❓ 遭遇未知异常事件 | " + str(ev_def["title"]), Color(0.62, 0.78, 1.0), 3.8)

func _on_event_choice(action: String) -> void:
	if _room_refs.has("event_panel") and is_instance_valid(_room_refs["event_panel"]):
		(_room_refs["event_panel"] as Node3D).queue_free()
	AudioManager.play_2d("ui_upgrade", 0.5, 1.05)

	var spawn_draft_choices: Array[String] = []

	match action:
		"hp_for_epic":
			GameData.hp = maxf(4.0, GameData.hp - 22.0)
			spawn_draft_choices = GameData.roll_perk_choices(3, true, "", "EPIC")
		"heal_and_credits":
			GameData.hp = minf(GameData.max_hp, GameData.hp + 35.0)
			GameData.run_credits += 40
		"gain_80_credits":
			GameData.run_credits += 80
		"primary_pool_draft":
			GameData.hp = maxf(4.0, GameData.hp - 12.0)
			spawn_draft_choices = GameData.roll_perk_choices(3, true, GameData.selected_primary_id, "RARE")
		"grenade_cap_and_credits":
			GameData.run_bonus_grenades += 1
			GameData.run_credits += 60
			GameData.recalculate_player_max_stats(false)
			GameData.grenades = GameData.max_grenades
		"meta_cores_gift":
			GameData.hp = minf(GameData.max_hp, GameData.hp + 25.0)
			GameData.aegis_cores += 35
			GameData.run_cores_earned += 35
			GameData.save_game()
		"buy_rare_box":
			if GameData.run_credits >= 50:
				GameData.run_credits -= 50
			else:
				GameData.hp = maxf(4.0, GameData.hp - 15.0)
			spawn_draft_choices = GameData.roll_perk_choices(3, false, "", "RARE")
		"gamble_legendary":
			if GameData.run_credits >= 85:
				GameData.run_credits -= 85
			else:
				GameData.run_credits = 0
				GameData.hp = maxf(4.0, GameData.hp - 18.0)
			var min_r := "LEGENDARY" if randf() < 0.65 else "COMMON"
			spawn_draft_choices = GameData.roll_perk_choices(3, true, "", min_r)
		"hack_terminal":
			if randf() < 0.60:
				GameData.run_credits += 100
				show_tactical_banner("💻 骇入成功！窃取暗网资金 +₵100！", Color(0.28, 1.0, 0.65), 3.4)
			else:
				GameData.hp = maxf(4.0, GameData.hp - 16.0)
				show_tactical_banner("⚡ 防火墙反击！承受 16 点电击伤害", Color(1.0, 0.38, 0.25), 3.4)
		"maxhp_for_epic":
			GameData.run_bonus_max_hp -= 15.0
			GameData.run_credits += 55
			GameData.recalculate_player_max_stats(false)
			spawn_draft_choices = GameData.roll_perk_choices(3, true, "", "EPIC")
		"sidearm_pool_draft":
			spawn_draft_choices = GameData.roll_perk_choices(3, false, "sidearm_grenade", "")
		"safe_bypass":
			GameData.hp = minf(GameData.max_hp, GameData.hp + 28.0)
			GameData.armor = GameData.max_armor
		"berserk_two_relics":
			GameData.run_bonus_max_armor -= GameData.max_armor * 0.45
			GameData.recalculate_player_max_stats(false)
			var instant_rare := GameData.roll_perk_choices(1, false, "", "RARE")
			if not instant_rare.is_empty():
				GameData.add_perk(instant_rare[0])
			spawn_draft_choices = GameData.roll_perk_choices(3, true, "", "EPIC")
		"fortress_armor":
			GameData.run_bonus_max_armor += 45.0
			GameData.run_bonus_max_hp += 20.0
			GameData.recalculate_player_max_stats(true)
		"gain_70_credits":
			GameData.run_credits += 70
		"transmute_relic_up":
			_execute_relic_transmute(true)
			return
		"forge_legendary":
			if GameData.run_credits >= 120:
				GameData.run_credits -= 120
			else:
				var deficit := 120 - GameData.run_credits
				GameData.run_credits = 0
				GameData.hp = maxf(4.0, GameData.hp - float(deficit) * 0.25)
			spawn_draft_choices = GameData.roll_perk_choices(3, true, "", "LEGENDARY")
		"coolant_extract":
			GameData.run_credits += 50
			GameData.hp = minf(GameData.max_hp, GameData.hp + 20.0)
		"ambush_elite_fight":
			_start_event_elite_ambush()
			return
		"stealth_loot":
			GameData.run_credits += 40
			spawn_draft_choices = GameData.roll_perk_choices(3, false)
		"neural_calibrate":
			GameData.hp = maxf(4.0, GameData.hp - 15.0)
			GameData.run_weapon_calibrate_level += 1
			player.reload_all_weapons_full()
			spawn_draft_choices = GameData.roll_perk_choices(3, false, "", "RARE")
		"standard_supply":
			GameData.hp = minf(GameData.max_hp, GameData.hp + 20.0)
			GameData.run_credits += 35
			spawn_draft_choices = GameData.roll_perk_choices(3, false)

	GameData.stats_changed.emit()
	GameData.map_updated.emit()

	if not spawn_draft_choices.is_empty():
		perk_pedestal = ArenaBuilder.build_perk_reward_pedestal(
			_room_refs["root"],
			_room_refs.get("reward_anchor", Vector3(0, 0, -3.5)),
			spawn_draft_choices,
			Callable(self, "_on_perk_selected")
		)
	else:
		_unlock_exit_and_spawn_map_table()

func _start_event_elite_ambush() -> void:
	_event_ambush_active = true
	GameData.is_room_combat_active = true
	_alive_enemies = 1
	var warden := TacticalEnemy.new()
	(_room_refs["root"] as Node3D).add_child(warden)
	warden.setup_enemy("elite_warden", Vector3(0, 0, -5.8), player, _room_refs.get("cover_points", []), 0.85)
	warden.defeated.connect(_on_regular_enemy_defeated)
	AudioManager.pulse_combat_intensity()
	show_tactical_banner("⚠ 黄金精英典狱长已苏醒！将其击败夺取高阶传说战利品！", Color(1.0, 0.36, 0.22), 3.6)

func _on_event_ambush_victory() -> void:
	_event_ambush_active = false
	GameData.is_room_combat_active = false
	AudioManager.play_2d("room_clear", 1.2, 1.0)
	GameData.run_credits += 110
	GameData.stats_changed.emit()
	player.reload_all_weapons_full()
	var choices := GameData.roll_perk_choices(-1, true, "", "EPIC")
	perk_pedestal = ArenaBuilder.build_perk_reward_pedestal(
		_room_refs["root"],
		_room_refs.get("reward_anchor", Vector3(0, 0, -3.5)),
		choices,
		Callable(self, "_on_perk_selected")
	)

# ==============================================================================
# EXIT UNLOCK & HOLOGRAPHIC BRANCHING MAP TABLE
# ==============================================================================

func _unlock_exit_and_spawn_map_table() -> void:
	_gate_unlocked = true
	GameData.is_room_combat_active = false
	GameData.map_updated.emit()

	if _room_refs.has("gate_barrier") and is_instance_valid(_room_refs["gate_barrier"]):
		var gb: MeshInstance3D = _room_refs["gate_barrier"]
		gb.material_override = MaterialFactory.mat_energy_shield(Color(0.18, 0.98, 0.55, 0.42))
	if _room_refs.has("gate_label") and is_instance_valid(_room_refs["gate_label"]):
		var gl: Label3D = _room_refs["gate_label"]
		HoloUI.set_label_text(gl, "星图跃迁已就绪 — 左手【翻转手心向上】或点击前方星图台选择下一节点")
		gl.modulate = Color(0.28, 1.0, 0.62)

	if not is_instance_valid(exit_map_table) and _room_refs.has("root") and is_instance_valid(_room_refs["root"]):
		var anchor: Vector3 = _room_refs.get("map_table_anchor", Vector3(0, 0, -6.5))
		exit_map_table = ArenaBuilder.build_exit_map_table(_room_refs["root"], anchor, Callable(self, "travel_to_map_node"))
	elif is_instance_valid(exit_map_table):
		exit_map_table.rebuild_graph_visuals()

func _on_player_died() -> void:
	if not GameData.in_run:
		GameData.recalculate_player_max_stats(true)
		return
	GameData.finish_run(false)
	for p in VFXPool.get_active_enemy_bolts():
		if is_instance_valid(p):
			p.queue_free()
	for e in GameData.active_enemies.duplicate():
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
	debrief_panel = HoloUI.make_panel_frame(stage_container, Vector2(1.84, 1.20), pos, accent, 0.95)
	debrief_panel.look_at_from_position(pos, cam.global_position, Vector3.UP)
	debrief_panel.rotate_object_local(Vector3.UP, PI)

	var title := "★ 神盾协议执行成功 — 聚变核心已彻底夺回！ ★" if victory else "✖ 特工生命体征中断 — 突入行动失败 ✖"
	HoloUI.make_label(debrief_panel, title, Vector3(0, 0.42, 0.016), 28, accent, 1.72, HORIZONTAL_ALIGNMENT_CENTER, 0.00155)

	var summary := "星图推进: 第 %d / %d 层   |   装载藏品: %d 件   |   难度: %s\n歼灭敌军: %d   |   弱点爆头: %d   |   行动总评: %d\n本局回收神盾核心: +%d CORES (当前库存: %d)" % [
		GameData.current_room_index,
		GameData.TOTAL_ROOMS_PER_RUN,
		GameData.active_perks.size(),
		GameData.get_difficulty_name(),
		GameData.run_kills,
		GameData.run_headshots,
		GameData.run_score,
		GameData.run_cores_earned,
		GameData.aegis_cores
	]
	HoloUI.make_label(debrief_panel, summary, Vector3(0, 0.07, 0.016), 22, Color(0.92, 0.96, 1.0), 1.70, HORIZONTAL_ALIGNMENT_CENTER, 0.0015)

	HoloUI.make_button(debrief_panel, Vector2(0.76, 0.17), Vector3(-0.43, -0.36, 0.016), "返回基地升级 [HUB]", Callable(self, "return_to_hub"), Color(0.25, 0.88, 1.0), 23, 0.0015)
	HoloUI.make_button(debrief_panel, Vector2(0.76, 0.17), Vector3(0.43, -0.36, 0.016), "再次开启突入 [RETRY]", Callable(self, "start_breach_run"), Color(0.24, 0.96, 0.58), 23, 0.0015)

	if not player.is_xr_active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _clear_stage() -> void:
	VFXPool.clear_all_active()
	GameData.clear_active_enemies()
	_hub_refs.clear()
	_room_refs.clear()
	debrief_panel = null
	perk_pedestal = null
	exit_map_table = null
	for child in stage_container.get_children():
		child.queue_free()

func _perf_tick(delta: float) -> void:
	if not _perf_enabled:
		return
	_perf_samples.append(delta * 1000.0)
	_perf_timer += delta
	if _perf_timer < 2.0 or _perf_samples.is_empty():
		return
	_perf_timer = 0.0
	var sorted := _perf_samples.duplicate()
	sorted.sort()
	var n := sorted.size()
	print("[PERF] frames=%d p50=%.2fms p99=%.2fms max=%.2fms draw_calls=%d" % [n, sorted[n / 2], sorted[mini(n - 1, int(n * 0.99))], sorted[n - 1], int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	_perf_samples.clear()
