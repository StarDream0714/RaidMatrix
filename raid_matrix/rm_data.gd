extends RefCounted
## Raid Matrix（团队纵横矩阵）数据与常量：英雄、核心、等级、战斗、战役、个人天赋、奇遇、条件、词典与主题色。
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
	"冻结": "使目标技能或首领技能槽暂停运转，持续指定秒数。",
	"加速": "使技能冷却与充能推进速度提高，持续指定秒数。",
	"减速": "使技能冷却与充能推进速度降低，持续指定秒数。",
	"充能": "立即为技能补充冷却进度，使其更快触发。",
	"嘲讽": "强制首领把攻击目标转向施放者。",
	"破招": "打断首领吟唱中的技能，并削减破招盾格数。",
	"响应": "首领下行响应技能：满足条件时立刻触发，受内部冷却限制。",
	"转阶段": "首领生命降至指定百分比时触发的阶段变化，强化技能并刷新机制。",
	"首领天赋": "首领专属被动能力，随战斗进程影响攻防节奏。",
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

# ── 初始技能与首幕奖励（下标 = 行号 0..3）──────────────────────────────────────
const STARTER_ITEMS: Array[String] = ["item_thorn_mail", "item_armor_dagger", "item_frost_bolt", "item_wind_hourglass"]
const LOOT_BOX_STAGE1: Array[String] = ["item_taunt_roar", "item_frost_hammer", "item_cleanse_chime", "item_resonance_drum"]

# ── 角色等级与经验曲线 ─────────────────────────────────────────────────────────
const XP_NEEDED: Array[int] = [4, 6, 8, 10, 12]
const LEVEL_HP_GAIN: Array[int] = [120, 150, 180, 220, 250]
const LEVEL_GOLD_GAIN: Array[int] = [6, 8, 10, 12, 12]
const BATTLE_XP: Dictionary = {"normal": 2, "elite": 3, "boss": 4}

# ── 6 个首领专属天赋 ──────────────────────────────────────────────────────────
const BOSS_TALENTS: Dictionary = {
	"bt_carapace": {"id": "bt_carapace", "name": "厚重甲壳", "desc": "单次受到超过自身最大生命 6％ 的直接伤害时，超出部分减免 50％。"},
	"bt_shield_crusher": {"id": "bt_shield_crusher", "name": "碎盾重压", "desc": "攻击护盾值超过最大生命 80％ 的目标时，对护盾造成双倍伤害。"},
	"bt_adapt": {"id": "bt_adapt", "name": "战斗适应", "desc": "每次首领技能被冻结或大招被打断，所有首领技能冷却速率永久 +10％（上限 +60％）。"},
	"bt_toxic_skin": {"id": "bt_toxic_skin", "name": "腐化表皮", "desc": "每次整秒毒火结算时，若灼烧与剧毒总层数 ≥ 40，首领回复 2％ 最大生命并使总层数额外衰减 15％。"},
	"bt_frost_heart": {"id": "bt_frost_heart", "name": "寒霜之心", "desc": "首领每次获得护盾时，随机冻结 1 个玩家主动技能 1.2 秒。"},
	"bt_void_veil": {"id": "bt_void_veil", "name": "虚空帷幕", "desc": "每 6 秒自动获得 5％ 最大生命护盾；首领有护盾时受到的灼烧与剧毒伤害降低 35％。"},
}

# ── 9 场战斗（每幕 3 战：小怪 / 精英 / 首领，索引 0..8）────────────────────────
const BOSSES: Array[Dictionary] = [
	{
		"id": "boss_plague_digger", "name": "疫病掘墓者", "hp": 3400, "act": 1, "tier_kind": "normal", "rows": 1, "talents": [], "danger_cols": [],
		"skills": [
			{"id": "digger_cleave", "name": "掘墓顺劈", "row": 0, "col": 2, "size": 2, "cooldown": 2.9, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 125, "vuln": 1},
			{"id": "digger_venom", "name": "疫病毒液", "row": 0, "col": 4, "size": 2, "cooldown": 4.4, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "damage": 55, "poison": 5},
		],
	},
	{
		"id": "boss_charred_butcher", "name": "焦骨屠夫", "hp": 5800, "act": 1, "tier_kind": "elite", "rows": 2, "talents": ["bt_carapace"], "danger_cols": [],
		"skills": [
			{"id": "butcher_chop", "name": "焦骨劈斩", "row": 0, "col": 1, "size": 2, "cooldown": 3.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 175, "vuln": 2},
			{"id": "butcher_tar", "name": "焦油泼洒", "row": 0, "col": 3, "size": 2, "cooldown": 4.6, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "damage": 80, "burn": 6},
			{"id": "butcher_howl", "name": "狂骨怒吼", "row": 0, "col": 5, "size": 2, "cooldown": 9.5, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 210, "burn": 5},
			{"id": "butcher_tar_core", "name": "焦油炉心", "row": 1, "col": 3, "size": 2, "cooldown": 4.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.4, "boss_shield": 240},
		],
	},
	{
		"id": "boss_corrupted_warden", "name": "腐化看守者", "hp": 8600, "act": 1, "tier_kind": "boss", "is_boss": true, "rows": 2, "talents": ["bt_toxic_skin"], "danger_cols": [],
		"phase2": {"hp_pct": 0.5, "cleanse_pct": 0.5, "shield": 1200, "dmg_boost": 25, "banner": "二阶段 · 腐化狂潮！清除半数毒火并升起护盾"},
		"skills": [
			{"id": "corrupted_claw", "name": "腐爪猛击", "row": 0, "col": 1, "size": 1, "cooldown": 2.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 155, "burn": 6},
			{"id": "poison_breath", "name": "毒雾喷吐", "row": 0, "col": 2, "size": 2, "cooldown": 4.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "damage": 85, "poison": 6},
			{"id": "toxic_nova", "name": "剧毒新星", "row": 0, "col": 4, "size": 3, "cooldown": 9.5, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 260, "poison": 7},
			{"id": "warden_corrupted_gland", "name": "腐化腺体", "row": 1, "col": 2, "size": 2, "cooldown": 5.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.5, "boss_regen": 45},
			{"id": "warden_pain_purge", "name": "痛楚净化", "row": 1, "col": 4, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "BOSS_DOT_GTE_50", "internal_cd": 6.5, "damage": 110},
		],
	},
	{
		"id": "boss_frost_sentry", "name": "霜刃巡卫", "hp": 10500, "act": 2, "tier_kind": "normal", "rows": 1, "talents": [], "danger_cols": [],
		"skills": [
			{"id": "sentry_thrust", "name": "霜刃突刺", "row": 0, "col": 1, "size": 2, "cooldown": 3.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 185, "freeze": 2.0, "freeze_items": 1},
			{"id": "sentry_sweep", "name": "横扫寒锋", "row": 0, "col": 3, "size": 2, "cooldown": 5.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 145, "vuln": 2},
			{"id": "sentry_chill", "name": "凛风侵袭", "row": 0, "col": 5, "size": 2, "cooldown": 6.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "damage": 85, "burn": 4},
		],
	},
	{
		"id": "boss_twin_frostflame", "name": "双生寒焰卫士", "hp": 14500, "act": 2, "tier_kind": "elite", "rows": 2, "talents": ["bt_carapace", "bt_frost_heart"], "danger_cols": [],
		"skills": [
			{"id": "twin_scorch", "name": "双生灼烧", "row": 0, "col": 1, "size": 2, "cooldown": 3.3, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 200, "burn": 7},
			{"id": "twin_backfreeze", "name": "霜焰反噬", "row": 0, "col": 3, "size": 1, "cooldown": 5.4, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_3", "damage": 150, "freeze": 2.5, "freeze_items": 1},
			{"id": "twin_surge", "name": "寒焰涌动", "row": 0, "col": 4, "size": 3, "cooldown": 10.0, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 265, "burn": 6},
			{"id": "twin_resonance_furnace", "name": "寒焰共鸣炉", "row": 1, "col": 1, "size": 2, "cooldown": 5.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "haste_up": 2.5, "boss_shield": 450},
			{"id": "twin_shield_breaker", "name": "碎盾重锤", "row": 1, "col": 4, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "HERO_SHIELD_GTE_1000", "internal_cd": 7.0},
		],
	},
	{
		"id": "boss_frostflame_baal", "name": "熔霜巨像·巴尔", "hp": 22000, "act": 2, "tier_kind": "boss", "is_boss": true, "rows": 2, "talents": ["bt_shield_crusher", "bt_adapt"], "danger_cols": [3],
		"phase2": {"hp_pct": 0.5, "cleanse_pct": 0.5, "shield": 2800, "dmg_boost": 45, "danger_cols": [1, 4], "banner": "二阶段 · 熔霜过载！危险列切换为 C2 / C5"},
		"skills": [
			{"id": "lava_cleave", "name": "熔岩顺劈", "row": 0, "col": 0, "size": 2, "cooldown": 3.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 175, "burn": 6},
			{"id": "armor_break", "name": "破甲死刑", "row": 0, "col": 2, "size": 1, "cooldown": 4.9, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 200, "vuln": 2, "execute_vuln": 4, "execute_damage": 400},
			{"id": "winter_ray", "name": "凛冬射线", "row": 0, "col": 3, "size": 1, "cooldown": 6.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "COLUMN_3", "freeze": 3.2},
			{"id": "frostflame_annihilation", "name": "熔霜湮灭", "row": 0, "col": 5, "size": 3, "cooldown": 10.8, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 330, "poison": 6},
			{"id": "baal_furnace_core", "name": "熔炉核心", "row": 1, "col": 0, "size": 2, "cooldown": 5.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.6, "boss_shield": 600},
			{"id": "baal_shield_breaker", "name": "碎盾重锤", "row": 1, "col": 2, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "HERO_SHIELD_GTE_1000", "internal_cd": 6.5},
			{"id": "baal_pain_purge", "name": "痛楚净化", "row": 1, "col": 5, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "BOSS_DOT_GTE_50", "internal_cd": 6.5, "damage": 165},
		],
	},
	{
		"id": "boss_void_stalker", "name": "虚空掠食者", "hp": 24000, "act": 3, "tier_kind": "normal", "rows": 1, "talents": ["bt_adapt"], "danger_cols": [],
		"skills": [
			{"id": "stalker_bite", "name": "虚空噬咬", "row": 0, "col": 1, "size": 2, "cooldown": 3.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 250, "vuln": 2},
			{"id": "stalker_spore", "name": "孢子毒雾", "row": 0, "col": 3, "size": 2, "cooldown": 5.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "damage": 120, "poison": 6},
			{"id": "stalker_lash", "name": "触须鞭笞", "row": 0, "col": 5, "size": 2, "cooldown": 6.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 215, "burn": 5},
		],
	},
	{
		"id": "boss_void_sentinel", "name": "虚空守门者", "hp": 32000, "act": 3, "tier_kind": "elite", "rows": 2, "talents": ["bt_carapace", "bt_void_veil"], "danger_cols": [2],
		"skills": [
			{"id": "void_strike", "name": "虚空打击", "row": 0, "col": 0, "size": 2, "cooldown": 3.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 280, "vuln": 2},
			{"id": "void_lock_c3", "name": "虚空禁锢", "row": 0, "col": 2, "size": 1, "cooldown": 6.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "COLUMN_2", "freeze": 3.2},
			{"id": "void_pulse", "name": "虚空脉冲", "row": 0, "col": 4, "size": 3, "cooldown": 10.5, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 360, "poison": 7},
			{"id": "sentinel_void_pillar", "name": "虚空能量柱", "row": 1, "col": 0, "size": 2, "cooldown": 5.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.8, "boss_shield": 950},
			{"id": "sentinel_jam_pulse", "name": "干扰脉冲", "row": 1, "col": 4, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "PLAYER_LINKS_10", "internal_cd": 5.5, "damage": 130, "slow_sec": 2.5},
		],
	},
	{
		"id": "boss_void_weaver", "name": "虚空织网者·萨拉", "hp": 31500, "act": 3, "tier_kind": "boss", "is_boss": true, "rows": 2, "talents": ["bt_carapace", "bt_void_veil", "bt_adapt"], "danger_cols": [2, 5],
		"phase2": {"hp_pct": 0.5, "cleanse_pct": 0.5, "shield": 3000, "dmg_boost": 40, "danger_cols": [1, 3, 6], "banner": "二阶段 · 织网终焉！清除半数毒火，危险列切换 C2/C4/C7"},
		"skills": [
			{"id": "void_rend", "name": "虚空撕裂", "row": 0, "col": 0, "size": 2, "cooldown": 3.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 240, "vuln": 2, "execute_vuln": 4, "execute_damage": 360},
			{"id": "dim_lock", "name": "次元封锁", "row": 0, "col": 2, "size": 1, "cooldown": 6.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "COLUMN_2_AND_5", "freeze": 3.2},
			{"id": "shadow_miasma", "name": "暗影瘴气", "row": 0, "col": 3, "size": 2, "cooldown": 5.4, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "damage": 120, "poison": 5, "burn": 5},
			{"id": "void_collapse", "name": "虚空坍缩", "row": 0, "col": 5, "size": 3, "cooldown": 11.5, "cast_time": 3.2, "shield_break": 3, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 340, "clear_shield": true, "vuln": 4},
			{"id": "weaver_void_core", "name": "虚空织核", "row": 1, "col": 0, "size": 2, "cooldown": 6.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.2, "haste_up": 2.0, "boss_shield": 850},
			{"id": "weaver_pain_purge", "name": "痛楚净化", "row": 1, "col": 2, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "BOSS_DOT_GTE_50", "internal_cd": 7.5, "damage": 150},
			{"id": "weaver_shield_breaker", "name": "碎盾重锤", "row": 1, "col": 5, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "HERO_SHIELD_GTE_1000", "internal_cd": 7.5},
		],
	},
]

# ── 3 幕 27 格战役（每幕 9 格；boss_idx 指向 BOSSES）──────────────────────────
const CAMPAIGN: Array[Dictionary] = [
	# 第 1 幕
	{"act": 1, "step": 1, "label": "1-1 奇遇", "type": "personal_event"},
	{"act": 1, "step": 2, "label": "1-2 奇遇", "type": "personal_event"},
	{"act": 1, "step": 3, "label": "1-3 小怪", "type": "battle", "kind": "normal", "boss_idx": 0, "gold": 6, "xp": 2},
	{"act": 1, "step": 4, "label": "1-4 奇遇", "type": "personal_event"},
	{"act": 1, "step": 5, "label": "1-5 奇遇", "type": "personal_event"},
	{"act": 1, "step": 6, "label": "1-6 精英", "type": "battle", "kind": "elite", "boss_idx": 1, "gold": 9, "xp": 3},
	{"act": 1, "step": 7, "label": "1-7 奇遇", "type": "personal_event"},
	{"act": 1, "step": 8, "label": "1-8 奇遇", "type": "personal_event"},
	{"act": 1, "step": 9, "label": "1-9 首领", "type": "battle", "kind": "boss", "boss_idx": 2, "gold": 12, "xp": 4, "loot_act": 1},
	# 第 2 幕
	{"act": 2, "step": 1, "label": "2-1 奇遇", "type": "personal_event"},
	{"act": 2, "step": 2, "label": "2-2 奇遇", "type": "personal_event"},
	{"act": 2, "step": 3, "label": "2-3 小怪", "type": "battle", "kind": "normal", "boss_idx": 3, "gold": 8, "xp": 2},
	{"act": 2, "step": 4, "label": "2-4 奇遇", "type": "personal_event"},
	{"act": 2, "step": 5, "label": "2-5 奇遇", "type": "personal_event"},
	{"act": 2, "step": 6, "label": "2-6 精英", "type": "battle", "kind": "elite", "boss_idx": 4, "gold": 11, "xp": 3},
	{"act": 2, "step": 7, "label": "2-7 奇遇", "type": "personal_event"},
	{"act": 2, "step": 8, "label": "2-8 奇遇", "type": "personal_event"},
	{"act": 2, "step": 9, "label": "2-9 首领", "type": "battle", "kind": "boss", "boss_idx": 5, "gold": 15, "xp": 4, "loot_act": 2},
	# 第 3 幕
	{"act": 3, "step": 1, "label": "3-1 奇遇", "type": "personal_event"},
	{"act": 3, "step": 2, "label": "3-2 奇遇", "type": "personal_event"},
	{"act": 3, "step": 3, "label": "3-3 小怪", "type": "battle", "kind": "normal", "boss_idx": 6, "gold": 10, "xp": 2},
	{"act": 3, "step": 4, "label": "3-4 奇遇", "type": "personal_event"},
	{"act": 3, "step": 5, "label": "3-5 奇遇", "type": "personal_event"},
	{"act": 3, "step": 6, "label": "3-6 精英", "type": "battle", "kind": "elite", "boss_idx": 7, "gold": 13, "xp": 3},
	{"act": 3, "step": 7, "label": "3-7 奇遇", "type": "personal_event"},
	{"act": 3, "step": 8, "label": "3-8 奇遇", "type": "personal_event"},
	{"act": 3, "step": 9, "label": "3-9 首领", "type": "battle", "kind": "boss", "boss_idx": 8, "gold": 0, "xp": 4, "final_boss": true},
]

# ── 10 个个人天赋（百分比为小数）───────────────────────────────────────────────
const SKILLS: Dictionary = {
	"skill_resonance_amp": {
		"id": "skill_resonance_amp", "name": "共鸣增幅", "desc": "本角色发出的跨行充能额外 +0.3 秒。",
		"charge_bonus": 0.30,
	},
	"skill_breaker_pro": {
		"id": "skill_breaker_pro", "name": "破招专家", "desc": "本角色打断首领大招时，对首领造成 8％ 最大生命伤害，并自身全部技能充能 1.5 秒。",
		"boss_dmg_pct": 0.08, "self_charge": 1.5,
	},
	"skill_first_aid": {
		"id": "skill_first_aid", "name": "急救绷带", "desc": "本角色首次生命低于 35％ 时，立刻获得 220 护盾并驱散 2 层毒烧。",
		"hp_pct": 0.35, "shield": 220, "cleanse": 2,
	},
	"skill_swift_start": {
		"id": "skill_swift_start", "name": "迅捷开局", "desc": "开战前 4.5 秒，本角色所有技能获得加速。",
		"duration": 4.5,
	},
	"skill_thorn_aura": {
		"id": "skill_thorn_aura", "name": "荆棘护体", "desc": "本角色获得护盾时，对首领造成护盾值 20％ 的伤害。",
		"shield_dmg_pct": 0.20,
	},
	"skill_venom_fire": {
		"id": "skill_venom_fire", "name": "毒火精通", "desc": "本角色造成的灼烧与剧毒伤害额外 +35％。",
		"dot_pct": 0.35,
	},
	"skill_link_charge": {
		"id": "skill_link_charge", "name": "连携专家", "desc": "本角色每触发 4 次跨行联动，为自身随机 1 个冷却中技能充能 1.2 秒。",
		"trigger_count": 4, "charge": 1.2,
	},
	"skill_iron_faith": {
		"id": "skill_iron_faith", "name": "铁壁信念", "desc": "本角色受到的直接伤害 -15％，每承受 3 次攻击为自身回复 55 生命。",
		"dmg_red": 0.15, "hit_count": 3, "heal": 55,
	},
	"skill_crit_master": {
		"id": "skill_crit_master", "name": "致命直觉", "desc": "本角色所有技能暴击率 +12％，暴击倍率提升至 1.75 倍。",
		"crit_add": 0.12, "crit_mult": 1.75,
	},
	"skill_fast_hands": {
		"id": "skill_fast_hands", "name": "疾速运转", "desc": "本角色所有主动技能冷却时间永久 -10％。",
		"cd_red": 0.10,
	},
}
const TALENTS: Dictionary = SKILLS
const RELICS: Dictionary = SKILLS

# ── 8 种个人随机 3 选 1 奇遇事件池（对当前角色个人生效）────────────────────────
const PERSONAL_EVENTS: Dictionary = {
	"shop_discount": {"id": "shop_discount", "name": "大师特训", "desc": "获得 4 金；本角色技能研习立刻免费刷新，且本轮全场 6 折。"},
	"cross_class": {"id": "cross_class", "name": "跨职秘传", "desc": "从随机 3 个其他职业的精品技能中拖拽 1 个直接习得。"},
	"blacksmith": {"id": "blacksmith", "name": "技能大师", "desc": "任选本角色 1 个技能（含核心）免费提升 1 个品阶。"},
	"skill_trainer": {"id": "skill_trainer", "name": "天赋导师", "desc": "从随机 3 个未习得的个人天赋中 3 选 1 永久习得。"},
	"training": {"id": "training", "name": "实战演练", "desc": "本角色立刻获得 +3 经验与 +3 金。"},
	"mystery_item": {"id": "mystery_item", "name": "秘传技能卷", "desc": "免费习得 1 个本职业当前幕品阶随机技能，并获得 +2 金。"},
	"rest": {"id": "rest", "name": "营地休整", "desc": "本角色永久 +110 最大生命；若团队复活币不足 3 颗则回复 1 颗。"},
	"gamble": {"id": "gamble", "name": "黑市赏金", "desc": "本角色立刻获得 +11 金与 1 次免费研习刷新。"},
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

# ── 技能分类配色 ──────────────────────────────────────────────────────────────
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
