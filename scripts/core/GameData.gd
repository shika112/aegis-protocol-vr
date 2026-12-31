extends Node
## Global state, weapon database, 56-relic progression, Slay-the-Spire branching map state,
## tactical credits economy, kill-streak medals, localized enemy chrono-dilation, and VR stance/comfort settings.

signal settings_changed
signal stats_changed
signal perks_changed
signal weapon_unlocked_or_upgraded
signal combat_message(text: String, color: Color)
signal map_updated

const SAVE_PATH := "user://aegis_save_v1.json"

const WEAPONS := {
	"carbine": {
		"id": "carbine",
		"name": "MK-18 先锋突击卡宾",
		"code": "MK-18 VANGUARD",
		"slot": "primary",
		"damage": 27.0,
		"headshot_mult": 2.0,
		"fire_rate": 0.085,
		"automatic": true,
		"mag_size": 30,
		"pellets": 1,
		"spread_deg": 0.85,
		"two_hand_spread_mult": 0.42,
		"recoil_kick": Vector3(0.0, 0.008, 0.036),
		"recoil_pitch": 0.032,
		"recoil_yaw": 0.012,
		"two_hand_recoil_mult": 0.34,
		"shield_mult": 1.15,
		"muzzle_color": Color(1.0, 0.72, 0.25, 1.0),
		"reticle_style": 0,
		"haptic_amp": 0.72,
		"haptic_dur": 0.055,
		"desc": "均衡精准的全自动战术步枪，配备全息视差瞄具与护木激光指示器。"
	},
	"shotgun": {
		"id": "shotgun",
		"name": "SG-9 破门战术霰弹",
		"code": "SG-9 BREACHER",
		"slot": "primary",
		"damage": 16.5,
		"headshot_mult": 1.65,
		"fire_rate": 0.42,
		"automatic": false,
		"mag_size": 8,
		"pellets": 8,
		"spread_deg": 4.3,
		"two_hand_spread_mult": 0.62,
		"recoil_kick": Vector3(0.0, 0.018, 0.068),
		"recoil_pitch": 0.072,
		"recoil_yaw": 0.022,
		"two_hand_recoil_mult": 0.42,
		"shield_mult": 1.85,
		"muzzle_color": Color(1.0, 0.56, 0.18, 1.0),
		"reticle_style": 1,
		"haptic_amp": 1.0,
		"haptic_dur": 0.11,
		"desc": "近距离毁灭性 8 弹丸钨合金喷射，支持双手磁轨独头与音爆破门改装。"
	},
	"smg": {
		"id": "smg",
		"name": "SMG-45 毒蛇冲锋枪",
		"code": "SMG-45 VIPER",
		"slot": "primary",
		"damage": 19.0,
		"headshot_mult": 1.85,
		"fire_rate": 0.058,
		"automatic": true,
		"mag_size": 42,
		"pellets": 1,
		"spread_deg": 1.40,
		"two_hand_spread_mult": 0.46,
		"recoil_kick": Vector3(0.0, 0.005, 0.024),
		"recoil_pitch": 0.020,
		"recoil_yaw": 0.010,
		"two_hand_recoil_mult": 0.36,
		"shield_mult": 1.05,
		"muzzle_color": Color(0.28, 0.88, 1.0, 1.0),
		"reticle_style": 2,
		"haptic_amp": 0.56,
		"haptic_dur": 0.04,
		"desc": "1030 RPM 超高射速脉冲冲锋枪，拥有蜂巢微导与全息浮游分身改装池。"
	},
	"pistol": {
		"id": "pistol",
		"name": "P-226 哨兵战术手枪",
		"code": "P-226 SENTINEL",
		"slot": "sidearm",
		"damage": 36.0,
		"headshot_mult": 2.35,
		"fire_rate": 0.11,
		"automatic": false,
		"mag_size": 15,
		"pellets": 1,
		"spread_deg": 0.60,
		"two_hand_spread_mult": 0.45,
		"recoil_kick": Vector3(0.0, 0.012, 0.030),
		"recoil_pitch": 0.038,
		"recoil_yaw": 0.01,
		"two_hand_recoil_mult": 0.45,
		"shield_mult": 1.15,
		"muzzle_color": Color(1.0, 0.82, 0.35, 1.0),
		"reticle_style": 2,
		"haptic_amp": 0.68,
		"haptic_dur": 0.05,
		"desc": "右胸快拔高威力精密配枪，入套 1.35 秒自动满膛装填，拔枪瞬杀。"
	}
}

# Alias PERKS -> RelicCatalog.RELICS for backward compatibility with existing UI/tests while exposing all 56 relics!
var PERKS: Dictionary:
	get:
		return RelicCatalog.RELICS

const META_UPGRADES := {
	"vital_armor": {
		"id": "vital_armor",
		"name": "纳米复合防弹插板",
		"max_level": 5,
		"base_cost": 45,
		"cost_step": 35,
		"desc": "每级永久提升 +20 最大生命值与 +20 最大战术护甲。"
	},
	"mag_capacity": {
		"id": "mag_capacity",
		"name": "扩容战术弹匣组",
		"max_level": 5,
		"base_cost": 50,
		"cost_step": 40,
		"desc": "每级永久提升所有主副武器 +15% 弹匣容量。"
	},
	"ballistic_comp": {
		"id": "ballistic_comp",
		"name": "精密膛线与制退器",
		"max_level": 5,
		"base_cost": 60,
		"cost_step": 45,
		"desc": "每级永久提升 +10% 基础枪械伤害并降低 8% 后坐力。"
	},
	"field_regen": {
		"id": "field_regen",
		"name": "战地纳米修复协议",
		"max_level": 5,
		"base_cost": 55,
		"cost_step": 40,
		"desc": "每清理一个节点自动回复 +16 生命，护甲脱战回充速度 +22%/级。"
	}
}

var settings := {
	"stance_mode": "standing",     # "standing" | "seated" (Seated adds virtual crouch toggle button & raised chest belt!)
	"dominant_hand": "right",      # "right" | "left"
	"reload_mode": "realistic",    # "realistic" | "quick"
	"move_mode": "smooth_head",    # "smooth_head" | "smooth_hand" | "teleport"
	"turn_mode": "snap_45",        # "snap_45" | "snap_30" | "smooth"
	"comfort_vignette": true,
	"laser_sight": true,
	"difficulty": 1,               # 1: Standard, 2: Veteran, 3: Overkill
	"render_scale": 1.25,          # v2.1 balanced default (was 1.45); foveation on, tiers in VRPlayerRig
	"player_height_offset": 0.0,
	"master_volume": 0.9
}

# v2.1 active-enemy registry
var active_enemies: Array = []
func register_enemy(e: Node) -> void:
	if e != null and not active_enemies.has(e):
		active_enemies.append(e)
func unregister_enemy(e: Node) -> void:
	active_enemies.erase(e)
func clear_active_enemies() -> void:
	active_enemies.clear()

# Persistent progression
var aegis_cores: int = 120
var total_runs: int = 0
var victories: int = 0
var best_score: int = 0
var total_kills: int = 0
var best_combo: int = 0
var selected_primary_id: String = "carbine"
var meta_levels := {
	"vital_armor": 0,
	"mag_capacity": 0,
	"ballistic_comp": 0,
	"field_regen": 0
}

# Current Roguelite Run & Branching Map State
var in_run: bool = false
var is_room_combat_active: bool = false # False when room is cleared / in Shop / Campfire / Event -> enables Palm-Up Map!
var current_sector: int = 1
var current_room_index: int = 0
const TOTAL_ROOMS_PER_RUN := 9 # 9-Floor Branching Spire Campaign (Floors 1..8 branching Combat/Elite/Shop/Campfire/Event -> Floor 9 Boss!)
var map_graph: Array = []      # Array of floors, each floor is Array of node dicts
var current_map_node_id: String = ""
var visited_map_node_ids: Array[String] = []

var run_credits: int = 60
var run_kills: int = 0
var run_headshots: int = 0
var run_score: int = 0
var run_cores_earned: int = 0
var active_perks := {} # relic_id -> stack_count (1)

# Temporary in-run upgrades from Campfire / Events / Relics
var run_bonus_max_hp: float = 0.0
var run_bonus_max_armor: float = 0.0
var run_bonus_grenades: int = 0
var run_weapon_calibrate_level: int = 0 # From Campfire/Event neural calibration

# Live Player Combat Stats
var max_hp: float = 100.0
var hp: float = 100.0
var max_armor: float = 60.0
var armor: float = 60.0
var overcharge_armor: float = 0.0 # Temporary over-shield from Shotgun Breach Momentum / Campfire
var grenades: int = 2
var max_grenades: int = 2
var time_since_hit: float = 10.0

# Dynamic Relic & Combat Runtime Timers / Stacks
var reload_damage_buff_timer: float = 0.0
var stim_buff_timer: float = 0.0
var chrono_graze_timer: float = 0.0
var chrono_graze_cooldown: float = 0.0
var enemy_time_scale: float = 1.0 # 0.40 during Graze Bullet-Time (keeps VR head/hands at 100% 90Hz!)
var phoenix_invuln_timer: float = 0.0
var phoenix_charges: int = 0
var crouch_charge_ready: bool = false
var overlord_stacks: int = 0
var overlord_timer: float = 0.0
var overlord_lightning_accum: float = 0.0
var hand_cannon_buff_timer: float = 0.0
var carnage_auto_shotgun_timer: float = 0.0
var grenade_kill_accum: int = 0
var room_kill_counter: int = 0
var emp_triggers_this_room: int = 0

# Kill-streak combo system
var combo_count: int = 0
var combo_timer: float = 0.0
var _last_emitted_armor_int: int = -1

# Shooting range stats in Hub
var range_hits: int = 0
var range_headshots: int = 0
var range_last_damage: float = 0.0
var range_total_damage: float = 0.0
var _hub_grenade_refill_timer: float = 0.0

var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	load_game()
	recalculate_player_max_stats(true)

func _process(delta: float) -> void:
	if reload_damage_buff_timer > 0.0:
		reload_damage_buff_timer = maxf(0.0, reload_damage_buff_timer - delta)
	if stim_buff_timer > 0.0:
		stim_buff_timer = maxf(0.0, stim_buff_timer - delta)
	if hand_cannon_buff_timer > 0.0:
		hand_cannon_buff_timer = maxf(0.0, hand_cannon_buff_timer - delta)
	if carnage_auto_shotgun_timer > 0.0:
		carnage_auto_shotgun_timer = maxf(0.0, carnage_auto_shotgun_timer - delta)
	if phoenix_invuln_timer > 0.0:
		phoenix_invuln_timer = maxf(0.0, phoenix_invuln_timer - delta)
	if chrono_graze_cooldown > 0.0:
		chrono_graze_cooldown = maxf(0.0, chrono_graze_cooldown - delta)

	if chrono_graze_timer > 0.0:
		chrono_graze_timer = maxf(0.0, chrono_graze_timer - delta)
		enemy_time_scale = 0.40
	else:
		enemy_time_scale = 1.0

	if overlord_timer > 0.0:
		overlord_timer -= delta
		if overlord_timer <= 0.0:
			overlord_stacks = 0

	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_count = 0

	# Hub infinite grenade practice auto-refill
	if not in_run and grenades < max_grenades:
		_hub_grenade_refill_timer += delta
		if _hub_grenade_refill_timer >= 1.4:
			_hub_grenade_refill_timer = 0.0
			grenades = max_grenades
			stats_changed.emit()

	# Out-of-combat armor regeneration (throttled to integer boundary changes to avoid 90Hz Label3D rebuilds!)
	time_since_hit += delta
	if hp > 0.0 and armor < max_armor and time_since_hit >= 4.0:
		var regen_mult := 1.0 + float(meta_levels.get("field_regen", 0)) * 0.22
		armor = minf(max_armor, armor + 11.5 * regen_mult * delta)
		var cur_int := int(ceil(armor))
		if cur_int != _last_emitted_armor_int or is_equal_approx(armor, max_armor):
			_last_emitted_armor_int = cur_int
			stats_changed.emit()

	if not is_room_combat_active and overcharge_armor > 0.0:
		overcharge_armor = maxf(0.0, overcharge_armor - 4.0 * delta)

func has_relic(relic_id: String) -> bool:
	return int(active_perks.get(relic_id, 0)) > 0

func get_perk_stacks(perk_id: String) -> int:
	return int(active_perks.get(perk_id, 0))

func add_perk(perk_id: String) -> void:
	if not RelicCatalog.RELICS.has(perk_id):
		return
	active_perks[perk_id] = int(active_perks.get(perk_id, 0)) + 1

	# Immediate acquisition effects for special relics
	if perk_id == "uni_phoenix_aegis_core":
		phoenix_charges = maxi(1, phoenix_charges + 1)
	elif perk_id == "uni_blackmarket_vip":
		run_credits += 45

	recalculate_player_max_stats(false)
	if perk_id in ["sd_cluster_napalm", "sd_pocket_artillery"]:
		grenades = max_grenades

	perks_changed.emit()
	stats_changed.emit()
	var rinfo: Dictionary = RelicCatalog.RELICS[perk_id]
	combat_message.emit("已装载藏品 [%s]: %s" % [RelicCatalog.RARITY_NAMES_ZH.get(rinfo["rarity"], ""), str(rinfo["name"])], RelicCatalog.get_relic_color(perk_id))

func get_draft_choice_count() -> int:
	return 4 if has_relic("uni_elite_trophy_hunter") else 3

func roll_perk_choices(count: int = -1, is_elite: bool = false, filter_pool: String = "", min_rarity: String = "") -> Array[String]:
	var c := get_draft_choice_count() if count <= 0 else count
	return RelicCatalog.roll_weighted_relics(_rng, selected_primary_id, active_perks, c, is_elite, filter_pool, min_rarity)

func recalculate_player_max_stats(full_restore: bool = false) -> void:
	var armor_lv: int = int(meta_levels.get("vital_armor", 0))
	max_hp = maxf(25.0, 100.0 + armor_lv * 20.0 + run_bonus_max_hp)
	max_armor = maxf(10.0, 60.0 + armor_lv * 20.0 + run_bonus_max_armor)
	var extra_nades := run_bonus_grenades + (1 if has_relic("sd_cluster_napalm") else 0) + (2 if has_relic("sd_pocket_artillery") else 0)
	max_grenades = 2 + extra_nades
	if full_restore:
		hp = max_hp
		armor = max_armor
		overcharge_armor = 0.0
		grenades = max_grenades
	else:
		hp = minf(hp, max_hp)
		armor = minf(armor, max_armor)
		grenades = mini(grenades, max_grenades)
	_last_emitted_armor_int = int(ceil(armor))
	stats_changed.emit()

func add_overcharge_armor(amount: float, cap: float = 40.0) -> void:
	if armor < max_armor:
		var fill := minf(max_armor - armor, amount)
		armor += fill
		amount -= fill
	if amount > 0.0:
		overcharge_armor = minf(cap, overcharge_armor + amount)
	var cur_int := int(ceil(armor + overcharge_armor))
	if cur_int != _last_emitted_armor_int:
		_last_emitted_armor_int = cur_int
		stats_changed.emit()

func get_effective_mag_size(weapon_id: String) -> int:
	if weapon_id == "pistol" and has_relic("sd_judgement_handcannon"):
		return 6
	var base_mag: int = int(WEAPONS[weapon_id]["mag_size"])
	var mult := 1.0 + float(meta_levels.get("mag_capacity", 0)) * 0.15 + float(run_weapon_calibrate_level) * 0.20
	return maxi(2, int(round(base_mag * mult)))

func get_weapon_damage_multiplier(weapon_id: String = "") -> float:
	var mult := 1.0 + float(meta_levels.get("ballistic_comp", 0)) * 0.10 + float(run_weapon_calibrate_level) * 0.18
	if hand_cannon_buff_timer > 0.0 and weapon_id != "pistol":
		mult *= 1.50
	return mult

func get_recoil_multiplier() -> float:
	return maxf(0.35, 1.0 - float(meta_levels.get("ballistic_comp", 0)) * 0.08)

func get_fire_rate_interval(weapon_id: String) -> float:
	if weapon_id == "shotgun" and carnage_auto_shotgun_timer > 0.0:
		return 0.23
	return maxf(0.032, float(WEAPONS[weapon_id]["fire_rate"]))

func get_difficulty_enemy_hp_mult() -> float:
	match int(settings.get("difficulty", 1)):
		2: return 1.32
		3: return 1.70
		_: return 1.0

func get_difficulty_damage_mult() -> float:
	match int(settings.get("difficulty", 1)):
		2: return 1.22
		3: return 1.52
		_: return 0.88

func get_difficulty_name() -> String:
	match int(settings.get("difficulty", 1)):
		2: return "硬核突入 VETERAN"
		3: return "绝境协议 OVERKILL"
		_: return "标准行动 STANDARD"

func start_new_run() -> void:
	in_run = true
	is_room_combat_active = false
	total_runs += 1
	current_room_index = 1
	current_sector = 1
	run_credits = 65
	run_kills = 0
	run_headshots = 0
	run_score = 0
	run_cores_earned = 0
	run_bonus_max_hp = 0.0
	run_bonus_max_armor = 0.0
	run_bonus_grenades = 0
	run_weapon_calibrate_level = 0
	active_perks.clear()
	visited_map_node_ids.clear()
	current_map_node_id = ""

	reload_damage_buff_timer = 0.0
	stim_buff_timer = 0.0
	chrono_graze_timer = 0.0
	enemy_time_scale = 1.0
	phoenix_invuln_timer = 0.0
	phoenix_charges = 0
	overlord_stacks = 0
	overlord_timer = 0.0
	combo_count = 0
	combo_timer = 0.0
	recalculate_player_max_stats(true)
	perks_changed.emit()
	save_game()

func on_room_entered() -> void:
	room_kill_counter = 0
	emp_triggers_this_room = 0
	if current_room_index in [4, 7] and has_relic("uni_phoenix_aegis_core"):
		phoenix_charges = maxi(1, phoenix_charges)

func on_room_cleared(is_elite_node: bool = false) -> void:
	is_room_combat_active = false
	var heal_lv: int = int(meta_levels.get("field_regen", 0))
	var heal_amount := 12.0 + heal_lv * 16.0
	hp = minf(max_hp, hp + heal_amount)
	armor = max_armor
	grenades = max_grenades

	var earned_credits := (82 if is_elite_node else 38) + current_room_index * 4
	if is_elite_node and has_relic("uni_elite_trophy_hunter"):
		earned_credits += 65
		run_bonus_max_armor += 25.0
		recalculate_player_max_stats(false)
		armor = max_armor
	run_credits += earned_credits

	var room_cores := (36 if is_elite_node else 20) + current_room_index * 6 + int(settings.get("difficulty", 1)) * 6
	run_cores_earned += room_cores
	aegis_cores += room_cores
	run_score += (450 if is_elite_node else 250) * current_room_index * int(settings.get("difficulty", 1))
	stats_changed.emit()
	map_updated.emit()
	save_game()

func trigger_graze_bullet_time() -> bool:
	if not has_relic("uni_graze_chrono") or chrono_graze_cooldown > 0.0 or chrono_graze_timer > 0.0:
		return false
	chrono_graze_timer = 2.2
	chrono_graze_cooldown = 4.5
	enemy_time_scale = 0.40
	AudioManager.play_2d("chrono_slow", 0.0, 1.0)
	combat_message.emit("⚡ 擦弹神经超频 — 敌军弹幕时间减缓 60%！", Color(0.25, 0.94, 1.0))
	return true

func on_enemy_killed(was_headshot: bool, score_value: int = 100, death_pos: Vector3 = Vector3.ZERO) -> void:
	run_kills += 1
	room_kill_counter += 1
	total_kills += 1
	if was_headshot:
		run_headshots += 1

	# Kill-streak combo medal system!
	combo_count += 1
	combo_timer = 4.4
	if combo_count > best_combo:
		best_combo = combo_count

	var combo_bonus := 0
	if combo_count == 2:
		combo_bonus = 50
		AudioManager.play_2d("ui_upgrade", -3.0, 1.08)
		combat_message.emit("⚡ 双重突击 DOUBLE BREACH! (+50)", Color(0.35, 0.94, 1.0))
	elif combo_count == 3:
		combo_bonus = 120
		AudioManager.play_2d("ui_upgrade", -2.0, 1.16)
		combat_message.emit("🔥 三连歼灭 TRIPLE TAKEDOWN! (+120)", Color(1.0, 0.72, 0.20))
	elif combo_count == 4:
		combo_bonus = 220
		AudioManager.play_2d("ui_upgrade", -1.0, 1.24)
		combat_message.emit("💠 四连超频 QUAD OVERCLOCK! (+220)", Color(0.82, 0.45, 1.0))
	elif combo_count >= 5:
		combo_bonus = 350
		AudioManager.play_2d("ui_upgrade", 0.0, 1.32)
		combat_message.emit("👑 神盾清场协议 AEGIS RAMPAGE x%d! (+350)" % combo_count, Color(1.0, 0.48, 0.16))

	var diff_mult: int = int(settings.get("difficulty", 1))
	run_score += (score_value + combo_bonus) * diff_mult + (60 if was_headshot else 0)
	if run_score > best_score:
		best_score = run_score

	# Universal Scavenger Magnet (#47)
	if has_relic("uni_scavenger_magnet"):
		hp = minf(max_hp, hp + 9.0)
		armor = minf(max_armor, armor + 16.0)
		if _rng.randf() < 0.30:
			run_credits += 8

	# Universal Nanite Heal Zone (#51): every 3 kills drop tactical healing/burn aura!
	if has_relic("uni_nanite_heal_zone") and (room_kill_counter % 3 == 0):
		VFXPool.spawn_ground_hazard("heal_zone", death_pos, 2.6, 6.0, 10.0)

	# Pocket Artillery (#44): print +1 grenade every 3 kills
	if has_relic("sd_pocket_artillery"):
		grenade_kill_accum += 1
		if grenade_kill_accum >= 3:
			grenade_kill_accum = 0
			grenades = mini(max_grenades, grenades + 1)

	# Overlord Exo-Link (#56): stacking rampage tiers 1..5
	if has_relic("uni_overlord_exo_link"):
		overlord_stacks = mini(5, overlord_stacks + 1)
		overlord_timer = 7.5
		stim_buff_timer = 4.5
		if overlord_stacks >= 5:
			hp = minf(max_hp, hp + 12.0)
			armor = minf(max_armor, armor + 20.0)

	stats_changed.emit()

func apply_player_damage(raw_amount: float) -> Dictionary:
	if hp <= 0.0 or phoenix_invuln_timer > 0.0:
		return {"died": false, "emp_triggered": false, "phoenix_triggered": false}

	var amount := raw_amount * get_difficulty_damage_mult()
	if stim_buff_timer > 0.0 or overlord_stacks >= 2:
		amount *= 0.75
	time_since_hit = 0.0

	if overcharge_armor > 0.0:
		var o_abs := minf(overcharge_armor, amount)
		overcharge_armor -= o_abs
		amount -= o_abs

	var emp_triggered := false
	if armor > 0.0 and amount > 0.0:
		var prev_armor := armor
		var absorbed := minf(armor, amount * 0.84)
		armor -= absorbed
		amount -= absorbed
		if prev_armor > 0.0 and armor <= 0.05:
			armor = 0.0
			if has_relic("uni_emp_reactive_plate") and emp_triggers_this_room < 2:
				emp_triggers_this_room += 1
				emp_triggered = true

	hp -= amount

	# Phoenix Aegis Core (#55): cheat death & unleash Solar Flare Nova!
	if hp <= 0.0 and has_relic("uni_phoenix_aegis_core") and phoenix_charges > 0:
		phoenix_charges -= 1
		hp = minf(max_hp, 50.0)
		armor = max_armor
		phoenix_invuln_timer = 3.5
		_last_emitted_armor_int = int(ceil(armor))
		stats_changed.emit()
		return {"died": false, "emp_triggered": true, "phoenix_triggered": true}

	hp = maxf(0.0, hp)
	_last_emitted_armor_int = int(ceil(armor))
	stats_changed.emit()
	return {"died": hp <= 0.0, "emp_triggered": emp_triggered, "phoenix_triggered": false}

func finish_run(victory: bool) -> void:
	in_run = false
	is_room_combat_active = false
	if victory:
		victories += 1
		var bonus := 140 * int(settings.get("difficulty", 1))
		run_cores_earned += bonus
		aegis_cores += bonus
		run_score += 2000 * int(settings.get("difficulty", 1))
	if run_score > best_score:
		best_score = run_score
	save_game()

func get_meta_upgrade_cost(upgrade_id: String) -> int:
	var info: Dictionary = META_UPGRADES[upgrade_id]
	var lv: int = int(meta_levels.get(upgrade_id, 0))
	return int(info["base_cost"]) + lv * int(info["cost_step"])

func try_purchase_meta_upgrade(upgrade_id: String) -> bool:
	if not META_UPGRADES.has(upgrade_id):
		return false
	var lv: int = int(meta_levels.get(upgrade_id, 0))
	var max_lv: int = int(META_UPGRADES[upgrade_id]["max_level"])
	if lv >= max_lv:
		return false
	var cost := get_meta_upgrade_cost(upgrade_id)
	if aegis_cores < cost:
		return false
	aegis_cores -= cost
	meta_levels[upgrade_id] = lv + 1
	recalculate_player_max_stats(true)
	weapon_unlocked_or_upgraded.emit()
	save_game()
	return true

func update_setting(key: String, value: Variant) -> void:
	settings[key] = value
	if key == "master_volume":
		AudioServer.set_bus_volume_db(0, linear_to_db(clampf(float(value), 0.05, 1.0)))
	settings_changed.emit()
	save_game()

func save_game() -> void:
	var payload := {
		"schema_version": 2,
		"aegis_cores": aegis_cores,
		"total_runs": total_runs,
		"victories": victories,
		"best_score": best_score,
		"total_kills": total_kills,
		"best_combo": best_combo,
		"selected_primary_id": selected_primary_id,
		"meta_levels": meta_levels,
		"settings": settings
	}
	var tmp_path := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.flush()
		f.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(SAVE_PATH))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	aegis_cores = maxi(0, int(d.get("aegis_cores", aegis_cores)))
	total_runs = maxi(0, int(d.get("total_runs", total_runs)))
	victories = maxi(0, int(d.get("victories", victories)))
	best_score = maxi(0, int(d.get("best_score", best_score)))
	total_kills = maxi(0, int(d.get("total_kills", total_kills)))
	best_combo = maxi(0, int(d.get("best_combo", best_combo)))
	selected_primary_id = str(d.get("selected_primary_id", selected_primary_id))
	if not WEAPONS.has(selected_primary_id) or WEAPONS[selected_primary_id]["slot"] != "primary":
		selected_primary_id = "carbine"
	if typeof(d.get("meta_levels")) == TYPE_DICTIONARY:
		for k in meta_levels.keys():
			if d["meta_levels"].has(k):
				meta_levels[k] = clampi(int(d["meta_levels"][k]), 0, int(META_UPGRADES[k]["max_level"]))
	if typeof(d.get("settings")) == TYPE_DICTIONARY:
		var sd: Dictionary = d["settings"]
		for k in settings.keys():
			if sd.has(k):
				var def_val: Variant = settings[k]
				match typeof(def_val):
					TYPE_BOOL: settings[k] = bool(sd[k])
					TYPE_INT: settings[k] = int(round(float(sd[k])))
					TYPE_FLOAT: settings[k] = float(sd[k])
					TYPE_STRING: settings[k] = str(sd[k])
	settings["difficulty"] = clampi(int(settings["difficulty"]), 1, 3)
	settings["render_scale"] = clampf(float(settings["render_scale"]), 1.0, 1.75)
	if not (str(settings["stance_mode"]) in ["standing", "seated"]):
		settings["stance_mode"] = "standing"
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(float(settings.get("master_volume", 0.9)), 0.05, 1.0)))
