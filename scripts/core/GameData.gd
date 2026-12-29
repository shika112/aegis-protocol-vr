extends Node
## Global state, weapon database, roguelite perks, meta-progression, and VR comfort settings.

signal settings_changed
signal stats_changed
signal perks_changed
signal weapon_unlocked_or_upgraded
signal combat_message(text: String, color: Color)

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
		"damage": 16.0,
		"headshot_mult": 1.65,
		"fire_rate": 0.42,
		"automatic": false,
		"mag_size": 8,
		"pellets": 8,
		"spread_deg": 4.3,
		"two_hand_spread_mult": 0.65,
		"recoil_kick": Vector3(0.0, 0.018, 0.068),
		"recoil_pitch": 0.075,
		"recoil_yaw": 0.024,
		"two_hand_recoil_mult": 0.42,
		"shield_mult": 1.85,
		"muzzle_color": Color(1.0, 0.56, 0.18, 1.0),
		"reticle_style": 1,
		"haptic_amp": 1.0,
		"haptic_dur": 0.11,
		"desc": "近距离毁灭性 8 弹丸钨合金喷射，对能量护盾与重装装甲有极强破拆力。"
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
		"spread_deg": 1.45,
		"two_hand_spread_mult": 0.48,
		"recoil_kick": Vector3(0.0, 0.005, 0.024),
		"recoil_pitch": 0.021,
		"recoil_yaw": 0.011,
		"two_hand_recoil_mult": 0.36,
		"shield_mult": 1.0,
		"muzzle_color": Color(0.28, 0.88, 1.0, 1.0),
		"reticle_style": 2,
		"haptic_amp": 0.56,
		"haptic_dur": 0.04,
		"desc": "1030 RPM 超高射速脉冲冲锋枪，后坐力轻盈，高速游走突击首选。"
	},
	"pistol": {
		"id": "pistol",
		"name": "P-226 哨兵战术手枪",
		"code": "P-226 SENTINEL",
		"slot": "sidearm",
		"damage": 34.0,
		"headshot_mult": 2.35,
		"fire_rate": 0.115,
		"automatic": false,
		"mag_size": 15,
		"pellets": 1,
		"spread_deg": 0.65,
		"two_hand_spread_mult": 0.45,
		"recoil_kick": Vector3(0.0, 0.012, 0.032),
		"recoil_pitch": 0.042,
		"recoil_yaw": 0.01,
		"two_hand_recoil_mult": 0.45,
		"shield_mult": 1.1,
		"muzzle_color": Color(1.0, 0.82, 0.35, 1.0),
		"reticle_style": 2,
		"haptic_amp": 0.68,
		"haptic_dur": 0.05,
		"desc": "右腰常驻高威力精密配枪，高爆头倍率，主武器空仓时拔枪瞬杀。"
	}
}

const PERKS := {
	"arc_rounds": {
		"id": "arc_rounds",
		"name": "高压电弧弹头",
		"rarity": "EPIC",
		"color": Color(0.22, 0.85, 1.0),
		"max_stacks": 3,
		"desc": "命中敌人时向 5m 内另一名目标跃迁高压电弧，造成 55% 连锁伤害。"
	},
	"ricochet_core": {
		"id": "ricochet_core",
		"name": "智能跳弹钨芯",
		"rarity": "RARE",
		"color": Color(1.0, 0.75, 0.22),
		"max_stacks": 2,
		"desc": "子弹命中墙体或掩体时自动折射追踪 9m 内最近敌人，造成 75% 伤害。"
	},
	"headhunter": {
		"id": "headhunter",
		"name": "弱点超频协议",
		"rarity": "LEGENDARY",
		"color": Color(1.0, 0.34, 0.38),
		"max_stacks": 3,
		"desc": "爆头与核心弱点伤害 +65%，且弱点击杀立即向弹匣返还 3 发弹药。"
	},
	"nano_siphon": {
		"id": "nano_siphon",
		"name": "纳米虹吸涂层",
		"rarity": "EPIC",
		"color": Color(0.26, 0.96, 0.58),
		"max_stacks": 3,
		"desc": "每次击杀敌人立即回复 10 点生命并充能 16 点纳米护甲。"
	},
	"overclock_bolt": {
		"id": "overclock_bolt",
		"name": "超频双联扳机",
		"rarity": "LEGENDARY",
		"color": Color(1.0, 0.52, 0.16),
		"max_stacks": 3,
		"desc": "射速提升 22%，且每次开火有 30% 概率不耗弹并额外射出一发平行弹头。"
	},
	"armor_piercer": {
		"id": "armor_piercer",
		"name": "贫铀破盾穿甲芯",
		"rarity": "RARE",
		"color": Color(0.72, 0.56, 1.0),
		"max_stacks": 3,
		"desc": "对能量护盾与重甲伤害提升至 220%，且命中护盾时穿透 35% 伤害至本体。"
	},
	"mag_funnel": {
		"id": "mag_funnel",
		"name": "战术快手磁吸井",
		"rarity": "RARE",
		"color": Color(0.35, 0.82, 1.0),
		"max_stacks": 2,
		"desc": "弹匣装填磁吸判定扩大 65%，每次换弹完成后 4 秒内武器总伤害 +40%。"
	},
	"cluster_frag": {
		"id": "cluster_frag",
		"name": "集束电浆手雷",
		"rarity": "EPIC",
		"color": Color(1.0, 0.45, 0.2),
		"max_stacks": 2,
		"desc": "每房间手雷补给上限 +1，手雷引爆时分裂出 4 枚次级电浆爆弹。"
	},
	"combat_stim": {
		"id": "combat_stim",
		"name": "肾上腺素推进器",
		"rarity": "RARE",
		"color": Color(0.38, 1.0, 0.72),
		"max_stacks": 2,
		"desc": "击杀后 4.5 秒内移动速度提升 30%，并获得 25% 动态机动减伤。"
	},
	"gyro_stabilizer": {
		"id": "gyro_stabilizer",
		"name": "陀螺仪制退稳定器",
		"rarity": "RARE",
		"color": Color(0.55, 0.9, 1.0),
		"max_stacks": 2,
		"desc": "武器后坐力降低 55%，腰射与连发散布缩小 45%。"
	},
	"emp_reactive": {
		"id": "emp_reactive",
		"name": "电磁反应脉冲甲",
		"rarity": "EPIC",
		"color": Color(0.32, 0.68, 1.0),
		"max_stacks": 2,
		"desc": "护甲破碎瞬间释放 7m 全方位 EMP 冲击波，瘫痪敌军并清零周围敌方弹幕。"
	},
	"plasma_burn": {
		"id": "plasma_burn",
		"name": "高温等离子燃芯",
		"rarity": "EPIC",
		"color": Color(1.0, 0.38, 0.14),
		"max_stacks": 3,
		"desc": "命中附加 3.5 秒高温等离子灼烧，每秒造成 20 点无视护甲持续伤害。"
	}
}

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
		"desc": "每清理一个房间自动回复 +16 生命，护甲脱战回充速度 +22%/级。"
	}
}

var settings := {
	"dominant_hand": "right",      # "right" | "left"
	"reload_mode": "realistic",    # "realistic" | "quick"
	"move_mode": "smooth_head",    # "smooth_head" | "smooth_hand" | "teleport"
	"turn_mode": "snap_45",        # "snap_45" | "snap_30" | "smooth"
	"comfort_vignette": true,
	"laser_sight": true,
	"difficulty": 1,               # 1: Standard, 2: Veteran, 3: Overkill
	"render_scale": 1.45,          # 1.0: 1504p, 1.25: 1880p, 1.45: 2180p Native Pico 4, 1.60: 2406p Supersampled
	"player_height_offset": 0.0,
	"master_volume": 0.9
}

# Persistent progression
var aegis_cores: int = 100
var total_runs: int = 0
var victories: int = 0
var best_score: int = 0
var total_kills: int = 0
var selected_primary_id: String = "carbine"
var meta_levels := {
	"vital_armor": 0,
	"mag_capacity": 0,
	"ballistic_comp": 0,
	"field_regen": 0
}

# Current Roguelite Run State
var in_run: bool = false
var current_sector: int = 1
var current_room_index: int = 0
const TOTAL_ROOMS_PER_RUN := 6 # Rooms 1-2: Sector 1 Cryo, Rooms 3-4: Sector 2 Hangar, Room 5: Elite Armory, Room 6: Reactor Boss!
var run_kills: int = 0
var run_headshots: int = 0
var run_score: int = 0
var run_cores_earned: int = 0
var active_perks := {} # perk_id -> stack_count

# Live Player Combat Stats
var max_hp: float = 100.0
var hp: float = 100.0
var max_armor: float = 60.0
var armor: float = 60.0
var grenades: int = 2
var max_grenades: int = 2
var time_since_hit: float = 10.0
var reload_damage_buff_timer: float = 0.0
var stim_buff_timer: float = 0.0

# Shooting range stats in Hub
var range_hits: int = 0
var range_headshots: int = 0
var range_last_damage: float = 0.0
var range_total_damage: float = 0.0

func _ready() -> void:
	load_game()
	recalculate_player_max_stats(true)

func _process(delta: float) -> void:
	if reload_damage_buff_timer > 0.0:
		reload_damage_buff_timer = maxf(0.0, reload_damage_buff_timer - delta)
	if stim_buff_timer > 0.0:
		stim_buff_timer = maxf(0.0, stim_buff_timer - delta)

	# Out-of-combat armor regeneration
	time_since_hit += delta
	if hp > 0.0 and armor < max_armor and time_since_hit >= 4.2:
		var regen_mult := 1.0 + float(meta_levels.get("field_regen", 0)) * 0.22
		armor = minf(max_armor, armor + 10.5 * regen_mult * delta)
		stats_changed.emit()

func recalculate_player_max_stats(full_restore: bool = false) -> void:
	var armor_lv: int = int(meta_levels.get("vital_armor", 0))
	max_hp = 100.0 + armor_lv * 20.0
	max_armor = 60.0 + armor_lv * 20.0
	max_grenades = 2 + get_perk_stacks("cluster_frag")
	if full_restore:
		hp = max_hp
		armor = max_armor
		grenades = max_grenades
	else:
		hp = minf(hp, max_hp)
		armor = minf(armor, max_armor)
		grenades = mini(grenades, max_grenades)
	stats_changed.emit()

func get_perk_stacks(perk_id: String) -> int:
	return int(active_perks.get(perk_id, 0))

func add_perk(perk_id: String) -> void:
	if not PERKS.has(perk_id):
		return
	var cur := get_perk_stacks(perk_id)
	var max_s: int = int(PERKS[perk_id]["max_stacks"])
	active_perks[perk_id] = mini(max_s, cur + 1)
	recalculate_player_max_stats(false)
	if perk_id == "cluster_frag":
		grenades = max_grenades
	perks_changed.emit()
	combat_message.emit("已装载战术芯片: " + str(PERKS[perk_id]["name"]), PERKS[perk_id]["color"])

func roll_perk_choices(count: int = 3) -> Array[String]:
	var pool: Array[String] = []
	for pid in PERKS.keys():
		if get_perk_stacks(pid) < int(PERKS[pid]["max_stacks"]):
			pool.append(pid)
	pool.shuffle()
	var result: Array[String] = []
	for i in range(mini(count, pool.size())):
		result.append(pool[i])
	return result

func get_effective_mag_size(weapon_id: String) -> int:
	var base_mag: int = int(WEAPONS[weapon_id]["mag_size"])
	var mult := 1.0 + float(meta_levels.get("mag_capacity", 0)) * 0.15
	return maxi(2, int(round(base_mag * mult)))

func get_weapon_damage_multiplier() -> float:
	var mult := 1.0 + float(meta_levels.get("ballistic_comp", 0)) * 0.10
	if reload_damage_buff_timer > 0.0:
		mult *= (1.0 + 0.40 * get_perk_stacks("mag_funnel"))
	return mult

func get_recoil_multiplier() -> float:
	var mult := maxf(0.35, 1.0 - float(meta_levels.get("ballistic_comp", 0)) * 0.08)
	var gyro := get_perk_stacks("gyro_stabilizer")
	if gyro > 0:
		mult *= pow(0.45, gyro)
	return mult

func get_fire_rate_interval(weapon_id: String) -> float:
	var base_interval: float = float(WEAPONS[weapon_id]["fire_rate"])
	var oc := get_perk_stacks("overclock_bolt")
	if oc > 0:
		base_interval /= (1.0 + 0.22 * oc)
	return maxf(0.038, base_interval)

func get_difficulty_enemy_hp_mult() -> float:
	match int(settings.get("difficulty", 1)):
		2: return 1.32
		3: return 1.72
		_: return 1.0

func get_difficulty_damage_mult() -> float:
	match int(settings.get("difficulty", 1)):
		2: return 1.25
		3: return 1.55
		_: return 0.90

func get_difficulty_name() -> String:
	match int(settings.get("difficulty", 1)):
		2: return "硬核突入 VETERAN"
		3: return "绝境协议 OVERKILL"
		_: return "标准行动 STANDARD"

func start_new_run() -> void:
	in_run = true
	total_runs += 1
	current_room_index = 1
	current_sector = 1
	run_kills = 0
	run_headshots = 0
	run_score = 0
	run_cores_earned = 0
	active_perks.clear()
	reload_damage_buff_timer = 0.0
	stim_buff_timer = 0.0
	recalculate_player_max_stats(true)
	perks_changed.emit()
	save_game()

func on_room_cleared() -> void:
	var heal_lv: int = int(meta_levels.get("field_regen", 0))
	var heal_amount := 12.0 + heal_lv * 16.0
	hp = minf(max_hp, hp + heal_amount)
	armor = max_armor
	grenades = max_grenades
	var room_cores := 22 + current_room_index * 10 + int(settings.get("difficulty", 1)) * 8
	run_cores_earned += room_cores
	aegis_cores += room_cores
	run_score += 250 * current_room_index * int(settings.get("difficulty", 1))
	stats_changed.emit()
	save_game()

func on_enemy_killed(was_headshot: bool, score_value: int = 100) -> void:
	run_kills += 1
	total_kills += 1
	if was_headshot:
		run_headshots += 1
	var diff_mult: int = int(settings.get("difficulty", 1))
	run_score += score_value * diff_mult + (50 if was_headshot else 0)
	if run_score > best_score:
		best_score = run_score

	var siphon := get_perk_stacks("nano_siphon")
	if siphon > 0:
		hp = minf(max_hp, hp + 10.0 * siphon)
		armor = minf(max_armor, armor + 16.0 * siphon)

	var stim := get_perk_stacks("combat_stim")
	if stim > 0:
		stim_buff_timer = 4.5

	stats_changed.emit()

func apply_player_damage(raw_amount: float) -> Dictionary:
	if hp <= 0.0:
		return {"died": false, "emp_triggered": false}
	var amount := raw_amount * get_difficulty_damage_mult()
	if stim_buff_timer > 0.0:
		amount *= 0.75
	time_since_hit = 0.0

	var emp_triggered := false
	if armor > 0.0:
		var prev_armor := armor
		var absorbed := minf(armor, amount * 0.82)
		armor -= absorbed
		amount -= absorbed
		if prev_armor > 0.0 and armor <= 0.01:
			armor = 0.0
			if get_perk_stacks("emp_reactive") > 0:
				emp_triggered = true

	hp = maxf(0.0, hp - amount)
	stats_changed.emit()
	return {"died": hp <= 0.0, "emp_triggered": emp_triggered}

func finish_run(victory: bool) -> void:
	in_run = false
	if victory:
		victories += 1
		var bonus := 120 * int(settings.get("difficulty", 1))
		run_cores_earned += bonus
		aegis_cores += bonus
		run_score += 1500 * int(settings.get("difficulty", 1))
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
		"aegis_cores": aegis_cores,
		"total_runs": total_runs,
		"victories": victories,
		"best_score": best_score,
		"total_kills": total_kills,
		"selected_primary_id": selected_primary_id,
		"meta_levels": meta_levels,
		"settings": settings
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()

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
	aegis_cores = int(d.get("aegis_cores", aegis_cores))
	total_runs = int(d.get("total_runs", total_runs))
	victories = int(d.get("victories", victories))
	best_score = int(d.get("best_score", best_score))
	total_kills = int(d.get("total_kills", total_kills))
	selected_primary_id = str(d.get("selected_primary_id", selected_primary_id))
	if not WEAPONS.has(selected_primary_id) or WEAPONS[selected_primary_id]["slot"] != "primary":
		selected_primary_id = "carbine"
	if typeof(d.get("meta_levels")) == TYPE_DICTIONARY:
		for k in meta_levels.keys():
			if d["meta_levels"].has(k):
				meta_levels[k] = clampi(int(d["meta_levels"][k]), 0, int(META_UPGRADES[k]["max_level"]))
	if typeof(d.get("settings")) == TYPE_DICTIONARY:
		for k in settings.keys():
			if d["settings"].has(k):
				settings[k] = d["settings"][k]
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(float(settings.get("master_volume", 0.9)), 0.05, 1.0)))
