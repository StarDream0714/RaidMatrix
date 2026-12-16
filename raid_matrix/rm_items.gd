extends RefCounted
## Raid Matrix 技能总表：4 个专精核心技能 + 24 个常规技能 + 4 个团本终极技 = 32 个。
## 四阶下标：0 铜 / 1 银 / 2 金 / 3 钻；desc 为主效果，extra 为额外 / 联动 / 战斗成长效果；crit 为暴击率小数。

const TIER_MAX := 3
const TIER_MULT: Array[float] = [1.0, 1.45, 2.0, 2.75]

const ITEMS: Dictionary = {
	# ── 4 个专精核心技能（1 格，不可出售）──────────────────────────────────────────
	"item_core_frost_aegis": {
		"id": "item_core_frost_aegis", "name": "霜壁守护", "size": 1, "category": "ARMOR", "cost": 0, "pool_role": "TANK", "crit": 0.05,
		"cooldown": 3.5, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": true, "is_artifact": false, "min_tier": 0,
		"desc": "自身获得 85 护盾，并为下方相邻技能充能 0.8 秒。",
		"extra": "每次触发永久 +8 护盾；自身受击累计 3 次或触发时，为下方相邻技能充能。",
		"t_cd": [3.5, 3.3, 3.1, 2.8], "t_shield": [85, 125, 175, 240], "t_charge": [0.8, 1.0, 1.3, 1.6],
	},
	"item_core_cleave_axe": {
		"id": "item_core_cleave_axe", "name": "破锋顺劈", "size": 1, "category": "WEAPON", "cost": 0, "pool_role": "MELEE", "crit": 0.10,
		"cooldown": 3.0, "internal_cd": 0.0, "directions": ["UP", "DOWN"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": true, "is_artifact": false, "min_tier": 0,
		"desc": "造成 75 伤害；每份来自上方的充能使本次伤害 +25％，并为下方相邻技能施加加速 1.5 秒。",
		"extra": "每次受到上方充能，本次战斗永久 +12 伤害，并为下方相邻技能施加加速 1.5 秒。",
		"t_cd": [3.0, 2.8, 2.6, 2.4], "t_dmg": [75, 110, 155, 220], "t_charge": [1.5, 1.8, 2.2, 2.6],
	},
	"item_core_pyro_staff": {
		"id": "item_core_pyro_staff", "name": "炎爆术", "size": 1, "category": "WEAPON", "cost": 0, "pool_role": "CASTER", "crit": 0.12,
		"cooldown": 4.5, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": true, "is_artifact": false, "min_tier": 0,
		"desc": "造成 115 伤害并附加 5 层灼烧。",
		"extra": "每次触发本次战斗永久 +1 灼烧；首领处于暴露时，本次伤害额外 +50％。",
		"t_cd": [4.5, 4.2, 3.9, 3.5], "t_dmg": [115, 165, 230, 320], "t_stacks": [5, 7, 10, 14],
	},
	"item_core_holy_prayer": {
		"id": "item_core_holy_prayer", "name": "圣光祈祷", "size": 1, "category": "SPELL", "cost": 0, "pool_role": "HEALER", "crit": 0.05,
		"cooldown": 4.0, "internal_cd": 0.0, "directions": ["UP"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": true, "is_artifact": false, "min_tier": 0,
		"desc": "为生命百分比最低的存活队友回复 110 生命，并驱散 1 层剧毒与 1 层灼烧。",
		"extra": "每次触发本次战斗永久 +8 治疗；上方相邻技能每次触发，本核心技能充能。",
		"t_cd": [4.0, 3.8, 3.5, 3.2], "t_heal": [110, 155, 215, 300], "t_charge": [0.6, 0.8, 1.0, 1.3],
	},
	# ── 24 个常规技能 ───────────────────────────────────────────────────────────
	"item_thorn_mail": {
		"id": "item_thorn_mail", "name": "荆棘反刺", "size": 1, "category": "TOTEM", "cost": 5, "pool_role": "TANK", "crit": 0.0,
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["RIGHT"], "trigger_mode": "PASSIVE", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "自身每次受到首领攻击，反弹 25 伤害。",
		"extra": "反弹后为右侧相邻技能充能 0.5 秒。",
		"t_dmg": [25, 40, 60, 90], "t_charge": [0.5, 0.7, 0.9, 1.2],
	},
	"item_frost_hammer": {
		"id": "item_frost_hammer", "name": "霜冻重击", "size": 1, "category": "TACTIC", "cost": 6, "pool_role": "TANK", "crit": 0.05,
		"cooldown": 0.0, "internal_cd": 10.0, "directions": [], "trigger_mode": "CONDITION", "default_condition": "BOSS_CASTING_ULTIMATE",
		"selectable_conditions": ["BOSS_CASTING_ULTIMATE", "BOSS_NORMAL_CD_GTE_80"],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "首领吟唱大招时，破招 1 格并造成 60 伤害。",
		"extra": "当常规技能冷却过半时触发，改为冻结该技能槽 2.0 秒。",
		"t_dmg": [60, 90, 130, 185],
	},
	"item_resolve_emblem": {
		"id": "item_resolve_emblem", "name": "坚毅壁垒", "size": 1, "category": "ARMOR", "cost": 5, "pool_role": "TANK", "crit": 0.05,
		"cooldown": 4.0, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "自身获得 60 护盾，下方相邻队友获得 35 护盾。",
		"extra": "护盾值随品阶提升，为下方队友分担前排压力。",
		"t_shield": [60, 90, 130, 185],
	},
	"item_frost_banner": {
		"id": "item_frost_banner", "name": "凛冬领域", "size": 2, "category": "SPELL", "cost": 8, "pool_role": "TANK", "crit": 0.05,
		"cooldown": 5.0, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "冻结随机 1 个首领常规技能槽 2.0 秒。",
		"extra": "下方相邻技能获得 2.0 秒加速。",
		"t_cd": [5.0, 4.6, 4.2, 3.8], "t_charge": [2.0, 2.5, 3.0, 3.6],
	},
	"item_taunt_roar": {
		"id": "item_taunt_roar", "name": "挑衅怒吼", "size": 1, "category": "TACTIC", "cost": 6, "pool_role": "MELEE", "crit": 0.05,
		"cooldown": 0.0, "internal_cd": 8.0, "directions": ["UP"], "trigger_mode": "CONDITION", "default_condition": "ALLY_ABOVE_VULNERABLE_GTE_4",
		"selectable_conditions": ["ALLY_ABOVE_VULNERABLE_GTE_4", "ALLY_ABOVE_HP_LT_40_PCT", "BOSS_CASTING_ULTIMATE"],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "嘲讽首领 6.5 秒，并为自身提供 100 护盾。",
		"extra": "嘲讽期间把首领攻击拉向自身，保护脆弱队友。",
		"t_shield": [100, 145, 200, 280],
	},
	"item_whetstone": {
		"id": "item_whetstone", "name": "狂热战意", "size": 1, "category": "TOTEM", "cost": 5, "pool_role": "MELEE", "crit": 0.0,
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["LEFT", "RIGHT"], "trigger_mode": "PASSIVE", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "左右相邻武器技能伤害 +30％。",
		"extra": "左右相邻武器技能每次暴击永久获得 +8 伤害。",
		"t_dmg": [30, 42, 56, 75],
	},
	"item_armor_dagger": {
		"id": "item_armor_dagger", "name": "破甲突刺", "size": 1, "category": "WEAPON", "cost": 5, "pool_role": "MELEE", "crit": 0.25,
		"cooldown": 2.2, "internal_cd": 0.0, "directions": ["RIGHT"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "造成 38 伤害，暴击时为右侧相邻技能充能 0.5 秒。",
		"extra": "暴击时造成 1.5 倍伤害，本次战斗永久 +8 伤害与 +5％ 暴击率，并给右侧相邻技能充能。",
		"t_dmg": [38, 56, 82, 118], "t_charge": [0.5, 0.7, 0.9, 1.2],
	},
	"item_resonance_drum": {
		"id": "item_resonance_drum", "name": "战意共鸣", "size": 2, "category": "TOTEM", "cost": 8, "pool_role": "MELEE", "crit": 0.0,
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["UP", "DOWN"], "trigger_mode": "PASSIVE", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "上方相邻技能触发时，为下方相邻技能充能 0.5 秒。",
		"extra": "下方相邻技能触发时，自身回复 25 生命。",
		"t_charge": [0.5, 0.7, 0.95, 1.25], "t_heal": [25, 38, 55, 80],
	},
	"item_frost_bolt": {
		"id": "item_frost_bolt", "name": "冰霜箭", "size": 1, "category": "WEAPON", "cost": 6, "pool_role": "CASTER", "crit": 0.08,
		"cooldown": 3.0, "internal_cd": 0.0, "directions": [], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "造成 45 伤害，并随机冻结 1 个首领技能槽 1.5 秒。",
		"extra": "首领吟唱大招时优先命中大招槽，并削减 1 格破招盾。",
		"t_dmg": [45, 68, 98, 140],
	},
	"item_flame_catalyst": {
		"id": "item_flame_catalyst", "name": "爆燃引爆", "size": 1, "category": "SPELL", "cost": 6, "pool_role": "CASTER", "crit": 0.05,
		"cooldown": 4.5, "internal_cd": 0.0, "directions": [], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "立刻额外结算一次首领当前灼烧伤害，并附加 4 层灼烧。",
		"extra": "灼烧层数越高，额外结算的伤害越高。",
		"t_stacks": [4, 6, 9, 13],
	},
	"item_arcane_orb": {
		"id": "item_arcane_orb", "name": "奥术充能", "size": 1, "category": "TOTEM", "cost": 6, "pool_role": "CASTER", "crit": 0.0,
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["LEFT"], "trigger_mode": "PASSIVE", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "左侧相邻技能每触发 3 次，对首领造成 140 伤害。",
		"extra": "左侧相邻技能每触发 3 次释放一次，且每次释放永久 +35 伤害。",
		"t_dmg": [140, 205, 290, 410],
	},
	"item_execute_blades": {
		"id": "item_execute_blades", "name": "奥能斩杀", "size": 1, "category": "TACTIC", "cost": 7, "pool_role": "CASTER", "crit": 0.15,
		"cooldown": 0.0, "internal_cd": 8.0, "directions": [], "trigger_mode": "CONDITION", "default_condition": "BOSS_EXPOSED_OR_HP_LT_35",
		"selectable_conditions": ["BOSS_EXPOSED_OR_HP_LT_35", "BOSS_EXPOSED", "BOSS_HP_LT_35"],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "连发 3 次，每次造成 70 伤害。",
		"extra": "首领暴露或生命低于 35％ 时触发，趁势扩大爆发。",
		"t_dmg": [70, 105, 150, 215],
	},
	"item_cleanse_chime": {
		"id": "item_cleanse_chime", "name": "神圣净化", "size": 1, "category": "TACTIC", "cost": 6, "pool_role": "HEALER", "crit": 0.05,
		"cooldown": 0.0, "internal_cd": 5.0, "directions": [], "trigger_mode": "CONDITION", "default_condition": "ANY_ALLY_DEBUFF_GTE_3_OR_FROZEN",
		"selectable_conditions": ["ANY_ALLY_DEBUFF_GTE_3_OR_FROZEN", "ANY_ALLY_FROZEN", "ANY_ALLY_POISON_GTE_3"],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "驱散全队 3 层减益，并全队回复 40 生命。",
		"extra": "任意队友减益层数过高或被冻结时触发，及时化解危机。",
		"t_heal": [40, 60, 90, 130], "t_stacks": [3, 4, 5, 6],
	},
	"item_life_spring": {
		"id": "item_life_spring", "name": "回春术", "size": 2, "category": "SPELL", "cost": 8, "pool_role": "HEALER", "crit": 0.05,
		"cooldown": 4.5, "internal_cd": 0.0, "directions": ["UP"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "全队获得 4 层再生。",
		"extra": "上方相邻技能获得 2.5 秒加速。",
		"t_stacks": [4, 6, 8, 11], "t_charge": [2.5, 3.0, 3.6, 4.2],
	},
	"item_wind_hourglass": {
		"id": "item_wind_hourglass", "name": "时光加速", "size": 1, "category": "SPELL", "cost": 6, "pool_role": "HEALER", "crit": 0.05,
		"cooldown": 3.5, "internal_cd": 0.0, "directions": ["UP", "LEFT"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "上方相邻与左侧相邻技能各充能 1.2 秒。",
		"extra": "纯充能辅助，不直接造成伤害。",
		"t_charge": [1.2, 1.5, 1.9, 2.4],
	},
	"item_revive_emblem": {
		"id": "item_revive_emblem", "name": "战地复苏", "size": 1, "category": "TACTIC", "cost": 8, "pool_role": "HEALER", "crit": 0.05,
		"cooldown": 0.0, "internal_cd": 999.0, "directions": [], "trigger_mode": "CONDITION", "default_condition": "ANY_ALLY_DOWNED",
		"selectable_conditions": ["ANY_ALLY_DOWNED"],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "每场限 1 次：复活阵亡队友至 35％ 最大生命，并给予 120 护盾。",
		"extra": "只在队友阵亡时触发，是绝境翻盘的关键保险。",
		"t_shield": [120, 170, 240, 330],
	},
	"item_mirror_shield": {
		"id": "item_mirror_shield", "name": "法术反射", "size": 1, "category": "ARMOR", "cost": 5, "pool_role": "TANK", "crit": 0.05,
		"cooldown": 4.0, "internal_cd": 0.0, "directions": ["RIGHT"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "自身获得 55 护盾，并解除本行 1 个冻结。",
		"extra": "为右侧相邻技能施加 1.5 秒加速。",
		"t_shield": [55, 82, 120, 170], "t_charge": [1.5, 2.0, 2.5, 3.0],
	},
	"item_bastion_totem": {
		"id": "item_bastion_totem", "name": "钢铁防线", "size": 2, "category": "TOTEM", "cost": 7, "pool_role": "TANK", "crit": 0.0,
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "PASSIVE", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "自身与下方相邻队友受到的直接伤害降低 15％。",
		"extra": "自身每受击 2 次，为下方相邻技能充能 0.6 秒。",
		"t_dmg": [15, 20, 26, 32], "t_charge": [0.6, 0.8, 1.0, 1.3],
	},
	"item_vamp_cleaver": {
		"id": "item_vamp_cleaver", "name": "嗜血狂斩", "size": 2, "category": "WEAPON", "cost": 7, "pool_role": "MELEE", "crit": 0.12,
		"cooldown": 3.2, "internal_cd": 0.0, "directions": ["UP"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "造成 85 伤害，并回复 35％ 伤害值生命。",
		"extra": "每次触发本次战斗永久 +12 伤害；上方相邻技能触发时额外 +15％。",
		"t_dmg": [85, 125, 175, 245],
	},
	"item_interrupt_kick": {
		"id": "item_interrupt_kick", "name": "断招飞踢", "size": 1, "category": "TACTIC", "cost": 6, "pool_role": "MELEE", "crit": 0.05,
		"cooldown": 0.0, "internal_cd": 8.0, "directions": ["RIGHT"], "trigger_mode": "CONDITION", "default_condition": "BOSS_CASTING_ULTIMATE",
		"selectable_conditions": ["BOSS_CASTING_ULTIMATE"],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "首领吟唱大招时，打断 1 格破招盾并造成 75 伤害。",
		"extra": "打断后为右侧相邻技能充能 0.8 秒。",
		"t_dmg": [75, 110, 155, 220], "t_charge": [0.8, 1.0, 1.3, 1.6],
	},
	"item_venom_flask": {
		"id": "item_venom_flask", "name": "剧毒魔液", "size": 1, "category": "SPELL", "cost": 6, "pool_role": "CASTER", "crit": 0.05,
		"cooldown": 3.4, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "给首领附加 5 层剧毒。",
		"extra": "为下方相邻技能充能 0.6 秒。",
		"t_stacks": [5, 7, 10, 14], "t_charge": [0.6, 0.8, 1.0, 1.3],
	},
	"item_time_prism": {
		"id": "item_time_prism", "name": "时间扭曲", "size": 2, "category": "TOTEM", "cost": 7, "pool_role": "CASTER", "crit": 0.0,
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["LEFT", "RIGHT"], "trigger_mode": "PASSIVE", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "左邻每触发 1 次，立即为右邻充能 0.4 秒。",
		"extra": "同时给右邻附加 1.0 秒加速。",
		"t_charge": [0.4, 0.6, 0.8, 1.1],
	},
	"item_aegis_ward": {
		"id": "item_aegis_ward", "name": "圣盾庇护", "size": 1, "category": "SPELL", "cost": 6, "pool_role": "HEALER", "crit": 0.05,
		"cooldown": 4.2, "internal_cd": 0.0, "directions": ["UP"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "全队获得 55 护盾，并解除全队 1 个冻结。",
		"extra": "为上方相邻技能充能 0.6 秒。",
		"t_shield": [55, 80, 115, 160], "t_charge": [0.6, 0.8, 1.0, 1.3],
	},
	"item_spirit_link": {
		"id": "item_spirit_link", "name": "灵魂链接", "size": 2, "category": "TOTEM", "cost": 7, "pool_role": "HEALER", "crit": 0.0,
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["UP"], "trigger_mode": "PASSIVE", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": false, "min_tier": 0,
		"desc": "上方相邻技能每触发 1 次，为生命最低的队友回复 30 生命。",
		"extra": "同时为目标附加 1 层再生。",
		"t_heal": [30, 45, 65, 95], "t_stacks": [1, 2, 2, 3],
	},
	# ── 4 个 3 格传说团本终极技（金阶解锁）──────────────────────────────────────────
	"item_relic_colossus_wall": {
		"id": "item_relic_colossus_wall", "name": "泰坦堡垒", "size": 3, "category": "ARMOR", "cost": 14, "pool_role": "TANK", "crit": 0.05,
		"cooldown": 4.5, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": true, "min_tier": 2,
		"desc": "自身获得 160 护盾。",
		"extra": "下方全部相邻技能充能 0.9 秒并加速 2.0 秒。",
		"t_shield": [160, 190, 220, 320], "t_charge": [0.9, 1.0, 1.2, 1.6],
	},
	"item_relic_godslayer_blades": {
		"id": "item_relic_godslayer_blades", "name": "弑神乱舞", "size": 3, "category": "WEAPON", "cost": 14, "pool_role": "MELEE", "crit": 0.25,
		"cooldown": 3.2, "internal_cd": 0.0, "directions": ["UP", "DOWN"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": true, "min_tier": 2,
		"desc": "造成 120 伤害，暴击时为下方全部相邻技能充能 0.6 秒。",
		"extra": "上方任意技能触发时本终极技充能 0.5 秒。",
		"t_dmg": [120, 150, 180, 260], "t_charge": [0.6, 0.8, 1.0, 1.4],
	},
	"item_relic_astral_cannon": {
		"id": "item_relic_astral_cannon", "name": "星界湮灭", "size": 3, "category": "WEAPON", "cost": 14, "pool_role": "CASTER", "crit": 0.15,
		"cooldown": 5.5, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": true, "min_tier": 2,
		"desc": "造成 220 伤害，并附加 6 层灼烧。",
		"extra": "首领正在吟唱大招时，直接打碎 2 格破招盾。",
		"t_dmg": [220, 270, 320, 460], "t_stacks": [6, 8, 10, 15],
	},
	"item_relic_world_tree": {
		"id": "item_relic_world_tree", "name": "生命礼赞", "size": 3, "category": "SPELL", "cost": 14, "pool_role": "HEALER", "crit": 0.05,
		"cooldown": 4.5, "internal_cd": 0.0, "directions": ["UP"], "trigger_mode": "CD", "default_condition": "", "selectable_conditions": [],
		"is_core": false, "is_artifact": true, "min_tier": 2,
		"desc": "全队回复 120 生命，驱散 4 层减益，并附加 4 层再生。",
		"extra": "上方相邻技能每触发 1 次，本终极技充能 0.5 秒。",
		"t_heal": [120, 150, 180, 260], "t_stacks": [4, 5, 6, 9],
	},
}

## 四阶查值：优先取 t_<key>[tier]；该数组缺省时按 TIER_MULT 缩放 fallback。
static func tier_val(item_id: String, key: String, tier: int, fallback: float = 0.0) -> float:
	var t: int = clampi(tier, 0, TIER_MAX)
	var arr: Variant = (ITEMS.get(item_id, {}) as Dictionary).get("t_" + key, null)
	if arr is Array and (arr as Array).size() > t:
		return float((arr as Array)[t])
	return fallback * TIER_MULT[t]

## 有效冷却：直接返回该阶基础冷却（保留 _mods 参数兼容旧调用，不再受宝石影响）。
static func effective_cd(item_id: String, tier: int, _mods: Dictionary = {}) -> float:
	var t: int = clampi(tier, 0, TIER_MAX)
	var item: Dictionary = ITEMS.get(item_id, {}) as Dictionary
	var arr: Variant = item.get("t_cd", null)
	if arr is Array and (arr as Array).size() > t:
		return float((arr as Array)[t])
	return float(item.get("cooldown", 0.0))
