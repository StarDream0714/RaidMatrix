extends RefCounted
## Raid Matrix（团队纵横矩阵）v0.2 确定性战斗模拟引擎（纯逻辑，零 UI / 场景依赖）。
## 状态契约见 rm_effects.gd 文件头：heroes / items / boss 字段由 E 读写；本类只负责时钟、网格、原子操作与确定性推进。
const D := preload("res://raid_matrix/rm_data.gd")
const E := preload("res://raid_matrix/rm_effects.gd")
const BLUE := Color(0.4, 0.7, 1.0)
const YELLOW := Color(1.0, 0.82, 0.28)
const GOLD := Color(1.0, 0.84, 0.0)
var rng := RandomNumberGenerator.new()
var time: float = 0.0; var in_combat: bool = false; var result: String = ""
var heroes: Array[Dictionary] = []; var items: Array[Dictionary] = []; var boss: Dictionary = {}
var combat_log: Array[Dictionary] = []; var fx_queue: Array[Dictionary] = []
var next_uid: int = 1; var _taunt_counter: int = 0; var _beats: int = 0; var _vert_links: int = 0
var unlocked_cols: Array[int] = []; var relics: Array[String] = []
func setup(boss_idx: int, hero_specs: Array = [], item_specs: Array = [], seed_val: int = 1001, opts: Dictionary = {}) -> void:
	rng.seed = seed_val; time = 0.0; in_combat = false; result = ""; next_uid = 1; _taunt_counter = 0; _beats = 0; _vert_links = 0
	heroes.clear(); items.clear(); combat_log.clear(); fx_queue.clear(); unlocked_cols.clear(); relics.clear()
	for c in (opts.get("unlocked_cols", range(D.MAX_SLOTS)) as Array): unlocked_cols.append(int(c))
	for r in (opts.get("relics", []) as Array): relics.append(str(r))
	var boss_hp_mult: float = float(opts.get("boss_hp_mult", 1.0)); var hero_hp_mult: float = float(opts.get("hero_hp_mult", 1.0))
	var bd: Dictionary = D.BOSSES[clampi(boss_idx, 0, D.BOSSES.size() - 1)]
	var skills: Array[Dictionary] = []
	for i in bd.skills.size():
		var sd: Dictionary = bd.skills[i]
		var s: Dictionary = sd.duplicate()
		for k in ["current_cd", "cast_rem", "freeze_t", "thaw_immunity_t", "freeze_accum_ult", "slow_t", "flash_t", "haste_t"]: s[k] = 0.0
		s["casting"] = false; s["break_pips"] = int(sd.get("shield_break", 0)); s["col"] = int(sd.get("col", i)); s["size"] = int(sd.get("size", 1))
		s["row"] = int(sd.get("row", 0)); s["trigger_mode"] = str(sd.get("trigger_mode", "CD"))
		if s.trigger_mode == "RESPONSE": s["current_cd"] = float(sd.get("internal_cd", 6.0))
		s["live_dmg"] = 0.0; s["live_stacks"] = 0; s["casts"] = 0; skills.append(s)
	var bhp: float = float(bd.hp) * boss_hp_mult
	var talents_arr: Array[String] = []
	talents_arr.assign(bd.get("talents", []))
	boss = {"id": str(bd.id), "name": str(bd.name), "act": int(bd.get("act", 1)), "hp": bhp, "max_hp": bhp, "shield": 0.0, "burn": 0, "poison": 0, "exposed_t": 0.0, "enrage_stacks": 0, "danger_cols": (bd.get("danger_cols", []) as Array).duplicate(), "skills": skills, "rows": int(bd.get("rows", 1)), "talents": talents_arr, "phase_idx": 1, "phase2_def": bd.get("phase2", {}), "phase2_done": false, "phase_lock_t": 0.0, "regen": 0, "adapt_stacks": 0, "void_veil_t": 0.0, "links_seen": 0}
	var hs: Array = hero_specs if not hero_specs.is_empty() else D.HERO_ORDER
	for r in D.ROWS:
		var spec: Dictionary = (hs[r] if hs[r] is Dictionary else {"id": str(hs[r])}) if r < hs.size() else {}
		var hid: String = str(spec.get("id", spec.get("hero_id", D.HERO_ORDER[r])))
		if not D.HEROES.has(hid): hid = D.HERO_ORDER[r]
		var cref: String = str(spec.get("core_id", spec.get("core", spec.get("core_item_id", D.HEROES[hid].default_core_id))))
		for k in D.CORES: if str(D.CORES[k].core_item_id) == cref: cref = str(k)
		if not D.CORES.has(cref): cref = str(D.HEROES[hid].default_core_id)
		var h_spec: Dictionary = spec
		var sk_arr: Array = h_spec.get("skills", []) if h_spec.get("skills", []) is Array else []
		var sk_list: Array[String] = []
		for s_id in sk_arr: sk_list.append(str(s_id))
		var lv: int = int(h_spec.get("level", 1))
		var max_hp_bonus: float = float(h_spec.get("max_hp_bonus", 0))
		var mx: float = roundf((float(D.CORES[cref].max_hp) + max_hp_bonus) * hero_hp_mult)
		heroes.append({"row": r, "hero_id": hid, "name": str(spec.get("name", D.HEROES[hid].name)), "hp": mx, "max_hp": mx, "shield": 0.0, "burn": 0, "poison": 0, "regen": 0, "vuln_stacks": 0, "vuln_t": 0.0, "taunt_t": 0.0, "taunt_seq": 0, "downed": false, "hit_flash": 0.0, "dmg_done": 0, "heal_done": 0, "tank_absorbed": 0, "link_triggers": 0, "first_aid_used": false, "iron_hits": 0, "link_cnt": 0, "level": lv, "xp": int(h_spec.get("xp", 0)), "skills": sk_list, "core_id": cref, "role": str(D.CORES[cref].role), "theme_color": D.HEROES[hid].theme_color})
		if item_specs.is_empty(): place_item(str(D.CORES[cref].core_item_id), r, unlocked_cols[0] if not unlocked_cols.is_empty() else 0)
	for i in item_specs.size():
		var isp: Dictionary = item_specs[i] if item_specs[i] is Dictionary else {"item_id": str(item_specs[i])}
		var iid: String = str(isp.get("item_id", isp.get("id", isp.get("item", ""))))
		if D.ITEMS.has(iid):
			var ir: int = int(isp.get("row", i % D.ROWS))
			place_item(iid, ir, int(isp.get("col", _free_col(ir, int(D.ITEMS[iid].size)))), str(isp.get("condition", "")), int(isp.get("tier", -1)))
func can_place(row: int, col: int, size: int, ignore_uid: int = -1) -> bool:
	if row < 0 or row >= D.ROWS or col < 0 or size <= 0 or col + size > D.MAX_SLOTS: return false
	for c in range(col, col + size): if not unlocked_cols.has(c): return false
	for it in items: if int(it.uid) != ignore_uid and int(it.row) == row and col < int(it.col) + int(it.size) and int(it.col) < col + size: return false
	return true
func _free_col(row: int, size: int) -> int:
	for c in D.MAX_SLOTS - size + 1: if can_place(row, c, size): return c
	return -1
func place_item(item_id: String, row: int, col: int, condition: String = "", tier: int = -1) -> int:
	if not D.ITEMS.has(item_id) or not can_place(row, col, int(D.ITEMS[item_id].size)): return -1
	var def: Dictionary = D.ITEMS[item_id]
	var t: int = int(def.get("min_tier", 0)) if tier < 0 else tier
	var it: Dictionary = {"uid": next_uid, "item_id": item_id, "row": row, "col": col, "size": int(def.size), "condition": condition if condition != "" else str(def.default_condition), "tier": t, "charge_bonus": 0, "vamp_bonus": 0, "hit_counter": 0, "bastion_hits": 0, "arcane_stacks": 0, "freeze_t": 0.0, "used_once": false, "haste_t": 0.0, "trigger_lock": 0.0, "slow_t": 0.0, "flash_t": 0.0, "trigger_count": 0, "live_dmg": 0.0, "live_shield": 0.0, "live_heal": 0.0, "live_burn": 0, "live_poison": 0, "live_regen": 0, "live_crit": 0.0, "current_cd": float(def.internal_cd) if str(def.trigger_mode) == "CONDITION" else 0.0}
	next_uid += 1; items.append(it)
	return int(it.uid)
func swap_rows(r1: int, r2: int) -> bool:
	if in_combat or r1 == r2 or r1 < 0 or r2 < 0 or r1 >= D.ROWS or r2 >= D.ROWS: return false
	var tmp: Dictionary = heroes[r1]; heroes[r1] = heroes[r2]; heroes[r2] = tmp; heroes[r1]["row"] = r1; heroes[r2]["row"] = r2
	for it in items: it["row"] = r2 if int(it.row) == r1 else (r1 if int(it.row) == r2 else int(it.row))
	return true
func get_adjacent_items(item: Dictionary, dir: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if item.is_empty(): return out
	var r: int = int(item.get("row", -1)); var c: int = int(item.get("col", 0)); var s: int = int(item.get("size", 1))
	for it in items:
		var ic: int = int(it.col); var ie: int = ic + int(it.size); var ir: int = int(it.row)
		var hit: bool = (dir == "LEFT" and ir == r and ie == c) or (dir == "RIGHT" and ir == r and ic == c + s) or (dir == "UP" and ir == r - 1 and ic < c + s and c < ie) or (dir == "DOWN" and ir == r + 1 and ic < c + s and c < ie)
		if int(it.uid) != int(item.get("uid", -2)) and hit: out.append(it)
	return out
func get_hate_target() -> Dictionary:
	var best: Dictionary = {}
	for h in heroes: if not bool(h.downed) and float(h.taunt_t) > 0.0 and (best.is_empty() or int(h.taunt_seq) > int(best.taunt_seq)): best = h
	if not best.is_empty(): return best
	for h in heroes: if not bool(h.downed): return h
	return {}
func has_relic(id: String) -> bool: return relics.has(id)
func hero_has_skill(hero: Dictionary, sid: String) -> bool: return (hero.get("skills", []) as Array).has(sid)
func boss_has_talent(tid: String) -> bool: return (boss.get("talents", []) as Array).has(tid)
func add_boss_shield(amount: float) -> void:
	if amount <= 0.0: return
	boss["shield"] = float(boss.get("shield", 0.0)) + amount
	if not boss_has_talent("bt_frost_heart"): return
	var pool: Array[Dictionary] = []
	for it in items:
		if float(it.get("freeze_t", 0.0)) <= 0.0 and str(D.ITEMS[it.item_id].trigger_mode) != "PASSIVE" and not bool(heroes[int(it.row)].downed): pool.append(it)
	if not pool.is_empty(): pool[rng.randi_range(0, pool.size() - 1)]["freeze_t"] = 1.2
func get_boss_adjacent_up(slot: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r: int = int(slot.get("row", 0)); var c: int = int(slot.get("col", 0)); var e: int = c + int(slot.get("size", 1))
	for s in boss.skills:
		if int(s.get("row", 0)) == r - 1 and int(s.col) < e and c < int(s.col) + int(s.get("size", 1)): out.append(s)
	return out
func boss_speed_mult(s: Dictionary) -> float:
	if bool(s.get("is_ultimate", false)): return 1.0
	return (1.0 + 0.2 * float(boss.enrage_stacks)) * (1.0 + 0.1 * float(boss.adapt_stacks)) * (2.0 if float(s.get("haste_t", 0.0)) > 0.0 else 1.0) * (0.5 if float(s.get("slow_t", 0.0)) > 0.0 else 1.0)
func _apply_boss_hp_loss(loss: float) -> void:
	if loss <= 0.0: return
	var p2: Dictionary = boss.get("phase2_def", {})
	if not bool(boss.get("phase2_done", false)) and not p2.is_empty():
		var threshold: float = float(boss.max_hp) * float(p2.get("hp_pct", 0.5))
		if float(boss.hp) - loss <= threshold:
			boss["hp"] = threshold; _trigger_phase2(); return
	boss["hp"] = maxf(0.0, float(boss.hp) - loss)
	if float(boss.hp) <= 0.0: result = "win"
func _trigger_phase2() -> void:
	var p2: Dictionary = boss.get("phase2_def", {})
	boss["phase2_done"] = true; boss["phase_idx"] = 2; boss["phase_lock_t"] = 1.2
	var cl: float = float(p2.get("cleanse_pct", 0.0))
	boss["burn"] = maxi(0, int(boss.burn) - int(floorf(float(boss.burn) * cl)))
	boss["poison"] = maxi(0, int(boss.poison) - int(floorf(float(boss.poison) * cl)))
	add_boss_shield(float(p2.get("shield", 0.0)))
	for s in boss.skills:
		if float(s.get("damage", 0.0)) > 0.0: s["live_dmg"] = float(s.get("live_dmg", 0.0)) + float(p2.get("dmg_boost", 0.0))
	if p2.has("danger_cols"): boss["danger_cols"] = (p2.danger_cols as Array).duplicate()
	var banner: String = str(p2.get("banner", "首领进入二阶段！"))
	emit_fx({"kind": "big", "text": banner, "color": Color("#E11D48")})
	log_event(str(boss.name), str(boss.name), "PHASE2", banner)
func _hero_by_row(r: int) -> Dictionary: return heroes[r] if r >= 0 and r < heroes.size() else {}
func emit_fx(ev: Dictionary) -> void: fx_queue.append(ev)
func pop_fx() -> Array[Dictionary]:
	var out: Array[Dictionary] = []; out.assign(fx_queue); fx_queue.clear(); return out
func log_event(actor: String, target: String, event_type: String, summary: String) -> void: combat_log.append({"time": time, "actor": actor, "target": target, "event_type": event_type, "summary": summary})
func deal_boss_damage(hero: Dictionary, raw_dmg: float, item: Dictionary, label: String, is_crit: bool = false) -> int:
	if raw_dmg <= 0.0 or float(boss.hp) <= 0.0: return 0
	var mult: float = 1.0
	if float(boss.exposed_t) > 0.0: mult *= 1.35
	var dmg: int = int(floorf(raw_dmg * mult + 1e-9))
	if boss_has_talent("bt_carapace"):
		var cap: float = float(boss.max_hp) * 0.06
		if float(dmg) > cap: dmg = int(floorf(cap + (float(dmg) - cap) * 0.5))
	emit_fx({"kind": "dmg_num", "target": "boss", "val": dmg, "color": GOLD if is_crit else YELLOW, "crit": is_crit})
	_hit_boss(float(dmg))
	if not hero.is_empty(): hero["dmg_done"] = int(hero.get("dmg_done", 0)) + dmg
	return dmg
func _hit_boss(amount: float) -> void:
	var a: float = minf(float(boss.shield), amount)
	boss["shield"] = float(boss.shield) - a; _apply_boss_hp_loss(amount - a)
func deal_hero_damage(hero: Dictionary, raw_dmg: float, actor_name: String, skill_name: String, is_execute: bool = false) -> int:
	if hero.is_empty() or bool(hero.get("downed", false)) or raw_dmg <= 0.0: return 0
	var mult: float = (1.0 + 0.25 * float(hero.vuln_stacks)) * (1.0 + 0.2 * float(boss.enrage_stacks))
	if hero_has_skill(hero, "skill_iron_faith"):
		mult *= 1.0 - float(D.SKILLS["skill_iron_faith"]["dmg_red"])
	mult *= 1.0 - minf(0.5, E.bastion_reduction(self, hero))
	var dmg: int = int(floorf(raw_dmg * mult + 1e-9))
	var absorbed: float = minf(float(hero.shield), float(dmg))
	var hp_loss: float = maxf(0.0, float(dmg) - absorbed)
	if boss_has_talent("bt_shield_crusher") and float(hero.shield) > float(hero.max_hp) * 0.8:
		absorbed = minf(float(hero.shield), float(dmg) * 2.0); hp_loss = maxf(0.0, float(dmg) - absorbed * 0.5)
	hero["shield"] = float(hero.shield) - absorbed; hero["tank_absorbed"] = int(hero.tank_absorbed) + int(absorbed)
	hero["hp"] = maxf(0.0, float(hero.hp) - hp_loss); hero["hit_flash"] = 0.25
	emit_fx({"kind": "dmg_num", "target": "hero", "row": int(hero.row), "val": dmg, "shield": int(absorbed), "is_exec": is_execute})
	E.on_hero_attacked(self, hero)
	if float(hero.hp) <= 0.0 and not bool(hero.downed):
		hero["downed"] = true
		log_event(actor_name, str(hero.name), "FATAL_HIT", "%s「%s」击杀 %s：%d 伤害（易伤 %d 层）%s" % [actor_name, skill_name, str(hero.name), dmg, int(hero.vuln_stacks), "（处决）" if is_execute else ""])
		combat_log.back()["damage"] = dmg; combat_log.back()["vuln_stacks"] = int(hero.vuln_stacks); _check_wipe()
	_check_first_aid(hero)
	if hero_has_skill(hero, "skill_iron_faith") and not bool(hero.get("downed", false)):
		hero["iron_hits"] = int(hero.get("iron_hits", 0)) + 1
		if int(hero.iron_hits) >= int(D.SKILLS["skill_iron_faith"]["hit_count"]):
			hero["iron_hits"] = 0
			heal_hero(hero, float(D.SKILLS["skill_iron_faith"]["heal"]), hero)
	return dmg
func _check_first_aid(hero: Dictionary) -> void:
	if not hero_has_skill(hero, "skill_first_aid") or bool(hero.get("downed", false)) or bool(hero.get("first_aid_used", false)): return
	if float(hero.get("hp", 0.0)) >= float(hero.get("max_hp", 1.0)) * float(D.SKILLS["skill_first_aid"]["hp_pct"]): return
	hero["first_aid_used"] = true
	var n: int = int(D.SKILLS["skill_first_aid"]["cleanse"])
	hero["burn"] = maxi(0, int(hero.get("burn", 0)) - n); hero["poison"] = maxi(0, int(hero.get("poison", 0)) - n)
	add_hero_shield(hero, float(D.SKILLS["skill_first_aid"]["shield"]))
func _check_wipe() -> void:
	if result != "": return
	for h in heroes: if not bool(h.downed): return
	result = "wipe"
func add_hero_shield(hero: Dictionary, amount: float) -> void:
	if hero.is_empty() or bool(hero.get("downed", false)) or amount <= 0.0: return
	hero["shield"] = float(hero.get("shield", 0.0)) + amount
	if hero_has_skill(hero, "skill_thorn_aura"):
		var td: int = int(floorf(amount * float(D.SKILLS["skill_thorn_aura"]["shield_dmg_pct"])))
		if td > 0: deal_boss_damage(hero, float(td), {}, "荆棘护体")
func heal_hero(hero: Dictionary, amount: float, source_hero: Dictionary) -> void:
	if hero.is_empty() or bool(hero.get("downed", false)) or amount <= 0.0: return
	var eff: float = minf(amount, float(hero.get("max_hp", 0.0)) - float(hero.get("hp", 0.0)))
	if eff <= 0.0: return
	hero["hp"] = float(hero.get("hp", 0.0)) + eff; hero["burn"] = maxi(0, int(hero.get("burn", 0)) - 1); hero["poison"] = maxi(0, int(hero.get("poison", 0)) - 1)
	if not source_hero.is_empty(): source_hero["heal_done"] = int(source_hero.get("heal_done", 0)) + int(roundf(eff))
	emit_fx({"kind": "heal_num", "row": int(hero.row), "val": int(roundf(eff))})
func dispel_hero(hero: Dictionary, n: int) -> void:
	if hero.is_empty(): return
	hero["burn"] = maxi(0, int(hero.get("burn", 0)) - maxi(0, n)); hero["poison"] = maxi(0, int(hero.get("poison", 0)) - maxi(0, n))
	for it in items: if int(it.row) == int(hero.get("row", -1)) and float(it.freeze_t) > 0.0: it["freeze_t"] = 0.0; break
func add_hero_vuln(hero: Dictionary, stacks: int) -> void:
	if hero.is_empty(): return
	hero["vuln_stacks"] = int(hero.get("vuln_stacks", 0)) + stacks; hero["vuln_t"] = D.VULN_DURATION
func charge_item(target: Dictionary, sec: float, from_item: Dictionary) -> void:
	if target.is_empty(): return
	if float(target.get("freeze_t", 0.0)) > 0.0: emit_fx({"kind": "text", "row": int(target.get("row", 0)), "col": int(target.get("col", 0)), "text": "已冻结"}); return
	target["current_cd"] = float(target.get("current_cd", 0.0)) + sec
	var src_h: Dictionary = _hero_by_row(int(from_item.get("row", -1)))
	var xrow: bool = not from_item.is_empty() and int(from_item.get("row", -1)) != int(target.get("row", 0))
	if xrow and hero_has_skill(src_h, "skill_resonance_amp"):
		target["current_cd"] = float(target.current_cd) + float(D.SKILLS["skill_resonance_amp"]["charge_bonus"])
	if not from_item.is_empty() and str(target.get("item_id", "")) == "item_core_cleave_axe" and int(from_item.get("row", -1)) == int(target.get("row", 0)) - 1:
		target["charge_bonus"] = int(target.get("charge_bonus", 0)) + 1
		target["live_dmg"] = float(target.get("live_dmg", 0.0)) + 12.0
		for a in get_adjacent_items(target, "DOWN"): haste_item(a, 1.5, target)
	_link_fx(from_item, target, BLUE, sec)
func _link_fx(from_item: Dictionary, target: Dictionary, color: Color, sec: float) -> void:
	var fr: int = int(from_item.get("row", -1))
	if fr >= 0 and fr < heroes.size(): heroes[fr]["link_triggers"] = int(heroes[fr].get("link_triggers", 0)) + 1
	emit_fx({"kind": "beam", "from_row": fr, "from_col": int(from_item.get("col", 0)), "to_row": int(target.get("row", 0)), "to_col": int(target.get("col", 0)), "color": color, "sec": sec})
	if not from_item.is_empty() and fr != int(target.get("row", 0)):
		_vert_links += 1
		var sh: Dictionary = _hero_by_row(fr)
		if hero_has_skill(sh, "skill_link_charge"):
			sh["link_cnt"] = int(sh.get("link_cnt", 0)) + 1
			if int(sh.link_cnt) >= int(D.SKILLS["skill_link_charge"]["trigger_count"]):
				sh["link_cnt"] = int(sh.link_cnt) - int(D.SKILLS["skill_link_charge"]["trigger_count"])
				_charge_hero_cd(sh, float(D.SKILLS["skill_link_charge"]["charge"]), 1)
func _charge_hero_cd(hero: Dictionary, sec: float, count: int = 0) -> void:
	var pool: Array[Dictionary] = []
	for it in items:
		if int(it.row) != int(hero.get("row", -1)) or float(it.get("freeze_t", 0.0)) > 0.0: continue
		if str(D.ITEMS[it.item_id].trigger_mode) == "CD" and float(it.get("current_cd", 0.0)) < _eff_cd(it) - 1e-9: pool.append(it)
	while count > 0 and not pool.is_empty():
		var idx: int = rng.randi_range(0, pool.size() - 1)
		pool[idx]["current_cd"] = float(pool[idx].get("current_cd", 0.0)) + sec
		pool.remove_at(idx); count -= 1
func _charge_team_cd(sec: float, count: int = 0) -> void:
	var pool: Array[Dictionary] = []
	for it in items:
		var def: Dictionary = D.ITEMS[it.item_id]
		if str(def.trigger_mode) == "CD" and float(it.get("freeze_t", 0.0)) <= 0.0: pool.append(it)
	if count <= 0:
		for it in pool: it["current_cd"] = float(it.get("current_cd", 0.0)) + sec
		return
	while count > 0 and not pool.is_empty():
		var idx: int = rng.randi_range(0, pool.size() - 1)
		var it: Dictionary = pool[idx]
		it["current_cd"] = float(it.get("current_cd", 0.0)) + sec
		pool.remove_at(idx); count -= 1
func haste_item(target: Dictionary, sec: float, from_item: Dictionary) -> void:
	if target.is_empty(): return
	target["haste_t"] = maxf(float(target.get("haste_t", 0.0)), sec)
	_link_fx(from_item, target, YELLOW, sec)
func apply_boss_freeze(slot: Dictionary, sec: float) -> void:
	if slot.is_empty() or sec <= 0.0: return
	if bool(slot.get("is_ultimate", false)):
		if not bool(slot.get("casting", false)): return
		slot["freeze_accum_ult"] = float(slot.get("freeze_accum_ult", 0.0)) + sec
		while float(slot.freeze_accum_ult) >= 1.5 - 1e-9 and bool(slot.casting): slot["freeze_accum_ult"] = float(slot.freeze_accum_ult) - 1.5; apply_boss_interrupt(1, "冻结")
		return
	if float(slot.get("thaw_immunity_t", 0.0)) > 0.0: return
	slot["freeze_t"] = maxf(float(slot.get("freeze_t", 0.0)), sec)
	if boss_has_talent("bt_adapt"): boss["adapt_stacks"] = mini(6, int(boss.adapt_stacks) + 1)
func apply_boss_interrupt(pips: int, actor_name: String, actor_hero: Dictionary = {}) -> bool:
	if pips <= 0: return false
	for s in boss.skills:
		if not bool(s.is_ultimate) or not bool(s.casting): continue
		var left: int = maxi(0, int(s.break_pips) - pips); s["break_pips"] = left
		emit_fx({"kind": "pip_break", "skill": str(s.id), "left": left, "pips": pips})
		if left > 0: return false
		s["casting"] = false; s["cast_rem"] = 0.0; s["current_cd"] = 0.0; s["freeze_accum_ult"] = 0.0; boss["exposed_t"] = D.EXPOSED_DURATION
		if boss_has_talent("bt_adapt"): boss["adapt_stacks"] = mini(6, int(boss.adapt_stacks) + 1)
		emit_fx({"kind": "boss_exposed", "skill": str(s.id), "name": str(s.name), "sec": D.EXPOSED_DURATION})
		log_event(actor_name, str(boss.name), "BOSS_BROKEN", "%s 打断 %s 的「%s」，首领破绽 %.1f 秒" % [actor_name, str(boss.name), str(s.name), D.EXPOSED_DURATION])
		if not actor_hero.is_empty() and hero_has_skill(actor_hero, "skill_breaker_pro"):
			var pd: int = int(floorf(float(boss.max_hp) * float(D.SKILLS["skill_breaker_pro"]["boss_dmg_pct"])))
			if pd > 0: deal_boss_damage(actor_hero, float(pd), {}, "破招专家")
			_charge_hero_cd(actor_hero, float(D.SKILLS["skill_breaker_pro"]["self_charge"]))
		return true
	return false
func pick_boss_slot(prefer_ult_casting: bool, normal_only: bool) -> Dictionary:
	var pool: Array[Dictionary] = []
	for s in boss.skills:
		if prefer_ult_casting and bool(s.is_ultimate) and bool(s.casting): return s
		if not (normal_only and bool(s.is_ultimate)): pool.append(s)
	return {} if pool.is_empty() else pool[rng.randi_range(0, pool.size() - 1)]
func freeze_hero_col(col: int, sec: float) -> void:
	for it in items: if int(it.col) <= col and col < int(it.col) + int(it.size): it["freeze_t"] = maxf(float(it.freeze_t), sec)
func freeze_random_item_in_row(row: int, sec: float) -> void:
	var pool: Array[Dictionary] = []
	for it in items: if int(it.row) == row: pool.append(it)
	if pool.is_empty(): return
	var t: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]; t["freeze_t"] = maxf(float(t.freeze_t), sec)
func start_combat() -> void:
	if in_combat: return
	in_combat = true
	var sec: float = float(D.SKILLS["skill_swift_start"]["duration"])
	for it in items:
		if hero_has_skill(_hero_by_row(int(it.row)), "skill_swift_start"): it["haste_t"] = maxf(float(it.get("haste_t", 0.0)), sec)
func run_until_end(max_sec: float = 60.0) -> String:
	start_combat()
	for i in int(roundf(max_sec / D.FIXED_DT)):
		if result != "": break
		step()
	return result
func step(dt: float = D.FIXED_DT) -> void:
	if result != "" or dt <= 0.0: return
	time += dt
	while _beats < int(floorf(time + 1e-9)):
		_beats += 1; _heartbeat()
		if result != "": return
	var ns: int = 0 if time + 1e-9 < D.ENRAGE_TIME else 1 + int(floorf((time - D.ENRAGE_TIME + 1e-9) / D.ENRAGE_STEP))
	if int(boss.enrage_stacks) == 0 and ns > 0: emit_fx({"kind": "enrage"})
	boss["enrage_stacks"] = ns
	if boss_has_talent("bt_void_veil"):
		boss["void_veil_t"] = float(boss.void_veil_t) + dt
		if float(boss.void_veil_t) >= 6.0:
			boss["void_veil_t"] = float(boss.void_veil_t) - 6.0; add_boss_shield(float(boss.max_hp) * 0.05)
	_decrement(dt)
	_progress_items(dt)
	if result != "": return
	if float(boss.exposed_t) <= 0.0 and float(boss.phase_lock_t) <= 0.0: _progress_boss(dt)
func _heartbeat() -> void:
	for h in heroes:
		if bool(h.downed): continue
		var b: int = int(h.burn)
		if b > 0:
			h["burn"] = b - 1
			_hp_absorb(h, float(int(floorf(b * 0.5)) if float(h.shield) > 0.0 else b))
		if bool(h.downed): continue
		var p: int = int(h.poison)
		if p > 0: _raw_hp_loss(h, float(p))
		if bool(h.downed): continue
		var g: int = int(h.regen)
		if g > 0: h["hp"] = minf(float(h.max_hp), float(h.hp) + g)
	var bb: int = int(boss.burn); var bp: int = int(boss.poison)
	var dot_red: float = 0.65 if boss_has_talent("bt_void_veil") and float(boss.shield) > 0.0 else 1.0
	if bb > 0 and result == "":
		var bd: int = int(floorf(bb * 0.5)) if float(boss.shield) > 0.0 else bb
		boss["burn"] = bb - 1; _hit_boss(float(bd) * dot_red)
	if bp > 0 and result == "":
		var pd: int = int(floorf(float(bp) * dot_red))
		_apply_boss_hp_loss(float(pd))
	if result != "": return
	var tot: int = int(boss.burn) + int(boss.poison)
	if boss_has_talent("bt_toxic_skin") and tot >= 40:
		boss["hp"] = minf(float(boss.max_hp), float(boss.hp) + float(boss.max_hp) * 0.02)
		boss["burn"] = maxi(0, int(boss.burn) - int(ceilf(float(boss.burn) * 0.15)))
		boss["poison"] = maxi(0, int(boss.poison) - int(ceilf(float(boss.poison) * 0.15)))
	if int(boss.get("regen", 0)) > 0: boss["hp"] = minf(float(boss.max_hp), float(boss.hp) + float(boss.regen))
func _hp_absorb(hero: Dictionary, dmg: float) -> void:
	var a: float = minf(float(hero.shield), dmg)
	hero["shield"] = float(hero.shield) - a; hero["tank_absorbed"] = int(hero.tank_absorbed) + int(a)
	_raw_hp_loss(hero, dmg - a)
func _raw_hp_loss(hero: Dictionary, dmg: float) -> void:
	hero["hp"] = maxf(0.0, float(hero.hp) - dmg)
	if float(hero.hp) <= 0.0 and not bool(hero.downed): hero["downed"] = true; _check_wipe()
	_check_first_aid(hero)
func _progress_items(dt: float) -> void:
	for it in items:
		var h: Dictionary = heroes[int(it.row)]; var def: Dictionary = D.ITEMS[it.item_id]
		if bool(h.downed) or float(it.freeze_t) > 0.0 or str(def.trigger_mode) == "PASSIVE": continue
		it["current_cd"] = float(it.current_cd) + dt * (2.0 if float(it.haste_t) > 0.0 else 1.0) * (0.5 if float(it.get("slow_t", 0.0)) > 0.0 else 1.0)
		if float(it.trigger_lock) > 0.0: continue
		var mode: String = str(def.trigger_mode)
		var need: float = _eff_cd(it) if mode == "CD" else float(def.internal_cd)
		if mode == "CONDITION" and float(it.current_cd) >= need - 1e-9 and E.eval_condition(self, it): _trigger(it, h)
		elif mode == "CD" and float(it.current_cd) >= need - 1e-9: _trigger(it, h)
		if result != "": return
func _eff_cd(it: Dictionary) -> float:
	var cd: float = D.effective_cd(str(it.item_id), int(it.get("tier", 0)))
	if hero_has_skill(_hero_by_row(int(it.get("row", -1))), "skill_fast_hands"):
		cd = maxf(1.0, cd * (1.0 - float(D.SKILLS["skill_fast_hands"]["cd_red"])))
	return cd
func _trigger(item: Dictionary, hero: Dictionary) -> void:
	var def: Dictionary = D.ITEMS[item.item_id]
	var mode: String = str(def.trigger_mode)
	item["current_cd"] = maxf(0.0, float(item.current_cd) - _eff_cd(item)) if mode == "CD" else 0.0
	item["flash_t"] = 0.25; item["trigger_count"] = int(item.get("trigger_count", 0)) + 1
	item["trigger_lock"] = D.TRIGGER_MIN_GAP; E.execute_item(self, item, hero); E.on_item_triggered(self, item)
func _progress_boss(dt: float) -> void:
	for s in boss.skills:
		if bool(s.is_ultimate):
			if bool(s.casting):
				s["cast_rem"] = float(s.cast_rem) - dt
				if float(s.cast_rem) > 1e-9: continue
				s["cast_rem"] = 0.0; s["casting"] = false; s["current_cd"] = 0.0; s["break_pips"] = 0; s["freeze_accum_ult"] = 0.0
				E.execute_boss_skill(self, s)
				if result != "": return
			else:
				s["current_cd"] = float(s.current_cd) + dt
				if float(s.current_cd) >= float(s.cooldown) - 1e-9: s["current_cd"] = float(s.cooldown); s["casting"] = true; s["cast_rem"] = float(s.cast_time); s["break_pips"] = int(s.shield_break); s["freeze_accum_ult"] = 0.0; emit_fx({"kind": "boss_cast", "skill": str(s.name)})
		elif str(s.get("trigger_mode", "CD")) == "RESPONSE":
			if bool(s.freeze_t <= 0.0):
				s["current_cd"] = minf(float(s.get("internal_cd", 6.0)), float(s.current_cd) + dt * boss_speed_mult(s))
				if float(s.current_cd) >= float(s.get("internal_cd", 6.0)) - 1e-9 and E.eval_boss_response(self, s):
					s["current_cd"] = 0.0; s["flash_t"] = 0.35
					E.execute_boss_response(self, s)
					if result != "": return
		elif float(s.freeze_t) <= 0.0:
			s["current_cd"] = float(s.current_cd) + dt * boss_speed_mult(s)
			if float(s.current_cd) >= float(s.cooldown) - 1e-9:
				s["current_cd"] = float(s.current_cd) - float(s.cooldown); s["flash_t"] = 0.3
				E.execute_boss_skill(self, s)
				if result != "": return
func _dec(v: float, dt: float) -> float: return 0.0 if v <= dt + 1e-9 else v - dt
func _decrement(dt: float) -> void:
	for h in heroes:
		h["hit_flash"] = _dec(float(h.hit_flash), dt); h["taunt_t"] = _dec(float(h.taunt_t), dt)
		if float(h.vuln_t) > 0.0:
			h["vuln_t"] = _dec(float(h.vuln_t), dt)
			if float(h.vuln_t) <= 0.0: h["vuln_stacks"] = 0
	for it in items: it["freeze_t"] = _dec(float(it.freeze_t), dt); it["haste_t"] = _dec(float(it.haste_t), dt); it["trigger_lock"] = _dec(float(it.trigger_lock), dt); it["slow_t"] = _dec(float(it.get("slow_t", 0.0)), dt); it["flash_t"] = _dec(float(it.get("flash_t", 0.0)), dt)
	boss["exposed_t"] = _dec(float(boss.exposed_t), dt); boss["phase_lock_t"] = _dec(float(boss.get("phase_lock_t", 0.0)), dt)
	for s in boss.skills:
		s["slow_t"] = _dec(float(s.get("slow_t", 0.0)), dt); s["flash_t"] = _dec(float(s.get("flash_t", 0.0)), dt); s["haste_t"] = _dec(float(s.get("haste_t", 0.0)), dt)
		if bool(s.is_ultimate): continue
		if float(s.freeze_t) > 0.0:
			s["freeze_t"] = _dec(float(s.freeze_t), dt)
			if float(s.freeze_t) <= 0.0: s["thaw_immunity_t"] = D.THAW_IMMUNITY_SEC
		else: s["thaw_immunity_t"] = _dec(float(s.thaw_immunity_t), dt)
