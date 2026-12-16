extends Control
## Raid Matrix 矩阵交互画布：Boss 1×8 技能盘悬停 / 4×8 拖拽推挤与合成预览 / 可折叠 8 格背包 / 战斗连携光束。
## 全部布局与绘制委托 rm_draw.gd；逻辑委托 rm_run.gd（preview_move）；动作统一经信号交由 rm_main.gd 单机或联机路由。
const D := preload("res://raid_matrix/rm_data.gd")
const R := preload("res://raid_matrix/rm_draw.gd")
const DRAG_DIST := 12.0
const HOLD_MS := 220
const BEAM_LIFE := 0.28
const FLASH_LIFE := 0.22

signal state_changed
signal hero_selected(row: int)
signal hover_changed(info: Dictionary)
signal sell_requested(uid: int)
signal bag_quick_requested(uid: int, to_bag: bool)
signal item_clicked(uid: int)
signal unlock_requested
signal move_requested(uid: int, to_row: int, to_col: int)
signal swap_requested(r1: int, r2: int)

var run: RefCounted = null
var theater: Control = null
var backpack_open: bool = false
var sell_drop_rect: Rect2 = Rect2()
var bag_drop_rect: Rect2 = Rect2()   # 顶部「背包 B」按钮全局矩形：拖到此处即收入背包
var swap_src: int = -1
var dragging: Dictionary = {}
var _pending: Dictionary = {}   # 按下物品后等待判定单击 / 拖动
var net: Node = null   # 可选 rm_net.gd：行头身份胶囊 + 行权限校验
var locked_uid: int = -1   # 当前锁定详情面板的物品 uid：绘制醒目标识

var _beams: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _hover_info: Dictionary = {"kind": "none", "uid": -1, "relic_id": "", "skill_idx": -1, "relic_idx": -1}
var _hover_uid: int = -1
var _hover_relic: int = -1
var _hover_skill: int = -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

# ── 几何与命中 ────────────────────────────────────────────────────────────────
func _sim_item(uid: int) -> Dictionary:
	if run == null or run.sim == null:
		return {}
	for it in run.sim.items:
		if int(it.get("uid", -1)) == uid:
			return it
	return {}

func _bag_col_at(pos: Vector2, sz: int) -> int:
	return clampi(int((pos.x - R.GRID_X) / (R.CELL_W + R.COL_GAP)), 0, D.STASH_SLOTS - sz)

func _boss_skill_hit(pos: Vector2) -> int:
	if run == null or run.sim == null or (backpack_open and R.BAG_RECT.has_point(pos)):
		return -1
	var skills: Array = run.sim.boss.get("skills", [])
	for i in skills.size():
		var sk: Dictionary = skills[i]
		if R.boss_cell_rect(int(sk.get("col", i)), int(sk.get("size", 1))).has_point(pos):
			return i
	return -1

## 直接遍历 run.loadout（不使用 run.sim.items，避免 preview 同步或 uid 偏差导致点不到）。
func _board_hit(pos: Vector2) -> Dictionary:
	if run == null:
		return {}
	for it in run.loadout:
		if R.cell_rect(int(it.get("row", -1)), int(it.get("col", 0)), int(it.get("size", 1))).has_point(pos):
			return it
	return {}

func _stash_hit(pos: Vector2) -> Dictionary:
	if run == null or not backpack_open or not R.BAG_RECT.has_point(pos):
		return {}
	for it in run.stash_items:
		if R.bag_cell_rect(int(it.get("col", 0)), int(it.get("size", 1))).has_point(pos):
			return it
	return {}

func _hit_any(pos: Vector2) -> Dictionary:
	var st: Dictionary = _stash_hit(pos)
	return st if not st.is_empty() else _board_hit(pos)

func _col_of_x(x: float) -> int:
	var c: int = int((x - R.GRID_X) / (R.CELL_W + R.COL_GAP))
	if c < 0 or c >= D.MAX_SLOTS:
		return -1
	var rc: Rect2 = R.cell_rect(0, c)
	return c if x >= rc.position.x and x <= rc.end.x else -1

func _board_row_at(pos: Vector2) -> Vector2i:
	if pos.y < R.GRID_Y or pos.y >= R.cell_rect(D.ROWS - 1, 0).end.y:
		return Vector2i(-1, -1)
	var col: int = _col_of_x(pos.x)
	if col < 0:
		return Vector2i(-1, -1)
	var r: int = int((pos.y - R.GRID_Y) / (R.CELL_H + R.ROW_GAP))
	return Vector2i(clampi(r, 0, D.ROWS - 1), col)

func _cell_center(row: int, col: int, size: int = 1) -> Vector2:
	return R.cell_rect(maxi(0, row), col, maxi(1, size)).get_center()

func _merge_col_of(preview: Dictionary) -> int:
	var dst: Dictionary = run.find_item(int(preview.get("merge_uid", -1)))
	return int(dst.get("col", -1))

func _can_control(row: int) -> bool:
	return net == null or net.can_control_row(row)

# ── 悬停详情 ──────────────────────────────────────────────────────────────────
func _set_hover(info: Dictionary) -> void:
	if _hover_info == info:
		return
	_hover_info = info
	_hover_uid = int(info.get("uid", -1))
	_hover_relic = int(info.get("relic_idx", -1))
	_hover_skill = int(info.get("skill_idx", -1))
	if theater != null:
		theater.hovered_skill = _hover_skill
	emit_signal("hover_changed", info)
	queue_redraw()

func _hover_at(pos: Vector2) -> void:
	var info: Dictionary = {"kind": "none", "uid": -1, "relic_id": "", "skill_idx": -1, "relic_idx": -1}
	if run != null:
		var si: int = _boss_skill_hit(pos)
		if si >= 0:
			info = {"kind": "skill", "uid": -1, "relic_id": "", "skill_idx": si, "relic_idx": -1}
		else:
			for i in run.relics.size():
				if R.relic_rect(i).has_point(pos):
					info = {"kind": "relic", "uid": -1, "relic_id": str(run.relics[i]), "skill_idx": -1, "relic_idx": i}
					break
		if str(info.kind) == "none":
			var it: Dictionary = _hit_any(pos)
			if not it.is_empty():
				info = {"kind": "item", "uid": int(it.get("uid", -1)), "relic_id": "", "skill_idx": -1, "relic_idx": -1}
	_set_hover(info)

# ── 预览 ──────────────────────────────────────────────────────────────────────
func _preview_for(mouse: Vector2) -> Dictionary:
	if run == null or dragging.is_empty():
		return {}
	if bag_drop_rect.size.x > 0.0 and bag_drop_rect.has_point(mouse):
		return {"to_bag": true, "ok": true, "bag_btn": true, "row": -1}
	var uid: int = int(dragging.get("uid", -1))
	if backpack_open and R.BAG_RECT.has_point(mouse):
		var bcol: int = _bag_col_at(mouse, int(dragging.get("size", 1)))
		var pr: Dictionary = run.preview_move(uid, -1, bcol)
		pr["to_bag"] = true
		pr["to_col"] = bcol
		pr["merge_col"] = _merge_col_of(pr)
		return pr
	var cell: Vector2i = _board_row_at(mouse)
	if cell.x < 0:
		return {"ok": false, "row": -1}
	var pr2: Dictionary = run.preview_move(uid, cell.x, cell.y)
	pr2["row"] = cell.x
	pr2["col"] = cell.y
	# 队友行：允许预览推挤位置（互赠二次确认由落点后的 move 路由触发）
	pr2["gift"] = cell.x != int(run.find_item(uid).get("owner_row", cell.x))
	pr2["merge"] = int(pr2.get("merge_uid", -1)) >= 0
	pr2["merge_col"] = _merge_col_of(pr2)
	return pr2

func _drag_state() -> Dictionary:
	if run == null or dragging.is_empty():
		return {"bag_open": backpack_open}
	var uid: int = int(dragging.get("uid", -1))
	var it: Dictionary = run.find_item(uid)
	var preview: Dictionary = _preview_for(dragging.get("mouse", Vector2.ZERO))
	return {
		"bag_open": true,
		"uid": uid,
		"item_id": str(dragging.get("item_id", "")),
		"size": int(dragging.get("size", 1)),
		"to_bag": bool(preview.get("to_bag", false)),
		"to_col": int(preview.get("to_col", -1)),
		"merge_col": int(preview.get("merge_col", -1)),
		"ok": bool(preview.get("ok", false)),
		"moves": preview.get("placed", []),
		"from_bag": bool(dragging.get("from_bag", false)),
		"from_col": int(dragging.get("from_col", -1)),
		"src_size": int(it.get("size", dragging.get("size", 1))),
	}

# ── 公开 API ──────────────────────────────────────────────────────────────────
func cancel_drag() -> void:
	_pending.clear()
	dragging.clear()
	queue_redraw()

func toggle_backpack(force_open: int = -1) -> void:
	backpack_open = (not backpack_open) if force_open < 0 else force_open != 0
	if not backpack_open and not dragging.is_empty() and bool(dragging.get("from_bag", false)):
		_pending.clear()
		dragging.clear()
	queue_redraw()

func consume_events(events: Array) -> void:
	for ev in events:
		if not (ev is Dictionary):
			continue
		var e: Dictionary = ev
		match str(e.get("kind", "")):
			"beam":
				var col: Color = e.get("color", R.CYAN)
				if not e.has("color"):
					match str(e.get("type", "")):
						"haste": col = R.GOLD
						"heal": col = R.GREEN
				_beams.append({
					"t": BEAM_LIFE,
					"a": _cell_center(int(e.get("from_row", -1)), int(e.get("from_col", 0))),
					"b": _cell_center(int(e.get("to_row", 0)), int(e.get("to_col", 0))),
					"color": col,
				})
			"flash":
				_flashes.append({
					"t": FLASH_LIFE,
					"rect": R.cell_rect(int(e.get("row", 0)), int(e.get("col", 0)), int(e.get("size", 1))),
					"color": e.get("color", R.GOLD),
				})
	queue_redraw()

func clear_fx() -> void:
	_beams.clear()
	_flashes.clear()
	queue_redraw()

func flash_item(uid: int, color: Color = Color("#FFD166")) -> void:
	if run == null:
		return
	var it: Dictionary = run.find_item(uid)
	if it.is_empty():
		return
	var row: int = int(it.get("row", -1))
	var rect: Rect2 = R.bag_cell_rect(int(it.get("col", 0)), int(it.get("size", 1))) if row < 0 else R.cell_rect(row, int(it.get("col", 0)), int(it.get("size", 1)))
	_flashes.append({"t": FLASH_LIFE, "rect": rect, "color": color})
	queue_redraw()

func _process(dt: float) -> void:
	var dirty: bool = false
	if not _pending.is_empty() and _try_promote():
		dirty = true
	for i in range(_beams.size() - 1, -1, -1):
		_beams[i]["t"] = float(_beams[i]["t"]) - dt
		if float(_beams[i]["t"]) <= 0.0:
			_beams.remove_at(i)
			dirty = true
	for i in range(_flashes.size() - 1, -1, -1):
		_flashes[i]["t"] = float(_flashes[i]["t"]) - dt
		if float(_flashes[i]["t"]) <= 0.0:
			_flashes.remove_at(i)
	if dirty:
		queue_redraw()

# ── 输入 ──────────────────────────────────────────────────────────────────────
func _gui_input(ev: InputEvent) -> void:
	if run == null:
		return
	if ev is InputEventMouseMotion:
		_on_motion((ev as InputEventMouseMotion).position)
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		var pos: Vector2 = mb.position
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if str(run.phase) == "prep":
				_quick_click(pos)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if str(run.phase) == "prep" or (backpack_open and R.bag_close_rect().has_point(pos)):
				_on_press(pos)
			elif _hit_any(pos).size() > 0:
				var hit: Dictionary = _hit_any(pos)
				emit_signal("item_clicked", int(hit.get("uid", -1)))   # 战斗期仅允许单击查看
		elif not _pending.is_empty() or not dragging.is_empty():
			_on_release(pos)

## 单击 → 拖动升级：位移超阈值或按住超时，且对所属行有控制权才抬起。
func _try_promote() -> bool:
	var p: Dictionary = _pending
	var pos: Vector2 = p.get("mouse", p.press_pos)
	if pos.distance_to(p.press_pos) < DRAG_DIST and Time.get_ticks_msec() - int(p.press_ms) < HOLD_MS:
		return false
	if str(run.phase) != "prep" or not _can_control(int(p.owner_row)):
		return false
	var d: Dictionary = p.duplicate()
	d.erase("bound")
	dragging = d
	_pending.clear()
	return true

func _on_motion(pos: Vector2) -> void:
	if not dragging.is_empty():
		dragging["mouse"] = pos
		queue_redraw()
		return
	if not _pending.is_empty():
		_pending["mouse"] = pos
		if _try_promote():
			dragging["mouse"] = pos
			queue_redraw()
		return
	_hover_at(pos)

func _finish_swap(r1: int, r2: int) -> void:
	if net != null and not _can_control(r1) and not _can_control(r2):
		return
	emit_signal("swap_requested", r1, r2)

func _pick_swap(r: int) -> void:
	if str(run.phase) != "prep":
		return
	if swap_src < 0:
		if _can_control(r):
			swap_src = r
	elif swap_src == r:
		swap_src = -1
	else:
		_finish_swap(swap_src, r)
		swap_src = -1
	queue_redraw()

func _on_press(pos: Vector2) -> void:
	if backpack_open and R.bag_close_rect().has_point(pos):
		backpack_open = false
		emit_signal("state_changed")
		queue_redraw()
		return
	var st: Dictionary = _stash_hit(pos)   # 顶部背包优先于首领技能区
	if not st.is_empty():
		_begin_press(st, pos)
		return
	if str(run.phase) != "prep":
		return
	for r in D.ROWS:
		if R.swap_btn_rect(r).has_point(pos):
			_pick_swap(r)
			return
	for r in D.ROWS:
		if R.hero_rect(r).has_point(pos):
			if swap_src >= 0 and swap_src != r:
				_finish_swap(swap_src, r)
				swap_src = -1
				queue_redraw()
				return
			swap_src = -1
			run.selected_row = r
			emit_signal("hero_selected", r)
			queue_redraw()
			return
	if _boss_skill_hit(pos) >= 0:
		return
	var hit: Dictionary = _board_hit(pos)
	if hit.is_empty():
		emit_signal("unlock_requested")   # 矩阵空白处单击：解除详情锁定
		return
	_begin_press(hit, pos)

func _begin_press(hit: Dictionary, pos: Vector2) -> void:
	swap_src = -1
	_pending = {
		"uid": int(hit.get("uid", -1)),
		"item_id": str(hit.get("item_id", "")),
		"size": int(hit.get("size", 1)),
		"from_bag": int(hit.get("row", 1)) < 0,
		"from_col": int(hit.get("col", 0)),
		"owner_row": int(hit.get("owner_row", hit.get("row", -1))),
		"press_pos": pos,
		"mouse": pos,
		"press_ms": Time.get_ticks_msec(),
	}

func _on_release(pos: Vector2) -> void:
	if run == null:
		return
	if not dragging.is_empty():
		var uid: int = int(dragging.get("uid", -1))
		var sz: int = int(dragging.get("size", 1))
		var cell: Vector2i = _board_row_at(pos)
		var row_ok: bool = cell.x >= 0 and run.unlocked_cols().has(cell.y)
		if sell_drop_rect.size.x > 0.0 and sell_drop_rect.has_point(pos):
			emit_signal("sell_requested", uid)
		elif bag_drop_rect.size.x > 0.0 and bag_drop_rect.has_point(pos):
			emit_signal("move_requested", uid, -1, 0)
		elif backpack_open and R.BAG_RECT.has_point(pos):
			emit_signal("move_requested", uid, -1, _bag_col_at(pos, sz))
		elif row_ok:
			emit_signal("move_requested", uid, cell.x, cell.y)
		dragging.clear()
		queue_redraw()
		return
	if not _pending.is_empty():
		var uid2: int = int(_pending.get("uid", -1))
		_pending.clear()
		emit_signal("item_clicked", uid2)
		queue_redraw()

func _quick_click(pos: Vector2) -> void:
	if str(run.phase) != "prep":
		return
	var hit: Dictionary = _hit_any(pos)
	if hit.is_empty():
		return
	var row: int = int(hit.get("row", -1))
	var owner: int = int(hit.get("owner_row", row))
	if not _can_control(owner if row < 0 else row):
		return
	emit_signal("bag_quick_requested", int(hit.get("uid", -1)), row >= 0)

# ── 绘制 ──────────────────────────────────────────────────────────────────────
func _is_adjacent(pos: Dictionary, it: Dictionary) -> bool:
	var r: int = int(it.get("row", -2))
	var c: int = int(it.get("col", 0))
	var s: int = int(it.get("size", 1))
	var row: int = int(pos.get("row", -1))
	var col: int = int(pos.get("col", 0))
	var sz: int = int(dragging.get("size", 1))
	if row < 0 or int(it.get("uid", -1)) == int(dragging.get("uid", -1)):
		return false
	return (r == row - 1 or r == row + sz) and c < col + sz and col < c + s or (r == row and (c + s == col or c == col + sz))

func _draw() -> void:
	R.draw_workspace_bg(self)
	if run == null:
		return
	R.draw_top_hud(self, run, _hover_relic)
	R.draw_boss_board(self, run, _hover_skill)
	R.draw_hero_headers(self, run, swap_src, net)
	R.draw_matrix_grid(self, run)
	var item_mode: bool = not dragging.is_empty()
	var preview: Dictionary = _preview_for(dragging.get("mouse", Vector2.ZERO))
	for it in run.loadout:
		var uid: int = int(it.get("uid", -1))
		var opts: Dictionary = {}
		if item_mode:
			if uid == int(dragging.get("uid", -1)):
				opts["dim"] = true
			elif bool(preview.get("ok", false)) and uid == int(preview.get("merge_uid", -1)):
				opts["merge_glow"] = true
			elif bool(preview.get("ok", false)) and _is_adjacent(preview, it):
				opts["highlight"] = true
			elif bool(preview.get("ok", false)) and int(preview.get("row", -1)) >= 0:
				opts["dim"] = true
		elif uid == _hover_uid:
			opts["highlight"] = true
		var rect: Rect2 = R.cell_rect(int(it.get("row", 0)), int(it.get("col", 0)), int(it.get("size", 1)))
		R.draw_item_card(self, rect, it, _sim_item(uid), opts, run.sim)
		if uid == locked_uid:
			_draw_lock_ring(rect)
	R.draw_board_fx(self, _beams, _flashes)
	if backpack_open:
		R.draw_backpack_drawer(self, run, _drag_state(), _hover_uid)
		for it in run.stash_items:
			if int(it.get("uid", -1)) == locked_uid:
				_draw_lock_ring(R.bag_cell_rect(int(it.get("col", 0)), int(it.get("size", 1))))
	if item_mode:
		var payload: Dictionary = dragging.duplicate()
		var it_d: Dictionary = run.find_item(int(dragging.get("uid", -1)))
		if not it_d.is_empty():
			payload["item"] = it_d
			payload["tier"] = int(it_d.get("tier", 0))
			payload["mods"] = it_d.get("mods", {})
		payload["sim_item"] = _sim_item(int(dragging.get("uid", -1)))
		R.draw_drag_overlay(self, run, payload, preview)

func _draw_lock_ring(rect: Rect2) -> void:
	var edge: Rect2 = rect.grow(4.0)
	R.rr(self, edge, Color(R.CYAN, 0.10), 14.0, R.CYAN, 3.5)
	R.rr(self, edge.grow(-3.0), Color.TRANSPARENT, 11.0, Color(R.GOLD, 0.85), 1.5)
