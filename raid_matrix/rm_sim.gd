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
var team_dmg_pct: float = 0.0; var team_crit_add: float = 0.0; var team_dmg_red: float = 0.0
var _aura_caps: Dictionary = {}; var _in_shield_hook: bool = false; var _in_ward: bool = false
var unlocked_cols: Array[int] = []; var relics: Array[String] = []
func setup(boss_idx: int, hero_specs: Array = [], item_specs: Array = [], seed_val: int = 1001, opts: Dictionary = {}) -> void:
	rng.seed = seed_val; time = 0.0; in_combat = false; result = ""; next_uid = 1; _taunt_counter = 0; _beats = 0; _vert_links = 0
	team_dmg_pct = 0.0; team_crit_add = 0.0; team_dmg_red = 0.0; _aura_caps.clear(); _in_shield_hook = false; _in_ward = false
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
		var sk_raw: Array = (h_spec.get("skills", []) as Array).duplicate() if h_spec.get("skills", []) is Array else []
		var lv: int = int(h_spec.get("level", 1))
		var max_hp_bonus: float = float(h_spec.get("max_hp_bonus", 0))
		var mx: float = roundf((float(D.CORES[cref].max_hp) + max_hp_bonus) * hero_hp_mult)
		var pb: Dictionary = (h_spec.get("perm_buffs", {}) as Dictionary).duplicate() if h_spec.get("perm_buffs", {}) is Dictionary else {}
		heroes.append({"row": r, "hero_id": hid, "name": str(spec.get("name", D.HEROES[hid].name)), "hp": mx, "max_hp": mx, "shield": 0.0, "burn": 0, "poison": 0, "regen": 0, "vuln_stacks": 0, "vuln_t": 0.0, "taunt_t": 0.0, "taunt_seq": 0, "downed": false, "hit_flash": 0.0, "dmg_done": 0, "heal_done": 0, "tank_absorbed": 0, "link_triggers": 0, "first_aid_used": false, "iron_hits": 0, "link_cnt": 0, "hard_shell_used": false, "def_grid_used": false, "honing_cnt": 0, "snow_cnt": 0, "toxin_cnt": 0, "disc_cnt": 0, "perm_buffs": pb, "level": lv, "xp": int(h_spec.get("xp", 0)), "skills": sk_raw, "core_id": cref, "role": str(D.CORES[cref].role), "theme_color": D.HEROES[hid].theme_color, "t_cnt": {}})
		if item_specs.is_empty(): place_item(str(D.CORES[cref].core_item_id), r, unlocked_cols[0] if not unlocked_cols.is_empty() else 0)
	for i in item_specs.size():
		var isp: Dictionary = item_specs[i] if item_specs[i] is Dictionary else {"item_id": str(item_specs[i])}
		var iid: String = str(isp.get("item_id", isp.get("id", isp.get("item", ""))))
		if D.ITEMS.has(iid):
			var ir: int = int(isp.get("row", i % D.ROWS))
			place_item(iid, ir, int(isp.get("col", _free_col(ir, int(D.ITEMS[iid].size)))), str(isp.get("condition", "")), int(isp.get("tier", -1)), str(isp.get("enchant", "")))
func add_team_buff(kind: String, delta: float, cap_key: String, max_stacks: int) -> bool:
	if delta <= 0.0: return false
	var cur: int = int(_aura_caps.get(cap_key, 0))
	if max_stacks > 0 and cur >= max_stacks: return false
	_aura_caps[cap_key] = cur + 1
	match kind:
		"dmg_pct": team_dmg_pct = minf(1.5, team_dmg_pct + delta)
		"crit": team_crit_add = minf(0.6, team_crit_add + delta)
		"dmg_red": team_dmg_red = minf(0.45, team_dmg_red + delta)
	return true
func haste_team_all(sec: float) -> void:
	for it in items:
		var h: Dictionary = _hero_by_row(int(it.get("row", -1)))
		if h.is_empty() or bool(h.get("downed", false)) or str(D.ITEMS[it.item_id].trigger_mode) == "PASSIVE": continue
		it["haste_t"] = maxf(float(it.get("haste_t", 0.0)), sec)
func can_place(row: int, col: int, size: int, ignore_uid: int = -1) -> bool:
	if row < 0 or row >= D.ROWS or col < 0 or size <= 0 or col + size > D.MAX_SLOTS: return false
	for c in range(col, col + size): if not unlocked_cols.has(c): return false
	for it in items: if int(it.uid) != ignore_uid and int(it.row) == row and col < int(it.col) + int(it.size) and int(it.col) < col + size: return false
	return true
func _free_col(row: int, size: int) -> int:
	for c in D.MAX_SLOTS - size + 1: if can_place(row, c, size): return c
	return -1
func _apply_perm_buffs(it: Dictionary) -> void:
	var pb: Dictionary = _hero_by_row(int(it.get("row", -1))).get("perm_buffs", {}) as Dictionary
	if pb.is_empty(): return
	var iid: String = str(it.get("item_id", ""))
	if E.item_has_native_dmg(iid): it["live_dmg"] = float(it.get("live_dmg", 0.0)) + float(pb.get("dmg", 0.0))
	if E.item_has_native_shield(iid): it["live_shield"] = float(it.get("live_shield", 0.0)) + float(pb.get("shield", 0.0))
	if E.item_has_native_heal(iid): it["live_heal"] = float(it.get("live_heal", 0.0)) + float(pb.get("heal", 0.0))
	if E.item_has_native_crit(iid): it["live_crit"] = float(it.get("live_crit", 0.0)) + float(pb.get("crit", 0.0))
func place_item(item_id: String, row: int, col: int, condition: String = "", tier: int = -1, enchant: String = "") -> int:
	if not D.ITEMS.has(item_id) or not can_place(row, col, int(D.ITEMS[item_id].size)): return -1
	var def: Dictionary = D.ITEMS[item_id]
	var t: int = int(def.get("min_tier", 0)) if tier < 0 else tier
	var am: int = int(def.get("ammo_max", 0))
	var it: Dictionary = {"uid": next_uid, "item_id": item_id, "row": row, "col": col, "size": int(def.size), "condition": condition if condition != "" else str(def.default_condition), "tier": t, "enchant": enchant if D.ENCHANTS.has(enchant) else "", "ammo_max": am, "ammo": am, "charge_bonus": 0, "vamp_bonus": 0, "hit_counter": 0, "bastion_hits": 0, "arcane_stacks": 0, "freeze_t": 0.0, "used_once": false, "haste_t": 0.0, "trigger_lock": 0.0, "slow_t": 0.0, "flash_t": 0.0, "trigger_count": 0, "shiny_uses": 0, "last_trig_t": -99.0, "multicast_uses": 0, "proc_cnt": 0, "buff_cnt": 0, "total_dmg": 0, "total_heal": 0, "total_shield": 0, "live_dmg": 0.0, "live_shield": 0.0, "live_heal": 0.0, "live_burn": 0, "live_poison": 0, "live_regen": 0, "live_crit": 0.0, "current_cd": float(def.internal_cd) if str(def.trigger_mode) == "CONDITION" else 0.0}
	next_uid += 1; items.append(it); _apply_perm_buffs(it)
	return int(it.uid)
func swap_rows(r1: int, r2: int) -> bool:
	if in_combat or r1 == r2 or r1 < 0 or r2 < 0 or r1 >= D.ROWS or r2 >= D.ROWS: return false
	var tmp: Dictionary = heroes[r1]; heroes[r1] = heroes[r2]; heroes[r2] = tmp; heroes[r1]["row"] = r1; heroes[r2]["row"] = r2
	for it in items: it["row"] = r2 if int(it.row) == r1 else (r1 if int(it.row) == r2 else int(it.row))
	return true
func get_adjacent_items(item: Dictionary, dir: String) -> Array[Dictionary]:
	return adjacent_in(items, item, dir)

static func adjacent_in(board: Array, item: Dictionary, dir: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if item.is_empty(): return out
	var r: int = int(item.get("row", -1)); var c: int = int(item.get("col", 0)); var s: int = int(item.get("size", 1))
	for it in board:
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
## 个人天赋解析：旧字符串数组视为银阶（1）；新字典数组按 tier；未拥有返回 -1。
func hero_skill_tier(hero: Dictionary, sid: String) -> int:
	for e in (hero.get("skills", []) as Array):
		if e is Dictionary:
			var id: String = str(e.get("id", e.get("skill_id", e.get("sid", ""))))
			if id == sid: return clampi(int(e.get("tier", 1)), 0, 3)
		elif str(e) == sid: return 1
	return -1
func hero_has_skill(hero: Dictionary, sid: String) -> bool: return hero_skill_tier(hero, sid) >= 0
## 个人天赋每场计数（t_cnt）：_cap 有上限自增，_tick 每 N 次返回 true。
func _cap(hero: Dictionary, key: String, limit: int) -> bool:
	if hero.is_empty(): return false
	if not hero.has("t_cnt"): hero["t_cnt"] = {}
	var c: Dictionary = hero["t_cnt"]
	if int(c.get(key, 0)) >= limit: return false
	c[key] = int(c.get(key, 0)) + 1
	return true
func _tick(hero: Dictionary, key: String, every: int) -> bool:
	if hero.is_empty(): return false
	if not hero.has("t_cnt"): hero["t_cnt"] = {}
	var c: Dictionary = hero["t_cnt"]
	c[key] = int(c.get(key, 0)) + 1
	return int(c[key]) % every == 0
func boss_has_talent(tid: String) -> bool: return (boss.get("talents", []) as Array).has(tid)
func add_boss_shield(amount: float) -> void:
	if amount <= 0.0: return
	boss["shield"] = float(boss.get("shield", 0.0)) + amount
	if not boss_has_talent("bt_frost_heart"): return
	var pool: Array[Dictionary] = []
	for it in items:
		if float(it.get("freeze_t", 0.0)) <= 0.0 and str(D.ITEMS[it.item_id].trigger_mode) != "PASSIVE" and not bool(heroes[int(it.row)].downed) and str(it.get("enchant", "")) != "radiant": pool.append(it)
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
	if not hero.is_empty():
		var ap_t: int = hero_skill_tier(hero, "skill_armor_pierce")
		if ap_t >= 0 and float(boss.exposed_t) > 0.0: mult *= 1.0 + D.skill_val("skill_armor_pierce", ap_t, "v1")
		var ei_t: int = hero_skill_tier(hero, "skill_execute_instinct")
		if ei_t >= 0 and float(boss.hp) < float(boss.max_hp) * 0.4: mult *= 1.0 + D.skill_val("skill_execute_instinct", ei_t, "v1")
		var fs_t: int = hero_skill_tier(hero, "skill_tank_frost_shatter")
		if fs_t >= 0 and float(hero.get("shield", 0.0)) >= 250.0: mult *= 1.0 + D.skill_val("skill_tank_frost_shatter", fs_t, "v1")
		var af_t: int = hero_skill_tier(hero, "skill_melee_ammo_frenzy")
		if af_t >= 0 and not item.is_empty() and int(item.get("ammo_max", 0)) > 0: mult *= 1.0 + D.skill_val("skill_melee_ammo_frenzy", af_t, "v1")
		var ci_t: int = hero_skill_tier(hero, "skill_caster_inferno")
		if ci_t >= 0 and not item.is_empty() and str(D.ITEMS.get(str(item.get("item_id", "")), {}).get("category", "")) == "SPELL": mult *= 1.0 + D.skill_val("skill_caster_inferno", ci_t, "v1")
		var tc_t: int = hero_skill_tier(hero, "skill_caster_toxic_catalyst")
		if tc_t >= 0 and int(boss.get("burn", 0)) > 0 and int(boss.get("poison", 0)) > 0: mult *= 1.0 + D.skill_val("skill_caster_toxic_catalyst", tc_t, "v1")
	mult *= 1.0 + team_dmg_pct
	var dmg: int = int(floorf(raw_dmg * mult + 1e-9))
	if boss_has_talent("bt_carapace"):
		var cap: float = float(boss.max_hp) * 0.06
		if float(dmg) > cap: dmg = int(floorf(cap + (float(dmg) - cap) * 0.5))
	emit_fx({"kind": "dmg_num", "target": "boss", "val": dmg, "color": GOLD if is_crit else YELLOW, "crit": is_crit})
	_hit_boss(float(dmg))
	if not item.is_empty(): item["total_dmg"] = int(item.get("total_dmg", 0)) + dmg
	if not hero.is_empty(): hero["dmg_done"] = int(hero.get("dmg_done", 0)) + dmg
	# 炽光净焰：只由带技能来源的直接伤害触发（被动结算传空 item，天然避免递归）。
	if not item.is_empty() and not hero.is_empty():
		var rb_t: int = hero_skill_tier(hero, "skill_healer_radiant_burn")
		if rb_t >= 0 and _cap(hero, "rburn", 6):
			E.boss_dot(self, hero, "burn", int(roundf(D.skill_val("skill_healer_radiant_burn", rb_t, "v1"))))
	return dmg
func _hit_boss(amount: float) -> void:
	var a: float = minf(float(boss.shield), amount)
	boss["shield"] = float(boss.shield) - a; _apply_boss_hp_loss(amount - a)
func deal_hero_damage(hero: Dictionary, raw_dmg: float, actor_name: String, skill_name: String, is_execute: bool = false) -> int:
	if hero.is_empty() or bool(hero.get("downed", false)) or raw_dmg <= 0.0: return 0
	var mult: float = (1.0 + 0.25 * float(hero.vuln_stacks)) * (1.0 + 0.2 * float(boss.enrage_stacks))
	var faith_t: int = hero_skill_tier(hero, "skill_iron_faith")
	if faith_t >= 0:
		mult *= 1.0 - D.skill_val("skill_iron_faith", faith_t, "v1")
	var tg_t: int = hero_skill_tier(hero, "skill_tank_taunt_guard")
	if tg_t >= 0 and float(hero.get("taunt_t", 0.0)) > 0.0: mult *= 1.0 - D.skill_val("skill_tank_taunt_guard", tg_t, "v1")
	mult *= 1.0 - minf(0.55, E.bastion_reduction(self, hero) + team_dmg_red)
	var dmg: int = int(floorf(raw_dmg * mult + 1e-9))
	var absorbed: float = minf(float(hero.shield), float(dmg))
	var hp_loss: float = maxf(0.0, float(dmg) - absorbed)
	if boss_has_talent("bt_shield_crusher") and float(hero.shield) > float(hero.max_hp) * 0.8:
		absorbed = minf(float(hero.shield), float(dmg) * 2.0); hp_loss = maxf(0.0, float(dmg) - absorbed * 0.5)
	hero["shield"] = float(hero.shield) - absorbed; hero["tank_absorbed"] = int(hero.tank_absorbed) + int(absorbed)
	hero["hp"] = maxf(0.0, float(hero.hp) - hp_loss); hero["hit_flash"] = 0.25
	emit_fx({"kind": "dmg_num", "target": "hero", "row": int(hero.row), "val": hp_loss, "shield": int(absorbed), "is_exec": is_execute})
	E.on_hero_attacked(self, hero)
	if float(hero.hp) <= 0.0 and not bool(hero.downed):
		hero["downed"] = true
		log_event(actor_name, str(hero.name), "FATAL_HIT", "%s「%s」击杀 %s：%d 伤害（易伤 %d 层）%s" % [actor_name, skill_name, str(hero.name), dmg, int(hero.vuln_stacks), "（处决）" if is_execute else ""])
		combat_log.back()["damage"] = dmg; combat_log.back()["vuln_stacks"] = int(hero.vuln_stacks); _check_wipe()
	if not bool(hero.get("downed", false)):
		var cs_t: int = hero_skill_tier(hero, "skill_tank_counter_slam")
		if cs_t >= 0 and _tick(hero, "cslam", 2):
			deal_boss_damage(hero, D.skill_val("skill_tank_counter_slam", cs_t, "v1"), {}, "盾反重击")
		var fp_t: int = hero_skill_tier(hero, "skill_tank_frontline_pace")
		if fp_t >= 0 and _tick(hero, "fpace", 3):
			_charge_hero_cd(_hero_by_row(int(hero.get("row", -1)) + 1), D.skill_val("skill_tank_frontline_pace", fp_t, "v1"), 1)
	_check_first_aid(hero); _check_second_wind(hero); E.check_hard_shell(self, hero)
	var faith_t2: int = hero_skill_tier(hero, "skill_iron_faith")
	if faith_t2 >= 0 and not bool(hero.get("downed", false)):
		hero["iron_hits"] = int(hero.get("iron_hits", 0)) + 1
		if int(hero.iron_hits) >= int(D.SKILLS["skill_iron_faith"]["hit_count"]):
			hero["iron_hits"] = 0
			heal_hero(hero, D.skill_val("skill_iron_faith", faith_t2, "v2"), hero)
	return dmg
func _check_first_aid(hero: Dictionary) -> void:
	var fa_t: int = hero_skill_tier(hero, "skill_first_aid")
	if fa_t < 0 or bool(hero.get("downed", false)) or bool(hero.get("first_aid_used", false)): return
	if float(hero.get("hp", 0.0)) >= float(hero.get("max_hp", 1.0)) * float(D.SKILLS["skill_first_aid"]["hp_pct"]): return
	hero["first_aid_used"] = true
	var n: int = int(D.skill_val("skill_first_aid", fa_t, "v2"))
	hero["burn"] = maxi(0, int(hero.get("burn", 0)) - n); hero["poison"] = maxi(0, int(hero.get("poison", 0)) - n)
	add_hero_shield(hero, D.skill_val("skill_first_aid", fa_t, "v1"))
func _check_second_wind(hero: Dictionary) -> void:
	var sw_t: int = hero_skill_tier(hero, "skill_second_wind")
	if sw_t < 0 or bool(hero.get("downed", false)): return
	if float(hero.get("hp", 0.0)) >= float(hero.get("max_hp", 1.0)) * float(D.SKILLS["skill_second_wind"]["hp_pct"]): return
	if not _cap(hero, "swind", 1): return
	hero["regen"] = int(hero.get("regen", 0)) + int(roundf(D.skill_val("skill_second_wind", sw_t, "v1")))
func _check_wipe() -> void:
	if result != "": return
	for h in heroes: if not bool(h.downed): return
	result = "wipe"
func add_hero_shield(hero: Dictionary, amount: float, src_item: Dictionary = {}) -> void:
	if hero.is_empty() or bool(hero.get("downed", false)) or amount <= 0.0: return
	var aw_t: int = hero_skill_tier(hero, "skill_tank_aegis_wall")
	if aw_t >= 0: amount *= 1.0 + D.skill_val("skill_tank_aegis_wall", aw_t, "v1")
	hero["shield"] = float(hero.get("shield", 0.0)) + amount
	if not src_item.is_empty(): src_item["total_shield"] = int(src_item.get("total_shield", 0)) + int(roundf(amount))
	var ta_t: int = hero_skill_tier(hero, "skill_thorn_aura")
	if ta_t >= 0:
		var td: int = int(floorf(amount * D.skill_val("skill_thorn_aura", ta_t, "v1")))
		if td > 0: deal_boss_damage(hero, float(td), {}, "荆棘护体")
	if not src_item.is_empty() and not _in_shield_hook:
		_in_shield_hook = true
		E.on_hero_shielded(self, hero, src_item)
		_in_shield_hook = false
func heal_hero(hero: Dictionary, amount: float, source_hero: Dictionary, src_item: Dictionary = {}) -> void:
	if hero.is_empty() or bool(hero.get("downed", false)) or amount <= 0.0: return
	var sg_t: int = hero_skill_tier(source_hero, "skill_healer_spring_grace")
	if sg_t >= 0: amount *= 1.0 + D.skill_val("skill_healer_spring_grace", sg_t, "v1")
	var eff: float = minf(amount, float(hero.get("max_hp", 0.0)) - float(hero.get("hp", 0.0)))
	if eff <= 0.0: return
	hero["hp"] = float(hero.get("hp", 0.0)) + eff; hero["burn"] = maxi(0, int(hero.get("burn", 0)) - 1); hero["poison"] = maxi(0, int(hero.get("poison", 0)) - 1)
	if not src_item.is_empty(): src_item["total_heal"] = int(src_item.get("total_heal", 0)) + int(roundf(eff))
	if not source_hero.is_empty(): source_hero["heal_done"] = int(source_hero.get("heal_done", 0)) + int(roundf(eff))
	emit_fx({"kind": "heal_num", "row": int(hero.row), "val": int(roundf(eff))})
	if not source_hero.is_empty() and source_hero != hero: E.on_hero_healed(self, source_hero)
	if _in_ward: return
	_in_ward = true
	var cw_t: int = hero_skill_tier(hero, "skill_cleanse_ward")
	if cw_t >= 0 and _cap(hero, "ward", 5): add_hero_shield(hero, D.skill_val("skill_cleanse_ward", cw_t, "v1"))
	if not source_hero.is_empty():
		var oh_t: int = hero_skill_tier(source_hero, "skill_healer_overheal_shield")
		if oh_t >= 0: add_hero_shield(hero, amount * D.skill_val("skill_healer_overheal_shield", oh_t, "v1"))
		var hw_t: int = hero_skill_tier(source_hero, "skill_healer_holy_wrath")
		if hw_t >= 0 and _cap(source_hero, "holy", 8):
			deal_boss_damage(source_hero, D.skill_val("skill_healer_holy_wrath", hw_t, "v1"), {}, "圣光惩击")
		var bt_t: int = hero_skill_tier(source_hero, "skill_healer_blessed_tempo")
		if bt_t >= 0 and _cap(source_hero, "bless", 6):
			_charge_hero_cd(hero, D.skill_val("skill_healer_blessed_tempo", bt_t, "v1"), 1)
	_in_ward = false
func dispel_hero(hero: Dictionary, n: int, source_hero: Dictionary = {}) -> void:
	if hero.is_empty(): return
	var had: bool = int(hero.get("burn", 0)) > 0 or int(hero.get("poison", 0)) > 0
	hero["burn"] = maxi(0, int(hero.get("burn", 0)) - maxi(0, n)); hero["poison"] = maxi(0, int(hero.get("poison", 0)) - maxi(0, n))
	for it in items: if int(it.row) == int(hero.get("row", -1)) and float(it.freeze_t) > 0.0: it["freeze_t"] = 0.0; break
	if n <= 0: return
	for it in items:
		if str(it.get("item_id", "")) != "item_nightshade_vial": continue
		var owner_h: Dictionary = _hero_by_row(int(it.get("row", -1)))
		if owner_h.is_empty() or bool(owner_h.get("downed", false)): continue
		for a in get_adjacent_items(it, "DOWN"): charge_item(a, D.tier_val("item_nightshade_vial", "charge", int(it.get("tier", 0)), 0.8), it)
		it["live_poison"] = mini(4, int(it.get("live_poison", 0)) + 1)
	var cw_t: int = hero_skill_tier(hero, "skill_cleanse_ward")
	if had and cw_t >= 0 and _cap(hero, "ward", 5): add_hero_shield(hero, D.skill_val("skill_cleanse_ward", cw_t, "v1"))
	var sh: Dictionary = source_hero if not source_hero.is_empty() else hero
	var hw_t: int = hero_skill_tier(sh, "skill_healer_holy_wrath")
	if hw_t >= 0 and _cap(sh, "holy", 8):
		deal_boss_damage(sh, D.skill_val("skill_healer_holy_wrath", hw_t, "v1"), {}, "圣光惩击")
func add_hero_vuln(hero: Dictionary, stacks: int) -> void:
	if hero.is_empty(): return
	hero["vuln_stacks"] = int(hero.get("vuln_stacks", 0)) + stacks; hero["vuln_t"] = D.VULN_DURATION
func charge_item(target: Dictionary, sec: float, from_item: Dictionary) -> void:
	if target.is_empty(): return
	if float(target.get("freeze_t", 0.0)) > 0.0: emit_fx({"kind": "text", "row": int(target.get("row", 0)), "col": int(target.get("col", 0)), "text": "已冻结"}); return
	target["current_cd"] = float(target.get("current_cd", 0.0)) + sec
	var src_h: Dictionary = _hero_by_row(int(from_item.get("row", -1)))
	var xrow: bool = not from_item.is_empty() and int(from_item.get("row", -1)) != int(target.get("row", 0))
	var ra_t: int = hero_skill_tier(src_h, "skill_resonance_amp")
	if xrow and ra_t >= 0:
		target["current_cd"] = float(target.current_cd) + D.skill_val("skill_resonance_amp", ra_t, "v1")
	if not from_item.is_empty() and str(target.get("item_id", "")) == "item_core_cleave_axe" and int(from_item.get("row", -1)) == int(target.get("row", 0)) - 1:
		target["charge_bonus"] = int(target.get("charge_bonus", 0)) + 1
		target["live_dmg"] = float(target.get("live_dmg", 0.0)) + 12.0
		for a in get_adjacent_items(target, "DOWN"): haste_item(a, E.val_chg(target, 1.5), target)
	if int(target.get("ammo_max", 0)) > 0 and not from_item.is_empty() and int(from_item.get("row", -1)) == int(target.get("row", 0)) - 1:
		reload_item(target, 1, from_item)
	_link_fx(from_item, target, BLUE, sec)
	E.on_item_charged(self, target)
func reload_item(target: Dictionary, amount: int, from_item: Dictionary = {}) -> int:
	if target.is_empty() or amount <= 0: return 0
	var am: int = int(target.get("ammo_max", 0))
	if am <= 0: return 0
	var before: int = int(target.get("ammo", 0)); target["ammo"] = mini(am, before + amount)
	var added: int = int(target.ammo) - before
	if added > 0: emit_fx({"kind": "text", "row": int(target.get("row", 0)), "col": int(target.get("col", 0)), "text": "装填 +%d" % added})
	return added
func _link_fx(from_item: Dictionary, target: Dictionary, color: Color, sec: float) -> void:
	var fr: int = int(from_item.get("row", -1))
	if fr >= 0 and fr < heroes.size(): heroes[fr]["link_triggers"] = int(heroes[fr].get("link_triggers", 0)) + 1
	emit_fx({"kind": "beam", "from_row": fr, "from_col": int(from_item.get("col", 0)), "to_row": int(target.get("row", 0)), "to_col": int(target.get("col", 0)), "color": color, "sec": sec})
	if not from_item.is_empty() and fr != int(target.get("row", 0)):
		_vert_links += 1
		var sh: Dictionary = _hero_by_row(fr)
		var lc_t: int = hero_skill_tier(sh, "skill_link_charge")
		if lc_t >= 0:
			sh["link_cnt"] = int(sh.get("link_cnt", 0)) + 1
			if int(sh.link_cnt) >= int(D.SKILLS["skill_link_charge"]["trigger_count"]):
				sh["link_cnt"] = int(sh.link_cnt) - int(D.SKILLS["skill_link_charge"]["trigger_count"])
				_charge_hero_cd(sh, D.skill_val("skill_link_charge", lc_t, "v1"), 1)
func _charge_hero_cd(hero: Dictionary, sec: float, count: int = 0) -> void:
	var pool: Array[Dictionary] = []
	for it in items:
		if int(it.row) != int(hero.get("row", -1)) or float(it.get("freeze_t", 0.0)) > 0.0: continue
		if str(D.ITEMS[it.item_id].trigger_mode) == "CD" and float(it.get("current_cd", 0.0)) < _eff_cd(it) - 1e-9: pool.append(it)
	if count <= 0:
		for it in pool: it["current_cd"] = float(it.get("current_cd", 0.0)) + sec
		return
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
	var th: Dictionary = _hero_by_row(int(target.get("row", -1)))
	target["haste_t"] = maxf(float(target.get("haste_t", 0.0)), sec)
	var hf_t: int = hero_skill_tier(th, "skill_haste_flow")
	if hf_t >= 0 and _cap(th, "hflow", 6): _charge_hero_cd(th, D.skill_val("skill_haste_flow", hf_t, "v1"), 1)
	_link_fx(from_item, target, YELLOW, sec)
	E.on_item_charged(self, target)
func apply_boss_freeze(slot: Dictionary, sec: float, hero: Dictionary = {}) -> void:
	if slot.is_empty() or sec <= 0.0: return
	if bool(slot.get("is_ultimate", false)):
		if not bool(slot.get("casting", false)): return
		slot["freeze_accum_ult"] = float(slot.get("freeze_accum_ult", 0.0)) + sec
		var actor: String = str(hero.get("name", ""))
		if actor == "": actor = "冻结"
		while float(slot.freeze_accum_ult) >= 1.5 - 1e-9 and bool(slot.casting):
			slot["freeze_accum_ult"] = float(slot.freeze_accum_ult) - 1.5
			if apply_boss_interrupt(1, actor, hero): break
		return
	if float(slot.get("thaw_immunity_t", 0.0)) > 0.0: return
	slot["freeze_t"] = maxf(float(slot.get("freeze_t", 0.0)), sec)
	if boss_has_talent("bt_adapt"): boss["adapt_stacks"] = mini(6, int(boss.adapt_stacks) + 1)
	E.on_boss_frozen(self, slot)
func apply_boss_interrupt(pips: int, actor_name: String, actor_hero: Dictionary = {}) -> bool:
	if pips <= 0: return false
	for s in boss.skills:
		if not bool(s.is_ultimate) or not bool(s.casting): continue
		var left: int = maxi(0, int(s.break_pips) - pips); s["break_pips"] = left
		emit_fx({"kind": "pip_break", "skill": str(s.id), "left": left, "pips": pips})
		if left > 0: return false
		s["casting"] = false; s["cast_rem"] = 0.0; s["current_cd"] = 0.0; s["freeze_accum_ult"] = 0.0; boss["exposed_t"] = D.EXPOSED_DURATION
		if boss_has_talent("bt_adapt"): boss["adapt_stacks"] = mini(6, int(boss.adapt_stacks) + 1)
		emit_fx({"kind": "boss_exposed", "skill": str(s.id), "name": str(s.name), "sec": D.EXPOSED_DURATION, "actor": actor_name})
		log_event(actor_name, str(boss.name), "BOSS_BROKEN", "%s 打断 %s 的「%s」，首领破绽 %.1f 秒" % [actor_name, str(boss.name), str(s.name), D.EXPOSED_DURATION])
		var bp_t: int = hero_skill_tier(actor_hero, "skill_breaker_pro")
		if bp_t >= 0:
			var pd: int = int(floorf(float(boss.max_hp) * D.skill_val("skill_breaker_pro", bp_t, "v1")))
			if pd > 0: deal_boss_damage(actor_hero, float(pd), {}, "破招专家")
			_charge_hero_cd(actor_hero, D.skill_val("skill_breaker_pro", bp_t, "v2"))
		return true
	return false
func pick_boss_slot(prefer_ult_casting: bool, normal_only: bool) -> Dictionary:
	var pool: Array[Dictionary] = []
	for s in boss.skills:
		if prefer_ult_casting and bool(s.is_ultimate) and bool(s.casting): return s
		if not (normal_only and bool(s.is_ultimate)): pool.append(s)
	return {} if pool.is_empty() else pool[rng.randi_range(0, pool.size() - 1)]
func freeze_hero_col(col: int, sec: float) -> void:
	for it in items:
		if not (int(it.col) <= col and col < int(it.col) + int(it.size)): continue
		if str(it.get("enchant", "")) == "radiant":
			emit_fx({"kind": "text", "row": int(it.row), "col": int(it.col), "text": "免疫"}); continue
		it["freeze_t"] = maxf(float(it.freeze_t), sec)
		E.on_item_disciplined(self, _hero_by_row(int(it.row)))
func freeze_random_item_in_row(row: int, sec: float) -> void:
	var pool: Array[Dictionary] = []; var skipped: bool = false
	for it in items:
		if int(it.row) != row: continue
		if str(it.get("enchant", "")) == "radiant": skipped = true; continue
		pool.append(it)
	if pool.is_empty():
		if skipped: emit_fx({"kind": "text", "row": row, "col": 0, "text": "免疫"})
		return
	var t: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]; t["freeze_t"] = maxf(float(t.freeze_t), sec)
	E.on_item_disciplined(self, _hero_by_row(row))
func start_combat() -> void:
	if in_combat: return
	in_combat = true
	for h in heroes:
		var ss_t: int = hero_skill_tier(h, "skill_swift_start")
		if ss_t >= 0:
			var sec: float = D.skill_val("skill_swift_start", ss_t, "v1")
			for it in items:
				if int(it.row) == int(h.row): it["haste_t"] = maxf(float(it.get("haste_t", 0.0)), sec)
		var ht_t: int = hero_skill_tier(h, "skill_herbal_tonic")
		if ht_t >= 0 and not bool(h.get("downed", false)): h["regen"] = int(h.get("regen", 0)) + int(roundf(D.skill_val("skill_herbal_tonic", ht_t, "v1")))
		var vs_t: int = hero_skill_tier(h, "skill_vital_surge")
		if vs_t >= 0: add_hero_shield(h, D.skill_val("skill_vital_surge", vs_t, "v1"))
		var tb_t: int = hero_skill_tier(h, "skill_team_bulwark")
		if tb_t >= 0:
			for a in heroes:
				if not bool(a.downed): add_hero_shield(a, D.skill_val("skill_team_bulwark", tb_t, "v1"))
		var rs_t: int = hero_skill_tier(h, "skill_raid_sync")
		if rs_t >= 0: haste_team_all(D.skill_val("skill_raid_sync", rs_t, "v1"))
		var ba_t: int = hero_skill_tier(h, "skill_tank_bulwark_aura")
		if ba_t >= 0:
			for a in heroes:
				if not bool(a.downed): add_hero_shield(a, D.skill_val("skill_tank_bulwark_aura", ba_t, "v1"))
			haste_team_all(D.skill_val("skill_tank_bulwark_aura", ba_t, "v2"))
		var wc_t: int = hero_skill_tier(h, "skill_melee_warlord_cry")
		if wc_t >= 0:
			add_team_buff("dmg_pct", D.skill_val("skill_melee_warlord_cry", wc_t, "v1"), "warlord_d_" + str(h.get("row", 0)), 1)
			add_team_buff("crit", D.skill_val("skill_melee_warlord_cry", wc_t, "v2"), "warlord_c_" + str(h.get("row", 0)), 1)
		var dc_t: int = hero_skill_tier(h, "skill_healer_divine_chorus")
		if dc_t >= 0:
			for a in heroes:
				if not bool(a.downed): a["regen"] = int(a.get("regen", 0)) + int(roundf(D.skill_val("skill_healer_divine_chorus", dc_t, "v1")))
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
	if _beats > 0 and _beats % 8 == 0:
		for h in heroes:
			if bool(h.downed): continue
			var ba_t: int = hero_skill_tier(h, "skill_tank_bulwark_aura")
			if ba_t < 0: continue
			for a in heroes:
				if not bool(a.downed): add_hero_shield(a, D.skill_val("skill_tank_bulwark_aura", ba_t, "v1"))
			haste_team_all(D.skill_val("skill_tank_bulwark_aura", ba_t, "v2"))
	if _beats > 0 and _beats % 7 == 0:
		for h in heroes:
			if bool(h.downed): continue
			var dc_t: int = hero_skill_tier(h, "skill_healer_divine_chorus")
			if dc_t < 0: continue
			for a in heroes:
				if not bool(a.downed): dispel_hero(a, 2, h)
			for a in heroes:
				if not bool(a.downed): heal_hero(a, D.skill_val("skill_healer_divine_chorus", dc_t, "v2"), h)
func _hp_absorb(hero: Dictionary, dmg: float) -> void:
	var a: float = minf(float(hero.shield), dmg)
	hero["shield"] = float(hero.shield) - a; hero["tank_absorbed"] = int(hero.tank_absorbed) + int(a)
	_raw_hp_loss(hero, dmg - a)
func _raw_hp_loss(hero: Dictionary, dmg: float) -> void:
	hero["hp"] = maxf(0.0, float(hero.hp) - dmg)
	if float(hero.hp) <= 0.0 and not bool(hero.downed): hero["downed"] = true; _check_wipe()
	_check_first_aid(hero); _check_second_wind(hero); E.check_hard_shell(self, hero)
func _progress_items(dt: float) -> void:
	for it in items:
		var h: Dictionary = heroes[int(it.row)]; var def: Dictionary = D.ITEMS[it.item_id]
		if bool(h.downed) or float(it.freeze_t) > 0.0 or str(def.trigger_mode) == "PASSIVE": continue
		it["current_cd"] = float(it.current_cd) + dt * (2.0 if float(it.haste_t) > 0.0 else 1.0) * (0.5 if float(it.get("slow_t", 0.0)) > 0.0 else 1.0)
		if float(it.trigger_lock) > 0.0: continue
		var mode: String = str(def.trigger_mode)
		var need: float = _eff_cd(it) if mode == "CD" else float(def.internal_cd)
		if int(it.get("ammo_max", 0)) > 0 and int(it.get("ammo", 0)) <= 0:
			if float(it.current_cd) > need: it["current_cd"] = need
			continue
		if mode == "CONDITION" and float(it.current_cd) >= need - 1e-9 and E.eval_condition(self, it): _trigger(it, h)
		elif mode == "CD" and float(it.current_cd) >= need - 1e-9: _trigger(it, h)
		if result != "": return
func _eff_cd(it: Dictionary) -> float:
	var cd: float = D.effective_cd(str(it.item_id), int(it.get("tier", 0)))
	var h: Dictionary = _hero_by_row(int(it.get("row", -1)))
	var fh_t: int = hero_skill_tier(h, "skill_fast_hands")
	if fh_t >= 0: cd = maxf(1.0, cd * (1.0 - D.skill_val("skill_fast_hands", fh_t, "v1")))
	var ae_t: int = hero_skill_tier(h, "skill_caster_arcane_echo")
	if ae_t >= 0 and str(D.ITEMS.get(str(it.get("item_id", "")), {}).get("category", "")) == "SPELL": cd = maxf(1.0, cd * (1.0 - D.skill_val("skill_caster_arcane_echo", ae_t, "v1")))
	return cd
func _trigger(item: Dictionary, hero: Dictionary) -> void:
	var def: Dictionary = D.ITEMS[item.item_id]
	var mode: String = str(def.trigger_mode)
	if int(item.get("ammo_max", 0)) > 0:
		if int(item.get("ammo", 0)) <= 0: return
		item["ammo"] = int(item.get("ammo", 0)) - 1
		if int(item.get("ammo", 0)) == 0:
			var qr_t: int = hero_skill_tier(hero, "skill_quick_reload")
			if qr_t >= 0 and _cap(hero, "qreload", 2):
				reload_item(item, int(roundf(D.skill_val("skill_quick_reload", qr_t, "v1"))), item)
				item["haste_t"] = maxf(float(item.get("haste_t", 0.0)), D.skill_val("skill_quick_reload", qr_t, "v2"))
	item["current_cd"] = maxf(0.0, float(item.current_cd) - _eff_cd(item)) if mode == "CD" else 0.0
	item["flash_t"] = 0.25; item["trigger_count"] = int(item.get("trigger_count", 0)) + 1
	item["last_trig_t"] = time; item["trigger_lock"] = D.TRIGGER_MIN_GAP
	E.execute_item(self, item, hero); E.on_item_triggered(self, item)
	E.apply_enchant_on_trigger(self, item, hero)
	if str(item.get("enchant", "")) == "shiny" and mode != "PASSIVE" and int(item.get("shiny_uses", 0)) < 2:
		item["shiny_uses"] = int(item.get("shiny_uses", 0)) + 1
		E.execute_item(self, item, hero)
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
