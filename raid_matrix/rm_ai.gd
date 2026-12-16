extends RefCounted
## Raid Matrix AI 队友：整备购物 / 战利品分赃 / 事件成长 / 探索后自主升阶。纯逻辑零 UI，只操作 AI 托管行。
const D := preload("res://raid_matrix/rm_data.gd")
const Bag := preload("res://raid_matrix/rm_bag.gd")
const EVENT_PRIORITY: Array[String] = ["blacksmith", "altar", "market", "camp"]

static func run_prep_for_ai(run: RefCounted, ai_rows: Array[int]) -> void:
	for row: int in ai_rows:
		if _valid(run, row):
			_place_owned(run, row)
			_shop(run, row)
			_avoid_danger(run, row)

static func auto_handle_loot_for_ai(run: RefCounted, ai_rows: Array[int]) -> void:
	var rows: Array[int] = []
	for r: int in ai_rows:
		if _valid(run, r):
			rows.append(r)
	var all_ai: bool = rows.size() == D.ROWS
	for i: int in run.loot_items.size():
		var lt: Dictionary = run.loot_items[i]
		var id: String = str(lt.get("item_id", ""))
		if int(lt.get("assigned_row", -1)) >= 0 or not D.ITEMS.has(id) or rows.is_empty():
			continue
		var pick: int = -1
		for r: int in rows:
			if pick < 0 and _role(run, r) == str(D.ITEMS[id].pool_role):
				pick = r
		if pick < 0 and all_ai:
			pick = rows[i % rows.size()]
		if pick >= 0:
			run.assign_loot(i, pick)

static func auto_handle_event_for_ai(run: RefCounted) -> void:
	if str(run.phase) == "event":
		for kind: String in EVENT_PRIORITY:
			if run.event_choices.has(kind):
				run.choose_event(kind, 0)
				return
	if str(run.phase) == "altar" and not run.altar_choices.is_empty():
		run.choose_relic(str(run.altar_choices[0]))
	elif str(run.phase) == "blacksmith":
		var it: Dictionary = _weakest(run, -1)
		while int(run.blacksmith_picks_left) > 0 and not it.is_empty() and run.blacksmith_upgrade(int(it.uid)):
			it = _weakest(run, -1)
		if int(run.blacksmith_picks_left) > 0:
			run.finish_blacksmith()
	elif str(run.phase) == "act3_camp":
		run.choose_act3_camp(1)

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
	out.assign(D.BOSSES[clampi(int(run.current_boss_idx()), 0, D.BOSSES.size() - 1)].get("danger_cols", []))
	return out

static func _has_free_col(run: RefCounted, row: int) -> bool:
	var cols: Array = run.unlocked_cols()
	return not cols.is_empty() and _safe_col(run, row, 1, _danger(run)) >= 0

## 在 row 上为 size 格的物品找一列：优先避开全部 danger 列，仅当 size 跨列时用两侧都不在 danger 的列。
static func _safe_col(run: RefCounted, row: int, size: int, danger: Array[int], skip_uid: int = -1) -> int:
	var items: Array[Dictionary] = run.row_items(row)
	var cols: Array[int] = run.unlocked_cols()
	var span: int = 0 if cols.is_empty() else int(cols[cols.size() - 1]) - int(cols[0]) + 1
	for c: int in cols:
		if c + size - 1 > int(cols[cols.size() - 1]):
			break
		if Bag.find_free_col(items, c, c + span - size, size, skip_uid) != c:
			continue
		var bad: bool = false
		for x: int in size:
			bad = bad or danger.has(c + x) or not cols.has(c + x)
		if not bad:
			return c
	return -1

static func _place_owned(run: RefCounted, row: int) -> void:
	for it: Dictionary in run.stash_items.duplicate():
		if int(it.get("owner_row", -1)) == row and _has_free_col(run, row):
			var col: int = _safe_col(run, row, int(it.size), _danger(run))
			if col >= 0:
				run.move_item(int(it.uid), row, col)

static func _shop(run: RefCounted, row: int) -> void:
	for _round: int in 2:
		for _pass: int in 4:
			var picked: int = _pick(run, row)
			if picked < 0 or not run.buy_offer(row, picked):
				break
		if int(run.roster[row].gold) < 8 or not _has_free_col(run, row) or not run.reroll_shop(row):
			return

## 评分：可升阶 > 本行职责且买得起 > 任意可放下的最高品阶。
static func _pick(run: RefCounted, row: int) -> int:
	var best: int = -1
	var best_score: int = -1
	var offers: Array = run.shops[row] if row < run.shops.size() else []
	var room: int = Bag.used_slots(run.stash_items)
	for i: int in offers.size():
		var offer: Dictionary = offers[i]
		var id: String = str(offer.get("item_id", ""))
		if not D.ITEMS.has(id) or int(run.roster[row].gold) < int(run.offer_price(offer)):
			continue
		var def: Dictionary = D.ITEMS[id]
		var up: bool = run.can_upgrade_offer(row, offer)
		var score: int = 100 if up else int(offer.tier) + (10 if str(def.pool_role) == _role(run, row) else 0)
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
