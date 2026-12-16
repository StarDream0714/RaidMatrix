extends RefCounted
## Raid Matrix（团队纵横矩阵）数据与常量：英雄、核心、首领、进度、圣物、条件、词典与主题色。
const ItemLib := preload("res://raid_matrix/rm_items.gd")
const ITEMS: Dictionary = ItemLib.ITEMS

# ── 全局架构常量 ──────────────────────────────────────────────────────────────
const MAX_SLOTS := 8
const STASH_SLOTS := 8
const ROWS := 4
const FIXED_DT := 0.05
const ENRAGE_TIME := 30.0
const ENRAGE_STEP := 2.0
const THAW_IMMUNITY_SEC := 5.0
const TRIGGER_MIN_GAP := 0.15
const VULN_DURATION := 9.0
const EXPOSED_DURATION := 2.5
const START_GOLD := 10
const REROLL_COST := 2
const REVIVE_COINS := 3
const FONT_PATH := "res://assets/fonts/NotoSansSC-VF.ttf"

# ── 四品阶 ────────────────────────────────────────────────────────────────────
enum Tier { BRONZE = 0, SILVER = 1, GOLD = 2, DIAMOND = 3 }
const TIER_NAMES: Array[String] = ["铜", "银", "金", "钻"]
const TIER_COLORS: Array[Color] = [Color("#B45309"), Color("#64748B"), Color("#D97706"), Color("#0891B2")]

# ── 明亮星塔风语义色板 ─────────────────────────────────────────────────────────
const THEME_LIGHT: Dictionary = {
	"bg": Color("#EEF4FB"), "surface": Color("#FFFFFF"), "surface_alt": Color("#F6FAFF"),
	"border": Color("#C5D7EC"), "border_strong": Color("#9DB9D9"),
	"text": Color("#16243B"), "muted": Color("#526885"), "accent": Color("#0EA5E9"), "accent_dark": Color("#0369A1"),
	"boss_bg": Color("#FFF4F6"), "boss_border": Color("#F0BECA"), "boss_accent": Color("#E11D48"),
	"dmg": Color("#E11D48"), "burn": Color("#EA580C"), "poison": Color("#16A34A"), "heal": Color("#059669"),
	"shield": Color("#0284C7"), "gold": Color("#D97706"), "gold_soft": Color("#FFF8E6"),
}

# ── 专有名词词典（右侧详情栏关键词悬停弹窗）────────────────────────────────────
const GLOSSARY: Dictionary = {
	"驱散": "清除目标身上的负面层数，优先移除层数最高的减益。",
	"暴露": "首领破招后陷入的短时破绽，期间受到的伤害提高。",
	"易伤": "每层使目标受到的伤害提高，持续一段时间。",
	"灼烧": "每层每秒造成伤害，层数越高持续伤害越高。",
	"剧毒": "每层每秒造成伤害，与灼烧同时存在时触发毒火联动。",
	"再生": "每层在持续时间内每秒恢复生命，可叠加。",
	"护盾": "先于生命吸收伤害，不超出上限时持续保留。",
	"冻结": "使目标道具或首领技能槽暂停运转，持续指定秒数。",
	"加速": "使道具冷却与充能推进速度提高，持续指定秒数。",
	"减速": "使道具冷却与充能推进速度降低，持续指定秒数。",
	"充能": "立即为道具补充冷却进度，使其更快触发。",
	"嘲讽": "强制首领把攻击目标转向施放者。",
	"破招": "打断首领吟唱中的技能，并削减破招盾格数。",
	"解冻免疫": "解冻后短时间内不会再次被冻结。",
	"暴击": "按暴击率触发，造成更高的伤害并触发暴击效果。",
	"软狂暴": "战斗超时后首领攻击力逐段提升，压力持续加大。",
}

# ── 3 幕解锁与商店品阶权重（4→6→8 居中扩格）──────────────────────────────────
const ACT_UNLOCKED_COLS: Dictionary = {1: [2, 3, 4, 5], 2: [1, 2, 3, 4, 5, 6], 3: [0, 1, 2, 3, 4, 5, 6, 7]}
const ACT_SHOP_TIERS: Dictionary = {1: [80, 20, 0, 0], 2: [25, 55, 20, 0], 3: [0, 30, 50, 20]}
const ARTIFACTS: Array[String] = ["item_relic_colossus_wall", "item_relic_godslayer_blades", "item_relic_astral_cannon", "item_relic_world_tree"]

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
		"core_item_id": "item_core_pyro_staff", "shop_tag_weights": {"WEAPON": 3, "SPELL": 2, "TOTEM": 2, "TACTIC": 1},
	},
	"core_holy_fount": {
		"id": "core_holy_fount", "name": "圣典核心", "role": "HEALER", "max_hp": 500,
		"core_item_id": "item_core_holy_prayer", "shop_tag_weights": {"SPELL": 3, "TACTIC": 3, "TOTEM": 1},
	},
}

# ── 初始装备与首幕奖励（下标 = 行号 0..3）──────────────────────────────────────
const STARTER_ITEMS: Array[String] = ["item_thorn_mail", "item_armor_dagger", "item_frost_bolt", "item_wind_hourglass"]
const LOOT_BOX_STAGE1: Array[String] = ["item_taunt_roar", "item_frost_hammer", "item_cleanse_chime", "item_resonance_drum"]

# ── 6 场战斗首领（索引 0..5）──────────────────────────────────────────────────
const BOSSES: Array[Dictionary] = [
	{
		"id": "boss_plague_digger", "name": "疫病掘墓者", "hp": 1500, "act": 1, "is_boss": false, "danger_cols": [],
		"skills": [
			{"id": "digger_cleave", "name": "掘墓顺劈", "cooldown": 3.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "col": 2, "size": 2, "target": "HATE_TARGET", "damage": 55},
			{"id": "digger_venom", "name": "疫病毒液", "cooldown": 6.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "col": 4, "size": 2, "target": "HATE_TARGET", "damage": 35, "poison": 3},
		],
	},
	{
		"id": "boss_corrupted_warden", "name": "腐化看守者", "hp": 2400, "act": 1, "is_boss": true, "danger_cols": [],
		"skills": [
			{"id": "corrupted_claw", "name": "腐爪猛击", "cooldown": 3.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "col": 1, "size": 1},
			{"id": "poison_breath", "name": "毒雾喷吐", "col": 2, "size": 2, "cooldown": 6.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false},
			{"id": "toxic_nova", "name": "剧毒新星", "cooldown": 11.0, "cast_time": 3.0, "shield_break": 1, "is_ultimate": true, "col": 4, "size": 3},
		],
	},
	{
		"id": "boss_twin_frostflame", "name": "双生寒焰卫士", "hp": 3600, "act": 2, "is_boss": false, "danger_cols": [],
		"skills": [
			{"id": "twin_scorch", "name": "双生灼烧", "cooldown": 4.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "col": 1, "size": 2, "target": "HATE_TARGET", "damage": 85, "burn": 4},
			{"id": "twin_backfreeze", "name": "霜焰反噬", "cooldown": 6.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "col": 3, "size": 1, "target": "ROW_3", "damage": 65, "freeze": 2.5, "freeze_items": 1},
			{"id": "twin_surge", "name": "寒焰涌动", "cooldown": 11.5, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "col": 4, "size": 3, "target": "ALL_ALLIES", "damage": 120, "burn": 3},
		],
	},
	{
		"id": "boss_frostflame_baal", "name": "熔霜巨像·巴尔", "hp": 4800, "act": 2, "is_boss": true, "danger_cols": [3],
		"skills": [
			{"id": "lava_cleave", "name": "熔岩顺劈", "col": 0, "size": 2, "cooldown": 4.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1"},
			{"id": "armor_break", "name": "破甲死刑", "col": 2, "size": 1, "cooldown": 5.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 90, "vuln": 2, "execute_vuln": 4, "execute_damage": 220},
			{"id": "winter_ray", "name": "凛冬射线", "col": 3, "size": 1, "cooldown": 8.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "COLUMN_3", "freeze": 3.0},
			{"id": "frostflame_annihilation", "name": "熔霜湮灭", "col": 5, "size": 3, "cooldown": 12.0, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true},
		],
	},
	{
		"id": "boss_void_sentinel", "name": "虚空守门者", "hp": 6000, "act": 3, "is_boss": false, "danger_cols": [2],
		"skills": [
			{"id": "void_strike", "name": "虚空打击", "cooldown": 3.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "col": 0, "size": 2, "target": "HATE_TARGET", "damage": 115, "vuln": 2},
			{"id": "void_lock_c3", "name": "虚空禁锢", "cooldown": 7.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "col": 2, "size": 1, "target": "COLUMN_2", "freeze": 3.0},
			{"id": "void_pulse", "name": "虚空脉冲", "cooldown": 12.0, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "col": 4, "size": 3, "target": "ALL_ALLIES", "damage": 160, "poison": 3},
		],
	},
	{
		"id": "boss_void_weaver", "name": "虚空织网者·萨拉", "hp": 8500, "act": 3, "is_boss": true, "danger_cols": [2, 5],
		"skills": [
			{"id": "void_rend", "name": "虚空撕裂", "cooldown": 3.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "col": 0, "size": 2, "target": "HATE_TARGET", "damage": 135, "vuln": 2, "execute_vuln": 4, "execute_damage": 320},
			{"id": "shadow_miasma", "name": "暗影瘴气", "cooldown": 6.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "col": 3, "size": 2, "target": "ALL_ALLIES", "damage": 60, "poison": 3, "burn": 3},
			{"id": "dim_lock", "name": "次元封锁", "cooldown": 7.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "col": 2, "size": 1, "target": "COLUMN_2_AND_5", "freeze": 3.0},
			{"id": "void_collapse", "name": "虚空坍缩", "cooldown": 13.0, "cast_time": 3.2, "shield_break": 3, "is_ultimate": true, "col": 5, "size": 3, "target": "ALL_ALLIES", "damage": 260, "clear_shield": true, "vuln": 4},
		],
	},
]

# ── 3 幕 6 战进度表（共 10 个节点，boss_idx 指向 BOSSES）──────────────────────
const CAMPAIGN: Array[Dictionary] = [
	{"act": 1, "label": "1-1 精英", "type": "battle", "boss_idx": 0, "gold": 10},
	{"act": 1, "label": "1-2 探索", "type": "event"},
	{"act": 1, "label": "1-3 幕底首领", "type": "battle", "boss_idx": 1, "gold": 14, "loot_act": 1},
	{"act": 2, "label": "2-1 探索", "type": "event"},
	{"act": 2, "label": "2-2 精英", "type": "battle", "boss_idx": 2, "gold": 12},
	{"act": 2, "label": "2-3 探索", "type": "event"},
	{"act": 2, "label": "2-4 幕底首领", "type": "battle", "boss_idx": 3, "gold": 16, "loot_act": 2},
	{"act": 3, "label": "3-1 精英", "type": "battle", "boss_idx": 4, "gold": 14},
	{"act": 3, "label": "3-2 营地抉择", "type": "act3_camp"},
	{"act": 3, "label": "3-3 终局首领", "type": "battle", "boss_idx": 5, "gold": 0, "final_boss": true},
]

# ── 8 个团本圣物（百分比为小数）─────────────────────────────────────────────
const RELICS: Dictionary = {
	"relic_resonance_amp": {
		"id": "relic_resonance_amp", "name": "共鸣放大器", "desc": "跨行上下充能额外 +0.25 秒。",
		"charge_bonus": 0.25,
	},
	"relic_breaker_pro": {
		"id": "relic_breaker_pro", "name": "破招专家", "desc": "打断首领大招时额外造成首领 8％ 最大生命伤害，并全队主动充能 1.5 秒。",
		"boss_dmg_pct": 0.08, "team_charge": 1.5,
	},
	"relic_first_aid": {
		"id": "relic_first_aid", "name": "急救绷带", "desc": "队友首次生命低于 35％ 时获得 180 护盾，并清除 2 层剧毒与灼烧。",
		"hp_pct": 0.35, "shield": 180, "cleanse": 2,
	},
	"relic_swift_start": {
		"id": "relic_swift_start", "name": "迅捷开局", "desc": "开战前 4.0 秒全队所有道具加速。",
		"duration": 4.0,
	},
	"relic_thorn_aura": {
		"id": "relic_thorn_aura", "name": "荆棘光环", "desc": "队友获得护盾时，对首领造成护盾值 15％ 的伤害。",
		"shield_dmg_pct": 0.15,
	},
	"relic_venom_fire": {
		"id": "relic_venom_fire", "name": "毒火交加", "desc": "首领同时拥有灼烧与剧毒时，两者每秒伤害 +30％。",
		"dot_pct": 0.30,
	},
	"relic_link_charge": {
		"id": "relic_link_charge", "name": "连携充能", "desc": "每累计 6 次跨行联动，为全队随机 2 个冷却中的道具充能 1.0 秒。",
		"trigger_count": 6, "targets": 2, "charge": 1.0,
	},
	"relic_iron_faith": {
		"id": "relic_iron_faith", "name": "铁壁信念", "desc": "一号位受到的直伤 -15％；每承受 4 次攻击，全队回复 35 生命。",
		"front_dmg_pct": 0.15, "hit_count": 4, "heal": 35,
	},
}

# ── 条件触发文案（覆盖全部 default_condition / selectable_conditions）────────
const CONDITION_LABELS: Dictionary = {
	"BOSS_CASTING_ULTIMATE": "首领正在吟唱大招",
	"BOSS_NORMAL_CD_GTE_80": "任一首领常规技能槽冷却 ≥ 80％",
	"ALLY_ABOVE_VULNERABLE_GTE_4": "上方队友易伤 ≥ 4 层",
	"ALLY_ABOVE_HP_LT_40_PCT": "上方队友生命 < 40％",
	"BOSS_EXPOSED_OR_HP_LT_35": "首领处于暴露或生命 < 35％",
	"BOSS_EXPOSED": "首领处于暴露",
	"BOSS_HP_LT_35": "首领生命 < 35％",
	"ANY_ALLY_DEBUFF_GTE_3_OR_FROZEN": "任一队友减益 ≥ 3 层或被冻结",
	"ANY_ALLY_FROZEN": "任一队友被冻结",
	"ANY_ALLY_POISON_GTE_3": "任一队友剧毒 ≥ 3 层",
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

## 四阶查值代理：数值优先取 rm_items 的 t_<key>，缺省按品阶倍率缩放。
static func tier_val(item_id: String, key: String, tier: int, fallback: float = 0.0) -> float:
	return ItemLib.tier_val(item_id, key, tier, fallback)

## 有效冷却代理：直接返回该阶基础冷却（保留 mods 兼容旧调用）。
static func effective_cd(item_id: String, tier: int, mods: Dictionary = {}) -> float:
	return ItemLib.effective_cd(item_id, tier, mods)

## 界面字体：按字重缓存 Noto Sans SC 可变字体实例。
static func ui_font(weight: int = 500) -> Font:
	if not _font_cache.has(weight):
		var font: FontVariation = FontVariation.new()
		font.base_font = load(FONT_PATH) as Font
		var tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
		font.variation_opentype = {tag: weight}
		_font_cache[weight] = font
	return _font_cache[weight] as Font
