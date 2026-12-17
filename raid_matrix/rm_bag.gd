extends RefCounted
## Raid Matrix v0.2 背包工具：推挤变位、备用背包与 2 合 1 合成。
## 纯静态工具，零 UI 依赖；所有写操作均返回新数据，绝不原地污染入参。

const D := preload("res://raid_matrix/rm_data.gd")

static func make_item(uid: int, item_id: String, row: int, col: int, tier: int = 0, owner_row: int = -1, free: bool = false, enchant: String = "") -> Dictionary:
	var def: Dictionary = D.ITEMS[item_id]
	if owner_row < 0 and row >= 0:
		owner_row = row
	return {"uid": uid, "item_id": item_id, "row": row, "col": col, "size": int(def.size), "tier": tier, "condition": str(def.default_condition), "owner_row": owner_row, "free": free, "enchant": enchant}

static func is_core(item_id: String) -> bool:
	return bool(D.ITEMS[item_id].get("is_core", false))

static func can_merge(a: Dictionary, b: Dictionary) -> bool:
	return int(a.uid) != int(b.uid) and str(a.item_id) == str(b.item_id) and int(a.tier) == int(b.tier) and int(a.tier) < D.Tier.DIAMOND and not is_core(str(a.item_id))

static func merge_into(dst: Dictionary, src: Dictionary) -> void:
	dst["tier"] = mini(int(dst.tier) + 1, D.Tier.DIAMOND)
	if str(dst.get("enchant", "")) == "" and str(src.get("enchant", "")) != "":
		dst["enchant"] = str(src.enchant)

static func used_slots(items: Array[Dictionary]) -> int:
	var total: int = 0
	for it: Dictionary in items: total += int(it.size)
	return total

static func find_free_col(track_items: Array[Dictionary], min_col: int, max_col: int, size: int, ignore_uid: int = -1) -> int:
	for c: int in range(min_col, max_col - size + 2):
		var free: bool = true
		for it: Dictionary in track_items:
			if (ignore_uid < 0 or int(it.uid) != ignore_uid) and c < int(it.col) + int(it.size) and c + size > int(it.col):
				free = false
				break
		if free:
			return c
	return -1

static func _by_col(a: Dictionary, b: Dictionary) -> bool:
	return int(a.col) < int(b.col)

## 备用背包物品副本：统一 row = -1，仅替换列坐标。
static func _stash_copy(it: Dictionary, col: int) -> Dictionary:
	var copy: Dictionary = it.duplicate(true)
	copy["row"] = -1
	copy["col"] = col
	return copy

## 尝试摆放：compact=false 沿用现有列；compact=true 先把现有背包按列紧缩左对齐。
static func _pack(stash: Array[Dictionary], extras: Array[Dictionary], compact: bool) -> Dictionary:
	var src: Array[Dictionary] = []
	for it: Dictionary in stash: src.append(it)
	if compact:
		src.sort_custom(_by_col)
	var res: Array[Dictionary] = []
	for it: Dictionary in src:
		var c: int = find_free_col(res, 0, D.STASH_SLOTS - 1, int(it.size)) if compact else int(it.col)
		if c < 0:
			return {"ok": false}
		res.append(_stash_copy(it, c))
	for it: Dictionary in extras:
		var c: int = find_free_col(res, 0, D.STASH_SLOTS - 1, int(it.size))
		if c < 0:
			return {"ok": false}
		res.append(_stash_copy(it, c))
	return {"ok": true, "stash": res}

static func pack_into_stash(stash_items: Array[Dictionary], extra_items: Array[Dictionary]) -> Dictionary:
	var packed: Dictionary = _pack(stash_items, extra_items, false)
	if not bool(packed.ok):
		packed = _pack(stash_items, extra_items, true)
	return {"ok": true, "stash": packed.stash} if bool(packed.ok) else {"ok": false}

static func _overlaps(it: Dictionary, col: int, size: int) -> bool:
	return col < int(it.col) + int(it.size) and col + size > int(it.col)

## 大巴扎式推挤：输入不变，返回新列坐标 placed 与被挤出物品 overflow。
static func solve_track(track_items: Array[Dictionary], min_col: int, max_col: int, moving: Dictionary, target_col: int) -> Dictionary:
	var sz: int = int(moving.size)
	if sz > max_col - min_col + 1:
		return {"ok": false}
	var muid: int = int(moving.uid)
	var c: int = clampi(target_col, min_col, max_col - sz + 1)
	var others: Array[Dictionary] = []
	var hit: Dictionary = {}
	for it: Dictionary in track_items:
		if int(it.uid) == muid:
			continue
		others.append(it)
		if _overlaps(it, c, sz) and can_merge(it, moving) and (hit.is_empty() or (target_col >= int(it.col) and target_col < int(it.col) + int(it.size))):
			hit = it
	if not hit.is_empty():
		return {"ok": true, "merge_uid": int(hit.uid), "placed": [], "overflow": []}
	others.sort_custom(_by_col)
	var left: Array[Dictionary] = []
	var right: Array[Dictionary] = []
	for it: Dictionary in others:
		if 2 * int(it.col) + int(it.size) < 2 * c + sz: # 中心点在移动物中心左侧归 left，其余归 right
			left.append(it)
		else:
			right.append(it)
	var overflow: Array[Dictionary] = []
	while true:
		# 左侧：尽量保持原列、只向左推；越界则从 min_col 向右紧排
		var lcols: Array[int] = []
		lcols.resize(left.size())
		var x: int = c
		for i: int in range(left.size() - 1, -1, -1):
			x = mini(int(left[i].col), x - int(left[i].size))
			lcols[i] = x
		if not left.is_empty() and lcols[0] < min_col:
			x = min_col
			for i: int in left.size():
				lcols[i] = x
				x += int(left[i].size)
		var mc: int = maxi(c, x)
		# 右侧：从移动物右缘起，尽量保持原列、只向右推
		var rcols: Array[int] = []
		rcols.resize(right.size())
		x = mc + sz
		for i: int in right.size():
			x = maxi(int(right[i].col), x)
			rcols[i] = x
			x += int(right[i].size)
		var rend: int = x - 1
		if rend > max_col:
			# 整条链向左紧推吸收溢出
			var shift: int = mini(rend - max_col, (lcols[0] if not left.is_empty() else mc) - min_col)
			if shift > 0:
				mc -= shift
				for i: int in left.size(): lcols[i] -= shift
				for i: int in right.size(): rcols[i] -= shift
				rend -= shift
			if rend > max_col and not left.is_empty():
				# 左侧仍有空隙：紧排左侧并把移动物右推
				x = min_col
				for i: int in left.size():
					lcols[i] = x
					x += int(left[i].size)
				mc = x
				x = mc + sz
				for i: int in right.size():
					x = maxi(int(right[i].col), x)
					rcols[i] = x
					x += int(right[i].size)
				rend = x - 1
		if rend <= max_col or (left.is_empty() and right.is_empty()):
			var placed: Array[Dictionary] = []
			for i: int in left.size(): placed.append({"uid": int(left[i].uid), "col": lcols[i]})
			placed.append({"uid": muid, "col": mc})
			for i: int in right.size(): placed.append({"uid": int(right[i].uid), "col": rcols[i]})
			return {"ok": true, "merge_uid": -1, "placed": placed, "overflow": overflow}
		# 挤出最远端一件（优先 right 末尾，否则 left 开头；绝不弹出 moving）
		var victim: Dictionary = right.pop_back() if not right.is_empty() else left.pop_front()
		overflow.append(victim.duplicate(true))
	return {"ok": false}

static func preview_track(track_items: Array[Dictionary], min_col: int, max_col: int, moving: Dictionary, target_col: int) -> Dictionary:
	return solve_track(track_items, min_col, max_col, moving, target_col)
