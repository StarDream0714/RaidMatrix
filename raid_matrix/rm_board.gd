extends Control
## Raid Matrix 矩阵交互画布：Boss 1×8 技能盘悬停 / 4×8 拖拽推挤与合成预览 / 可折叠 8 格背包 / 战斗连携光束。
## 全部布局与绘制委托 rm_draw.gd；逻辑委托 rm_run.gd（preview_move）；动作统一经信号交由 rm_main.gd 单机或联机路由。
const D := preload("res://raid_matrix/rm_data.gd")
const R := preload("res://raid_matrix/rm_draw.gd")
const DRAG_DIST := 12.0
const HOLD_MS := 220
const BEAM_LIFE := 0.28
const FLASH_LIFE := 0.22

signal focus_requested(col: int)
signal state_changed
signal hero_selected(row: int)
signal hover_changed(info: Dictionary)
signal sell_requested(uid: int)
signal bag_quick_requested(uid: int, to_bag: bool)
signal item_clicked(uid: int)
signal tactic_clicked(uid: int, rect: Rect2)
signal unlock_requested
signal move_requested(uid: int, to_row: int, to_col: int)
signal swap_requested(r1: int, r2: int)
signal external_drop_requested(payload: Dictionary, to_row: int, to_col: int)
signal inspect_requested(info: Dictionary)

var run: RefCounted = null
var theater: Control = null
var backpack_open: bool = false
var sell_drop_rect: Rect2 = Rect2()
var bag_drop_rect: Rect2 = Rect2()   # 顶部「背包 B」按钮全局矩形：拖到此处即收入背包
var swap_src: int = -1
var scouting := false
var dragging: Dictionary = {}
var _pending: Dictionary = {}   # 按下物品后等待判定单击 / 拖动
var net: Node = null   # 可选 rm_net.gd：行头身份胶囊 + 行权限校验
var locked_uid: int = -1   # 当前锁定详情面板的物品 uid：绘制醒目标识
var visual_sub_dt: float = 0.0   # 由 rm_main.gd 每帧写入的子帧插值增量，驱动冷却遮罩 60–144 FPS 丝滑动画
var drag_overlay: Control = null   # 可选顶层透明画布：拖出的技能卡挂在所有面板正上方

var _beams: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _hover_info: Dictionary = {"kind": "none", "uid": -1, "skill_idx": -1}
var _hover_uid: int = -1
var _hover_skill: int = -1
var _hover_boss_talent: int = -1
var _hover_hero_skill: Vector2i = Vector2i(-1, -1)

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

## 可自由整理的时段：整备 + 奇遇/掉落（战斗与结算除外）。打开背包、拖拽、换位、卖卡、切条件全部复用。
func _editable() -> bool:
	return run != null and str(run.phase) in R.EDIT_PHASES

func _boss_skill_hit(pos: Vector2) -> int:
	if run == null or run.sim == null or (backpack_open and R.BAG_RECT.has_point(pos)):
		return -1
	var skills: Array = run.sim.boss.get("skills", [])
	for i in skills.size():
		var sk: Dictionary = skills[i]
		if R.boss_cell_rect(int(sk.get("row", 0)), int(sk.get("col", i)), int(sk.get("size", 1))).has_point(pos):
			return i
	return -1

func _boss_talent_hit(pos: Vector2) -> int:
	if run == null or run.sim == null or (backpack_open and R.BAG_RECT.has_point(pos)):
		return -1
	var talents: Array = run.sim.boss.get("talents", [])
	for i in mini(talents.size(), 3):
		if R.boss_talent_rect(i).has_point(pos):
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
	for it in run.stash_of(int(run.selected_row)):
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

## 预览落点以挤位预测的实际列为准（贴边目标会被回夹到可放列），合并时无 placed 则用原列。
func _placed_col(preview: Dictionary, uid: int, fallback: int) -> int:
	for p: Dictionary in preview.get("placed", []):
		if int(p.get("uid", -1)) == uid:
			return int(p.get("col", fallback))
	return fallback

## 释放时会接受的目标列：首领掉落用下一幕列，其余用当前已解锁列。
func _drop_col_ok(src: String, col: int) -> bool:
	if src == "boss_drop":
		var bd_act: int = int(run.boss_drop.get("act", run.current_act()))
		return (D.ACT_UNLOCKED_COLS.get(mini(bd_act + 1, 3), []) as Array).has(col)
	return run.unlocked_cols().has(col)

func _can_control(row: int) -> bool:
	return net == null or net.can_control_row(row)

# ── 悬停详情 ──────────────────────────────────────────────────────────────────
func _set_hover(info: Dictionary) -> void:
	if _hover_info == info:
		return
	_hover_info = info
	var kind: String = str(info.get("kind", ""))
	_hover_uid = int(info.get("uid", -1)) if kind == "item" else -1
	_hover_skill = int(info.get("idx", -1)) if kind == "boss_skill" else -1
	_hover_hero_skill = Vector2i(int(info.get("row", -1)), int(info.get("idx", -1))) if kind == "talent" else Vector2i(-1, -1)
	if theater != null:
		theater.hovered_skill = _hover_skill
	emit_signal("hover_changed", info)
	queue_redraw()

func _hero_skill_hit(pos: Vector2) -> Vector2i:
	if run == null:
		return Vector2i(-1, -1)
	for r in D.ROWS:
		if r >= run.roster.size():
			continue
		var skills: Array = run.roster[r].get("skills", [])
		for i in mini(skills.size(), 10):
			if R.hero_skill_rect(r, i).has_point(pos):
				return Vector2i(r, i)
	return Vector2i(-1, -1)

## 战中状态胶囊命中：首领状态（未被打开的背包遮挡）+ 四名队友状态。矩形与 rm_draw 绘制共用单一事实源。
func _status_hit(pos: Vector2) -> Dictionary:
	if run == null or run.sim == null:
		return {}
	if not (backpack_open and R.BAG_RECT.has_point(pos)):
		for p in R.boss_status_pills(run.sim.boss):
			if (p.rect as Rect2).has_point(pos):
				return {"kind": "status", "status_key": str(p.key), "label": str(p.label), "value": int(p.value), "sec": float(p.sec),
					"target": "boss", "target_name": str(run.sim.boss.get("name", "首领")), "rect": p.rect, "uid": -1, "skill_idx": -1}
	var hate_row: int = int(run.sim.get_hate_target().get("row", -1))
	for r in D.ROWS:
		if r >= run.sim.heroes.size():
			break
		var hero: Dictionary = run.sim.heroes[r]
		for p in R.hero_status_pills(r, hero, r == hate_row):
			if (p.rect as Rect2).has_point(pos):
				return {"kind": "status", "status_key": str(p.key), "label": str(p.label), "value": int(p.value), "sec": float(p.sec),
					"target": "hero", "target_name": str(hero.get("name", "")), "rect": p.rect, "uid": -1, "skill_idx": -1}
	return {}

## 完整命中信息：首领技能 > 首领天赋 > 个人天赋 > 战斗状态 > 棋盘/背包道具。悬停与右键检视共用同一份构造。
func _info_at(pos: Vector2) -> Dictionary:
	var info: Dictionary = {"kind": "none", "uid": -1, "skill_idx": -1}
	if run == null:
		return info
	var si: int = _boss_skill_hit(pos)
	var ti: int = _boss_talent_hit(pos)
	var hs: Vector2i = _hero_skill_hit(pos)
	if si >= 0:
		var bskills: Array = run.sim.boss.get("skills", [])
		var sk: Dictionary = bskills[si] if si < bskills.size() else {}
		info = {"kind": "boss_skill", "idx": si, "skill": sk, "skill_idx": si, "uid": -1,
			"rect": R.boss_cell_rect(int(sk.get("row", 0)), int(sk.get("col", si)), int(sk.get("size", 1)))}
	elif ti >= 0:
		var talents: Array = run.sim.boss.get("talents", [])
		var tid: String = str(talents[ti]) if ti < talents.size() else ""
		info = {"kind": "boss_talent", "talent_id": tid, "talent_idx": ti, "rect": R.boss_talent_rect(ti), "uid": -1, "skill_idx": -1}
	elif hs.x >= 0:
		var sk_list: Array = run.roster[hs.x].get("skills", []) if hs.x < run.roster.size() else []
		if hs.y < sk_list.size():
			info = {"kind": "talent", "skill_id": R.skill_id_of(sk_list[hs.y]), "tier": R.skill_tier_of(sk_list[hs.y]),
				"row": hs.x, "idx": hs.y, "rect": R.hero_skill_rect(hs.x, hs.y), "uid": -1, "skill_idx": -1}
	else:
		var st: Dictionary = _status_hit(pos)
		if not st.is_empty():
			return st
		var it: Dictionary = _hit_any(pos)
		if not it.is_empty():
			var uid: int = int(it.get("uid", -1))
			var row: int = int(it.get("row", -1))
			var rect: Rect2 = R.bag_cell_rect(int(it.get("col", 0)), int(it.get("size", 1))) if row < 0 else R.cell_rect(row, int(it.get("col", 0)), int(it.get("size", 1)))
			info = {"kind": "item", "uid": uid, "item": it, "sim_item": _sim_item(uid), "rect": rect,
				"item_id": str(it.get("item_id", "")), "tier": int(it.get("tier", 0)), "skill_idx": -1}
	return info

func _hover_at(pos: Vector2) -> void:
	if not dragging.is_empty():
		_set_hover({"kind": "none", "uid": -1, "skill_idx": -1})
		return
	var info: Dictionary = _info_at(pos)
	_hover_boss_talent = int(info.get("talent_idx", -1)) if str(info.get("kind", "")) == "boss_talent" else -1
	_set_hover(info)

## 单击有备选触发条件的技能。
func _tactic_payload(uid: int) -> Array:
	if run == null:
		return []
	var it: Dictionary = run.find_item(uid)
	if it.is_empty():
		return []
	var def: Dictionary = D.ITEMS.get(str(it.get("item_id", "")), {})
	if (def.get("selectable_conditions", []) as Array).is_empty():
		return []
	var row: int = int(it.get("row", -1))
	var rect: Rect2 = R.bag_cell_rect(int(it.get("col", 0)), int(it.get("size", 1))) if row < 0 else R.cell_rect(row, int(it.get("col", 0)), int(it.get("size", 1)))
	return [uid, rect]

func _emit_tactic(uid: int) -> void:
	var payload: Array = _tactic_payload(uid)
	if payload.is_empty():
		return
	var rect: Rect2 = payload[1]
	emit_signal("tactic_clicked", uid, rect)

# ── 预览 ──────────────────────────────────────────────────────────────────────
func _preview_for(mouse: Vector2) -> Dictionary:
	if run == null or dragging.is_empty():
		return {}
	var bag_btn := bag_drop_rect.size.x > 0.0 and bag_drop_rect.has_point(mouse)
	var to_bag := bag_btn or (backpack_open and R.BAG_RECT.has_point(mouse))
	var sz: int = int(dragging.get("size", 1))
	if dragging.has("source"):
		# 外部拖拽（奇遇跨职 / 首领掉落 / 研习商店）：按 run.preview_external_drop 预览
		var src: String = str(dragging.get("source", ""))
		var owner_row: int = int(dragging.get("owner_row", 0))
		var item_id: String = str(dragging.get("item_id", ""))
		var tier: int = int(dragging.get("tier", 0))
		if to_bag:
			var bcol_e: int = 0 if bag_btn else _bag_col_at(mouse, sz)
			var prb: Dictionary = run.preview_external_drop(owner_row, item_id, tier, -1, bcol_e, false)
			prb["to_bag"] = true
			prb["row"] = -1
			prb["to_col"] = _placed_col(prb, -999, bcol_e)
			prb["col"] = bcol_e
			prb["merge_col"] = _merge_col_of(prb)
			return prb
		var cell_e: Vector2i = _board_row_at(mouse)
		if cell_e.x < 0:
			return {"ok": false, "row": -1}
		if src != "boss_drop" and cell_e.x != owner_row:
			return {"ok": false, "row": cell_e.x, "col": cell_e.y}
		if not _drop_col_ok(src, cell_e.y):
			return {"ok": false, "row": cell_e.x, "col": cell_e.y}
		var pre: Dictionary = run.preview_external_drop(owner_row, item_id, tier, cell_e.x, cell_e.y, src == "boss_drop")
		pre["row"] = cell_e.x
		pre["col"] = _placed_col(pre, -999, cell_e.y)
		pre["merge"] = int(pre.get("merge_uid", -1)) >= 0
		pre["merge_col"] = _merge_col_of(pre)
		return pre
	var uid: int = int(dragging.get("uid", -1))
	if to_bag:
		var bcol: int = 0 if bag_btn else _bag_col_at(mouse, sz)
		var pr: Dictionary = run.preview_move(uid, -1, bcol)
		pr["to_bag"] = true
		pr["to_col"] = _placed_col(pr, uid, bcol)
		pr["merge_col"] = _merge_col_of(pr)
		return pr
	var cell: Vector2i = _board_row_at(mouse)
	if cell.x < 0:
		return {"ok": false, "row": -1}
	if not run.unlocked_cols().has(cell.y):
		return {"ok": false, "row": cell.x, "col": cell.y}
	var pr2: Dictionary = run.preview_move(uid, cell.x, cell.y)
	pr2["row"] = cell.x
	pr2["col"] = _placed_col(pr2, uid, cell.y)
	# 队友行：允许预览推挤位置（互赠二次确认由落点后的 move 路由触发）
	pr2["gift"] = cell.x != int(run.find_item(uid).get("owner_row", cell.x))
	pr2["merge"] = int(pr2.get("merge_uid", -1)) >= 0
	pr2["merge_col"] = _merge_col_of(pr2)
	return pr2

func _drag_state() -> Dictionary:
	if run == null or dragging.is_empty():
		return {"bag_open": backpack_open}
	var uid: int = int(dragging.get("uid", -1))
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
	}

# ── 公开 API ──────────────────────────────────────────────────────────────────
func cancel_drag() -> void:
	_pending.clear()
	dragging.clear()
	queue_redraw()
	if drag_overlay != null:
		drag_overlay.queue_redraw()

## 外部拖拽入口：奇遇跨职技能 / 首领掉落 / 研习商店购入，统一由全局鼠标事件接管移动与松手。
func begin_external_drag(payload: Dictionary) -> void:
	_pending.clear()
	dragging = payload.duplicate()
	dragging["mouse"] = get_local_mouse_position()
	_set_hover({"kind": "none", "uid": -1, "skill_idx": -1})
	queue_redraw()
	if drag_overlay != null:
		drag_overlay.queue_redraw()

func toggle_backpack(force_open: int = -1) -> void:
	backpack_open = (not backpack_open) if force_open < 0 else force_open != 0
	if not backpack_open and not dragging.is_empty() and bool(dragging.get("from_bag", false)):
		_pending.clear()
		dragging.clear()
	queue_redraw()
	if drag_overlay != null:
		drag_overlay.queue_redraw()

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
			"boss_beam":
				# 首领行 1 → 行 0 的纵向充能光束
				var bcol: Color = e.get("color", R.GOLD)
				var fr_col: int = int(e.get("from_col", 0))
				var to_col: int = int(e.get("to_col", fr_col))
				var fr_row: int = int(e.get("from_row", 1))
				var to_row: int = int(e.get("to_row", 0))
				_beams.append({
					"t": BEAM_LIFE,
					"a": R.boss_cell_rect(clampi(fr_row, 0, 1), clampi(fr_col, 0, D.MAX_SLOTS - 1)).get_center(),
					"b": R.boss_cell_rect(clampi(to_row, 0, 1), clampi(to_col, 0, D.MAX_SLOTS - 1)).get_center(),
					"color": bcol,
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
	if drag_overlay != null and not dragging.is_empty():
		drag_overlay.queue_redraw()

# ── 全局输入接管（外部拖拽移动 / 松手）────────────────────────────────────────
func _input(ev: InputEvent) -> void:
	if dragging.is_empty() or not dragging.has("source"):
		return
	if ev is InputEventMouseMotion:
		var pos: Vector2 = make_input_local(ev).position
		dragging["mouse"] = pos
		queue_redraw()
		if drag_overlay != null:
			drag_overlay.queue_redraw()
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
			_on_release(make_input_local(mb).position)
			get_viewport().set_input_as_handled()

# ── 输入 ──────────────────────────────────────────────────────────────────────
func _gui_input(ev: InputEvent) -> void:
	if run == null:
		return
	if ev is InputEventMouseMotion:
		_on_motion((ev as InputEventMouseMotion).position)
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		var pos: Vector2 = mb.position
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			# 右键专用于详细检视（不进入拖拽）；Shift + 左键 才做原来的快捷存取背包。
			if mb.pressed and dragging.is_empty():
				_pending.clear()
				var info: Dictionary = _info_at(pos)
				if not (str(info.get("kind", "none")) in ["none", "status"]):
					emit_signal("inspect_requested", info)
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			if mb.shift_pressed:
				_quick_click(pos)
				return
			if not dragging.is_empty() and dragging.has("source"):
				return
			if _editable() or (backpack_open and R.bag_close_rect().has_point(pos)):
				_on_press(pos)
			elif _hit_any(pos).size() > 0:
				var clicked: Dictionary = _hit_any(pos)
				var cuid: int = int(clicked.get("uid", -1))
				emit_signal("item_clicked", cuid)   # 战斗期仅允许单击查看
				_emit_tactic(cuid)
		elif not _pending.is_empty() or not dragging.is_empty():
			_on_release(pos)

## 单击 → 拖动升级：位移超阈值或按住超时，且对所属行有控制权才抬起。
func _try_promote() -> bool:
	var p: Dictionary = _pending
	var pos: Vector2 = p.get("mouse", p.press_pos)
	if pos.distance_to(p.press_pos) < DRAG_DIST and Time.get_ticks_msec() - int(p.press_ms) < HOLD_MS:
		return false
	if not _editable():
		return false
	if not _can_control(int(p.owner_row) if int(p.owner_row) >= 0 else int(run.selected_row)):
		return false
	var d: Dictionary = p.duplicate()
	d.erase("bound")
	dragging = d
	_pending.clear()
	_set_hover({"kind": "none", "uid": -1, "skill_idx": -1})
	return true

func _on_motion(pos: Vector2) -> void:
	if not dragging.is_empty():
		dragging["mouse"] = pos
		queue_redraw()
		if drag_overlay != null:
			drag_overlay.queue_redraw()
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
	if not _editable():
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
	if not _editable():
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
			emit_signal("hero_selected", r)
			queue_redraw()
			return
	if _boss_skill_hit(pos) >= 0 or _boss_talent_hit(pos) >= 0:
		var col := _col_of_x(pos.x)
		if (scouting or run.phase == "prep") and col >= 0:
			focus_requested.emit(col)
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
		"owner_row": int(hit.get("owner_row", hit.get("row", -1))),
		"press_pos": pos,
		"mouse": pos,
		"press_ms": Time.get_ticks_msec(),
	}

func _on_release(pos: Vector2) -> void:
	if run == null:
		return
	if not dragging.is_empty():
		var sz: int = int(dragging.get("size", 1))
		var cell: Vector2i = _board_row_at(pos)
		if dragging.has("source"):
			var src: String = str(dragging.get("source", ""))
			var owner_row: int = int(dragging.get("owner_row", 0))
			var payload: Dictionary = dragging.duplicate()
			var on_bag_btn: bool = bag_drop_rect.size.x > 0.0 and bag_drop_rect.has_point(pos)
			var in_bag: bool = backpack_open and R.BAG_RECT.has_point(pos)
			if on_bag_btn or in_bag:
				emit_signal("external_drop_requested", payload, -1, 0 if on_bag_btn else _bag_col_at(pos, sz))
			elif src == "boss_drop" and sell_drop_rect.size.x > 0.0 and sell_drop_rect.has_point(pos):
				emit_signal("external_drop_requested", payload, -2, -2)
			elif cell.x >= 0:
				if _drop_col_ok(src, cell.y) and (src == "boss_drop" or cell.x == owner_row):
					emit_signal("external_drop_requested", payload, cell.x, cell.y)
			dragging.clear()
			queue_redraw()
			if drag_overlay != null:
				drag_overlay.queue_redraw()
			return
		var uid: int = int(dragging.get("uid", -1))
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
		if drag_overlay != null:
			drag_overlay.queue_redraw()
		return
	if not _pending.is_empty():
		var uid2: int = int(_pending.get("uid", -1))
		_pending.clear()
		emit_signal("item_clicked", uid2)
		_emit_tactic(uid2)
		queue_redraw()

func _quick_click(pos: Vector2) -> void:
	if not _editable():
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
	return (r == row - 1 or r == row + 1) and c < col + sz and col < c + s or (r == row and (c + s == col or c == col + sz))

func _draw() -> void:
	R.draw_workspace_bg(self, run)
	if run == null:
		return
	R.draw_top_hud(self, run)
	if scouting or not (str(run.phase) in ["personal_event", "boss_drop"]):
		R.draw_boss_board(self, run, _hover_skill, visual_sub_dt, _hover_boss_talent)
	R.draw_hero_headers(self, run, swap_src, net, _hover_hero_skill)
	R.draw_matrix_grid(self, run)
	var item_mode: bool = not dragging.is_empty()
	var preview: Dictionary = _preview_for(dragging.get("mouse", Vector2.ZERO))
	var show_sell: bool = str(run.phase) in ["personal_event", "boss_drop"]
	for it in run.loadout:
		var uid: int = int(it.get("uid", -1))
		var opts: Dictionary = {"sell_price": show_sell}
		if item_mode:
			if uid == int(dragging.get("uid", -1)) and not dragging.has("source"):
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
		R.draw_item_card(self, rect, it, _sim_item(uid), opts, run.sim, visual_sub_dt)
		if uid == locked_uid:
			_draw_lock_ring(rect)
	if run.focus_col >= 0 and (scouting or run.phase in ["prep", "combat"]) and not item_mode:
		var rect := R.boss_cell_rect(0, run.focus_col).merge(R.cell_rect(3, run.focus_col))
		var ink := Color("#097BB4")
		draw_rect(rect.grow(3), ink, false, 3.0)
		draw_circle(Vector2(rect.get_center().x, rect.position.y), 6, ink)
	if not item_mode:
		R.draw_first_battle_guide(self, run)
	R.draw_board_fx(self, _beams, _flashes)
	if backpack_open:
		R.draw_backpack_drawer(self, run, _drag_state(), _hover_uid)
		for it in run.stash_of(int(run.selected_row)):
			if int(it.get("uid", -1)) == locked_uid:
				_draw_lock_ring(R.bag_cell_rect(int(it.get("col", 0)), int(it.get("size", 1))))
	if item_mode:
		if drag_overlay != null:
			drag_overlay.queue_redraw()
		else:
			draw_drag_layer(self)

## 独立顶层浮卡：由 rm_main.gd 挂在 z_index=18 的透明画布每帧调用，确保拖出的技能卡浮在所有面板正上方。
func draw_drag_layer(c: CanvasItem) -> void:
	if run == null or dragging.is_empty():
		return
	var payload: Dictionary = dragging.duplicate()
	if not dragging.has("source"):
		var it_d: Dictionary = run.find_item(int(dragging.get("uid", -1)))
		if not it_d.is_empty():
			payload["item"] = it_d
			payload["tier"] = int(it_d.get("tier", 0))
			payload["mods"] = it_d.get("mods", {})
		payload["sim_item"] = _sim_item(int(dragging.get("uid", -1)))
	var preview: Dictionary = _preview_for(dragging.get("mouse", Vector2.ZERO))
	payload["scouting"] = scouting
	R.draw_drag_overlay(c, run, payload, preview)

func _draw_lock_ring(rect: Rect2) -> void:
	var edge: Rect2 = rect.grow(4.0)
	R.rr(self, edge, Color(R.CYAN, 0.10), 14.0, R.CYAN, 3.5)
	R.rr(self, edge.grow(-3.0), Color.TRANSPARENT, 11.0, Color(R.GOLD, 0.85), 1.5)
