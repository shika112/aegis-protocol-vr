class_name RelicCatalog
extends RefCounted
## Complete catalog of 56 non-stat-stick mechanic Relics across 4 rarity tiers and 5 weapon/system pools,
## plus 8 interactive sci-fi laboratory Random Events for the Slay-the-Spire branching campaign.

const RARITY_COLORS := {
	"COMMON": Color(0.76, 0.88, 1.00),
	"RARE": Color(0.20, 0.86, 1.00),
	"EPIC": Color(0.78, 0.38, 1.00),
	"LEGENDARY": Color(1.00, 0.48, 0.14)
}

const RARITY_NAMES_ZH := {
	"COMMON": "普通 COMMON",
	"RARE": "稀有 RARE",
	"EPIC": "史诗 EPIC",
	"LEGENDARY": "传说 LEGENDARY"
}

const POOL_NAMES_ZH := {
	"carbine": "卡宾专属",
	"shotgun": "霰弹专属",
	"smg": "冲锋枪专属",
	"sidearm_grenade": "配枪/手雷",
	"universal": "通用核心"
}

const SHOP_PRICES := {
	"COMMON": 68,
	"RARE": 120,
	"EPIC": 185,
	"LEGENDARY": 270
}

# ==============================================================================
# 56 MECHANIC-DRIVEN RELICS (16 COMMON / 16 RARE / 14 EPIC / 10 LEGENDARY)
# Pools: carbine (11), shotgun (11), smg (11), sidearm_grenade (11), universal (12)
# ==============================================================================
const RELICS := {
	# --- POOL A: MK-18 VANGUARD CARBINE EXCLUSIVE (11: 3C, 3R, 3E, 2L) ---
	"cb_burst_metronome": {
		"id": "cb_burst_metronome", "pool": "carbine", "rarity": "COMMON",
		"name": "三连点射节拍器",
		"desc": "停火≥0.25秒后重新扣扳机的第3发子弹转化为穿盾高爆脉冲弹，无视护盾并引发1.8m震荡爆破。"
	},
	"cb_laser_targeter": {
		"id": "cb_laser_targeter", "pool": "carbine", "rarity": "COMMON",
		"name": "护木激光灼热聚焦镜",
		"desc": "护木激光照射敌人满0.4秒将其光学锁定：卡宾枪命中锁定目标零散布，并附加持续等离子灼烧。"
	},
	"cb_tactical_chamber": {
		"id": "cb_tactical_chamber", "pool": "carbine", "rarity": "COMMON",
		"name": "留膛快换过载栓",
		"desc": "弹匣未打空时执行战术换弹，新弹匣前6发转化为双联高频弹，不额外耗弹并射出双发平行弹道。"
	},
	"cb_mag_claymore": {
		"id": "cb_mag_claymore", "pool": "carbine", "rarity": "RARE",
		"name": "退匣感应阔剑地雷",
		"desc": "余弹≤8发时退匣或换弹抛出的旧弹匣落地化为感应阔剑雷，敌人靠近或1.6秒后定向起爆破盾。"
	},
	"cb_penetrating_sabot": {
		"id": "cb_penetrating_sabot", "pool": "carbine", "rarity": "RARE",
		"name": "次口径穿墙脱壳弹",
		"desc": "双手握持护木射击时，子弹升级为电磁脱壳穿甲弹，可贯穿薄掩体与首名敌人继续杀伤后排目标。"
	},
	"cb_ricochet_beacon": {
		"id": "cb_ricochet_beacon", "pool": "carbine", "rarity": "RARE",
		"name": "跳弹战术失衡信标",
		"desc": "命中墙面或掩体的子弹自动折射追踪10m内敌人，并震开其防暴护盾或迫使蹲伏敌军暴露头部。"
	},
	"cb_holo_smartlock": {
		"id": "cb_holo_smartlock", "pool": "carbine", "rarity": "EPIC",
		"name": "全息视差智能锁头仪",
		"desc": "双手举枪瞄准时全息镜自动锁定准星锥角7°内敌人头部，每第3发子弹自动弯曲弹道必中弱点！"
	},
	"cb_underbarrel_gl": {
		"id": "cb_underbarrel_gl", "pool": "carbine", "rarity": "EPIC",
		"name": "M203下挂瞬爆榴弹器",
		"desc": "卡宾枪每累计命中8次自动装填1枚40mm下挂电浆榴弹，下次开火同步发射抛物线榴弹轰炸敌群。"
	},
	"cb_resonance_spike": {
		"id": "cb_resonance_spike", "pool": "carbine", "rarity": "EPIC",
		"name": "高频谐振钻孔脉冲",
		"desc": "连续命中同一目标嵌入谐振钉，叠满5钉瞬间引发体内115点真实内爆，并向四周迸射3道追踪电针。"
	},
	"cb_orbital_laser_link": {
		"id": "cb_orbital_laser_link", "pool": "carbine", "rarity": "LEGENDARY",
		"name": "神盾天基激光引导器",
		"desc": "爆头击杀敌人或连续4次命中首领弱点时，召唤半径2.2m天基电离光柱持续灼烧敌群并蒸发敌方弹幕！"
	},
	"cb_gauss_overdrive": {
		"id": "cb_gauss_overdrive", "pool": "carbine", "rarity": "LEGENDARY",
		"name": "高斯磁轨超载枪机",
		"desc": "每第6发子弹强制化为贯穿全场的260%威力高斯磁轨炮并麻痹沿途敌军；若完成击杀则下一发继续磁轨化！"
	},

	# --- POOL B: SG-9 BREACHER SHOTGUN EXCLUSIVE (11: 3C, 3R, 3E, 2L) ---
	"sg_sonic_deflector": {
		"id": "sg_sonic_deflector", "pool": "shotgun", "rarity": "COMMON",
		"name": "破门音爆反制喉缩",
		"desc": "每次开火在枪口前方4m扇区释放音爆波，震碎飞来的敌方等离子弹，并将近距子弹1.5倍速反弹回敌军！"
	},
	"sg_flechette_bleed": {
		"id": "sg_flechette_bleed", "pool": "shotgun", "rarity": "COMMON",
		"name": "钨钢撕裂箭形弹",
		"desc": "单发≥4颗弹丸命中同一目标会嵌入发光钨钢箭簇使其减速，再次受近距射击或爆炸时引爆95点破片伤。"
	},
	"sg_breach_momentum": {
		"id": "sg_breach_momentum", "pool": "shotgun", "rarity": "COMMON",
		"name": "突击破门动能护盾",
		"desc": "6m内近战开火时，每颗命中敌军或护盾的弹丸立即为你锻造+4点可突破上限的临时过载护甲。"
	},
	"sg_adaptive_choke": {
		"id": "sg_adaptive_choke", "pool": "shotgun", "rarity": "RARE",
		"name": "双模智能聚束磁轨喉缩",
		"desc": "双手握护木开火时8颗散弹聚合成1发零散布高穿甲电磁独头炮；单手腰射则扩展为12颗宽扇面压制弹幕！"
	},
	"sg_dragons_breath": {
		"id": "sg_dragons_breath", "pool": "shotgun", "rarity": "RARE",
		"name": "铝热龙息燃烧弹",
		"desc": "霰弹中心弹着点在地面铺设持续4秒的2.2m铝热熔岩火池，灼烧区域内所有敌人并逼出掩体敌军。"
	},
	"sg_shield_shatter_nova": {
		"id": "sg_shield_shatter_nova", "pool": "shotgun", "rarity": "RARE",
		"name": "破盾连锁殉爆弹",
		"desc": "击碎任何敌方能量护盾或首领装甲模块的瞬间，引发5.5m过载电弧新星，造成165点电击与2秒瘫痪！"
	},
	"sg_carnage_autoloader": {
		"id": "sg_carnage_autoloader", "pool": "shotgun", "rarity": "EPIC",
		"name": "嗜血真空自动供弹机",
		"desc": "8m内击杀敌人自动向弹仓压入2发霰弹（空仓自动上膛），并开启2.5秒按住扳机全自动极速连喷模式！"
	},
	"sg_ricochet_flak": {
		"id": "sg_ricochet_flak", "pool": "shotgun", "rarity": "EPIC",
		"name": "密闭舱室跳弹风暴",
		"desc": "所有打在墙壁、地板或掩体上的霰弹弹丸100%转化为高温跳弹，自动折返追踪8.5m内敌军！"
	},
	"sg_gravity_grapple": {
		"id": "sg_gravity_grapple", "pool": "shotgun", "rarity": "EPIC",
		"name": "磁暴牵引锚钩弹",
		"desc": "满仓首发射出的霰弹附带磁暴引力锚，将弹着点5m内所有敌军强行拖拽聚拢至中心以便贴脸收割！"
	},
	"sg_flak_cannon_core": {
		"id": "sg_flak_cannon_core", "pool": "shotgun", "rarity": "LEGENDARY",
		"name": "高射榴霰近炸母弹",
		"desc": "重构弹道：发射高速炽热母弹在敌人面前凌空近炸，立体迸射14颗超音速等离子破片绕过正面防暴盾！"
	},
	"sg_hellfire_pump_nova": {
		"id": "sg_hellfire_pump_nova", "pool": "shotgun", "rarity": "LEGENDARY",
		"name": "炼狱熔炉排障冲击",
		"desc": "每次开火积攒炉芯过热；换弹上膛瞬间爆发6.5m全方位炼狱火环轰炸全场、蒸发弹幕并强化前2发双倍弹丸！"
	},

	# --- POOL C: SMG-45 VIPER EXCLUSIVE (11: 3C, 3R, 3E, 2L) ---
	"smg_kinetic_feeder": {
		"id": "smg_kinetic_feeder", "pool": "smg", "rarity": "COMMON",
		"name": "游走动能回充导轨",
		"desc": "移动或瞬移中每行进1.6m自动向冲锋枪弹匣印制4发脉冲弹，并赋予游走射击零散布激光稳态。"
	},
	"smg_tracer_tag": {
		"id": "smg_tracer_tag", "pool": "smg", "rarity": "COMMON",
		"name": "荧光曳光制导涂料",
		"desc": "每第5发子弹为磁性信标弹，命中后使接下来朝该目标12°宽锥角内射出的冲锋枪子弹自动偏转吸附必中。"
	},
	"smg_static_discharge": {
		"id": "smg_static_discharge", "pool": "smg", "rarity": "COMMON",
		"name": "高频静电蓄能枪口",
		"desc": "每累计命中敌人8次，立即从目标身上向周围5m内2名敌人劈出高压电弧并打断敌军蓄力瞄准。"
	},
	"smg_micro_swarm": {
		"id": "smg_micro_swarm", "pool": "smg", "rarity": "RARE",
		"name": "蜂巢微导发射荚舱",
		"desc": "连续命中满10发时，护木荚舱自动弹出2枚弧线绕过掩体的微型追踪蜂群飞弹轰击场内敌军。"
	},
	"smg_phase_bolt": {
		"id": "smg_phase_bolt", "pool": "smg", "rarity": "RARE",
		"name": "相位跃迁高频枪栓",
		"desc": "移动或瞬移后2秒内射出的子弹化为量子相位弹，命中能量护盾时直接将70%伤害穿透结界直击持盾者本体！"
	},
	"smg_rewind_mag": {
		"id": "smg_rewind_mag", "pool": "smg", "rarity": "RARE",
		"name": "时空回溯弹鼓芯",
		"desc": "造成弱点/爆头击杀时触发时间回溯，立即向弹匣返还16发脉冲弹并修复20点刚损失的战术护甲。"
	},
	"smg_holo_turret_mag": {
		"id": "smg_holo_turret_mag", "pool": "smg", "rarity": "EPIC",
		"name": "全息浮游分身弹匣",
		"desc": "余弹≤15发换弹时，抛出的弹匣在身前展开为一架悬浮5.5秒自动锁定开火的全息毒蛇分身冲锋枪！"
	},
	"smg_vortex_spool": {
		"id": "smg_vortex_spool", "pool": "smg", "rarity": "EPIC",
		"name": "渐进超频涡轮枪管",
		"desc": "按住扳机持续扫射时射速逐级狂飙（最高+65%达1700 RPM），12发后陀螺仪完全锁死后坐力与散布归零！"
	},
	"smg_neuro_toxin": {
		"id": "smg_neuro_toxin", "pool": "smg", "rarity": "EPIC",
		"name": "赛博神经病毒弹头",
		"desc": "每次命中叠加神经腐蚀毒素（最高12层）；携带病毒的敌人阵亡时爆开4.5m纳米疫云将全额毒素传染周围敌军！"
	},
	"smg_twin_viper_drone": {
		"id": "smg_twin_viper_drone", "pool": "smg", "rarity": "LEGENDARY",
		"name": "双生毒蛇自律僚机",
		"desc": "左肩常驻悬浮毒蛇自律僚机：每开火3发（单手持枪每2发）僚机同步向准星或侧翼敌人发射电浆穿甲束！"
	},
	"smg_lightning_storm_core": {
		"id": "smg_lightning_storm_core", "pool": "smg", "rarity": "LEGENDARY",
		"name": "雷神过载闭环反应堆",
		"desc": "命中35%概率触发三重连锁闪电；打空整个弹匣瞬间0.12秒极速自动满膛并向全场存活敌军同时降下天雷！"
	},

	# --- POOL D: P-226 SIDEARM & M67-X GRENADE EXCLUSIVE (11: 3C, 3R, 3E, 2L) ---
	"sd_quickdraw_rail": {
		"id": "sd_quickdraw_rail", "pool": "sidearm_grenade", "rarity": "COMMON",
		"name": "快拔磁轨击锤",
		"desc": "从胸前枪套拔出哨兵手枪后的首发射击升级为280%威力瞬发磁轨处决弹，无视护盾并造成强硬直！"
	},
	"sd_sticky_emp_gel": {
		"id": "sd_sticky_emp_gel", "pool": "sidearm_grenade", "rarity": "COMMON",
		"name": "磁吸破甲手雷凝胶",
		"desc": "投出的手雷途经敌人1.4m内自动磁吸黏附并加速引爆；爆炸前先100%粉碎范围内所有能量护盾再结算全额伤害！"
	},
	"sd_symbiotic_holster": {
		"id": "sd_symbiotic_holster", "pool": "sidearm_grenade", "rarity": "COMMON",
		"name": "共生自动装填枪套",
		"desc": "使用哨兵手枪击杀敌人立即将挂在身上的主武器满弹上膛；主武器每3杀也立即补满手枪与+25%手雷充能。"
	},
	"sd_deadeye_shoot_nade": {
		"id": "sd_deadeye_shoot_nade", "pool": "sidearm_grenade", "rarity": "RARE",
		"name": "神射凌空引爆信管",
		"desc": "开枪射中半空中的己方手雷将凌空瞬爆为8.2m热核电浆球（380点巨额伤害），且当场返还1枚手雷！"
	},
	"sd_cryo_stasis_nade": {
		"id": "sd_cryo_stasis_nade", "pool": "sidearm_grenade", "rarity": "RARE",
		"name": "绝对零度冰封力场芯",
		"desc": "手雷爆点留下4.8m极寒结界冻结敌军2.8秒；被冻结敌人全身任何部位受枪击均强制按爆头暴击结算！"
	},
	"sd_ricochet_coin_shot": {
		"id": "sd_ricochet_coin_shot", "pool": "sidearm_grenade", "rarity": "RARE",
		"name": "赏金猎人跳弹银币",
		"desc": "拔出手枪或手枪退匣时向前上方抛出一枚慢落全息银币；开枪射中银币将化为金色折光连续爆头3名敌人！"
	},
	"sd_singularity_nade": {
		"id": "sd_singularity_nade", "pool": "sidearm_grenade", "rarity": "EPIC",
		"name": "微型黑洞奇点手雷",
		"desc": "手雷引爆生成1.8秒紫黑引力黑洞，将7.5m内所有敌军与飞行子弹强行吸聚中心撕裂，随后坍缩二次大爆炸！"
	},
	"sd_fan_the_hammer": {
		"id": "sd_fan_the_hammer", "pool": "sidearm_grenade", "rarity": "EPIC",
		"name": "三连速射竞赛滑套",
		"desc": "哨兵手枪改为零垂直后坐超高速三连点射；同轮三连发命中同一目标额外引发120点电浆爆裂并加速手雷再生。"
	},
	"sd_cluster_napalm": {
		"id": "sd_cluster_napalm", "pool": "sidearm_grenade", "rarity": "EPIC",
		"name": "集束子母凝固汽油雷",
		"desc": "手雷容量+1；爆炸向四周分裂5枚次级电浆子雷，并铺开持续4.5秒的大面积环形等离子火海！"
	},
	"sd_judgement_handcannon": {
		"id": "sd_judgement_handcannon", "pool": "sidearm_grenade", "rarity": "LEGENDARY",
		"name": "审判官麦格农手炮套件",
		"desc": "哨兵手枪重构为6发重型反器材高爆手炮（单发135伤害+2.2m爆破），爆头击杀自动回弹2发并赋能主武器！"
	},
	"sd_pocket_artillery": {
		"id": "sd_pocket_artillery", "pool": "sidearm_grenade", "rarity": "LEGENDARY",
		"name": "纳米自增殖双投雷袋",
		"desc": "手雷上限+2，每击杀3名敌人现场打印+1手雷；每次投掷手雷自动并排分裂投出第2枚继承全部特效的幻影雷！"
	},

	# --- POOL E: AEGIS UNIVERSAL TACTICAL CORE (12: 4C, 4R, 2E, 2L) ---
	"uni_crouch_aegis": {
		"id": "uni_crouch_aegis", "pool": "universal", "rarity": "COMMON",
		"name": "掩体战术蹲伏充能器",
		"desc": "物理下蹲或开启坐姿战术蹲伏躲在掩体后时，无视冷却以24点/秒极速回充护甲，起身首发附带60点电震破盾！"
	},
	"uni_holo_decoy": {
		"id": "uni_holo_decoy", "pool": "universal", "rarity": "COMMON",
		"name": "全息残影诱饵发生器",
		"desc": "瞬移落地或承受重击时在原地留下嘲讽敌军火力的全息特工诱饵，消散时自爆电盲周围敌人。"
	},
	"uni_scavenger_magnet": {
		"id": "uni_scavenger_magnet", "pool": "universal", "rarity": "COMMON",
		"name": "战场纳米虹吸磁芯",
		"desc": "每次击杀敌人自动吸收纳米修复能量回复+9生命与+16护甲，并有30%概率额外骇取+8战术信用点。"
	},
	"uni_bounty_scanner": {
		"id": "uni_bounty_scanner", "pool": "universal", "rarity": "COMMON",
		"name": "高危目标悬赏目镜",
		"desc": "每房自动标记最强敌军为金色悬赏目标；将其击杀立即爆出+35信用点、补满弹匣并释放振奋护盾波！"
	},
	"uni_graze_chrono": {
		"id": "uni_graze_chrono", "pool": "universal", "rarity": "RARE",
		"name": "擦弹神经反射加速器",
		"desc": "侧头或走位使敌方子弹擦过头部0.6m内未命中时，触发2.2秒神经子弹时间：全场敌军与弹幕减速至40%！"
	},
	"uni_emp_reactive_plate": {
		"id": "uni_emp_reactive_plate", "pool": "universal", "rarity": "RARE",
		"name": "反应式EMP爆破装甲",
		"desc": "护甲被击破瞬间释放8.5m全方位电磁脉冲：瞬间蒸发周围全部敌方子弹、粉碎敌军护盾并瘫痪敌群2.5秒！"
	},
	"uni_nanite_heal_zone": {
		"id": "uni_nanite_heal_zone", "pool": "universal", "rarity": "RARE",
		"name": "击杀纳米医疗力场桩",
		"desc": "每完成3次击杀在脚下展开2.5m全息医疗阵（持续6秒）：每秒回复10生命16护甲，站在阵内射击附加等离子灼烧。"
	},
	"uni_blackmarket_vip": {
		"id": "uni_blackmarket_vip", "pool": "universal", "rarity": "RARE",
		"name": "暗网黑市骇客通行证",
		"desc": "立即获得+45信用点；黑市商店所有藏品与服务永久75折，且每次进店获得1次免费货架刷新与+40津贴！"
	},
	"uni_tesla_shoulder_coil": {
		"id": "uni_tesla_shoulder_coil", "pool": "universal", "rarity": "EPIC",
		"name": "神盾肩载特斯拉防空圈",
		"desc": "左肩电弧线圈每2秒自动发射激光拦截飞向你的敌方子弹，或自动电击5m内最近敌军造成80点破盾伤害！"
	},
	"uni_elite_trophy_hunter": {
		"id": "uni_elite_trophy_hunter", "pool": "universal", "rarity": "EPIC",
		"name": "弑神者战利品解剖仪",
		"desc": "所有战后藏品终端永久升级为【4选1】！击败精英节点额外获得+65信用点并永久提升本局+25最大护甲。"
	},
	"uni_phoenix_aegis_core": {
		"id": "uni_phoenix_aegis_core", "pool": "universal", "rarity": "LEGENDARY",
		"name": "涅槃应急力场反应堆",
		"desc": "濒死时锁血不灭、瞬间回满护甲与50生命并开启3.5秒无敌金盾，同时释放15m太阳耀斑核爆清空弹幕重创全场！"
	},
	"uni_overlord_exo_link": {
		"id": "uni_overlord_exo_link", "pool": "universal", "rarity": "LEGENDARY",
		"name": "神盾统帅外骨骼神经链",
		"desc": "击杀叠加统帅超频（最高5层）：提供极速气垫与自动回弹、3层周身自动落雷、5层所有子弹附带1.8m电浆爆炸！"
	}
}

# ==============================================================================
# 8 INTERACTIVE SCI-FI LABORATORY RANDOM EVENTS
# ==============================================================================
const EVENTS := [
	{
		"id": "rogue_bioprinter",
		"title": "失控的生物纳米打印舱 | ROGUE BIO-PRINTER",
		"desc": "低温医疗室角落的一台军用纳米打印舱闪烁着紫光，舱内悬浮着一枚高阶战术藏品芯片，但维生激光探针正处于过载抽血状态。",
		"choices": [
			{"label": "【强行夺取芯片】承受 22 点生命伤害（不致死），立即获得 1 件 [史诗 EPIC] 藏品！", "action": "hp_for_epic", "color": Color(0.78, 0.38, 1.0)},
			{"label": "【导出备用营养液】安全回复 +35 生命值并获得 +40 信用点 ₵", "action": "heal_and_credits", "color": Color(0.24, 0.96, 0.58)},
			{"label": "【拆解超导电容】直接回收 +80 信用点 ₵", "action": "gain_80_credits", "color": Color(1.0, 0.78, 0.24)}
		]
	},
	{
		"id": "fallen_vanguard",
		"title": "阵亡先锋特工的武器挂架 | FALLEN VANGUARD'S RACK",
		"desc": "你在防爆门后发现神盾第4突击小队特工的遗物，他的专属武器改装箱与战术雷袋完好无损，防篡改电击锁仍在运作。",
		"choices": [
			{"label": "【撬开专属武器改装箱】损失 12 生命，弹出当前主武器专属藏品（稀有+）自选！", "action": "primary_pool_draft", "color": Color(0.22, 0.88, 1.0)},
			{"label": "【回收战术雷袋与密钥】本局手雷上限永久 +1（补满手雷）并获得 +60 信用点 ₵", "action": "grenade_cap_and_credits", "color": Color(1.0, 0.65, 0.18)},
			{"label": "【回收神盾身份铭牌】回复 +25 生命，获得 +35 局外永久神盾核心 CORES", "action": "meta_cores_gift", "color": Color(0.32, 0.96, 0.72)}
		]
	},
	{
		"id": "blackmarket_roulette",
		"title": "暗网AI军火商的盲盒轮盘 | DARKNET BLIND ROULETTE",
		"desc": "走廊全息屏切入加密频道，蒙面AI军火商推销三个信号屏蔽的军用空投箱：“稳健采购，还是豪赌一把最高权限神装，特工？”",
		"choices": [
			{"label": "【支付 50 ₵ 开启标准军用箱】稳健获得 1 件 [稀有 RARE] 藏品（余额不足则扣15生命）", "action": "buy_rare_box", "color": Color(0.22, 0.88, 1.0)},
			{"label": "【豪赌 85 ₵ 冲击最高权限箱】65%概率直出 [传说 LEGENDARY] 藏品！35%出普通藏品", "action": "gamble_legendary", "color": Color(1.0, 0.48, 0.16)},
			{"label": "【反向骇入勒索终端】60%概率窃取 +100 ₵；40%概率触发防火墙损失 16 生命", "action": "hack_terminal", "color": Color(0.78, 0.42, 1.0)}
		]
	},
	{
		"id": "plasma_conduit",
		"title": "高压电浆反应堆泄漏阀 | PLASMA REACTOR CONDUIT",
		"desc": "破裂的主管道喷涌着高能粒子流，控制台显示若手动压下冷却阀，溢出的奇异粒子可直接镀层在武器核心或配枪系统上。",
		"choices": [
			{"label": "【顶着辐射锁死主阀门】本局最大生命上限 -15，获得 1 件 [史诗 EPIC] 藏品 + 55 ₵", "action": "maxhp_for_epic", "color": Color(0.82, 0.38, 1.0)},
			{"label": "【将配枪与手雷伸入粒子流】零损耗！从 [配枪/手雷专属池] 三选一装载 1 件藏品", "action": "sidearm_pool_draft", "color": Color(1.0, 0.68, 0.22)},
			{"label": "【绕行无菌维护通道】回复 +28 生命并补满战术护甲", "action": "safe_bypass", "color": Color(0.24, 0.96, 0.58)}
		]
	},
	{
		"id": "exo_rig_frame",
		"title": "TITAN级原型外骨骼试验架 | PROTOTYPE EXO-FRAME",
		"desc": "机库中央矗立着一台未拆封的原型外骨骼校准台，可将你的护甲能量矩阵重编译为极端狂战火力或重装钢铁壁垒。",
		"choices": [
			{"label": "【狂战士过载协议】最大护甲减半，立即连拿 2 件藏品（1 稀有 RARE + 1 史诗 EPIC）！", "action": "berserk_two_relics", "color": Color(1.0, 0.42, 0.20)},
			{"label": "【重装堡垒协议】本局最大护甲永久 +45、最大生命 +20，并立即回满全部状态！", "action": "fortress_armor", "color": Color(0.22, 0.88, 1.0)},
			{"label": "【拆卸试验台高能电池】获得 +70 信用点 ₵", "action": "gain_70_credits", "color": Color(1.0, 0.78, 0.24)}
		]
	},
	{
		"id": "quantum_transmuter",
		"title": "量子物质升华熔炉 | QUANTUM TRANSMUTER",
		"desc": "科研区的量子重组熔炉可将低阶战术芯片或信用点坍缩升华为高维传说造物。",
		"choices": [
			{"label": "【芯片升华】献祭身上 1 件最低阶藏品（无则扣18生命），自选 1 件 [史诗/传说] 高阶藏品！", "action": "transmute_relic_up", "color": Color(1.0, 0.52, 0.16)},
			{"label": "【信用点铸造】投入 120 ₵（不足则全投+补扣生命）直接锻造 1 件 [传说 LEGENDARY] 藏品！", "action": "forge_legendary", "color": Color(1.0, 0.42, 0.14)},
			{"label": "【提取超导冷却液】获得 +50 信用点 ₵ 并回复 +20 生命", "action": "coolant_extract", "color": Color(0.28, 0.95, 0.65)}
		]
	},
	{
		"id": "dormant_sentinel",
		"title": "休眠中的黄金精英典狱长 | DORMANT ELITE WARDEN",
		"desc": "军械库中央锁着一尊挂载高阶战利品箱的精英典狱长重装机兵，它的主电源尚未完全激活——趁机潜行顺走补给，还是拉响警报猎杀它？",
		"choices": [
			{"label": "【拉响警报：正面突袭猎杀！】当场激活受损精英战，胜利必得 +110 ₵ 与 [史诗/传说] 藏品自选！", "action": "ambush_elite_fight", "color": Color(1.0, 0.34, 0.24)},
			{"label": "【静默撬锁顺走外挂箱】不触发战斗，免费获得 1 件 [普通/稀有] 藏品与 +40 ₵", "action": "stealth_loot", "color": Color(0.24, 0.90, 1.0)}
		]
	},
	{
		"id": "athena_trial",
		"title": "战术AI“雅典娜”的枪法试炼 | ATHENA'S MARKSMAN TRIAL",
		"desc": "训练舱残存的AI教官“雅典娜”亮出全息认证终端：“接受高强度精准校准协议，或是直接领取标准勤务补给？”",
		"choices": [
			{"label": "【过载神经校准】主武器永久精校 Lv+1（伤害+18%/弹容+20%）并获 1 件 [稀有 RARE] 藏品（扣15生命）", "action": "neural_calibrate", "color": Color(0.32, 0.94, 1.0)},
			{"label": "【领取标准特工补给包】获得 1 件 [普通 COMMON] 藏品、+35 ₵ 并回复 +20 生命", "action": "standard_supply", "color": Color(0.26, 0.96, 0.62)}
		]
	}
]

static func get_active_pools_for_primary(primary_id: String) -> Array[String]:
	return [primary_id, "sidearm_grenade", "universal"]

static func get_eligible_relic_ids(primary_id: String, owned_relics: Dictionary, filter_pool: String = "", min_rarity: String = "", exact_rarity: String = "") -> Array[String]:
	var allowed_pools := get_active_pools_for_primary(primary_id)
	var min_rank := _rarity_rank(min_rarity) if not min_rarity.is_empty() else 0
	var out: Array[String] = []
	for rid in RELICS.keys():
		if owned_relics.has(rid):
			continue
		var r: Dictionary = RELICS[rid]
		var pool := str(r["pool"])
		if not filter_pool.is_empty():
			if pool != filter_pool:
				continue
		elif not allowed_pools.has(pool):
			continue
		var rar := str(r["rarity"])
		if not exact_rarity.is_empty() and rar != exact_rarity:
			continue
		if _rarity_rank(rar) < min_rank:
			continue
		out.append(rid)
	return out

static func roll_weighted_relics(
	rng: RandomNumberGenerator,
	primary_id: String,
	owned_relics: Dictionary,
	count: int = 3,
	is_elite_or_high: bool = false,
	filter_pool: String = "",
	min_rarity: String = ""
) -> Array[String]:
	var chosen: Array[String] = []
	var temp_exclude := owned_relics.duplicate()

	for _i in range(count):
		var target_rar := _roll_rarity_tier(rng, is_elite_or_high, min_rarity)
		var candidates := get_eligible_relic_ids(primary_id, temp_exclude, filter_pool, min_rarity, target_rar)
		if candidates.is_empty():
			candidates = get_eligible_relic_ids(primary_id, temp_exclude, filter_pool, min_rarity, "")
		if candidates.is_empty():
			candidates = get_eligible_relic_ids(primary_id, temp_exclude, "", "", "")
		if candidates.is_empty():
			break
		var pick := candidates[rng.randi_range(0, candidates.size() - 1)]
		chosen.append(pick)
		temp_exclude[pick] = 1
	return chosen

static func _roll_rarity_tier(rng: RandomNumberGenerator, is_elite: bool, min_rarity: String) -> String:
	var roll := rng.randf() * 100.0
	var tier := "COMMON"
	if is_elite:
		if roll < 12.0:
			tier = "LEGENDARY"
		elif roll < 42.0:
			tier = "EPIC"
		elif roll < 82.0:
			tier = "RARE"
		else:
			tier = "COMMON"
	else:
		if roll < 4.0:
			tier = "LEGENDARY"
		elif roll < 18.0:
			tier = "EPIC"
		elif roll < 50.0:
			tier = "RARE"
		else:
			tier = "COMMON"

	if not min_rarity.is_empty() and _rarity_rank(tier) < _rarity_rank(min_rarity):
		return min_rarity
	return tier

static func _rarity_rank(rar: String) -> int:
	match rar:
		"RARE": return 1
		"EPIC": return 2
		"LEGENDARY": return 3
		_: return 0

static func get_relic_color(relic_id: String) -> Color:
	if not RELICS.has(relic_id):
		return Color.WHITE
	var rar := str(RELICS[relic_id]["rarity"])
	return RARITY_COLORS.get(rar, Color.WHITE)

static func get_shop_price(relic_id: String, has_vip_discount: bool, is_flash_sale: bool = false) -> int:
	if not RELICS.has(relic_id):
		return 80
	var rar := str(RELICS[relic_id]["rarity"])
	var base := float(SHOP_PRICES.get(rar, 80))
	if is_flash_sale:
		base *= 0.60
	if has_vip_discount:
		base *= 0.75
	return maxi(15, int(round(base)))
