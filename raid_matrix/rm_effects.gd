extends RefCounted
## Raid Matrix（团队纵横矩阵）MVP v0.1 纯静态效果执行器。
## 只把道具 / Boss 技能规则翻译成 sim 原子操作，不持有任何状态；随机源为 sim.rng。
## 与 rm_sim 的状态契约（Dictionary 字段）：
##   sim.heroes: 4 行英雄row,name,hp,max_hp,shield,burn,poison,regen,vuln_stacks,taunt_t,taunt_seq,downed
##   sim.items : uid,item_id,row,col,size,condition,charge_bonus,hit_counter,arcane_stacks,freeze_t,used_once
##   sim.boss  : name,hp,max_hp,shield,burn,exposed_t,skills（槽：id,name,cooldown,current_cd,is_ultimate,casting,cast_rem…）
##   sim._taunt_counter；道具静态表取自 rm_data.ITEMS。
## 原子约定：charge_item 对 item_core_cleave_axe 来自上方的充能须自增 charge_bonus，并对其 DOWN 相邻施加 1.5s 加速；
## apply_boss_freeze 对吟唱中的大招槽负责累计冻结（每 1.5s 扣 1 格破招盾）。
## deal_boss_damage / deal_hero_damage 收到的 raw 为未计易伤、暴露、狂暴的原始伤害，倍率与护盾由原子内部结算。

const D := preload("res://raid_matrix/rm_data.gd")

static func _iid(item: Dictionary) -> String: return str(item.get("item_id", item.get("id", "")))
static func _def(item: Dictionary) -> Dictionary: return D.ITEMS.get(_iid(item), {})
static func _name(item: Dictionary) -> String: return str(_def(item).get("name", _iid(item)))
static func _hero(sim: RefCounted, row: int) -> Dictionary: return sim.heroes[row] if row >= 0 and row < sim.heroes.size() else {}
static func _cond(item: Dictionary) -> String:
	var c: String = str(item.get("condition", ""))
	return c if c != "" else str(_def(item).get("default_condition", ""))
static func _above(sim: RefCounted, item: Dictionary) -> Dictionary:
	var h: Dictionary = _hero(sim, int(item.get("row", 0)) - 1)
	return h if not h.get("downed", false) else {}
static func _ult_casting(sim: RefCounted) -> bool:
	for s in sim.boss.skills:
		if bool(s.get("is_ultimate", false)) and (bool(s.get("casting", false)) or float(s.get("cast_rem", 0.0)) > 0.0): return true
	return false
static func _exposed(sim: RefCounted) -> bool: return float(sim.boss.get("exposed_t", 0.0)) > 0.0
static func _low(sim: RefCounted) -> bool: return float(sim.boss.get("hp", 0.0)) < float(sim.boss.get("max_hp", 1.0)) * 0.35
static func _any_debuff(sim: RefCounted) -> bool:
	for h in sim.heroes:
		if not h.get("downed", false) and int(h.get("poison", 0)) + int(h.get("burn", 0)) >= 3: return true
	return false
static func _any_frozen(sim: RefCounted) -> bool:
	for it in sim.items:
		if float(it.get("freeze_t", 0.0)) > 0.0: return true
	return false
static func _aegis_tick(sim: RefCounted, item: Dictionary) -> void:
	item["hit_counter"] = int(item.get("hit_counter", 0)) + 1
	if int(item["hit_counter"]) < 3: return
	item["hit_counter"] = 0
	for a in sim.get_adjacent_items(item, "DOWN"): sim.charge_item(a, 0.8, item)

static func eval_condition(sim: RefCounted, item: Dictionary) -> bool:
	match _cond(item):
		"BOSS_CASTING_ULTIMATE": return _ult_casting(sim)
		"BOSS_NORMAL_CD_GTE_80":
			for s in sim.boss.skills:
				if not s.get("is_ultimate", false) and float(s.get("current_cd", 0.0)) >= float(s.get("cooldown", 0.0)) * 0.8: return true
			return false
		"ALLY_ABOVE_VULNERABLE_GTE_4": return int(_above(sim, item).get("vuln_stacks", 0)) >= 4
		"ALLY_ABOVE_HP_LT_40_PCT":
			var h: Dictionary = _above(sim, item)
			return not h.is_empty() and float(h.get("hp", 0.0)) < float(h.get("max_hp", 1.0)) * 0.4
		"BOSS_EXPOSED_OR_HP_LT_35": return _exposed(sim) or _low(sim)
		"BOSS_EXPOSED": return _exposed(sim)
		"BOSS_HP_LT_35": return _low(sim)
		"ANY_ALLY_DEBUFF_GTE_3_OR_FROZEN": return _any_debuff(sim) or _any_frozen(sim)
		"ANY_ALLY_FROZEN": return _any_frozen(sim)
		"ANY_ALLY_POISON_GTE_3":
			for h in sim.heroes:
				if not h.get("downed", false) and int(h.get("poison", 0)) >= 3: return true
			return false
		"ANY_ALLY_DOWNED":
			for h in sim.heroes:
				if h.get("downed", false): return true
			return false
	return false

static func weapon_bonus_mult(sim: RefCounted, item: Dictionary) -> float:
	if str(_def(item).get("category", "")) != "WEAPON": return 1.0
	var n: int = 0
	for dir in ["LEFT", "RIGHT"]:
		for a in sim.get_adjacent_items(item, dir):
			if _iid(a) == "item_whetstone": n += 1
	return 1.0 + 0.3 * n

static func execute_item(sim: RefCounted, item: Dictionary, hero: Dictionary) -> void:
	match _iid(item):
		"item_core_frost_aegis":
			sim.add_hero_shield(hero, 85)
			for a in sim.get_adjacent_items(item, "DOWN"): sim.charge_item(a, 0.8, item)
		"item_core_cleave_axe":
			var bonus: int = int(item.get("charge_bonus", 0)); item["charge_bonus"] = 0
			sim.deal_boss_damage(hero, 75.0 * (1.0 + 0.25 * bonus) * weapon_bonus_mult(sim, item), item, _name(item))
		"item_core_pyro_staff":
			sim.deal_boss_damage(hero, 115.0 * (1.5 if _exposed(sim) else 1.0) * weapon_bonus_mult(sim, item), item, _name(item))
			sim.boss["burn"] = int(sim.boss.get("burn", 0)) + 5
		"item_core_holy_prayer":
			var t: Dictionary = {}
			for h in sim.heroes:
				if not h.get("downed", false) and (t.is_empty() or float(h.get("hp", 0.0)) / float(h.get("max_hp", 1.0)) < float(t.get("hp", 0.0)) / float(t.get("max_hp", 1.0))): t = h
			if not t.is_empty(): sim.heal_hero(t, 110, hero)
		"item_frost_hammer":
			if _cond(item) == "BOSS_NORMAL_CD_GTE_80":
				var s: Dictionary = sim.pick_boss_slot(false, true)
				if not s.is_empty(): sim.apply_boss_freeze(s, 2.0)
			else:
				sim.apply_boss_interrupt(1, str(hero.get("name", "")))
				sim.deal_boss_damage(hero, 60.0, item, _name(item))
		"item_resolve_emblem":
			sim.add_hero_shield(hero, 60)
			var below: Dictionary = _hero(sim, int(item.get("row", 0)) + 1)
			if not below.is_empty() and not below.get("downed", false): sim.add_hero_shield(below, 35)
		"item_frost_banner":
			var s: Dictionary = sim.pick_boss_slot(false, true)
			if not s.is_empty(): sim.apply_boss_freeze(s, 2.0)
			for a in sim.get_adjacent_items(item, "DOWN"): sim.haste_item(a, 2.0, item)
		"item_taunt_roar":
			sim._taunt_counter += 1; hero["taunt_seq"] = sim._taunt_counter; hero["taunt_t"] = 6.5
			sim.add_hero_shield(hero, 100)
		"item_armor_dagger":
			var crit: bool = sim.rng.randf() < 0.25
			sim.deal_boss_damage(hero, 38.0 * (1.5 if crit else 1.0) * weapon_bonus_mult(sim, item), item, _name(item))
			if crit:
				for a in sim.get_adjacent_items(item, "RIGHT"): sim.charge_item(a, 0.5, item)
		"item_frost_bolt":
			sim.deal_boss_damage(hero, 45.0 * weapon_bonus_mult(sim, item), item, _name(item))
			var s: Dictionary = sim.pick_boss_slot(true, false)
			if not s.is_empty(): sim.apply_boss_freeze(s, 1.5)
		"item_flame_catalyst":
			var burn: int = int(sim.boss.get("burn", 0))
			if burn > 0: sim.deal_boss_damage(hero, float(burn), item, _name(item))
			sim.boss["burn"] = burn + 4
		"item_execute_blades":
			for i in 3: sim.deal_boss_damage(hero, 70.0, item, _name(item))
		"item_cleanse_chime":
			for h in sim.heroes:
				if not h.get("downed", false): sim.dispel_hero(h, 3); sim.heal_hero(h, 40, hero)
		"item_life_spring":
			for h in sim.heroes:
				if not h.get("downed", false): h["regen"] = int(h.get("regen", 0)) + 4
			for a in sim.get_adjacent_items(item, "UP"): sim.haste_item(a, 2.5, item)
		"item_wind_hourglass":
			for dir in ["UP", "LEFT"]:
				for a in sim.get_adjacent_items(item, dir): sim.charge_item(a, 1.2, item)
		"item_revive_emblem":
			if item.get("used_once", false): return
			for h in sim.heroes:
				if h.get("downed", false):
					item["used_once"] = true; h["downed"] = false; h["hp"] = float(h.get("max_hp", 0.0)) * 0.35
					sim.add_hero_shield(h, 120)
					return

static func on_item_triggered(sim: RefCounted, src: Dictionary) -> void:
	for a in sim.get_adjacent_items(src, "DOWN"):
		if _iid(a) == "item_core_holy_prayer": sim.charge_item(a, 0.6, src)
		elif _iid(a) == "item_resonance_drum":
			for b in sim.get_adjacent_items(a, "DOWN"): sim.charge_item(b, 0.5, a)
	for a in sim.get_adjacent_items(src, "UP"):
		if _iid(a) == "item_resonance_drum":
			var h: Dictionary = _hero(sim, int(a.get("row", 0)))
			sim.heal_hero(h, 25, h)
	for a in sim.get_adjacent_items(src, "RIGHT"):
		if _iid(a) == "item_arcane_orb":
			a["arcane_stacks"] = int(a.get("arcane_stacks", 0)) + 1
			if int(a["arcane_stacks"]) >= 3:
				a["arcane_stacks"] = 0
				sim.deal_boss_damage(_hero(sim, int(a.get("row", 0))), 140.0, a, _name(a))

static func on_hero_attacked(sim: RefCounted, hero: Dictionary) -> void:
	var row: int = int(hero.get("row", 0))
	for it in sim.items:
		if int(it.get("row", -1)) != row: continue
		if _iid(it) == "item_thorn_mail":
			sim.deal_boss_damage(hero, 25.0, it, _name(it))
			for a in sim.get_adjacent_items(it, "RIGHT"): sim.charge_item(a, 0.5, it)
		elif _iid(it) == "item_core_frost_aegis": _aegis_tick(sim, it)

static func execute_boss_skill(sim: RefCounted, slot: Dictionary) -> void:
	var actor: String = str(sim.boss.get("name", ""))
	var skill: String = str(slot.get("name", slot.get("id", "")))
	match str(slot.get("id", "")):
		"corrupted_claw":
			var t: Dictionary = sim.get_hate_target()
			if t.is_empty(): return
			sim.deal_hero_damage(t, 70.0, actor, skill)
			if not t.get("downed", false): t["burn"] = int(t.get("burn", 0)) + 3
		"poison_breath":
			for h in sim.heroes:
				if not h.get("downed", false): h["poison"] = int(h.get("poison", 0)) + 2
		"toxic_nova":
			for h in sim.heroes:
				if h.get("downed", false): continue
				sim.deal_hero_damage(h, 95.0, actor, skill)
				if not h.get("downed", false): h["poison"] = int(h.get("poison", 0)) + 3
		"lava_cleave":
			for r in 2:
				var h: Dictionary = _hero(sim, r)
				if h.is_empty() or h.get("downed", false): continue
				sim.deal_hero_damage(h, 75.0, actor, skill)
				if r == 0 and not h.get("downed", false): h["burn"] = int(h.get("burn", 0)) + 3
		"armor_break":
			var t: Dictionary = sim.get_hate_target()
			if t.is_empty(): return
			var execute: bool = int(t.get("vuln_stacks", 0)) >= 4
			sim.deal_hero_damage(t, 90.0, actor, skill)
			sim.add_hero_vuln(t, 2)
			if execute: sim.deal_hero_damage(t, 220.0, actor, skill, true)
		"winter_ray":
			var col: int = int(str(slot.get("target", "COLUMN_3")).trim_prefix("COLUMN_"))
			sim.freeze_hero_col(col, float(slot.get("freeze", 3.0)))
		"frostflame_annihilation":
			for h in sim.heroes:
				if h.get("downed", false): continue
				sim.deal_hero_damage(h, 160.0, actor, skill)
				if not h.get("downed", false): h["poison"] = int(h.get("poison", 0)) + 4
			for r in D.ROWS: sim.freeze_random_item_in_row(r, 2.0)
