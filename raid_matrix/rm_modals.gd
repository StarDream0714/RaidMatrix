extends ColorRect
## Raid Matrix 全屏居中交互弹窗：设置 / 复盘 / 通关结算 / 1–4 人联机大厅 / 跨行互赠确认（奇遇与首领掉落已内嵌主画面）。
const D := preload("res://raid_matrix/rm_data.gd")
const E := preload("res://raid_matrix/rm_effects.gd")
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
signal settings_changed(cfg: Dictionary)
signal settings_closed

# ── 明亮星塔风色板（对齐 D.THEME_LIGHT）────────────────────────────────────────
const SHADE := Color(0.09, 0.18, 0.34, 0.48)
const CARD := Color("#FFFFFF"); const EDGE := Color("#C5D7EC")
const BG := Color("#F6FAFF"); const TEXT := Color("#16243B"); const MUTED := Color("#526885")
const CYAN := Color("#0EA5E9"); const GOLD := Color("#F59E0B"); const GOLD_HOVER := Color("#FBBF24"); const GOLD_PRESS := Color("#D97706")
const RED := Color("#E11D48"); const RED_SOFT := Color("#FEF2F2"); const RED_EDGE := Color("#FCA5A5")
const VIOLET := Color("#7C5CE6"); const VIOLET_SOFT := Color("#F3EFFE")
const BADGE_HUMAN := Color("#E0F2FE"); const BADGE_AI := Color("#F3EFFE")
const BADGE_GOLD := Color("#FFF8E6"); const BADGE_GOLD_EDGE := Color("#E5B857")
const SIZES: Dictionary = {1: "1格", 2: "2格", 3: "3格"}
const ROLE_NAMES: Dictionary = {"TANK": "坦克", "MELEE": "近战", "CASTER": "法系", "HEALER": "治疗"}
const RES_LIST: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720)]
var run: RefCounted = null
var _shown_phase: String = ""
var _net: Node = null
var _picked_row: int = 0
var _name_edit: LineEdit = null
var _ip_edit: LineEdit = null
var _port_edit: LineEdit = null
var _gift_dialog: Dictionary = {}
var _settings: Dictionary = {}
var _settings_modal: bool = false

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
	if _settings_modal:
		return
	z_as_relative = false
	z_index = 20
	var lobby_like: bool = _net != null and bool(_net.in_lobby) and (run == null or str(run.phase) in ["prep", "combat", "personal_event"])
	_clear_children()
	_edit_refs_clear()
	var visible_now: bool = lobby_like or (run != null and str(run.phase) in ["wipe", "gameover", "victory"])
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
	box.get_parent().custom_minimum_size = Vector2(1080.0, 0.0)
	if phase != _shown_phase:
		_shown_phase = phase
		var card: Control = box.get_parent()
		card.modulate.a = 0.0
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(card, "modulate:a", 1.0, 0.26)
	if lobby_like:
		_build_lobby(box)
		return
	match phase:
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
	var strong: bool = kind in ["primary", "gold"]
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
	b.add_theme_color_override("font_disabled_color", Color("#8FA3BC"))
	if on_press.is_valid():
		b.pressed.connect(on_press)
	parent.add_child(b)
	return b

func _chip(parent: Node, text: String, col: Color, fs: int = 15, begin: bool = false) -> Label:
	var l := _label(text, fs, col, 700, HORIZONTAL_ALIGNMENT_CENTER)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if begin else Control.SIZE_SHRINK_CENTER
	l.add_theme_stylebox_override("normal", _style(Color(col, 0.14), 8, Color(col, 0.45), 1, 4, 10))
	parent.add_child(l)
	return l

func _title(box: Node, text: String, sub: String = "") -> void:
	var head := _hbox(box, 12)
	head.add_child(_label(text, 28, TEXT, 700))
	if sub != "":
		box.add_child(_label(sub, 17, MUTED, 500))

func _fullwidth(text: String) -> String:
	return text.replace("%", "％")

func _act(ok: bool) -> void:
	if ok:
		action_done.emit()
		sync_modal(run, _net)

# ── 设置弹窗 ────────────────────────────────────────────────────────────────
func show_settings(cfg: Dictionary) -> void:
	_settings = cfg.duplicate(true)
	_settings_modal = true
	_clear_children()
	visible = true
	color = SHADE
	z_as_relative = false
	z_index = 20
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(CARD, 14, EDGE, 1, 24, 28))
	p.custom_minimum_size = Vector2(620.0, 0.0)
	p.z_as_relative = false
	p.z_index = 25
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(_label("设置", 26, TEXT, 700))
	v.add_child(_label("分辨率", 17, MUTED, 700))
	_setting_group(v, RES_LIST.map(func(r: Vector2i) -> Array: return ["%d×%d" % [r.x, r.y], r.x == int(_settings.get("width", 1920)) and r.y == int(_settings.get("height", 1080))]), _on_res)
	v.add_child(_label("显示模式", 17, MUTED, 700))
	_setting_group(v, [["窗口化", not bool(_settings.get("fullscreen", false))], ["全屏", bool(_settings.get("fullscreen", false))]], _on_mode)
	v.add_child(_label("主音量", 17, MUTED, 700))
	var vol_row := _hbox(v, 12)
	var slider := HSlider.new()
	slider.min_value = 0.0; slider.max_value = 100.0; slider.step = 5.0
	slider.value = roundf(float(_settings.get("volume", 0.8)) * 100.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(0.0, 28.0)
	vol_row.add_child(slider)
	var vol_lbl := _label("%d％" % int(slider.value), 18, CYAN.darkened(0.25), 700, HORIZONTAL_ALIGNMENT_RIGHT)
	vol_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	vol_lbl.custom_minimum_size = Vector2(64.0, 0.0)
	vol_row.add_child(vol_lbl)
	slider.value_changed.connect(func(val: float) -> void:
		vol_lbl.text = "%d％" % int(val)
		_settings["volume"] = val / 100.0
		settings_changed.emit(_settings.duplicate()))
	var mute_btn := _button(v, "音效：已静音" if bool(_settings.get("muted", false)) else "音效：开启", "ghost", 17, 46.0, Callable())
	mute_btn.pressed.connect(func() -> void:
		_settings["muted"] = not bool(_settings.get("muted", false))
		_skin_toggle(mute_btn, not bool(_settings["muted"]))
		mute_btn.text = "音效：已静音" if bool(_settings["muted"]) else "音效：开启"
		settings_changed.emit(_settings.duplicate()))
	_skin_toggle(mute_btn, not bool(_settings.get("muted", false)))
	_button(v, "保存并关闭", "primary", 19, 50.0, _on_settings_close)

func _skin_toggle(b: Button, on: bool) -> void:
	b.add_theme_stylebox_override("normal", _style(Color(CYAN, 0.14) if on else BG, 8, CYAN if on else EDGE, 2 if on else 1, 9, 16))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, CYAN.darkened(0.3) if on else TEXT)

func _setting_group(parent: Node, opts: Array, cb: Callable) -> void:
	var row := _hbox(parent, 10)
	for i: int in opts.size():
		var o: Array = opts[i]
		var idx: int = i
		_button(row, str(o[0]), "primary" if bool(o[1]) else "ghost", 17, 46.0, func() -> void: cb.call(idx)).size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _on_res(i: int) -> void:
	var r: Vector2i = RES_LIST[clampi(i, 0, RES_LIST.size() - 1)]
	_settings["width"] = r.x; _settings["height"] = r.y
	show_settings(_settings)
	settings_changed.emit(_settings.duplicate())

func _on_mode(i: int) -> void:
	_settings["fullscreen"] = i == 1
	show_settings(_settings)
	settings_changed.emit(_settings.duplicate())

func _on_settings_close() -> void:
	_settings_modal = false
	_clear_children()
	visible = false
	_shown_phase = ""
	settings_closed.emit()
	sync_modal(run, _net)

# ── 团灭复盘 / 游戏结束 ─────────────────────────────────────────────────────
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

# ── 通关结算（表头 + 4 条独立横向卡片行）────────────────────────────────────
const VIC_COLS: Array = [["英雄 · 等级", 260.0], ["秒伤", 140.0], ["总伤害", 140.0], ["治疗量", 140.0], ["承伤护盾", 150.0]]

func _cell(parent: Node, text: String, w: float, col: Color = TEXT, weight: int = 500, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := _label(text, 16, col, weight, align)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = w / 140.0
	l.custom_minimum_size = Vector2(w, 0.0)
	parent.add_child(l)
	return l

func _build_victory(box: Node) -> void:
	var combat_t: float = float(run.sim.time) if run.sim != null else 0.0
	var coins: int = int(run.revive_coins)
	_title(box, "团本通关结算", "通关用时 %.2fs · 剩余复活币 " % maxf(combat_t, 0.01) + ("♥".repeat(coins) if coins > 0 else "已耗尽"))
	var table := _vbox(box, BG, EDGE, 1, 12, 16, 10, 8)
	var head_wrap := MarginContainer.new()
	head_wrap.add_theme_constant_override("margin_left", 14)
	head_wrap.add_theme_constant_override("margin_right", 14)
	table.add_child(head_wrap)
	var head := _hbox(head_wrap, 12)
	for ci: int in VIC_COLS.size():
		var col_def: Array = VIC_COLS[ci]
		_cell(head, str(col_def[0]), float(col_def[1]), MUTED, 700, HORIZONTAL_ALIGNMENT_LEFT if ci == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	var sec: float = maxf(combat_t, 0.01)
	for h_v: Variant in (run.sim.heroes if run.sim != null else []):
		var hero: Dictionary = h_v
		var r: int = int(hero.get("row", 0))
		var info: Dictionary = run.roster[r] if r < run.roster.size() else {}
		var hc: Color = hero.get("theme_color", CYAN)
		if hc.get_luminance() > 0.45:
			hc = hc.darkened(0.22)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(CARD, 8, EDGE, 1, 10, 14))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		table.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)
		var rh := _hbox(cv, 12)
		var vals: Array = [
			"%d号位 · %s  Lv.%d" % [r + 1, str(hero.get("name", "")), int(info.get("level", 1))],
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
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 4)
		cv.add_child(flow)
		var sk_ids: Array = info.get("skills", [])
		if sk_ids.is_empty():
			_chip(flow, "无天赋", Color(MUTED, 0.45), 13, true)
		else:
			for sid_v: Variant in sk_ids:
				_chip(flow, str(D.SKILLS.get(str(sid_v), {}).get("name", str(sid_v))), VIOLET, 13, true)
	var foot := _hbox(box)
	foot.add_child(_label("恭喜通关！", 16, MUTED, 500))
	_button(foot, "再开一局", "primary", 19, 48.0, func() -> void: restart_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_END

# ── 1–4 人局域网联机大厅 ────────────────────────────────────────────────────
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
	var ips: Array = []
	var sc: Variant = net.get_script()
	if sc != null and sc.has_method("get_lan_ips"):
		ips = sc.get_lan_ips()
	var ip_info := _vbox(box, BADGE_HUMAN, Color(CYAN, 0.45), 1, 8, 14, 10, 4)
	ip_info.add_child(_label("本机局域网 / UU 虚拟 IP：" + ("  ·  ".join(ips) if not ips.is_empty() else "暂未检测到局域网网卡（本机可用 127.0.0.1）"), 16, Color("#0369A1"), 700))
	ip_info.add_child(_label("UU 远程局域网 / 同局域网好友直接输入上方 IP 与端口即可加入；未满 4 人空位自动由 AI 接管成长。", 16, MUTED, 500))
	var solo_row := _hbox(box, 12)
	var solo_box := _vbox(solo_row, BG, EDGE, 1, 12, 14, 10, 8)
	solo_box.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	solo_box.add_child(_label("单人快速开局", 20, TEXT, 700))
	var s_btns := _hbox(solo_box, 10)
	_button(s_btns, "单人全控 4 角色", "primary", 18, 48.0, func() -> void: solo_chosen.emit(true, _picked_row)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(s_btns, "单人 1 角色 + 3 AI 队友", "ghost", 18, 48.0, func() -> void: solo_chosen.emit(false, _picked_row)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
	var seats: Array[Dictionary] = _lobby_seats()
	var seat_row := _hbox(box, 10)
	var local_peer: int = int(net.local_peer_id)
	for r: int in D.ROWS:
		var seat: Dictionary = seats[r]
		var hero_def: Dictionary = D.HEROES.get(D.HERO_ORDER[r], {})
		var hc: Color = Color(hero_def.get("theme_color", CYAN))
		var is_ai: bool = bool(seat.get("is_ai", true))
		var mine: bool = not is_ai and int(seat.get("peer_id", 0)) == local_peer and int(net.mode) != 0
		var picked_mark: bool = (not in_room) and r == _picked_row
		var border: Color = GOLD if picked_mark else (Color(CYAN, 0.55) if not is_ai else EDGE)
		var sv := _vbox(seat_row, CARD if picked_mark else BG, border, 2 if (picked_mark or not is_ai) else 1, 10, 10, 10, 6)
		sv.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_child(_label("%d号位 · %s" % [r + 1, str(hero_def.get("name", ""))], 17, hc.darkened(0.15), 700))
		if not is_ai:
			_chip(sv, "真人：" + str(seat.get("name", "玩家")) + ("（我）" if mine else ""), CYAN, 14, true)
		else:
			_chip(sv, "AI 托管", VIOLET, 14, true)
		var btn_txt: String = "已选（点击切换为当前）" if picked_mark and not in_room else ("点击认领此角色" if is_ai else "已占用")
		var claim := _button(sv, btn_txt, "gold" if picked_mark else "ghost", 16, 46.0, func() -> void: _claim_row(r))
		claim.disabled = not is_ai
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

# ── 跨行互赠二次确认 ────────────────────────────────────────────────────────
func _clear_children() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()

func show_gift_confirm(uid: int, item_name: String, from_row: int, to_row: int, to_col: int, to_hero_name: String, gifts_left: int, max_gifts: int) -> void:
	if _settings_modal:
		return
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
	v.add_child(_label("确认战术传授", 26, TEXT, 700))
	v.add_child(_label("确定将 %d号位 的「%s」传授给 %d号位 · %s 吗？" % [from_row + 1, item_name, to_row + 1, to_hero_name], 16, TEXT, 500))
	_chip(v, "本幕剩余战术传授次数：%d / %d" % [gifts_left, max_gifts], GOLD_PRESS, 15)
	var foot := _hbox(v, 12)
	_button(foot, "取消", "ghost", 18, 48.0, func() -> void:
		_clear_children()
		_gift_dialog = {}
		sync_modal(run, _net)
		gift_cancelled.emit()).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(foot, "确认传授", "primary", 19, 48.0, func() -> void:
		var d: Dictionary = _gift_dialog
		_clear_children()
		_gift_dialog = {}
		gift_confirmed.emit(int(d.get("uid", uid)), int(d.get("to_row", to_row)), int(d.get("to_col", to_col)))).size_flags_horizontal = Control.SIZE_EXPAND_FILL
