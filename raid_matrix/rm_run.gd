extends RefCounted
## Raid Matrix（团队纵横矩阵）MVP v0.1 局内经济 / 整备拖拽 / 商店 / 分赃箱 / 开荒复活管理器。
## 纯逻辑、零 UI 依赖；sim 始终同步一份 Sim 实例，整备期即可预览英雄、道具与 Boss 技能。
const D := preload("res://raid_matrix/rm_data.gd")
const Sim := preload("res://raid_matrix/rm_sim.gd")
const SHOP_OFFERS := 4
const GIFT_LIMIT_MSG := "本关跨行互赠次数已用完（限 1 次）"

var stage_idx: int = 0
var revive_coins: int = D.REVIVE_COINS
var phase: String = "prep"
var selected_row: int = 0
var gift_used: bool = false
var status_msg: String = ""
var rng := RandomNumberGenerator.new()
var next_uid: int = 1
var roster: Array[Dictionary] = []
var loadout: Array[Dictionary] = []
var stash: Array[Dictionary] = []
var shops: Array[Array] = []
var loot_items: Array[Dictionary] = []
var sim: RefCounted = null

# ── 内部工具 ──────────────────────────────────────────────────────────────────
func _new_uid() -> int:
	var u: int = next_uid
	next_uid += 1
	return u

func _make_item(item_id: String, row: int, col: int) -> Dictionary:
	var def: Dictionary = D.ITEMS[item_id]
	return {"uid": _new_uid(), "item_id": item_id, "row": row, "col": col, "size": int(def.size), "condition": str(def.default_condition), "owner_row": row}

func _make_stash_item(item_id: String, owner_row: int) -> Dictionary:
	var def: Dictionary = D.ITEMS[item_id]
	return {"uid": _new_uid(), "item_id": item_id, "size": int(def.size), "condition": str(def.default_condition), "owner_row": owner_row}

func _find_board(uid: int) -> int:
	for i in loadout.size():
		if int(loadout[i].uid) == uid: return i
	return -1

func _empty_stash() -> int:
	for i in stash.size():
		if stash[i].is_empty(): return i
	return -1

func _refund(item_id: String) -> int:
	return maxi(1, int(float(D.ITEMS[item_id].cost) / 2.0))

func _is_core(item_id: String) -> bool:
	return bool(D.ITEMS[item_id].is_core)

func _swap_row(r: int, r1: int, r2: int) -> int:
	if r == r1: return r2
	if r == r2: return r1
	return r

# ── 初始化与预览 ──────────────────────────────────────────────────────────────
func new_run(seed_val: int = 2026) -> void:
	rng.seed = seed_val
	stage_idx = 0
	revive_coins = D.REVIVE_COINS
	phase = "prep"
	selected_row = 0
	gift_used = false
	status_msg = ""
	next_uid = 1
	roster.clear(); loadout.clear(); stash.clear(); shops.clear(); loot_items.clear()
	for r in D.ROWS:
		var hid: String = D.HERO_ORDER[r]
		roster.append({"row": r, "hero_id": hid, "core_id": str(D.HEROES[hid].default_core_id), "gold": D.START_GOLD})
		loadout.append(_make_item(str(D.CORES[roster[r].core_id].core_item_id), r, 0))
		loadout.append(_make_item(D.STARTER_ITEMS[r], r, 2))
		stash.append({})
		shops.append([])
	for r in D.ROWS: roll_shop(r)
	sync_preview_sim()

func sync_preview_sim() -> void:
	var s := Sim.new()
	s.setup(stage_idx, roster, loadout, rng.randi())
	for i in mini(s.items.size(), loadout.size()):
		s.items[i]["uid"] = int(loadout[i].uid)
	sim = s

# ── 商店 ──────────────────────────────────────────────────────────────────────
func roll_shop(row: int) -> void:
	if row < 0 or row >= D.ROWS: return
	var core: Dictionary = D.CORES[str(roster[row].core_id)]
	var weights: Dictionary = {}
	for id in D.ITEMS:
		var def: Dictionary = D.ITEMS[id]
		if bool(def.is_core): continue
		var w: int = int(core.shop_tag_weights.get(str(def.category), 0))
		if str(def.pool_role) == str(core.role): w += 2
		if w > 0: weights[id] = w
	var out: Array = []
	while out.size() < SHOP_OFFERS and not weights.is_empty():
		var total: int = 0
		for id in weights: total += int(weights[id])
		var pick: int = rng.randi_range(1, total)
		for id in weights:
			pick -= int(weights[id])
			if pick <= 0:
				out.append(id)
				weights.erase(id)
				break
	shops[row] = out

func reroll_shop(row: int) -> bool:
	if phase != "prep" or row < 0 or row >= D.ROWS: return false
	if int(roster[row].gold) < D.REROLL_COST: return false
	roster[row]["gold"] = int(roster[row].gold) - D.REROLL_COST
	roll_shop(row)
	return true

func swap_rows(r1: int, r2: int) -> bool:
	if phase != "prep" or r1 == r2 or r1 < 0 or r2 < 0 or r1 >= D.ROWS or r2 >= D.ROWS: return false
	var a: Dictionary = roster[r1]
	roster[r1] = roster[r2]; roster[r2] = a
	roster[r1]["row"] = r1; roster[r2]["row"] = r2
	var bs: Array = shops[r1]; shops[r1] = shops[r2]; shops[r2] = bs
	for it in loadout:
		it["row"] = _swap_row(int(it.row), r1, r2)
		it["owner_row"] = _swap_row(int(it.owner_row), r1, r2)
	sync_preview_sim()
	return true

# ── 整备拖拽 ──────────────────────────────────────────────────────────────────
func can_place(row: int, col: int, size: int, ignore_uid: int = -1) -> bool:
	if row < 0 or row >= D.ROWS or col < 0 or size <= 0 or col + size > D.MAX_SLOTS: return false
	for it in loadout:
		if int(it.uid) != ignore_uid and int(it.row) == row and col < int(it.col) + int(it.size) and int(it.col) < col + size: return false
	return true

func free_col(row: int, size: int) -> int:
	if size <= 0 or size > D.MAX_SLOTS: return -1
	for c in D.MAX_SLOTS - size + 1:
		if can_place(row, c, size): return c
	return -1

func move_board_item(uid: int, to_row: int, to_col: int) -> bool:
	status_msg = ""
	var idx: int = _find_board(uid)
	if idx < 0: return false
	var it: Dictionary = loadout[idx]
	var item_id: String = str(it.item_id)
	if not can_place(to_row, to_col, int(it.size), uid): return false
	if _is_core(item_id):
		if to_row != int(it.row): return false
	elif to_row != int(it.row):
		if gift_used:
			status_msg = GIFT_LIMIT_MSG
			return false
		gift_used = true
		it["owner_row"] = to_row
	it["row"] = to_row
	it["col"] = to_col
	sync_preview_sim()
	return true

func move_to_stash(uid: int, stash_idx: int) -> bool:
	if stash_idx < 0 or stash_idx >= stash.size() or not stash[stash_idx].is_empty(): return false
	var idx: int = _find_board(uid)
	if idx < 0: return false
	var it: Dictionary = loadout[idx]
	if _is_core(str(it.item_id)): return false
	var st: Dictionary = _make_stash_item(str(it.item_id), int(it.owner_row))
	st["condition"] = str(it.condition)
	stash[stash_idx] = st
	loadout.remove_at(idx)
	sync_preview_sim()
	return true

func place_from_stash(stash_idx: int, to_row: int, to_col: int) -> bool:
	status_msg = ""
	if stash_idx < 0 or stash_idx >= stash.size() or stash[stash_idx].is_empty(): return false
	var st: Dictionary = stash[stash_idx]
	if not can_place(to_row, to_col, int(st.size)): return false
	# 自由分赃件（分赃箱分配所得）跨行摆放不消耗本关互赠次数。
	var loot_free: bool = bool(st.get("free", false)) or int(st.owner_row) < 0
	if to_row != int(st.owner_row) and not loot_free:
		if gift_used:
			status_msg = GIFT_LIMIT_MSG
			return false
		gift_used = true
	var it: Dictionary = _make_item(str(st.item_id), to_row, to_col)
	it["condition"] = str(st.condition)
	it["owner_row"] = to_row
	loadout.append(it)
	stash[stash_idx] = {}
	sync_preview_sim()
	return true

# ── 购买 / 出售 / 条件 ────────────────────────────────────────────────────────
func buy_offer(row: int, offer_idx: int) -> bool:
	if row < 0 or row >= D.ROWS or offer_idx < 0 or offer_idx >= shops[row].size(): return false
	var item_id: String = str(shops[row][offer_idx])
	if not D.ITEMS.has(item_id): return false
	var cost: int = int(D.ITEMS[item_id].cost)
	if int(roster[row].gold) < cost: return false
	var col: int = free_col(row, int(D.ITEMS[item_id].size))
	var stash_idx: int = -1 if col >= 0 else _empty_stash()
	if col < 0 and stash_idx < 0: return false
	roster[row]["gold"] = int(roster[row].gold) - cost
	if col >= 0:
		loadout.append(_make_item(item_id, row, col))
	else:
		stash[stash_idx] = _make_stash_item(item_id, row)
	shops[row][offer_idx] = ""
	sync_preview_sim()
	return true

func sell_board_item(uid: int) -> bool:
	var idx: int = _find_board(uid)
	if idx < 0 or _is_core(str(loadout[idx].item_id)): return false
	var it: Dictionary = loadout[idx]
	roster[int(it.row)]["gold"] = int(roster[int(it.row)].gold) + _refund(str(it.item_id))
	loadout.remove_at(idx)
	sync_preview_sim()
	return true

func sell_stash_item(stash_idx: int) -> bool:
	if stash_idx < 0 or stash_idx >= stash.size() or stash[stash_idx].is_empty(): return false
	var st: Dictionary = stash[stash_idx]
	var item_id: String = str(st.item_id)
	if _is_core(item_id): return false
	var owner: int = clampi(int(st.owner_row), 0, D.ROWS - 1)
	roster[owner]["gold"] = int(roster[owner].gold) + _refund(item_id)
	stash[stash_idx] = {}
	sync_preview_sim()
	return true

func set_item_condition(uid: int, cond: String) -> bool:
	var idx: int = _find_board(uid)
	if idx < 0: return false
	var def: Dictionary = D.ITEMS[loadout[idx].item_id]
	if str(def.category) != "TACTIC" or not def.selectable_conditions.has(cond): return false
	loadout[idx]["condition"] = cond
	sync_preview_sim()
	return true

# ── 战斗流程 ──────────────────────────────────────────────────────────────────
func start_battle() -> void:
	sync_preview_sim()
	sim.call("start_combat")
	phase = "combat"

func on_battle_finished() -> void:
	if sim == null: return
	var res: String = str(sim.get("result"))
	if res == "win":
		if stage_idx == 0:
			for r in D.ROWS: roster[r]["gold"] = int(roster[r].gold) + D.STAGE1_REWARD_GOLD
			loot_items.clear()
			for id in D.LOOT_BOX_STAGE1:
				loot_items.append({"item_id": str(id), "assigned_row": -1})
			phase = "loot"
		else:
			phase = "victory"
	elif res == "wipe":
		phase = "wipe" if revive_coins > 0 else "gameover"

# ── 分赃箱 ────────────────────────────────────────────────────────────────────
func assign_loot(loot_idx: int, target_row: int) -> bool:
	if loot_idx < 0 or loot_idx >= loot_items.size() or target_row < 0 or target_row >= D.ROWS: return false
	loot_items[loot_idx]["assigned_row"] = target_row
	return true

func confirm_loot_and_next_stage() -> bool:
	for lt in loot_items:
		if int(lt.assigned_row) < 0 or int(lt.assigned_row) >= D.ROWS or not D.ITEMS.has(str(lt.item_id)): return false
	var put_board: Array[int] = []
	var put_stash: Array[int] = []
	for lt in loot_items:
		var item_id: String = str(lt.item_id)
		var target: int = int(lt.assigned_row)
		var col: int = free_col(target, int(D.ITEMS[item_id].size))
		if col >= 0:
			var it: Dictionary = _make_item(item_id, target, col)
			loadout.append(it)
			put_board.append(int(it.uid))
		else:
			var si: int = _empty_stash()
			if si < 0:
				for u in put_board:
					var bi: int = _find_board(u)
					if bi >= 0: loadout.remove_at(bi)
				for j in put_stash: stash[j] = {}
				return false
			var st: Dictionary = _make_stash_item(item_id, target)
			st["free"] = true
			stash[si] = st
			put_stash.append(si)
	loot_items.clear()
	stage_idx = 1
	gift_used = false
	for r in D.ROWS: roll_shop(r)
	phase = "prep"
	sync_preview_sim()
	return true

# ── 开荒复活 ──────────────────────────────────────────────────────────────────
func retry_after_wipe() -> bool:
	if revive_coins <= 0: return false
	revive_coins -= 1
	phase = "prep"
	sync_preview_sim()
	return true
