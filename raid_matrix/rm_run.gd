extends RefCounted
## Raid Matrix（团队纵横矩阵）v0.3 局内流程：职业独占商店 / 角色等级经验 / 个人奇遇 / 首领单件掉落分配。
## 纯逻辑零 UI；推挤、背包与合成底层运算全部委托 rm_bag.gd，sim 始终同步预览。
const D := preload("res://raid_matrix/rm_data.gd")
const Sim := preload("res://raid_matrix/rm_sim.gd")
const Bag := preload("res://raid_matrix/rm_bag.gd")
const SHOP_OFFERS := 4
const ACT_GIFTS := 3
const GIFT_LIMIT_MSG := "本幕战术传授次数已用完（每幕限 3 次）"
const TIER_COST_MULT: Array[float] = [1.0, 1.35, 1.8, 2.4]
const TIER_SELL_MULT: Array[float] = [0.5, 0.75, 1.1, 1.6]

var node_idx: int = 0; var revive_coins: int = D.REVIVE_COINS; var phase: String = "prep"; var selected_row: int = 0; var gifts_left: int = ACT_GIFTS
var status_msg: String = ""; var last_overflowed: bool = false; var last_merged_uid: int = -1; var rng := RandomNumberGenerator.new(); var next_uid: int = 1
var roster: Array[Dictionary] = []; var loadout: Array[Dictionary] = []; var stashes: Array[Array] = [[], [], [], []]; var relics: Array[String] = []
var combat_seed: int = 0
var shops: Array[Array] = []; var discount_active: bool = false; var free_reroll: Array[bool] = [false, false, false, false]; var boss_hp_mult: float = 1.0; var hero_hp_mult: float = 1.0
var personal_events: Array[Dictionary] = []; var boss_drop: Dictionary = {}; var boss_map: Dictionary = {}
var sim: RefCounted = null
static var _seed_seq: int = 0

func current_node() -> Dictionary: return D.CAMPAIGN[clampi(node_idx, 0, D.CAMPAIGN.size() - 1)]
func current_act() -> int: return int(current_node().get("act", 1))
func stash_of(row: int = -1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []; out.assign(stashes[clampi(row if row >= 0 else selected_row, 0, D.ROWS - 1)]); return out
func stash_used_slots(row: int = -1) -> int: return Bag.used_slots(stash_of(row))
func all_stash_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: int in D.ROWS: out.append_array(stash_of(r))
	return out
func current_boss_idx() -> int:
	if boss_map.has(node_idx): return int(boss_map[node_idx])
	var hits: Array = D.CAMPAIGN.slice(clampi(node_idx, 0, D.CAMPAIGN.size() - 1)).filter(func(n: Dictionary) -> bool: return str(n.type) == "battle")
	return int(hits[0].boss_idx) if not hits.is_empty() else 0
func unlocked_cols() -> Array[int]:
	var cols: Array[int] = []; cols.assign(D.ACT_UNLOCKED_COLS.get(current_act(), [])); return cols
func row_items(row: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []; out.assign(loadout.filter(func(it: Dictionary) -> bool: return int(it.row) == row)); return out
func find_item(uid: int) -> Dictionary:
	var hit: Array = (loadout + all_stash_items()).filter(func(it: Dictionary) -> bool: return int(it.uid) == uid)
	return hit[0] as Dictionary if not hit.is_empty() else {}

## 商品价格：优先个人折扣（6 折），其次兼容字段 discount_active（6 折），否则原价。
func offer_price(offer: Dictionary, row: int = -1) -> int:
	var cost: int = int(offer.get("cost", 0))
	var off: bool = (row >= 0 and row < roster.size() and bool(roster[row].get("discount", false))) or discount_active
	return int(offer.get("cost", 0)) if offer.is_empty() or not off else maxi(1, int(round(float(cost) * 0.6)))
func item_sell_price(item_id: String, tier: int) -> int:
	if not D.ITEMS.has(item_id) or Bag.is_core(item_id): return 0
	return maxi(1, int(round(float(D.ITEMS[item_id].cost) * TIER_SELL_MULT[clampi(tier, 0, D.Tier.DIAMOND)])))
func is_gift_move(uid: int, to_row: int) -> bool:
	var it: Dictionary = find_item(uid)
	return to_row >= 0 and not it.is_empty() and not Bag.is_core(str(it.item_id)) and not bool(it.get("free", false)) and int(it.owner_row) >= 0 and to_row != int(it.owner_row)
func _min_owned_tier(row: int, item_id: String) -> int:
	if row < 0 or row >= D.ROWS: return -1
	var best: int = -1
	for it: Dictionary in row_items(row) + stash_of(row):
		if str(it.get("item_id", "")) != item_id: continue
		var t: int = int(it.get("tier", 0))
		if best < 0 or t < best: best = t
	return best

func _same_tier_owned(row: int, item_id: String, tier: int) -> Dictionary:
	if row < 0 or row >= D.ROWS or tier >= D.Tier.DIAMOND: return {}
	for it: Dictionary in row_items(row):
		if str(it.get("item_id", "")) == item_id and int(it.get("tier", 0)) == tier: return it
	for it: Dictionary in stash_of(row):
		if str(it.get("item_id", "")) == item_id and int(it.get("tier", 0)) == tier: return it
	return {}

func _clamp_offer_tier(row: int, item_id: String, rolled_tier: int) -> int:
	var min_t: int = _min_owned_tier(row, item_id)
	if min_t >= 0 and min_t < D.Tier.DIAMOND: return min_t
	return clampi(rolled_tier, 0, D.Tier.DIAMOND)

func can_upgrade_offer(row: int, offer: Dictionary) -> bool:
	if row < 0 or row >= D.ROWS: return false
	var id: String = str(offer.get("item_id", ""))
	return D.ITEMS.has(id) and not Bag.is_core(id) and not _same_tier_owned(row, id, int(offer.get("tier", 0))).is_empty()

func _merge_same_tier(row: int, item_id: String, tier: int) -> bool:
	var dst: Dictionary = _same_tier_owned(row, item_id, tier)
	if dst.is_empty(): return false
	Bag.merge_into(dst, {"enchant": ""})
	last_merged_uid = int(dst.uid)
	return true

## 新局随机种子：随机数 + 微秒时钟 + 递增序号混合，连续同微秒调用也绝不相撞；显式正种子仍可复现（测试 / 联机同步）。
static func fresh_seed() -> int:
	var r := RandomNumberGenerator.new()
	r.randomize()
	_seed_seq += 1
	return maxi(1, int((r.randi() ^ int(Time.get_ticks_usec()) ^ (_seed_seq * 2654435761)) & 0x7fffffff))

func new_run(seed_val: int = -1) -> void:
	if seed_val < 0: seed_val = fresh_seed()
	rng.seed = seed_val; combat_seed = rng.randi()
	node_idx = 0; revive_coins = D.REVIVE_COINS; phase = "prep"; selected_row = 0; next_uid = 1
	gifts_left = ACT_GIFTS; status_msg = ""; last_overflowed = false; last_merged_uid = -1; discount_active = false
	boss_hp_mult = 1.0; hero_hp_mult = 1.0; free_reroll = [false, false, false, false]; boss_drop = {}
	boss_map = {14: [4, 9, 10][rng.randi_range(0, 2)], 23: [7, 11][rng.randi_range(0, 1)]}
	roster.clear(); loadout.clear(); stashes = [[], [], [], []]; relics.clear(); shops.clear(); personal_events.clear()
	var cols: Array[int] = unlocked_cols()
	for r: int in D.ROWS:
		var hid: String = D.HERO_ORDER[r]; var core_id: String = str(D.HEROES[hid].default_core_id)
		roster.append({"row": r, "hero_id": hid, "core_id": core_id, "gold": D.START_GOLD, "level": 1, "xp": 0, "max_hp_bonus": 0, "skills": [], "discount": false, "free_reroll": false, "perm_buffs": {"dmg": 0, "shield": 0, "heal": 0, "crit": 0.0}, "altar_used_act": 0, "once_events": []})
		shops.append([])
		personal_events.append(_blank_event())
		loadout.append(Bag.make_item(_new_uid(), str(D.CORES[core_id].core_item_id), r, cols[0], D.Tier.BRONZE))
		loadout.append(Bag.make_item(_new_uid(), D.STARTER_ITEMS[r], r, cols[1], D.Tier.BRONZE)); roll_shop(r)
	_enter_current_node(); sync_preview_sim()
func _setup_sim(seed_val: int) -> void:
	for it: Dictionary in loadout: it["enchant"] = str(it.get("enchant", ""))
	var s := Sim.new()
	s.setup(current_boss_idx(), roster, loadout, seed_val, {"unlocked_cols": unlocked_cols(), "relics": relics, "boss_hp_mult": boss_hp_mult, "hero_hp_mult": hero_hp_mult})
	for i: int in mini(s.items.size(), loadout.size()): s.items[i]["uid"] = int(loadout[i].uid)
	sim = s
func _sync_sim_seed() -> void: _setup_sim(combat_seed)
func sync_preview_sim() -> void: _setup_sim(rng.randi())

## 职业独占商店：4 件本职业常规道具；第 3 幕 5％ 概率刷本职业 3 格神器（其余 3 件 1 格）。
## 总格数 <= 6 且最多 2 件 2 格，便于 UI 双货架 1:1 装下零溢出。
func roll_shop(row: int) -> void:
	if row < 0 or row >= D.ROWS: return
	var role: String = str(D.CORES[str(roster[row].core_id)].role)
	var pool1: Array[String] = []; var pool2: Array[String] = []; var arts: Array[String] = []
	_collect_shop_pools(row, role, pool1, pool2, arts, true)
	if pool1.is_empty(): _collect_shop_pools(row, role, pool1, pool2, arts, false)
	var max_t: int = _act_max_tier()
	var tiers: Array = D.ACT_SHOP_TIERS.get(current_act(), [0, 0, 0, 0]); var out: Array = []
	if not arts.is_empty() and rng.randf() < 0.05:
		var aid: String = arts[rng.randi_range(0, arts.size() - 1)]
		out.append(_offer(aid, _clamp_offer_tier(row, aid, D.Tier.GOLD)))
		for i: int in SHOP_OFFERS - 1:
			var pick: Array = _draw_tiered(pool1, 0, max_t, tiers)
			if not pick.is_empty(): out.append(_offer(str(pick[0]), _clamp_offer_tier(row, str(pick[0]), int(pick[1]))))
	else:
		var twos: int = rng.randi_range(0, 2) if not pool2.is_empty() else 0
		for i: int in SHOP_OFFERS:
			var pool: Array[String] = pool2 if i < twos and not pool2.is_empty() else pool1
			var pick: Array = _draw_tiered(pool, 0, max_t, tiers)
			if not pick.is_empty(): out.append(_offer(str(pick[0]), _clamp_offer_tier(row, str(pick[0]), int(pick[1]))))
	shops[row] = out
## 商店候选池：按幕封顶 min_tier；纯钻件满钻后永远跳过；skip_max 时跳过所有已满钻物品。
func _collect_shop_pools(row: int, role: String, pool1: Array[String], pool2: Array[String], arts: Array[String], skip_max: bool) -> void:
	pool1.clear(); pool2.clear(); arts.clear()
	var max_t: int = _act_max_tier()
	for id: String in D.ITEMS:
		var def: Dictionary = D.ITEMS[id]
		if int(def.size) > 2 or int(def.get("min_tier", 0)) > max_t: continue
		var owned: int = _min_owned_tier(row, id)
		if int(def.get("min_tier", 0)) >= D.Tier.DIAMOND and owned >= D.Tier.DIAMOND: continue
		if skip_max and owned >= D.Tier.DIAMOND: continue
		if bool(def.get("is_artifact", false)):
			if current_act() == 3 and str(def.pool_role) == role: arts.append(id)
		elif not bool(def.get("is_core", false)) and str(def.pool_role) == role:
			(pool2 if int(def.size) == 2 else pool1).append(id)
func reroll_shop(row: int) -> bool:
	if row < 0 or row >= D.ROWS: return false
	if bool(roster[row].get("free_reroll", false)): roster[row]["free_reroll"] = false
	elif int(roster[row].gold) >= D.REROLL_COST: _gold(row, -D.REROLL_COST)
	else: return false
	roll_shop(row); return true
func swap_rows(r1: int, r2: int) -> bool:
	if r1 == r2 or r1 < 0 or r2 < 0 or r1 >= D.ROWS or r2 >= D.ROWS: return false
	var a: Dictionary = roster[r1]; roster[r1] = roster[r2]; roster[r2] = a
	roster[r1]["row"] = r1; roster[r2]["row"] = r2
	var b: Array = shops[r1]; shops[r1] = shops[r2]; shops[r2] = b
	var f: bool = free_reroll[r1]; free_reroll[r1] = free_reroll[r2]; free_reroll[r2] = f
	if personal_events.size() == D.ROWS:
		var e: Dictionary = personal_events[r1]; personal_events[r1] = personal_events[r2]; personal_events[r2] = e
	for it: Dictionary in loadout: it["row"] = _swap_row(int(it.row), r1, r2); it["owner_row"] = _swap_row(int(it.owner_row), r1, r2)
	var s: Array = stashes[r1]; stashes[r1] = stashes[r2]; stashes[r2] = s
	for r: int in [r1, r2]: for it: Dictionary in stashes[r]: it["owner_row"] = r
	_sync_event_sub_options(); sync_preview_sim(); return true

## ── 角色等级与经验 ──────────────────────────────────────────────────────────
func xp_to_next(level: int) -> int: return int(D.XP_NEEDED[clampi(level - 1, 0, D.XP_NEEDED.size() - 1)])
func gain_xp(row: int, amount: int) -> Array[String]:
	var logs: Array[String] = []
	if row < 0 or row >= D.ROWS or amount <= 0: return logs
	var h: Dictionary = roster[row]; h["xp"] = int(h.xp) + amount
	while int(h.xp) >= xp_to_next(int(h.level)) and int(h.level) <= D.XP_NEEDED.size():
		var need: int = xp_to_next(int(h.level))
		h["xp"] = int(h.xp) - need; h["level"] = int(h.level) + 1
		var idx: int = clampi(int(h.level) - 2, 0, D.LEVEL_HP_GAIN.size() - 1)
		h["max_hp_bonus"] = int(h.max_hp_bonus) + int(D.LEVEL_HP_GAIN[idx])
		_gold(row, int(D.LEVEL_GOLD_GAIN[idx]))
		var msg: String = "%s升至 %d 级" % [str(D.HEROES[h.hero_id].name), int(h.level)]
		if int(h.level) % 2 == 0: msg += "，" + _upgrade_lowest(row)
		if int(h.level) == 4: msg += "，" + _learn_random_skill(row)
		logs.append(msg)
	return logs
func _upgrade_lowest(row: int) -> String:
	var pool: Array = (row_items(row) + stash_of(row)).filter(func(it: Dictionary) -> bool: return int(it.tier) < D.Tier.DIAMOND)
	if pool.is_empty(): return "技能已满阶"
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.tier) < int(b.tier))
	var it: Dictionary = pool[0]; it["tier"] = int(it.tier) + 1
	return "「%s」升至%s阶" % [str(D.ITEMS[it.item_id].name), str(D.TIER_NAMES[int(it.tier)])]
func _learn_random_skill(row: int) -> String:
	var max_t: int = _act_max_tier()
	var hero_role: String = str(D.CORES[str(roster[row].core_id)].role)
	var pool: Array = D.SKILLS.keys().filter(func(id: String) -> bool: return (str(D.SKILLS[id].get("role", "")) == "" or str(D.SKILLS[id].get("role", "")) == hero_role) and hero_skill_tier(row, str(id)) < D.Tier.DIAMOND and (hero_skill_tier(row, str(id)) >= 0 or int(D.SKILLS[id].get("starting_tier", 0)) <= max_t))
	if pool.is_empty(): return "天赋已满阶"
	return grant_skill(row, str(pool[rng.randi_range(0, pool.size() - 1)]))

## ── 4 阶个人天赋（重复选中自动升阶，钻阶封顶转 +6 金）────────────────────────
func _skill_entry_idx(row: int, sid: String) -> int:
	var arr: Array = roster[row].get("skills", [])
	for i: int in arr.size():
		var e: Variant = arr[i]
		if e is Dictionary:
			if str(e.get("id", "")) == sid: return i
		elif str(e) == sid: return i
	return -1
func hero_skill_tier(row: int, sid: String) -> int:
	if row < 0 or row >= roster.size(): return -1
	var idx: int = _skill_entry_idx(row, sid)
	if idx < 0: return -1
	var e: Variant = roster[row]["skills"][idx]
	if e is Dictionary: return clampi(int(e.get("tier", 1)), 0, D.Tier.DIAMOND)
	return 1
func grant_skill(row: int, sid: String, offered_tier: int = -1) -> String:
	if row < 0 or row >= D.ROWS or not D.SKILLS.has(sid): return ""
	var nm: String = str(D.SKILLS[sid].name)
	var cur: int = hero_skill_tier(row, sid)
	if cur >= 0:
		if cur >= D.Tier.DIAMOND:
			_gold(row, 6)
			return "「%s」已满阶，改为 +6 金" % nm
		var idx: int = _skill_entry_idx(row, sid)
		var arr: Array = roster[row]["skills"]
		if arr[idx] is Dictionary: arr[idx]["tier"] = cur + 1
		else: arr[idx] = {"id": sid, "tier": cur + 1}
		return "「%s」升至%s阶" % [nm, str(D.TIER_NAMES[cur + 1])]
	var tier: int = offered_tier if offered_tier >= 0 else _skill_roll_tier(sid)
	tier = clampi(maxi(tier, int(D.SKILLS[sid].get("starting_tier", 0))), 0, D.Tier.DIAMOND)
	(roster[row]["skills"] as Array).append({"id": sid, "tier": tier})
	return "习得「%s」" % nm
func _skill_roll_tier(sid: String) -> int:
	var tiers: Array = D.ACT_SKILL_TIERS.get(current_act(), [0, 0, 0, 0])
	return clampi(maxi(maxi(0, _pick(tiers)), int(D.SKILLS.get(sid, {}).get("starting_tier", 0))), 0, _act_max_tier())

## ── 外部拖拽预览与精准直落（跨职秘传 / 首领掉落 / 商店购入）────────────────────
func _ext_track_cols(use_next_act_cols: bool) -> Array[int]:
	var out: Array[int] = []
	if use_next_act_cols: out.assign(D.ACT_UNLOCKED_COLS.get(mini(current_act() + 1, 3), []))
	else: out.assign(unlocked_cols())
	return out

func preview_external_drop(owner_row: int, item_id: String, tier: int, to_row: int, to_col: int, use_next_act_cols: bool = false) -> Dictionary:
	if not D.ITEMS.has(item_id): return {"ok": false}
	var tmp: Dictionary = Bag.make_item(-999, item_id, -1, 0, tier, owner_row)
	if to_row == -1: return Bag.solve_track(stash_of(owner_row), 0, D.STASH_SLOTS - 1, tmp, to_col)
	if to_row >= 0 and to_row < D.ROWS:
		var cols: Array[int] = _ext_track_cols(use_next_act_cols)
		if not cols.is_empty(): return Bag.solve_track(row_items(to_row), cols[0], cols[cols.size() - 1], tmp, to_col)
	return {"ok": false}

func _place_external_at(owner_row: int, item_id: String, tier: int, to_row: int, to_col: int, use_next_act_cols: bool = false) -> bool:
	status_msg = ""; last_overflowed = false; last_merged_uid = -1
	if not D.ITEMS.has(item_id): return false
	var src: Dictionary = Bag.make_item(_new_uid(), item_id, -1, 0, tier, owner_row)
	if to_row == -1:
		var sres: Dictionary = Bag.solve_track(stash_of(owner_row), 0, D.STASH_SLOTS - 1, src, maxi(0, to_col))
		if not bool(sres.ok) or not (sres.overflow as Array).is_empty(): status_msg = "技能书空间不足"; return false
		var sm: int = int(sres.merge_uid)
		if sm >= 0:
			var sdst: Dictionary = find_item(sm)
			if sdst.is_empty(): return false
			Bag.merge_into(sdst, src); last_merged_uid = sm; return true
		var scol: int = -1
		for p: Dictionary in sres.placed:
			if int(p.uid) == int(src.uid): scol = int(p.col)
			else: _set_col(int(p.uid), int(p.col))
		src["row"] = -1; src["col"] = scol; src["owner_row"] = owner_row
		stashes[owner_row].append(src)
		return true
	if to_row < 0 or to_row >= D.ROWS: return false
	var cols: Array[int] = _ext_track_cols(use_next_act_cols)
	if cols.is_empty(): return false
	var res: Dictionary = Bag.solve_track(row_items(to_row), cols[0], cols[cols.size() - 1], src, to_col)
	if not bool(res.ok): return false
	var merge_uid: int = int(res.merge_uid)
	if merge_uid >= 0:
		var dst: Dictionary = find_item(merge_uid)
		if dst.is_empty(): return false
		Bag.merge_into(dst, src); last_merged_uid = merge_uid; return true
	var placed: Array = res.placed; var overflow: Array = res.overflow
	if not overflow.is_empty():
		var packed: Dictionary = Bag.pack_into_stash(stash_of(to_row), overflow)
		if not bool(packed.ok): status_msg = "技能书空间不足，无法推挤腾位"; return false
		for ov: Dictionary in overflow: _drop(loadout, int(ov.uid))
		stashes[to_row] = packed.stash; last_overflowed = true
	var src_col: int = -1
	for p: Dictionary in placed:
		if int(p.uid) == int(src.uid): src_col = int(p.col)
		else: _set_col(int(p.uid), int(p.col))
	src["row"] = to_row; src["col"] = src_col; src["owner_row"] = to_row; src["free"] = false
	loadout.append(src)
	return true

func pick_cross_class_at(row: int, pick_idx: int, to_row: int, to_col: int) -> bool:
	if str(phase) != "personal_event" or row < 0 or row >= D.ROWS or row >= personal_events.size(): return false
	var ev: Dictionary = personal_events[row]
	if str(ev.get("sub_kind", "")) != "cross_class" or bool(ev.get("done", false)): return false
	var opts: Array = ev.get("sub_options", [])
	if pick_idx < 0 or pick_idx >= opts.size(): return false
	if to_row != -1 and to_row != row: return false
	var o: Dictionary = opts[pick_idx]; var id: String = str(o.get("item_id", "")); var tier: int = int(o.get("tier", 0))
	if not _place_external_at(row, id, tier, to_row, to_col, false): return false
	_finish_event(row, "习得跨职技能「%s」" % str(D.ITEMS[id].name))
	sync_preview_sim(); _check_personal_events_complete(); return true

func assign_boss_drop_at(target_row: int, to_col: int) -> bool:
	if str(phase) != "boss_drop" or boss_drop.is_empty() or target_row < 0 or target_row >= D.ROWS: return false
	var id: String = str(boss_drop.get("item_id", "")); var tier: int = int(boss_drop.get("tier", 0))
	var tr: int = target_row; var tc: int = to_col
	if to_col < 0: tr = -1; tc = 0
	if not _place_external_at(target_row, id, tier, tr, tc, true): return false
	if to_col < 0: last_overflowed = true
	_boss_drop_done(); sync_preview_sim(); return true

func buy_offer_at(row: int, offer_idx: int, to_row: int, to_col: int) -> bool:
	if row < 0 or row >= D.ROWS or offer_idx < 0 or offer_idx >= shops[row].size(): return false
	if to_row != -1 and to_row != row: return false
	var offer: Dictionary = shops[row][offer_idx]; var item_id: String = str(offer.get("item_id", ""))
	if not D.ITEMS.has(item_id): return false
	var price: int = offer_price(offer, row)
	if int(roster[row].gold) < price: return false
	if not _place_external_at(row, item_id, int(offer.get("tier", 0)), to_row, maxi(0, to_col), false): return false
	_gold(row, -price); shops[row][offer_idx] = {}; sync_preview_sim(); return true

func preview_move(uid: int, to_row: int, to_col: int) -> Dictionary:
	var it: Dictionary = find_item(uid); var cols: Array[int] = unlocked_cols()
	if it.is_empty() or (to_row != -1 and (to_row < 0 or to_row >= D.ROWS or cols.is_empty())): return {"ok": false}
	if to_row == -1: return Bag.solve_track(stash_of(int(it.owner_row)), 0, D.STASH_SLOTS - 1, it, to_col)
	return Bag.solve_track(row_items(to_row), cols[0], cols[cols.size() - 1], it, to_col)
func move_item(uid: int, to_row: int, to_col: int) -> bool:
	status_msg = ""; last_overflowed = false; last_merged_uid = -1
	var src: Dictionary = find_item(uid)
	if src.is_empty() or (to_row != -1 and (to_row < 0 or to_row >= D.ROWS)): return false
	var owner: int = int(src.owner_row)
	var bag_row: int = (owner if owner >= 0 else selected_row) if to_row == -1 else to_row
	if Bag.is_core(str(src.item_id)) and to_row != -1 and to_row != owner: status_msg = "核心技能只能装备在所属角色行或放入技能书"; return false
	var cross: bool = to_row >= 0 and owner >= 0 and to_row != owner and not bool(src.free)
	if cross and gifts_left <= 0: status_msg = GIFT_LIMIT_MSG; return false
	var cols: Array[int] = unlocked_cols()
	if to_row >= 0 and cols.is_empty(): return false
	var lo: int = 0 if to_row == -1 else cols[0]; var hi: int = D.STASH_SLOTS - 1 if to_row == -1 else cols[cols.size() - 1]
	var res: Dictionary = Bag.solve_track(stash_of(bag_row) if to_row == -1 else row_items(to_row), lo, hi, src, to_col)
	if not bool(res.ok): return false
	var placed: Array = res.placed; var overflow: Array = res.overflow; var merge_uid: int = int(res.merge_uid)
	if merge_uid >= 0:
		var dst: Dictionary = find_item(merge_uid)
		Bag.merge_into(dst, src); _remove_uid(uid); last_merged_uid = merge_uid
		if cross: gifts_left -= 1
		_sync_event_sub_options(); sync_preview_sim(); return true
	if not overflow.is_empty():
		if to_row == -1: status_msg = "技能书空间不足"; return false
		var base: Array[Dictionary] = stash_of(to_row); _drop(base, uid)
		var packed: Dictionary = Bag.pack_into_stash(base, overflow)
		if not bool(packed.ok): status_msg = "技能书空间不足，无法推挤腾位"; return false
		for ov: Dictionary in overflow: _drop(loadout, int(ov.uid))
		stashes[to_row] = packed.stash; last_overflowed = true
	var src_col: int = -1
	for p: Dictionary in placed:
		if int(p.uid) == uid: src_col = int(p.col)
		else: _set_col(int(p.uid), int(p.col))
	_remove_uid(uid)
	src["row"] = to_row; src["col"] = src_col
	if to_row == -1:
		if owner < 0: src["owner_row"] = bag_row
		stashes[bag_row].append(src)
	else: src["owner_row"] = to_row; src["free"] = false; loadout.append(src)
	if cross: gifts_left -= 1
	_sync_event_sub_options(); sync_preview_sim(); return true

func buy_offer(row: int, offer_idx: int) -> bool:
	if row < 0 or row >= D.ROWS or row >= shops.size(): return false
	return _take_offer(row, shops[row], offer_idx)
## 商店/事件商店通用购买：同阶已有技能自动 +1 阶，否则放入棋盘或技能书。
func _take_offer(row: int, offers: Array, offer_idx: int) -> bool:
	status_msg = ""; last_overflowed = false; last_merged_uid = -1
	if offer_idx < 0 or offer_idx >= offers.size(): return false
	var offer: Dictionary = offers[offer_idx]; var item_id: String = str(offer.get("item_id", "")); var tier: int = int(offer.get("tier", 0)); var price: int = offer_price(offer, row)
	if not D.ITEMS.has(item_id) or int(roster[row].gold) < price: return false
	if not _merge_same_tier(row, item_id, tier):
		if _place_board(row, item_id, tier, false).is_empty():
			if not _stash_item(row, Bag.make_item(_new_uid(), item_id, -1, 0, tier, row)): status_msg = "该行与技能书空间均已满"; return false
			last_overflowed = true
	_gold(row, -price); offers[offer_idx] = {}; sync_preview_sim(); return true
## 奖励技能发放：棋盘与技能书全满时按售价折算金币返还，绝不吞件。
func _grant_reward(row: int, item_id: String, tier: int) -> String:
	if _grant_item(row, item_id, tier, false): return ""
	var nm: String = str(D.ITEMS.get(item_id, {}).get("name", item_id))
	if item_id == "": return "技能书与矩阵已满，奖励已失效"
	var gold: int = item_sell_price(item_id, maxi(tier, 0))
	_gold(row, gold)
	return "技能书与矩阵已满，「%s」已折算为 +%d 金" % [nm, gold]
func sell_item(uid: int) -> bool:
	status_msg = ""
	var it: Dictionary = find_item(uid); var tier: int = clampi(int(it.get("tier", 0)), 0, D.Tier.DIAMOND)
	if it.is_empty(): return false
	if Bag.is_core(str(it.item_id)): status_msg = "核心技能不可遗忘"; return false
	var price: int = maxi(1, int(round(float(D.ITEMS[str(it.item_id)].cost) * TIER_SELL_MULT[tier])))
	_gold(int(it.owner_row) if int(it.owner_row) >= 0 else selected_row, price); _remove_uid(uid); _sync_event_sub_options(); sync_preview_sim(); return true
func set_item_condition(uid: int, cond: String) -> bool:
	var it: Dictionary = find_item(uid)
	if it.is_empty(): return false
	if str(D.ITEMS[str(it.item_id)].category) != "TACTIC" or not (D.ITEMS[str(it.item_id)].selectable_conditions as Array).has(cond): return false
	it["condition"] = cond; sync_preview_sim(); return true

func start_battle(seed_override: int = -1) -> void:
	if seed_override >= 0: combat_seed = seed_override
	_sync_sim_seed()
	sim.call("start_combat")
	phase = "combat"
func on_battle_finished() -> void:
	if sim == null: return
	var res: String = str(sim.get("result"))
	if res == "wipe": phase = "wipe" if revive_coins > 0 else "gameover"; return
	if res != "win": return
	discount_active = false; boss_hp_mult = 1.0; var node: Dictionary = current_node()
	if bool(node.get("final_boss", false)): phase = "victory"; return
	for h: Dictionary in roster: h["discount"] = false; h["free_reroll"] = false
	_pay_all(int(node.get("gold", 0)))
	for r: int in D.ROWS: gain_xp(r, int(node.get("xp", 2)))
	sync_preview_sim()
	var loot_act: int = int(node.get("loot_act", 0))
	if loot_act > 0: boss_drop = _make_boss_drop(loot_act); phase = "boss_drop"; return
	_advance_next_node()
func _make_boss_drop(act: int) -> Dictionary:
	var artifact: bool = act == 2
	var tier: int = D.Tier.GOLD
	var pool: Array = D.ARTIFACTS if artifact else D.ITEMS.keys().filter(func(id: String) -> bool: return not bool(D.ITEMS[id].is_core) and not bool(D.ITEMS[id].is_artifact) and int(D.ITEMS[id].size) < 3 and int(D.ITEMS[id].get("min_tier", 0)) <= tier)
	return {"item_id": str(pool[rng.randi_range(0, pool.size() - 1)]), "tier": tier, "sell_gold": 22 if artifact else 16, "act": act}
func _boss_drop_done() -> void:
	for it: Dictionary in loadout + all_stash_items():
		if Bag.is_core(str(it.item_id)) and int(it.tier) < D.Tier.GOLD: it["tier"] = int(it.tier) + 1
	boss_drop = {}; _advance_next_node()
func assign_boss_drop(target_row: int) -> bool:
	if boss_drop.is_empty() or str(phase) != "boss_drop" or target_row < 0 or target_row >= D.ROWS: return false
	status_msg = ""; last_overflowed = false; last_merged_uid = -1
	var item_id: String = str(boss_drop.item_id); var tier: int = int(boss_drop.tier)
	var next_cols: Array[int] = []; next_cols.assign(D.ACT_UNLOCKED_COLS.get(mini(int(boss_drop.act) + 1, 3), []))
	if not _merge_same_tier(target_row, item_id, tier) and _place_board_cols(target_row, item_id, tier, false, next_cols).is_empty():
		if not _stash_item(target_row, Bag.make_item(_new_uid(), item_id, -1, 0, tier, target_row)): status_msg = "目标行与技能书空间均已满，无法分配该首领秘典"; return false
		last_overflowed = true
	_boss_drop_done(); sync_preview_sim(); return true
func sell_boss_drop(host_row: int = 0) -> bool:
	if boss_drop.is_empty() or str(phase) != "boss_drop": return false
	var total: int = int(boss_drop.sell_gold); var each: int = total / D.ROWS; var rem: int = total % D.ROWS
	for r: int in D.ROWS: _gold(r, each)
	_gold(clampi(host_row, 0, D.ROWS - 1), rem)
	_boss_drop_done(); sync_preview_sim(); return true

## ── 个人随机 3 选 1 奇遇（大巴扎式统一事件流）──────────────────────────────────
func _blank_event() -> Dictionary:
	return {"done": false, "choices": [], "picked": "", "sub_kind": "", "sub_options": [], "result_text": "", "shop_kind": "", "trainer_id": "", "enchant_id": "", "reroll_cost": 0, "rerolls_left": 0}
func all_personal_events_done() -> bool: return personal_events.size() == D.ROWS and personal_events.all(func(e: Dictionary) -> bool: return bool(e.get("done", false)))
func _check_personal_events_complete() -> void:
	if all_personal_events_done(): _advance_next_node()
func _strip_used(weights: Dictionary, used: Array[String]) -> void:
	for k: String in used:
		if weights.has(k): weights.erase(k)
func _weighted_pick(weights: Dictionary) -> String:
	var total: int = 0
	for k: String in weights: total += int(weights[k])
	if total <= 0: return ""
	var roll: int = rng.randi_range(1, total)
	for k: String in weights:
		roll -= int(weights[k])
		if roll <= 0: return k
	return ""
func _event_row_of_choice(row: int) -> Array[String]:
	var act: int = current_act(); var step: int = int(current_node().get("step", 0))
	var out: Array[String] = []
	var first: Dictionary = {"shop_role": 5, "shop_support": 2, "shop_heavy": 2, "shop_cross": 1}
	if act >= 3: first["shop_high"] = 2
	out.append(_weighted_pick(first))
	var second: Dictionary = {"blacksmith": 4, "event_tactical_drill": 3, "event_relic_vault": 3, "class_mentor": 1, "trainer_offense": 1, "trainer_defense": 1, "trainer_tempo": 1}
	if act >= 2 and int(roster[row].get("altar_used_act", 0)) < act: second["altar_enchant"] = 3
	_strip_used(second, out)
	out.append(_weighted_pick(second))
	var third: Dictionary = {"training": 2, "rest": 2, "gamble": 2, "cross_class": 2, "raid_supply": 2, "mystery_item": 2, "shop_discount": 1, "event_tactical_drill": 1, "skill_trainer": 1}
	var once: Array = roster[row].get("once_events", [])
	if not once.has("event_forge_buff"): third["event_forge_buff"] = 2
	if not once.has("event_apothecary"): third["event_apothecary"] = 2
	if not once.has("event_war_horn"): third["event_war_horn"] = 2
	if not once.has("event_field_medic"): third["event_field_medic"] = 2
	_strip_used(third, out)
	out.append(_weighted_pick(third))
	return out
func _remember_once(row: int, event_id: String) -> void:
	var once: Array = roster[row].get("once_events", [])
	if not once.has(event_id): once.append(event_id)
	roster[row]["once_events"] = once
func choose_personal_event(row: int, event_id: String) -> bool:
	if str(phase) != "personal_event" or row < 0 or row >= D.ROWS or row >= personal_events.size(): return false
	var ev: Dictionary = personal_events[row]
	if bool(ev.done) or not (ev.choices as Array).has(event_id) or not D.PERSONAL_EVENTS.has(event_id): return false
	ev["picked"] = event_id
	match event_id:
		"shop_role", "shop_support", "shop_heavy", "shop_cross", "shop_high":
			var offers: Array = _event_shop_offers(row, event_id)
			if offers.is_empty(): _gold(row, 8); _finish_event(row, "无可售技能，改为获得 8 金")
			else:
				ev["sub_kind"] = "shop_visit"; ev["shop_kind"] = event_id; ev["sub_options"] = offers
				ev["reroll_cost"] = D.REROLL_COST; ev["rerolls_left"] = 2
		"trainer_offense", "trainer_defense", "trainer_tempo", "skill_trainer", "class_mentor":
			var cands: Array = _trainer_candidates(row, event_id)
			if cands.is_empty(): _gold(row, 6); _finish_event(row, "天赋已满阶，改为获得 6 金")
			else:
				ev["sub_kind"] = "trainer"; ev["trainer_id"] = event_id; ev["sub_options"] = cands
				ev["reroll_cost"] = D.REROLL_COST; ev["rerolls_left"] = 1
		"altar_enchant":
			if current_act() < 2: return false
			var ekeys: Array = D.ENCHANTS.keys()
			var eid: String = str(ekeys[rng.randi_range(0, ekeys.size() - 1)])
			var uids: Array = _row_uids(row)
			if uids.is_empty(): _gold(row, 6); _finish_event(row, "无可附魔技能，改为获得 6 金")
			else:
				ev["sub_kind"] = "altar_enchant"; ev["enchant_id"] = eid; ev["sub_options"] = uids
		"event_forge_buff":
			var pb: Dictionary = roster[row].get("perm_buffs", {"dmg": 0, "shield": 0, "heal": 0, "crit": 0.0})
			pb["dmg"] = int(pb.get("dmg", 0)) + 10; roster[row]["perm_buffs"] = pb
			_remember_once(row, event_id); _finish_event(row, "本角色所有伤害类技能永久 +10 伤害")
		"event_apothecary":
			var pb2: Dictionary = roster[row].get("perm_buffs", {"dmg": 0, "shield": 0, "heal": 0, "crit": 0.0})
			pb2["shield"] = int(pb2.get("shield", 0)) + 5; pb2["heal"] = int(pb2.get("heal", 0)) + 5; roster[row]["perm_buffs"] = pb2
			_remember_once(row, event_id); _finish_event(row, "本角色所有护盾类技能永久 +5 护盾，治疗类技能永久 +5 治疗")
		"event_tactical_drill":
			gifts_left = mini(5, gifts_left + 1); _gold(row, 4); var td_logs: Array[String] = gain_xp(row, 2)
			_finish_event(row, "团队战术传授 +1，本角色 +4 金、+2 经验" + ("，" + "；".join(td_logs) if not td_logs.is_empty() else ""))
		"event_war_horn":
			var pb3: Dictionary = roster[row].get("perm_buffs", {"dmg": 0, "shield": 0, "heal": 0, "crit": 0.0})
			pb3["crit"] = float(pb3.get("crit", 0.0)) + 0.06; roster[row]["perm_buffs"] = pb3
			_remember_once(row, event_id); _finish_event(row, "本角色所有可暴击技能永久 +6％ 暴击率")
		"event_relic_vault":
			var vt: int = _act_max_tier(); var vid: String = _draw_role_item(row, vt)
			if vid == "":
				_gold(row, 8); _finish_event(row, "秘宝匣空空如也，获得 8 金")
			else:
				var vmsg: String = _grant_reward(row, vid, maxi(vt, int(D.ITEMS[vid].get("min_tier", 0))))
				_finish_event(row, vmsg if vmsg != "" else ("秘宝匣开启：习得「%s」" % str(D.ITEMS[vid].name)))
		"event_field_medic":
			roster[row]["max_hp_bonus"] = int(roster[row].max_hp_bonus) + 140
			var pb4: Dictionary = roster[row].get("perm_buffs", {"dmg": 0, "shield": 0, "heal": 0, "crit": 0.0})
			pb4["shield"] = int(pb4.get("shield", 0)) + 8; pb4["heal"] = int(pb4.get("heal", 0)) + 8; roster[row]["perm_buffs"] = pb4
			if revive_coins < D.REVIVE_COINS: revive_coins += 1
			_remember_once(row, event_id); _finish_event(row, "永久 +140 生命、护盾/治疗技能 +8，并回复 1 颗复活币")
		"shop_discount":
			_gold(row, 4); roster[row]["discount"] = true; roster[row]["free_reroll"] = true; roll_shop(row); _finish_event(row, "获得 4 金，本轮研习 6 折并免费刷新")
		"training":
			_gold(row, 3); var logs: Array[String] = gain_xp(row, 3)
			_finish_event(row, "获得 3 金、3 经验" + ("，" + "；".join(logs) if not logs.is_empty() else ""))
		"mystery_item":
			var t: int = _act_tier(); var mid: String = _draw_role_item(row, t)
			if mid != "": t = maxi(t, int(D.ITEMS[mid].get("min_tier", 0)))
			var miss_msg: String = _grant_reward(row, mid, t); _gold(row, 2)
			_finish_event(row, (miss_msg + "，另得 2 金") if miss_msg != "" else ("获得「%s」与 2 金" % str(D.ITEMS[mid].name)))
		"rest":
			roster[row]["max_hp_bonus"] = int(roster[row].max_hp_bonus) + 110
			if revive_coins < D.REVIVE_COINS: revive_coins += 1
			_finish_event(row, "永久 +110 最大生命")
		"raid_supply":
			_pay_all(4); roster[row]["max_hp_bonus"] = int(roster[row].max_hp_bonus) + 70; roster[row]["free_reroll"] = true
			_finish_event(row, "全队各得 4 金，本角色 +70 最大生命与 1 次免费刷新")
		"gamble":
			_gold(row, 11); roster[row]["free_reroll"] = true
			_finish_event(row, "获得 11 金与 1 次免费刷新")
		"cross_class":
			var max_t: int = _act_max_tier()
			var tiers: Array = D.ACT_SHOP_TIERS.get(current_act(), [0, 0, 0, 0])
			var others: Array = D.ITEMS.keys().filter(func(id: String) -> bool: return str(D.ITEMS[id].pool_role) != str(D.CORES[str(roster[row].core_id)].role) and not bool(D.ITEMS[id].is_core) and not bool(D.ITEMS[id].is_artifact) and int(D.ITEMS[id].size) < 3 and int(D.ITEMS[id].get("min_tier", 0)) <= max_t and not (int(D.ITEMS[id].get("min_tier", 0)) >= D.Tier.DIAMOND and _min_owned_tier(row, id) >= D.Tier.DIAMOND))
			var opts: Array = []
			for i: int in mini(3, others.size()):
				var pick: Array = _draw_tiered(others, 0, max_t, tiers)
				if pick.is_empty(): break
				var id: String = str(pick[0]); others.erase(id)
				opts.append({"item_id": id, "tier": _clamp_offer_tier(row, id, int(pick[1]))})
			if opts.is_empty(): _gold(row, 8); _finish_event(row, "无可抽取技能，改为获得 8 金")
			else: ev["sub_kind"] = "cross_class"; ev["sub_options"] = opts
		"blacksmith":
			var uids2: Array = _upgradable_uids(row)
			if uids2.is_empty():
				_gold(row, 8); _finish_event(row, "技能已满阶，改为获得 8 金")
			else: ev["sub_kind"] = "blacksmith"; ev["sub_options"] = uids2
	sync_preview_sim(); _check_personal_events_complete(); return true
func _event_shop_active(row: int) -> bool:
	return str(phase) == "personal_event" and row >= 0 and row < D.ROWS and row < personal_events.size() and not bool(personal_events[row].get("done", false)) and str(personal_events[row].get("sub_kind", "")) == "shop_visit"
func buy_event_offer(row: int, offer_idx: int) -> bool:
	if not _event_shop_active(row): return false
	return _take_offer(row, personal_events[row]["sub_options"], offer_idx)
func buy_event_offer_at(row: int, offer_idx: int, to_row: int, to_col: int) -> bool:
	if not _event_shop_active(row): return false
	var ev: Dictionary = personal_events[row]; var opts: Array = ev.get("sub_options", [])
	if offer_idx < 0 or offer_idx >= opts.size() or (to_row != -1 and to_row != row): return false
	var offer: Dictionary = opts[offer_idx]; var item_id: String = str(offer.get("item_id", "")); var tier: int = int(offer.get("tier", 0))
	if not D.ITEMS.has(item_id) or int(roster[row].gold) < offer_price(offer, row): return false
	if not _place_external_at(row, item_id, tier, to_row, maxi(0, to_col), false): return false
	_gold(row, -offer_price(offer, row)); opts[offer_idx] = {}; sync_preview_sim(); return true
func reroll_event_shop(row: int) -> bool:
	if not _event_shop_active(row): return false
	var ev: Dictionary = personal_events[row]
	if int(ev.get("rerolls_left", 0)) <= 0: return false
	var cost: int = int(ev.get("reroll_cost", D.REROLL_COST))
	if int(roster[row].gold) < cost: return false
	_gold(row, -cost); ev["sub_options"] = _event_shop_offers(row, str(ev.get("shop_kind", "shop_role")))
	ev["rerolls_left"] = int(ev["rerolls_left"]) - 1; sync_preview_sim(); return true
func reroll_event_trainer(row: int) -> bool:
	if str(phase) != "personal_event" or row < 0 or row >= D.ROWS or row >= personal_events.size(): return false
	var ev: Dictionary = personal_events[row]
	if bool(ev.get("done", false)) or str(ev.get("sub_kind", "")) != "trainer": return false
	if int(ev.get("rerolls_left", 0)) <= 0: return false
	var cost: int = int(ev.get("reroll_cost", D.REROLL_COST))
	if int(roster[row].gold) < cost: return false
	_gold(row, -cost); ev["sub_options"] = _trainer_candidates(row, str(ev.get("trainer_id", "")))
	ev["rerolls_left"] = int(ev["rerolls_left"]) - 1; sync_preview_sim(); return true
func leave_personal_event(row: int) -> bool:
	if str(phase) != "personal_event" or row < 0 or row >= D.ROWS or row >= personal_events.size(): return false
	var ev: Dictionary = personal_events[row]
	if bool(ev.get("done", false)) or str(ev.get("sub_kind", "")) == "": return false
	var nm: String = str(D.PERSONAL_EVENTS.get(str(ev.get("picked", "")), {}).get("name", ""))
	_finish_event(row, "结束「%s」" % nm if nm != "" else "结束本次奇遇")
	sync_preview_sim(); _check_personal_events_complete(); return true
func _upgradable_uids(row: int) -> Array:
	var out: Array = []
	for it: Dictionary in row_items(row) + stash_of(row):
		if not D.ITEMS.has(str(it.get("item_id", ""))): continue
		if int(it.tier) < D.Tier.DIAMOND: out.append(int(it.uid))
	return out
func _row_uids(row: int) -> Array:
	var out: Array = []
	for it: Dictionary in row_items(row) + stash_of(row): out.append(int(it.uid))
	return out
## 奇遇期卖卡 / 移卡后同步铁匠铺与附魔祭坛的合法 uid（剔除已卖出 / 转走，补充新入行）。
func _sync_event_sub_options() -> void:
	if str(phase) != "personal_event": return
	for row: int in mini(personal_events.size(), D.ROWS):
		var ev: Dictionary = personal_events[row]
		var sk: String = str(ev.get("sub_kind", ""))
		if sk != "blacksmith" and sk != "altar_enchant": continue
		var legal: Array = _upgradable_uids(row) if sk == "blacksmith" else _row_uids(row)
		var keep: Array = (ev.get("sub_options", []) as Array).filter(func(u: Variant) -> bool: return legal.has(int(u)))
		for u: Variant in legal:
			if not keep.has(int(u)): keep.append(int(u))
		ev["sub_options"] = keep
func _act_max_tier() -> int: return int(D.ACT_MAX_TIER.get(current_act(), 1))
func _act_tier() -> int:
	var tiers: Array = D.ACT_SHOP_TIERS.get(current_act(), [0, 0, 0, 0]); var idx: int = _pick(tiers)
	return maxi(0, idx if idx >= 0 else 0)
## 按分幕品阶曲线抽 1 件：先过滤 min_tier <= max_t，再优先取 min_tier <= 实掷品阶；返回 [id, tier]。
func _draw_tiered(pool: Array, min_t: int, max_t: int, weights: Array = []) -> Array:
	var legal: Array = pool.filter(func(id: String) -> bool: return int(D.ITEMS[id].get("min_tier", 0)) <= max_t)
	if legal.is_empty(): return []
	var rolled: int = _pick(weights) if not weights.is_empty() else rng.randi_range(0, D.Tier.DIAMOND)
	rolled = clampi(maxi(rolled, min_t), 0, max_t)
	var cands: Array = legal.filter(func(id: String) -> bool: return int(D.ITEMS[id].get("min_tier", 0)) <= rolled)
	if cands.is_empty():
		var fid: String = str(legal[rng.randi_range(0, legal.size() - 1)])
		return [fid, clampi(maxi(rolled, int(D.ITEMS[fid].get("min_tier", 0))), 0, D.Tier.DIAMOND)]
	return [str(cands[rng.randi_range(0, cands.size() - 1)]), clampi(rolled, 0, D.Tier.DIAMOND)]
## 从本职业常规池抽 1 件技能；rolled 为本次品阶，低品阶不抽到高 min_tier 物品。
func _draw_role_item(row: int, rolled: int = -1) -> String:
	var role: String = str(D.CORES[str(roster[row].core_id)].role)
	var max_t: int = _act_max_tier()
	var pool: Array = D.ITEMS.keys().filter(func(id: String) -> bool: return str(D.ITEMS[id].pool_role) == role and not bool(D.ITEMS[id].is_core) and not bool(D.ITEMS[id].is_artifact) and int(D.ITEMS[id].size) < 3 and int(D.ITEMS[id].get("min_tier", 0)) <= max_t and not (int(D.ITEMS[id].get("min_tier", 0)) >= D.Tier.DIAMOND and _min_owned_tier(row, id) >= D.Tier.DIAMOND))
	if pool.is_empty(): return ""
	var tier: int = maxi(0, rolled if rolled >= 0 else _act_tier())
	var cands: Array = pool.filter(func(id: String) -> bool: return int(D.ITEMS[id].get("min_tier", 0)) <= tier)
	if cands.is_empty(): cands = pool
	return str(cands[rng.randi_range(0, cands.size() - 1)])
## 事件商店货架：按幕封顶 min_tier；shop_high 仅第三幕且金 / 钻阶；纯钻件满钻后跳过。
func _event_shop_offers(row: int, kind: String) -> Array:
	var role: String = str(D.CORES[str(roster[row].core_id)].role)
	var max_t: int = _act_max_tier()
	var min_t: int = D.Tier.GOLD if kind == "shop_high" else 0
	if kind == "shop_high" and current_act() < 3: return []
	var pool: Array = []
	for id: String in D.ITEMS:
		var def: Dictionary = D.ITEMS[id]
		if bool(def.get("is_core", false)) or int(def.get("min_tier", 0)) > max_t: continue
		var sz: int = int(def.size); var artifact: bool = bool(def.get("is_artifact", false))
		match kind:
			"shop_role":
				if sz > 2 or artifact or str(def.pool_role) != role: continue
			"shop_support":
				if sz > 2 or artifact: continue
				var support: bool = str(def.category) in ["ARMOR", "TOTEM", "TACTIC"]
				for tg: Variant in def.get("tags", []):
					if ["护盾", "治疗", "再生", "加速", "充能", "减益", "光环"].has(str(tg)): support = true
				for k: String in ["t_shield", "t_heal", "t_charge", "t_buff", "t_bonus"]:
					if def.has(k): support = true
				if not support: continue
			"shop_heavy":
				if sz < 2: continue
			"shop_cross":
				if sz > 2 or artifact or str(def.pool_role) == role: continue
			"shop_high":
				if sz > 2 or artifact: continue
			_:
				if sz > 2 or artifact or str(def.pool_role) != role: continue
		pool.append(id)
	var filtered: Array = pool.filter(func(id: String) -> bool: return _min_owned_tier(row, id) < D.Tier.DIAMOND)
	if filtered.is_empty(): filtered = pool.filter(func(id: String) -> bool: return int(D.ITEMS[id].get("min_tier", 0)) < D.Tier.DIAMOND)
	var weights: Array = [0, 0, 1, 1] if kind == "shop_high" else D.ACT_SHOP_TIERS.get(current_act(), [0, 0, 0, 0])
	var count: int = 4 if kind == "shop_role" else 3
	var out: Array = []
	while out.size() < count and not filtered.is_empty():
		var pick: Array = _draw_tiered(filtered, min_t, max_t, weights)
		if pick.is_empty(): break
		var id: String = str(pick[0]); filtered.erase(id)
		out.append(_offer(id, _clamp_offer_tier(row, id, int(pick[1]))))
	return out
## 导师候选：本机制族内未满钻阶的天赋；未拥有者需 starting_tier <= 当前幕上限，已拥有者可直接升阶。
func _trainer_entry(row: int, sid: String) -> Dictionary:
	var cur: int = hero_skill_tier(row, sid)
	return {"id": sid, "tier": cur if cur >= 0 else _skill_roll_tier(sid), "upgrade": cur >= 0, "next_tier": cur + 1}
func _trainer_candidates(row: int, trainer_id: String) -> Array:
	var tag: String = str(D.TRAINERS.get(trainer_id, {}).get("role", ""))
	var hero_role: String = str(D.CORES[str(roster[row].core_id)].role)
	var max_t: int = _act_max_tier()
	# 只给本职业专属 + 通用天赋；通用 role == ""，绝不混入其他职业专属。
	var pool: Array = D.SKILLS.keys().filter(func(id: String) -> bool:
		var role: String = str(D.SKILLS[id].get("role", ""))
		return (role == "" or role == hero_role) and (tag == "" or str(D.SKILLS[id].get("tag", "")) == tag) and hero_skill_tier(row, id) < D.Tier.DIAMOND and (hero_skill_tier(row, id) >= 0 or int(D.SKILLS[id].get("starting_tier", 0)) <= max_t))
	var out: Array = []
	var excl: Array = pool.filter(func(id: String) -> bool: return hero_role != "" and str(D.SKILLS[id].get("role", "")) == hero_role)
	var rest: Array = pool.filter(func(id: String) -> bool: return not excl.has(id))
	if trainer_id == "class_mentor":
		# 职业宗师：先抽完本职业专属，不足 3 个再用通用补足。
		while out.size() < 3 and not excl.is_empty(): out.append(_trainer_entry(row, str(excl.pop_at(rng.randi_range(0, excl.size() - 1)))))
		while out.size() < 3 and not rest.is_empty(): out.append(_trainer_entry(row, str(rest.pop_at(rng.randi_range(0, rest.size() - 1)))))
		return out
	# 其余导师：职业专属权重 2、通用权重 1，随机抽 3 个不重复。
	while out.size() < 3 and not pool.is_empty():
		var total: int = 0
		for id in pool: total += 2 if excl.has(id) else 1
		var roll: int = rng.randi_range(1, total)
		var sid: String = str(pool[pool.size() - 1])
		for id in pool:
			roll -= 2 if excl.has(id) else 1
			if roll <= 0: sid = str(id); break
		pool.erase(sid)
		out.append(_trainer_entry(row, sid))
	return out
## 发放/自动合成（只与同阶已有技能合成 +1 阶，否则入棋盘或背包）。
func _grant_item(row: int, item_id: String, tier: int, free: bool) -> bool:
	if not D.ITEMS.has(item_id): return false
	if _merge_same_tier(row, item_id, tier): return true
	if _place_board(row, item_id, tier, free).is_empty():
		if not _stash_item(row, Bag.make_item(_new_uid(), item_id, -1, 0, tier, row, free)): return false
		last_overflowed = true
	return true
func _finish_event(row: int, text: String) -> void:
	var ev: Dictionary = personal_events[row]; ev["done"] = true; ev["result_text"] = text; ev["sub_kind"] = ""; ev["sub_options"] = []
func choose_personal_sub(row: int, pick: Variant) -> bool:
	if str(phase) != "personal_event" or row < 0 or row >= D.ROWS or row >= personal_events.size(): return false
	var ev: Dictionary = personal_events[row]
	if bool(ev.done): return false
	var sk: String = str(ev.sub_kind); var opts: Array = ev.sub_options
	if sk == "cross_class":
		var idx: int = int(pick)
		if idx < 0 or idx >= opts.size(): return false
		var o: Dictionary = opts[idx]; var cid: String = str(o.item_id); var ctier: int = int(o.tier)
		var cmsg: String = _grant_reward(row, cid, ctier)
		_finish_event(row, cmsg if cmsg != "" else ("获得「%s」" % str(D.ITEMS[cid].name)))
	elif sk == "trainer" or sk == "skill_trainer":
		var sid: String = ""
		var offered: int = -1
		if pick is String:
			sid = str(pick)
			var found: bool = false
			for o2: Variant in opts:
				if o2 is Dictionary:
					if str(o2.get("id", "")) == sid: found = true; offered = int(o2.get("tier", -1)); break
				elif str(o2) == sid: found = true; break
			if not found: return false
		else:
			var idx2: int = int(pick)
			if idx2 < 0 or idx2 >= opts.size(): return false
			var o3: Variant = opts[idx2]
			if o3 is Dictionary: sid = str(o3.get("id", "")); offered = int(o3.get("tier", -1))
			else: sid = str(o3)
		if not D.SKILLS.has(sid): return false
		_finish_event(row, grant_skill(row, sid, offered))
	elif sk == "altar_enchant":
		var eid: String = str(ev.get("enchant_id", "")); var uid: int = int(pick)
		if not opts.has(uid) or not D.ENCHANTS.has(eid): return false
		var it: Dictionary = find_item(uid)
		if it.is_empty(): return false
		it["enchant"] = eid; roster[row]["altar_used_act"] = current_act()
		_finish_event(row, "为「%s」附上%s" % [str(D.ITEMS[str(it.item_id)].name), str(D.ENCHANTS[eid].name)])
	elif sk == "blacksmith":
		var it2: Dictionary = find_item(int(pick))
		if it2.is_empty() or int(it2.tier) >= D.Tier.DIAMOND or not opts.has(int(pick)): return false
		it2["tier"] = int(it2.tier) + 1
		_finish_event(row, "「%s」升至%s阶" % [str(D.ITEMS[it2.item_id].name), str(D.TIER_NAMES[int(it2.tier)])])
	else: return false
	sync_preview_sim(); _check_personal_events_complete(); return true
func auto_finish_row_event(row: int) -> void:
	if row < 0 or row >= D.ROWS or row >= personal_events.size() or bool(personal_events[row].get("done", false)): return
	var ev: Dictionary = personal_events[row]
	if str(ev.get("picked", "")) == "":
		for id: String in ["shop_role", "shop_high", "altar_enchant", "class_mentor", "trainer_offense", "trainer_defense", "trainer_tempo", "skill_trainer", "shop_support", "blacksmith", "event_relic_vault", "shop_heavy", "shop_cross", "event_field_medic", "event_war_horn", "event_forge_buff", "event_apothecary", "raid_supply", "event_tactical_drill", "training", "mystery_item", "shop_discount", "gamble", "rest", "cross_class"]:
			if (ev.choices as Array).has(id):
				if choose_personal_event(row, id): break
		if not bool(ev.get("done", false)) and str(ev.get("picked", "")) == "" and not (ev.choices as Array).is_empty():
			choose_personal_event(row, str(ev.choices[0]))
		ev = personal_events[row]
	if bool(ev.get("done", false)): return
	var sk: String = str(ev.get("sub_kind", "")); var opts: Array = ev.get("sub_options", [])
	if sk == "shop_visit": leave_personal_event(row)
	elif sk == "trainer" or sk == "skill_trainer":
		if not opts.is_empty(): choose_personal_sub(row, 0)
		else: leave_personal_event(row)
	elif sk == "altar_enchant":
		if not opts.is_empty(): choose_personal_sub(row, int(opts[0]))
		else: leave_personal_event(row)
	elif sk == "cross_class":
		if opts.is_empty() or not choose_personal_sub(row, 0): leave_personal_event(row)
	elif sk == "blacksmith":
		var done: bool = not opts.is_empty() and choose_personal_sub(row, int(opts[0]))
		if not done:
			for u: Variant in _upgradable_uids(row):
				if choose_personal_sub(row, int(u)): done = true; break
		if not done: _gold(row, 8); _finish_event(row, "技能已满阶，改为获得 8 金")
	if not bool(personal_events[row].get("done", false)) and str(personal_events[row].get("sub_kind", "")) != "":
		leave_personal_event(row)

func retry_after_wipe() -> bool:
	if revive_coins <= 0: return false
	revive_coins -= 1; phase = "prep"; sync_preview_sim(); return true

func _enter_current_node() -> void:
	if str(current_node().get("type", "")) == "personal_event":
		for r: int in D.ROWS: personal_events[r] = _blank_event(); personal_events[r]["choices"] = _event_row_of_choice(r)
		phase = "personal_event"
	else: phase = "prep"
func _advance_next_node() -> void:
	var old_act: int = current_act()
	node_idx = mini(node_idx + 1, D.CAMPAIGN.size() - 1)
	if current_act() > old_act: gifts_left = ACT_GIFTS
	for r: int in D.ROWS: roll_shop(r)
	_enter_current_node(); sync_preview_sim()
func _new_uid() -> int: next_uid += 1; return next_uid - 1
func _gold(row: int, delta: int) -> void: roster[row]["gold"] = int(roster[row]["gold"]) + delta
func _pay_all(amount: int) -> void:
	for h: Dictionary in roster: _gold(int(h.row), amount)
func _swap_row(r: int, r1: int, r2: int) -> int: return r2 if r == r1 else (r1 if r == r2 else r)
func _drop(items: Array[Dictionary], uid: int) -> void: items.assign(items.filter(func(it: Dictionary) -> bool: return int(it.uid) != uid))
func _remove_uid(uid: int) -> void:
	_drop(loadout, uid)
	for r: int in D.ROWS: stashes[r] = stashes[r].filter(func(it: Dictionary) -> bool: return int(it.uid) != uid)
func _set_col(uid: int, col: int) -> void: var it: Dictionary = find_item(uid); it["col"] = col
func _place_board(row: int, item_id: String, tier: int, free_item: bool) -> Dictionary: return _place_board_cols(row, item_id, tier, free_item, unlocked_cols())
func _place_board_cols(row: int, item_id: String, tier: int, free_item: bool, cols: Array[int]) -> Dictionary:
	var col: int = -1 if cols.is_empty() else Bag.find_free_col(row_items(row), cols[0], cols[cols.size() - 1], int(D.ITEMS[item_id].size))
	if col < 0: return {}
	var it: Dictionary = Bag.make_item(_new_uid(), item_id, row, col, tier, row, free_item); loadout.append(it); return it
func _stash_item(row: int, it: Dictionary) -> bool:
	var p: Dictionary = Bag.pack_into_stash(stash_of(row), [it])
	if bool(p.get("ok", false)): stashes[row] = p.stash
	return bool(p.get("ok", false))
func _pick(weights: Array) -> int:
	var total: int = weights.reduce(func(a: int, b: int) -> int: return a + b, 0)
	if total <= 0: return -1
	var roll: int = rng.randi_range(1, total)
	for i: int in weights.size():
		roll -= int(weights[i])
		if roll <= 0: return i
	return -1
func _offer(item_id: String, tier: int) -> Dictionary: return {"item_id": item_id, "tier": tier, "cost": int(round(float(D.ITEMS[item_id].cost) * TIER_COST_MULT[tier]))}

## 局域网同步快照：完整序列化一局全部可变状态（duplicate(true) 深拷贝，传输/还原互不影响）。
func export_snapshot() -> Dictionary:
	return {"node_idx": node_idx, "revive_coins": revive_coins, "phase": phase, "gifts_left": gifts_left, "roster": roster.duplicate(true), "loadout": loadout.duplicate(true), "stashes": stashes.duplicate(true), "relics": relics.duplicate(), "shops": shops.duplicate(true), "discount_active": discount_active, "free_reroll": free_reroll.duplicate(), "boss_hp_mult": boss_hp_mult, "hero_hp_mult": hero_hp_mult, "personal_events": personal_events.duplicate(true), "boss_drop": boss_drop.duplicate(true), "boss_map": boss_map.duplicate(true), "next_uid": next_uid, "combat_seed": combat_seed}
func import_snapshot(snap: Dictionary) -> void:
	node_idx = int(snap.get("node_idx", 0)); revive_coins = int(snap.get("revive_coins", D.REVIVE_COINS)); phase = str(snap.get("phase", "prep")); gifts_left = int(snap.get("gifts_left", ACT_GIFTS))
	roster.assign(snap.get("roster", [])); loadout.assign(snap.get("loadout", [])); stashes = [[], [], [], []]
	var src: Array = snap.get("stashes", [])
	for r: int in mini(D.ROWS, src.size()):
		for it: Dictionary in src[r]: stashes[r].append(it.duplicate(true))
	relics.assign(snap.get("relics", []))
	shops.clear()
	for row: Array in snap.get("shops", []): shops.append(row.duplicate(true))
	discount_active = bool(snap.get("discount_active", false)); free_reroll.assign(snap.get("free_reroll", [false, false, false, false]))
	boss_hp_mult = float(snap.get("boss_hp_mult", 1.0)); hero_hp_mult = float(snap.get("hero_hp_mult", 1.0))
	personal_events.assign(snap.get("personal_events", [])); boss_drop.assign(snap.get("boss_drop", {}))
	boss_map.clear()
	for k: Variant in snap.get("boss_map", {}): boss_map[int(k)] = int(snap["boss_map"][k])
	next_uid = int(snap.get("next_uid", 1)); combat_seed = int(snap.get("combat_seed", 2026))
	sync_preview_sim()
