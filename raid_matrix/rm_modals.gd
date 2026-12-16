extends ColorRect
## Raid Matrix v0.3 全屏居中交互弹窗：明亮星塔风。事件 / 铁匠 / 圣坛 / 营地 / 分赃箱 / 复盘 / 通关结算 / 1–4 人联机大厅。
const D := preload("res://raid_matrix/rm_data.gd")
signal action_done
signal restart_requested
signal solo_chosen(full_control: bool, picked_row: int)
signal lan_host_requested(port: int, player_name: String, picked_row: int)
signal lan_join_requested(ip: String, port: int, player_name: String)
signal lan_start_requested
signal lan_seat_claimed(row: int)
signal lan_disconnect_requested
signal gift_confirmed(uid: int, to_row: int, to_col: int)
signal gift_cancelled

# ── 明亮星塔风色板（对齐 D.THEME_LIGHT）────────────────────────────────────────
const SHADE := Color(0.09, 0.18, 0.34, 0.48)
const CARD := Color("#FFFFFF"); const EDGE := Color("#C5D7EC")
const BG := Color("#F6FAFF"); const TEXT := Color("#16243B"); const MUTED := Color("#526885")
const CYAN := Color("#0EA5E9"); const GOLD := Color("#F59E0B"); const GOLD_HOVER := Color("#FBBF24"); const GOLD_PRESS := Color("#D97706")
const RED := Color("#E11D48"); const RED_SOFT := Color("#FEF2F2"); const RED_EDGE := Color("#FCA5A5")
const VIOLET := Color("#7C5CE6"); const VIOLET_SOFT := Color("#F3EFFE")
const BADGE_HUMAN := Color("#E0F2FE"); const BADGE_AI := Color("#F3EFFE")
const BADGE_GOLD := Color("#FFF8E6"); const BADGE_GOLD_EDGE := Color("#E5B857")
const EVENTS := {
	"blacksmith": ["铁匠锻炉", "任选全队 2 件装备（含核心）各升 1 阶。"],
	"altar": ["秘宝圣坛", "3 选 1 永久团本圣物，整局生效。"],
	"market": ["战利品黑市", "全员立刻获得 +6 金 + 本轮全店 7 折 + 全员 1 次免费刷新。"],
	"camp": ["冒险营地", "在休整与贪婪之间二选一。"],
}
const ACT3 := [
	["休整备战", "回复 1 复活币，并任选 2 件装备各升 1 阶。"],
	["至宝馈赠", "直接获得 1 件金阶 3 格神器 + 1 件随机圣物。"],
	["敲响挑战钟", "终局首领生命 +25％，换取 24 金 + 4 件装备直升钻石。"],
]
var run: RefCounted = null
var _shown_phase: String = ""
var _net: Node = null
var _picked_row: int = 0
var _name_edit: LineEdit = null
var _ip_edit: LineEdit = null
var _port_edit: LineEdit = null
var _gift_dialog: Dictionary = {}

func _ready() -> void:
	color = SHADE
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_as_relative = false
	z_index = 20
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## 兼容旧单参调用：sync_modal(run)。
func sync_modal(r: RefCounted, net: Node = null) -> void:
	run = r
	if net != null:
		_net = net
	z_as_relative = false
	z_index = 20
	var lobby_like: bool = _net != null and bool(_net.in_lobby) and (run == null or str(run.phase) in ["prep", "combat"])
	_clear_children()
	_edit_refs_clear()
	var visible_now: bool = lobby_like or (run != null and not str(run.phase) in ["prep", "combat"])
	if not visible_now:
		if not _gift_dialog.is_empty():
			return
		visible = false
		_shown_phase = ""
		return
	var phase: String = "lobby" if lobby_like else str(run.phase)
	visible = true
	color = SHADE
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := _vbox(center, CARD, EDGE, 1, 22, 28, 14, 12)
	box.custom_minimum_size = Vector2(1080.0, 0.0)
	var card: PanelContainer = box.get_parent()
	if phase != _shown_phase:
		# 仅跨阶段首次显示时播放入场淡入；同阶段内点选刷新不重播，避免闪屏。
		_shown_phase = phase
		card.modulate.a = 0.0
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT) \
			.tween_property(card, "modulate:a", 1.0, 0.26)
	if lobby_like:
		_build_lobby(box)
		return
	match phase:
		"event": _build_event(box)
		"blacksmith": _build_blacksmith(box)
		"altar": _build_altar(box)
		"act3_camp": _build_camp(box)
		"loot": _build_loot(box)
		"wipe", "gameover": _build_wipe(box)
		"victory": _build_victory(box)

# ── 工厂：同心圆角 外卡 14 / 内卡 10 / 按钮与胶囊 8 ──────────────────────────
func _style(bg: Color, radius: int, border: Color = Color.TRANSPARENT, bw: int = 0, py: int = 0, px: int = -1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(bw)
	s.border_color = border
	var hx: int = px if px >= 0 else py
	s.content_margin_top = py; s.content_margin_bottom = py; s.content_margin_left = hx; s.content_margin_right = hx
	return s

func _label(text: String, size: int, col: Color = TEXT, weight: int = 500, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = _fullwidth(text)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", D.ui_font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

## 圆角面板（默认内卡 10），返回内部垂直容器。
func _vbox(parent: Node, bg: Color = BG, border: Color = EDGE, bw: int = 1, py: int = 12, px: int = 14, radius: int = 10, gap: int = 8) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(bg, radius, border, bw, py, px))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(v)
	return v

func _hbox(parent: Node, gap: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(h)
	return h

func _button(parent: Node, text: String, kind: String = "ghost", fs: int = 18, min_h: float = 48.0, on_press: Callable = Callable()) -> Button:
	var bg: Color = BG; var fg: Color = TEXT; var edge: Color = EDGE
	var hover: Color = Color("#FFFFFF"); var press: Color = Color("#E8F1FB")
	var strong: bool = kind == "primary" or kind == "gold"
	match kind:
		"primary":
			bg = CYAN; fg = Color("#FFFFFF"); edge = CYAN.darkened(0.12)
			hover = CYAN.lightened(0.12); press = CYAN.darkened(0.1)
		"gold":
			bg = GOLD; fg = TEXT; edge = GOLD_PRESS
			hover = GOLD_HOVER; press = GOLD_PRESS
		"danger":
			bg = RED_SOFT; fg = RED; edge = RED_EDGE
			hover = Color("#FEE2E2"); press = Color("#FECACA")
		_:
			bg = BG; fg = TEXT; edge = EDGE
			hover = Color("#EAF3FE"); press = Color("#DCEAF8")
	var b := Button.new()
	b.text = _fullwidth(text)
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.custom_minimum_size = Vector2(0.0, min_h)
	b.add_theme_font_override("font", D.ui_font(700 if strong else 600))
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_stylebox_override("normal", _style(bg, 8, edge, 1, 9, 16))
	b.add_theme_stylebox_override("hover", _style(hover, 8, edge, 1, 9, 16))
	b.add_theme_stylebox_override("pressed", _style(press, 8, edge, 1, 9, 16))
	b.add_theme_stylebox_override("disabled", _style(Color("#EEF3F9"), 8, Color("#D5E2F1"), 1, 9, 16))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_disabled_color", Color("#8FA3BC"))
	if on_press.is_valid():
		b.pressed.connect(on_press)
	parent.add_child(b)
	return b

func _chip(parent: Node, text: String, col: Color, fs: int = 15, begin: bool = false) -> Label:
	var l := _label(text, fs, col, 700, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if begin else Control.SIZE_SHRINK_CENTER
	l.custom_minimum_size = Vector2(D.ui_font(700).get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22.0, 0.0)
	l.add_theme_stylebox_override("normal", _style(Color(col, 0.14), 8, Color(col, 0.45), 1, 4, 10))
	parent.add_child(l)
	return l

func _title(box: Node, text: String, sub: String = "") -> void:
	var head := _hbox(box, 12)
	head.add_child(_label(text, 28, TEXT, 700))
	if sub != "":
		box.add_child(_label(sub, 17, MUTED, 500))

func _fullwidth(text: String) -> String:
	var re := RegEx.new()
	re.compile("(\\d+(?:\\.\\d+)?)%")
	return re.sub(text, "$1％", true)

func _item_name(id: String) -> String:
	return str(D.ITEMS.get(id, {}).get("name", id))

func _act(ok: bool) -> void:
	if ok:
		action_done.emit()
		sync_modal(run, _net)

## 三选一卡片行：cards = [标题, 描述, Callable 执行]。
func _choice_row(parent: Node, cards: Array, hl: Color = EDGE, btn_kind: String = "ghost") -> void:
	var row := _hbox(parent, 14)
	for card: Array in cards:
		var v := _vbox(row, BG, hl, 1, 12, 14, 10, 10)
		v.add_child(_label(str(card[0]), 20, TEXT, 700))
		v.add_child(_label(str(card[1]), 16, MUTED, 500))
		_button(v, "选择", btn_kind, 18, 48.0, card[2] as Callable)

# ── 1. 肉鸽三选一事件 ───────────────────────────────────────────────────────
func _build_event(box: Node) -> void:
	_title(box, "岔路抉择", "选择一条继续前行的路线。")
	var row := _hbox(box, 14)
	for kind_v: Variant in run.event_choices:
		var kind: String = str(kind_v)
		var info: Array = EVENTS.get(kind, [kind, ""])
		var v := _vbox(row, BG, EDGE, 1, 12, 14, 10, 10)
		v.add_child(_label(str(info[0]), 20, CYAN.darkened(0.15), 700))
		v.add_child(_label(str(info[1]), 16, TEXT, 500))
		var opts: Array = [["休整：最大生命 +15％ & 回复 1 复活币", 0], ["贪婪：全队每人 +10 金 & 随机升阶 1 件", 1]] if kind == "camp" else [["前往此处", 0]]
		for opt: Array in opts:
			var sub: int = int(opt[1])
			_button(v, str(opt[0]), "ghost", 17, 48.0, func() -> void: _act(run.choose_event(kind, sub)))

# ── 2. 铁匠定向升阶 ─────────────────────────────────────────────────────────
func _build_blacksmith(box: Node) -> void:
	var left: int = int(run.blacksmith_picks_left)
	var full: bool = bool(run.blacksmith_to_diamond)
	_title(box, "铁匠锻炉 · 剩余 %d 次" % left, "本次升阶：" + ("直接直升钻石" if full else "品阶 +1（铜→银→金→钻）"))
	var cols := _hbox(box, 10)
	for r: int in D.ROWS:
		var v := _vbox(cols, BG, EDGE, 1, 10, 10, 10, 6)
		v.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(_label("%d号位 · %s" % [r + 1, str(D.CORES.get(str(run.roster[r].core_id), {}).get("name", ""))], 20, TEXT, 700))
		var list: Array = Array(run.loadout).filter(func(it: Dictionary) -> bool: return int(it.get("row", -1)) == r)
		list.append_array(Array(run.stash_items).filter(func(it: Dictionary) -> bool: return int(it.get("owner_row", -1)) == r))
		for it_v: Variant in list:
			var it: Dictionary = it_v
			var tier: int = int(it.get("tier", 0))
			var next_t: int = D.Tier.DIAMOND if full else mini(tier + 1, D.Tier.DIAMOND)
			var uid: int = int(it.get("uid", -1))
			var b := _button(v, "%s · %s→%s" % [_item_name(str(it.get("item_id", ""))), D.TIER_NAMES[tier], D.TIER_NAMES[next_t]], "ghost", 15, 44.0, func() -> void: _act(run.blacksmith_upgrade(uid)))
			var tc: Color = D.TIER_COLORS[tier]
			for key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(key, tc)
			b.disabled = tier >= D.Tier.DIAMOND or left <= 0
	var foot := _hbox(box)
	foot.add_child(_label("点击装备即可升阶；次数用尽后自动进入下一节点。", 16, MUTED, 500))
	_button(foot, "跳过剩余次数", "ghost", 18, 48.0, func() -> void:
		run.finish_blacksmith()
		_act(true)).size_flags_horizontal = Control.SIZE_SHRINK_END

# ── 3. 秘宝圣坛 ─────────────────────────────────────────────────────────────
func _build_altar(box: Node) -> void:
	_title(box, "秘宝圣坛", "3 选 1：获得 1 件永久团本圣物。")
	var cards: Array = []
	for id_v: Variant in run.altar_choices:
		var id: String = str(id_v)
		var def: Dictionary = D.RELICS.get(id, {})
		cards.append([str(def.get("name", id)), str(def.get("desc", "")), func() -> void: _act(run.choose_relic(id))])
	_choice_row(box, cards, Color(GOLD_PRESS, 0.7), "gold")

# ── 4. 第 3 幕营地大抉择 ────────────────────────────────────────────────────
func _build_camp(box: Node) -> void:
	_title(box, "第 3 幕 · 终局营地", "终局首领前最后一次大抉择，三选一。")
	var cards: Array = []
	for i: int in ACT3.size():
		var c: Array = ACT3[i]
		cards.append([str(c[0]), str(c[1]), func() -> void: _act(run.choose_act3_camp(i))])
	_choice_row(box, cards, Color(GOLD_PRESS, 0.7), "gold")

# ── 5. 幕底分赃箱 ───────────────────────────────────────────────────────────
func _build_loot(box: Node) -> void:
	_title(box, "团本分赃箱", "为每件战利品指定归属号位（1号~4号），全部指定后确认进入下一幕；背包满时可「卖金」折价换金。")
	var empty: bool = run.loot_items.is_empty()
	if empty:
		box.add_child(_label("战利品已全部处理，点击进入下一幕", 16, MUTED, 500))
	for i: int in run.loot_items.size():
		var idx: int = i
		var lt: Dictionary = run.loot_items[i]
		var def: Dictionary = D.ITEMS.get(str(lt.get("item_id", "")), {})
		var tier: int = int(lt.get("tier", 0))
		var is_art: bool = bool(def.get("is_artifact", false)) or int(def.get("size", 1)) >= 3
		var panel := _vbox(box, BADGE_GOLD if is_art else BG, BADGE_GOLD_EDGE if is_art else EDGE, 1, 10, 14, 10)
		var h := _hbox(panel, 12)
		var info := _hbox(h, 8)
		info.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var nm := _label(_item_name(str(lt.get("item_id", ""))), 20, TEXT, 700)
		nm.autowrap_mode = TextServer.AUTOWRAP_OFF
		nm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		nm.custom_minimum_size = Vector2(140.0, 0.0)
		info.add_child(nm)
		_chip(info, D.TIER_NAMES[tier] + "阶", D.TIER_COLORS[tier], 15, true)
		if is_art:
			_chip(info, "3格神器", GOLD_PRESS, 15, true)
		h.add_child(_label(str(def.get("desc", "")), 16, MUTED, 500))
		var picks := _hbox(h, 7)
		picks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picks.alignment = BoxContainer.ALIGNMENT_END
		var row_sel: int = int(lt.get("assigned_row", -1))
		for r: int in D.ROWS:
			var b := _button(picks, "%d号" % (r + 1), "gold" if row_sel == r else "ghost", 16, 46.0, func() -> void: _act(run.assign_loot(idx, r)))
			b.custom_minimum_size = Vector2(72, 46)
		var sell := _button(picks, "卖金", "danger", 16, 46.0, func() -> void: _act(run.sell_loot(idx)))
		sell.custom_minimum_size = Vector2(72, 46)
		sell.tooltip_text = "折价换金：按阶折价卖出，为当前选中号位加金，腾出归属空间"
	var msg: String = str(run.status_msg)
	if msg != "":
		var bar := _vbox(box, RED_SOFT, RED_EDGE, 1, 8, 12, 8, 0)
		bar.add_child(_label(msg, 16, RED, 700))
	var foot := _hbox(box)
	foot.add_child(_label("背包满时可点「卖金」折价换金；也可点「一键智能分配」。" if not empty else "战利品已全部处理。", 16, MUTED, 500))
	var all_done: bool = empty or Array(run.loot_items).all(func(lt: Dictionary) -> bool: return int(lt.get("assigned_row", -1)) >= 0 and int(lt.get("assigned_row", -1)) < D.ROWS)
	var smart := _button(foot, "一键智能分配", "ghost", 18, 48.0, func() -> void: _act(_smart_assign()))
	smart.size_flags_horizontal = Control.SIZE_SHRINK_END
	smart.disabled = empty
	var ok := _button(foot, "确认分配并进入下一幕", "primary", 19, 48.0, func() -> void: _act(run.confirm_loot()))
	ok.disabled = not all_done
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END

func _smart_assign() -> bool:
	var roles: Array = Array(run.roster).map(func(h: Dictionary) -> String: return str(D.CORES[str(h.core_id)].role))
	for i: int in run.loot_items.size():
		var role: String = str(D.ITEMS.get(str(run.loot_items[i].get("item_id", "")), {}).get("pool_role", ""))
		run.assign_loot(i, maxi(0, roles.find(role)))
	return true

# ── 6. 团灭复盘 / 游戏结束 ──────────────────────────────────────────────────
func _build_wipe(box: Node) -> void:
	var coins: int = int(run.revive_coins)
	_title(box, "开荒复盘" if coins > 0 else "团灭 · 复活币耗尽", "剩余复活币：" + ("♥".repeat(coins) if coins > 0 else "已耗尽"))
	var log: Array = run.sim.combat_log if run.sim != null else []
	if log.is_empty():
		box.add_child(_label("本场没有记录到关键事件。", 15, MUTED, 500))
	for i: int in range(maxi(0, log.size() - 8), log.size()):
		var ev: Dictionary = log[i]
		var et: String = str(ev.get("event_type", ""))
		var fatal: bool = et == "FATAL_HIT"
		var gold: bool = et in ["BOSS_ULT", "ENRAGE"]
		var row := _vbox(box, RED_SOFT if fatal else BG, RED_EDGE if fatal else (GOLD_PRESS if gold else EDGE), 1, 8, 12)
		var h := _hbox(row, 10)
		_chip(h, "致命" if fatal else ("首领大招" if gold else "事件"), RED if fatal else (GOLD_PRESS if gold else CYAN), 15, true)
		var tm := _label("%05.1fs" % float(ev.get("time", 0.0)), 16, RED if fatal else MUTED, 700)
		tm.autowrap_mode = TextServer.AUTOWRAP_OFF
		tm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tm.custom_minimum_size = Vector2(72, 0)
		h.add_child(tm)
		h.add_child(_label(str(ev.get("summary", "")), 16, RED if fatal else TEXT, 500))
	var foot := _hbox(box)
	foot.add_child(_label("再战将重置本关战斗，保留当前构筑。" if coins > 0 else "复活币已耗尽，本局结束。", 16, MUTED, 500))
	_button(foot, "消耗 1 复活币 · 原地重整再战" if coins > 0 else "复活币耗尽 · 重新开局", "primary", 19, 48.0,
		func() -> void: _act(run.retry_after_wipe()) if coins > 0 else restart_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_END

# ── 7. 通关结算（表头 + 4 条独立横向卡片行）──────────────────────────────────
const VIC_COLS: Array = [["英雄名", 200.0], ["秒伤", 140.0], ["总伤害", 140.0], ["治疗量", 140.0], ["承伤护盾", 150.0]]

func _cell(parent: Node, text: String, w: float, col: Color = TEXT, weight: int = 500, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := _label(text, 16, col, weight, align)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = false
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = w / 140.0
	l.custom_minimum_size = Vector2(w, 0.0)
	parent.add_child(l)
	return l

func _build_victory(box: Node) -> void:
	var combat_t: float = float(run.sim.time) if run.sim != null else 0.0
	var coins: int = int(run.revive_coins)
	_title(box, "团本通关结算", "通关用时 %.2fs · 剩余复活币 " % maxf(combat_t, 0.01) + ("♥".repeat(coins) if coins > 0 else "已耗尽"))
	var names: Array = Array(run.relics).map(func(id: String) -> String: return str(D.RELICS.get(id, {}).get("name", id)))
	box.add_child(_label("已获圣物：" + (" · ".join(names) if not names.is_empty() else "未获得圣物"), 16, Color("#9A5800"), 700))
	var table := _vbox(box, BG, EDGE, 1, 12, 16, 10, 8)
	var head := _hbox(table, 12)
	for ci: int in VIC_COLS.size():
		var col_def: Array = VIC_COLS[ci]
		_cell(head, str(col_def[0]), float(col_def[1]), MUTED, 700, HORIZONTAL_ALIGNMENT_LEFT if ci == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	var sec: float = maxf(combat_t, 0.01)
	for h_v: Variant in (run.sim.heroes if run.sim != null else []):
		var hero: Dictionary = h_v
		var hc: Color = hero.get("theme_color", CYAN)
		if hc.get_luminance() > 0.45:
			hc = hc.darkened(0.22)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(CARD, 8, EDGE, 1, 10, 14))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		table.add_child(card)
		var rh := _hbox(card, 12)
		rh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vals: Array = [
			"%d号位 · %s" % [int(hero.get("row", 0)) + 1, str(hero.get("name", ""))],
			"%.1f" % (float(hero.get("dmg_done", 0.0)) / sec),
			str(int(hero.get("dmg_done", 0))),
			str(int(hero.get("heal_done", 0))),
			str(int(hero.get("tank_absorbed", 0))),
		]
		for ci: int in VIC_COLS.size():
			var col_def: Array = VIC_COLS[ci]
			var col_or_text: Color = hc if ci == 0 else (TEXT if ci == 1 else MUTED)
			_cell(rh, str(vals[ci]), float(col_def[1]), col_or_text, 700 if ci == 0 else 600,
				HORIZONTAL_ALIGNMENT_LEFT if ci == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	var foot := _hbox(box)
	foot.add_child(_label("恭喜通关！", 16, MUTED, 500))
	_button(foot, "再开一局", "primary", 19, 48.0, func() -> void: restart_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_END

# ── 8. 1–4 人 UU 局域网联机大厅 ───────────────────────────────────────────────
func _tag(parent: Node, text: String) -> void:
	var l := _label(text, 16, MUTED, 600)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(l)

func _edit_refs_clear() -> void:
	_name_edit = null; _ip_edit = null; _port_edit = null

func _line_edit(parent: Node, text: String, placeholder: String, w: float = 0.0) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = placeholder
	e.focus_mode = Control.FOCUS_ALL
	e.custom_minimum_size = Vector2(w, 40.0)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL if w <= 0.0 else Control.SIZE_SHRINK_BEGIN
	e.add_theme_font_override("font", D.ui_font(500))
	e.add_theme_font_size_override("font_size", 16)
	for key: String in ["font_color", "font_placeholder_color", "caret_color", "font_selected_color"]:
		e.add_theme_color_override(key, MUTED if key == "font_placeholder_color" else TEXT)
	e.add_theme_stylebox_override("normal", _style(CARD, 8, EDGE, 1, 8, 12))
	e.add_theme_stylebox_override("focus", _style(CARD, 8, CYAN, 2, 8, 12))
	e.add_theme_stylebox_override("read_only", _style(BG, 8, EDGE, 1, 8, 12))
	parent.add_child(e)
	return e

func _lobby_seats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seats: Array = Array(_net.seats) if _net != null else []
	for r: int in D.ROWS:
		var s: Dictionary = seats[r] if r < seats.size() else {"is_ai": true, "name": "", "peer_id": 0}
		out.append(s)
	return out

func _lobby_field_name() -> String:
	if _name_edit != null:
		return _name_edit.text.strip_edges()
	return str(_net.local_name) if _net != null else "玩家"

func _lobby_field_ip() -> String:
	if _ip_edit != null and not _ip_edit.text.strip_edges().is_empty():
		return _ip_edit.text.strip_edges()
	return "127.0.0.1"

func _lobby_field_port() -> int:
	var raw: String = _port_edit.text.strip_edges() if _port_edit != null else ""
	var p: int = int(raw) if raw.is_valid_int() else 7777
	return clampi(p, 1024, 65535)

func _build_lobby(box: Node) -> void:
	var net: Node = _net
	var is_host: bool = int(net.mode) == 2
	var is_client: bool = int(net.mode) == 3
	var in_room: bool = is_host or is_client
	_title(box, "纵横团本 · 1–4 人联机大厅")
	# 局域网 / UU 虚拟 IP 提示条
	var ips: Array = []
	var sc: Variant = net.get_script()
	if sc != null and sc.has_method("get_lan_ips"):
		ips = sc.get_lan_ips()
	var ip_info := _vbox(box, BADGE_HUMAN, Color(CYAN, 0.45), 1, 8, 14, 10, 4)
	ip_info.add_child(_label("本机局域网 / UU 虚拟 IP：" + ("  ·  ".join(ips) if not ips.is_empty() else "暂未检测到局域网网卡（本机可用 127.0.0.1）"), 16, Color("#0369A1"), 700))
	ip_info.add_child(_label("UU 远程局域网 / 同局域网好友直接输入上方 IP 与端口即可加入；未满 4 人空位自动由 AI 接管成长。", 16, MUTED, 500))
	# 快捷单人区
	var solo_row := _hbox(box, 12)
	var solo_box := _vbox(solo_row, BG, EDGE, 1, 12, 14, 10, 8)
	solo_box.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	solo_box.add_child(_label("单人快速开局", 20, TEXT, 700))
	var s_btns := _hbox(solo_box, 10)
	_button(s_btns, "单人全控 4 角色", "primary", 18, 48.0, func() -> void:
		solo_chosen.emit(true, _picked_row)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(s_btns, "单人 1 角色 + 3 AI 队友", "ghost", 18, 48.0, func() -> void:
		solo_chosen.emit(false, _picked_row)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 联机房间区
	var room := _vbox(box, BG, EDGE, 1, 12, 14, 10, 8)
	room.add_child(_label("局域网联机 · 房主 / 加入", 20, TEXT, 700))
	var fields := _hbox(room, 10)
	_tag(fields, "昵称")
	_name_edit = _line_edit(fields, str(net.local_name) if str(net.local_name) != "" else "玩家", "玩家", 150.0)
	_tag(fields, "房主 IP")
	_ip_edit = _line_edit(fields, "127.0.0.1", "127.0.0.1", 190.0)
	_tag(fields, "端口")
	_port_edit = _line_edit(fields, "7777", "7777", 110.0)
	var action_row := _hbox(room, 10)
	if in_room:
		_button(action_row, "断开房间", "danger", 16, 48.0, func() -> void: lan_disconnect_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var st: String = str(net.status_text)
		action_row.add_child(_label(st if st != "" else ("房间已创建" if is_host else "已连接房主"), 16, CYAN.darkened(0.2), 700))
	else:
		_button(action_row, "创建局域网房间", "gold", 18, 48.0, func() -> void:
			lan_host_requested.emit(_lobby_field_port(), _lobby_field_name(), _picked_row)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(action_row, "加入局域网房间", "ghost", 18, 48.0, func() -> void:
			lan_join_requested.emit(_lobby_field_ip(), _lobby_field_port(), _lobby_field_name())).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 4 座位展示区
	var seats: Array[Dictionary] = _lobby_seats()
	var seat_row := _hbox(box, 10)
	var local_peer: int = int(net.local_peer_id)
	for r: int in D.ROWS:
		var seat: Dictionary = seats[r]
		var hid: String = str(D.HERO_ORDER[r])
		var hero_def: Dictionary = D.HEROES.get(hid, {})
		var hc: Color = Color(hero_def.get("theme_color", CYAN))
		var is_ai: bool = bool(seat.get("is_ai", true))
		var mine: bool = not is_ai and int(seat.get("peer_id", 0)) == local_peer and int(net.mode) != 0
		var picked_mark: bool = (not in_room) and r == _picked_row
		var border: Color = GOLD if picked_mark else (Color(CYAN, 0.55) if not is_ai else EDGE)
		var sv := _vbox(seat_row, CARD if picked_mark else BG, border, 2 if (picked_mark or not is_ai) else 1, 10, 10, 10, 6)
		sv.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_child(_label("%d号位 · %s" % [r + 1, str(hero_def.get("name", ""))], 17, hc.darkened(0.15), 700))
		if not is_ai:
			var who: String = str(seat.get("name", "玩家"))
			_chip(sv, "真人：" + who + ("（我）" if mine else ""), CYAN, 14, true)
		else:
			_chip(sv, "AI 托管", VIOLET, 14, true)
		var btn_txt: String = "已选（点击切换为当前）" if picked_mark and not in_room else ("点击认领此角色" if is_ai else "已占用")
		var claim := _button(sv, btn_txt, "gold" if picked_mark else "ghost", 16, 46.0, func() -> void: _claim_row(r))
		claim.disabled = not is_ai
	# 底部主 CTA
	var foot := _hbox(box)
	if is_host:
		foot.add_child(_label("房主 · 成员就绪后即可开战", 16, MUTED, 500))
		_button(foot, "开始团本冒险（空位由 AI 自动接管）", "primary", 19, 48.0, func() -> void: lan_start_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_END
	elif is_client:
		foot.add_child(_label("等待房主开始冒险…", 16, Color("#0369A1"), 700))
	else:
		foot.add_child(_label("可直接单人开局，或将上方 IP 与端口发给好友组建 1–4 人小队。", 16, MUTED, 500))

func _claim_row(row: int) -> void:
	if _net != null and int(_net.mode) != 0:
		lan_seat_claimed.emit(row)
		return
	_picked_row = clampi(row, 0, D.ROWS - 1)
	sync_modal(run, _net)

# ── 9. 跨行互赠二次确认 ─────────────────────────────────────────────────────
func _clear_children() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()

func show_gift_confirm(uid: int, item_name: String, from_row: int, to_row: int, to_col: int, to_hero_name: String, gifts_left: int, max_gifts: int) -> void:
	_clear_children()
	_gift_dialog = {"uid": uid, "to_row": to_row, "to_col": to_col}
	visible = true
	color = SHADE
	z_as_relative = false
	z_index = 20
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.z_as_relative = false
	center.z_index = 25
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(CARD, 14, EDGE, 1, 26, 30))
	p.custom_minimum_size = Vector2(560.0, 0.0)
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	p.add_child(v)
	v.add_child(_label("确认跨行互赠", 26, TEXT, 700))
	v.add_child(_label("确定将 %d号位 的「%s」赠送给 %d号位 · %s 吗？" % [from_row + 1, item_name, to_row + 1, to_hero_name], 16, TEXT, 500))
	_chip(v, "本幕剩余互赠次数：%d / %d" % [gifts_left, max_gifts], GOLD_PRESS, 15)
	var foot := _hbox(v, 12)
	var cancel := _button(foot, "取消", "ghost", 18, 48.0, func() -> void:
		_clear_children()
		_gift_dialog = {}
		gift_cancelled.emit())
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ok := _button(foot, "确认赠送", "primary", 19, 48.0, func() -> void:
		var d: Dictionary = _gift_dialog
		_clear_children()
		_gift_dialog = {}
		gift_confirmed.emit(int(d.get("uid", uid)), int(d.get("to_row", to_row)), int(d.get("to_col", to_col))))
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
