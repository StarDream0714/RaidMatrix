extends Control
## Raid Matrix（团队纵横矩阵）MVP v0.1 主控脚本
## 职责：固定步长战斗循环、整备期拖拽/换位/条件菜单/商店与暂存交互、倍速栏、底部商店·战报条、3 个全屏居中弹窗。
## 布局：BOTTOM_INNER 严格位于 R.BOTTOM_RECT 内；SPEED_RECT 严格位于 R.TELEM_RECT 底部预留区；不遮挡矩阵。

const D := preload("res://raid_matrix/rm_data.gd")
const R := preload("res://raid_matrix/rm_draw.gd")
const RMRun := preload("res://raid_matrix/rm_run.gd")
const Board := preload("res://raid_matrix/rm_board.gd")
const Sfx := preload("res://game/v4_sfx.gd")

const SPEED_RECT := Rect2(1620, 852, 272, 74)       # R.TELEM_RECT 底部预留倍速区
const BOTTOM_INNER := Rect2(16, 956, 1888, 116)     # R.BOTTOM_RECT 内边距区
const SELL_RECT := Rect2(1224, 990, 128, 74)
const STASH_X := 832.0
const STASH_Y := 990.0
const STASH_W := 90.0
const STASH_H := 74.0
const STASH_STEP := 97.0
const REPORT_LINES := 4
const WIPE_LINES := 8
const DRAG_START := 8.0
const CAT_NAMES := {"ARMOR": "护甲", "WEAPON": "武器", "SPELL": "法术", "TACTIC": "战术", "TOTEM": "图腾"}
const SPEED_KEYS := ["pause", "1", "2"]
const SPEED_TEXTS := ["暂停", "1×", "2×"]

@onready var board: Board = $RMBoard
@onready var sfx: Sfx = $V4Sfx

var run: RMRun = null
var speed: int = 1
var paused: bool = false
var acc: float = 0.0
var _log_seen: int = 0
var _press_kind: String = ""
var _press_pos: Vector2 = Vector2.ZERO
var _press_item: Dictionary = {}
var _press_stash: int = -1
var _ui_phase: String = ""
var _modal_msg: String = ""
var _modal_err: bool = false

var _prep_bar: Control = null
var _combat_bar: Control = null
var _shop_title: Label = null
var _reroll_btn: Button = null
var _status_lbl: Label = null
var _gift_lbl: Label = null
var _offer_btns: Array[Button] = []
var _offer_names: Array[Label] = []
var _offer_prices: Array[Label] = []
var _offer_infos: Array[Label] = []
var _stash_nodes: Array[Dictionary] = []
var _report_rows: Array[Dictionary] = []
var _speed_btns: Dictionary = {}
var _modals: Dictionary = {}

# ── 初始化 / 主循环 ───────────────────────────────────────────────────────────
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	run = RMRun.new()
	run.new_run(2026)
	board.run = run
	_build_ui()
	_refresh_all()
	_set_status("左键拖拽整备矩阵；右键战术道具切换触发条件", false)

func _process(delta: float) -> void:
	board.tick(delta)
	_update_hover()
	if str(run.phase) != "combat" or paused:
		return
	acc += minf(delta, 0.25) * float(speed)
	while acc >= D.FIXED_DT and str(run.sim.result) == "":
		acc -= D.FIXED_DT
		run.sim.step(D.FIXED_DT)
		_drain_fx()
	if str(run.sim.result) != "":
		acc = 0.0
		_finish_battle()
	else:
		_sync_log()

func _drain_fx() -> void:
	var evs: Array[Dictionary] = run.sim.pop_fx()
	if evs.is_empty():
		return
	board.consume_fx(evs)
	for ev in evs:
		match str(ev.get("kind", "")):
			"beam": sfx.play("bounce")
			"pip_break", "boss_exposed": sfx.play("boss_break")
	_sync_log()

func _sync_log() -> void:
	var log: Array = run.sim.combat_log
	if _log_seen > log.size():
		_log_seen = log.size()
	for i in range(_log_seen, log.size()):
		var ev: Dictionary = log[i]
		match str(ev.get("event_type", "")):
			"FATAL_HIT": sfx.play("shatter")
			"BOSS_BROKEN": sfx.play("boss_break")
	var grew: bool = log.size() > _log_seen
	_log_seen = log.size()
	if grew and str(run.phase) == "combat":
		_refresh_report()

func _finish_battle() -> void:
	_drain_fx()
	run.on_battle_finished()
	board.clear_fx()
	acc = 0.0
	paused = false
	_cancel_drag()
	board.swap_source_row = -1
	_sync_log()
	_refresh_all()

func _reset_battle_state() -> void:
	acc = 0.0
	paused = false
	_cancel_drag()
	board.swap_source_row = -1

func _update_hover() -> void:
	var mp: Vector2 = get_local_mouse_position()
	if str(run.phase) == "prep":
		board.hover_cell = board.hit_cell(mp)
		board.hover_item_uid = int(board.hit_item(mp).get("uid", -1))
	else:
		board.hover_cell = Vector2i(-1, -1)
		board.hover_item_uid = -1
	if board.drag_active:
		board.drag_pos = mp

# ── 整备期输入：换位 / 选英雄 / 拖拽 / 条件切换 ──────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if run == null or str(run.phase) != "prep":
		return
	if event is InputEventMouseMotion:
		_on_motion(event as InputEventMouseMotion)
	elif event is InputEventMouseButton:
		_on_mouse_button(event as InputEventMouseButton)

func _on_motion(e: InputEventMouseMotion) -> void:
	if board.drag_active:
		board.drag_pos = e.position
		return
	if _press_kind == "":
		return
	if (int(e.button_mask) & MOUSE_BUTTON_MASK_LEFT) == 0:
		_clear_press()
	elif e.position.distance_to(_press_pos) > DRAG_START:
		_begin_drag(e.position)

func _on_mouse_button(e: InputEventMouseButton) -> void:
	if e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press_left(e.position)
		else:
			_release_left(e.position)
	elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		var it: Dictionary = board.hit_item(e.position)
		if not it.is_empty():
			_open_conditions(it, e.position)
			return
		var si: int = _stash_at(e.position)
		if si >= 0 and not run.stash[si].is_empty():
			_sell_stash(si)

func _press_left(pos: Vector2) -> void:
	_cancel_drag()
	_press_pos = pos
	var r: int = board.hit_swap_row(pos)
	if r >= 0:
		if board.swap_source_row < 0:
			board.swap_source_row = r
			_set_status("%d号位已标记换位，点击另一行「换位」完成交换" % (r + 1), false)
		elif board.swap_source_row == r:
			board.swap_source_row = -1
			_set_status("", false)
		else:
			var src: int = board.swap_source_row
			board.swap_source_row = -1
			if run.swap_rows(src, r):
				_set_status("%d号位 ↔ %d号位 已换位" % [src + 1, r + 1], false)
			else:
				_set_status("当前状态无法换位", true)
			_refresh_prep()
		return
	var hr: int = board.hit_hero_row(pos)
	if hr >= 0:
		board.swap_source_row = -1
		if int(run.selected_row) != hr:
			run.selected_row = hr
			_set_status("", false)
		_refresh_prep()
		return
	if board.swap_source_row >= 0:
		board.swap_source_row = -1
		_set_status("", false)
	var it: Dictionary = board.hit_item(pos)
	if not it.is_empty():
		_press_kind = "board"
		_press_item = it
		return
	var si: int = _stash_at(pos)
	if si >= 0 and not run.stash[si].is_empty():
		_press_kind = "stash"
		_press_item = run.stash[si]
		_press_stash = si

func _release_left(pos: Vector2) -> void:
	if board.drag_active:
		_drop(pos)
		return
	var click_item: Dictionary = _press_item
	var was_board: bool = _press_kind == "board" and not click_item.is_empty()
	_clear_press()
	if was_board:
		_open_conditions(click_item, pos)

func _begin_drag(pos: Vector2) -> void:
	if _press_kind == "board":
		board.drag_item = {"uid": int(_press_item.get("uid", -1)), "item_id": str(_press_item.get("item_id", "")), "size": int(_press_item.get("size", 1)), "source": "board"}
	elif _press_kind == "stash":
		board.drag_item = {"uid": -1, "item_id": str(_press_item.get("item_id", "")), "size": int(_press_item.get("size", 1)), "source": "stash", "stash_idx": _press_stash}
	else:
		return
	board.drag_pos = pos
	board.drag_active = true
	board.hover_cell = board.hit_cell(pos)

func _drop(pos: Vector2) -> void:
	var kind: String = str(board.drag_item.get("source", ""))
	var uid: int = int(board.drag_item.get("uid", -1))
	var si: int = int(board.drag_item.get("stash_idx", -1))
	var item_id: String = str(board.drag_item.get("item_id", ""))
	var msg: String = "已取消拖拽"
	var err: bool = false
	var cell: Vector2i = board.hit_cell(pos)
	var slot: int = _stash_at(pos)
	if cell.x >= 0:
		if kind == "board":
			if run.move_board_item(uid, cell.y, cell.x):
				msg = "已放置到 %d号位 C%d" % [cell.y + 1, cell.x + 1]
			else:
				err = true
				msg = str(run.status_msg) if str(run.status_msg) != "" else "目标格不可放置（占用 / 越界 / 核心不可跨行）"
		elif run.place_from_stash(si, cell.y, cell.x):
			msg = "已把「%s」放到 %d号位 C%d" % [str(D.ITEMS[item_id].get("name", "")), cell.y + 1, cell.x + 1]
		else:
			err = true
			msg = str(run.status_msg) if str(run.status_msg) != "" else "该格不可放置（占用 / 越界 / 互赠次数已用）"
	elif slot >= 0:
		if kind == "board":
			if run.move_to_stash(uid, slot):
				msg = "已移入暂存格 %d" % (slot + 1)
			else:
				err = true
				msg = "无法移入暂存：核心不可暂存，或该格已占用"
		else:
			err = true
			msg = "暂存道具请拖到矩阵格或出售区"
	elif SELL_RECT.has_point(pos):
		var sold: bool = run.sell_board_item(uid) if kind == "board" else run.sell_stash_item(si)
		if sold:
			msg = "已出售「%s」" % str(D.ITEMS[item_id].get("name", ""))
		else:
			err = true
			msg = "核心道具不可出售"
	board.drag_active = false
	board.drag_item = {}
	_clear_press()
	_set_status(msg, err)
	_refresh_prep()

func _clear_press() -> void:
	_press_kind = ""
	_press_item = {}
	_press_stash = -1

func _cancel_drag() -> void:
	board.drag_active = false
	board.drag_item = {}
	_clear_press()

func _stash_at(pos: Vector2) -> int:
	for i in D.STASH_SIZE:
		if Rect2(STASH_X + float(i) * STASH_STEP, STASH_Y, STASH_W, STASH_H).has_point(pos):
			return i
	return -1

func _sell_stash(si: int) -> void:
	if si < 0 or si >= run.stash.size() or run.stash[si].is_empty():
		return
	var item_id: String = str(run.stash[si].get("item_id", ""))
	if run.sell_stash_item(si):
		_set_status("已出售「%s」" % str(D.ITEMS[item_id].get("name", "")), false)
	else:
		_set_status("核心道具不可出售", true)
	_refresh_prep()

func _cond_label(cond: String) -> String:
	return str(D.CONDITION_LABELS.get(cond, cond)).replace("%", "％")

func _open_conditions(it: Dictionary, pos: Vector2) -> void:
	var def: Dictionary = D.ITEMS.get(str(it.get("item_id", "")), {})
	var conds: Array = def.get("selectable_conditions", [])
	if str(def.get("category", "")) != "TACTIC" or conds.is_empty():
		return
	var uid: int = int(it.get("uid", -1))
	var cur: String = str(it.get("condition", ""))
	var pm := PopupMenu.new()
	pm.add_theme_font_override("font", D.ui_font(600))
	pm.add_theme_font_size_override("font_size", 16)
	pm.add_theme_stylebox_override("panel", _style(R.CARD, 12, Color(R.CYAN, 0.55), 1, 8, 8))
	for i in conds.size():
		pm.add_radio_check_item("条件：" + _cond_label(str(conds[i])), i)
		pm.set_item_checked(i, str(conds[i]) == cur)
	pm.id_pressed.connect(func(idx: int) -> void:
		if run.set_item_condition(uid, str(conds[idx])):
			_set_status("已切换触发条件：" + _cond_label(str(conds[idx])), false)
		_refresh_prep()
	)
	pm.popup_hide.connect(pm.queue_free)
	add_child(pm)
	pm.popup(Rect2i(Vector2i(pos), Vector2i.ZERO))

# ── UI 工厂（同心圆角：弹窗 20 → 行卡 12 → 按钮 12 → 胶囊；一屏一个高亮主 CTA）──
func _style(bg: Color, radius: int, border: Color = Color.TRANSPARENT, bw: int = 0, py: int = 0, px: int = -1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(bw)
	s.border_color = border
	var hx: int = px if px >= 0 else py
	s.content_margin_top = py
	s.content_margin_bottom = py
	s.content_margin_left = hx
	s.content_margin_right = hx
	return s

func _label(text: String, size: int, color: Color, weight: int = 500, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", D.ui_font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _chip(text: String, color: Color, fs: int = 16) -> Label:
	var l := _label(text, fs, color.lightened(0.25), 800, HORIZONTAL_ALIGNMENT_CENTER)
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.custom_minimum_size = Vector2(D.ui_font(800).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 36.0, 0.0)
	l.add_theme_stylebox_override("normal", _style(Color(color, 0.18), int(roundf((float(fs) + 18.0) * 0.5)), Color(color, 0.85), 2, 7, 12))
	return l

func _btn_style(b: Button, bg: Color, edge: Color, fg: Color, hover_bg: Color, down_bg: Color, hover_edge: Color, dis_bg: Color, dis_fg: Color, border: int = 1) -> void:
	var r: int = 12
	var py: int = 8
	var px: int = 18
	b.add_theme_stylebox_override("normal", _style(bg, r, edge, border, py, px))
	b.add_theme_stylebox_override("hover", _style(hover_bg, r, hover_edge, border, py, px))
	b.add_theme_stylebox_override("pressed", _style(down_bg, r, edge, border, py, px))
	b.add_theme_stylebox_override("disabled", _style(dis_bg, r, Color(R.EDGE, 0.7), 1, py, px))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("font_disabled_color", dis_fg)

func _skin(b: Button, kind: String) -> void:
	match kind:
		"primary":
			_btn_style(b, R.CYAN, R.CYAN.lightened(0.25), R.BG, R.CYAN.lightened(0.18), R.CYAN.darkened(0.16), R.CYAN.lightened(0.35), R.CARD, R.MUTED)
		"gold":
			_btn_style(b, Color(R.GOLD, 0.24), R.GOLD, R.GOLD.lightened(0.45), Color(R.GOLD, 0.34), Color(R.GOLD, 0.18), R.GOLD.lightened(0.3), R.CARD, R.MUTED)
		_:
			_btn_style(b, R.CARD.lightened(0.06), R.EDGE, R.TEXT, R.CARD.lightened(0.12), R.CARD.darkened(0.10), Color(R.CYAN, 0.8), R.CARD.darkened(0.15), R.MUTED)

func _button(text: String, kind: String = "ghost", fs: int = 18, min_h: float = 44.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0.0, min_h)
	b.add_theme_font_override("font", D.ui_font(800 if kind == "primary" else 700))
	b.add_theme_font_size_override("font_size", fs)
	_skin(b, kind)
	return b

func _place(c: Control, rect: Rect2) -> void:
	c.position = rect.position
	c.size = rect.size

func _layer() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

func _deco(parent: Control, rect: Rect2, style: StyleBoxFlat) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	_place(p, rect)
	return p

func _overlay() -> Panel:
	var ov := Panel.new()
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	ov.add_theme_stylebox_override("panel", _style(Color(0.02, 0.035, 0.07, 0.82), 0))
	ov.visible = false
	add_child(ov)
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return ov

func _modal_card(ov: Panel, width: float) -> VBoxContainer:
	for c in ov.get_children():
		ov.remove_child(c)
		c.queue_free()
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(width, 0.0)
	card.add_theme_stylebox_override("panel", _style(R.CARD, 20, Color(R.CYAN, 0.25), 1, 28, 32))
	cc.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	card.add_child(box)
	return box

# ── 界面构建 ──────────────────────────────────────────────────────────────────
func _build_ui() -> void:
	_build_prep_bar()
	_build_combat_bar()
	_build_speed()
	_modals["loot"] = _overlay()
	_modals["wipe"] = _overlay()
	_modals["victory"] = _overlay()

func _build_prep_bar() -> void:
	_prep_bar = _layer()
	_deco(_prep_bar, BOTTOM_INNER, _style(R.BG.lightened(0.05), 14, R.EDGE, 1))
	_shop_title = _label("", 16, R.TEXT, 800)
	_prep_bar.add_child(_shop_title)
	_place(_shop_title, Rect2(28, 956, 258, 28))
	_reroll_btn = _button("刷新 %d金" % D.REROLL_COST, "ghost", 14, 30.0)
	_reroll_btn.add_theme_stylebox_override("normal", _style(R.CARD.lightened(0.06), 10, R.EDGE, 1, 2, 10))
	_reroll_btn.add_theme_stylebox_override("hover", _style(R.CARD.lightened(0.12), 10, Color(R.CYAN, 0.8), 1, 2, 10))
	_reroll_btn.add_theme_stylebox_override("pressed", _style(R.CARD.darkened(0.10), 10, Color(R.CYAN, 0.8), 1, 2, 10))
	_reroll_btn.add_theme_stylebox_override("disabled", _style(R.CARD.darkened(0.15), 10, Color(R.EDGE, 0.65), 1, 2, 10))
	_reroll_btn.pressed.connect(_on_reroll)
	_prep_bar.add_child(_reroll_btn)
	_place(_reroll_btn, Rect2(288, 956, 112, 30))
	_status_lbl = _label("", 13, R.MUTED, 600)
	_prep_bar.add_child(_status_lbl)
	_place(_status_lbl, Rect2(408, 956, 400, 28))
	var stash_head := _label("共享暂存（%d 格 · 左键拖回矩阵，右键出售）" % D.STASH_SIZE, 13, R.MUTED, 600)
	_prep_bar.add_child(stash_head)
	_place(stash_head, Rect2(832, 956, 384, 28))
	for i in RMRun.SHOP_OFFERS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_on_buy.bind(i))
		_prep_bar.add_child(b)
		_place(b, Rect2(28.0 + float(i) * 197.0, 990.0, 190.0, 74.0))
		var mg := MarginContainer.new()
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mg.add_theme_constant_override("margin_left", 11)
		mg.add_theme_constant_override("margin_right", 11)
		mg.add_theme_constant_override("margin_top", 7)
		mg.add_theme_constant_override("margin_bottom", 7)
		b.add_child(mg)
		mg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 3)
		mg.add_child(v)
		var nm := _label("", 17, R.TEXT, 700)
		v.add_child(nm)
		var hb := HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 8)
		v.add_child(hb)
		var pr := _label("", 13, R.GOLD.lightened(0.2), 800, HORIZONTAL_ALIGNMENT_CENTER)
		pr.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pr.custom_minimum_size = Vector2(58, 22)
		pr.add_theme_stylebox_override("normal", _style(Color(R.GOLD, 0.16), 11, Color(R.GOLD, 0.7), 1, 1, 7))
		hb.add_child(pr)
		var inf := _label("", 12, R.MUTED, 600)
		hb.add_child(inf)
		_offer_btns.append(b)
		_offer_names.append(nm)
		_offer_prices.append(pr)
		_offer_infos.append(inf)
	for i in D.STASH_SIZE:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_prep_bar.add_child(p)
		_place(p, Rect2(STASH_X + float(i) * STASH_STEP, STASH_Y, STASH_W, STASH_H))
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		p.add_child(v)
		var n := _label("空", 15, R.MUTED, 700, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(n)
		var inf := _label("暂存格", 12, R.MUTED, 600, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(inf)
		_stash_nodes.append({"panel": p, "name": n, "info": inf})
	_deco(_prep_bar, SELL_RECT, _style(Color(R.RED, 0.12), 12, Color(R.RED, 0.65), 1))
	var sell_lbl := _label("拖此出售\n返还 50％", 15, R.RED.lightened(0.25), 800, HORIZONTAL_ALIGNMENT_CENTER)
	sell_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_prep_bar.add_child(sell_lbl)
	_place(sell_lbl, SELL_RECT)
	_gift_lbl = _label("互赠 1/1", 16, R.GOLD, 800, HORIZONTAL_ALIGNMENT_CENTER)
	_gift_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_prep_bar.add_child(_gift_lbl)
	_place(_gift_lbl, Rect2(1360, 990, 132, 74))
	var start := _button("开始团本战斗", "primary", 26, 100.0)
	start.pressed.connect(_on_start_battle)
	_prep_bar.add_child(start)
	_place(start, Rect2(1502, 964, 390, 100))

func _build_combat_bar() -> void:
	_combat_bar = _layer()
	_deco(_combat_bar, BOTTOM_INNER, _style(R.BG.lightened(0.05), 14, R.EDGE, 1))
	for i in REPORT_LINES:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := _label("", 15, R.TEXT, 600)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
		_combat_bar.add_child(p)
		_place(p, Rect2(28, 959.0 + float(i) * 28.0, 1864, 26))
		_report_rows.append({"panel": p, "lbl": l})

func _build_speed() -> void:
	var layer := _layer()
	var n: int = SPEED_TEXTS.size()
	var gap: float = 4.0
	var w: float = (SPEED_RECT.size.x - gap * float(n - 1)) / float(n)
	for i in n:
		var b := _button(str(SPEED_TEXTS[i]), "ghost", 18, 0.0)
		if str(SPEED_KEYS[i]) == "pause":
			b.pressed.connect(_on_pause)
		else:
			b.pressed.connect(_on_speed.bind(int(str(SPEED_KEYS[i]))))
		layer.add_child(b)
		_place(b, Rect2(SPEED_RECT.position.x + float(i) * (w + gap), SPEED_RECT.position.y + 4.0, w, SPEED_RECT.size.y - 8.0))
		_speed_btns[str(SPEED_KEYS[i])] = b

# ── 刷新 ──────────────────────────────────────────────────────────────────────
func _refresh_all() -> void:
	var phase: String = str(run.phase)
	if phase != _ui_phase:
		_ui_phase = phase
		_modal_msg = ""
		_modal_err = false
	_prep_bar.visible = phase == "prep"
	_combat_bar.visible = phase == "combat"
	_refresh_speed()
	if phase == "prep":
		_refresh_prep()
	elif phase == "combat":
		_refresh_report()
	_open_modal()

func _refresh_prep() -> void:
	var row: int = clampi(int(run.selected_row), 0, D.ROWS - 1)
	var info: Dictionary = run.roster[row]
	var hero: Dictionary = D.HEROES.get(str(info.get("hero_id", "")), {})
	_shop_title.text = "%d号位 · %s · %d 金" % [row + 1, str(hero.get("name", "英雄")), int(info.get("gold", 0))]
	_reroll_btn.disabled = int(info.get("gold", 0)) < D.REROLL_COST
	_refresh_offers(row)
	_refresh_stash()
	var left: int = 0 if bool(run.gift_used) else 1
	_gift_lbl.text = "互赠 %d/1" % left
	var gc: Color = R.GOLD if left > 0 else R.MUTED
	_gift_lbl.add_theme_color_override("font_color", gc)
	_gift_lbl.add_theme_stylebox_override("normal", _style(Color(gc, 0.14), 12, Color(gc, 0.65), 1, 4, 10))

func _refresh_offers(row: int) -> void:
	var offers: Array = run.shops[row]
	for i in _offer_btns.size():
		var b: Button = _offer_btns[i]
		var id: String = str(offers[i]) if i < offers.size() else ""
		var accent: Color = R.EDGE
		if id == "" or not D.ITEMS.has(id):
			_offer_names[i].text = "已售罄"
			_offer_names[i].add_theme_color_override("font_color", R.MUTED)
			_offer_prices[i].visible = false
			_offer_infos[i].text = "等待下关刷新"
			b.disabled = true
			b.tooltip_text = ""
		else:
			var def: Dictionary = D.ITEMS[id]
			accent = D.CATEGORY_COLORS.get(str(def.get("category", "")), R.CYAN)
			_offer_names[i].text = str(def.get("name", id))
			_offer_names[i].add_theme_color_override("font_color", accent.lightened(0.35))
			_offer_prices[i].visible = true
			_offer_prices[i].text = "%d 金" % int(def.get("cost", 0))
			_offer_infos[i].text = "%s · 占 %d 格" % [str(CAT_NAMES.get(str(def.get("category", "")), "道具")), int(def.get("size", 1))]
			b.disabled = false
			b.tooltip_text = str(def.get("desc", "")).replace("%", "％")
		var bg: Color = R.CARD.darkened(0.15) if b.disabled else R.CARD.lightened(0.02)
		b.add_theme_stylebox_override("normal", _style(bg, 12, Color(accent, 0.45), 1, 0, 0))
		b.add_theme_stylebox_override("hover", _style(R.CARD.lightened(0.08), 12, accent, 2, 0, 0))
		b.add_theme_stylebox_override("pressed", _style(R.CARD.darkened(0.08), 12, accent, 2, 0, 0))
		b.add_theme_stylebox_override("disabled", _style(bg, 12, Color(R.EDGE, 0.7), 1, 0, 0))

func _refresh_stash() -> void:
	for i in _stash_nodes.size():
		var node: Dictionary = _stash_nodes[i]
		var st: Dictionary = run.stash[i] if i < run.stash.size() else {}
		var p: PanelContainer = node["panel"]
		var name_l: Label = node["name"]
		var info_l: Label = node["info"]
		if st.is_empty():
			name_l.text = "空"
			name_l.add_theme_color_override("font_color", Color(R.MUTED, 0.75))
			info_l.text = "暂存格"
			p.add_theme_stylebox_override("panel", _style(R.CARD.darkened(0.2), 12, Color(R.EDGE, 0.7), 1, 8, 7))
		else:
			var def: Dictionary = D.ITEMS.get(str(st.get("item_id", "")), {})
			var cat: Color = D.CATEGORY_COLORS.get(str(def.get("category", "")), R.CYAN)
			name_l.text = str(def.get("name", "道具"))
			name_l.add_theme_color_override("font_color", cat.lightened(0.35))
			info_l.text = "占 %d 格" % int(def.get("size", 1))
			p.add_theme_stylebox_override("panel", _style(R.CARD.lightened(0.02), 12, Color(cat, 0.65), 1, 8, 7))

func _refresh_report() -> void:
	var log: Array = run.sim.combat_log
	var start: int = maxi(0, log.size() - _report_rows.size())
	for i in _report_rows.size():
		var row: Dictionary = _report_rows[i]
		var lbl: Label = row["lbl"]
		var idx: int = start + i
		if idx >= log.size():
			lbl.text = ("战斗开始：实时战报显示最近 %d 条关键事件。" % _report_rows.size()) if i == 0 and log.is_empty() else ""
			_style_report_row(row["panel"], lbl, "")
			continue
		var ev: Dictionary = log[idx]
		var typ: String = str(ev.get("event_type", ""))
		lbl.text = "%05.1fs  %s" % [float(ev.get("time", 0.0)), str(ev.get("summary", ""))]
		_style_report_row(row["panel"], lbl, typ)

func _style_report_row(p: PanelContainer, lbl: Label, typ: String) -> void:
	if typ == "FATAL_HIT":
		p.add_theme_stylebox_override("panel", _style(R.RED.darkened(0.42), 8, R.RED.lightened(0.1), 1, 1, 10))
		lbl.add_theme_color_override("font_color", Color(1, 1, 1))
	elif typ == "BOSS_BROKEN":
		p.add_theme_stylebox_override("panel", _style(Color(R.GOLD, 0.16), 8, Color(R.GOLD, 0.55), 1, 1, 10))
		lbl.add_theme_color_override("font_color", R.GOLD.lightened(0.35))
	else:
		p.add_theme_stylebox_override("panel", _style(Color.TRANSPARENT, 8, Color.TRANSPARENT, 0, 1, 10))
		lbl.add_theme_color_override("font_color", R.TEXT)

func _refresh_speed() -> void:
	var combat: bool = str(run.phase) == "combat"
	for key in _speed_btns:
		var b: Button = _speed_btns[key]
		b.disabled = not combat
		var k: String = str(key)
		var active: bool = combat and ((k == "pause" and paused) or (k == "1" and speed == 1) or (k == "2" and speed == 2))
		_skin_speed(b, active)

func _skin_speed(b: Button, active: bool) -> void:
	if active:
		_btn_style(b, Color(R.GOLD, 0.22), R.GOLD, R.GOLD.lightened(0.45), Color(R.GOLD, 0.32), Color(R.GOLD, 0.16), R.GOLD.lightened(0.25), R.CARD, R.MUTED, 2)
	else:
		_btn_style(b, R.CARD.lightened(0.06), R.EDGE, R.TEXT, R.CARD.lightened(0.12), R.CARD.darkened(0.10), Color(R.CYAN, 0.8), R.CARD.darkened(0.15), R.MUTED)

func _set_status(text: String, is_error: bool) -> void:
	if _status_lbl == null:
		return
	_status_lbl.text = text
	var col: Color = R.MUTED
	if is_error:
		col = R.RED
	elif text != "":
		col = R.TEXT
	_status_lbl.add_theme_color_override("font_color", col)

# ── 整备按钮回调 ──────────────────────────────────────────────────────────────
func _on_buy(i: int) -> void:
	if str(run.phase) != "prep":
		return
	var row: int = int(run.selected_row)
	var offers: Array = run.shops[row]
	var id: String = str(offers[i]) if i < offers.size() else ""
	if id != "" and run.buy_offer(row, i):
		_set_status("已购入「%s」" % str(D.ITEMS[id].get("name", "")), false)
	elif id != "":
		_set_status("金币不足，或矩阵与暂存均无空位", true)
	_refresh_prep()

func _on_reroll() -> void:
	if str(run.phase) != "prep":
		return
	var row: int = int(run.selected_row)
	if run.reroll_shop(row):
		_set_status("已刷新 %d号位商店" % (row + 1), false)
	else:
		_set_status("金币不足：刷新需 %d 金" % D.REROLL_COST, true)
	_refresh_prep()

func _on_start_battle() -> void:
	if str(run.phase) != "prep":
		return
	run.start_battle()
	board.clear_fx()
	_reset_battle_state()
	_log_seen = 0
	_set_status("", false)
	_refresh_all()

func _on_pause() -> void:
	if str(run.phase) != "combat":
		return
	paused = not paused
	_refresh_speed()

func _on_speed(n: int) -> void:
	if str(run.phase) != "combat":
		return
	speed = n
	paused = false
	_refresh_speed()

# ── 弹窗 ──────────────────────────────────────────────────────────────────────
func _modal_key() -> String:
	match str(run.phase):
		"loot": return "loot"
		"wipe", "gameover": return "wipe"
		"victory": return "victory"
	return ""

func _open_modal() -> void:
	var key: String = _modal_key()
	for k in _modals:
		(_modals[k] as Panel).visible = str(k) == key
	if key == "loot":
		_build_loot(_modals[key] as Panel)
	elif key == "wipe":
		_build_wipe(_modals[key] as Panel)
	elif key == "victory":
		_build_victory(_modals[key] as Panel)

func _build_loot(ov: Panel) -> void:
	var box: VBoxContainer = _modal_card(ov, 1180.0)
	box.add_child(_label("团本分赃箱", 28, R.TEXT, 800))
	box.add_child(_label("第 %d 关通关 · 全员获得 +%d 金" % [int(run.stage_idx) + 1, D.STAGE1_REWARD_GOLD], 18, R.GOLD, 700))
	box.add_child(_label("为下列 %d 件高价值战利品指定归属（点选号位可改选），全部指定后确认分赃进入下一关。" % run.loot_items.size(), 14, R.MUTED, 500))
	for i in run.loot_items.size():
		var lt: Dictionary = run.loot_items[i]
		var item_id: String = str(lt.get("item_id", ""))
		var def: Dictionary = D.ITEMS.get(item_id, {})
		var cat: Color = D.CATEGORY_COLORS.get(str(def.get("category", "")), R.CYAN)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(R.CARD.lightened(0.04), 12, Color(cat, 0.55), 1, 10, 14))
		box.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		h.add_child(info)
		info.add_child(_label("%s · %s · 占 %d 格" % [str(def.get("name", item_id)), str(CAT_NAMES.get(str(def.get("category", "")), "道具")), int(def.get("size", 1))], 19, cat.lightened(0.35), 800))
		info.add_child(_label(str(def.get("desc", "")).replace("%", "％"), 14, R.MUTED, 500))
		var picks := HBoxContainer.new()
		picks.alignment = BoxContainer.ALIGNMENT_END
		picks.add_theme_constant_override("separation", 7)
		h.add_child(picks)
		for r in D.ROWS:
			var b := _button("%d号位" % (r + 1), "gold" if int(lt.get("assigned_row", -1)) == r else "ghost", 15, 46.0)
			b.custom_minimum_size = Vector2(92, 46)
			b.pressed.connect(_on_assign_loot.bind(i, r))
			picks.add_child(b)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	box.add_child(foot)
	var hint: String = _modal_msg
	if hint == "":
		hint = "点「推荐一键分配」可按空位自动归属，再点确认。"
	foot.add_child(_label(hint, 14, R.RED if _modal_err else R.MUTED, 600))
	var rec := _button("推荐一键分配", "ghost", 18, 54.0)
	rec.custom_minimum_size = Vector2(190, 54)
	rec.pressed.connect(_on_recommend)
	foot.add_child(rec)
	var ok := _button("确认分赃 · 进入第 %d 关" % (int(run.stage_idx) + 2), "primary", 21, 54.0)
	ok.custom_minimum_size = Vector2(340, 54)
	ok.pressed.connect(_on_confirm_loot)
	foot.add_child(ok)

func _build_wipe(ov: Panel) -> void:
	var box: VBoxContainer = _modal_card(ov, 1120.0)
	var coins: int = int(run.revive_coins)
	box.add_child(_label("开荒复盘", 28, R.TEXT, 800))
	box.add_child(_label("复活币 " + ("♥".repeat(coins) if coins > 0 else "已耗尽"), 24, R.RED if coins > 0 else R.MUTED, 800))
	box.add_child(_label("死因时间轴 · 最近 %d 条关键事件（红底 = 阵亡，金标 = 破招）" % WIPE_LINES, 16, R.TEXT, 700))
	var log: Array = run.sim.combat_log
	var start: int = maxi(0, log.size() - WIPE_LINES)
	if log.is_empty():
		box.add_child(_label("本场没有记录到关键事件。", 15, R.MUTED, 500))
	else:
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 7)
		box.add_child(rows)
		for i in range(start, log.size()):
			var ev: Dictionary = log[i]
			var fatal: bool = str(ev.get("event_type", "")) == "FATAL_HIT"
			var rowp := PanelContainer.new()
			if fatal:
				rowp.add_theme_stylebox_override("panel", _style(R.RED.darkened(0.42), 10, R.RED.lightened(0.15), 1, 7, 12))
			else:
				rowp.add_theme_stylebox_override("panel", _style(Color(R.GOLD, 0.10), 10, Color(R.GOLD, 0.55), 1, 7, 12))
			rows.add_child(rowp)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			rowp.add_child(h)
			var fg: Color = Color(1, 1, 1) if fatal else R.TEXT
			var tag := _label("阵亡" if fatal else "破招", 14, fg if fatal else R.GOLD.lightened(0.25), 800)
			tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			tag.custom_minimum_size = Vector2(44, 0)
			h.add_child(tag)
			var tm := _label("%05.1fs" % float(ev.get("time", 0.0)), 14, fg if fatal else R.MUTED, 700)
			tm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			tm.custom_minimum_size = Vector2(64, 0)
			h.add_child(tm)
			h.add_child(_label(str(ev.get("summary", "")), 15, fg, 600))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	box.add_child(foot)
	var hint: String = _modal_msg
	if hint == "":
		if coins > 0:
			hint = "再战会重置本关战斗，保留当前整备与分赃成果。"
		else:
			hint = "复活币已耗尽，本局结束，可重新开局。"
	foot.add_child(_label(hint, 14, R.RED if _modal_err else R.MUTED, 600))
	var bt := _button("重新整备再战（消耗 1 复活币）" if coins > 0 else "重新开局", "primary", 20, 54.0)
	bt.custom_minimum_size = Vector2(380, 54)
	if coins > 0:
		bt.pressed.connect(_on_retry)
	else:
		bt.pressed.connect(_on_restart)
	foot.add_child(bt)

func _build_victory(ov: Panel) -> void:
	var box: VBoxContainer = _modal_card(ov, 1220.0)
	var t: float = float(run.sim.time)
	var coins: int = int(run.revive_coins)
	box.add_child(_label("团本通关结算", 28, R.TEXT, 800))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	box.add_child(top)
	var tl := _label("通关用时 %.2fs" % t, 26, R.TEXT, 800)
	tl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tl.custom_minimum_size = Vector2(D.ui_font(800).get_string_size("通关用时 000.00s", HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 10.0, 0.0)
	top.add_child(tl)
	if t < D.ENRAGE_TIME:
		top.add_child(_chip("狂暴前速杀!", R.GOLD, 20))
	top.add_child(_label("剩余复活币 " + ("♥".repeat(coins) if coins > 0 else "已耗尽"), 20, R.RED if coins > 0 else R.MUTED, 700))
	var table := PanelContainer.new()
	table.add_theme_stylebox_override("panel", _style(R.CARD.lightened(0.03), 12, R.EDGE, 1, 14, 18))
	box.add_child(table)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	table.add_child(tv)
	tv.add_child(_label("%d 英雄数据汇总" % D.ROWS, 16, R.TEXT, 700))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 8)
	tv.add_child(grid)
	var heads: Array[String] = ["英雄", "DPS", "治疗量", "承伤量", "联动次数"]
	for i in heads.size():
		grid.add_child(_label(heads[i], 14, R.MUTED, 700, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT))
	var sec: float = maxf(t, 0.01)
	for h in run.sim.heroes:
		var hero: Dictionary = h
		var hc: Color = hero.get("theme_color", R.CYAN)
		grid.add_child(_label("%d号位 · %s" % [int(hero.get("row", 0)) + 1, str(hero.get("name", ""))], 17, hc.lightened(0.25), 700))
		grid.add_child(_label("%.1f" % (float(hero.get("dmg_done", 0)) / sec), 17, R.TEXT, 600, HORIZONTAL_ALIGNMENT_RIGHT))
		for key in ["heal_done", "tank_absorbed", "link_triggers"]:
			grid.add_child(_label(str(int(hero.get(key, 0))), 17, R.TEXT, 600, HORIZONTAL_ALIGNMENT_RIGHT))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	box.add_child(foot)
	var hint: String = _modal_msg
	if hint == "":
		hint = "已通关全部团本关卡，可再开一局继续优化矩阵构筑。"
	foot.add_child(_label(hint, 14, R.RED if _modal_err else R.MUTED, 600))
	var again := _button("再开一局", "primary", 21, 54.0)
	again.custom_minimum_size = Vector2(220, 54)
	again.pressed.connect(_on_restart)
	foot.add_child(again)

# ── 弹窗回调 ──────────────────────────────────────────────────────────────────
func _on_assign_loot(i: int, r: int) -> void:
	if str(run.phase) != "loot":
		return
	if run.assign_loot(i, r):
		_modal_msg = ""
		_modal_err = false
		_open_modal()

func _mask_col(mask: int, size: int) -> int:
	for c in D.MAX_SLOTS - size + 1:
		if (mask & (((1 << size) - 1) << c)) == 0:
			return c
	return -1

func _on_recommend() -> void:
	if str(run.phase) != "loot":
		return
	var masks: Array[int] = []
	var used: Array[int] = []
	for r in D.ROWS:
		var m: int = 0
		var u: int = 0
		for it in run.loadout:
			if int(it.row) != r:
				continue
			u += int(it.size)
			for c in range(int(it.col), int(it.col) + int(it.size)):
				m |= 1 << c
		masks.append(m)
		used.append(u)
	for i in run.loot_items.size():
		var lt: Dictionary = run.loot_items[i]
		var sz: int = int(D.ITEMS[str(lt.get("item_id", ""))].get("size", 1))
		var best: int = 0
		var best_key: int = 9999
		for r in D.ROWS:
			var key: int = used[r] + (0 if _mask_col(masks[r], sz) >= 0 else D.MAX_SLOTS)
			if key < best_key:
				best_key = key
				best = r
		var col: int = _mask_col(masks[best], sz)
		if col >= 0:
			masks[best] |= ((1 << sz) - 1) << col
			used[best] += sz
		run.assign_loot(i, best)
	_modal_msg = "已按各号位空格自动重新推荐归属，可继续点选微调。"
	_modal_err = false
	_open_modal()

func _on_confirm_loot() -> void:
	if str(run.phase) != "loot":
		return
	if run.confirm_loot_and_next_stage():
		_reset_battle_state()
		_log_seen = 0
		_set_status("已进入第 %d 关：重新整备后开始战斗" % (int(run.stage_idx) + 1), false)
		_refresh_all()
	else:
		_modal_err = true
		_modal_msg = "每件战利品都需指定归属；若矩阵与暂存已满，请调整分配后再确认。"
		_open_modal()

func _on_retry() -> void:
	if not run.retry_after_wipe():
		_modal_err = true
		_modal_msg = "复活币不足，请重新开局。"
		_open_modal()
		return
	_reset_battle_state()
	_log_seen = 0
	_set_status("消耗 1 复活币，重新整备再战（剩余 %d 枚）" % int(run.revive_coins), false)
	_refresh_all()

func _on_restart() -> void:
	speed = 1
	run.new_run(2026)
	_reset_battle_state()
	_log_seen = 0
	_set_status("新的一局：第 1 关整备开始", false)
	_refresh_all()
