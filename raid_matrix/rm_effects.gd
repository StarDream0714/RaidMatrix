extends RefCounted
## Raid Matrix v0.2 纯静态效果执行器：四阶 + 战斗实时叠加 + 32 道具 + 21 首领技能 + 2D 剧场事件。

const D := preload("res://raid_matrix/rm_data.gd")
const NON_DIRECT_DMG_IDS: Array[String] = ["item_whetstone", "item_bastion_totem", "item_mana_siphon"]
static func item_has_native_dmg(iid: String) -> bool:
	return (D.ITEMS.get(iid, {}) as Dictionary).has("t_dmg") and not (iid in NON_DIRECT_DMG_IDS)
static func item_has_native_shield(iid: String) -> bool:
	return (D.ITEMS.get(iid, {}) as Dictionary).has("t_shield")
static func item_has_native_heal(iid: String) -> bool:
	return (D.ITEMS.get(iid, {}) as Dictionary).has("t_heal")
static func item_has_native_crit(iid: String) -> bool:
	var def: Dictionary = D.ITEMS.get(iid, {})
	return str(def.get("trigger_mode", "")) != "PASSIVE" and float(def.get("crit", 0.0)) > 0.0

static func _iid(item: Dictionary) -> String: return str(item.get("item_id", item.get("id", "")))
static func _def(item: Dictionary) -> Dictionary: return D.ITEMS.get(_iid(item), {})
static func _name(item: Dictionary) -> String: return str(_def(item).get("name", _iid(item)))
static func _tier(item: Dictionary) -> int: return int(item.get("tier", 0))
static func _hero(sim: RefCounted, row: int) -> Dictionary: return sim.heroes[row] if row >= 0 and row < sim.heroes.size() else {}
static func _cond(item: Dictionary) -> String: return str(item.get("condition", "")) if str(item.get("condition", "")) != "" else str(_def(item).get("default_condition", ""))

## 个人天赋解析（与 rm_sim.hero_skill_tier 同规则）：旧字符串视为银阶，新字典按 tier。
static func _skills_tier(skills: Variant, sid: String) -> int:
	if not (skills is Array): return -1
	for e in (skills as Array):
		if e is Dictionary:
			var id: String = str(e.get("id", e.get("skill_id", e.get("sid", ""))))
			if id == sid: return clampi(int(e.get("tier", 1)), 0, 3)
		elif str(e) == sid: return 1
	return -1
static func _stier(hero: Dictionary, sid: String) -> int: return _skills_tier(hero.get("skills", []), sid)

## 闪耀附魔的被动技能：主数值 ×2（仅被动生效，主动走多重施法）。
static func _shiny_passive(item: Dictionary) -> bool:
	return str(item.get("enchant", "")) == "shiny" and str(_def(item).get("trigger_mode", "")) == "PASSIVE"
static func _shiny_mul(item: Dictionary) -> float: return 2.0 if _shiny_passive(item) else 1.0

static func val_dmg(item: Dictionary, fallback: float) -> float:
	return D.tier_val(_iid(item), "dmg", _tier(item), fallback) * _shiny_mul(item) + float(item.get("live_dmg", 0.0))
static func val_def(item: Dictionary, key: String, fallback: float) -> float:
	var k: String = key.trim_prefix("t_")
	return D.tier_val(_iid(item), k, _tier(item), fallback) * _shiny_mul(item) + float(item.get("live_shield" if k == "shield" else "live_heal", 0.0))
static func val_chg(item: Dictionary, fallback: float) -> float:
	return D.tier_val(_iid(item), "charge", _tier(item), fallback) * _shiny_mul(item)
static func val_stk(item: Dictionary, fallback: float, kind: String = "burn") -> int:
	return int(roundf(D.tier_val(_iid(item), "stacks", _tier(item), fallback) * _shiny_mul(item))) + int(item.get("live_" + kind, 0))

static func crit_chance(item: Dictionary, hero: Dictionary = {}, sim: RefCounted = null) -> float:
	var add: float = 0.0
	var cm_t: int = _stier(hero, "skill_crit_master")
	if cm_t >= 0: add += D.skill_val("skill_crit_master", cm_t, "v1")
	var ke_t: int = _stier(hero, "skill_keen_eye")
	if ke_t >= 0: add += D.skill_val("skill_keen_eye", ke_t, "v1")
	add += float(sim.team_crit_add) if sim != null else 0.0
	return clampf(float(_def(item).get("crit", 0.0)) + float(item.get("live_crit", 0.0)) + add, 0.0, 1.0)
static func crit_mult(hero: Dictionary = {}) -> float:
	var cm_t: int = _stier(hero, "skill_crit_master")
	return D.skill_val("skill_crit_master", cm_t, "v2") if cm_t >= 0 else 1.5

## 统一暴击判定（基础 1.5 倍；武器暴击会唤醒相邻磨刀石与右侧的疾影弹簧刃）。
static func roll_crit(sim: RefCounted, item: Dictionary, hero: Dictionary = {}) -> bool:
	if sim.rng.randf() >= crit_chance(item, hero, sim): return false
	if str(_def(item).get("category", "")) == "WEAPON":
		for dir in ["LEFT", "RIGHT"]:
			for a in sim.get_adjacent_items(item, dir):
				if _iid(a) == "item_whetstone": item["live_dmg"] = float(item.get("live_dmg", 0.0)) + 8.0
	for a in sim.get_adjacent_items(item, "RIGHT"):
		if _iid(a) == "item_switchblade": sim.charge_item(a, val_chg(a, 0.6), item)
	if not hero.is_empty():
		var bl_t: int = _stier(hero, "skill_melee_bloodlust")
		if bl_t >= 0 and sim._cap(hero, "blood", 6):
			for it in sim.items:
				if int(it.get("row", -1)) == int(hero.get("row", -2)) and str(_def(it).get("category", "")) == "WEAPON":
					it["live_dmg"] = float(it.get("live_dmg", 0.0)) + D.skill_val("skill_melee_bloodlust", bl_t, "v1")
		var bv_t: int = _stier(hero, "skill_melee_battle_vigor")
		if bv_t >= 0 and sim._cap(hero, "vigor", 8): sim.heal_hero(hero, D.skill_val("skill_melee_battle_vigor", bv_t, "v1"), hero)
		var cr_t: int = _stier(hero, "skill_melee_combo_rush")
		if cr_t >= 0 and sim._cap(hero, "rush", 6): sim._charge_hero_cd(hero, D.skill_val("skill_melee_combo_rush", cr_t, "v1"), 1)
	return true
## 给首领挂灼烧 / 剧毒：毒火精通按阶增层；毒素增效在剧毒附加时额外加层（每场限 4 次）。
static func boss_dot(sim: RefCounted, hero: Dictionary, kind: String, stacks: int) -> int:
	var n: int = stacks
	var vf_t: int = _stier(hero, "skill_venom_fire")
	if vf_t >= 0:
		n = maxi(n + 1, int(roundf(float(stacks) * (1.0 + D.skill_val("skill_venom_fire", vf_t, "v1")))))
	if kind == "poison":
		var tx_t: int = _stier(hero, "skill_toxin_amp")
		if tx_t >= 0 and int(hero.get("toxin_cnt", 0)) < 4:
			n += int(roundf(D.skill_val("skill_toxin_amp", tx_t, "v1")))
			hero["toxin_cnt"] = int(hero.get("toxin_cnt", 0)) + 1
	if kind == "burn":
		var em_t: int = _stier(hero, "skill_ember_mastery")
		if em_t >= 0 and sim._cap(hero, "ember", 4): n += int(roundf(D.skill_val("skill_ember_mastery", em_t, "v1")))
	sim.boss[kind] = int(sim.boss.get(kind, 0)) + n
	return n

## 道具卡片数值胶囊：dmg / burn / poison / heal / regen / shield（含邻接磨刀石 +30％ 光环）。
static func display_badges(item: Dictionary, sim_item: Dictionary, sim: RefCounted = null) -> Array[Dictionary]:
	var iid: String = _iid(item)
	var def: Dictionary = _def(item)
	var text_all: String = str(def.get("desc", "")) + str(def.get("extra", ""))
	var live_keys: Dictionary = {"dmg": "live_dmg", "heal": "live_heal", "regen": "live_regen", "shield": "live_shield", "burn": "live_burn", "poison": "live_poison"}
	var pk_map: Dictionary = {"dmg": "dmg", "heal": "heal", "shield": "shield", "burn": "stacks", "poison": "stacks", "regen": "stacks"}
	var out: Array[Dictionary] = []
	for kind in ["dmg", "burn", "poison", "heal", "regen", "shield"]:
		if kind == "dmg" and iid in NON_DIRECT_DMG_IDS: continue
		if kind == "burn" and text_all.find("灼烧") < 0: continue
		if kind == "poison" and text_all.find("剧毒") < 0: continue
		if kind == "regen" and text_all.find("再生") < 0: continue
		var pk: String = "bonus" if kind == "burn" and bool((def.get("fx", {}) as Dictionary).get("burn_if_cleansed", false)) else str(pk_map[kind])
		var base: int = int(roundf(D.tier_val(iid, pk, _tier(item), 0.0)))
		if _shiny_passive(sim_item): base *= 2
		if base <= 0: continue
		var val: int = base + int(roundf(float(sim_item.get(str(live_keys[kind]), 0))))
		if val <= 0: continue
		if kind == "dmg" and sim != null and not sim_item.is_empty() and str(def.get("category", "")) == "WEAPON":
			for dir in ["LEFT", "RIGHT"]:
				for a in sim.get_adjacent_items(sim_item, dir):
					if _iid(a) == "item_whetstone": val = int(roundf(val * (1.0 + D.tier_val("item_whetstone", "dmg", _tier(a), 30.0) * 0.01)))
		out.append({"kind": kind, "val": val, "base": base, "buffed": val > base})
	if not sim_item.is_empty():
		var am: int = int(sim_item.get("ammo_max", 0))
		if am > 0: out.append({"kind": "ammo", "val": "弹 %d" % int(sim_item.get("ammo", 0)), "base": am, "buffed": int(sim_item.get("ammo", 0)) < am})
		var en: String = str(sim_item.get("enchant", ""))
		if D.ENCHANTS.has(en): out.append({"kind": "enchant", "val": str(D.ENCHANTS[en].get("short", "")), "base": 0, "buffed": false})
	return out

## 模板文案：把 {dmg}/{shield}/… 替换为当前品阶数值。
static func _sub_tokens(tpl: String, n: Callable, f: Callable) -> String:
	for k: String in ["dmg", "shield", "heal", "burn", "poison", "regen", "stacks", "buff", "bonus"]:
		tpl = tpl.replace("{%s}" % k, str(n.call(k)))
	return tpl.replace("{charge}", f.call("charge"))

## 品阶与战斗中实时叠加值：返回 (描述, 额外效果)。
static func _fmt(iid: String, tier: int, si: Dictionary, sim: RefCounted) -> Array:
	var t: int = clampi(tier, 0, D.Tier.DIAMOND)
	var v: Dictionary = {}
	for k: String in ["dmg", "shield", "heal", "stacks", "charge", "buff", "bonus"]: v[k] = D.tier_val(iid, k, t)
	var live: Dictionary = {"dmg": "live_dmg", "shield": "live_shield", "heal": "live_heal", "burn": "live_burn", "poison": "live_poison", "regen": "live_regen"}
	for k: String in ["dmg", "shield", "heal"]: v[k] += float(si.get(live[k], 0.0))
	for k: String in ["burn", "poison", "regen"]: v[k] = float(int(roundf(D.tier_val(iid, "stacks", t))) + int(si.get(live[k], 0)))
	if sim != null and not si.is_empty() and str(_def({"item_id": iid}).get("category", "")) == "WEAPON":
		for dir in ["LEFT", "RIGHT"]:
			for a in sim.get_adjacent_items(si, dir):
				if _iid(a) == "item_whetstone": v["dmg"] *= 1.0 + D.tier_val("item_whetstone", "dmg", _tier(a)) * 0.01
	var n: Callable = func(k: String) -> int: return int(roundf(float(v[k])))
	var f: Callable = func(k: String) -> String: return "%.1f" % float(v[k])
	var d: String = ""
	var x: String = ""
	match iid:
		"item_core_frost_aegis":
			d = "自身获得 %d 护盾，并为下方相邻技能充能 %s 秒；每次触发本场永久 +8 护盾。" % [n.call("shield"), f.call("charge")]
			x = "自身每受到首领攻击 3 次，为下方相邻技能充能 %s 秒。" % f.call("charge")
		"item_core_cleave_axe":
			d = "造成 %d 伤害。" % n.call("dmg")
			x = "每次受到上方相邻技能充能时，本场永久 +12 伤害、下次施放伤害额外 +25％，并为下方相邻技能施加 %s 秒加速。" % f.call("charge")
		"item_core_pyro_staff":
			d = "造成 %d 伤害并附加 %d 层灼烧（首领处于暴露时本次伤害 +50％）；每次触发本场永久 +1 层灼烧。" % [n.call("dmg"), n.call("burn")]
			x = ""
		"item_core_holy_prayer":
			d = "为生命比例最低的存活队友回复 %d 生命并驱散 1 层剧毒与 1 层灼烧；每次触发本场永久 +8 治疗。" % n.call("heal")
			x = "上方相邻技能每次触发时，为本技能充能 %s 秒。" % f.call("charge")
		"item_thorn_mail":
			d = "自身每次受到首领攻击，反弹 %d 伤害，并为右侧相邻技能充能 %s 秒。" % [n.call("dmg"), f.call("charge")]
			x = ""
		"item_frost_hammer":
			d = "首领吟唱大招触发时，破招 1 格并造成 %d 伤害；切换为首领常规冷却 ≥ 80％ 触发时，改为冻结随机 1 个首领常规技能槽 2.0 秒。" % n.call("dmg")
			x = ""
		"item_resolve_emblem":
			d = "自身获得 %d 护盾，下方相邻队友获得 %d 护盾；每次触发本场永久 +8 护盾。" % [n.call("shield"), int(roundf(float(v.shield) * 35.0 / 60.0))]
			x = ""
		"item_frost_banner":
			d = "冻结随机 1 个首领常规技能槽 2.0 秒，并为下方相邻技能施加 %s 秒加速。" % f.call("charge")
			x = ""
		"item_taunt_roar":
			d = "嘲讽首领 6.5 秒，并为自身提供 %d 护盾。" % n.call("shield")
			x = ""
		"item_whetstone":
			d = "左右相邻武器技能伤害 +%d％；左右相邻武器每次暴击时，该武器本场永久 +8 伤害。" % n.call("dmg")
			x = ""
		"item_armor_dagger":
			d = "造成 %d 伤害；本次暴击时本场永久 +8 伤害与 +5％ 暴击率，并为右侧相邻技能充能 %s 秒。" % [n.call("dmg"), f.call("charge")]
			x = ""
		"item_resonance_drum":
			d = "上方相邻技能触发时，为下方相邻技能充能 %s 秒；下方相邻技能触发时，自身回复 %d 生命。" % [f.call("charge"), n.call("heal")]
			x = ""
		"item_frost_bolt":
			d = "造成 %d 伤害，并冻结 1 个首领技能槽 1.5 秒（首领吟唱大招时优先命中大招槽并削减 1 格破招盾）。" % n.call("dmg")
			x = ""
		"item_flame_catalyst":
			d = "立刻额外结算一次首领当前灼烧层数等额伤害，并附加 %d 层灼烧；每次触发本场永久 +1 层灼烧。" % n.call("burn")
			x = ""
		"item_arcane_orb":
			d = "左侧相邻技能每触发 3 次，对首领造成 %d 伤害，且每次释放本场永久 +35 伤害。" % n.call("dmg")
			x = ""
		"item_execute_blades":
			d = "连发 3 次，每次造成 %d 伤害。" % n.call("dmg")
			x = ""
		"item_cleanse_chime":
			d = "驱散全队 %d 层减益（含解除 1 个冻结），并全队回复 %d 生命。" % [n.call("burn"), n.call("heal")]
			x = ""
		"item_life_spring":
			d = "全队获得 %d 层再生，并为上方相邻技能施加 %s 秒加速；每次触发本场永久 +1 层再生。" % [n.call("regen"), f.call("charge")]
			x = ""
		"item_wind_hourglass":
			d = "为上方相邻与左侧相邻技能各充能 %s 秒。" % f.call("charge")
			x = ""
		"item_revive_emblem":
			d = "每场限 1 次：复活 1 名阵亡队友至 35％ 最大生命，并给予 %d 护盾。" % n.call("shield")
			x = ""
		"item_mirror_shield":
			d = "自身获得 %d 护盾，解除本行 1 个冻结，并为右侧相邻技能施加 %s 秒加速。" % [n.call("shield"), f.call("charge")]
			x = ""
		"item_bastion_totem":
			d = "自身与下方相邻队友受到的直接伤害降低 %d％；自身每受击 2 次，为下方相邻技能充能 %s 秒。" % [n.call("dmg"), f.call("charge")]
			x = ""
		"item_vamp_cleaver":
			d = "造成 %d 伤害并回复 35％ 伤害值生命；每次触发本场永久 +12 伤害。" % n.call("dmg")
			x = "上方相邻技能每次触发时，使本技能下次施放伤害额外 +15％（可叠加）。"
		"item_interrupt_kick":
			d = "破招 1 格并造成 %d 伤害，同时为右侧相邻技能充能 %s 秒。" % [n.call("dmg"), f.call("charge")]
			x = ""
		"item_venom_flask":
			d = "为首领附加 %d 层剧毒，并为下方相邻技能充能 %s 秒。" % [n.call("poison"), f.call("charge")]
			x = ""
		"item_time_prism":
			d = "左侧相邻技能每触发 1 次，立即为右侧相邻技能充能 %s 秒并施加 1.0 秒加速。" % f.call("charge")
			x = ""
		"item_aegis_ward":
			d = "全队获得 %d 护盾并解除全队各 1 个冻结，同时为上方相邻技能充能 %s 秒。" % [n.call("shield"), f.call("charge")]
			x = ""
		"item_spirit_link":
			d = "上方相邻技能每触发 1 次，为生命比例最低的队友回复 %d 生命并附加 %d 层再生。" % [n.call("heal"), n.call("regen")]
			x = ""
		"item_glacier_mace":
			d = "造成 %d 伤害（若自身护盾 ≥ 200 则本次伤害 +40％），并冻结随机 1 个首领常规技能槽 1.2 秒。" % n.call("dmg")
			x = ""
		"item_spike_bulwark":
			d = "自身获得 %d 护盾；若左右相邻存在加速中的技能或本场受击 ≥ 4 次，额外对首领造成 %d 伤害。" % [n.call("shield"), n.call("dmg")]
			x = ""
		"item_ammo_pack":
			d = "自身获得 %d 护盾，为下方相邻技能充能 %s 秒（若为弹药技能则同时装填 1 发弹药）。" % [n.call("shield"), f.call("charge")]
			x = ""
		"item_frost_crystal":
			d = "每当首领技能被冻结，自身获得 %d 护盾并为下方相邻技能充能 %s 秒（每场限 6 次）。" % [n.call("shield"), f.call("charge")]
			x = ""
		"item_grape_cannon":
			d = "消耗 1 发弹药，造成 %d 伤害并附加 %d 层灼烧（无弹药时跳过触发）。" % [n.call("dmg"), n.call("burn")]
			x = "受到上方相邻技能充能或装填效果时，补充 1 发弹药。"
		"item_powder_horn":
			d = "造成 %d 伤害，为右侧与下方相邻弹药技能各装填 1 发弹药，并使其本场永久 +%d 伤害（每件上限 5 次）。" % [n.call("dmg"), n.call("buff")]
			x = ""
		"item_switchblade":
			d = "造成 %d 伤害。" % n.call("dmg")
			x = "左侧相邻技能触发暴击时，本技能立刻充能 %s 秒。" % f.call("charge")
		"item_chain_flail":
			d = "造成 %d 伤害。" % n.call("dmg")
			x = "若上方相邻技能 1.5 秒内触发过，本次额外施放 1 次（每场限 2 次）。"
		"item_arcane_mortar":
			d = "消耗 1 发弹药，造成 %d 伤害，首领吟唱大招时额外破招 1 格（无弹药时跳过触发）。" % n.call("dmg")
			x = "受到上方相邻技能充能或装填效果时，补充 1 发弹药。"
		"item_weld_spark":
			d = "为首领附加 %d 层灼烧。" % n.call("burn")
			x = "若上方相邻技能 1.5 秒内触发过，本次额外施放 1 次（每场限 2 次）。"
		"item_nightshade_vial":
			d = "为首领附加 %d 层剧毒，并为下方相邻技能充能 %s 秒。" % [n.call("poison"), f.call("charge")]
			x = "每当任一队友执行驱散时，立即为下方相邻技能充能 %s 秒，并使本技能本场剧毒 +1（上限 +4）。" % f.call("charge")
		"item_mana_siphon":
			d = "上方相邻产盾或治疗技能触发时，使右侧相邻技能加速 1.2 秒并本场永久 +%d 伤害（每场限 5 次）。" % n.call("dmg")
			x = ""
		"item_holy_smite":
			d = "造成 %d 伤害并附加 %d 层灼烧。" % [n.call("dmg"), n.call("burn")]
			x = "本角色每次治疗队友时，本技能本场伤害永久 +%d（每场限 6 次）。" % n.call("bonus")
		"item_radiant_lance":
			d = "造成 %d 伤害，并回复生命比例最低的队友 %d 生命。" % [n.call("dmg"), n.call("heal")]
			x = "若上方相邻技能 1.5 秒内触发过，本次额外施放 1 次（每场限 2 次）。"
		"item_remedy_incense":
			d = "全队获得 %d 层再生。" % n.call("regen")
			x = "自身受到加速或充能时，为右侧相邻技能充能 %s 秒并装填 1 发弹药（每场限 6 次）。" % f.call("charge")
		"item_purify_beacon":
			d = "驱散全队 2 层减益，对首领造成 %d 伤害，并为上方相邻技能充能 %s 秒。" % [n.call("dmg"), f.call("charge")]
			x = ""
		"item_relic_colossus_wall":
			d = "自身获得 %d 护盾，为下方全部相邻技能充能 %s 秒并施加 2.0 秒加速；每次触发本场永久 +20 护盾。" % [n.call("shield"), f.call("charge")]
			x = ""
		"item_relic_godslayer_blades":
			d = "造成 %d 伤害，暴击时为下方全部相邻技能充能 %s 秒；每次触发本场永久 +20 伤害。" % [n.call("dmg"), f.call("charge")]
			x = "上方相邻技能每次触发时，为本终极技充能 0.5 秒。"
		"item_relic_astral_cannon":
			d = "造成 %d 伤害并附加 %d 层灼烧（首领吟唱大招时直接破招 2 格）；每次触发本场永久 +25 伤害与 +2 层灼烧。" % [n.call("dmg"), n.call("burn")]
			x = ""
		"item_relic_world_tree":
			d = "全队回复 %d 生命、驱散 %d 层减益并附加 %d 层再生；每次触发本场永久 +20 治疗与 +1 层再生。" % [n.call("heal"), n.call("burn"), n.call("regen")]
			x = "上方相邻技能每次触发时，为本终极技充能 0.5 秒。"
		"item_diamond_singularity":
			d = "造成 %d 伤害，附加 %d 层灼烧与 %d 层剧毒，并为上方与下方全部相邻技能充能 %s 秒。" % [n.call("dmg"), n.call("burn"), n.call("poison"), f.call("charge")]
			x = ""
		"item_diamond_aegis_halo":
			d = "全队获得 %d 护盾并回复 %d 生命、解除各 2 个冻结，并为上方与下方全部相邻技能施加 %s 秒加速。" % [n.call("shield"), n.call("heal"), f.call("charge")]
			x = ""
		_:
			var def: Dictionary = D.ITEMS.get(iid, {})
			if def.has("fmt_d") or def.has("fmt_x"):
				d = _sub_tokens(str(def.get("fmt_d", "")), n, f)
				x = _sub_tokens(str(def.get("fmt_x", "")), n, f)
			else:
				d = str(def.get("desc", "")); x = str(def.get("extra", ""))
	var en: String = str(si.get("enchant", ""))
	if D.ENCHANTS.has(en):
		var ed: Dictionary = D.ENCHANTS[en]
		x = (x + "\n" if x != "" else "") + "【附魔·%s】%s" % [str(ed.get("name", "")), str(ed.get("desc", ""))]
	return [d, x]

## 按目标品阶（叠加战斗实时 live_*）生成主效果说明。
static func format_desc(item_id: String, tier: int, sim_item: Dictionary = {}, sim: RefCounted = null) -> String:
	return str(_fmt(item_id, tier, sim_item, sim)[0])

## 按目标品阶生成额外效果说明（充能秒数等数值随品阶变化）。
static func format_extra(item_id: String, tier: int) -> String:
	return str(_fmt(item_id, tier, {}, null)[1])

static func _act(sim: RefCounted, hero: Dictionary, item: Dictionary) -> void:
	var iid: String = _iid(item)
	if hero.is_empty() or iid in ["item_wind_hourglass", "item_time_prism", "item_whetstone", "item_bastion_totem"]: return
	var act: String = "taunt" if iid == "item_taunt_roar" else ("shield" if iid in ["item_core_frost_aegis", "item_resolve_emblem", "item_mirror_shield", "item_aegis_ward", "item_relic_colossus_wall", "item_spike_bulwark", "item_ammo_pack", "item_frost_crystal", "item_diamond_aegis_halo"] else ("heal" if iid in ["item_core_holy_prayer", "item_cleanse_chime", "item_life_spring", "item_revive_emblem", "item_resonance_drum", "item_spirit_link", "item_relic_world_tree", "item_remedy_incense", "item_radiant_lance"] else "attack"))
	var fx: Dictionary = _def(item).get("fx", {}) as Dictionary
	if not fx.is_empty():
		act = "taunt" if fx.has("taunt") else ("shield" if fx.has("shield") or fx.has("team_shield") else ("heal" if fx.has("heal_low") or fx.has("team_heal") or fx.has("team_regen") else "attack"))
	sim.emit_fx({"kind": "actor_action", "row": int(hero.get("row", 0)), "act": act, "color": D.CATEGORY_COLORS.get(str(_def(item).get("category", "")), Color.WHITE)})

static func _above(sim: RefCounted, item: Dictionary) -> Dictionary:
	var h: Dictionary = _hero(sim, int(item.get("row", 0)) - 1)
	return h if not h.get("downed", false) else {}
static func _ult_casting(sim: RefCounted) -> bool: return sim.boss.skills.any(func(s: Dictionary) -> bool: return bool(s.get("is_ultimate", false)) and (bool(s.get("casting", false)) or float(s.get("cast_rem", 0.0)) > 0.0))
static func _exposed(sim: RefCounted) -> bool: return float(sim.boss.get("exposed_t", 0.0)) > 0.0
static func _low(sim: RefCounted) -> bool: return float(sim.boss.get("hp", 0.0)) < float(sim.boss.get("max_hp", 1.0)) * 0.35
static func _lowest(sim: RefCounted) -> Dictionary:
	var t: Dictionary = {}
	for h in sim.heroes:
		if bool(h.get("downed", false)): continue
		if t.is_empty() or float(h.get("hp", 0.0)) / float(h.get("max_hp", 1.0)) < float(t.get("hp", 0.0)) / float(t.get("max_hp", 1.0)): t = h
	return t

static func _aegis_tick(sim: RefCounted, item: Dictionary) -> void:
	item["hit_counter"] = int(item.get("hit_counter", 0)) + 1
	if int(item["hit_counter"]) >= 3:
		item["hit_counter"] = 0; _affect(sim, item, "DOWN", 0.8)

static func eval_condition(sim: RefCounted, item: Dictionary) -> bool:
	match _cond(item):
		"BOSS_CASTING_ULTIMATE": return _ult_casting(sim)
		"BOSS_NORMAL_CD_GTE_80": return sim.boss.skills.any(func(s: Dictionary) -> bool: return not s.get("is_ultimate", false) and float(s.get("current_cd", 0.0)) >= float(s.get("cooldown", 0.0)) * 0.8)
		"ALLY_ABOVE_VULNERABLE_GTE_4": return int(_above(sim, item).get("vuln_stacks", 0)) >= 4
		"ALLY_ABOVE_HP_LT_40_PCT":
			var h: Dictionary = _above(sim, item)
			return not h.is_empty() and float(h.get("hp", 0.0)) < float(h.get("max_hp", 1.0)) * 0.4
		"BOSS_EXPOSED_OR_HP_LT_35": return _exposed(sim) or _low(sim)
		"BOSS_EXPOSED": return _exposed(sim)
		"BOSS_HP_LT_35": return _low(sim)
		"ANY_ALLY_DEBUFF_GTE_3_OR_FROZEN": return sim.heroes.any(func(h: Dictionary) -> bool: return not h.get("downed", false) and int(h.get("poison", 0)) + int(h.get("burn", 0)) >= 3) or sim.items.any(func(it: Dictionary) -> bool: return float(it.get("freeze_t", 0.0)) > 0.0)
		"ANY_ALLY_FROZEN": return sim.items.any(func(it: Dictionary) -> bool: return float(it.get("freeze_t", 0.0)) > 0.0)
		"ANY_ALLY_POISON_GTE_3": return sim.heroes.any(func(h: Dictionary) -> bool: return not h.get("downed", false) and int(h.get("poison", 0)) >= 3)
		"ANY_ALLY_DOWNED": return sim.heroes.any(func(h: Dictionary) -> bool: return bool(h.get("downed", false)))
	return false

static func weapon_bonus_mult(sim: RefCounted, item: Dictionary) -> float:
	if str(_def(item).get("category", "")) != "WEAPON": return 1.0
	var n: float = 0.0
	for dir in ["LEFT", "RIGHT"]:
		for a in sim.get_adjacent_items(item, dir):
			if _iid(a) == "item_whetstone": n += D.tier_val("item_whetstone", "dmg", _tier(a), 30.0) * 0.01
	return 1.0 + n

static func bastion_reduction(sim: RefCounted, hero: Dictionary) -> float:
	var best: float = 0.0
	var r: int = int(hero.get("row", 0))
	for it in sim.items:
		if _iid(it) != "item_bastion_totem": continue
		if int(it.get("row", -1)) != r and int(it.get("row", -1)) != r - 1: continue
		best = maxf(best, D.tier_val("item_bastion_totem", "dmg", _tier(it), 15.0) * 0.01)
	return best

static func _hit(sim: RefCounted, hero: Dictionary, item: Dictionary, fallback: float, mult: float = 1.0, force_crit: int = -1) -> int:
	var crit: bool = roll_crit(sim, item, hero) if force_crit < 0 else force_crit > 0
	return sim.deal_boss_damage(hero, val_dmg(item, fallback) * mult * weapon_bonus_mult(sim, item) * (crit_mult(hero) if crit else 1.0), item, _name(item), crit)

## 数据驱动效果执行器：按 fx 键组合结算，避免逐技能分支。
static func _exec_fx(sim: RefCounted, item: Dictionary, hero: Dictionary, fx: Dictionary) -> void:
	var iid: String = _iid(item)
	var tier: int = _tier(item)
	if fx.has("taunt"):
		sim._taunt_counter += 1; hero["taunt_seq"] = sim._taunt_counter
		hero["taunt_t"] = maxf(float(hero.get("taunt_t", 0.0)), float(fx.taunt))
	if bool(fx.get("dmg", false)):
		var hits: int = int(fx.get("hits", 1))
		var dm: float = 1.5 if bool(fx.get("exec_mult", false)) and (_exposed(sim) or _low(sim)) else 1.0
		var crit_dirs: Array = fx.get("crit_charge_dirs", [])
		var crit_roll: int = -1
		if not crit_dirs.is_empty(): crit_roll = 1 if roll_crit(sim, item, hero) else 0
		for i in hits: _hit(sim, hero, item, 0.0, dm, crit_roll)
		if crit_roll == 1:
			for dir in crit_dirs: _affect(sim, item, str(dir), 0.8)
	if bool(fx.get("shield", false)):
		sim.add_hero_shield(hero, val_def(item, "t_shield", 0.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0), item)
	if bool(fx.get("team_shield", false)):
		var tsh: float = val_def(item, "t_shield", 0.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
		for h in sim.heroes:
			if not h.get("downed", false): sim.add_hero_shield(h, tsh, item)
	if bool(fx.get("heal_low", false)):
		var low: Dictionary = _lowest(sim)
		if not low.is_empty(): sim.heal_hero(low, val_def(item, "t_heal", 0.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0), hero, item)
	if bool(fx.get("team_heal", false)):
		var tlh: float = val_def(item, "t_heal", 0.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
		for h in sim.heroes:
			if not h.get("downed", false): sim.heal_hero(h, tlh, hero, item)
	if bool(fx.get("burn", false)): boss_dot(sim, hero, "burn", val_stk(item, 0.0, "burn"))
	if bool(fx.get("poison", false)): boss_dot(sim, hero, "poison", val_stk(item, 0.0, "poison"))
	if fx.has("detonate_poison") and int(sim.boss.get("poison", 0)) > 0:
		sim.deal_boss_damage(hero, floorf(float(sim.boss.poison) * float(fx.detonate_poison)), item, _name(item))
	if bool(fx.get("team_regen", false)):
		for h in sim.heroes:
			if not h.get("downed", false): h["regen"] = int(h.get("regen", 0)) + val_stk(item, 0.0, "regen")
	if bool(fx.get("low_regen", false)): _dot(_lowest(sim), "regen", val_stk(item, 0.0, "regen"))
	if fx.has("team_cleanse"):
		var cn: int = int(fx.team_cleanse)
		if cn < 0: cn = val_stk(item, 2.0)
		var cleared: bool = false
		for h in sim.heroes:
			if h.get("downed", false): continue
			if int(h.get("burn", 0)) > 0 or int(h.get("poison", 0)) > 0: cleared = true
			for it in sim.items:
				if int(it.get("row", -1)) == int(h.get("row", 0)) and float(it.get("freeze_t", 0.0)) > 0.0: cleared = true
			sim.dispel_hero(h, cn, hero)
		if cleared and bool(fx.get("dmg_if_cleansed", false)):
			_hit(sim, hero, item, 0.0)
			if bool(fx.get("burn_if_cleansed", false)): boss_dot(sim, hero, "burn", int(roundf(D.tier_val(iid, "bonus", tier, 3.0))))
	if fx.has("low_cleanse"): sim.dispel_hero(_lowest(sim), int(fx.low_cleanse), hero)
	if fx.has("break"): sim.apply_boss_interrupt(int(fx.get("break", 0)), str(hero.get("name", "")), hero)
	if fx.has("break_ult") and _ult_casting(sim):
		sim.apply_boss_interrupt(int(fx.break_ult), str(hero.get("name", "")), hero)
		if float(fx.get("expose_ult", 0.0)) > 0.0: sim.boss["exposed_t"] = maxf(float(sim.boss.get("exposed_t", 0.0)), float(fx.get("expose_ult", 0.0)))
	if fx.has("freeze_norm"): _freeze_slot(sim, hero, false, true, float(fx.freeze_norm))
	if fx.has("slow_norm"):
		var ss: Dictionary = sim.pick_boss_slot(false, true)
		if not ss.is_empty(): ss["slow_t"] = maxf(float(ss.get("slow_t", 0.0)), float(fx.slow_norm))
	if fx.has("team_dmg_pct"):
		sim.add_team_buff("dmg_pct", D.tier_val(iid, "buff", tier, 4.0) * 0.01, iid + "_dmg_" + str(item.get("uid", 0)), int(fx.team_dmg_pct))
	if fx.has("team_crit"):
		sim.add_team_buff("crit", D.tier_val(iid, "bonus" if fx.has("team_dmg_pct") else "buff", tier, 4.0) * 0.01, iid + "_crit_" + str(item.get("uid", 0)), int(fx.team_crit))
	if fx.has("team_red"):
		sim.add_team_buff("dmg_red", D.tier_val(iid, "buff", tier, 4.0) * 0.01, iid + "_red_" + str(item.get("uid", 0)), int(fx.team_red))
	if bool(fx.get("team_charge", false)): sim._charge_team_cd(val_chg(item, 0.7), 0)
	if fx.has("team_haste"):
		var ths: float = float(fx.team_haste)
		sim.haste_team_all(ths if ths >= 0.0 else val_chg(item, 1.6))
	for dir in (fx.get("charge_dirs", []) as Array): _affect(sim, item, str(dir), 0.5)
	for dir in (fx.get("haste_dirs", []) as Array):
		var hsec: float = float(fx.get("haste_sec", 0.0))
		_affect(sim, item, str(dir), 0.0, hsec if hsec > 0.0 else val_chg(item, 1.2))
	for dir in (fx.get("reload_dirs", []) as Array):
		for a in sim.get_adjacent_items(item, str(dir)): sim.reload_item(a, int(fx.get("reload_amt", 1)), item)
	if fx.has("grow"):
		for k in (fx.grow as Dictionary): _add(item, "live_" + str(k), float(fx.grow[k]))
static func _add(obj: Dictionary, key: String, v: float) -> void:
	obj[key] = float(obj.get(key, 0.0)) + v
static func _affect(sim: RefCounted, item: Dictionary, dir: String, charge: float, haste: float = 0.0) -> void:
	for a in sim.get_adjacent_items(item, dir):
		if charge > 0.0: sim.charge_item(a, val_chg(item, charge), item)
		if haste > 0.0: sim.haste_item(a, haste, item)
static func _freeze_slot(sim: RefCounted, hero: Dictionary, prefer_ult: bool, normal_only: bool, sec: float) -> void:
	var s: Dictionary = sim.pick_boss_slot(prefer_ult, normal_only)
	if not s.is_empty(): sim.apply_boss_freeze(s, sec, hero)
static func _dot(h: Dictionary, key: String, n: int) -> void:
	if not h.is_empty() and not h.get("downed", false): h[key] = int(h.get(key, 0)) + n
static func _hit_all(sim: RefCounted, dmg: float, actor: String, skill: String, burn: int = 0, poison: int = 0) -> void:
	for h in sim.heroes:
		if h.get("downed", false): continue
		sim.deal_hero_damage(h, dmg, actor, skill)
		if h.get("downed", false): continue
		if burn > 0: h["burn"] = int(h.get("burn", 0)) + burn
		if poison > 0: h["poison"] = int(h.get("poison", 0)) + poison

static func execute_item(sim: RefCounted, item: Dictionary, hero: Dictionary, allow_multicast: bool = true) -> void:
	_act(sim, hero, item)
	var iid: String = _iid(item)
	match iid:
		"item_core_frost_aegis":
			var sh: float = val_def(item, "t_shield", 85.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			sim.add_hero_shield(hero, sh, item); _add(item, "live_shield", 8.0); _affect(sim, item, "DOWN", 0.8)
		"item_core_cleave_axe":
			var bonus: int = int(item.get("charge_bonus", 0)); item["charge_bonus"] = 0
			_hit(sim, hero, item, 75.0, 1.0 + 0.25 * bonus)
		"item_core_pyro_staff":
			_hit(sim, hero, item, 115.0, 1.5 if _exposed(sim) else 1.0); boss_dot(sim, hero, "burn", val_stk(item, 5.0, "burn")); _add(item, "live_burn", 1)
		"item_core_holy_prayer":
			var low: Dictionary = _lowest(sim)
			if not low.is_empty(): sim.heal_hero(low, val_def(item, "t_heal", 110.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0), hero, item)
			_add(item, "live_heal", 8.0)
		"item_frost_hammer":
			if _cond(item) == "BOSS_NORMAL_CD_GTE_80": _freeze_slot(sim, hero, false, true, 2.0)
			else: sim.apply_boss_interrupt(1, str(hero.get("name", "")), hero); _hit(sim, hero, item, 60.0)
		"item_resolve_emblem":
			var rs: float = val_def(item, "t_shield", 60.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			sim.add_hero_shield(hero, rs, item)
			var below: Dictionary = _hero(sim, int(item.get("row", 0)) + 1)
			if not below.is_empty() and not below.get("downed", false): sim.add_hero_shield(below, rs * 35.0 / 60.0, item)
			_add(item, "live_shield", 8.0)
		"item_frost_banner":
			_freeze_slot(sim, hero, false, true, 2.0); _affect(sim, item, "DOWN", 0.0, val_chg(item, 2.0))
		"item_taunt_roar":
			sim._taunt_counter += 1; hero["taunt_seq"] = sim._taunt_counter; hero["taunt_t"] = 6.5; sim.add_hero_shield(hero, val_def(item, "t_shield", 100.0), item)
		"item_armor_dagger":
			var crit: bool = roll_crit(sim, item, hero); _hit(sim, hero, item, 38.0)
			if crit: _add(item, "live_dmg", 8.0); _add(item, "live_crit", 0.05); _affect(sim, item, "RIGHT", 0.5)
		"item_frost_bolt":
			_hit(sim, hero, item, 45.0); _freeze_slot(sim, hero, true, false, 1.5)
		"item_flame_catalyst":
			var burn: int = int(sim.boss.get("burn", 0))
			if burn > 0: sim.deal_boss_damage(hero, float(burn), item, _name(item))
			boss_dot(sim, hero, "burn", val_stk(item, 4.0, "burn")); _add(item, "live_burn", 1)
		"item_execute_blades":
			for i in 3: _hit(sim, hero, item, 70.0)
		"item_cleanse_chime":
			var cc_heal: float = val_def(item, "t_heal", 40.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			for h in sim.heroes:
				if not h.get("downed", false): sim.dispel_hero(h, val_stk(item, 3.0), hero); sim.heal_hero(h, cc_heal, hero, item)
		"item_life_spring":
			for h in sim.heroes:
				if not h.get("downed", false): h["regen"] = int(h.get("regen", 0)) + val_stk(item, 4.0, "regen")
			_add(item, "live_regen", 1); _affect(sim, item, "UP", 0.0, val_chg(item, 2.5))
		"item_wind_hourglass":
			_affect(sim, item, "UP", 1.2); _affect(sim, item, "LEFT", 1.2)
		"item_revive_emblem":
			if item.get("used_once", false): return
			for h in sim.heroes:
				if h.get("downed", false):
					item["used_once"] = true; h["downed"] = false; h["hp"] = float(h.get("max_hp", 0.0)) * 0.35; sim.add_hero_shield(h, val_def(item, "t_shield", 120.0), item); return
		"item_mirror_shield":
			sim.add_hero_shield(hero, val_def(item, "t_shield", 55.0), item); sim.dispel_hero(hero, 0); _affect(sim, item, "RIGHT", 0.0, val_chg(item, 1.5))
		"item_vamp_cleaver":
			var vb: int = int(item.get("vamp_bonus", 0)); item["vamp_bonus"] = 0
			sim.heal_hero(hero, float(_hit(sim, hero, item, 85.0, 1.0 + 0.15 * vb)) * 0.35, hero, item); _add(item, "live_dmg", 12.0)
		"item_interrupt_kick":
			sim.apply_boss_interrupt(1, str(hero.get("name", "")), hero); _hit(sim, hero, item, 75.0); _affect(sim, item, "RIGHT", 0.8)
		"item_venom_flask":
			boss_dot(sim, hero, "poison", val_stk(item, 5.0, "poison")); _affect(sim, item, "DOWN", 0.6)
		"item_aegis_ward":
			var aw_sh: float = val_def(item, "t_shield", 55.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			for h in sim.heroes:
				if not h.get("downed", false): sim.add_hero_shield(h, aw_sh, item); sim.dispel_hero(h, 0)
			_affect(sim, item, "UP", 0.6)
		"item_relic_colossus_wall":
			sim.add_hero_shield(hero, val_def(item, "t_shield", 220.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0), item); _add(item, "live_shield", 20.0); _affect(sim, item, "DOWN", 1.2, 2.0)
		"item_relic_godslayer_blades":
			var gb_crit: bool = roll_crit(sim, item, hero); _hit(sim, hero, item, 180.0); _add(item, "live_dmg", 20.0)
			if gb_crit: _affect(sim, item, "DOWN", 1.0)
		"item_relic_astral_cannon":
			_hit(sim, hero, item, 320.0); boss_dot(sim, hero, "burn", val_stk(item, 10.0, "burn")); _add(item, "live_dmg", 25.0); _add(item, "live_burn", 2)
			if _ult_casting(sim): sim.apply_boss_interrupt(2, str(hero.get("name", "")), hero)
		"item_relic_world_tree":
			var wt_heal: float = val_def(item, "t_heal", 180.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			for h in sim.heroes:
				if not h.get("downed", false): sim.heal_hero(h, wt_heal, hero, item); sim.dispel_hero(h, val_stk(item, 4.0), hero); h["regen"] = int(h.get("regen", 0)) + val_stk(item, 6.0, "regen")
			_add(item, "live_heal", 20.0); _add(item, "live_regen", 1)
		"item_diamond_singularity":
			_hit(sim, hero, item, 420.0)
			boss_dot(sim, hero, "burn", val_stk(item, 12.0, "burn")); boss_dot(sim, hero, "poison", val_stk(item, 12.0, "poison"))
			_affect(sim, item, "UP", 1.2); _affect(sim, item, "DOWN", 1.2)
		"item_diamond_aegis_halo":
			var dh_sh: float = val_def(item, "t_shield", 240.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			for dh_h in sim.heroes:
				if dh_h.get("downed", false): continue
				sim.add_hero_shield(dh_h, dh_sh, item)
				sim.heal_hero(dh_h, val_def(item, "t_heal", 140.0), hero, item)
				sim.dispel_hero(dh_h, 0); sim.dispel_hero(dh_h, 0)
			_affect(sim, item, "UP", 0.0, val_chg(item, 2.5)); _affect(sim, item, "DOWN", 0.0, val_chg(item, 2.5))
		"item_glacier_mace":
			_hit(sim, hero, item, 50.0, 1.4 if float(hero.get("shield", 0.0)) >= 200.0 else 1.0)
			_freeze_slot(sim, hero, false, true, 1.2)
		"item_spike_bulwark":
			var sb_sh: float = val_def(item, "t_shield", 80.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			sim.add_hero_shield(hero, sb_sh, item)
			var sb_fast: bool = false
			for sb_dir in ["LEFT", "RIGHT"]:
				for sb_a in sim.get_adjacent_items(item, sb_dir):
					if float(sb_a.get("haste_t", 0.0)) > 0.0: sb_fast = true
			if sb_fast or int(item.get("hit_counter", 0)) >= 4: _hit(sim, hero, item, 60.0)
		"item_ammo_pack":
			var ap_sh: float = val_def(item, "t_shield", 45.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			sim.add_hero_shield(hero, ap_sh, item)
			_affect(sim, item, "DOWN", 0.6)
		"item_grape_cannon":
			_hit(sim, hero, item, 135.0); boss_dot(sim, hero, "burn", val_stk(item, 3.0, "burn"))
		"item_powder_horn":
			_hit(sim, hero, item, 12.0)
			for ph_dir in ["RIGHT", "DOWN"]:
				for ph_a in sim.get_adjacent_items(item, ph_dir):
					if int(ph_a.get("ammo_max", 0)) <= 0: continue
					sim.reload_item(ph_a, 1, item)
					if int(ph_a.get("buff_cnt", 0)) < 5:
						ph_a["buff_cnt"] = int(ph_a.get("buff_cnt", 0)) + 1
						ph_a["live_dmg"] = float(ph_a.get("live_dmg", 0.0)) + D.tier_val("item_powder_horn", "buff", _tier(item), 8.0)
		"item_switchblade":
			_hit(sim, hero, item, 36.0)
		"item_chain_flail":
			_hit(sim, hero, item, 105.0)
		"item_arcane_mortar":
			_hit(sim, hero, item, 150.0)
			if _ult_casting(sim): sim.apply_boss_interrupt(1, str(hero.get("name", "")), hero)
		"item_weld_spark":
			boss_dot(sim, hero, "burn", val_stk(item, 4.0, "burn"))
		"item_nightshade_vial":
			boss_dot(sim, hero, "poison", val_stk(item, 6.0, "poison")); _affect(sim, item, "DOWN", 0.8)
		"item_holy_smite":
			_hit(sim, hero, item, 55.0); boss_dot(sim, hero, "burn", val_stk(item, 3.0, "burn"))
		"item_radiant_lance":
			_hit(sim, hero, item, 95.0)
			var rl_low: Dictionary = _lowest(sim)
			if not rl_low.is_empty():
				sim.heal_hero(rl_low, val_def(item, "t_heal", 40.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0), hero, item)
		"item_remedy_incense":
			for ri_h in sim.heroes:
				if not ri_h.get("downed", false): ri_h["regen"] = int(ri_h.get("regen", 0)) + val_stk(item, 2.0, "regen")
		"item_purify_beacon":
			for pb_h in sim.heroes:
				if not pb_h.get("downed", false): sim.dispel_hero(pb_h, 2, hero)
			_hit(sim, hero, item, 80.0)
			_affect(sim, item, "UP", 0.8)
		_:
			var fx: Dictionary = _def(item).get("fx", {}) as Dictionary
			if not fx.is_empty(): _exec_fx(sim, item, hero, fx)
	if allow_multicast and (iid in ["item_chain_flail", "item_weld_spark", "item_radiant_lance"] or bool((_def(item).get("fx", {}) as Dictionary).get("multicast_above", false))):
		if int(item.get("multicast_uses", 0)) < 2 and _above_triggered(sim, item):
			item["multicast_uses"] = int(item.get("multicast_uses", 0)) + 1
			execute_item(sim, item, hero, false)

static func _above_triggered(sim: RefCounted, item: Dictionary) -> bool:
	for a in sim.get_adjacent_items(item, "UP"):
		if sim.time - float(a.get("last_trig_t", -99.0)) <= 1.5 + 1e-9: return true
	return false
static func _is_shield_or_heal(def: Dictionary) -> bool:
	if str(def.get("category", "")) == "ARMOR": return true
	var d: String = str(def.get("desc", ""))
	return d.find("护盾") >= 0 or d.find("治疗") >= 0 or d.find("回复") >= 0 or d.find("再生") >= 0
static func _is_heal_item(item: Dictionary) -> bool:
	var def: Dictionary = _def(item)
	if def.has("t_heal"): return true
	var d: String = str(def.get("desc", ""))
	return d.find("治疗") >= 0 or d.find("回复") >= 0

static func on_item_triggered(sim: RefCounted, src: Dictionary) -> void:
	var src_def: Dictionary = _def(src)
	var src_h: Dictionary = _hero(sim, int(src.get("row", 0)))
	if not src_h.is_empty() and not bool(src_h.get("downed", false)):
		var dg_t: int = _stier(src_h, "skill_defense_grid")
		if dg_t >= 0 and not bool(src_h.get("def_grid_used", false)):
			src_h["def_grid_used"] = true
			sim.add_hero_shield(src_h, float(src_h.get("max_hp", 1.0)) * D.skill_val("skill_defense_grid", dg_t, "v1"))
		var hn_t: int = _stier(src_h, "skill_steel_honing")
		if hn_t >= 0 and str(src_def.get("category", "")) == "WEAPON" and int(src_h.get("honing_cnt", 0)) < 3:
			src_h["honing_cnt"] = int(src_h.get("honing_cnt", 0)) + 1
			var hn_v: float = D.skill_val("skill_steel_honing", hn_t, "v1")
			for dir in ["LEFT", "RIGHT", "UP", "DOWN"]:
				for a in sim.get_adjacent_items(src, dir): a["live_crit"] = float(a.get("live_crit", 0.0)) + hn_v
		var cat: String = str(src_def.get("category", ""))
		var os_t: int = _stier(src_h, "skill_opening_salvo")
		if os_t >= 0 and (cat == "WEAPON" or cat == "SPELL") and sim._cap(src_h, "salvo", 1):
			sim.deal_boss_damage(src_h, D.skill_val("skill_opening_salvo", os_t, "v1"), {}, "先发制人")
		var ps_t: int = _stier(src_h, "skill_melee_parry_stance")
		if ps_t >= 0 and cat == "WEAPON" and sim._tick(src_h, "parry", 3):
			sim.add_hero_shield(src_h, D.skill_val("skill_melee_parry_stance", ps_t, "v1"))
		var mb_t: int = _stier(src_h, "skill_caster_mana_barrier")
		if mb_t >= 0 and sim._tick(src_h, "mbar", 3):
			sim.add_hero_shield(src_h, D.skill_val("skill_caster_mana_barrier", mb_t, "v1"))
		var sc_t: int = _stier(src_h, "skill_caster_star_convergence")
		if sc_t >= 0 and sim._tick(src_h, "sconv", 4):
			sim._charge_team_cd(D.skill_val("skill_caster_star_convergence", sc_t, "v1"), 2)
			boss_dot(sim, src_h, "burn", int(roundf(D.skill_val("skill_caster_star_convergence", sc_t, "v2"))))
	if str(src_def.get("category", "")) == "WEAPON":
		for dir in ["LEFT", "RIGHT"]:
			for a in sim.get_adjacent_items(src, dir):
				if _iid(a) != "item_blood_oath" or int(a.get("proc_cnt", 0)) >= 8: continue
				a["proc_cnt"] = int(a.get("proc_cnt", 0)) + 1
				var bo_h: Dictionary = _hero(sim, int(a.get("row", 0)))
				sim.heal_hero(bo_h, val_def(a, "t_heal", 18.0), bo_h, a)
				src["live_dmg"] = float(src.get("live_dmg", 0.0)) + D.tier_val("item_blood_oath", "buff", _tier(a), 4.0) * _shiny_mul(a)
	for a in sim.get_adjacent_items(src, "DOWN"):
		if _iid(a) == "item_mana_siphon" and _is_shield_or_heal(src_def) and int(a.get("proc_cnt", 0)) < 5:
			a["proc_cnt"] = int(a.get("proc_cnt", 0)) + 1
			var ms_inc: float = D.tier_val("item_mana_siphon", "dmg", _tier(a), 10.0) * _shiny_mul(a)
			for r in sim.get_adjacent_items(a, "RIGHT"):
				sim.haste_item(r, 1.2, a)
				r["live_dmg"] = float(r.get("live_dmg", 0.0)) + ms_inc
		match _iid(a):
			"item_core_holy_prayer": sim.charge_item(a, val_chg(a, 0.6), src)
			"item_resonance_drum": _affect(sim, a, "DOWN", 0.5)
			"item_vamp_cleaver": a["vamp_bonus"] = int(a.get("vamp_bonus", 0)) + 1
			"item_spirit_link":
				var low: Dictionary = _lowest(sim); var lh: Dictionary = _hero(sim, int(a.get("row", 0)))
				if not low.is_empty(): sim.heal_hero(low, val_def(a, "t_heal", 30.0), lh, a); low["regen"] = int(low.get("regen", 0)) + val_stk(a, 1.0, "regen"); _act(sim, lh, a)
			"item_relic_godslayer_blades", "item_relic_world_tree": sim.charge_item(a, 0.5, src)
			"item_rune_conduit":
				if int(a.get("proc_cnt", 0)) < 10:
					a["proc_cnt"] = int(a.get("proc_cnt", 0)) + 1
					_affect(sim, a, "DOWN", 0.45)
			"item_seraph_feather":
				if int(a.get("proc_cnt", 0)) < 10:
					a["proc_cnt"] = int(a.get("proc_cnt", 0)) + 1
					var sf_h: Dictionary = _hero(sim, int(a.get("row", 0)))
					for h in sim.heroes:
						if not h.get("downed", false): sim.heal_hero(h, val_def(a, "t_heal", 16.0), sf_h, a)
					_affect(sim, a, "LEFT", 0.4)
	for a in sim.get_adjacent_items(src, "UP"):
		if _iid(a) == "item_resonance_drum":
			var rh: Dictionary = _hero(sim, int(a.get("row", 0))); sim.heal_hero(rh, val_def(a, "t_heal", 25.0), rh, a); _act(sim, rh, a)
	for a in sim.get_adjacent_items(src, "RIGHT"):
		if _iid(a) == "item_time_prism": _affect(sim, a, "RIGHT", 0.4, 1.0)
		elif _iid(a) == "item_arcane_orb":
			a["arcane_stacks"] = int(a.get("arcane_stacks", 0)) + 1
			if int(a["arcane_stacks"]) >= 3:
				a["arcane_stacks"] = 0
				var oh: Dictionary = _hero(sim, int(a.get("row", 0))); _hit(sim, oh, a, 140.0); _add(a, "live_dmg", 35.0); _act(sim, oh, a)

static func on_hero_attacked(sim: RefCounted, hero: Dictionary) -> void:
	for it in sim.items:
		if int(it.get("row", -1)) != int(hero.get("row", 0)): continue
		match _iid(it):
			"item_thorn_mail": _act(sim, hero, it); _hit(sim, hero, it, 25.0); _affect(sim, it, "RIGHT", 0.5)
			"item_retribution_plate": _act(sim, hero, it); sim.add_hero_shield(hero, val_def(it, "t_shield", 24.0), it); _hit(sim, hero, it, 28.0)
			"item_core_frost_aegis": _aegis_tick(sim, it)
			"item_bastion_totem":
				it["hit_counter"] = int(it.get("hit_counter", 0)) + 1
				if int(it["hit_counter"]) >= 2: it["hit_counter"] = 0; _affect(sim, it, "DOWN", 0.6)
			"item_spike_bulwark": it["hit_counter"] = int(it.get("hit_counter", 0)) + 1
## 圣盾导流：同排自身通过护盾技能每获得 2 次护盾，全队获得护盾并为下方相邻技能充能（每场限 8 次）。
static func on_hero_shielded(sim: RefCounted, hero: Dictionary, _src_item: Dictionary = {}) -> void:
	for it in sim.items:
		if _iid(it) != "item_aegis_conduit" or int(it.get("row", -1)) != int(hero.get("row", 0)) or int(it.get("proc_cnt", 0)) >= 8: continue
		it["hit_counter"] = int(it.get("hit_counter", 0)) + 1
		if int(it["hit_counter"]) < 2: continue
		it["hit_counter"] = 0; it["proc_cnt"] = int(it.get("proc_cnt", 0)) + 1
		_affect(sim, it, "DOWN", 0.6)
		for h in sim.heroes:
			if not h.get("downed", false): sim.add_hero_shield(h, val_def(it, "t_shield", 22.0), it)

## 硬壳护佑：首次生命不高于 50％ 获得最大生命护盾（每场 1 次；由 rm_sim 在受伤后调用）。
static func check_hard_shell(sim: RefCounted, hero: Dictionary) -> void:
	var hs_t: int = _stier(hero, "skill_hard_shell")
	if hs_t < 0 or bool(hero.get("downed", false)) or bool(hero.get("hard_shell_used", false)): return
	if float(hero.get("hp", 0.0)) > float(hero.get("max_hp", 1.0)) * 0.5 + 1e-9: return
	hero["hard_shell_used"] = true
	sim.add_hero_shield(hero, float(hero.get("max_hp", 1.0)) * D.skill_val("skill_hard_shell", hs_t, "v1"))
## 圣光惩戒：本角色每次治疗队友（heal_hero 实际生效且来源与目标不同）本场伤害成长。
static func on_hero_healed(sim: RefCounted, source_hero: Dictionary) -> void:
	for it in sim.items:
		if _iid(it) != "item_holy_smite" or int(it.get("row", -1)) != int(source_hero.get("row", -2)): continue
		if int(it.get("proc_cnt", 0)) >= 6: continue
		it["proc_cnt"] = int(it.get("proc_cnt", 0)) + 1
		it["live_dmg"] = float(it.get("live_dmg", 0.0)) + D.tier_val("item_holy_smite", "bonus", _tier(it), 8.0)
## 宁神熏香：自身受到加速或充能 → 为右侧相邻充能并装填 1 发弹药（每场限 6 次）。
static func on_item_charged(sim: RefCounted, target: Dictionary) -> void:
	if _iid(target) != "item_remedy_incense": return
	var owner_h: Dictionary = _hero(sim, int(target.get("row", 0)))
	if owner_h.is_empty() or bool(owner_h.get("downed", false)) or int(target.get("proc_cnt", 0)) >= 6: return
	target["proc_cnt"] = int(target.get("proc_cnt", 0)) + 1
	for a in sim.get_adjacent_items(target, "RIGHT"):
		sim.charge_item(a, val_chg(target, 0.7), target)
		sim.reload_item(a, 1, target)
## 首领常规槽被冻结生效：雪暴追击（每人上限 3 次）+ 霜晶折射（每件上限 6 次）。
static func on_boss_frozen(sim: RefCounted, _slot: Dictionary = {}) -> void:
	for h in sim.heroes:
		if bool(h.get("downed", false)): continue
		var ct_t: int = _stier(h, "skill_chill_tempo")
		if ct_t >= 0 and sim._cap(h, "chill", 5): sim._charge_hero_cd(h, D.skill_val("skill_chill_tempo", ct_t, "v1"), 1)
		var fw_t: int = _stier(h, "skill_caster_frost_ward")
		if fw_t >= 0 and sim._cap(h, "fward", 5):
			for a in sim.heroes:
				if not bool(a.get("downed", false)): sim.add_hero_shield(a, D.skill_val("skill_caster_frost_ward", fw_t, "v1"))
		var st_t: int = _stier(h, "skill_snowstorm")
		if st_t < 0 or int(h.get("snow_cnt", 0)) >= 3: continue
		var wpool: Array[Dictionary] = []
		for it in sim.items:
			if int(it.get("row", -1)) == int(h.get("row", 0)) and str(_def(it).get("category", "")) == "WEAPON": wpool.append(it)
		if wpool.is_empty(): continue
		h["snow_cnt"] = int(h.get("snow_cnt", 0)) + 1
		var w: Dictionary = wpool[sim.rng.randi_range(0, wpool.size() - 1)]
		w["live_dmg"] = float(w.get("live_dmg", 0.0)) + D.skill_val("skill_snowstorm", st_t, "v1")
	for it in sim.items:
		if _iid(it) != "item_frost_crystal": continue
		var fc_h: Dictionary = _hero(sim, int(it.get("row", 0)))
		if fc_h.is_empty() or bool(fc_h.get("downed", false)) or int(it.get("proc_cnt", 0)) >= 6: continue
		it["proc_cnt"] = int(it.get("proc_cnt", 0)) + 1
		sim.add_hero_shield(fc_h, val_def(it, "t_shield", 40.0), it)
		for a in sim.get_adjacent_items(it, "DOWN"): sim.charge_item(a, val_chg(it, 0.5), it)
## 逆境磨炼：本角色技能被冻结或减速时随机 1 件技能成长（每人上限 3 次）。
static func on_item_disciplined(sim: RefCounted, hero: Dictionary) -> void:
	if hero.is_empty() or bool(hero.get("downed", false)): return
	var dc_t: int = _stier(hero, "skill_disciplined")
	if dc_t < 0 or int(hero.get("disc_cnt", 0)) >= 3: return
	var pool: Array[Dictionary] = []
	for it in sim.items:
		var iid: String = _iid(it)
		if int(it.get("row", -1)) == int(hero.get("row", 0)) and (item_has_native_dmg(iid) or item_has_native_shield(iid) or item_has_native_heal(iid)): pool.append(it)
	if pool.is_empty(): return
	hero["disc_cnt"] = int(hero.get("disc_cnt", 0)) + 1
	var pick: Dictionary = pool[sim.rng.randi_range(0, pool.size() - 1)]
	var inc: float = D.skill_val("skill_disciplined", dc_t, "v1")
	var piid: String = _iid(pick)
	if item_has_native_dmg(piid): pick["live_dmg"] = float(pick.get("live_dmg", 0.0)) + inc
	if item_has_native_shield(piid): pick["live_shield"] = float(pick.get("live_shield", 0.0)) + inc
	if item_has_native_heal(piid): pick["live_heal"] = float(pick.get("live_heal", 0.0)) + inc

## 8 种团本附魔在技能触发时的结算；闪耀与璀璨由 rm_sim._trigger / 免疫检查处理。
static func apply_enchant_on_trigger(sim: RefCounted, item: Dictionary, hero: Dictionary) -> void:
	var e: String = str(item.get("enchant", ""))
	if not D.ENCHANTS.has(e) or e == "shiny" or e == "radiant": return
	var vals: Array = D.ENCHANTS[e].get("t_val", []) as Array
	if vals.is_empty(): return
	var val: float = float(vals[clampi(_tier(item), 0, vals.size() - 1)])
	match e:
		"fiery": boss_dot(sim, hero, "burn", int(roundf(val)))
		"toxic": boss_dot(sim, hero, "poison", int(roundf(val)))
		"shielded": sim.add_hero_shield(hero, val, item)
		"restorative":
			var low: Dictionary = _lowest(sim)
			if low.is_empty(): return
			var bh: float = D.tier_val(_iid(item), "heal", _tier(item), 0.0) + float(item.get("live_heal", 0.0))
			if _is_heal_item(item) and bh > 0.0: sim.heal_hero(low, bh * 0.5, hero, item)
			else: sim.heal_hero(low, val, hero, item)
		"turbo":
			for dir in ["LEFT", "RIGHT", "UP", "DOWN"]:
				for a in sim.get_adjacent_items(item, dir): sim.haste_item(a, val, item)
		"icy":
			_freeze_slot(sim, hero, false, true, val)

## 首领技能成长：实时伤害 = 基础 + 本次战斗累计 live_dmg；层数同理。
static func boss_skill_dmg(sk: Dictionary, base: float) -> float:
	return (base + float(sk.get("live_dmg", 0.0))) if base > 0.0 else 0.0
static func boss_skill_stacks(sk: Dictionary, base: int) -> int:
	return (base + int(sk.get("live_stacks", 0))) if base > 0 else 0

## 首领技能基础数值表：直接由 rm_data.gd 的 BOSSES 单源生成（9 场战斗全部技能）。
static func _skill_base(sk: Dictionary) -> Dictionary:
	var id: String = str(sk.get("id", ""))
	for bd in D.BOSSES:
		for sd in bd.skills:
			if str(sd.get("id", "")) == id:
				return {"dmg": float(sd.get("damage", 0.0)), "burn": int(sd.get("burn", 0)), "poison": int(sd.get("poison", 0)), "execute": float(sd.get("execute_damage", 0.0))}
	return {}
static func boss_skill_base_dmg(sk: Dictionary) -> float: return float(_skill_base(sk).get("dmg", 0.0))
static func boss_skill_base_stacks(sk: Dictionary) -> Dictionary:
	var b: Dictionary = _skill_base(sk)
	return {"burn": int(b.get("burn", 0)), "poison": int(b.get("poison", 0))}

## 技能成功触发后的本次战斗成长：大招按基础伤害 15％（下限 18），常规 12％（下限 8）；附带灼烧/剧毒则层数 +1。
static func _boss_skill_grow(sk: Dictionary) -> void:
	var base: float = maxf(boss_skill_base_dmg(sk), float(_skill_base(sk).get("execute", 0.0)))
	var ult: bool = bool(sk.get("is_ultimate", false))
	sk["casts"] = int(sk.get("casts", 0)) + 1
	if base > 0.0: sk["live_dmg"] = float(sk.get("live_dmg", 0.0)) + (maxf(18.0, roundf(base * 0.15)) if ult else maxf(8.0, roundf(base * 0.12)))
	var st: Dictionary = boss_skill_base_stacks(sk)
	if int(st.burn) > 0 or int(st.poison) > 0: sk["live_stacks"] = int(sk.get("live_stacks", 0)) + 1

## 目标筛选：FRONT = 前两行；ROW_0_AND_1 等按 _ 切分；COLUMN_2_AND_5 等冻结列。
static func _targets(sim: RefCounted, target: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if target == "ALL_ALLIES":
		for h in sim.heroes:
			if not h.get("downed", false): out.append(h)
	elif target == "FRONT": out.append(_hero(sim, 0)); out.append(_hero(sim, 1))
	elif target.begins_with("ROW_0_AND_1"): out.append(_hero(sim, 0)); out.append(_hero(sim, 1))
	elif target.begins_with("ROW_"):
		for p in target.substr(4).split("_AND_"): out.append(_hero(sim, int(p)))
	elif target == "HATE_TARGET" or target == "": out.append(sim.get_hate_target())
	return out
static func _cols_of(target: String) -> Array[int]:
	var out: Array[int] = []
	if target.begins_with("COLUMN_"):
		for p in target.substr(7).split("_AND_"): out.append(int(p))
	return out

## 数据驱动：直接读取 rm_data.gd 技能字典的 damage / burn / poison / vuln / freeze / execute_* / clear_shield / target。
static func execute_boss_skill(sim: RefCounted, slot: Dictionary) -> void:
	var actor: String = str(sim.boss.get("name", ""))
	var skill: String = str(slot.get("name", slot.get("id", "")))
	sim.emit_fx({"kind": "boss_action", "skill": skill})
	var target: String = str(slot.get("target", "HATE_TARGET"))
	var dmg: float = boss_skill_dmg(slot, float(slot.get("damage", 0.0)))
	var burn: int = boss_skill_stacks(slot, int(slot.get("burn", 0)))
	var poison: int = boss_skill_stacks(slot, int(slot.get("poison", 0)))
	var vuln: int = int(slot.get("vuln", 0))
	if target == "SELF":
		var up_charge: float = float(slot.get("charge_up", 0.0)); var up_haste: float = float(slot.get("haste_up", 0.0))
		if up_charge > 0.0 or up_haste > 0.0:
			for up in sim.get_boss_adjacent_up(slot):
				if float(up.get("freeze_t", 0.0)) > 0.0 or bool(up.get("casting", false)): continue
				if up_charge > 0.0: up["current_cd"] = minf(float(up.cooldown), float(up.current_cd) + up_charge)
				if up_haste > 0.0: up["haste_t"] = maxf(float(up.get("haste_t", 0.0)), up_haste)
				sim.emit_fx({"kind": "boss_beam", "from_row": int(slot.row), "from_col": int(slot.col), "to_row": int(up.row), "to_col": int(up.col), "color": Color("#F59E0B") if up_haste > 0.0 else Color("#0EA5E9")})
		if float(slot.get("boss_shield", 0.0)) > 0.0: sim.add_boss_shield(float(slot.boss_shield))
		if int(slot.get("boss_regen", 0)) > 0: sim.boss["regen"] = int(sim.boss.get("regen", 0)) + int(slot.boss_regen)
		_boss_skill_grow(slot); return
	if target == "" or target.begins_with("COLUMN_"):
		var dc: Array = sim.boss.get("danger_cols", [])
		for c in (dc if not dc.is_empty() else _cols_of(target)): sim.freeze_hero_col(int(c), float(slot.get("freeze", 3.0)))
		_boss_skill_grow(slot); return
	var victims: Array[Dictionary] = _targets(sim, target)
	for h in victims:
		if h.is_empty() or h.get("downed", false): continue
		if dmg > 0.0: sim.deal_hero_damage(h, dmg, actor, skill)
		if h.get("downed", false): continue
		if burn > 0: _dot(h, "burn", burn)
		if poison > 0: _dot(h, "poison", poison)
		if vuln > 0: sim.add_hero_vuln(h, vuln)
		if bool(slot.get("clear_shield", false)): h["shield"] = 0.0
		var ex_v: int = int(slot.get("execute_vuln", 0))
		if ex_v > 0 and int(h.get("vuln_stacks", 0)) >= ex_v: sim.deal_hero_damage(h, boss_skill_dmg(slot, float(slot.get("execute_damage", 0.0))), actor, skill, true)
		if float(slot.get("freeze", 0.0)) > 0.0 and target != "ALL_ALLIES":
			if str(slot.get("id", "")) == "twin_backfreeze": sim.freeze_random_item_in_row(int(h.get("row", 0)), float(slot.freeze))
			elif int(slot.get("freeze_items", 0)) > 0: sim.freeze_random_item_in_row(int(h.get("row", 0)), float(slot.freeze))
	if str(slot.get("id", "")) == "frostflame_annihilation":
		for r in D.ROWS: sim.freeze_random_item_in_row(r, 2.0)
	_boss_skill_grow(slot)

## 首领技能顶部彩色数值胶囊（与玩家道具 display_badges 同形）：dmg / burn / poison / vuln / freeze。
static func boss_skill_badges(sk: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dmg: float = boss_skill_dmg(sk, float(sk.get("damage", 0.0)))
	if dmg > 0.0: out.append({"kind": "dmg", "val": str(int(roundf(dmg))), "buffed": float(sk.get("live_dmg", 0.0)) > 0.0})
	var burn: int = boss_skill_stacks(sk, int(sk.get("burn", 0)))
	if burn > 0: out.append({"kind": "burn", "val": str(burn), "buffed": int(sk.get("live_stacks", 0)) > 0})
	var poison: int = boss_skill_stacks(sk, int(sk.get("poison", 0)))
	if poison > 0: out.append({"kind": "poison", "val": str(poison), "buffed": int(sk.get("live_stacks", 0)) > 0})
	if int(sk.get("vuln", 0)) > 0: out.append({"kind": "vuln", "val": str(int(sk.vuln)), "buffed": false})
	if float(sk.get("freeze", 0.0)) > 0.0: out.append({"kind": "freeze", "val": str(float(sk.freeze)), "buffed": false})
	for pair in [["boss_shield", "shield", "%d"], ["boss_regen", "regen", "%d"], ["charge_up", "charge", "%.1f秒"], ["haste_up", "haste", "%.1f秒"], ["slow_sec", "slow", "%.1f秒"]]:
		var v: float = float(sk.get(pair[0], 0.0))
		if v > 0.0: out.append({"kind": pair[1], "val": (pair[2] % int(roundf(v))) if pair[2] == "%d" else (pair[2] % v), "buffed": false})
	if out.is_empty() and str(sk.get("response_cond", "")) == "HERO_SHIELD_GTE_1000": out.append({"kind": "dmg", "val": "碎盾", "buffed": false})
	return out

## 首领响应技能：条件判定（RESPONSE 槽仅在冷却就绪时被调用）。
static func eval_boss_response(sim: RefCounted, slot: Dictionary) -> bool:
	match str(slot.get("response_cond", "")):
		"BOSS_DOT_GTE_50": return int(sim.boss.get("burn", 0)) + int(sim.boss.get("poison", 0)) >= 50
		"HERO_SHIELD_GTE_1000": return sim.heroes.any(func(h: Dictionary) -> bool: return not h.get("downed", false) and float(h.get("shield", 0.0)) >= 1000.0)
		"PLAYER_LINKS_10": return int(sim._vert_links) - int(sim.boss.get("links_seen", 0)) >= 10
	return false

static func execute_boss_response(sim: RefCounted, slot: Dictionary) -> void:
	var actor: String = str(sim.boss.get("name", "")); var skill: String = str(slot.get("name", slot.get("id", "")))
	sim.emit_fx({"kind": "boss_action", "skill": skill})
	var banner: String = ""
	var dmg: float = boss_skill_dmg(slot, float(slot.get("damage", 0.0)))
	match str(slot.get("response_cond", "")):
		"BOSS_DOT_GTE_50":
			sim.boss["burn"] = int(sim.boss.burn) - int(sim.boss.burn) / 2; sim.boss["poison"] = int(sim.boss.poison) - int(sim.boss.poison) / 2
			banner = "痛楚净化！清除半数毒火"
		"HERO_SHIELD_GTE_1000":
			var top: Dictionary = {}
			for h in sim.heroes:
				if not h.get("downed", false) and (top.is_empty() or float(h.shield) > float(top.shield)): top = h
			var cr: float = 0.0
			if not top.is_empty():
				cr = float(top.shield) * 0.65; top["shield"] = float(top.shield) - cr
				sim.deal_hero_damage(top, cr * 0.2, actor, skill)
			banner = "碎盾重锤！"
		"PLAYER_LINKS_10":
			sim.boss["links_seen"] = int(sim._vert_links)
			var pool: Array[Dictionary] = []
			for it in sim.items:
				if str(D.ITEMS[it.item_id].trigger_mode) != "PASSIVE" and not bool(sim.heroes[int(it.row)].downed) and str(it.get("enchant", "")) != "radiant": pool.append(it)
			var sec: float = float(slot.get("slow_sec", 2.5))
			for i in 2:
				if pool.is_empty(): break
				var idx: int = sim.rng.randi_range(0, pool.size() - 1)
				pool[idx]["slow_t"] = maxf(float(pool[idx].get("slow_t", 0.0)), sec)
				on_item_disciplined(sim, sim.heroes[int(pool[idx].row)])
				pool.remove_at(idx)
			banner = "干扰脉冲！"
	if banner != "":
		sim.emit_fx({"kind": "big", "text": banner, "color": Color("#E11D48")})
		sim.log_event(actor, "全队", "BOSS_RESPONSE", "%s 触发「%s」：%s" % [actor, skill, banner])
	if dmg > 0.0: _hit_all(sim, dmg, actor, skill)
	_boss_skill_grow(slot)
