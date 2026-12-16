extends RefCounted
## Raid Matrix（团队纵横矩阵）v0.2 局内经济 / 整备拖拽 / 商店 / 分赃箱 / 肉鸽节点 / 复活管理器。
## 纯逻辑零 UI；推挤、背包与合成底层运算全部委托 rm_bag.gd，sim 始终同步预览。
const D := preload("res://raid_matrix/rm_data.gd")
const Sim := preload("res://raid_matrix/rm_sim.gd")
const Bag := preload("res://raid_matrix/rm_bag.gd")
const SHOP_OFFERS := 4
const ACT_GIFTS := 3
const GIFT_LIMIT_MSG := "本幕跨行互赠次数已用完（每幕限 3 次）"
const TIER_COST_MULT: Array[float] = [1.0, 1.35, 1.8, 2.4]
const TIER_SELL_MULT: Array[float] = [0.5, 0.75, 1.1, 1.6]

var node_idx: int = 0; var revive_coins: int = D.REVIVE_COINS; var phase: String = "prep"; var selected_row: int = 0; var gifts_left: int = ACT_GIFTS
var status_msg: String = ""; var last_overflowed: bool = false; var last_merged_uid: int = -1; var rng := RandomNumberGenerator.new(); var next_uid: int = 1
var roster: Array[Dictionary] = []; var loadout: Array[Dictionary] = []; var stash_items: Array[Dictionary] = []; var relics: Array[String] = []
var combat_seed: int = 2026
var shops: Array[Array] = []; var discount_active: bool = false; var free_reroll: Array[bool] = [false, false, false, false]; var boss_hp_mult: float = 1.0; var hero_hp_mult: float = 1.0
var loot_items: Array[Dictionary] = []; var loot_act: int = 0; var event_choices: Array[String] = []; var altar_choices: Array[String] = []; var blacksmith_picks_left: int = 0
var blacksmith_to_diamond: bool = false; var sim: RefCounted = null

func current_node() -> Dictionary: return D.CAMPAIGN[clampi(node_idx, 0, D.CAMPAIGN.size() - 1)]
func current_act() -> int: return int(current_node().get("act", 1))
func stash_used_slots() -> int: return Bag.used_slots(stash_items)
func current_boss_idx() -> int:
	var hits: Array = D.CAMPAIGN.slice(clampi(node_idx, 0, D.CAMPAIGN.size() - 1)).filter(func(n: Dictionary) -> bool: return str(n.type) == "battle")
	return int(hits[0].boss_idx) if not hits.is_empty() else 0
func unlocked_cols() -> Array[int]:
	var cols: Array[int] = []; cols.assign(D.ACT_UNLOCKED_COLS.get(current_act(), [])); return cols
func row_items(row: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []; out.assign(loadout.filter(func(it: Dictionary) -> bool: return int(it.row) == row)); return out
func find_item(uid: int) -> Dictionary:
	var hit: Array = (loadout + stash_items).filter(func(it: Dictionary) -> bool: return int(it.uid) == uid)
	return hit[0] as Dictionary if not hit.is_empty() else {}
func offer_price(offer: Dictionary) -> int: return int(offer.get("cost", 0)) if offer.is_empty() or not discount_active else maxi(1, int(round(float(int(offer.get("cost", 0))) * 0.7)))
func item_sell_price(item_id: String, tier: int) -> int:
	if not D.ITEMS.has(item_id) or Bag.is_core(item_id): return 0
	return maxi(1, int(round(float(D.ITEMS[item_id].cost) * TIER_SELL_MULT[clampi(tier, 0, D.Tier.DIAMOND)])))
func is_gift_move(uid: int, to_row: int) -> bool:
	var it: Dictionary = find_item(uid)
	return to_row >= 0 and not it.is_empty() and not Bag.is_core(str(it.item_id)) and not bool(it.get("free", false)) and int(it.owner_row) >= 0 and to_row != int(it.owner_row)
func can_upgrade_offer(row: int, offer: Dictionary) -> bool: return row >= 0 and row < D.ROWS and D.ITEMS.has(str(offer.get("item_id", ""))) and not Bag.is_core(str(offer.get("item_id", ""))) and not _best_owned(row, str(offer.get("item_id", ""))).is_empty()

func new_run(seed_val: int = 2026) -> void:
	rng.seed = seed_val; node_idx = 0; revive_coins = D.REVIVE_COINS; phase = "prep"; selected_row = 0; next_uid = 1
	gifts_left = ACT_GIFTS; status_msg = ""; last_overflowed = false; last_merged_uid = -1; discount_active = false
	boss_hp_mult = 1.0; hero_hp_mult = 1.0; blacksmith_picks_left = 0; blacksmith_to_diamond = false; loot_act = 0; free_reroll = [false, false, false, false]
	roster.clear(); loadout.clear(); stash_items.clear(); relics.clear(); shops.clear(); loot_items.clear(); event_choices.clear(); altar_choices.clear(); var cols: Array[int] = unlocked_cols()
	for r: int in D.ROWS:
		var hid: String = D.HERO_ORDER[r]; var core_id: String = str(D.HEROES[hid].default_core_id)
		roster.append({"row": r, "hero_id": hid, "core_id": core_id, "gold": D.START_GOLD}); shops.append([])
		loadout.append(Bag.make_item(_new_uid(), str(D.CORES[core_id].core_item_id), r, cols[0], D.Tier.BRONZE))
		loadout.append(Bag.make_item(_new_uid(), D.STARTER_ITEMS[r], r, cols[1], D.Tier.BRONZE)); roll_shop(r)
	sync_preview_sim()
func _setup_sim(seed_val: int) -> void:
	var s := Sim.new()
	s.setup(current_boss_idx(), roster, loadout, seed_val, {"unlocked_cols": unlocked_cols(), "relics": relics, "boss_hp_mult": boss_hp_mult, "hero_hp_mult": hero_hp_mult})
	for i: int in mini(s.items.size(), loadout.size()): s.items[i]["uid"] = int(loadout[i].uid)
	sim = s
func _sync_sim_seed() -> void: _setup_sim(combat_seed)
func sync_preview_sim() -> void: _setup_sim(rng.randi())

func roll_shop(row: int) -> void:
	if row < 0 or row >= D.ROWS: return
	var core: Dictionary = D.CORES[str(roster[row].core_id)]; var ids: Array[String] = []; var wts: Array[int] = []
	for id: String in D.ITEMS:
		var w: int = int(core.shop_tag_weights.get(str(D.ITEMS[id].category), 0))
		if not bool(D.ITEMS[id].is_core) and not bool(D.ITEMS[id].is_artifact) and w > 0: ids.append(id); wts.append(w)
	var tiers: Array = D.ACT_SHOP_TIERS.get(current_act(), []); var out: Array = []
	for i: int in SHOP_OFFERS:
		if current_act() == 3 and rng.randf() < 0.05:
			out.append(_offer(D.ARTIFACTS[rng.randi_range(0, D.ARTIFACTS.size() - 1)], D.Tier.GOLD)); continue
		var pick: int = _pick(wts); var item_id: String = ids[pick] if pick >= 0 else ""
		out.append(_offer(item_id, maxi(0, _pick(tiers))) if item_id != "" else {})
	shops[row] = out
func reroll_shop(row: int) -> bool:
	if row < 0 or row >= D.ROWS: return false
	if free_reroll[row]: free_reroll[row] = false
	elif int(roster[row].gold) >= D.REROLL_COST: _gold(row, -D.REROLL_COST)
	else: return false
	roll_shop(row); return true
func swap_rows(r1: int, r2: int) -> bool:
	if r1 == r2 or r1 < 0 or r2 < 0 or r1 >= D.ROWS or r2 >= D.ROWS: return false
	var a: Dictionary = roster[r1]; roster[r1] = roster[r2]; roster[r2] = a
	roster[r1]["row"] = r1; roster[r2]["row"] = r2
	var b: Array = shops[r1]; shops[r1] = shops[r2]; shops[r2] = b
	var f: bool = free_reroll[r1]; free_reroll[r1] = free_reroll[r2]; free_reroll[r2] = f
	for it: Dictionary in loadout: it["row"] = _swap_row(int(it.row), r1, r2); it["owner_row"] = _swap_row(int(it.owner_row), r1, r2)
	for it: Dictionary in stash_items: it["owner_row"] = _swap_row(int(it.owner_row), r1, r2)
	sync_preview_sim(); return true

func preview_move(uid: int, to_row: int, to_col: int) -> Dictionary:
	var it: Dictionary = find_item(uid); var cols: Array[int] = unlocked_cols()
	if it.is_empty() or (to_row != -1 and (to_row < 0 or to_row >= D.ROWS or cols.is_empty())): return {"ok": false}
	if to_row == -1: return Bag.solve_track(stash_items, 0, D.STASH_SLOTS - 1, it, to_col)
	return Bag.solve_track(row_items(to_row), cols[0], cols[cols.size() - 1], it, to_col)
func move_item(uid: int, to_row: int, to_col: int) -> bool:
	status_msg = ""; last_overflowed = false; last_merged_uid = -1
	var src: Dictionary = find_item(uid)
	if src.is_empty() or (to_row != -1 and (to_row < 0 or to_row >= D.ROWS)): return false
	var owner: int = int(src.owner_row)
	if Bag.is_core(str(src.item_id)) and to_row != -1 and to_row != owner: status_msg = "专精核心只能装备在所属角色行或放入背包"; return false
	var cross: bool = to_row >= 0 and owner >= 0 and to_row != owner and not bool(src.free)
	if cross and gifts_left <= 0: status_msg = GIFT_LIMIT_MSG; return false
	var cols: Array[int] = unlocked_cols()
	if to_row >= 0 and cols.is_empty(): return false
	var lo: int = 0 if to_row == -1 else cols[0]; var hi: int = D.STASH_SLOTS - 1 if to_row == -1 else cols[cols.size() - 1]
	var res: Dictionary = Bag.solve_track(stash_items if to_row == -1 else row_items(to_row), lo, hi, src, to_col)
	if not bool(res.ok): return false
	var placed: Array = res.placed; var overflow: Array = res.overflow; var merge_uid: int = int(res.merge_uid)
	if merge_uid >= 0:
		var dst: Dictionary = find_item(merge_uid)
		Bag.merge_into(dst, src); _drop(loadout, uid); _drop(stash_items, uid); last_merged_uid = merge_uid
		if cross: gifts_left -= 1
		sync_preview_sim(); return true
	if not overflow.is_empty():
		if to_row == -1: status_msg = "备用背包空间不足"; return false
		var base: Array[Dictionary] = []; base.assign(stash_items); _drop(base, uid)
		var packed: Dictionary = Bag.pack_into_stash(base, overflow)
		if not bool(packed.ok): status_msg = "备用背包空间不足，无法推挤腾位"; return false
		for ov: Dictionary in overflow: _drop(loadout, int(ov.uid))
		stash_items.assign(packed.stash); last_overflowed = true
	var src_col: int = -1
	for p: Dictionary in placed:
		if int(p.uid) == uid: src_col = int(p.col)
		else: _set_col(int(p.uid), int(p.col))
	_drop(loadout, uid); _drop(stash_items, uid)
	src["row"] = to_row; src["col"] = src_col
	if to_row == -1: stash_items.append(src)
	else: src["owner_row"] = to_row; src["free"] = false; loadout.append(src)
	if cross: gifts_left -= 1
	sync_preview_sim(); return true

func buy_offer(row: int, offer_idx: int) -> bool:
	status_msg = ""; last_overflowed = false; last_merged_uid = -1
	if row < 0 or row >= D.ROWS or offer_idx < 0 or offer_idx >= shops[row].size(): return false
	var offer: Dictionary = shops[row][offer_idx]; var item_id: String = str(offer.get("item_id", "")); var tier: int = int(offer.get("tier", 0)); var price: int = offer_price(offer)
	if not D.ITEMS.has(item_id) or int(roster[row].gold) < price: return false
	if can_upgrade_offer(row, offer):
		var it: Dictionary = _best_owned(row, item_id)
		_gold(row, -price); it["tier"] = mini(maxi(int(it.tier), tier) + 1, D.Tier.DIAMOND); last_merged_uid = int(it.uid)
		shops[row][offer_idx] = {}; sync_preview_sim(); return true
	if _place_board(row, item_id, tier, false).is_empty():
		if not _stash_item(Bag.make_item(_new_uid(), item_id, -1, 0, tier, row)): status_msg = "该行与备用背包空间均已满"; return false
		last_overflowed = true
	_gold(row, -price); shops[row][offer_idx] = {}; sync_preview_sim(); return true
func sell_item(uid: int) -> bool:
	status_msg = ""
	var it: Dictionary = find_item(uid); var tier: int = clampi(int(it.get("tier", 0)), 0, D.Tier.DIAMOND)
	if it.is_empty(): return false
	if Bag.is_core(str(it.item_id)): status_msg = "专精核心不可出售"; return false
	var price: int = maxi(1, int(round(float(D.ITEMS[str(it.item_id)].cost) * TIER_SELL_MULT[tier])))
	_gold(int(it.owner_row) if int(it.owner_row) >= 0 else selected_row, price); _drop(loadout, uid); _drop(stash_items, uid); sync_preview_sim(); return true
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
	discount_active = false; free_reroll = [false, false, false, false]; boss_hp_mult = 1.0; var node: Dictionary = current_node()
	if bool(node.get("final_boss", false)): phase = "victory"; return
	_pay_all(int(node.get("gold", 0))); loot_act = int(node.get("loot_act", 0))
	if loot_act > 0: loot_items.clear(); _prepare_loot(loot_act); phase = "loot"; return
	_advance_next_node()
func assign_loot(loot_idx: int, target_row: int) -> bool:
	if loot_idx < 0 or loot_idx >= loot_items.size() or target_row < 0 or target_row >= D.ROWS: return false
	loot_items[loot_idx]["assigned_row"] = target_row; return true
func confirm_loot() -> bool:
	if loot_items.any(func(lt: Dictionary) -> bool: return int(lt.get("assigned_row", -1)) < 0 or int(lt.get("assigned_row", -1)) >= D.ROWS or not D.ITEMS.has(str(lt.get("item_id", "")))): return false
	status_msg = ""; last_merged_uid = -1
	var snapshot: Array = [loadout.duplicate(true), stash_items.duplicate(true), _new_uid()]
	var next_cols: Array[int] = unlocked_cols(); next_cols.assign(D.ACT_UNLOCKED_COLS.get(mini(current_act() + 1, 3), []))
	var overflowed: bool = false
	for lt: Dictionary in loot_items:
		var item_id: String = str(lt.item_id); var target: int = int(lt.assigned_row); var tier: int = int(lt.get("tier", D.Tier.BRONZE))
		var dup: Dictionary = _best_owned(target, item_id)
		if not dup.is_empty() and not bool(D.ITEMS[item_id].get("is_artifact", false)):
			dup["tier"] = mini(maxi(int(dup.tier), tier) + 1, D.Tier.DIAMOND); last_merged_uid = int(dup.uid)
			continue
		if _place_board_cols(target, item_id, tier, true, next_cols).is_empty():
			if not _stash_item(Bag.make_item(_new_uid(), item_id, -1, 0, tier, target, true)):
				loadout.assign(snapshot[0]); stash_items.assign(snapshot[1]); next_uid = int(snapshot[2]); last_overflowed = false; last_merged_uid = -1
				status_msg = "背包空间不足，请先点击某件战利品的「换金」或调整归属行"; return false
			overflowed = true
	last_overflowed = overflowed; loot_items.clear(); loot_act = 0
	for it: Dictionary in loadout + stash_items:
		if Bag.is_core(str(it.item_id)) and int(it.tier) < D.Tier.GOLD: it["tier"] = int(it.tier) + 1
	_advance_next_node(); return true
func sell_loot(loot_idx: int) -> bool:
	if loot_idx < 0 or loot_idx >= loot_items.size(): return false
	var lt: Dictionary = loot_items[loot_idx]; var item_id: String = str(lt.get("item_id", ""))
	if not D.ITEMS.has(item_id): return false
	var tier: int = clampi(int(lt.get("tier", 0)), 0, D.Tier.DIAMOND)
	_gold(clampi(selected_row, 0, D.ROWS - 1), maxi(1, int(round(float(D.ITEMS[item_id].cost) * TIER_SELL_MULT[tier]))))
	loot_items.remove_at(loot_idx); status_msg = ""; return true

func choose_event(kind: String, sub_choice: int = 0) -> bool:
	if kind == "blacksmith": blacksmith_picks_left = 2; blacksmith_to_diamond = false; phase = "blacksmith"; return true
	if kind == "altar": altar_choices = _draw_unowned_relics(3); phase = "altar"; return true
	if kind == "market":
		_pay_all(6); discount_active = true; free_reroll = [true, true, true, true]; _advance_next_node(); return true
	if kind != "camp": return false
	if sub_choice == 0: hero_hp_mult += 0.15; revive_coins = mini(revive_coins + 1, D.REVIVE_COINS)
	elif sub_choice == 1: _pay_all(10); _upgrade_weakest()
	else: return false
	_advance_next_node(); return true
func blacksmith_upgrade(uid: int) -> bool:
	var it: Dictionary = find_item(uid)
	if blacksmith_picks_left <= 0 or it.is_empty() or int(it.tier) >= D.Tier.DIAMOND: return false
	it["tier"] = D.Tier.DIAMOND if blacksmith_to_diamond else int(it.tier) + 1; blacksmith_picks_left -= 1
	if blacksmith_picks_left <= 0: _advance_next_node()
	else: sync_preview_sim()
	return true
func finish_blacksmith() -> void:
	if phase != "blacksmith": return
	blacksmith_picks_left = 0; _advance_next_node()
func choose_relic(relic_id: String) -> bool:
	if not D.RELICS.has(relic_id) or relics.has(relic_id): return false
	relics.append(relic_id); _advance_next_node(); return true
func choose_act3_camp(choice: int) -> bool:
	if choice == 0: revive_coins = mini(revive_coins + 1, D.REVIVE_COINS); blacksmith_picks_left = 2; blacksmith_to_diamond = false; phase = "blacksmith"; return true
	if choice == 1: _grant_artifact(); relics.append_array(_draw_unowned_relics(1)); _advance_next_node(); return true
	if choice == 2: boss_hp_mult = 1.25; _pay_all(6); blacksmith_picks_left = 4; blacksmith_to_diamond = true; phase = "blacksmith"; sync_preview_sim(); return true
	return false
func retry_after_wipe() -> bool:
	if revive_coins <= 0: return false
	revive_coins -= 1; phase = "prep"; sync_preview_sim(); return true

func _advance_next_node() -> void:
	var old_act: int = current_act()
	node_idx = mini(node_idx + 1, D.CAMPAIGN.size() - 1)
	if current_act() > old_act: gifts_left = ACT_GIFTS
	for r: int in D.ROWS: roll_shop(r)
	var node_type: String = str(current_node().get("type", "prep")); event_choices.clear()
	if node_type == "event":
		var pool: Array = ["blacksmith", "altar", "market", "camp"]
		for i: int in 3: event_choices.append(str(pool.pop_at(rng.randi_range(0, pool.size() - 1))))
		phase = "event"
	elif node_type == "act3_camp": phase = "act3_camp"
	else: phase = "prep"
	sync_preview_sim()
func _prepare_loot(act: int) -> void:
	if act == 1:
		for id: String in D.LOOT_BOX_STAGE1: loot_items.append({"item_id": id, "tier": D.Tier.SILVER, "assigned_row": -1})
	elif act == 2:
		loot_items.append({"item_id": D.ARTIFACTS[rng.randi_range(0, D.ARTIFACTS.size() - 1)], "tier": D.Tier.GOLD, "assigned_row": -1})
		var pool: Array = D.ITEMS.keys().filter(func(id: String) -> bool: return not bool(D.ITEMS[id].is_core) and not bool(D.ITEMS[id].is_artifact))
		for i: int in 3: loot_items.append({"item_id": str(pool[rng.randi_range(0, pool.size() - 1)]), "tier": D.Tier.GOLD, "assigned_row": -1})
func _grant_artifact() -> void:
	var aid: String = D.ARTIFACTS[rng.randi_range(0, D.ARTIFACTS.size() - 1)]; var role: String = str(D.ITEMS[aid].pool_role)
	var target: int = maxi(0, roster.map(func(h: Dictionary) -> String: return str(D.CORES[str(h.core_id)].role)).find(role))
	if _place_board(target, aid, D.Tier.GOLD, false).is_empty(): _stash_item(Bag.make_item(_new_uid(), aid, -1, 0, D.Tier.GOLD, target))
func _new_uid() -> int: next_uid += 1; return next_uid - 1
func _gold(row: int, delta: int) -> void: roster[row]["gold"] = int(roster[row]["gold"]) + delta
func _pay_all(amount: int) -> void:
	for h: Dictionary in roster: _gold(int(h.row), amount)
func _swap_row(r: int, r1: int, r2: int) -> int: return r2 if r == r1 else (r1 if r == r2 else r)
func _drop(items: Array[Dictionary], uid: int) -> void: items.assign(items.filter(func(it: Dictionary) -> bool: return int(it.uid) != uid))
func _set_col(uid: int, col: int) -> void: var it: Dictionary = find_item(uid); it["col"] = col
func _best_owned(row: int, item_id: String) -> Dictionary:
	var board: Array = loadout.filter(func(it: Dictionary) -> bool: return int(it.row) == row and str(it.item_id) == item_id and int(it.tier) < D.Tier.DIAMOND)
	var pool: Array = board if not board.is_empty() else stash_items.filter(func(it: Dictionary) -> bool: return int(it.owner_row) == row and str(it.item_id) == item_id and int(it.tier) < D.Tier.DIAMOND)
	pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.tier) > int(b.tier))
	return (pool[0] as Dictionary) if not pool.is_empty() else {}
func _place_board(row: int, item_id: String, tier: int, free_item: bool) -> Dictionary: return _place_board_cols(row, item_id, tier, free_item, unlocked_cols())
func _place_board_cols(row: int, item_id: String, tier: int, free_item: bool, cols: Array[int]) -> Dictionary:
	var col: int = -1 if cols.is_empty() else Bag.find_free_col(row_items(row), cols[0], cols[cols.size() - 1], int(D.ITEMS[item_id].size))
	if col < 0: return {}
	var it: Dictionary = Bag.make_item(_new_uid(), item_id, row, col, tier, row, free_item); loadout.append(it); return it
func _stash_item(it: Dictionary) -> bool:
	var packed: Dictionary = Bag.pack_into_stash(stash_items, [it]); stash_items.assign(packed.get("stash", stash_items)); return bool(packed.get("ok", false))
func _pick(weights: Array) -> int:
	var total: int = weights.reduce(func(a: int, b: int) -> int: return a + b, 0)
	if total <= 0: return -1
	var roll: int = rng.randi_range(1, total)
	for i: int in weights.size():
		roll -= int(weights[i])
		if roll <= 0: return i
	return -1
func _offer(item_id: String, tier: int) -> Dictionary: return {"item_id": item_id, "tier": tier, "cost": int(round(float(D.ITEMS[item_id].cost) * TIER_COST_MULT[tier]))}
func _draw_unowned_relics(count: int) -> Array[String]:
	var pool: Array = D.RELICS.keys().filter(func(id: String) -> bool: return not relics.has(id))
	var out: Array[String] = []
	for i: int in mini(count, pool.size()): out.append(str(pool.pop_at(rng.randi_range(0, pool.size() - 1))))
	return out
func _upgrade_weakest() -> void:
	var all: Array[Dictionary] = []; all.append_array(loadout); all.append_array(stash_items)
	var lowest: int = D.Tier.DIAMOND
	for it: Dictionary in all: lowest = mini(lowest, int(it.tier))
	if lowest >= D.Tier.DIAMOND: return
	var pool: Array = all.filter(func(it: Dictionary) -> bool: return int(it.tier) == lowest)
	(pool[rng.randi_range(0, pool.size() - 1)] as Dictionary)["tier"] = lowest + 1

## 局域网同步快照：完整序列化一局全部可变状态（duplicate(true) 深拷贝，传输/还原互不影响）。
func export_snapshot() -> Dictionary:
	return {"node_idx": node_idx, "revive_coins": revive_coins, "phase": phase, "gifts_left": gifts_left, "roster": roster.duplicate(true), "loadout": loadout.duplicate(true), "stash_items": stash_items.duplicate(true), "relics": relics.duplicate(), "shops": shops.duplicate(true), "discount_active": discount_active, "free_reroll": free_reroll.duplicate(), "boss_hp_mult": boss_hp_mult, "hero_hp_mult": hero_hp_mult, "loot_items": loot_items.duplicate(true), "loot_act": loot_act, "event_choices": event_choices.duplicate(), "altar_choices": altar_choices.duplicate(), "blacksmith_picks_left": blacksmith_picks_left, "blacksmith_to_diamond": blacksmith_to_diamond, "next_uid": next_uid, "combat_seed": combat_seed}
func import_snapshot(snap: Dictionary) -> void:
	node_idx = int(snap.get("node_idx", 0)); revive_coins = int(snap.get("revive_coins", D.REVIVE_COINS)); phase = str(snap.get("phase", "prep")); gifts_left = int(snap.get("gifts_left", ACT_GIFTS))
	roster.assign(snap.get("roster", [])); loadout.assign(snap.get("loadout", [])); stash_items.assign(snap.get("stash_items", [])); relics.assign(snap.get("relics", []))
	shops.clear()
	for row: Array in snap.get("shops", []): shops.append(row.duplicate(true))
	discount_active = bool(snap.get("discount_active", false)); free_reroll.assign(snap.get("free_reroll", [false, false, false, false]))
	boss_hp_mult = float(snap.get("boss_hp_mult", 1.0)); hero_hp_mult = float(snap.get("hero_hp_mult", 1.0))
	loot_items.assign(snap.get("loot_items", [])); loot_act = int(snap.get("loot_act", 0)); event_choices.assign(snap.get("event_choices", [])); altar_choices.assign(snap.get("altar_choices", []))
	blacksmith_picks_left = int(snap.get("blacksmith_picks_left", 0)); blacksmith_to_diamond = bool(snap.get("blacksmith_to_diamond", false)); next_uid = int(snap.get("next_uid", 1)); combat_seed = int(snap.get("combat_seed", 2026))
	sync_preview_sim()
