extends ColorRect
## Raid Matrix 全屏界面：全屏主界面（标题屏 + 内嵌局域网房间）/ 设置 / 复盘 / 通关结算 / 跨行互赠确认。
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
signal settings_open_requested
signal return_to_title_requested

# ── 明亮星塔风色板（对齐 D.THEME_LIGHT，用于结算 / 设置弹窗）─────────────────────
const SHADE := Color(0.09, 0.18, 0.34, 0.48)
const CARD := Color("#FFFFFF"); const EDGE := Color("#C5D7EC")
const BG := Color("#F6FAFF"); const TEXT := Color("#16243B"); const MUTED := Color("#526885")
const CYAN := Color("#0EA5E9"); const GOLD := Color("#F59E0B"); const GOLD_HOVER := Color("#FBBF24"); const GOLD_PRESS := Color("#D97706")
const RED := Color("#E11D48"); const RED_SOFT := Color("#FEF2F2"); const RED_EDGE := Color("#FCA5A5")
const VIOLET := Color("#7C5CE6"); const VIOLET_SOFT := Color("#F3EFFE")
const SIZES: Dictionary = {1: "1格", 2: "2格", 3: "3格"}
const ROLE_NAMES: Dictionary = {"TANK": "坦克", "MELEE": "近战", "CASTER": "法系", "HEALER": "治疗"}
const RES_LIST: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1280, 720)]

# ── 主界面暗色战术色板 ────────────────────────────────────────────────────────
const T_BG := Color("#0B1324"); const T_CARD := Color("#111C31"); const T_PANEL := Color("#132038"); const T_EDGE := Color("#293F61"); const T_EDGE_HI := Color("#334E73")
const T_TEXT := Color("#F8FAFC"); const T_BODY := Color("#F1F5F9"); const T_SUB := Color("#CBD5E1"); const T_MUTED := Color("#94A3B8"); const T_FAINT := Color("#64748B")
const T_SKY := Color("#38BDF8"); const T_SKY_HI := Color("#7DD3FC"); const T_SKY_LO := Color("#0284C7"); const T_INK := Color("#081120")

## 主界面右侧氛围舞台：纯 _draw() 绘制 4×8 矩阵网格 + 星轨 + 团本首领剪影 + 4 职业充能光束，零外部素材。
class _TitleBackdrop extends Control:
	var hero_colors: Array[Color] = []

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var w: float = size.x
		var h: float = size.y
		var s: float = minf(w, h)
		# 4×8 矩阵网格（8 列 × 4 行）
		var gw: float = w * 0.80
		var gh: float = h * 0.72
		for i: int in 9:
			var x: float = c.x - gw * 0.5 + gw * float(i) / 8.0
			draw_line(Vector2(x, c.y - gh * 0.5), Vector2(x, c.y + gh * 0.5), Color(0.22, 0.74, 0.97, 0.07), 1.0)
		for j: int in 5:
			var y: float = c.y - gh * 0.5 + gh * float(j) / 4.0
			draw_line(Vector2(c.x - gw * 0.5, y), Vector2(c.x + gw * 0.5, y), Color(0.22, 0.74, 0.97, 0.07), 1.0)
		# 同心星轨
		for k: int in 3:
			draw_arc(c, s * (0.20 + 0.075 * k), 0.0, TAU, 96, Color(0.22, 0.74, 0.97, 0.26 - 0.07 * k), 2.0, true)
		draw_arc(c, s * 0.36, -2.75, -1.35, 36, Color(0.49, 0.36, 0.90, 0.70), 3.0, true)
		draw_arc(c, s * 0.36, 0.35, 1.75, 36, Color(0.49, 0.36, 0.90, 0.55), 3.0, true)
		# 4 职业充能光束（轨道徽章 → 首领核心）
		var core: Vector2 = c + Vector2(0.0, 0.22 * s)
		var angles: Array[float] = [-2.36, -0.78, 0.78, 2.36]
		var pts: Array[Vector2] = []
		var cols: Array[Color] = [Color("#38BDF8"), Color("#38BDF8"), Color("#38BDF8"), Color("#38BDF8")]
		for i: int in mini(hero_colors.size(), 4):
			cols[i] = hero_colors[i]
		for i: int in 4:
			var p: Vector2 = c + Vector2(cos(angles[i]) * w * 0.32, sin(angles[i]) * h * 0.39)
			pts.append(p)
			draw_line(p, core, Color(cols[i], 0.20), 9.0, true)
			draw_line(p, core, Color(cols[i], 0.85), 2.5, true)
		# 星轨连线
		var ring := PackedVector2Array()
		for i: int in 72:
			ring.append(c + Vector2(cos(TAU * i / 72.0) * w * 0.32, sin(TAU * i / 72.0) * h * 0.39))
		draw_polyline(ring, Color(0.22, 0.74, 0.97, 0.22), 1.5, true)
		# 首领剪影：躯干 + 胸核 + 头 + 王冠 + 发光双眼
		var torso := PackedVector2Array([c + Vector2(-0.34, 0.40) * s, c + Vector2(-0.23, 0.10) * s, c + Vector2(0.23, 0.10) * s, c + Vector2(0.34, 0.40) * s])
		draw_colored_polygon(torso, Color("#16263F"))
		draw_polyline(PackedVector2Array([torso[0], torso[1], torso[2], torso[3], torso[0]]), Color(0.49, 0.36, 0.90, 0.80), 2.5, true)
		var chest := PackedVector2Array([c + Vector2(0.0, 0.13) * s, c + Vector2(0.07, 0.22) * s, c + Vector2(0.0, 0.31) * s, c + Vector2(-0.07, 0.22) * s])
		draw_colored_polygon(chest, Color(0.22, 0.74, 0.97, 0.90))
		var hc: Vector2 = c + Vector2(0.0, -0.05 * s)
		var hr: float = s * 0.10
		draw_circle(hc, hr, Color("#1E3354"))
		draw_arc(hc, hr, 0.0, TAU, 48, Color("#38BDF8"), 2.5, true)
		for sx: float in [-1.0, 1.0]:
			var eye: Vector2 = hc + Vector2(sx * hr * 0.42, hr * 0.06)
			draw_circle(eye, hr * 0.36, Color(0.98, 0.44, 0.52, 0.22))
			draw_circle(eye, hr * 0.16, Color("#FB7185"))
		var cb: float = hc.y - hr * 0.82
		var cw: float = hr * 1.30
		var crown := PackedVector2Array([
			Vector2(hc.x - cw, cb), Vector2(hc.x - cw, cb - hr * 0.80), Vector2(hc.x - cw * 0.42, cb - hr * 0.32),
			Vector2(hc.x, cb - hr * 1.0), Vector2(hc.x + cw * 0.42, cb - hr * 0.32), Vector2(hc.x + cw, cb - hr * 0.80), Vector2(hc.x + cw, cb)])
		draw_colored_polygon(crown, Color("#F59E0B"))
		# 4 职业徽章：盾 / 剑 / 法杖 / 十字
		var br: float = s * 0.072
		var k: float = br * 0.62
		for i: int in 4:
			var p: Vector2 = pts[i]
			var col: Color = cols[i]
			draw_circle(p, br * 1.35, Color(col, 0.16))
			draw_circle(p, br, Color("#111C31"))
			draw_arc(p, br, 0.0, TAU, 40, col.lightened(0.12), 2.5, true)
			var ink: Color = col.lightened(0.35)
			match i:
				0:
					draw_colored_polygon(PackedVector2Array([p + Vector2(-0.9, -0.9) * k, p + Vector2(0.9, -0.9) * k, p + Vector2(0.9, 0.15) * k, p + Vector2(0.0, 1.1) * k, p + Vector2(-0.9, 0.15) * k]), ink)
				1:
					draw_line(p + Vector2(0.0, 1.05) * k, p + Vector2(0.0, -1.15) * k, ink, 2.8, true)
					draw_line(p + Vector2(-0.75, 0.25) * k, p + Vector2(0.75, 0.25) * k, ink, 2.4, true)
				2:
					draw_line(p + Vector2(0.0, 1.15) * k, p + Vector2(0.0, -0.35) * k, ink, 2.6, true)
					draw_circle(p + Vector2(0.0, -0.72) * k, 0.42 * k, ink)
				_:
					draw_line(p + Vector2(0.0, -1.1) * k, p + Vector2(0.0, 1.1) * k, ink, 3.2, true)
					draw_line(p + Vector2(-0.8, -0.25) * k, p + Vector2(0.8, -0.25) * k, ink, 3.2, true)

var run: RefCounted = null
var _shown_phase: String = ""
var _net: Node = null
var _picked_row: int = 0
var _title_lan_open: bool = false
var _saved_name: String = ""
var _saved_ip: String = "127.0.0.1"
var _saved_port: String = "7777"
var _name_edit: LineEdit = null
var _ip_edit: LineEdit = null
var _port_edit: LineEdit = null
var _gift_dialog: Dictionary = {}
var _settings: Dictionary = {}
var _settings_modal: bool = false
var _settings_in_run: bool = false
var _return_armed: bool = false

func _ready() -> void:
	color = SHADE
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_as_relative = false
	z_index = 20
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## 兼容旧调用：sync_modal(run) 或 sync_modal(run, net, 任意第三参)；当 net.in_lobby 时显示全屏主界面。
func sync_modal(r: RefCounted, net: Node = null, _unused_compat: bool = false) -> void:
	run = r
	if net != null:
		_net = net
	if _settings_modal:
		return
	z_as_relative = false
	z_index = 20
	if _net != null and (int(_net.mode) == 2 or int(_net.mode) == 3):
		_title_lan_open = true
	var show_title: bool = _net != null and bool(_net.in_lobby)
	var show_over: bool = not show_title and run != null and str(run.phase) in ["wipe", "gameover", "victory"]
	_clear_children()
	_edit_refs_clear()
	if not show_title and not show_over:
		if not _gift_dialog.is_empty():
			return
		visible = false
		_shown_phase = ""
		return
	visible = true
	if show_title:
		color = T_BG
		_shown_phase = "title"
		_build_title_screen()
		return
	var phase: String = str(run.phase)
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

# ── 设置弹窗（in_run=true 时提供二次确认的「返回主界面」）────────────────────────
func show_settings(cfg: Dictionary, in_run: bool = false) -> void:
	_settings = cfg.duplicate(true)
	_settings_in_run = in_run
	# 主音量兼容旧字段 volume；三通道默认值写回配置，保证 settings_changed 携带完整字段。
	var master: float = clampf(float(_settings.get("master_vol", _settings.get("volume", 0.85))), 0.0, 1.0)
	_settings["master_vol"] = master
	_settings["volume"] = master
	_settings["bgm_vol"] = clampf(float(_settings.get("bgm_vol", 0.65)), 0.0, 1.0)
	_settings["sfx_vol"] = clampf(float(_settings.get("sfx_vol", 0.85)), 0.0, 1.0)
	_settings_modal = true
	_clear_children()
	visible = true
	color = SHADE if in_run else T_BG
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
	v.add_child(_label("音量", 17, MUTED, 700))
	_vol_row(v, "主音量", "master_vol", master, true)
	_vol_row(v, "背景音乐", "bgm_vol", float(_settings["bgm_vol"]))
	_vol_row(v, "游戏音效", "sfx_vol", float(_settings["sfx_vol"]))
	_button(v, "保存并关闭", "primary", 19, 50.0, _on_settings_close)
	if _settings_in_run:
		var ret := _button(v, "确认返回主界面？（当前局内进度不保留）" if _return_armed else "返回主界面", "danger", 17, 46.0, _on_return_title_clicked)
		if _return_armed:
			ret.add_theme_stylebox_override("normal", _style(RED, 8, RED_EDGE, 1, 9, 16))
			ret.add_theme_stylebox_override("hover", _style(RED.lightened(0.12), 8, RED_EDGE, 1, 9, 16))
			ret.add_theme_stylebox_override("pressed", _style(RED.darkened(0.1), 8, RED_EDGE, 1, 9, 16))
			for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
				ret.add_theme_color_override(k, Color.WHITE)

## 0..100 百分比滑条：实时刷新百分比标签并立刻发出 settings_changed。
func _vol_row(parent: Node, title: String, key: String, value_01: float, sync_legacy: bool = false) -> void:
	parent.add_child(_label(title, 16, TEXT, 700))
	var row := _hbox(parent, 12)
	var slider := HSlider.new()
	slider.min_value = 0.0; slider.max_value = 100.0; slider.step = 1.0
	slider.value = roundf(value_01 * 100.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(0.0, 28.0)
	row.add_child(slider)
	var pct := _label("%d％" % int(slider.value), 18, CYAN.darkened(0.25), 700, HORIZONTAL_ALIGNMENT_RIGHT)
	pct.size_flags_horizontal = Control.SIZE_SHRINK_END
	pct.custom_minimum_size = Vector2(64.0, 0.0)
	row.add_child(pct)
	slider.value_changed.connect(func(val: float) -> void:
		pct.text = "%d％" % int(val)
		_settings[key] = val / 100.0
		if sync_legacy:
			_settings["volume"] = val / 100.0
		settings_changed.emit(_settings.duplicate()))

func _setting_group(parent: Node, opts: Array, cb: Callable) -> void:
	var row := _hbox(parent, 10)
	for i: int in opts.size():
		var o: Array = opts[i]
		var idx: int = i
		_button(row, str(o[0]), "primary" if bool(o[1]) else "ghost", 17, 46.0, func() -> void: cb.call(idx)).size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _on_res(i: int) -> void:
	var r: Vector2i = RES_LIST[clampi(i, 0, RES_LIST.size() - 1)]
	_settings["width"] = r.x; _settings["height"] = r.y
	show_settings(_settings, _settings_in_run)
	settings_changed.emit(_settings.duplicate())

func _on_mode(i: int) -> void:
	_settings["fullscreen"] = i == 1
	show_settings(_settings, _settings_in_run)
	settings_changed.emit(_settings.duplicate())

func _on_settings_close() -> void:
	_settings_modal = false
	_return_armed = false
	_clear_children()
	visible = false
	_shown_phase = ""
	settings_closed.emit()

## 二次确认：首次点击进入待确认态（整块转红），再次点击才关闭设置并返回主界面。
func _on_return_title_clicked() -> void:
	if not _return_armed:
		_return_armed = true
		show_settings(_settings, true)
		return
	_return_armed = false
	_settings_modal = false
	_clear_children()
	visible = false
	_shown_phase = ""
	return_to_title_requested.emit()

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
	var client: bool = _net != null and _net.is_client()
	if not client:
		_button(foot, "返回主界面", "ghost", 17, 44.0, func() -> void: return_to_title_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_END
	var wipe_btn: Button = _button(foot, "消耗 1 复活币 · 原地重整再战" if coins > 0 else "复活币耗尽 · 重新开局", "primary", 19, 48.0,
		func() -> void: _act(run.retry_after_wipe()) if coins > 0 else restart_requested.emit())
	wipe_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	if client:
		wipe_btn.text = "等待房主决定…"
		wipe_btn.disabled = true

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
				# 4 阶个人天赋 {"id","tier"}；旧字符串按 starting_tier 取阶
				var sid: String = str(sid_v.get("id", "")) if sid_v is Dictionary else str(sid_v)
				var base_tier: int = int(D.SKILLS.get(sid, {}).get("starting_tier", 0))
				var sk_tier: int = clampi(int(sid_v.get("tier", base_tier)) if sid_v is Dictionary else base_tier, 0, D.Tier.DIAMOND)
				_chip(flow, "%s(%s)" % [str(D.SKILLS.get(sid, {}).get("name", sid)), D.TIER_NAMES[sk_tier]], D.TIER_COLORS[sk_tier], 13, true)
	var foot := _hbox(box)
	foot.add_child(_label("恭喜通关！", 16, MUTED, 500))
	var client: bool = _net != null and _net.is_client()
	if not client:
		_button(foot, "返回主界面", "ghost", 17, 44.0, func() -> void: return_to_title_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_END
	var vic_btn: Button = _button(foot, "再开一局", "primary", 19, 48.0, func() -> void: restart_requested.emit())
	vic_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	if client:
		vic_btn.text = "等待房主决定…"
		vic_btn.disabled = true

# ── 全屏主界面（标题屏）：左 = 标题 + 模式入口；右 = 氛围舞台 + 4 英雄编队 / 内嵌局域网房间 ──────
func _hero_def(r: int) -> Dictionary:
	return D.HEROES.get(D.HERO_ORDER[clampi(r, 0, D.ROWS - 1)], {})

func _in_room() -> bool:
	return _net != null and (int(_net.mode) == 2 or int(_net.mode) == 3)

func _tag(parent: Node, text: String) -> void:
	var l := _label(text, 15, T_MUTED, 600)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	parent.add_child(l)

func _edit_refs_clear() -> void:
	_name_edit = null; _ip_edit = null; _port_edit = null

## 暗色主界面按钮：cta（亮青主操作）/ ghost（深玻璃描边）/ gold（暖金）/ cyan（深青描边）/ danger。
func _tbtn(parent: Node, text: String, kind: String, fs: int, min_h: float, on_press: Callable = Callable()) -> Button:
	var bg: Color = T_PANEL; var fg: Color = T_BODY; var edge: Color = T_EDGE_HI; var hover: Color = Color("#1B2D4E"); var press: Color = Color("#0F1B30")
	var hover_edge: Color = T_SKY; var pad: int = 16
	match kind:
		"cta":
			bg = T_SKY; fg = T_INK; edge = T_SKY; hover = T_SKY_HI; press = T_SKY_LO; hover_edge = T_SKY_HI; pad = 20
		"gold":
			bg = GOLD; fg = T_INK; edge = GOLD_HOVER; hover = GOLD_HOVER; press = GOLD_PRESS; hover_edge = GOLD_HOVER
		"cyan":
			bg = Color(T_SKY, 0.10); fg = T_SKY; edge = T_SKY; hover = Color(T_SKY, 0.22); press = Color(T_SKY, 0.30); hover_edge = T_SKY_HI
		"danger":
			bg = Color("#3A1524"); fg = Color("#FDA4AF"); edge = Color("#9F1239"); hover = Color("#521A2E"); press = Color("#2A0F1A"); hover_edge = Color("#FB7185"); pad = 14
	var b := Button.new()
	b.text = _fullwidth(text)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0.0, min_h)
	b.add_theme_font_override("font", D.ui_font(700 if kind in ["cta", "gold"] else 600))
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_stylebox_override("normal", _style(bg, 10, edge, 1, 0, pad))
	b.add_theme_stylebox_override("hover", _style(hover, 10, hover_edge, 1, 0, pad))
	b.add_theme_stylebox_override("pressed", _style(press, 10, hover_edge, 1, 0, pad))
	b.add_theme_stylebox_override("disabled", _style(Color("#16233A"), 10, Color("#233553"), 1, 0, pad))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("font_disabled_color", T_MUTED)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	parent.add_child(b)
	return b

func _build_title_screen() -> void:
	var frame := MarginContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_constant_override("margin_left", 92)
	frame.add_theme_constant_override("margin_right", 84)
	frame.add_theme_constant_override("margin_top", 64)
	frame.add_theme_constant_override("margin_bottom", 44)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 56)
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(cols)
	_build_title_left(cols)
	_build_title_right(cols)

func _build_title_left(cols: HBoxContainer) -> void:
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 580.0
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(left)
	# 眉标：4×22 亮青竖条 + 版本
	var eyebrow := _hbox(left, 10)
	var pill := Panel.new()
	pill.custom_minimum_size = Vector2(4.0, 22.0)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", _style(T_SKY, 2))
	eyebrow.add_child(pill)
	var ver := _label("RAID MATRIX  /  V0.5", 16, T_SKY, 700)
	ver.autowrap_mode = TextServer.AUTOWRAP_OFF
	eyebrow.add_child(ver)
	# 标题 / 副标题 + 4 职业色条 / 标语
	left.add_child(_label("团队纵横矩阵", 64, T_TEXT, 700))
	var sub := _hbox(left, 12)
	var sub_lbl := _label("纵横团本 · 4×8 自走棋", 24, GOLD, 700)
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sub_lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sub.add_child(sub_lbl)
	for r: int in D.ROWS:
		var dash := Panel.new()
		dash.custom_minimum_size = Vector2(22.0, 6.0)
		dash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dash.add_theme_stylebox_override("panel", _style(Color(_hero_def(r).get("theme_color", GOLD)), 3))
		sub.add_child(dash)
	var tail := Control.new()
	tail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.add_child(tail)
	left.add_child(_label("四职共盘，纵横充能，直面团本首领。", 18, T_MUTED, 500))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 14.0)
	left.add_child(gap)
	# 动作栈
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	actions.custom_minimum_size.x = 520.0
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(actions)
	var picked_name: String = str(_hero_def(_picked_row).get("name", ""))
	_tbtn(actions, "快速开局  /  单人全控 4 角色 ↵", "cta", 20, 58.0, func() -> void: solo_chosen.emit(true, _picked_row)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tbtn(actions, "单人 1 角色 + 3 AI  ·  %d号 %s" % [_picked_row + 1, picked_name], "ghost", 18, 54.0, func() -> void: solo_chosen.emit(false, _picked_row)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lan_btn := _tbtn(actions, "局域网协作  ·  创建 / 加入房间", "ghost", 18, 54.0, _toggle_title_lan)
	lan_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _title_lan_open or _in_room():
		lan_btn.add_theme_stylebox_override("normal", _style(T_PANEL, 10, T_SKY, 1, 0, 16))
		lan_btn.add_theme_stylebox_override("hover", _style(Color("#1B2D4E"), 10, T_SKY_HI, 1, 0, 16))
		lan_btn.add_theme_stylebox_override("pressed", _style(Color("#0F1B30"), 10, T_SKY, 1, 0, 16))
	var util := _hbox(actions, 12)
	util.custom_minimum_size = Vector2(0.0, 46.0)
	_tbtn(util, "设置", "ghost", 17, 46.0, func() -> void: settings_open_requested.emit()).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tbtn(util, "退出游戏", "ghost", 17, 46.0, func() -> void: get_tree().quit()).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(push)
	left.add_child(_label("支持 1–4 人同局域网 / UU 虚拟局域网联机", 14, T_FAINT, 500))

func _build_title_right(cols: HBoxContainer) -> void:
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 14)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(right)
	if _title_lan_open or _in_room():
		var top_sp := Control.new()
		top_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		right.add_child(top_sp)
		_build_lan_panel(right)
		var bot_sp := Control.new()
		bot_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		right.add_child(bot_sp)
	else:
		var stage := _TitleBackdrop.new()
		stage.custom_minimum_size = Vector2(0.0, 480.0)
		stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var colors: Array[Color] = []
		for r: int in D.ROWS:
			colors.append(Color(_hero_def(r).get("theme_color", T_SKY)))
		stage.hero_colors = colors
		right.add_child(stage)
		_build_hero_picker(right)
	var meta := _label("V 0.5  ·  WINDOWS", 14, T_FAINT, 600, HORIZONTAL_ALIGNMENT_RIGHT)
	meta.autowrap_mode = TextServer.AUTOWRAP_OFF
	right.add_child(meta)

## 4 英雄编队选择（单人 1 角色 + 3 AI 模式生效）：暖金描边 + 金按钮 = 已选主控。
func _build_hero_picker(parent: VBoxContainer) -> void:
	var pick := VBoxContainer.new()
	pick.add_theme_constant_override("separation", 8)
	pick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(pick)
	pick.add_child(_label("选择单人主控角色（单人 1 角色 + 3 AI 模式生效）", 15, T_MUTED, 500))
	var cards := _hbox(pick, 10)
	for r: int in D.ROWS:
		var hd: Dictionary = _hero_def(r)
		var core: Dictionary = D.CORES.get(str(hd.get("default_core_id", "")), {})
		var hc: Color = Color(hd.get("theme_color", T_SKY)).lightened(0.28)
		var picked: bool = r == _picked_row
		var card := _vbox(cards, Color("#182844") if picked else T_CARD, GOLD if picked else T_EDGE, 2 if picked else 1, 12, 14, 12, 8)
		var head := _hbox(card, 8)
		var nm := _label(str(hd.get("name", "")), 18, hc, 700)
		nm.autowrap_mode = TextServer.AUTOWRAP_OFF
		head.add_child(nm)
		_chip(head, str(ROLE_NAMES.get(str(core.get("role", "")), "")), hc, 13)
		card.add_child(_label(str(D.ITEMS.get(str(core.get("core_item_id", "")), {}).get("name", "核心技能")), 15, T_MUTED, 500))
		_tbtn(card, "已选为主控" if picked else "选为主控", "gold" if picked else "ghost", 15, 38.0, func() -> void: _pick_row(r)).size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _toggle_title_lan() -> void:
	if _in_room():
		return
	_title_lan_open = not _title_lan_open
	sync_modal(run, _net)

func _on_lan_back() -> void:
	_title_lan_open = false
	sync_modal(run, _net)

func _pick_row(row: int) -> void:
	_picked_row = clampi(row, 0, D.ROWS - 1)
	sync_modal(run, _net)

## 内嵌局域网房间：暗玻璃卡；输入框值存 _saved_*，认领座位 / 广播刷新后不丢输入。
func _line_edit(parent: Node, text: String, placeholder: String, w: float = 0.0) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = placeholder
	e.focus_mode = Control.FOCUS_ALL
	e.custom_minimum_size = Vector2(w, 42.0)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL if w <= 0.0 else Control.SIZE_SHRINK_BEGIN
	e.add_theme_font_override("font", D.ui_font(500))
	e.add_theme_font_size_override("font_size", 16)
	for key: String in ["font_color", "font_selected_color"]:
		e.add_theme_color_override(key, T_TEXT)
	e.add_theme_color_override("font_placeholder_color", T_MUTED)
	e.add_theme_color_override("caret_color", T_SKY)
	e.add_theme_stylebox_override("normal", _style(T_BG, 8, Color("#2D4A73"), 1, 8, 12))
	e.add_theme_stylebox_override("focus", _style(T_BG, 8, T_SKY, 2, 8, 12))
	e.add_theme_stylebox_override("read_only", _style(T_PANEL, 8, Color("#233553"), 1, 8, 12))
	parent.add_child(e)
	return e

func _lobby_seats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seats: Array = Array(_net.seats) if _in_room() else []
	for r: int in D.ROWS:
		out.append(seats[r] if r < seats.size() else {"is_ai": true, "name": "", "peer_id": 0})
	return out

func _lobby_field_name() -> String:
	var v: String = _name_edit.text.strip_edges() if _name_edit != null else _saved_name.strip_edges()
	if v == "" and _net != null:
		v = str(_net.local_name).strip_edges()
	return v if v != "" else "玩家"

func _lobby_field_ip() -> String:
	var v: String = _ip_edit.text.strip_edges() if _ip_edit != null else _saved_ip.strip_edges()
	return v if v != "" else "127.0.0.1"

func _lobby_field_port() -> int:
	var raw: String = _port_edit.text.strip_edges() if _port_edit != null else _saved_port.strip_edges()
	return clampi(int(raw) if raw.is_valid_int() else 7777, 1024, 65535)

func _build_lan_panel(parent: VBoxContainer) -> void:
	var net: Node = _net
	var is_host: bool = int(net.mode) == 2
	var is_client: bool = int(net.mode) == 3
	var in_room: bool = is_host or is_client
	var box := _vbox(parent, T_CARD, Color("#2D4A73"), 1, 22, 26, 14, 14)
	box.get_parent().size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head := _hbox(box, 12)
	head.add_child(_label("局域网协作 · 1–4 人联机房间", 24, T_TEXT, 700))
	if not in_room:
		var back := _tbtn(head, "返回编队展示", "ghost", 15, 38.0, _on_lan_back)
		back.size_flags_horizontal = Control.SIZE_SHRINK_END
		back.custom_minimum_size.x = 136.0
	var ips: Array = []
	var sc: Variant = net.get_script()
	if sc != null and sc.has_method("get_lan_ips"):
		ips = sc.get_lan_ips()
	var banner := _vbox(box, Color("#0E243D"), Color(T_SKY, 0.45), 1, 10, 14, 10, 4)
	banner.add_child(_label("本机局域网 / UU 虚拟 IP：" + ("  ·  ".join(ips) if not ips.is_empty() else "暂未检测到局域网网卡（本机可用 127.0.0.1）"), 16, T_SKY_HI, 700))
	banner.add_child(_label("同局域网 / UU 好友输入房主 IP 与端口即可加入；未满 4 人时空位自动由 AI 接管成长。", 14, T_MUTED, 500))
	var fields := _hbox(box, 10)
	_tag(fields, "昵称")
	_name_edit = _line_edit(fields, _saved_name if _saved_name != "" else (str(net.local_name) if str(net.local_name) != "" else "玩家"), "玩家", 190.0)
	_name_edit.text_changed.connect(func(t: String) -> void: _saved_name = t)
	_tag(fields, "房主 IP")
	_ip_edit = _line_edit(fields, _saved_ip, "127.0.0.1", 240.0)
	_ip_edit.text_changed.connect(func(t: String) -> void: _saved_ip = t)
	_tag(fields, "端口")
	_port_edit = _line_edit(fields, _saved_port, "7777", 120.0)
	_port_edit.text_changed.connect(func(t: String) -> void: _saved_port = t)
	var act := _hbox(box, 10)
	if in_room:
		_tbtn(act, "断开房间", "danger", 16, 46.0, func() -> void: lan_disconnect_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var st: String = str(net.status_text)
		act.add_child(_label(st if st != "" else ("房间已创建" if is_host else "已连接房主"), 16, T_SKY_HI, 700))
	else:
		_tbtn(act, "创建局域网房间", "gold", 17, 46.0, func() -> void: lan_host_requested.emit(_lobby_field_port(), _lobby_field_name(), _picked_row)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tbtn(act, "加入局域网房间", "cyan", 17, 46.0, func() -> void: lan_join_requested.emit(_lobby_field_ip(), _lobby_field_port(), _lobby_field_name())).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if str(net.status_text) != "":
			box.add_child(_label(str(net.status_text), 15, Color("#FDA4AF"), 700))
	var seats: Array[Dictionary] = _lobby_seats()
	var seat_row := _hbox(box, 10)
	var local_peer: int = int(net.local_peer_id)
	for r: int in D.ROWS:
		var seat: Dictionary = seats[r]
		var hd: Dictionary = _hero_def(r)
		var hc: Color = Color(hd.get("theme_color", T_SKY)).lightened(0.25)
		var is_ai: bool = bool(seat.get("is_ai", true))
		var mine: bool = in_room and not is_ai and int(seat.get("peer_id", 0)) == local_peer
		var sel: bool = mine or (not in_room and r == _picked_row)
		var border: Color = GOLD if sel else (Color(T_SKY, 0.55) if (in_room and not is_ai) else T_EDGE)
		var sv := _vbox(seat_row, Color("#182844") if sel else Color("#0E1A2E"), border, 2 if sel else 1, 10, 12, 12, 6)
		sv.add_child(_label("%d号位 · %s" % [r + 1, str(hd.get("name", ""))], 16, hc, 700))
		var who: String = "AI 托管"
		var who_col: Color = VIOLET.lightened(0.28)
		if not is_ai:
			who = "真人：" + str(seat.get("name", "玩家")) + ("（我）" if mine else "")
			who_col = T_SKY
		var tag: Label = _chip(sv, who, who_col, 13, true)
		tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn_txt: String = "点击认领此角色"
		var kind: String = "ghost"
		if sel:
			btn_txt = "已选"; kind = "gold"
		elif not is_ai:
			btn_txt = "已占用"
		var claim := _tbtn(sv, btn_txt, kind, 15, 40.0, func() -> void: _claim_row(r))
		claim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		claim.disabled = (not is_ai) or (sel and in_room)
	var foot := _hbox(box, 12)
	if is_host:
		foot.add_child(_label("房主可随时开团，未占满的角色位由 AI 自动接管。", 15, T_MUTED, 500))
		_tbtn(foot, "开始团本冒险（空位由 AI 自动接管）", "cta", 19, 52.0, func() -> void: lan_start_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_END
	elif is_client:
		foot.add_child(_label("等待房主开始冒险…", 17, T_SKY_HI, 700))
	else:
		foot.add_child(_label("也可以直接点击左侧「快速开局」单人开始；创建房间后把上方 IP 与端口发给好友。", 15, T_MUTED, 500))

func _claim_row(row: int) -> void:
	if _in_room():
		lan_seat_claimed.emit(row)
		return
	_pick_row(row)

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
