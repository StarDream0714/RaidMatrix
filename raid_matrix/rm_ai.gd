extends RefCounted
## Raid Matrix AI 队友：整备购物 / 个人奇遇自动选择 / 自主升阶。纯逻辑零 UI，只操作 AI 托管行。
const D := preload("res://raid_matrix/rm_data.gd")
const Bag := preload("res://raid_matrix/rm_bag.gd")
const EVENT_PRIORITY: Array[String] = ["skill_trainer", "blacksmith", "training", "mystery_item", "shop_discount", "gamble", "rest", "cross_class"]

static func run_prep_for_ai(run: RefCounted, ai_rows: Array[int]) -> void:
	for row: int in ai_rows:
		if _valid(run, row):
			_place_owned(run, row)
			_shop(run, row)
			_avoid_danger(run, row)

static func auto_handle_personal_events(run: RefCounted, ai_rows: Array[int]) -> void:
	for row: int in ai_rows:
		if not _valid(run, row) or row >= run.personal_events.size() or bool(run.personal_events[row].get("done", false)):
			continue
		var ev: Dictionary = run.personal_events[row]
		for id: String in EVENT_PRIORITY:
			if (ev.choices as Array).has(id):
				run.choose_personal_event(row, id)
				break
		# 若进入二段子选择且 run 仍在同一奇遇阶段（未被推进），立即替 AI 完成子选择。
		if row < run.personal_events.size() and not bool(run.personal_events[row].get("done", false)) and str(run.personal_events[row].get("sub_kind", "")) != "":
			var opts: Array = run.personal_events[row].sub_options
			var sk: String = str(run.personal_events[row].sub_kind)
			if opts.is_empty():
				continue
			if sk == "cross_class": run.choose_personal_sub(row, 0)
			elif sk == "skill_trainer": run.choose_personal_sub(row, str(opts[0]))
			elif sk == "blacksmith": run.choose_personal_sub(row, int(opts[0]))

static func ai_upgrade_own_items(run: RefCounted, ai_rows: Array[int], count: int = 1) -> void:
	for row: int in ai_rows:
		if not _valid(run, row):
			continue
		for _i: int in count:
			var it: Dictionary = _weakest(run, row)
			if it.is_empty():
				if _has_free_col(run, row):
					_shop(run, row)
				break
			it["tier"] = mini(int(it.tier) + 1, D.Tier.DIAMOND)
		_avoid_danger(run, row)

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

static func _has_free_col(run: RefCounted, row: int) -> bool:
	var cols: Array[int] = run.unlocked_cols()
	return not cols.is_empty() and _safe_col(run, row, 1, _danger(run)) >= 0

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

static func _place_owned(run: RefCounted, row: int) -> void:
	for it: Dictionary in run.stash_of(row).duplicate():
		if int(it.get("owner_row", -1)) == row and _has_free_col(run, row):
			var col: int = _safe_col(run, row, int(it.size), _danger(run))
			if col >= 0:
				run.move_item(int(it.uid), row, col)

static func _shop(run: RefCounted, row: int) -> void:
	for _round: int in 2:
		for _pass: int in 4:
			var picked: int = _pick(run, row)
			var to_col: int = -1 if picked < 0 else _safe_col(run, row, int(D.ITEMS[str(run.shops[row][picked].item_id)].size), _danger(run))
			var ok: bool = picked >= 0 and (to_col >= 0 and run.buy_offer_at(row, picked, row, to_col) or (to_col < 0 and run.buy_offer(row, picked)))
			if not ok:
				break
		if int(run.roster[row].gold) < 8 or not _has_free_col(run, row) or not run.reroll_shop(row):
			return

## 评分：可升阶 > 本行职责且买得起 > 任意可放下的最高品阶。
static func _pick(run: RefCounted, row: int) -> int:
	var best: int = -1
	var best_score: int = -1
	var offers: Array = run.shops[row] if row < run.shops.size() else []
	var room: int = run.stash_used_slots(row)
	for i: int in offers.size():
		var offer: Dictionary = offers[i]
		var id: String = str(offer.get("item_id", ""))
		if not D.ITEMS.has(id) or int(run.roster[row].gold) < int(run.offer_price(offer, row)):
			continue
		var def: Dictionary = D.ITEMS[id]
		var up: bool = run.can_upgrade_offer(row, offer)
		var own_role: bool = str(def.pool_role) == _role(run, row)
		var role_bonus: int = (20 if own_role and int(run.stash_used_slots(row)) < D.STASH_SLOTS else (10 if own_role else 0))
		var score: int = 100 if up else int(offer.tier) + role_bonus
		if score > best_score and (up or _safe_col(run, row, int(def.size), _danger(run)) >= 0 or room + int(def.size) <= D.STASH_SLOTS):
			best = i
			best_score = score
	return best

## 把落在首领冻结列（danger_cols）的非被动装备挪到本行安全的空闲解锁列。
static func _avoid_danger(run: RefCounted, row: int) -> void:
	var danger: Array[int] = _danger(run)
	for it: Dictionary in run.row_items(row):
		var id: String = str(it.item_id)
		if not danger.has(int(it.col)) or Bag.is_core(id) or str(D.ITEMS[id].trigger_mode) == "PASSIVE":
			continue
		var col: int = _safe_col(run, row, int(it.size), danger, int(it.uid))
		if col >= 0:
			run.move_item(int(it.uid), row, col)

static func _weakest(run: RefCounted, row: int) -> Dictionary:
	var pool: Array = run.row_items(row) if row >= 0 else run.loadout
	var best: Dictionary = {}
	for it: Dictionary in pool:
		if int(it.tier) < D.Tier.DIAMOND and (best.is_empty() or int(it.tier) < int(best.tier) or (int(it.tier) == int(best.tier) and Bag.is_core(str(it.item_id)) and not Bag.is_core(str(best.item_id)))):
			best = it
	return best
