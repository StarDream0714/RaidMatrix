extends RefCounted
## Raid Matrix v0.2 纯静态效果执行器：四阶 + 战斗实时叠加 + 32 道具 + 21 首领技能 + 2D 剧场事件。

const D := preload("res://raid_matrix/rm_data.gd")

static func _iid(item: Dictionary) -> String: return str(item.get("item_id", item.get("id", "")))
static func _def(item: Dictionary) -> Dictionary: return D.ITEMS.get(_iid(item), {})
static func _name(item: Dictionary) -> String: return str(_def(item).get("name", _iid(item)))
static func _tier(item: Dictionary) -> int: return int(item.get("tier", 0))
static func _hero(sim: RefCounted, row: int) -> Dictionary: return sim.heroes[row] if row >= 0 and row < sim.heroes.size() else {}
static func _cond(item: Dictionary) -> String: return str(item.get("condition", "")) if str(item.get("condition", "")) != "" else str(_def(item).get("default_condition", ""))

static func val_dmg(item: Dictionary, fallback: float) -> float:
	return D.tier_val(_iid(item), "dmg", _tier(item), fallback) + float(item.get("live_dmg", 0.0))
static func val_def(item: Dictionary, key: String, fallback: float) -> float:
	return D.tier_val(_iid(item), key.trim_prefix("t_"), _tier(item), fallback) + float(item.get("live_shield" if key == "shield" else "live_heal", 0.0))
static func val_chg(item: Dictionary, fallback: float) -> float:
	return D.tier_val(_iid(item), "charge", _tier(item), fallback)
static func val_stk(item: Dictionary, fallback: float, kind: String = "burn") -> int:
	return int(roundf(D.tier_val(_iid(item), "stacks", _tier(item), fallback))) + int(item.get("live_" + kind, 0))

static func crit_chance(item: Dictionary, hero: Dictionary = {}) -> float:
	var add: float = float(D.SKILLS["skill_crit_master"]["crit_add"]) if (hero.get("skills", []) as Array).has("skill_crit_master") else 0.0
	return clampf(float(_def(item).get("crit", 0.0)) + float(item.get("live_crit", 0.0)) + add, 0.0, 1.0)
static func crit_mult(hero: Dictionary = {}) -> float:
	return float(D.SKILLS["skill_crit_master"]["crit_mult"]) if (hero.get("skills", []) as Array).has("skill_crit_master") else 1.5

## 统一暴击判定（1.5x 倍率；武器暴击会唤醒左右相邻的狂热磨刀石永久累加伤害）。
static func roll_crit(sim: RefCounted, item: Dictionary, hero: Dictionary = {}) -> bool:
	if sim.rng.randf() >= crit_chance(item, hero): return false
	if str(_def(item).get("category", "")) == "WEAPON":
		for dir in ["LEFT", "RIGHT"]:
			for a in sim.get_adjacent_items(item, dir):
				if _iid(a) == "item_whetstone": item["live_dmg"] = float(item.get("live_dmg", 0.0)) + 8.0
	return true
## 给首领挂灼烧 / 剧毒：若来源英雄拥有 skill_venom_fire，层数按 ×1.35 取整（至少 +1）。
static func boss_dot(sim: RefCounted, hero: Dictionary, kind: String, stacks: int) -> int:
	var n: int = stacks
	if (hero.get("skills", []) as Array).has("skill_venom_fire"):
		n = maxi(n + 1, int(roundf(float(stacks) * 1.35)))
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
		if kind == "burn" and text_all.find("灼烧") < 0: continue
		if kind == "poison" and text_all.find("剧毒") < 0: continue
		if kind == "regen" and text_all.find("再生") < 0: continue
		var base: int = int(roundf(D.tier_val(iid, str(pk_map[kind]), _tier(item), 0.0)))
		var val: int = base + int(roundf(float(sim_item.get(str(live_keys[kind]), 0))))
		if val <= 0: continue
		if kind == "dmg" and sim != null and not sim_item.is_empty() and str(def.get("category", "")) == "WEAPON":
			for dir in ["LEFT", "RIGHT"]:
				for a in sim.get_adjacent_items(sim_item, dir):
					if _iid(a) == "item_whetstone": val = int(roundf(val * (1.0 + D.tier_val("item_whetstone", "dmg", _tier(a), 30.0) * 0.01)))
		out.append({"kind": kind, "val": val, "base": base, "buffed": val > base})
	return out

## 品阶与战斗中实时叠加值：返回 (描述, 额外效果)。
static func _fmt(iid: String, tier: int, si: Dictionary, sim: RefCounted) -> Array:
	var t: int = clampi(tier, 0, D.Tier.DIAMOND)
	var v: Dictionary = {}
	for k: String in ["dmg", "shield", "heal", "stacks", "charge"]: v[k] = D.tier_val(iid, k, t)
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
			d = "自身获得 %d 护盾，并为下方相邻技能充能 %s 秒。" % [n.call("shield"), f.call("charge")]
			x = "每次触发永久 +8 护盾；自身受击累计 3 次时，为下方相邻技能充能 %s 秒。" % f.call("charge")
		"item_core_cleave_axe":
			d = "造成 %d 伤害；每份来自上方的充能使本次伤害 +25％，并为下方相邻技能施加加速 %s 秒。" % [n.call("dmg"), f.call("charge")]
			x = "每次收到上方充能，本次战斗永久 +12 伤害，并为下方相邻施加加速 %s 秒。" % f.call("charge")
		"item_core_pyro_staff":
			d = "造成 %d 伤害并附加 %d 层灼烧。" % [n.call("dmg"), n.call("burn")]
			x = "每次触发本次战斗永久 +1 灼烧；首领处于暴露时，本次伤害额外 +50％。"
		"item_core_holy_prayer":
			d = "为生命百分比最低的存活队友回复 %d 生命，并驱散 1 层剧毒与 1 层灼烧。" % n.call("heal")
			x = "每次触发本次战斗永久 +8 治疗；上方相邻技能每次触发，本核心充能 %s 秒。" % f.call("charge")
		"item_thorn_mail":
			d = "自身每次受到首领攻击，反弹 %d 伤害。" % n.call("dmg")
			x = "反弹后为右侧相邻技能充能 %s 秒。" % f.call("charge")
		"item_frost_hammer":
			d = "首领吟唱大招时，破招 1 格并造成 %d 伤害。" % n.call("dmg")
			x = "当常规技能冷却过半时触发，改为冻结该技能槽 2.0 秒。"
		"item_resolve_emblem":
			d = "自身获得 %d 护盾，下方相邻队友获得 %d 护盾。" % [n.call("shield"), int(roundf(float(v.shield) * 35.0 / 60.0))]
			x = "护盾值随品阶提升，为下方队友分担前排压力。"
		"item_frost_banner":
			d = "冻结随机 1 个首领常规技能槽 2.0 秒。"
			x = "下方相邻技能获得 %s 秒加速。" % f.call("charge")
		"item_taunt_roar":
			d = "嘲讽首领 6.5 秒，并为自身提供 %d 护盾。" % n.call("shield")
			x = "嘲讽期间把首领攻击拉向自身，保护脆弱队友。"
		"item_whetstone":
			d = "左右相邻攻击技能伤害 +%d％。" % n.call("dmg")
			x = "左右相邻攻击技能每次暴击永久获得 +8 伤害。"
		"item_armor_dagger":
			d = "造成 %d 伤害，暴击时为右侧相邻技能充能 %s 秒。" % [n.call("dmg"), f.call("charge")]
			x = "暴击时造成 1.5 倍伤害，本次战斗永久 +8 伤害与 +5％ 暴击率，并给右侧相邻技能充能。"
		"item_resonance_drum":
			d = "上方相邻触发时，为下方相邻技能充能 %s 秒。" % f.call("charge")
			x = "下方相邻触发时，自身回复 %d 生命。" % n.call("heal")
		"item_frost_bolt":
			d = "造成 %d 伤害，并随机冻结 1 个首领技能槽 1.5 秒。" % n.call("dmg")
			x = "首领吟唱大招时优先命中大招槽，并削减 1 格破招盾。"
		"item_flame_catalyst":
			d = "立刻额外结算一次首领当前灼烧伤害，并附加 %d 层灼烧。" % n.call("burn")
			x = "灼烧层数越高，额外结算的伤害越高。"
		"item_arcane_orb":
			d = "左侧相邻每触发 3 次，对首领造成 %d 伤害。" % n.call("dmg")
			x = "左侧相邻每触发 3 次释放一次，且每次释放永久 +35 伤害。"
		"item_execute_blades":
			d = "连发 3 次，每次造成 %d 伤害。" % n.call("dmg")
			x = "首领暴露或生命低于 35％ 时触发，趁势扩大爆发。"
		"item_cleanse_chime":
			d = "驱散全队 %d 层减益，并全队回复 %d 生命。" % [n.call("burn"), n.call("heal")]
			x = "任意队友减益层数过高或被冻结时触发，及时化解危机。"
		"item_life_spring":
			d = "全队获得 %d 层再生。" % n.call("regen")
			x = "上方相邻技能获得 %s 秒加速。" % f.call("charge")
		"item_wind_hourglass":
			d = "上方相邻与左侧相邻技能各充能 %s 秒。" % f.call("charge")
			x = "纯充能辅助，不直接造成伤害。"
		"item_revive_emblem":
			d = "每场限 1 次：复活阵亡队友至 35％ 最大生命，并给予 %d 护盾。" % n.call("shield")
			x = "只在队友阵亡时触发，是绝境翻盘的关键保险。"
		"item_mirror_shield":
			d = "自身获得 %d 护盾，并解除本行 1 个冻结。" % n.call("shield")
			x = "为右侧相邻技能施加 %s 秒加速。" % f.call("charge")
		"item_bastion_totem":
			d = "自身与下方相邻队友受到的直接伤害降低 %d％。" % n.call("dmg")
			x = "自身每受击 2 次，为下方相邻技能充能 %s 秒。" % f.call("charge")
		"item_vamp_cleaver":
			d = "造成 %d 伤害，并回复 35％ 伤害值生命。" % n.call("dmg")
			x = "每次触发本次战斗永久 +12 伤害；上方相邻触发时额外 +15％。"
		"item_interrupt_kick":
			d = "首领吟唱大招时，打断 1 格破招盾并造成 %d 伤害。" % n.call("dmg")
			x = "打断后为右侧相邻技能充能 %s 秒。" % f.call("charge")
		"item_venom_flask":
			d = "给首领附加 %d 层剧毒。" % n.call("poison")
			x = "为下方相邻技能充能 %s 秒。" % f.call("charge")
		"item_time_prism":
			d = "左邻每触发 1 次，立即为右邻充能 %s 秒。" % f.call("charge")
			x = "同时给右邻附加 1.0 秒加速。"
		"item_aegis_ward":
			d = "全队获得 %d 护盾，并解除全队 1 个冻结。" % n.call("shield")
			x = "为上方相邻技能充能 %s 秒。" % f.call("charge")
		"item_spirit_link":
			d = "上方相邻每触发 1 次，为生命最低的队友回复 %d 生命。" % n.call("heal")
			x = "同时为目标附加 %d 层再生。" % n.call("regen")
		"item_relic_colossus_wall":
			d = "自身获得 %d 护盾。" % n.call("shield")
			x = "下方全部相邻技能充能 %s 秒并加速 2.0 秒。" % f.call("charge")
		"item_relic_godslayer_blades":
			d = "造成 %d 伤害，暴击时为下方全部相邻技能充能 %s 秒。" % [n.call("dmg"), f.call("charge")]
			x = "上方任意技能触发时本刃充能 0.5 秒。"
		"item_relic_astral_cannon":
			d = "造成 %d 伤害，并附加 %d 层灼烧。" % [n.call("dmg"), n.call("burn")]
			x = "首领正在吟唱大招时，直接打碎 2 格破招盾。"
		"item_relic_world_tree":
			d = "全队回复 %d 生命，驱散 %d 层减益，并附加 %d 层再生。" % [n.call("heal"), n.call("burn"), n.call("regen")]
			x = "上方相邻每触发 1 次，本终极技能充能 0.5 秒。"
		_:
			var def: Dictionary = D.ITEMS.get(iid, {})
			d = str(def.get("desc", "")); x = str(def.get("extra", ""))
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
	var act: String = "taunt" if iid == "item_taunt_roar" else ("shield" if iid in ["item_core_frost_aegis", "item_resolve_emblem", "item_mirror_shield", "item_aegis_ward", "item_relic_colossus_wall"] else ("heal" if iid in ["item_core_holy_prayer", "item_cleanse_chime", "item_life_spring", "item_revive_emblem", "item_resonance_drum", "item_spirit_link", "item_relic_world_tree"] else "attack"))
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

static func _hit(sim: RefCounted, hero: Dictionary, item: Dictionary, fallback: float, mult: float = 1.0) -> int:
	var crit: bool = roll_crit(sim, item, hero)
	return sim.deal_boss_damage(hero, val_dmg(item, fallback) * mult * weapon_bonus_mult(sim, item) * (crit_mult(hero) if crit else 1.0), item, _name(item), crit)
static func _add(obj: Dictionary, key: String, v: float) -> void:
	obj[key] = float(obj.get(key, 0.0)) + v
static func _affect(sim: RefCounted, item: Dictionary, dir: String, charge: float, haste: float = 0.0) -> void:
	for a in sim.get_adjacent_items(item, dir):
		if charge > 0.0: sim.charge_item(a, val_chg(item, charge), item)
		if haste > 0.0: sim.haste_item(a, haste, item)
static func _freeze_slot(sim: RefCounted, prefer_ult: bool, normal_only: bool, sec: float) -> void:
	var s: Dictionary = sim.pick_boss_slot(prefer_ult, normal_only)
	if not s.is_empty(): sim.apply_boss_freeze(s, sec)
static func _dot(h: Dictionary, key: String, n: int) -> void:
	if not h.is_empty() and not h.get("downed", false): h[key] = int(h.get(key, 0)) + n
static func _hit_all(sim: RefCounted, dmg: float, actor: String, skill: String, burn: int = 0, poison: int = 0) -> void:
	for h in sim.heroes:
		if h.get("downed", false): continue
		sim.deal_hero_damage(h, dmg, actor, skill)
		if h.get("downed", false): continue
		if burn > 0: h["burn"] = int(h.get("burn", 0)) + burn
		if poison > 0: h["poison"] = int(h.get("poison", 0)) + poison

static func execute_item(sim: RefCounted, item: Dictionary, hero: Dictionary) -> void:
	_act(sim, hero, item)
	match _iid(item):
		"item_core_frost_aegis":
			var sh: float = val_def(item, "t_shield", 85.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			sim.add_hero_shield(hero, sh); _add(item, "live_shield", 8.0); _affect(sim, item, "DOWN", 0.8)
		"item_core_cleave_axe":
			var bonus: int = int(item.get("charge_bonus", 0)); item["charge_bonus"] = 0
			_hit(sim, hero, item, 75.0, 1.0 + 0.25 * bonus)
		"item_core_pyro_staff":
			_hit(sim, hero, item, 115.0, 1.5 if _exposed(sim) else 1.0); boss_dot(sim, hero, "burn", val_stk(item, 5.0, "burn")); _add(item, "live_burn", 1)
		"item_core_holy_prayer":
			var low: Dictionary = _lowest(sim)
			if not low.is_empty(): sim.heal_hero(low, val_def(item, "t_heal", 110.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0), hero)
			_add(item, "live_heal", 8.0)
		"item_frost_hammer":
			if _cond(item) == "BOSS_NORMAL_CD_GTE_80": _freeze_slot(sim, false, true, 2.0)
			else: sim.apply_boss_interrupt(1, str(hero.get("name", "")), hero); _hit(sim, hero, item, 60.0)
		"item_resolve_emblem":
			var rs: float = val_def(item, "t_shield", 60.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			sim.add_hero_shield(hero, rs)
			var below: Dictionary = _hero(sim, int(item.get("row", 0)) + 1)
			if not below.is_empty() and not below.get("downed", false): sim.add_hero_shield(below, rs * 35.0 / 60.0)
			_add(item, "live_shield", 8.0)
		"item_frost_banner":
			_freeze_slot(sim, false, true, 2.0); _affect(sim, item, "DOWN", 0.0, val_chg(item, 2.0))
		"item_taunt_roar":
			sim._taunt_counter += 1; hero["taunt_seq"] = sim._taunt_counter; hero["taunt_t"] = 6.5; sim.add_hero_shield(hero, val_def(item, "t_shield", 100.0))
		"item_armor_dagger":
			var crit: bool = roll_crit(sim, item, hero); _hit(sim, hero, item, 38.0)
			if crit: _add(item, "live_dmg", 8.0); _add(item, "live_crit", 0.05); _affect(sim, item, "RIGHT", 0.5)
		"item_frost_bolt":
			_hit(sim, hero, item, 45.0); _freeze_slot(sim, true, false, 1.5)
		"item_flame_catalyst":
			var burn: int = int(sim.boss.get("burn", 0))
			if burn > 0: sim.deal_boss_damage(hero, float(burn), item, _name(item))
			boss_dot(sim, hero, "burn", val_stk(item, 4.0, "burn")); _add(item, "live_burn", 1)
		"item_execute_blades":
			for i in 3: _hit(sim, hero, item, 70.0)
		"item_cleanse_chime":
			var cc_heal: float = val_def(item, "t_heal", 40.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			for h in sim.heroes:
				if not h.get("downed", false): sim.dispel_hero(h, val_stk(item, 3.0)); sim.heal_hero(h, cc_heal, hero)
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
					item["used_once"] = true; h["downed"] = false; h["hp"] = float(h.get("max_hp", 0.0)) * 0.35; sim.add_hero_shield(h, val_def(item, "t_shield", 120.0)); return
		"item_mirror_shield":
			sim.add_hero_shield(hero, val_def(item, "t_shield", 55.0)); sim.dispel_hero(hero, 0); _affect(sim, item, "RIGHT", 0.0, val_chg(item, 1.5))
		"item_vamp_cleaver":
			var vb: int = int(item.get("vamp_bonus", 0)); item["vamp_bonus"] = 0
			sim.heal_hero(hero, float(_hit(sim, hero, item, 85.0, 1.0 + 0.15 * vb)) * 0.35, hero); _add(item, "live_dmg", 12.0)
		"item_interrupt_kick":
			sim.apply_boss_interrupt(1, str(hero.get("name", "")), hero); _hit(sim, hero, item, 75.0); _affect(sim, item, "RIGHT", 0.8)
		"item_venom_flask":
			boss_dot(sim, hero, "poison", val_stk(item, 5.0, "poison")); _affect(sim, item, "DOWN", 0.6)
		"item_aegis_ward":
			var aw_sh: float = val_def(item, "t_shield", 55.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			for h in sim.heroes:
				if not h.get("downed", false): sim.add_hero_shield(h, aw_sh); sim.dispel_hero(h, 0)
			_affect(sim, item, "UP", 0.6)
		"item_relic_colossus_wall":
			sim.add_hero_shield(hero, val_def(item, "t_shield", 220.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)); _add(item, "live_shield", 20.0); _affect(sim, item, "DOWN", 1.2, 2.0)
		"item_relic_godslayer_blades":
			var gb_crit: bool = roll_crit(sim, item, hero); _hit(sim, hero, item, 180.0); _add(item, "live_dmg", 20.0)
			if gb_crit: _affect(sim, item, "DOWN", 1.0)
		"item_relic_astral_cannon":
			_hit(sim, hero, item, 320.0); boss_dot(sim, hero, "burn", val_stk(item, 10.0, "burn")); _add(item, "live_dmg", 25.0); _add(item, "live_burn", 2)
			if _ult_casting(sim): sim.apply_boss_interrupt(2, str(hero.get("name", "")), hero)
		"item_relic_world_tree":
			var wt_heal: float = val_def(item, "t_heal", 180.0) * (crit_mult(hero) if roll_crit(sim, item, hero) else 1.0)
			for h in sim.heroes:
				if not h.get("downed", false): sim.heal_hero(h, wt_heal, hero); sim.dispel_hero(h, 4); h["regen"] = int(h.get("regen", 0)) + val_stk(item, 6.0, "regen")
			_add(item, "live_heal", 20.0); _add(item, "live_regen", 1)

static func on_item_triggered(sim: RefCounted, src: Dictionary) -> void:
	for a in sim.get_adjacent_items(src, "DOWN"):
		match _iid(a):
			"item_core_holy_prayer": sim.charge_item(a, val_chg(a, 0.6), src)
			"item_resonance_drum": _affect(sim, a, "DOWN", 0.5)
			"item_vamp_cleaver": a["vamp_bonus"] = int(a.get("vamp_bonus", 0)) + 1
			"item_spirit_link":
				var low: Dictionary = _lowest(sim); var lh: Dictionary = _hero(sim, int(a.get("row", 0)))
				if not low.is_empty(): sim.heal_hero(low, val_def(a, "t_heal", 30.0), lh); low["regen"] = int(low.get("regen", 0)) + val_stk(a, 1.0, "regen"); _act(sim, lh, a)
			"item_relic_godslayer_blades", "item_relic_world_tree": sim.charge_item(a, 0.5, src)
	for a in sim.get_adjacent_items(src, "UP"):
		if _iid(a) == "item_resonance_drum":
			var rh: Dictionary = _hero(sim, int(a.get("row", 0))); sim.heal_hero(rh, val_def(a, "t_heal", 25.0), rh); _act(sim, rh, a)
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
			"item_core_frost_aegis": _aegis_tick(sim, it)
			"item_bastion_totem":
				it["hit_counter"] = int(it.get("hit_counter", 0)) + 1
				if int(it["hit_counter"]) >= 2: it["hit_counter"] = 0; _affect(sim, it, "DOWN", 0.6)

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
				if str(D.ITEMS[it.item_id].trigger_mode) != "PASSIVE" and not bool(sim.heroes[int(it.row)].downed): pool.append(it)
			var sec: float = float(slot.get("slow_sec", 2.5))
			for i in 2:
				if pool.is_empty(): break
				var idx: int = sim.rng.randi_range(0, pool.size() - 1)
				pool[idx]["slow_t"] = maxf(float(pool[idx].get("slow_t", 0.0)), sec); pool.remove_at(idx)
			banner = "干扰脉冲！"
	if banner != "":
		sim.emit_fx({"kind": "big", "text": banner, "color": Color("#E11D48")})
		sim.log_event(actor, "全队", "BOSS_RESPONSE", "%s 触发「%s」：%s" % [actor, skill, banner])
	if dmg > 0.0: _hit_all(sim, dmg, actor, skill)
	_boss_skill_grow(slot)
