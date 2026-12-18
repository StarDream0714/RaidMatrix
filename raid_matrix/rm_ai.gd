extends RefCounted
## Raid Matrix AI 队友：v0.7 自动营地（先领奖励与二级选项 → 独立商店购买/刷新 → 确认离场）＋布阵。
## 纯逻辑零 UI；只操作 AI 托管行；宽卡可把低价值单格暂存背包，不移动核心。
const D := preload("res://raid_matrix/rm_data.gd")
const Bag := preload("res://raid_matrix/rm_bag.gd")
const E := preload("res://raid_matrix/rm_effects.gd")
const EVENT_BASE := {
	"trainer_offense": 34, "trainer_defense": 34, "trainer_tempo": 34, "skill_trainer": 34, "class_mentor": 34,
	"altar_enchant": 30, "blacksmith": 34, "event_relic_vault": 32, "mystery_item": 32,
	"event_tactical_drill": 30, "raid_supply": 40, "shop_discount": 40, "gamble": 36,
	"rest": 26, "cross_class": 30,
}

static func run_prep_for_ai(run: RefCounted, ai_rows: Array) -> void:
	for row: int in ai_rows:
		if _valid(run, row):
			_place_owned(run, row)
			_avoid_danger(run, row)
			_align_lane(run, row)

## 只使用空格校正无目标技能，避免推走队友或拆散已有列。
static func _align_lane(run: RefCounted, row: int) -> void:
	var board: Array = run.row_items(row)
	var cols: Array = run.unlocked_cols()
	var skills: Array = run.sim.boss.skills
	for it in board:
		if it.item_id not in ["item_frost_guard","item_counter_cut","item_ice_loop","item_ice_shard","item_frost_banner"]: continue
		if not run.sim.lane_targets(skills, it).is_empty(): continue
		var test: Dictionary = it.duplicate()
		for col in cols:
			if Bag.find_free_col(board, col, cols.back(), it.size) != col: continue
			test.col = col
			if not run.sim.lane_targets(skills, test).is_empty():
				run.move_item(it.uid, row, col)
				break

static func auto_handle_personal_events(run: RefCounted, ai_rows: Array) -> void:
	var node_idx: int = int(run.node_idx)
	for row: int in ai_rows:
		if not _in_event_node(run, node_idx): break
		if _valid(run, row):
			finish_camp(run, row)

static func _in_event_node(run: RefCounted, idx: int) -> bool:
	return run.phase == "personal_event" and run.node_idx == idx

static func finish_camp(run: RefCounted, row: int, shop := true) -> void:
	var ev: Dictionary = run.personal_events[row]
	if ev.done: return
	if ev.picked == "":
		for id in _weighted_order(run, row, ev.choices):
			if run.choose_personal_event(row, id): break
	if not ev.reward_done:
		var pick: Variant = _sub_pick(run, row, ev.sub_kind, ev.sub_options)
		if pick == null or not run.choose_personal_sub(row, pick): run.leave_personal_event(row)
	if shop and _pick_shop(run, row, ev):
		_buy_event_offers(run, row)
		if bool(run.roster[row].get("free_reroll", false)) and run.reroll_event_shop(row):
			_buy_event_offers(run, row)
	run.leave_personal_event(row)

## 新营地先按静态货池选商店：本行联动、买得起、能合成升级的优先，不消耗随机数。
static func _pick_shop(run: RefCounted, row: int, ev: Dictionary) -> bool:
	if str(ev.get("shop_kind", "")) != "": return true
	var owned := {}
	var categories := {}
	for it in run.row_items(row) + run.stash_of(row):
		owned[it.item_id] = it.tier
		if it.row == row: categories[D.ITEMS[it.item_id].category] = true
	var best_kind := ""
	var best_score := -INF
	var gold: int = run.roster[row].gold
	var role := _role(run, row)
	for kind in ev.shop_choices:
		var pool: Array = run.event_shop_pool(row, kind)
		if pool.is_empty(): continue
		var total := 0.0
		for id in pool:
			var d: Dictionary = D.ITEMS[id]
			var tier: int = run.SHOP_TIER.get(kind, owned.get(id, d.min_tier))
			var cost: int = roundi(d.cost * run.TIER_COST_MULT[tier])
			if run.roster[row].discount: cost = roundi(cost * 0.6)
			if cost > gold: continue
			total += tier * 3 + d.size * 2 + 3 * int(d.pool_role == role) + 2 * int(categories.has(d.category)) + 8 * int(owned.has(id)) + 4 * int(kind == "shop_enchant")
		var score := total / pool.size()
		if score > best_score: best_score = score; best_kind = kind
	return best_kind != "" and run.choose_event_shop(row, best_kind)

static func _sub_pick(run: RefCounted, row: int, sk: String, opts: Array) -> Variant:
	if opts.is_empty(): return null
	match sk:
		"trainer", "skill_trainer":
			var at: int = 0; var best: int = -2147483648
			for i: int in opts.size():
				var o: Variant = opts[i]; var sid: String = ""; var score: int = 0
				if o is Dictionary:
					sid = str(o.get("id", ""))
					score = int(o.get("next_tier", o.get("tier", 0))) + (8 if bool(o.get("upgrade", false)) else 0)
				else: sid = str(o)
				if matching_items(run, row, sid) == 0: score -= 1000
				if score > best: best = score; at = i
			return at
		"altar_enchant":
			var uid: int = _altar_uid(run, opts)
			return uid if uid >= 0 else null
		"blacksmith":
			var best_uid: int = -1; var best_tier: int = -1
			for u: Variant in opts:
				var it: Dictionary = run.find_item(int(u))
				if not it.is_empty() and int(it.get("tier", 0)) > best_tier:
					best_tier = int(it.get("tier", 0)); best_uid = int(u)
			return best_uid if best_uid >= 0 else null
		"cross_class":
			var at2: int = 0; var best2: int = -1
			for i: int in opts.size():
				if not (opts[i] is Dictionary): continue
				var s: int = _offer_score(run, row, opts[i])
				if s > best2: best2 = s; at2 = i
			return at2
	return null

## 加权三选一：只按当前可见信息（金币、可升阶、空间）评分，不预读刷新后的商品。
static func _weighted_order(run: RefCounted, row: int, choices: Array) -> Array:
	var pool: Array = choices.duplicate()
	var scores := {}
	for id: Variant in pool:
		var w: int = _event_weight(run, row, str(id))
		scores[id] = w + (hash([run.rng.seed, run.node_idx, row, id]) % 23 if w > 0 else 0)
	pool.sort_custom(func(a, b): return scores[a] > scores[b])
	return pool

static func _event_weight(run: RefCounted, row: int, id: String) -> int:
	var w: int = int(EVENT_BASE.get(id, 24))
	match id:
		"blacksmith":
			if not _has_upgradable(run, row): w = 8
		"event_relic_vault", "mystery_item":
			if not _room(run, row, 1): w = 12
		"cross_class":
			if not _room(run, row, 1): w = 14
		"gamble":
			if int(run.roster[row].gold) < 8: w += 14
	return w

static func _has_upgradable(run: RefCounted, row: int) -> bool:
	for it: Dictionary in run.row_items(row) + run.stash_of(row):
		if D.ITEMS.has(str(it.get("item_id", ""))) and int(it.get("tier", 0)) < D.Tier.DIAMOND: return true
	return false

static func _buy_event_offers(run: RefCounted, row: int) -> void:
	var offers: Array = run.personal_events[row].get("shop_offers", [])
	var idxs: Array[int] = []; var scores := {}
	for i: int in offers.size():
		var offer: Variant = offers[i]
		if not (offer is Dictionary) or (offer as Dictionary).is_empty(): continue
		var id: String = str(offer.get("item_id", ""))
		if not D.ITEMS.has(id) or int(run.roster[row].gold) < int(run.offer_price(offer, row)): continue
		var upgrade: bool = run.can_upgrade_offer(row, offer)
		if not upgrade and (Bag.is_core(id) or _owns_id(run, row, id)): continue
		idxs.append(i); scores[i] = _offer_score(run, row, offer)
	idxs.sort_custom(func(a: int, b: int) -> bool:
		if scores[a] != scores[b]: return scores[a] > scores[b]
		return a < b)
	for i: int in idxs:
		var offer: Variant = offers[i]
		if not (offer is Dictionary) or (offer as Dictionary).is_empty(): continue
		var id: String = str(offer.get("item_id", "")); var tier: int = int(offer.get("tier", 0))
		if int(run.roster[row].gold) < int(run.offer_price(offer, row)): continue
		if run.can_upgrade_offer(row, offer):
			run.buy_event_offer(row, i); continue
		var size: int = int(D.ITEMS[id].size)
		var plan: Dictionary = _place_plan(run, row, size, _item_value(run, row, id, tier), _danger(run))
		if plan.is_empty():
			if Bag.used_slots(run.stash_of(row)) + size <= D.STASH_SLOTS: run.buy_event_offer(row, i)
			continue
		_apply_plan(run, row, plan, -1, i)

static func _offer_score(run: RefCounted, row: int, offer: Dictionary) -> int:
	var score := _item_value(run, row, offer.item_id, offer.tier)
	if run.can_upgrade_offer(row, offer): score += 20
	elif _owns_id(run, row, offer.item_id): score -= 30
	return score

static func _owns_id(run: RefCounted, row: int, item_id: String) -> bool:
	for it: Dictionary in run.row_items(row) + run.stash_of(row):
		if str(it.get("item_id", "")) == item_id: return true
	return false

## 换装比较不计同名合成奖励，避免已持物品分数虚高。
static func _item_value(run: RefCounted, row: int, id: String, tier: int) -> int:
	if not D.ITEMS.has(id): return -1000
	var def: Dictionary = D.ITEMS[id]
	var v: int = int(def.cost) / 2 + tier * 5 + int(def.size) * 4
	if str(def.pool_role) == _role(run, row): v += 5
	return v

## 界面与自动选择共用同一套当前受益条件。-1 表示无此限制。
static func matching_items(run: RefCounted, row: int, sid: String) -> int:
	var count := 0
	for it in run.row_items(row):
		var d: Dictionary = D.ITEMS[it.item_id]
		match sid:
			"skill_quick_reload", "skill_melee_ammo_frenzy": count += int(d.has("ammo_max"))
			"skill_steel_honing", "skill_melee_bloodlust", "skill_melee_parry_stance": count += int(d.category == "WEAPON")
			"skill_snowstorm": count += int(d.category == "WEAPON" or (d.category == "SPELL" and E.item_has_native_dmg(it.item_id)))
			"skill_caster_inferno": count += int(d.category == "SPELL" and E.item_has_native_dmg(it.item_id))
			"skill_caster_arcane_echo": count += int(d.category == "SPELL" and d.trigger_mode == "CD")
			"skill_tank_frontline_pace": return int(row < D.ROWS - 1)
			_: return -1
	return count

## 附魔祭坛：优先核心，其次最高阶未附魔技能，再次最高阶技能（覆盖旧附魔）。
static func _altar_uid(run: RefCounted, opts: Array) -> int:
	var best: int = -1; var best_score: int = -1
	for u: Variant in opts:
		var it: Dictionary = run.find_item(int(u))
		if it.is_empty(): continue
		var enchanted: bool = str(it.get("enchant", "")) != ""
		var score: int = 0
		if Bag.is_core(str(it.item_id)) and not enchanted: score = 1000
		elif not enchanted: score = 100 + int(it.get("tier", 0))
		else: score = int(it.get("tier", 0))
		if score > best_score: best_score = score; best = int(u)
	return best

static func _room(run: RefCounted, row: int, size: int) -> bool:
	var cols: Array = run.unlocked_cols()
	if not cols.is_empty() and Bag.find_free_col(run.row_items(row), cols[0], cols[cols.size() - 1], size) >= 0: return true
	return Bag.used_slots(run.stash_of(row)) + size <= D.STASH_SLOTS

# ── 内部辅助 ──────────────────────────────────────────────────────────────────
static func _valid(run: RefCounted, row: int) -> bool:
	return row >= 0 and row < D.ROWS and row < run.roster.size()

static func _role(run: RefCounted, row: int) -> String:
	return str(D.CORES.get(str(run.roster[row].get("core_id", "")), {}).get("role", ""))

static func _danger(run: RefCounted) -> Array[int]:
	var out: Array[int] = []
	if str(run.phase) == "prep":
		out.assign(D.BOSSES[clampi(int(run.current_boss_idx()), 0, D.BOSSES.size() - 1)].get("danger_cols", []))
	return out

## 在 row 上为 size 格的物品找一列：优先避开全部 danger 列，仅当 size 跨列时用两侧都不在 danger 的列。
static func _safe_col(run: RefCounted, row: int, size: int, danger: Array[int], skip_uid: int = -1) -> int:
	var items: Array[Dictionary] = run.row_items(row)
	var cols: Array[int] = run.unlocked_cols()
	if cols.is_empty() or cols[cols.size() - 1] - cols[0] + 1 < size:
		return -1
	var others: Array[Dictionary] = []
	for it: Dictionary in items:
		if int(it.uid) != skip_uid: others.append(it)
	for c: int in cols:
		if c + size - 1 > cols[cols.size() - 1]:
			break
		if Bag.find_free_col(others, c, cols[cols.size() - 1], size) != c:
			continue
		var bad: bool = false
		for x: int in size:
			bad = bad or danger.has(c + x) or not cols.has(c + x)
		if not bad:
			return c
	return -1

## 落点计划：先找安全空格；宽卡（2-3 格）无空格时，允许把价值更低的单格暂存背包来腾位。
static func _place_plan(run: RefCounted, row: int, size: int, value: int, danger: Array[int]) -> Dictionary:
	var free: int = _safe_col(run, row, size, danger)
	if free >= 0: return {"col": free, "move": []}
	if size < 2: return {}
	var cols: Array[int] = run.unlocked_cols()
	if cols.is_empty(): return {}
	var items: Array[Dictionary] = run.row_items(row)
	var free_stash: int = D.STASH_SLOTS - Bag.used_slots(run.stash_of(row))
	var best: Dictionary = {}; var best_cost: int = 2147483647
	for c: int in cols:
		if c + size - 1 > cols[cols.size() - 1]: break
		var ok: bool = true
		for x: int in size:
			if not cols.has(c + x) or danger.has(c + x): ok = false; break
		if not ok: continue
		var move: Array[int] = []; var cost: int = 0
		for it: Dictionary in items:
			if c >= int(it.col) + int(it.size) or c + size <= int(it.col): continue
			var iid: String = str(it.item_id)
			if int(it.size) != 1 or Bag.is_core(iid) or int(it.get("owner_row", -1)) != row:
				ok = false; break
			var v: int = _item_value(run, row, iid, int(it.get("tier", 0)))
			if v + (6 if it.enchant != "" else 0) >= value:
				ok = false; break
			move.append(int(it.uid)); cost += v
		if not ok or move.is_empty() or move.size() > free_stash or cost > value + 5: continue
		if cost < best_cost: best = {"col": c, "move": move}; best_cost = cost
	return best

# 买入或从背包换装共用同一组腾位操作。若放置失败，将临时收起的技能放回原列。
static func _apply_plan(run: RefCounted, row: int, plan: Dictionary, uid: int, offer := -1) -> void:
	var moved := {}
	for old in plan.move:
		var col: int = run.find_item(old).col
		if not run.move_item(old, -1, 0): break
		moved[old] = col
	if moved.size() == plan.move.size():
		if offer >= 0:
			if run.buy_event_offer_at(row, offer, row, plan.col): return
		elif run.move_item(uid, row, plan.col): return
	for old in moved: run.move_item(old, row, moved[old])

static func _place_owned(run: RefCounted, row: int) -> void:
	var items: Array[Dictionary] = []
	for it: Dictionary in run.stash_of(row).duplicate():
		if int(it.get("owner_row", -1)) == row and D.ITEMS.has(str(it.get("item_id", ""))): items.append(it)
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.size) != int(b.size): return int(a.size) > int(b.size)
		var av: int = _item_value(run, row, str(a.item_id), int(a.get("tier", 0)))
		var bv: int = _item_value(run, row, str(b.item_id), int(b.get("tier", 0)))
		if av != bv: return av > bv
		return int(a.uid) < int(b.uid))
	var danger: Array[int] = _danger(run)
	for it: Dictionary in items:
		var uid: int = int(it.uid); var id: String = str(it.item_id)
		if run.find_item(uid).is_empty(): continue
		var plan: Dictionary = _place_plan(run, row, int(it.size), _item_value(run, row, id, int(it.get("tier", 0))), danger)
		if not plan.is_empty(): _apply_plan(run, row, plan, uid)

## 把落在首领冻结列（danger_cols）的非被动装备挪到本行安全的空闲解锁列。
static func _avoid_danger(run: RefCounted, row: int) -> void:
	var danger: Array[int] = _danger(run)
	for it: Dictionary in run.row_items(row):
		var id: String = str(it.item_id)
		if not danger.has(int(it.col)) or Bag.is_core(id) or str(D.ITEMS[id].trigger_mode) == "PASSIVE" or str(it.get("enchant", "")) == "radiant":
			continue
		var col: int = _safe_col(run, row, int(it.size), danger, int(it.uid))
		if col >= 0:
			run.move_item(int(it.uid), row, col)
