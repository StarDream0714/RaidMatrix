extends RefCounted
## Raid Matrix（团队纵横矩阵）MVP v0.1 数据与常量。
## 双表严格解耦：HEROES 只声明 default_core_id，CORES 不感知英雄。
## 逻辑层只读本文件取数，禁止散落硬编码。

# ── 全局架构常量 ──────────────────────────────────────────────────────────────
const MAX_SLOTS := 6
const ROWS := 4
const FIXED_DT := 0.05
const ENRAGE_TIME := 30.0
const ENRAGE_STEP := 2.0
const THAW_IMMUNITY_SEC := 5.0
const TRIGGER_MIN_GAP := 0.15
const VULN_DURATION := 9.0
const EXPOSED_DURATION := 2.5
const START_GOLD := 12
const STAGE1_REWARD_GOLD := 14
const REROLL_COST := 2
const REVIVE_COINS := 3
const STASH_SIZE := 4
const FONT_PATH := "res://assets/fonts/NotoSansSC-VF.ttf"

# ── 英雄表（仅引用 core id，不内嵌核心数值）────────────────────────────────────
const HERO_ORDER: Array[String] = ["hero_paladin", "hero_berserker", "hero_arcanist", "hero_priest"]

const HEROES: Dictionary = {
	"hero_paladin": {"id": "hero_paladin", "name": "铁壁骑士", "default_core_id": "core_frost_wall", "theme_color": Color("#4A90E2")},
	"hero_berserker": {"id": "hero_berserker", "name": "狂战先锋", "default_core_id": "core_blade_edge", "theme_color": Color("#E05A47")},
	"hero_arcanist": {"id": "hero_arcanist", "name": "星火秘术师", "default_core_id": "core_arcane_spark", "theme_color": Color("#9B59B6")},
	"hero_priest": {"id": "hero_priest", "name": "圣泉牧师", "default_core_id": "core_holy_fount", "theme_color": Color("#2ECC71")},
}

# ── 核心表（独立于英雄，只描述核心自身）──────────────────────────────────────
const CORES: Dictionary = {
	"core_frost_wall": {
		"id": "core_frost_wall", "name": "霜壁核心", "role": "TANK", "max_hp": 800,
		"core_item_id": "item_core_frost_aegis", "shop_tag_weights": {"ARMOR": 3, "TACTIC": 2, "TOTEM": 1},
	},
	"core_blade_edge": {
		"id": "core_blade_edge", "name": "破锋核心", "role": "MELEE", "max_hp": 600,
		"core_item_id": "item_core_cleave_axe", "shop_tag_weights": {"WEAPON": 3, "TACTIC": 2, "TOTEM": 2},
	},
	"core_arcane_spark": {
		"id": "core_arcane_spark", "name": "奥能核心", "role": "CASTER", "max_hp": 500,
		"core_item_id": "item_core_pyro_staff",
		"shop_tag_weights": {"WEAPON": 3, "SPELL": 2, "TOTEM": 2, "TACTIC": 1},
	},
	"core_holy_fount": {
		"id": "core_holy_fount", "name": "圣典核心", "role": "HEALER", "max_hp": 500,
		"core_item_id": "item_core_holy_prayer",
		"shop_tag_weights": {"SPELL": 3, "TACTIC": 3, "TOTEM": 1},
	},
}

# ── 道具表（4 件专精核心 + 16 件基础道具）────────────────────────────────────
const ITEMS: Dictionary = {
	# 4 件不可出售专精核心：占 2 格，cost = 0，is_core = true。
	"item_core_frost_aegis": {
		"id": "item_core_frost_aegis", "name": "霜壁护盾核心", "size": 2, "category": "ARMOR", "cost": 0,
		"cooldown": 3.5, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": true, "pool_role": "TANK",
		"desc": "自身 +85 护盾；每次触发或自身受击累计 3 次时，为下方相邻道具充能 0.8s。",
	},
	"item_core_cleave_axe": {
		"id": "item_core_cleave_axe", "name": "破锋战斧核心", "size": 2, "category": "WEAPON", "cost": 0,
		"cooldown": 3.0, "internal_cd": 0.0, "directions": ["UP", "DOWN"], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": true, "pool_role": "MELEE",
		"desc": "造成 75 伤害；每吃 1 次来自上方的充能，本次伤害 +25%，并为下方相邻道具提供 1.5s 加速。",
	},
	"item_core_pyro_staff": {
		"id": "item_core_pyro_staff", "name": "炎爆法杖核心", "size": 2, "category": "WEAPON", "cost": 0,
		"cooldown": 4.5, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": true, "pool_role": "CASTER",
		"desc": "造成 115 伤害并附加 5 层灼烧；Boss 处于 EXPOSED 时本次伤害额外 +50%。",
	},
	"item_core_holy_prayer": {
		"id": "item_core_holy_prayer", "name": "圣光祈祷核心", "size": 2, "category": "SPELL", "cost": 0,
		"cooldown": 4.0, "internal_cd": 0.0, "directions": ["UP"], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": true, "pool_role": "HEALER",
		"desc": "为当前血量百分比最低的存活队友回血 110（清 1 毒 1 烧）；上方相邻道具每触发 1 次，本核心充能 0.6s。",
	},
	# 16 件基础道具：占 1~2 格，可用金币购买。
	"item_thorn_mail": {
		"id": "item_thorn_mail", "name": "荆棘反甲", "size": 1, "category": "TOTEM", "cost": 5, "pool_role": "TANK",
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["RIGHT"], "trigger_mode": "PASSIVE",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "自身每次受 Boss 攻击反弹 25 伤，并为右侧相邻道具充能 0.5s。",
	},
	"item_frost_hammer": {
		"id": "item_frost_hammer", "name": "寒冰重锤", "size": 1, "category": "TACTIC", "cost": 6, "pool_role": "TANK",
		"cooldown": 0.0, "internal_cd": 10.0, "directions": [], "trigger_mode": "CONDITION",
		"default_condition": "BOSS_CASTING_ULTIMATE",
		"selectable_conditions": ["BOSS_CASTING_ULTIMATE", "BOSS_NORMAL_CD_GTE_80"], "is_core": false,
		"desc": "破招 1 格并造成 60 伤害；选择 BOSS_NORMAL_CD_GTE_80 时改为冻结该常规技能槽 2.0s。",
	},
	"item_resolve_emblem": {
		"id": "item_resolve_emblem", "name": "坚毅圣徽", "size": 1, "category": "ARMOR", "cost": 5, "pool_role": "TANK",
		"cooldown": 4.0, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "自身 +60 护盾，下方相邻队友 +35 护盾。",
	},
	"item_frost_banner": {
		"id": "item_frost_banner", "name": "冻土战旗", "size": 2, "category": "SPELL", "cost": 8, "pool_role": "TANK",
		"cooldown": 5.0, "internal_cd": 0.0, "directions": ["DOWN"], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "冻结随机 1 个 Boss 常规技能槽 2.0s，下方相邻道具 2.0s 加速。",
	},
	"item_taunt_roar": {
		"id": "item_taunt_roar", "name": "挑衅战吼", "size": 1, "category": "TACTIC", "cost": 6, "pool_role": "MELEE",
		"cooldown": 0.0, "internal_cd": 8.0, "directions": ["UP"], "trigger_mode": "CONDITION",
		"default_condition": "ALLY_ABOVE_VULNERABLE_GTE_4",
		"selectable_conditions": ["ALLY_ABOVE_VULNERABLE_GTE_4", "ALLY_ABOVE_HP_LT_40_PCT", "BOSS_CASTING_ULTIMATE"],
		"is_core": false, "desc": "嘲讽 Boss 6.5s，并为自身提供 100 护盾。",
	},
	"item_whetstone": {
		"id": "item_whetstone", "name": "狂热磨刀石", "size": 1, "category": "TOTEM", "cost": 5, "pool_role": "MELEE",
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["LEFT", "RIGHT"], "trigger_mode": "PASSIVE",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "左右相邻 WEAPON 伤害永久 +30%。",
	},
	"item_armor_dagger": {
		"id": "item_armor_dagger", "name": "破甲短匕", "size": 1, "category": "WEAPON", "cost": 5, "pool_role": "MELEE",
		"cooldown": 2.2, "internal_cd": 0.0, "directions": ["RIGHT"], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "造成 38 伤害；25% 暴击（1.5x），暴击时为右侧相邻道具充能 0.5s。",
	},
	"item_resonance_drum": {
		"id": "item_resonance_drum", "name": "共鸣战鼓", "size": 2, "category": "TOTEM", "cost": 8, "pool_role": "MELEE",
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["UP", "DOWN"], "trigger_mode": "PASSIVE",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "上方相邻触发时，下方相邻道具充能 0.5s；下方相邻触发时，自身回血 25。",
	},
	"item_frost_bolt": {
		"id": "item_frost_bolt", "name": "冰霜魔弹", "size": 1, "category": "WEAPON", "cost": 6, "pool_role": "CASTER",
		"cooldown": 3.0, "internal_cd": 0.0, "directions": [], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "造成 45 伤害 + 随机冻结 1 个 Boss 技能槽 1.5s；大招吟唱时优先命中大招槽并削减 1 格破招盾。",
	},
	"item_flame_catalyst": {
		"id": "item_flame_catalyst", "name": "烈焰催化剂", "size": 1, "category": "SPELL", "cost": 6, "pool_role": "CASTER",
		"cooldown": 4.5, "internal_cd": 0.0, "directions": [], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "立刻额外结算一次 Boss 当前灼烧伤害，并再加 4 层灼烧。",
	},
	"item_arcane_orb": {
		"id": "item_arcane_orb", "name": "奥术蓄能珠", "size": 1, "category": "TOTEM", "cost": 6, "pool_role": "CASTER",
		"cooldown": 0.0, "internal_cd": 0.0, "directions": ["LEFT"], "trigger_mode": "PASSIVE",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "左侧相邻每触发 1 次 +1 层；满 3 层时自动对 Boss 造成 140 伤害并清空。",
	},
	"item_execute_blades": {
		"id": "item_execute_blades", "name": "处决飞刃", "size": 1, "category": "TACTIC", "cost": 7, "pool_role": "CASTER",
		"cooldown": 0.0, "internal_cd": 8.0, "directions": [], "trigger_mode": "CONDITION",
		"default_condition": "BOSS_EXPOSED_OR_HP_LT_35",
		"selectable_conditions": ["BOSS_EXPOSED_OR_HP_LT_35", "BOSS_EXPOSED", "BOSS_HP_LT_35"], "is_core": false,
		"desc": "连发 3 次，每次造成 70 伤害。",
	},
	"item_cleanse_chime": {
		"id": "item_cleanse_chime", "name": "净化风铃", "size": 1, "category": "TACTIC", "cost": 6, "pool_role": "HEALER",
		"cooldown": 0.0, "internal_cd": 5.0, "directions": [], "trigger_mode": "CONDITION",
		"default_condition": "ANY_ALLY_DEBUFF_GTE_3_OR_FROZEN",
		"selectable_conditions": ["ANY_ALLY_DEBUFF_GTE_3_OR_FROZEN", "ANY_ALLY_FROZEN", "ANY_ALLY_POISON_GTE_3"],
		"is_core": false, "desc": "全队 DISPEL(3)，并全队回血 40。",
	},
	"item_life_spring": {
		"id": "item_life_spring", "name": "生命源泉", "size": 2, "category": "SPELL", "cost": 8, "pool_role": "HEALER",
		"cooldown": 4.5, "internal_cd": 0.0, "directions": ["UP"], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "全队 +4 层再生，上方相邻道具 2.5s 加速。",
	},
	"item_wind_hourglass": {
		"id": "item_wind_hourglass", "name": "疾风沙漏", "size": 1, "category": "SPELL", "cost": 6, "pool_role": "HEALER",
		"cooldown": 3.5, "internal_cd": 0.0, "directions": ["UP", "LEFT"], "trigger_mode": "CD",
		"default_condition": "", "selectable_conditions": [], "is_core": false,
		"desc": "上方相邻与左侧相邻道具各充能 1.2s。",
	},
	"item_revive_emblem": {
		"id": "item_revive_emblem", "name": "复苏圣徽", "size": 1, "category": "TACTIC", "cost": 8, "pool_role": "HEALER",
		"cooldown": 0.0, "internal_cd": 999.0, "directions": [], "trigger_mode": "CONDITION",
		"default_condition": "ANY_ALLY_DOWNED", "selectable_conditions": ["ANY_ALLY_DOWNED"], "is_core": false,
		"desc": "每场限 1 次：战复阵亡队友至 35% 最大生命，并给予 120 护盾。",
	},
}

# ── 初始装备与关卡奖励（下标 = 行号 0..3）────────────────────────────────────
const STARTER_ITEMS: Array[String] = ["item_thorn_mail", "item_armor_dagger", "item_frost_bolt", "item_wind_hourglass"]
const LOOT_BOX_STAGE1: Array[String] = ["item_taunt_roar", "item_frost_hammer", "item_cleanse_chime", "item_resonance_drum"]

# ── 团本 Boss（按关卡顺序：索引 0 = 关卡 1，索引 1 = 关卡 2）──────────────────
const BOSSES: Array[Dictionary] = [
	{
		"id": "boss_corrupted_warden", "name": "腐化看守者", "hp": 2200, "danger_cols": [],
		"skills": [
			{"id": "corrupted_claw", "name": "腐爪猛击", "cooldown": 3.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false},
			{"id": "poison_breath", "name": "毒雾喷吐", "cooldown": 6.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false},
			{"id": "toxic_nova", "name": "剧毒新星", "cooldown": 11.0, "cast_time": 3.0, "shield_break": 1, "is_ultimate": true},
		],
	},
	{
		"id": "boss_frostflame_baal", "name": "熔霜巨像·巴尔", "hp": 4500, "danger_cols": [3],
		"skills": [
			{"id": "lava_cleave", "name": "熔岩顺劈", "cooldown": 4.0, "cast_time": 0.0, "shield_break": 0,
				"is_ultimate": false, "target": "ROW_0_AND_1"},
			{"id": "armor_break", "name": "破甲死刑", "cooldown": 5.5, "cast_time": 0.0, "shield_break": 0,
				"is_ultimate": false, "target": "HATE_TARGET", "damage": 90, "vuln": 2,
				"execute_vuln": 4, "execute_damage": 220},
			{"id": "winter_ray", "name": "凛冬射线", "cooldown": 8.0, "cast_time": 0.0, "shield_break": 0,
				"is_ultimate": false, "target": "COLUMN_3", "freeze": 3.0},
			{"id": "frostflame_annihilation", "name": "熔霜湮灭", "cooldown": 12.0, "cast_time": 3.0,
				"shield_break": 2, "is_ultimate": true},
		],
	},
]

# ── 条件触发文案（覆盖全部 default_condition / selectable_conditions）────────
const CONDITION_LABELS: Dictionary = {
	"BOSS_CASTING_ULTIMATE": "Boss 正在吟唱大招",
	"BOSS_NORMAL_CD_GTE_80": "任一 Boss 常规技能槽冷却 ≥ 80%",
	"ALLY_ABOVE_VULNERABLE_GTE_4": "上方队友易伤 ≥ 4 层",
	"ALLY_ABOVE_HP_LT_40_PCT": "上方队友生命 < 40%",
	"BOSS_EXPOSED_OR_HP_LT_35": "Boss 处于 EXPOSED 或生命 < 35%",
	"BOSS_EXPOSED": "Boss 处于 EXPOSED",
	"BOSS_HP_LT_35": "Boss 生命 < 35%",
	"ANY_ALLY_DEBUFF_GTE_3_OR_FROZEN": "任一队友减益 ≥ 3 层或被冻结",
	"ANY_ALLY_FROZEN": "任一队友被冻结",
	"ANY_ALLY_POISON_GTE_3": "任一队友中毒 ≥ 3 层",
	"ANY_ALLY_DOWNED": "任一队友阵亡",
}

# ── 道具分类配色 ──────────────────────────────────────────────────────────────
const CATEGORY_COLORS: Dictionary = {
	"ARMOR": Color("#4A90E2"),
	"WEAPON": Color("#E05A47"),
	"SPELL": Color("#9B59B6"),
	"TACTIC": Color("#F5A623"),
	"TOTEM": Color("#2ECC71"),
}

static var _font_cache: Dictionary = {}

## 界面字体：按字重缓存 Noto Sans SC 可变字体实例。
static func ui_font(weight: int = 500) -> Font:
	if not _font_cache.has(weight):
		var font := FontVariation.new()
		font.base_font = load(FONT_PATH) as Font
		var tag := TextServerManager.get_primary_interface().name_to_tag("wght"); font.variation_opentype = {tag: weight}
		_font_cache[weight] = font
	return _font_cache[weight] as Font
