extends RefCounted
## Raid Matrix（团队纵横矩阵）数据与常量：英雄、核心、等级、战斗、战役、个人天赋、奇遇、条件、词典与主题色。
const ItemLib := preload("res://raid_matrix/rm_items.gd")
const ITEMS: Dictionary = ItemLib.ITEMS

# ── 全局架构常量 ──────────────────────────────────────────────────────────────
const DIFFICULTY_NAMES := ["普通", "困难", "噩梦"]
# 每行依次为三幕的幕末首领生命倍率，困难沿用 v0.7.2。
const BOSS_HP_SCALE := [[0.92, 0.89, 0.85], [1.0, 1.0, 1.0], [1.12, 1.20, 1.45]]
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
	"护甲": "降低直接伤害，100 点护甲使承伤减半，可持续叠加。",
	"护盾": "先于生命吸收伤害，可持续叠加。",
	"冻结": "使目标技能或首领技能槽暂停运转，持续指定秒数。",
	"加速": "使技能冷却与充能推进速度提高，持续指定秒数。",
	"减速": "使技能冷却与充能推进速度降低，持续指定秒数。",
	"充能": "推进冷却。全队充能不作用于自身或其他全队充能技能，且不储存溢出。",
	"嘲讽": "强制首领把攻击目标转向施放者。",
	"破招": "打断首领吟唱中的技能，并削减破招盾格数。",
	"响应": "首领下行响应技能：满足条件时立刻触发，受内部冷却限制。",
	"转阶段": "首领生命降至指定百分比时触发的阶段变化，强化技能并刷新机制。",
	"首领天赋": "首领专属被动能力，随战斗进程影响攻防节奏。",
	"解冻免疫": "解冻后短时间内不会再次被冻结。",
	"暴击": "超过 100％ 的部分等量增加暴击倍率。",
	"软狂暴": "战斗超时后首领攻击力逐段提升，压力持续加大。",
	"附魔": "每件技能最多附加 1 个团本附魔，仅限炽焰、剧毒、铁壁、圣愈、极速、寒霜、闪耀、璀璨 8 种，来自附魔祭坛或附魔铺。",
	"多重施法": "本次施法额外再执行 1 次主效果，仅由相邻技能触发条件或闪耀附魔赋予，追加施放的充能减半。",
	"弹药": "弹药技能每次触发消耗 1 发弹药，弹药耗尽后冷却就绪也不触发，需由上方充能或装填效果补充。",
	"装填": "为弹药技能补充 1 发弹药，通常由上方相邻技能充能或专门的装填技能触发。",
	"闪耀": "附魔之一：主动与条件技能追加 1 次施放，追加充能减半。被动主数值 ×2。",
	"璀璨": "附魔之一：仅该技能自身免疫冻结与减速。",
	"个人天赋": "仅对持有角色个人生效的四阶被动，重复习得自动升阶，最高钻石阶。",
}

# ── 8 种团本核心附魔（每件技能最多 1 个，对应 8 座批准附魔祭坛）──────────────────
const ENCHANTS: Dictionary = {
	"fiery": {"id": "fiery", "name": "炽焰", "short": "炽", "altar": "熔岩巨釜", "color": Color("#EA580C"), "desc": "触发时额外附加 3/6/10/15 层灼烧。", "t_val": [3, 6, 10, 15]},
	"toxic": {"id": "toxic", "name": "剧毒", "short": "毒", "altar": "瘴林河口", "color": Color("#16A34A"), "desc": "触发时额外附加 3/6/10/15 层剧毒。", "t_val": [3, 6, 10, 15]},
	"shielded": {"id": "shielded", "name": "铁壁", "short": "壁", "altar": "守护神峡谷", "color": Color("#0284C7"), "desc": "触发时额外获得 20/35/55/80 护盾。", "t_val": [20, 35, 55, 80]},
	"restorative": {"id": "restorative", "name": "圣愈", "short": "愈", "altar": "宁静清泉", "color": Color("#059669"), "desc": "治疗类技能治疗量 ×1.5，非治疗技能为生命最低队友回复 20/32/46/60 生命。", "t_val": [20, 32, 46, 60]},
	"turbo": {"id": "turbo", "name": "极速", "short": "速", "altar": "西洛可草原", "color": Color("#D97706"), "desc": "触发后为上下左右相邻技能加速 1.0/1.15/1.3/1.5 秒，不触发自身。", "t_val": [1.0, 1.15, 1.3, 1.5]},
	"icy": {"id": "icy", "name": "寒霜", "short": "霜", "altar": "耶塔里亚古墓", "color": Color("#0891B2"), "desc": "触发时冻结 1 个首领常规技能槽 1.2 秒。", "t_val": [1.2, 1.2, 1.2, 1.2]},
	"shiny": {"id": "shiny", "name": "闪耀", "short": "耀", "altar": "奥术深渊", "color": Color("#EAB308"), "desc": "主动与条件技能追加 1 次施放，追加充能减半。被动主数值 ×2。", "t_val": [1, 1, 1, 1]},
	"radiant": {"id": "radiant", "name": "璀璨", "short": "璀", "altar": "宇宙导体", "color": Color("#7C3AED"), "desc": "仅本技能自身免疫冻结与减速。", "t_val": [1, 1, 1, 1]},
}

# ── 3 幕解锁与商店品阶权重（4→6→8 居中扩格）──────────────────────────────────
const ACT_UNLOCKED_COLS: Dictionary = {1: [2, 3, 4, 5], 2: [1, 2, 3, 4, 5, 6], 3: [0, 1, 2, 3, 4, 5, 6, 7]}
const ACT_SHOP_TIERS: Dictionary = {1: [82, 18, 0, 0], 2: [45, 40, 15, 0], 3: [15, 30, 40, 15]}
const ACT_SKILL_TIERS: Dictionary = {1: [80, 20, 0, 0], 2: [40, 42, 18, 0], 3: [12, 28, 42, 18]}
const ACT_MAX_TIER: Dictionary = {1: 1, 2: 2, 3: 3}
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

# ── 角色等级：已胜战斗第 1 / 3 / 5 / 6 / 8 场自动全员升至 2..6 级 ─────────────────
const LEVEL_WINS: Dictionary = {1: 2, 3: 3, 5: 4, 6: 5, 8: 6}
const LEVEL_HP_GAIN: Array[int] = [120, 150, 180, 220, 250]
const LEVEL_GOLD_GAIN: Array[int] = [6, 8, 10, 12, 12]

# ── 6 个首领专属天赋 ──────────────────────────────────────────────────────────
const BOSS_TALENTS: Dictionary = {
	"bt_carapace": {"id": "bt_carapace", "name": "厚重甲壳", "desc": "单次受到超过自身最大生命 6％ 的直接伤害时，超出部分减免 50％。"},
	"bt_shield_crusher": {"id": "bt_shield_crusher", "name": "碎盾重压", "desc": "攻击护盾值超过最大生命 80％ 的目标时，对护盾造成双倍伤害。"},
	"bt_adapt": {"id": "bt_adapt", "name": "战斗适应", "desc": "每次受到冻结或大招被打断，所有首领技能冷却速率 +10％。"},
	"bt_toxic_skin": {"id": "bt_toxic_skin", "name": "腐化表皮", "desc": "每次整秒毒火结算时，若灼烧与剧毒总层数 ≥ 40，首领回复 2％ 最大生命并使总层数额外衰减 15％。"},
	"bt_frost_heart": {"id": "bt_frost_heart", "name": "寒霜之心", "desc": "首领每次获得护盾时，随机冻结 1 个玩家主动技能 1.2 秒。"},
	"bt_void_veil": {"id": "bt_void_veil", "name": "虚空帷幕", "desc": "每 6 秒自动获得 5％ 最大生命护盾，首领有护盾时受到的灼烧与剧毒伤害降低 35％。"},
}

# ── 9 场战斗（每幕 3 战：小怪 / 精英 / 首领，索引 0..8）────────────────────────
const BOSSES: Array[Dictionary] = [
	{
		"id": "boss_plague_digger", "name": "疫病掘墓者", "hp": 3400, "act": 1, "tier_kind": "normal", "rows": 1, "talents": [], "danger_cols": [],
		"skills": [
			{"id": "digger_cleave", "name": "掘墓顺劈", "row": 0, "col": 2, "size": 2, "cooldown": 2.9, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 155, "vuln": 1},
			{"id": "digger_venom", "name": "疫病毒液", "row": 0, "col": 4, "size": 2, "cooldown": 4.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 80, "poison": 5},
		],
	},
	{
		"id": "boss_charred_butcher", "name": "焦骨屠夫", "hp": 6950, "act": 1, "tier_kind": "elite", "rows": 2, "talents": ["bt_carapace"], "danger_cols": [],
		"skills": [
			{"id": "butcher_chop", "name": "焦骨劈斩", "row": 0, "col": 1, "size": 2, "cooldown": 3.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 175, "vuln": 2},
			{"id": "butcher_tar", "name": "焦油泼洒", "row": 0, "col": 3, "size": 2, "cooldown": 4.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 120, "burn": 6},
			{"id": "butcher_howl", "name": "狂骨怒吼", "row": 0, "col": 5, "size": 2, "cooldown": 9.5, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 160, "burn": 5},
			{"id": "butcher_tar_core", "name": "焦油炉心", "row": 1, "col": 3, "size": 2, "cooldown": 4.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.4, "boss_shield": 170},
		],
	},
	{
		"id": "boss_corrupted_warden", "name": "腐化看守者", "hp": 9900, "act": 1, "tier_kind": "boss", "is_boss": true, "rows": 2, "talents": ["bt_toxic_skin"], "danger_cols": [],
		"phase2": {"hp_pct": 0.5, "cleanse_pct": 0.5, "shield": 1050, "dmg_boost": 20, "banner": "二阶段 · 腐化狂潮！清除半数毒火并升起护盾"},
		"skills": [
			{"id": "corrupted_claw", "name": "腐爪猛击", "row": 0, "col": 1, "size": 2, "cooldown": 2.9, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 200, "burn": 5, "vuln": 1},
			{"id": "poison_breath", "name": "毒雾喷吐", "row": 0, "col": 3, "size": 2, "cooldown": 4.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 105, "poison": 6},
			{"id": "toxic_nova", "name": "剧毒新星", "row": 0, "col": 5, "size": 3, "cooldown": 9.5, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 190, "poison": 5},
			{"id": "warden_corrupted_gland", "name": "腐化腺体", "row": 1, "col": 3, "size": 2, "cooldown": 5.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.5, "boss_regen": 25},
			{"id": "warden_pain_purge", "name": "痛楚净化", "row": 1, "col": 5, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "BOSS_DOT_GTE_50", "internal_cd": 6.5, "damage": 85},
		],
	},
	{
		"id": "boss_frost_sentry", "name": "霜刃巡卫", "hp": 12700, "act": 2, "tier_kind": "normal", "rows": 1, "talents": [], "danger_cols": [],
		"skills": [
			{"id": "sentry_thrust", "name": "霜刃突刺", "row": 0, "col": 1, "size": 2, "cooldown": 3.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 210, "freeze": 2.0, "freeze_items": 1, "vuln": 2},
			{"id": "sentry_sweep", "name": "横扫寒锋", "row": 0, "col": 3, "size": 2, "cooldown": 5.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 155, "vuln": 2},
			{"id": "sentry_chill", "name": "凛风侵袭", "row": 0, "col": 5, "size": 2, "cooldown": 5.4, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 165, "burn": 5},
		],
	},
	{
		"id": "boss_twin_frostflame", "name": "双生寒焰卫士", "hp": 14700, "act": 2, "tier_kind": "elite", "rows": 2, "talents": ["bt_carapace", "bt_frost_heart"], "danger_cols": [],
		"skills": [
			{"id": "twin_scorch", "name": "双生灼烧", "row": 0, "col": 1, "size": 2, "cooldown": 3.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 225, "burn": 7, "vuln": 1},
			{"id": "twin_backfreeze", "name": "霜焰反噬", "row": 0, "col": 3, "size": 1, "cooldown": 5.4, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_3", "damage": 145, "freeze": 2.2, "freeze_col": 3},
			{"id": "twin_surge", "name": "寒焰涌动", "row": 0, "col": 4, "size": 3, "cooldown": 10.0, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 220, "burn": 6},
			{"id": "twin_resonance_furnace", "name": "寒焰共鸣炉", "row": 1, "col": 1, "size": 2, "cooldown": 5.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "haste_up": 2.5, "boss_shield": 360},
			{"id": "twin_bind", "name": "霜缚寒链", "row": 1, "col": 3, "size": 1, "cooldown": 4.6, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_2", "slow_sec": 2.5},
			{"id": "twin_shield_breaker", "name": "碎盾重锤", "row": 1, "col": 4, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "HERO_SHIELD_GTE_1000", "internal_cd": 7.0},
		],
	},
	{
		"id": "boss_frostflame_baal", "name": "熔霜巨像·巴尔", "hp": 25500, "act": 2, "tier_kind": "boss", "is_boss": true, "rows": 2, "talents": ["bt_shield_crusher", "bt_adapt"], "danger_cols": [3],
		"phase2": {"hp_pct": 0.5, "cleanse_pct": 0.5, "shield": 1400, "dmg_boost": 30, "danger_cols": [1, 4], "banner": "二阶段 · 熔霜过载！危险列切换为 C2 / C5"},
		"skills": [
			{"id": "lava_cleave", "name": "熔岩顺劈", "row": 0, "col": 0, "size": 2, "cooldown": 3.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 170, "burn": 5},
			{"id": "armor_break", "name": "破甲死刑", "row": 0, "col": 2, "size": 1, "cooldown": 4.7, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 215, "vuln": 2, "execute_vuln": 4, "execute_damage": 305},
			{"id": "winter_ray", "name": "凛冬射线", "row": 0, "col": 3, "size": 1, "cooldown": 6.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "COLUMN_3", "freeze": 3.2},
			{"id": "frostflame_annihilation", "name": "熔霜湮灭", "row": 0, "col": 5, "size": 3, "cooldown": 10.8, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 250, "poison": 5},
			{"id": "baal_furnace_core", "name": "熔炉核心", "row": 1, "col": 0, "size": 2, "cooldown": 5.5, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.6, "boss_shield": 420},
			{"id": "baal_shield_breaker", "name": "碎盾重锤", "row": 1, "col": 2, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "HERO_SHIELD_GTE_1000", "internal_cd": 6.5},
			{"id": "baal_pain_purge", "name": "痛楚净化", "row": 1, "col": 5, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "BOSS_DOT_GTE_50", "internal_cd": 6.5, "damage": 125},
		],
	},
	{
		"id": "boss_void_stalker", "name": "虚空掠食者", "hp": 27700, "act": 3, "tier_kind": "normal", "rows": 1, "talents": ["bt_adapt"], "danger_cols": [],
		"skills": [
			{"id": "stalker_bite", "name": "虚空噬咬", "row": 0, "col": 1, "size": 2, "cooldown": 3.1, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 310, "vuln": 2},
			{"id": "stalker_spore", "name": "孢子毒雾", "row": 0, "col": 3, "size": 2, "cooldown": 4.9, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 250, "poison": 8},
			{"id": "stalker_lash", "name": "触须鞭笞", "row": 0, "col": 5, "size": 2, "cooldown": 6.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 210, "burn": 5},
		],
	},
	{
		"id": "boss_void_sentinel", "name": "虚空守门者", "hp": 29700, "act": 3, "tier_kind": "elite", "rows": 2, "talents": ["bt_carapace", "bt_void_veil"], "danger_cols": [2],
		"skills": [
			{"id": "void_strike", "name": "虚空打击", "row": 0, "col": 0, "size": 2, "cooldown": 3.1, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 315, "vuln": 2},
			{"id": "void_lock_c3", "name": "虚空禁锢", "row": 0, "col": 2, "size": 1, "cooldown": 6.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "COLUMN_2", "freeze": 3.4},
			{"id": "void_pulse", "name": "虚空脉冲", "row": 0, "col": 4, "size": 3, "cooldown": 10.5, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 285, "poison": 7},
			{"id": "sentinel_void_pillar", "name": "虚空能量柱", "row": 1, "col": 0, "size": 2, "cooldown": 5.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.8, "boss_shield": 680},
			{"id": "sentinel_jam_pulse", "name": "干扰脉冲", "row": 1, "col": 4, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "PLAYER_LINKS_10", "internal_cd": 5.5, "damage": 130, "slow_sec": 2.5},
		],
	},
	{
		"id": "boss_void_weaver", "name": "虚空织网者·萨拉", "hp": 50300, "act": 3, "tier_kind": "boss", "is_boss": true, "rows": 2, "talents": ["bt_carapace", "bt_void_veil", "bt_adapt"], "danger_cols": [2, 5],
		"phase2": {"hp_pct": 0.5, "cleanse_pct": 0.5, "shield": 1400, "dmg_boost": 50, "danger_cols": [1, 3, 6], "banner": "二阶段 · 织网终焉！清除半数毒火，危险列切换 C2/C4/C7"},
		"skills": [
			{"id": "void_rend", "name": "虚空撕裂", "row": 0, "col": 0, "size": 2, "cooldown": 3.9, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 215, "vuln": 2, "execute_vuln": 4, "execute_damage": 260},
			{"id": "dim_lock", "name": "次元封锁", "opening_charge": 2.6, "row": 0, "col": 2, "size": 1, "cooldown": 6.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "COLUMN_2_AND_5", "freeze": 3.4},
			{"id": "shadow_miasma", "name": "暗影瘴气", "row": 0, "col": 3, "size": 2, "cooldown": 6.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "damage": 80, "poison": 4, "burn": 4},
			{"id": "void_collapse", "name": "虚空坍缩", "row": 0, "col": 5, "size": 3, "cooldown": 11.5, "cast_time": 3.2, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 180, "clear_shield": true, "vuln": 2},
			{"id": "weaver_void_core", "name": "虚空织核", "row": 1, "col": 0, "size": 2, "cooldown": 6.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.2, "haste_up": 2.0, "boss_shield": 450},
			{"id": "weaver_pain_purge", "name": "痛楚净化", "row": 1, "col": 2, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "BOSS_DOT_GTE_50", "internal_cd": 7.5, "damage": 85},
			{"id": "weaver_shield_breaker", "name": "碎盾重锤", "row": 1, "col": 5, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "HERO_SHIELD_GTE_1000", "internal_cd": 7.5},
		],
	},
	# ── 3 个 2×8 精英（索引 9..11，上排主攻/大招 + 下排驱动与响应）──────────────────
	{
		"id": "boss_octo_captain", "name": "狂刃船长·达维", "hp": 14500, "act": 2, "tier_kind": "elite", "rows": 2, "talents": ["bt_carapace"], "danger_cols": [],
		"skills": [
			{"id": "octo_slash", "name": "狂刃连斩", "row": 0, "col": 0, "size": 2, "cooldown": 3.1, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 225, "vuln": 2},
			{"id": "octo_flurry", "name": "八臂乱刃", "row": 0, "col": 2, "size": 1, "cooldown": 4.8, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 155, "vuln": 1},
			{"id": "octo_ultimate", "name": "血潮狂刃", "row": 0, "col": 4, "size": 2, "cooldown": 9.6, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 220, "vuln": 2},
			{"id": "octo_crit_furnace", "name": "暴击充能炉", "row": 1, "col": 1, "size": 2, "cooldown": 5.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.6, "haste_up": 2.0, "boss_shield": 360},
			{"id": "octo_jam_pulse", "name": "干扰脉冲", "row": 1, "col": 4, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "PLAYER_LINKS_10", "internal_cd": 6.0, "damage": 105, "slow_sec": 2.5},
		],
	},
	{
		"id": "boss_barnacle_tycoon", "name": "深渊甲壳·藤壶领主", "hp": 14000, "act": 2, "tier_kind": "elite", "rows": 2, "talents": ["bt_carapace"], "danger_cols": [],
		"skills": [
			{"id": "barnacle_claw", "name": "甲壳重钳", "row": 0, "col": 0, "size": 2, "cooldown": 3.3, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 240, "vuln": 2},
			{"id": "barnacle_bash", "name": "深渊震荡", "row": 0, "col": 2, "size": 1, "cooldown": 5.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 160, "vuln": 1},
			{"id": "barnacle_ultimate", "name": "万钧巨钳", "row": 0, "col": 4, "size": 2, "cooldown": 10.0, "cast_time": 3.0, "shield_break": 2, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 240, "vuln": 2},
			{"id": "barnacle_bulwark", "name": "产盾壁垒", "row": 1, "col": 0, "size": 2, "cooldown": 5.4, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.2, "boss_shield": 380},
			{"id": "barnacle_crusher", "name": "碎盾重锤", "row": 1, "col": 4, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "HERO_SHIELD_GTE_1000", "internal_cd": 6.5},
		],
	},
	{
		"id": "boss_infernal_lord", "name": "炼狱炎魔·阿兹", "hp": 29600, "act": 3, "tier_kind": "elite", "rows": 2, "talents": ["bt_toxic_skin"], "danger_cols": [3],
		"skills": [
			{"id": "infernal_claw", "name": "炎魔利爪", "row": 0, "col": 0, "size": 2, "cooldown": 3.3, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "HATE_TARGET", "damage": 310, "burn": 7, "vuln": 1},
			{"id": "infernal_tar", "name": "焦油喷涌", "row": 0, "col": 2, "size": 1, "cooldown": 5.2, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ROW_0_AND_1", "damage": 225, "burn": 7},
			{"id": "infernal_ultimate", "name": "炼狱浩劫", "row": 0, "col": 4, "size": 3, "cooldown": 11.0, "cast_time": 3.1, "shield_break": 3, "is_ultimate": true, "target": "ALL_ALLIES", "damage": 290, "burn": 6},
			{"id": "infernal_core", "name": "熔岩炉心", "row": 1, "col": 0, "size": 2, "cooldown": 6.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "SELF", "directions": ["UP"], "charge_up": 1.8, "boss_shield": 580},
			{"id": "infernal_purge", "name": "痛楚净化", "row": 1, "col": 4, "size": 2, "cooldown": 0.0, "cast_time": 0.0, "shield_break": 0, "is_ultimate": false, "target": "ALL_ALLIES", "trigger_mode": "RESPONSE", "response_cond": "BOSS_DOT_GTE_50", "internal_cd": 7.0, "damage": 150},
		],
	},
]

# ── 3 幕 27 格战役（每幕 9 格，boss_idx 指向 BOSSES）──────────────────────────
const CAMPAIGN: Array[Dictionary] = [
	# 第 1 幕
	{"act": 1, "step": 1, "label": "1-1 营地", "type": "personal_event"},
	{"act": 1, "step": 2, "label": "1-2 营地", "type": "personal_event"},
	{"act": 1, "step": 3, "label": "1-3 小怪", "type": "battle", "kind": "normal", "boss_idx": 0, "gold": 6},
	{"act": 1, "step": 4, "label": "1-4 营地", "type": "personal_event"},
	{"act": 1, "step": 5, "label": "1-5 营地", "type": "personal_event"},
	{"act": 1, "step": 6, "label": "1-6 精英", "type": "battle", "kind": "elite", "boss_idx": 1, "gold": 9},
	{"act": 1, "step": 7, "label": "1-7 营地", "type": "personal_event"},
	{"act": 1, "step": 8, "label": "1-8 营地", "type": "personal_event"},
	{"act": 1, "step": 9, "label": "1-9 首领", "type": "battle", "kind": "boss", "boss_idx": 2, "gold": 12, "loot_act": 1},
	# 第 2 幕
	{"act": 2, "step": 1, "label": "2-1 营地", "type": "personal_event"},
	{"act": 2, "step": 2, "label": "2-2 营地", "type": "personal_event"},
	{"act": 2, "step": 3, "label": "2-3 小怪", "type": "battle", "kind": "normal", "boss_idx": 3, "gold": 8},
	{"act": 2, "step": 4, "label": "2-4 营地", "type": "personal_event"},
	{"act": 2, "step": 5, "label": "2-5 营地", "type": "personal_event"},
	{"act": 2, "step": 6, "label": "2-6 精英", "type": "battle", "kind": "elite", "boss_idx": 4, "gold": 11},
	{"act": 2, "step": 7, "label": "2-7 营地", "type": "personal_event"},
	{"act": 2, "step": 8, "label": "2-8 营地", "type": "personal_event"},
	{"act": 2, "step": 9, "label": "2-9 首领", "type": "battle", "kind": "boss", "boss_idx": 5, "gold": 15, "loot_act": 2},
	# 第 3 幕
	{"act": 3, "step": 1, "label": "3-1 营地", "type": "personal_event"},
	{"act": 3, "step": 2, "label": "3-2 营地", "type": "personal_event"},
	{"act": 3, "step": 3, "label": "3-3 小怪", "type": "battle", "kind": "normal", "boss_idx": 6, "gold": 10},
	{"act": 3, "step": 4, "label": "3-4 营地", "type": "personal_event"},
	{"act": 3, "step": 5, "label": "3-5 营地", "type": "personal_event"},
	{"act": 3, "step": 6, "label": "3-6 精英", "type": "battle", "kind": "elite", "boss_idx": 7, "gold": 13},
	{"act": 3, "step": 7, "label": "3-7 营地", "type": "personal_event"},
	{"act": 3, "step": 8, "label": "3-8 营地", "type": "personal_event"},
	{"act": 3, "step": 9, "label": "3-9 首领", "type": "battle", "kind": "boss", "boss_idx": 8, "gold": 0, "final_boss": true},
]

# ── 54 个 4 阶个人天赋（30 通用 + 24 职业专属，全部个人生效，tag / role / starting_tier / t_v1 / t_v2，百分比为小数）──
const SKILLS: Dictionary = {
	# 原有 10 个（起始银阶，单值字段仅作银阶兼容参考）
	"skill_resonance_amp": {
		"id": "skill_resonance_amp", "name": "共鸣增幅", "tag": "TEMPO", "role": "", "starting_tier": 1,
		"desc": "本角色发出的跨行充能额外 +0.3 秒。", "fmt": "本角色发出的跨行充能额外 +{x1} 秒。",
		"t_v1": [0.20, 0.30, 0.40, 0.50], "charge_bonus": 0.30,
	},
	"skill_breaker_pro": {
		"id": "skill_breaker_pro", "name": "破招专家", "tag": "TEMPO", "role": "", "starting_tier": 2,
		"desc": "本角色打断首领大招时，对首领造成 9％ 最大生命伤害，并自身全部技能充能 1.6 秒。",
		"fmt": "本角色打断首领大招时，对首领造成 {p1}％ 最大生命伤害，并自身全部技能充能 {x2} 秒。",
		"t_v1": [0.05, 0.07, 0.09, 0.12], "t_v2": [1.0, 1.3, 1.6, 2.0], "boss_dmg_pct": 0.07, "self_charge": 1.3,
	},
	"skill_first_aid": {
		"id": "skill_first_aid", "name": "急救绷带", "tag": "DEFENSE", "role": "", "starting_tier": 1,
		"desc": "每当生命跌破 35％ 时，立刻获得 240 护盾并驱散 2 层毒烧。",
		"fmt": "每当生命跌破 35％ 时，立刻获得 {n1} 护盾并驱散 {n2} 层毒烧。",
		"t_v1": [160, 240, 340, 460], "t_v2": [2, 2, 3, 4], "hp_pct": 0.35, "shield": 240, "cleanse": 2,
	},
	"skill_swift_start": {
		"id": "skill_swift_start", "name": "迅捷节律", "tag": "TEMPO", "role": "", "starting_tier": 1,
		"desc": "开战与每 8 秒，自身技能加速 4.0 秒。", "fmt": "开战与每 8 秒，自身技能加速 {x1} 秒。",
		"t_v1": [3.0, 4.0, 5.0, 6.0], "duration": 4.0,
	},
	"skill_thorn_aura": {
		"id": "skill_thorn_aura", "name": "荆棘护体", "tag": "DEFENSE", "role": "", "starting_tier": 1,
		"desc": "本角色获得护盾时，对首领造成护盾值 18％ 的伤害。", "fmt": "本角色获得护盾时，对首领造成护盾值 {p1}％ 的伤害。",
		"t_v1": [0.12, 0.18, 0.25, 0.35], "shield_dmg_pct": 0.18,
	},
	"skill_venom_fire": {
		"id": "skill_venom_fire", "name": "毒火精通", "tag": "OFFENSE", "role": "", "starting_tier": 1,
		"desc": "本角色施加的灼烧与剧毒层数额外 +35％。", "fmt": "本角色施加的灼烧与剧毒层数额外 +{p1}％。",
		"t_v1": [0.20, 0.35, 0.50, 0.65], "dot_pct": 0.35,
	},
	"skill_link_charge": {
		"id": "skill_link_charge", "name": "连携专家", "tag": "TEMPO", "role": "", "starting_tier": 3,
		"desc": "本角色每触发 4 次跨行联动，为自身随机 1 个冷却中技能充能 1.8 秒。",
		"fmt": "本角色每触发 4 次跨行联动，为自身随机 1 个冷却中技能充能 {x1} 秒。",
		"t_v1": [0.8, 1.1, 1.4, 1.8], "trigger_count": 4, "charge": 1.1,
	},
	"skill_iron_faith": {
		"id": "skill_iron_faith", "name": "铁壁信念", "tag": "DEFENSE", "role": "", "starting_tier": 1,
		"desc": "本角色受到的直接伤害 -15％，每承受 3 次攻击为自身回复 65 生命。",
		"fmt": "本角色受到的直接伤害 -{p1}％，每承受 3 次攻击为自身回复 {n2} 生命。",
		"t_v1": [0.10, 0.15, 0.20, 0.25], "t_v2": [40, 65, 95, 130], "dmg_red": 0.15, "hit_count": 3, "heal": 65,
	},
	"skill_crit_master": {
		"id": "skill_crit_master", "name": "致命直觉", "tag": "OFFENSE", "role": "", "starting_tier": 2,
		"desc": "本角色所有技能暴击率 +14％，暴击倍率提升至 1.85 倍。",
		"fmt": "本角色所有技能暴击率 +{p1}％，暴击倍率提升至 {x2} 倍。",
		"t_v1": [0.06, 0.10, 0.14, 0.18], "t_v2": [1.60, 1.70, 1.85, 2.00], "crit_add": 0.10, "crit_mult": 1.70,
	},
	"skill_fast_hands": {
		"id": "skill_fast_hands", "name": "疾速运转", "tag": "TEMPO", "role": "", "starting_tier": 2,
		"desc": "本角色所有主动技能冷却时间永久 -14％。", "fmt": "本角色所有主动技能冷却时间永久 -{p1}％。",
		"t_v1": [0.06, 0.10, 0.14, 0.18], "cd_red": 0.10,
	},
	# 新增 8 个源自 4 阶技能实证库的个人天赋（起始铜阶）
	"skill_steel_honing": {
		"id": "skill_steel_honing", "name": "钢铁磨砺", "tag": "OFFENSE", "role": "", "starting_tier": 0,
		"desc": "本角色武器技能触发时，其相邻技能本场暴击率 +3％。",
		"fmt": "本角色武器技能触发时，其相邻技能本场暴击率 +{p1}％。",
		"t_v1": [0.03, 0.06, 0.09, 0.12],
	},
	"skill_snowstorm": {
		"id": "skill_snowstorm", "name": "雪暴追击", "tag": "OFFENSE", "role": "", "starting_tier": 0,
		"desc": "冻结敌技时，本行随机武器或直伤法术本场 +12 伤害。", "fmt": "冻结敌技时，本行随机武器或直伤法术本场 +{n1} 伤害。",
		"t_v1": [12, 24, 36, 48],
	},
	"skill_toxin_amp": {
		"id": "skill_toxin_amp", "name": "毒素增效", "tag": "OFFENSE", "role": "", "starting_tier": 0,
		"desc": "本角色附加剧毒额外 +1 层。", "fmt": "本角色附加剧毒额外 +{n1} 层。",
		"t_v1": [1, 2, 3, 4],
	},
	"skill_keen_eye": {
		"id": "skill_keen_eye", "name": "敏锐眼光", "tag": "OFFENSE", "role": "", "starting_tier": 0,
		"desc": "本角色所有技能暴击率 +4％。", "fmt": "本角色所有技能暴击率 +{p1}％。",
		"t_v1": [0.04, 0.08, 0.12, 0.16], "crit_add": 0.04,
	},
	"skill_hard_shell": {
		"id": "skill_hard_shell", "name": "硬壳护佑", "tag": "DEFENSE", "role": "", "starting_tier": 0,
		"desc": "每当生命从半血以上降至半血或以下时，获得最大生命 20％ 的护盾。",
		"fmt": "每当生命从半血以上降至半血或以下时，获得最大生命 {p1}％ 的护盾。",
		"t_v1": [0.20, 0.30, 0.40, 0.50], "hp_pct": 0.50,
	},
	"skill_defense_grid": {
		"id": "skill_defense_grid", "name": "防御网格", "tag": "DEFENSE", "role": "", "starting_tier": 0,
		"desc": "每触发 4 次技能，本角色获得最大生命 10％ 的护盾。",
		"fmt": "每触发 4 次技能，本角色获得最大生命 {p1}％ 的护盾。",
		"t_v1": [0.10, 0.15, 0.20, 0.25],
	},
	"skill_herbal_tonic": {
		"id": "skill_herbal_tonic", "name": "草药补剂", "tag": "DEFENSE", "role": "", "starting_tier": 0,
		"desc": "开战与每 8 秒，自身获得 2 层再生。", "fmt": "开战与每 8 秒，自身获得 {n1} 层再生。",
		"t_v1": [2, 4, 6, 8],
	},
	"skill_disciplined": {
		"id": "skill_disciplined", "name": "逆境磨炼", "tag": "TEMPO", "role": "", "starting_tier": 0,
		"desc": "本角色技能被减速或冻结时，随机 1 件技能本场伤害、护盾、治疗 +15。",
		"fmt": "本角色技能被减速或冻结时，随机 1 件技能本场伤害、护盾、治疗 +{n1}。",
		"t_v1": [15, 30, 45, 60],
	},
	# ── 新增 12 个通用天赋：补齐 30 通用 = 10 攻伐 + 10 壁垒 + 10 节律 ──
	"skill_ember_mastery": {
		"id": "skill_ember_mastery", "name": "炽焰强化", "tag": "OFFENSE", "role": "", "starting_tier": 0,
		"desc": "本角色附加灼烧额外 +1 层。", "fmt": "本角色附加灼烧额外 +{n1} 层。",
		"t_v1": [1, 2, 3, 4],
	},
	"skill_armor_pierce": {
		"id": "skill_armor_pierce", "name": "破甲连击", "tag": "OFFENSE", "role": "", "starting_tier": 0,
		"desc": "首领处于暴露时，本角色造成的直接伤害 +12％。", "fmt": "首领处于暴露时，本角色造成的直接伤害 +{p1}％。",
		"t_v1": [0.12, 0.18, 0.25, 0.35],
	},
	"skill_opening_salvo": {
		"id": "skill_opening_salvo", "name": "连环齐射", "tag": "OFFENSE", "role": "", "starting_tier": 1,
		"desc": "武器或法术每触发 3 次，额外对首领造成 160 伤害。", "fmt": "武器或法术每触发 3 次，额外对首领造成 {n1} 伤害。",
		"t_v1": [100, 160, 240, 340],
	},
	"skill_execute_instinct": {
		"id": "skill_execute_instinct", "name": "斩杀本能", "tag": "OFFENSE", "role": "", "starting_tier": 2,
		"desc": "首领生命低于 40％ 时，本角色直接伤害 +30％。", "fmt": "首领生命低于 40％ 时，本角色直接伤害 +{p1}％。",
		"t_v1": [0.15, 0.22, 0.30, 0.40],
	},
	"skill_vital_surge": {
		"id": "skill_vital_surge", "name": "生命涌动", "tag": "DEFENSE", "role": "", "starting_tier": 0,
		"desc": "开战与每 8 秒，自身获得 60 护盾。", "fmt": "开战与每 8 秒，自身获得 {n1} 护盾。",
		"t_v1": [60, 100, 150, 220],
	},
	"skill_cleanse_ward": {
		"id": "skill_cleanse_ward", "name": "净化庇佑", "tag": "DEFENSE", "role": "", "starting_tier": 0,
		"desc": "本角色每次被驱散或受治疗时，获得 20 护盾。", "fmt": "本角色每次被驱散或受治疗时，获得 {n1} 护盾。",
		"t_v1": [20, 32, 48, 68],
	},
	"skill_second_wind": {
		"id": "skill_second_wind", "name": "绝境复苏", "tag": "DEFENSE", "role": "", "starting_tier": 1, "hp_pct": 0.50,
		"desc": "每当生命跌破 50％ 时，自身获得 6 层再生。", "fmt": "每当生命跌破 50％ 时，自身获得 {n1} 层再生。",
		"t_v1": [4, 6, 9, 12],
	},
	"skill_team_bulwark": {
		"id": "skill_team_bulwark", "name": "同舟共济", "tag": "DEFENSE", "role": "", "starting_tier": 2,
		"desc": "开战与每 8 秒，全队获得 120 护盾。", "fmt": "开战与每 8 秒，全队获得 {n1} 护盾。",
		"t_v1": [50, 80, 120, 175],
	},
	"skill_quick_reload": {
		"id": "skill_quick_reload", "name": "快速装填", "tag": "TEMPO", "role": "", "starting_tier": 0,
		"desc": "本行非弹药技能每触发 3 次，各弹药技能装填 1 发，成功装填时加速 1.0 秒。", "fmt": "本行非弹药技能每触发 3 次，各弹药技能装填 {n1} 发，成功装填时加速 {x2} 秒。",
		"t_v1": [1, 1, 2, 2], "t_v2": [1.0, 1.5, 2.0, 2.5],
	},
	"skill_haste_flow": {
		"id": "skill_haste_flow", "name": "疾风流转", "tag": "TEMPO", "role": "", "starting_tier": 0,
		"desc": "本角色技能获得加速时，随机 1 个冷却中技能充能 0.3 秒。", "fmt": "本角色技能获得加速时，随机 1 个冷却中技能充能 {x1} 秒。",
		"t_v1": [0.30, 0.45, 0.65, 0.90],
	},
	"skill_chill_tempo": {
		"id": "skill_chill_tempo", "name": "寒流节拍", "tag": "TEMPO", "role": "", "starting_tier": 1,
		"desc": "每当首领技能被冻结，本角色随机 1 个冷却中技能充能 0.75 秒。", "fmt": "每当首领技能被冻结，本角色随机 1 个冷却中技能充能 {x1} 秒。",
		"t_v1": [0.50, 0.75, 1.00, 1.35],
	},
	"skill_raid_sync": {
		"id": "skill_raid_sync", "name": "团本共振", "tag": "TEMPO", "role": "", "starting_tier": 2,
		"desc": "开战与每 8 秒，全队技能加速 3.6 秒。", "fmt": "开战与每 8 秒，全队技能加速 {x1} 秒。",
		"t_v1": [2.0, 2.8, 3.6, 4.5],
	},
	# ── 新增 24 个职业专属天赋（TANK / MELEE / CASTER / HEALER 各 6 个：2 攻伐 + 2 壁垒 + 2 节律）──
	"skill_tank_aegis_wall": {
		"id": "skill_tank_aegis_wall", "name": "不屈壁垒", "tag": "DEFENSE", "role": "TANK", "starting_tier": 0,
		"desc": "本角色获得的护盾量额外 +12％。", "fmt": "本角色获得的护盾量额外 +{p1}％。",
		"t_v1": [0.12, 0.18, 0.25, 0.35],
	},
	"skill_tank_taunt_guard": {
		"id": "skill_tank_taunt_guard", "name": "钢铁挑衅", "tag": "DEFENSE", "role": "TANK", "starting_tier": 1,
		"desc": "自身处于嘲讽状态时，受到的直接伤害额外 -15％。", "fmt": "自身处于嘲讽状态时，受到的直接伤害额外 -{p1}％。",
		"t_v1": [0.10, 0.15, 0.20, 0.26],
	},
	"skill_tank_counter_slam": {
		"id": "skill_tank_counter_slam", "name": "盾反重击", "tag": "OFFENSE", "role": "TANK", "starting_tier": 0,
		"desc": "受击 2 次反击 45 伤害，另加期间护盾吸收量的 2％。", "fmt": "受击 2 次反击 {n1} 伤害，另加期间护盾吸收量的 2％。",
		"t_v1": [45, 70, 105, 150],
	},
	"skill_tank_frost_shatter": {
		"id": "skill_tank_frost_shatter", "name": "碎冰铁拳", "tag": "OFFENSE", "role": "TANK", "starting_tier": 2,
		"desc": "自身护盾 ≥ 250 时，本角色直接伤害 +45％。", "fmt": "自身护盾 ≥ 250 时，本角色直接伤害 +{p1}％。",
		"t_v1": [0.25, 0.35, 0.45, 0.60],
	},
	"skill_tank_frontline_pace": {
		"id": "skill_tank_frontline_pace", "name": "前线节律", "tag": "TEMPO", "role": "TANK", "starting_tier": 1,
		"desc": "自身每受到首领攻击 3 次，为下方相邻队友随机 1 个冷却中技能充能 1.0 秒。", "fmt": "自身每受到首领攻击 3 次，为下方相邻队友随机 1 个冷却中技能充能 {x1} 秒。",
		"t_v1": [0.70, 1.00, 1.30, 1.70],
	},
	"skill_tank_bulwark_aura": {
		"id": "skill_tank_bulwark_aura", "name": "守护光环", "tag": "TEMPO", "role": "TANK", "starting_tier": 3,
		"desc": "开战与每 8 秒，全队获得 210 护盾并使全队所有技能加速 1.5 秒。", "fmt": "开战与每 8 秒，全队获得 {n1} 护盾并使全队所有技能加速 {x2} 秒。",
		"t_v1": [90, 120, 160, 210], "t_v2": [1.5, 1.5, 1.5, 1.5],
	},
	"skill_melee_bloodlust": {
		"id": "skill_melee_bloodlust", "name": "嗜血狂袭", "tag": "OFFENSE", "role": "MELEE", "starting_tier": 0,
		"desc": "本角色每次触发暴击，本场自身所有武器伤害 +4。", "fmt": "本角色每次触发暴击，本场自身所有武器伤害 +{n1}。",
		"t_v1": [4, 6, 9, 13],
	},
	"skill_melee_ammo_frenzy": {
		"id": "skill_melee_ammo_frenzy", "name": "火力倾泻", "tag": "OFFENSE", "role": "MELEE", "starting_tier": 1,
		"desc": "弹药技能直伤 +22％。每装填 1 发本场 +40 伤害。打空时 +12，吟唱中破招 1 格。", "fmt": "弹药技能直伤 +{p1}％。每装填 1 发本场 +{n2} 伤害。打空时 +12，吟唱中破招 1 格。",
		"t_v1": [0.15, 0.22, 0.30, 0.40], "t_v2": [24, 40, 72, 96],
	},
	"skill_melee_battle_vigor": {
		"id": "skill_melee_battle_vigor", "name": "战意回血", "tag": "DEFENSE", "role": "MELEE", "starting_tier": 0,
		"desc": "本角色每次触发暴击，为自身回复 22 生命。", "fmt": "本角色每次触发暴击，为自身回复 {n1} 生命。",
		"t_v1": [22, 34, 50, 72],
	},
	"skill_melee_parry_stance": {
		"id": "skill_melee_parry_stance", "name": "格挡姿态", "tag": "DEFENSE", "role": "MELEE", "starting_tier": 1,
		"desc": "本角色每触发 3 次武器技能，自身获得 85 护盾。", "fmt": "本角色每触发 3 次武器技能，自身获得 {n1} 护盾。",
		"t_v1": [55, 85, 125, 175],
	},
	"skill_melee_combo_rush": {
		"id": "skill_melee_combo_rush", "name": "连击冲锋", "tag": "TEMPO", "role": "MELEE", "starting_tier": 2,
		"desc": "本角色触发暴击时，随机 1 个本行冷却中技能充能 0.9 秒。", "fmt": "本角色触发暴击时，随机 1 个本行冷却中技能充能 {x1} 秒。",
		"t_v1": [0.45, 0.65, 0.90, 1.20],
	},
	"skill_melee_warlord_cry": {
		"id": "skill_melee_warlord_cry", "name": "战神号令", "tag": "TEMPO", "role": "MELEE", "starting_tier": 3,
		"desc": "开战与每 8 秒，本场全队伤害 +24％，全队暴击率 +15％。", "fmt": "开战与每 8 秒，本场全队伤害 +{p1}％，全队暴击率 +{p2}％。",
		"t_v1": [0.10, 0.14, 0.18, 0.24], "t_v2": [0.08, 0.10, 0.12, 0.15],
	},
	"skill_caster_inferno": {
		"id": "skill_caster_inferno", "name": "烈焰余温", "tag": "OFFENSE", "role": "CASTER", "starting_tier": 0,
		"desc": "本角色法术技能造成的直接伤害额外 +10％。", "fmt": "本角色法术技能造成的直接伤害额外 +{p1}％。",
		"t_v1": [0.10, 0.16, 0.23, 0.32],
	},
	"skill_caster_toxic_catalyst": {
		"id": "skill_caster_toxic_catalyst", "name": "毒火共鸣", "tag": "OFFENSE", "role": "CASTER", "starting_tier": 1,
		"desc": "毒火并存时，自身直伤 +22％，法术命中再叠 1 层灼烧和剧毒。", "fmt": "毒火并存时，自身直伤 +{p1}％，法术命中再叠 1 层灼烧和剧毒。",
		"t_v1": [0.15, 0.22, 0.30, 0.40],
	},
	"skill_caster_mana_barrier": {
		"id": "skill_caster_mana_barrier", "name": "奥术屏障", "tag": "DEFENSE", "role": "CASTER", "starting_tier": 0,
		"desc": "本角色每触发 3 次技能，自身获得 45 护盾。", "fmt": "本角色每触发 3 次技能，自身获得 {n1} 护盾。",
		"t_v1": [45, 70, 105, 145],
	},
	"skill_caster_frost_ward": {
		"id": "skill_caster_frost_ward", "name": "霜甲护身", "tag": "DEFENSE", "role": "CASTER", "starting_tier": 2,
		"desc": "冻结敌技时全队获得 88 护盾。命中危险列时，同列主动输出技能本场 +4 伤害。", "fmt": "冻结敌技时全队获得 {n1} 护盾。命中危险列时，同列主动输出技能本场 +4 伤害。",
		"t_v1": [40, 60, 88, 125],
	},
	"skill_caster_arcane_echo": {
		"id": "skill_caster_arcane_echo", "name": "奥术回响", "tag": "TEMPO", "role": "CASTER", "starting_tier": 1,
		"desc": "本角色法术技能冷却时间额外 -10％。", "fmt": "本角色法术技能冷却时间额外 -{p1}％。",
		"t_v1": [0.06, 0.10, 0.14, 0.18],
	},
	"skill_caster_star_convergence": {
		"id": "skill_caster_star_convergence", "name": "星界汇聚", "tag": "TEMPO", "role": "CASTER", "starting_tier": 3,
		"desc": "本角色每触发 4 次技能，为全队随机 2 个冷却中技能充能 1.5 秒，并为首领附加 10 层灼烧。", "fmt": "本角色每触发 4 次技能，为全队随机 2 个冷却中技能充能 {x1} 秒，并为首领附加 {n2} 层灼烧。",
		"t_v1": [0.80, 1.00, 1.20, 1.50], "t_v2": [4, 6, 8, 10],
	},
	"skill_healer_overheal_shield": {
		"id": "skill_healer_overheal_shield", "name": "溢疗护盾", "tag": "DEFENSE", "role": "HEALER", "starting_tier": 0,
		"desc": "治疗时附加治疗量 25％ 的护盾。此盾耗尽时，目标核心充能 0.6 秒。", "fmt": "治疗时附加治疗量 {p1}％ 的护盾。此盾耗尽时，目标核心充能 0.6 秒。",
		"t_v1": [0.25, 0.35, 0.45, 0.60],
	},
	"skill_healer_spring_grace": {
		"id": "skill_healer_spring_grace", "name": "圣泉恩泽", "tag": "DEFENSE", "role": "HEALER", "starting_tier": 1,
		"desc": "本角色所有治疗效果额外 +18％。", "fmt": "本角色所有治疗效果额外 +{p1}％。",
		"t_v1": [0.12, 0.18, 0.26, 0.36],
	},
	"skill_healer_holy_wrath": {
		"id": "skill_healer_holy_wrath", "name": "圣光惩击", "tag": "OFFENSE", "role": "HEALER", "starting_tier": 0,
		"desc": "本角色每次治疗队友或驱散减益时，对首领造成 28 伤害。", "fmt": "本角色每次治疗队友或驱散减益时，对首领造成 {n1} 伤害。",
		"t_v1": [28, 44, 66, 95],
	},
	"skill_healer_radiant_burn": {
		"id": "skill_healer_radiant_burn", "name": "炽光净焰", "tag": "OFFENSE", "role": "HEALER", "starting_tier": 2,
		"desc": "本角色造成直接伤害时，额外为首领附加 5 层灼烧。", "fmt": "本角色造成直接伤害时，额外为首领附加 {n1} 层灼烧。",
		"t_v1": [2, 3, 5, 7],
	},
	"skill_healer_blessed_tempo": {
		"id": "skill_healer_blessed_tempo", "name": "祝福节拍", "tag": "TEMPO", "role": "HEALER", "starting_tier": 1,
		"desc": "本角色治疗队友时，为该队友随机 1 个冷却中技能充能 0.5 秒。", "fmt": "本角色治疗队友时，为该队友随机 1 个冷却中技能充能 {x1} 秒。",
		"t_v1": [0.35, 0.50, 0.70, 0.95],
	},
	"skill_healer_divine_chorus": {
		"id": "skill_healer_divine_chorus", "name": "神圣大合唱", "tag": "TEMPO", "role": "HEALER", "starting_tier": 3,
		"desc": "开战与每 8 秒，全队获得 12 层再生，每 7 秒驱散全队 2 层减益并全队回复 175 生命。", "fmt": "开战与每 8 秒，全队获得 {n1} 层再生，每 7 秒驱散全队 2 层减益并全队回复 {n2} 生命。",
		"t_v1": [4, 6, 8, 12], "t_v2": [60, 90, 125, 175],
	},
}
const TALENTS: Dictionary = SKILLS
const RELICS: Dictionary = SKILLS

# ── 3 大定向导师（只传对应机制族技能/天赋，3 选 1 免费，重掷花金且每幕上限 1 次）──
const TRAINERS: Dictionary = {
	"trainer_offense": {
		"id": "trainer_offense", "name": "攻伐导师", "role": "OFFENSE",
		"desc": "只传授攻伐机制族技能与天赋：暴击、灼烧、剧毒、弹药、武器。",
		"tags": ["暴击", "灼烧", "剧毒", "弹药", "武器"], "hiddenTagsAny": ["暴击", "灼烧", "剧毒", "弹药", "武器"],
		"picks": 3, "is_free": true, "reroll_cost": 2, "reroll_max": 1,
	},
	"trainer_defense": {
		"id": "trainer_defense", "name": "壁垒导师", "role": "DEFENSE",
		"desc": "只传授壁垒机制族技能与天赋：护盾、生命、治疗、再生。",
		"tags": ["护盾", "生命", "治疗", "再生"], "hiddenTagsAny": ["护盾", "生命", "治疗", "再生"],
		"picks": 3, "is_free": true, "reroll_cost": 2, "reroll_max": 1,
	},
	"trainer_tempo": {
		"id": "trainer_tempo", "name": "节律导师", "role": "TEMPO",
		"desc": "只传授节律机制族技能与天赋：充能、加速、减速、冻结。",
		"tags": ["充能", "加速", "减速", "冻结"], "hiddenTagsAny": ["充能", "加速", "减速", "冻结"],
		"picks": 3, "is_free": true, "reroll_cost": 2, "reroll_max": 1,
	},
}

# ── 个人随机 3 选 1 奇遇事件池（对当前角色个人生效）────────────────────────────
const PERSONAL_EVENTS: Dictionary = {
	# 商店类：由导师与特化研习承接
	"shop_role": {"id": "shop_role", "name": "职业专营", "desc": "出售本职业技能"},
	"shop_bronze": {"id": "shop_bronze", "name": "青铜铺", "desc": "出售铜阶技能"},
	"shop_silver": {"id": "shop_silver", "name": "白银铺", "desc": "出售银阶技能"},
	"shop_gold": {"id": "shop_gold", "name": "黄金铺", "desc": "出售金阶技能"},
	"shop_diamond": {"id": "shop_diamond", "name": "钻石铺", "desc": "出售钻阶技能"},
	"shop_heavy": {"id": "shop_heavy", "name": "重型秘市", "desc": "出售占 2 至 3 格的技能"},
	"shop_cross": {"id": "shop_cross", "name": "跨职黑市", "desc": "出售其他职业技能"},
	"shop_high": {"id": "shop_high", "name": "高阶特供", "desc": "出售金阶和钻阶技能"},
	"shop_support": {"id": "shop_support", "name": "团辅秘阁", "desc": "出售护盾、治疗、充能或加速技能"},
	"shop_enchant": {"id": "shop_enchant", "name": "附魔铺", "desc": "出售附魔技能"},
	"shop_burn": {"id": "shop_burn", "name": "灼烧铺", "desc": "出售灼烧相关技能"},
	"shop_shield": {"id": "shop_shield", "name": "护盾铺", "desc": "出售护盾相关技能"},
	"shop_ammo": {"id": "shop_ammo", "name": "弹药铺", "desc": "出售弹药相关技能"},
	"shop_poison": {"id": "shop_poison", "name": "剧毒铺", "desc": "出售剧毒相关技能"},
	"shop_freeze": {"id": "shop_freeze", "name": "冻结铺", "desc": "出售冻结相关技能"},
	"shop_weapon": {"id": "shop_weapon", "name": "武器铺", "desc": "出售武器技能"},
	"shop_spell": {"id": "shop_spell", "name": "法术铺", "desc": "出售法术技能"},
	"shop_tank": {"id": "shop_tank", "name": "铁壁铺", "desc": "出售铁壁骑士技能"},
	"shop_melee": {"id": "shop_melee", "name": "狂战铺", "desc": "出售狂战先锋技能"},
	"shop_caster": {"id": "shop_caster", "name": "秘术铺", "desc": "出售星火秘术师技能"},
	"shop_healer": {"id": "shop_healer", "name": "圣泉铺", "desc": "出售圣泉牧师技能"},
	# 3 大定向导师
	"trainer_offense": {"id": "trainer_offense", "name": "攻伐导师", "desc": "暴击、灼烧、剧毒、弹药、武器类天赋 3 选 1。"},
	"trainer_defense": {"id": "trainer_defense", "name": "壁垒导师", "desc": "护盾、生命、治疗、再生类天赋 3 选 1。"},
	"trainer_tempo": {"id": "trainer_tempo", "name": "节律导师", "desc": "充能、加速、减速、冻结类天赋 3 选 1。"},
	# 附魔祭坛与锻造升阶
	"altar_enchant": {"id": "altar_enchant", "name": "附魔祭坛", "desc": "为 1 件技能附加 1 个附魔（第 2 幕起，每幕 1 次）。"},
	"blacksmith": {"id": "blacksmith", "name": "技能大师", "desc": "1 件技能免费升 1 阶（含核心）。"},
	# 免费奖励奇遇
	"event_tactical_drill": {"id": "event_tactical_drill", "name": "战术特训", "desc": "战术传授 +1（上限 5），获得 4 金。"},
	"event_relic_vault": {"id": "event_relic_vault", "name": "秘宝奇匣", "desc": "获得 1 件本职业当前幕最高品阶技能。"},
	# 经典奇遇

	"rest": {"id": "rest", "name": "营地休整", "desc": "永久 +110 生命，复活币不足 3 时 +1 颗。"},
	"gamble": {"id": "gamble", "name": "黑市赏金", "desc": "获得 11 金，免费刷新 1 次。"},
	"cross_class": {"id": "cross_class", "name": "跨职秘传", "desc": "从 3 个他职技能中习得 1 个（第 2 幕起）。"},
	"skill_trainer": {"id": "skill_trainer", "name": "天赋导师", "desc": "随机 3 个未习得天赋，3 选 1。"},
	"class_mentor": {"id": "class_mentor", "name": "职业宗师", "desc": "本职业专属天赋 3 选 1，可重掷 1 次。"},
	"raid_supply": {"id": "raid_supply", "name": "补给站", "desc": "全队 +4 金，自身 +70 生命，首刷免费。"},
	"shop_discount": {"id": "shop_discount", "name": "大师特训", "desc": "获得 4 金，本轮 6 折，免费刷新 1 次。"},
	"mystery_item": {"id": "mystery_item", "name": "技能卷", "desc": "获得 1 个本职业当前幕品阶技能，+2 金。"},
}

# ── 条件触发文案（覆盖全部 default_condition / selectable_conditions）────────
const CONDITION_LABELS: Dictionary = {
	"BOSS_CASTING_ULTIMATE": "首领正在吟唱大招",
	"LANE_CASTING_ULTIMATE": "同列大招吟唱",
	"LANE_FEED": "截流 · 同列敌方供能时",
	"LANE_ATTACK": "同列敌方攻击后",
	"LANE_ENEMY_ACTED": "同列任意敌技发动后",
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

## 个人天赋四阶查值：按 t_v1 / t_v2 数组取阶（0 铜 / 1 银 / 2 金 / 3 钻），缺省返回 0。
static func skill_val(sid: String, tier: int, key: String = "v1") -> float:
	var def: Dictionary = SKILLS.get(sid, {}) as Dictionary
	var arr: Variant = def.get("t_" + key, null)
	if arr is Array and (arr as Array).size() > 0:
		return float((arr as Array)[clampi(tier, 0, 3)])
	return 0.0

static func _skill_fmt_num(v: float, decimal: bool) -> String:
	if not decimal: return str(int(roundf(v)))
	var s: String = "%.2f" % v
	if s.ends_with("0"): s = s.left(s.length() - 1)
	if s.ends_with("."): s = s.left(s.length() - 1)
	return s

## 生成某品阶的个人天赋说明：替换 fmt 中的 {p1}/{n1}/{x1}/{p2}/{n2}/{x2}。
static func format_skill_desc(sid: String, tier: int) -> String:
	var def: Dictionary = SKILLS.get(sid, {}) as Dictionary
	var out: String = str(def.get("fmt", def.get("desc", "")))
	if out == "": return ""
	var t: int = clampi(tier, 0, 3)
	for k in ["1", "2"]:
		var v: float = skill_val(sid, t, "v" + str(k))
		out = out.replace("{p" + str(k) + "}", str(int(roundf(v * 100.0))))
		out = out.replace("{n" + str(k) + "}", str(int(roundf(v))))
		out = out.replace("{x" + str(k) + "}", _skill_fmt_num(v, true))
	return out

## 界面字体：按字重缓存 Noto Sans SC 可变字体实例。
static func ui_font(weight: int = 500) -> Font:
	if not _font_cache.has(weight):
		var font: FontVariation = FontVariation.new()
		font.base_font = load(FONT_PATH) as Font
		var tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
		font.variation_opentype = {tag: weight}
		_font_cache[weight] = font
	return _font_cache[weight] as Font
