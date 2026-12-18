extends Control
## Raid Matrix 主控 v0.5：52px 顶栏（左进度/复活币/战术传授，中唯一卖卡落点，右功能键）+ 1244×132 剧场 + 右上角开战/DPS 舞台
## + 全宽大巴扎遭遇舞台（奇遇期可自由开合背包）+ 全套音频（rm_audio.gd 4 场景 BGM / 28 SFX / 三通道音量）。

## 商店/事件/掉落/祭坛技能卡：与下方 4×8 同款扁平卡；悬停由 Main 的 _tip 统一驱动悬浮窗，右键发射 right_clicked 开检视。
class ShopSlot extends Control:
	signal single_clicked
	signal double_clicked
	signal right_clicked
	signal drag_started(slot: Control)
	var offer: Dictionary = {}
	var shop_price: int = 0
	var can_upgrade: bool = false
	var can_afford: bool = true
	var disabled: bool = false
	var drag_enabled: bool = false
	var note: String = ""
	var note_col: Color = Color("#E11D48")
	var _pressed: bool = false
	var _armed: bool = false
	var _press_pos: Vector2 = Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		if offer.is_empty():
			R._dash_box(self, Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), Color(R.EDGE, 0.9), 2.0)
			R.mid(self, Rect2(Vector2.ZERO, size), "已售罄", 16, R.MUTED, 700)
			return
		R.draw_item_card(self, Rect2(Vector2.ZERO, size), offer, {}, {
			"shop_price": shop_price, "upgrade_ribbon": can_upgrade,
			"alpha": 1.0 if (can_afford and not disabled) else 0.70})
		if note != "":
			var nw: float = R._tw(note, 12) + 14.0
			var nr: Rect2 = Rect2(size.x * 0.5 - nw * 0.5, size.y + 2.0, nw, 19.0)
			R.rr(self, nr, Color(note_col, 0.14), 9.5, Color(note_col, 0.7), 1.0)
			R.mid(self, nr, note, 12, note_col, 700)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			if (ev as InputEventMouseButton).pressed:
				accept_event()
				right_clicked.emit()
			return
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			accept_event()
			if mb.pressed:
				if mb.double_click:
					_pressed = false
					if _armed and not disabled:
						_armed = false
						double_clicked.emit()
					return
				_pressed = true
				_armed = true
				_press_pos = mb.position
				single_clicked.emit()
			elif _pressed:
				_pressed = false
		elif ev is InputEventMouseMotion and _pressed:
			if drag_enabled and not offer.is_empty() and not disabled and (ev as InputEventMouseMotion).position.distance_to(_press_pos) >= 10.0:
				_pressed = false
				_armed = false
				drag_started.emit(self)

## 大巴扎式大卡片（3 选 1 奇遇 / 导师 4 阶天赋）：语义色条 + 标题 + 标签 + 自动换行正文 + 角标。
class BigCard extends Control:
	signal clicked
	signal right_clicked
	var title: String = ""
	var body: String = ""
	var tag: String = ""
	var accent: Color = Color("#0EA5E9")
	var edge: Color = Color(0, 0, 0, 0)
	var edge_w: float = 2.0
	var badge: String = ""
	var badge_col: Color = Color("#F59E0B")
	var hint: String = ""
	var enabled: bool = true
	var _hot: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
		mouse_entered.connect(func() -> void:
			_hot = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hot = false
			queue_redraw())

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			var btn: int = (ev as InputEventMouseButton).button_index
			if btn == MOUSE_BUTTON_RIGHT:
				accept_event()
				right_clicked.emit()
			elif btn == MOUSE_BUTTON_LEFT and enabled and not (ev as InputEventMouseButton).double_click:
				accept_event()
				clicked.emit()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		R.rr(self, Rect2(Vector2.ZERO, size), R.SURFACE_ALT if (_hot and enabled) else R.CARD, 14.0, edge if edge.a > 0.0 else Color(accent, 0.85), edge_w)
		R.rr(self, Rect2(12.0, 14.0, 6.0, h - 28.0), accent, 3.0)
		var x: float = 28.0
		var tw: float = w - x - 20.0
		if badge != "":
			var bw: float = R._tw(badge, 13) + 18.0
			var br: Rect2 = Rect2(w - bw - 14.0, 14.0, bw, 26.0)
			R.rr(self, br, badge_col, 13.0, Color(1, 1, 1, 0.75), 1.5)
			R.mid(self, br, badge, 13, Color.WHITE, 800)
			tw -= bw + 8.0
		R.txt(self, Vector2(x, 42.0), title, 21, R.TEXT, 800, HORIZONTAL_ALIGNMENT_LEFT, maxf(80.0, tw))
		var pw: float = R._tw(tag, 12) + 18.0
		R.rr(self, Rect2(x, 52.0, pw, 22.0), Color(accent, 0.12), 11.0, Color(accent, 0.5), 1.0)
		R.mid(self, Rect2(x, 52.0, pw, 22.0), tag, 12, accent.darkened(0.15), 700)
		draw_multiline_string(D.ui_font(500), Vector2(x, 98.0), body, HORIZONTAL_ALIGNMENT_LEFT, w - x - 18.0, 15, -1, R.TEXT, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
		if hint != "":
			R.txt(self, Vector2(x, h - 16.0), hint, 13, R.CYAN if enabled else R.MUTED, 700)

## 顶层浮卡画布：z_index=18 挂在根节点，跨面板拖拽的技能卡永远浮在所有面板正上方。
class DragLayer extends Control:
	var board_ref: Control = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 18

	func _draw() -> void:
		if board_ref != null:
			board_ref.draw_drag_layer(self)

const D := preload("res://raid_matrix/rm_data.gd")
const R := preload("res://raid_matrix/rm_draw.gd")
const E := preload("res://raid_matrix/rm_effects.gd")
const RMRun := preload("res://raid_matrix/rm_run.gd")
const Board := preload("res://raid_matrix/rm_board.gd")
const Theater := preload("res://raid_matrix/rm_theater.gd")
const Modals := preload("res://raid_matrix/rm_modals.gd")
const Net := preload("res://raid_matrix/rm_net.gd")
const AI := preload("res://raid_matrix/rm_ai.gd")
const RMAudio := preload("res://raid_matrix/rm_audio.gd")
const RMTooltip := preload("res://raid_matrix/rm_tooltip.gd")

const BAR_RECT := Rect2(1188.0, 7.0, 720.0, 38.0)
const TOP_SELL_RECT := Rect2(864.0, 7.0, 304.0, 38.0)
const GIFT_RECT := Rect2(668.0, 5.0, 190.0, 42.0)
const SETTINGS_PATH := "user://rm_settings.cfg"
const SLOT_SIZES: Dictionary = {
	1: Vector2(R.CELL_W, R.CELL_H),
	2: Vector2(R.CELL_W * 2.0 + R.COL_GAP, R.CELL_H),
	3: Vector2(R.CELL_W * 3.0 + R.COL_GAP * 2.0, R.CELL_H),
}
const SPEED_LABELS: Array[String] = ["暂停", "1×", "2×", "3×"]
const ENCOUNTER_PHASES: Array[String] = ["personal_event", "boss_drop"]

const TAG_NAMES: Dictionary = {"OFFENSE": "攻伐", "DEFENSE": "壁垒", "TEMPO": "节律"}
const LOG_COLORS: Dictionary = {"FATAL_HIT": R.RED, "BREAK": R.GOLD, "BOSS_BROKEN": R.GOLD, "BOSS_ULT": R.BURN, "ENRAGE": R.BURN, "TAUNT": R.CYAN, "DISPEL": R.GREEN}
const LOG_SFX: Dictionary = {"FATAL_HIT": "shatter", "BOSS_BROKEN": "boss_break"}
const LOG_LINES := 4

@onready var board: Board = $RMBoard
@onready var theater: Theater = $RMTheater

var run: RMRun = null
var net: Net = null
var modals: Modals = null
var _audio: RMAudio = null
var speed: int = 1
var paused: bool = false
var acc: float = 0.0
var _has_active_run: bool = false
var _drag_was: bool = false
var _log_seen: int = 0
var _log_drawn: int = 0
var _hud_t: float = 0.0
var _picked_row: int = 0
var _status_txt: String = ""
var _status_err: bool = false
var _fight_launched: bool = false
var _phase_before_battle: String = ""
var _settings: Dictionary = {"width": 1920, "height": 1080, "fullscreen": false, "volume": 0.85, "master_vol": 0.85, "bgm_vol": 0.65, "sfx_vol": 0.85, "muted": false}
var _encounter_panel: PanelContainer = null
var _encounter_sig: String = ""
var _restart_btn: Button = null
var _ev_row: int = -1
var _drag_layer: DragLayer = null
var _tooltip = null
var _bag_btn: Button = null
var _speed_btns: Array[Button] = []
var _prep: HBoxContainer = null
var _combat: HBoxContainer = null
var _ev_stage_box: PanelContainer = null
var _ev_stage_lbl: Label = null
var _ev_auto_btn: Button = null
var _boss_name: Label = null
var _boss_meta: Label = null
var _top_sell_panel: PanelContainer = null
var _gift_capsule: PanelContainer = null
var _gift_capsule_lbl: Label = null
var _status_lbl: Label = null
var _cta: Button = null
var _intel_total: Label = null
var _intel_rows: Array[Dictionary] = []
var _log_rows: Array[Dictionary] = []
var _enc_status: Label = null

# ── 初始化 / 主循环 ───────────────────────────────────────────────────────────
func _ready() -> void:
	randomize()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_audio = RMAudio.new()
	add_child(_audio)
	run = RMRun.new()
	run.new_run(-1)
	net = Net.new()
	add_child(net)
	board.net = net
	board.run = run
	board.theater = theater
	theater.run = run
	theater.position = Vector2(0.0, R.TOP_HUD_H)
	theater.size = Vector2(1244.0, R.THEATER_H)
	_drag_layer = DragLayer.new()
	_drag_layer.board_ref = board
	add_child(_drag_layer)
	_drag_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.drag_overlay = _drag_layer
	modals = Modals.new()
	modals.run = run
	add_child(modals)
	modals.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modals.z_index = 20
	_tooltip = RMTooltip.new()
	add_child(_tooltip)
	_wire()
	_build_bar()
	_build_encounter()
	_build_upper()
	_load_settings()
	_apply_settings()
	_ensure_modals()
	# 先把 tooltip 挪到最末，再把 modals 挪到倒数第二：保证 modals 位于 bar / 遭遇面板 / 全部舞台之上，tooltip 位于一切之上。
	move_child(_tooltip, get_child_count() - 1)
	move_child(modals, get_child_count() - 2)
	_sync_bgm()
	_refresh_all()

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		for k: String in _settings:
			_settings[k] = cf.get_value("settings", k, _settings[k])
		if not cf.has_section_key("settings", "master_vol"):
			_settings["master_vol"] = _settings.get("volume", 0.85)  # 兼容旧 volume 字段
	_settings["volume"] = _settings["master_vol"]

func _apply_settings() -> void:
	var master: float = clampf(float(_settings.get("master_vol", 0.85)), 0.0, 1.0)
	var bgm: float = clampf(float(_settings.get("bgm_vol", 0.65)), 0.0, 1.0)
	var sfx: float = clampf(float(_settings.get("sfx_vol", 0.85)), 0.0, 1.0)
	if _audio != null:
		_audio.apply_volumes(master, bgm, sfx)
	if DisplayServer.get_name() == "headless":
		return
	var fs: bool = bool(_settings.get("fullscreen", false))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)
	if not fs:
		DisplayServer.window_set_size(Vector2i(int(_settings.get("width", 1920)), int(_settings.get("height", 1080))))

func _on_settings_changed(cfg: Dictionary) -> void:
	_settings = cfg.duplicate(true)
	var cf := ConfigFile.new()
	for k: String in _settings:
		cf.set_value("settings", k, _settings[k])
	cf.save(SETTINGS_PATH)
	_apply_settings()

func _on_settings_closed() -> void:
	_play_sfx("panel")
	modals.sync_modal(run, net)
	_encounter_sig = ""
	_refresh_all()

func _wire() -> void:
	board.state_changed.connect(_on_state_changed)
	board.hero_selected.connect(_on_hero_selected)
	board.hover_changed.connect(_on_hover_changed)
	board.inspect_requested.connect(_on_inspect)
	board.sell_requested.connect(_on_sell_requested)
	board.bag_quick_requested.connect(_on_bag_quick)
	board.item_clicked.connect(func(_uid: int) -> void: _hide_tip())
	board.tactic_clicked.connect(_on_tactic_clicked)
	board.unlock_requested.connect(_hide_tip)
	board.move_requested.connect(_on_move_requested)
	board.swap_requested.connect(func(r1: int, r2: int) -> void: _dispatch_action({"type": "swap", "r1": r1, "r2": r2}))
	board.external_drop_requested.connect(_on_external_drop)
	modals.action_done.connect(_on_action_done)
	modals.gift_confirmed.connect(_on_gift_confirmed)
	modals.gift_cancelled.connect(_on_gift_cancelled)
	modals.restart_requested.connect(_on_restart)
	modals.solo_chosen.connect(_on_solo_chosen)
	_tooltip.inspect_closed.connect(func() -> void: _play_sfx("panel"))
	modals.lan_host_requested.connect(_on_lan_host)
	modals.lan_join_requested.connect(_on_lan_join)
	modals.lan_start_requested.connect(_on_lan_start)
	modals.lan_seat_claimed.connect(func(row: int) -> void: net.claim_seat(row))
	modals.lan_disconnect_requested.connect(_on_lan_disconnect)
	modals.settings_changed.connect(_on_settings_changed)
	modals.settings_closed.connect(_on_settings_closed)
	modals.settings_open_requested.connect(func() -> void:
		_hide_tip()
		_play_sfx("panel")
		modals.show_settings(_settings, _has_active_run))
	modals.return_to_title_requested.connect(_on_return_to_title)
	net.lobby_updated.connect(_on_lobby_updated)
	net.state_synced.connect(_on_state_synced)
	net.combat_started.connect(_on_combat_started)
	net.action_received.connect(_on_action_received)
	net.speed_synced.connect(_on_speed_synced)
	net.connection_failed.connect(func(reason: String) -> void: _status(reason, true))

func _process(delta: float) -> void:
	var dragging_now: bool = not board.dragging.is_empty()
	if dragging_now != _drag_was:
		_drag_was = dragging_now
		_play_sfx("pickup" if dragging_now else "drop")
		if dragging_now:
			_tooltip.hide_tooltip()
			_tooltip.hide_condition_picker()
	if run == null or str(run.phase) != "combat" or not _fight_launched:
		board.visual_sub_dt = 0.0
		return
	if paused:
		board.visual_sub_dt = 0.0
		board.queue_redraw()
		return
	_hud_t += delta
	acc += minf(delta, 0.25) * float(speed)
	var stepped: bool = false
	while acc >= D.FIXED_DT and str(run.sim.result) == "":
		acc -= D.FIXED_DT
		run.sim.step(D.FIXED_DT)
		_drain_fx()
		stepped = true
	board.visual_sub_dt = clampf(acc, 0.0, D.FIXED_DT)
	board.queue_redraw()
	if str(run.sim.result) != "":
		_finish_battle()
	elif stepped or _hud_t >= 0.1:
		_hud_t = 0.0
		_refresh_combat()

func _drain_fx() -> void:
	var evs: Array[Dictionary] = run.sim.pop_fx()
	if not evs.is_empty():
		board.consume_events(evs)
		theater.consume_events(evs)
		for ev: Dictionary in evs:
			_fx_sfx(ev)
	_sync_log()

## 战斗 FX → SFX 映射（rm_audio.gd 全套 28 音效）。
func _fx_sfx(ev: Dictionary) -> void:
	match str(ev.get("kind", "")):
		"dmg_num":
			_play_sfx("fire_core" if bool(ev.get("crit", false)) else "fire_small")
		"heal_num":
			_play_sfx("heal")
		"beam":
			_play_sfx("charge_bumper")
		"pip_break", "boss_exposed":
			_play_sfx("boss_break")
		"boss_action":
			_play_sfx("shield_clang")
		"enrage":
			_play_sfx("overload")
		"text":
			if str(ev.get("text", "")).begins_with("装填"):
				_play_sfx("reload")

func _sync_log() -> void:
	var log: Array = run.sim.combat_log
	if _log_seen > log.size():
		_log_seen = log.size()
	for i: int in range(_log_seen, log.size()):
		_play_sfx(str(LOG_SFX.get(str(log[i].get("event_type", "")), "")))
	var grew: bool = log.size() != _log_seen
	_log_seen = log.size()
	if grew and str(run.phase) == "combat":
		_refresh_combat()

func _play_sfx(key: String) -> void:
	if key != "" and _audio != null:
		_audio.play_sfx(key)

## 4 场景循环 BGM：大厅 lobby / 战中 boss|battle / 奇遇·整备·首领掉落 prep。
func _sync_bgm() -> void:
	if _audio == null:
		return
	var key: String = "prep"
	if net != null and net.in_lobby:
		key = "lobby"
	elif run != null and str(run.phase) == "combat":
		key = "boss" if bool(_boss_def().get("is_boss", false)) else "battle"
	_audio.play_bgm(key)

func _finish_battle() -> void:
	_drain_fx()
	var res: String = str(run.sim.result)
	run.on_battle_finished()
	_play_sfx("victory" if res == "win" else "defeat")
	_fight_launched = false
	_reset_battle_state()
	_after_phase_change()
	_refresh_all()
	if net.is_host_or_solo():
		net.broadcast_snapshot(run.export_snapshot())

## 阶段变化后：AI 队友自动完成个人奇遇成长 + 同步 BGM。
func _after_phase_change() -> void:
	if str(run.phase) == "personal_event" and net.is_host_or_solo():
		AI.auto_handle_personal_events(run, net.ai_rows())
		run.sync_preview_sim()
	_sync_bgm()

func _reset_battle_state() -> void:
	acc = 0.0
	_hud_t = 0.0
	paused = false
	board.visual_sub_dt = 0.0
	_log_seen = 0
	_log_drawn = 0
	board.clear_fx()
	theater.clear_fx()
	board.toggle_backpack(0)
	board.cancel_drag()
	board.locked_uid = -1
	board.swap_src = -1

func _ensure_modals() -> void:
	modals.sync_modal(run, net)

func _refresh_all() -> void:
	_hide_tip()
	if net.in_lobby:
		_tooltip.hide_inspect()
	var phase: String = str(run.phase)
	var bag_open: bool = board.backpack_open
	_prep.visible = phase == "prep" and not bag_open and not net.in_lobby
	_combat.visible = phase == "combat" and not bag_open and not net.in_lobby
	_ev_stage_box.visible = phase in ENCOUNTER_PHASES and not net.in_lobby
	_bag_btn.disabled = not (phase in R.EDIT_PHASES)
	_sync_bag()
	_sync_speed()
	_sync_gift_capsule()
	_refresh_ev_stage()
	_refresh_encounter()
	if _prep.visible:
		_refresh_prep()
	if _combat.visible:
		_refresh_combat()
	modals.sync_modal(run, net)
	board.queue_redraw()
	theater.queue_redraw()
	_sync_drop_rects()
	call_deferred("_sync_drop_rects")

## 卖卡落点：全游戏唯一的顶栏落点，整备 / 奇遇 / 首领掉落 / 打开背包全程可用。
func _sync_drop_rects() -> void:
	board.sell_drop_rect = _top_sell_panel.get_global_rect() if _top_sell_panel != null else Rect2()
	if _bag_btn != null:
		board.bag_drop_rect = _bag_btn.get_global_rect()

func _hide_tip() -> void:
	if _tooltip == null:
		return
	_tooltip.hide_tooltip()
	_tooltip.hide_condition_picker()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
		return
	if net.in_lobby:
		return
	var kc: int = (event as InputEventKey).keycode
	if net.is_client() and kc in [KEY_SPACE, KEY_1, KEY_2, KEY_3]:
		return
	match kc:
		KEY_B:
			_toggle_bag()
		KEY_SPACE:
			_on_pause()
		KEY_1, KEY_2, KEY_3:
			_on_speed(kc - int(KEY_1) + 1)
		KEY_ESCAPE:
			if _tooltip.is_inspect_open():
				_tooltip.hide_inspect()
				return
			board.cancel_drag()
			board.toggle_backpack(0)
			_hide_tip()
			_refresh_all()

# ── 主题 / 控件工厂 ───────────────────────────────────────────────────────────
func _sb(bg: Color, rad: int, edge: Color = Color.TRANSPARENT, bw: int = 0, pad_y: int = 0, pad_x: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(rad)
	s.set_border_width_all(bw)
	s.border_color = edge
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	return s

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = D.ui_font(500)
	t.default_font_size = 13
	t.set_stylebox("normal", "Button", _sb(R.CARD.lightened(0.03), 8, R.EDGE, 1, 4))
	t.set_stylebox("hover", "Button", _sb(R.SURFACE_ALT, 8, R.CYAN, 1, 4))
	t.set_stylebox("pressed", "Button", _sb(R.AXIS, 8, R.CYAN, 1, 4))
	t.set_stylebox("disabled", "Button", _sb(R.AXIS.lightened(0.15), 8, R.EDGE, 1, 4))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(k, "Button", R.TEXT)
	t.set_color("font_disabled_color", "Button", R.MUTED)
	t.set_constant("h_separation", "Button", 6)
	t.set_constant("v_separation", "Button", 4)
	return t

func _btn(text_val: String, kind: String = "ghost", min_h: float = 0.0) -> Button:
	var b := Button.new()
	b.text = _fullwidth(text_val)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0.0, min_h)
	if kind == "primary":
		b.add_theme_font_override("font", D.ui_font(700))
		b.add_theme_stylebox_override("normal", _sb(R.CYAN, 8, R.CYAN.darkened(0.12), 1, 0, 12))
		b.add_theme_stylebox_override("hover", _sb(R.CYAN.lightened(0.12), 8, R.CYAN.darkened(0.05), 1, 0, 12))
		b.add_theme_stylebox_override("pressed", _sb(R.CYAN.darkened(0.12), 8, R.CYAN.darkened(0.18), 1, 0, 12))
		b.add_theme_stylebox_override("disabled", _sb(Color(R.CYAN, 0.35), 8, Color(R.CYAN, 0.35), 1, 0, 12))
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, Color.WHITE)
		b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.85))
	elif kind == "gold":
		b.add_theme_font_override("font", D.ui_font(700))
		b.add_theme_stylebox_override("normal", _sb(R.BUFF_RING, 8, R.GOLD, 1, 0, 12))
		b.add_theme_stylebox_override("hover", _sb(Color("#FBBF24"), 8, R.GOLD, 1, 0, 12))
		b.add_theme_stylebox_override("pressed", _sb(R.GOLD, 8, R.GOLD, 1, 0, 12))
		for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, R.TEXT)
	elif kind == "danger":
		b.add_theme_stylebox_override("normal", _sb(Color("#FEF2F2"), 8, Color("#FCA5A5"), 1, 0, 12))
		b.add_theme_stylebox_override("hover", _sb(Color("#FEE2E2"), 8, Color("#F87171"), 1, 0, 12))
		for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(k, R.RED)
	b.pressed.connect(_play_sfx.bind("click"))
	return b

func _label(text_val: String, size: int, color: Color, weight: int = 500, wrap: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = _fullwidth(text_val)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.clip_text = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", D.ui_font(weight))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _hbox(sep: int = 8) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _set_label(obj: Variant, text_val: String, color: Color) -> void:
	var l: Label = obj
	l.text = _fullwidth(text_val)
	l.add_theme_color_override("font_color", color)

func _fullwidth(text_val: String) -> String:
	return text_val.replace("%", "％")

func _status(text_val: String, is_error: bool) -> void:
	_status_txt = text_val
	_status_err = is_error
	var col: Color = R.RED if is_error else (R.MUTED if text_val == "" else R.TEXT)
	if _status_lbl != null:
		_status_lbl.text = _fullwidth(text_val)
		_status_lbl.add_theme_color_override("font_color", col)
	if _enc_status != null and is_instance_valid(_enc_status):
		_enc_status.text = _fullwidth(text_val)
		_enc_status.add_theme_color_override("font_color", col)

# ── 顶部控制条（52px）：左 = 幕数/9格/复活币/战术传授，中 = 唯一卖卡落点，右 = 功能键 ──
func _build_bar() -> void:
	var bar := _hbox(6)
	bar.theme = _make_theme()
	bar.position = BAR_RECT.position
	bar.size = BAR_RECT.size
	add_child(bar)
	var set_btn := _btn("设置")
	set_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_btn.pressed.connect(func() -> void:
		_hide_tip()
		_play_sfx("panel")
		modals.show_settings(_settings, _has_active_run))
	bar.add_child(set_btn)
	_bag_btn = _btn("技能书 B · 0/%d" % D.STASH_SLOTS)
	_bag_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_btn.custom_minimum_size.x = 140.0
	_bag_btn.pressed.connect(_toggle_bag)
	bar.add_child(_bag_btn)
	for i: int in SPEED_LABELS.size():
		var b := _btn(SPEED_LABELS[i])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_pause if i == 0 else _on_speed.bind(i))
		bar.add_child(b)
		_speed_btns.append(b)
	_restart_btn = _btn("重开")
	_restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_restart_btn.pressed.connect(_on_restart)
	bar.add_child(_restart_btn)
	for c: Node in bar.get_children():
		(c as Button).add_theme_font_size_override("font_size", 16)
		(c as Button).add_theme_font_override("font", D.ui_font(700))
	# 战术传授计数（覆盖 rm_draw 旧「开放列」胶囊位置，Opaque 底确保旧胶囊不可见）。
	_gift_capsule = PanelContainer.new()
	_gift_capsule.position = GIFT_RECT.position
	_gift_capsule.size = GIFT_RECT.size
	_gift_capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gift_capsule.add_theme_stylebox_override("panel", _sb(R.BUFF_RING, 10, R.GOLD, 1, 2, 8))
	_gift_capsule_lbl = _label("战术传授 0/3", 16, R.TEXT, 700, false, HORIZONTAL_ALIGNMENT_CENTER)
	_gift_capsule.add_child(_gift_capsule_lbl)
	add_child(_gift_capsule)
	# 全游戏唯一卖卡落点：紧靠「设置」左侧，淡红柔边框，鼠标穿透（命中由 board.sell_drop_rect 接管）。
	_top_sell_panel = _sell_drop(38.0)
	_top_sell_panel.position = TOP_SELL_RECT.position
	_top_sell_panel.size = TOP_SELL_RECT.size
	_top_sell_panel.add_theme_stylebox_override("panel", _sb(Color("#FEF2F2"), 10, Color("#F0A5B0"), 1, 0, 8))
	var sell_lbl := _top_sell_panel.get_child(0) as Label
	if sell_lbl != null:
		sell_lbl.add_theme_font_size_override("font_size", 15)
	add_child(_top_sell_panel)

func _sync_gift_capsule() -> void:
	if _gift_capsule_lbl == null or run == null:
		return
	var left: int = int(run.gifts_left)
	_gift_capsule_lbl.text = _fullwidth("战术传授 %d/%d" % [left, run.ACT_GIFTS])
	_gift_capsule_lbl.add_theme_color_override("font_color", R.TEXT if left > 0 else R.MUTED)
	_gift_capsule.add_theme_stylebox_override("panel", _sb(R.BUFF_RING if left > 0 else Color("#E2E8F0"), 10, R.GOLD if left > 0 else R.EDGE, 1, 2, 8))

func _toggle_bag() -> void:
	if not _bag_btn.disabled:
		board.toggle_backpack()
		_play_sfx("panel")
	_refresh_all()

func _sync_bag() -> void:
	var used: int = run.stash_used_slots(clampi(int(run.selected_row), 0, D.ROWS - 1))
	_bag_btn.text = "技能书 B · %d/%d" % [used, D.STASH_SLOTS]
	if _bag_btn.disabled:
		_style_btn(_bag_btn, false)
		return
	_style_btn(_bag_btn, board.backpack_open or used > 0)

func _style_btn(b: Button, on: bool) -> void:
	b.add_theme_stylebox_override("normal", _sb(Color(R.CYAN, 0.16) if on else R.CARD, 8, R.CYAN if on else R.EDGE, 1, 4))
	b.add_theme_stylebox_override("hover", _sb(Color(R.CYAN, 0.26) if on else R.SURFACE_ALT, 8, R.CYAN.lightened(0.2), 1, 4))
	b.add_theme_stylebox_override("pressed", _sb(Color(R.CYAN, 0.12) if on else R.AXIS, 8, R.CYAN.lightened(0.2), 1, 4))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, R.CYAN.darkened(0.35) if on else R.TEXT)

func _sync_speed() -> void:
	var combat: bool = str(run.phase) == "combat"
	var client: bool = net.is_client()
	for i: int in _speed_btns.size():
		var b: Button = _speed_btns[i]
		b.disabled = client or (i > 0 and not combat)
		var on: bool = combat and not client and ((i == 0 and paused) or (i > 0 and not paused and speed == i))
		_style_btn(b, on)
	if _restart_btn != null:
		_restart_btn.disabled = client

func _on_pause() -> void:
	if str(run.phase) != "combat" or net.is_client():
		return
	paused = not paused
	_sync_speed()
	net.broadcast_speed(speed, paused)

func _on_speed(n: int) -> void:
	if str(run.phase) != "combat" or net.is_client():
		return
	speed = n
	paused = false
	_sync_speed()
	net.broadcast_speed(speed, paused)

func _on_speed_synced(spd: int, is_paused: bool) -> void:
	speed = clampi(spd, 1, 3)
	paused = is_paused
	_sync_speed()

## 顶栏「重开」与团灭/通关「再开一局」：保留当前模式，仅重掷随机种子开启新局（返回标题走设置/弹窗的「返回主界面」）。
func _on_restart() -> void:
	if net.is_client():
		return
	_play_sfx("click")
	if net.mode == Net.Mode.HOST:
		speed = 1
		paused = false
		_fight_launched = false
		_ev_row = -1
		_encounter_sig = ""
		net.in_lobby = false
		run.new_run(-1)
		run.selected_row = clampi(net.my_row(), 0, D.ROWS - 1)
		_after_phase_change()
		_reset_battle_state()
		_status("房主已重新开局", false)
		net.broadcast_lobby()
		net.broadcast_snapshot(run.export_snapshot())
		_refresh_all()
		return
	# 单人：保持 SOLO_ALL / SOLO_AI 与所选主控行，不退回标题屏。
	_has_active_run = true
	net.in_lobby = false
	_fight_launched = false
	_ev_row = -1
	_encounter_sig = ""
	run.new_run(-1)
	run.selected_row = _picked_row
	_after_phase_change()
	_reset_battle_state()
	_status("已重新开局", false)
	_sync_bgm()
	_refresh_all()

## 返回全屏主界面（局内设置二次确认 / 团灭 / 通关弹窗）：断网并回到待命状态。
func _on_return_to_title() -> void:
	_hide_tip()
	_tooltip.hide_inspect()
	_play_sfx("panel")
	net.disconnect_net()
	net.in_lobby = true
	_has_active_run = false
	speed = 1
	paused = false
	_fight_launched = false
	_ev_row = -1
	_encounter_sig = ""
	_reset_battle_state()
	_status("", false)
	_sync_bgm()
	_refresh_all()

# ── 右上角舞台（R.TOP_RIGHT_STAGE 644×124）：整备 / 战斗 / 奇遇简洁状态条 ──────
func _build_upper() -> void:
	_prep = HBoxContainer.new()
	_prep.add_theme_constant_override("separation", 10)
	_prep.theme = _make_theme()
	_combat = HBoxContainer.new()
	_combat.add_theme_constant_override("separation", 10)
	_combat.theme = _make_theme()
	_ev_stage_box = PanelContainer.new()
	_ev_stage_box.add_theme_stylebox_override("panel", _sb(R.CARD, 10, R.EDGE, 1, 6, 12))
	_ev_stage_box.position = R.UPPER_RIGHT_RECT.position + Vector2(12.0, 10.0)
	_ev_stage_box.size = R.UPPER_RIGHT_RECT.size - Vector2(24.0, 20.0)
	_ev_stage_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ev_stage_box.visible = false
	_ev_stage_box.theme = _make_theme()
	add_child(_ev_stage_box)
	var ev_h := _hbox(10)
	ev_h.theme = _make_theme()
	_ev_stage_box.add_child(ev_h)
	_ev_stage_lbl = _label("", 15, R.TEXT, 600, true)
	ev_h.add_child(_ev_stage_lbl)
	_ev_auto_btn = _btn("未完成角色自动选", "gold", 40.0)
	_ev_auto_btn.add_theme_font_size_override("font_size", 15)
	_ev_auto_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_ev_auto_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ev_auto_btn.pressed.connect(func() -> void: _dispatch_action({"type": "personal_auto_rest"}))
	ev_h.add_child(_ev_auto_btn)
	for p: HBoxContainer in [_prep, _combat]:
		p.position = R.UPPER_RIGHT_RECT.position + Vector2(12.0, 10.0)
		p.size = R.UPPER_RIGHT_RECT.size - Vector2(24.0, 20.0)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(p)
	_build_prep()
	_build_combat()
	_combat.visible = false

## 奇遇 / 首领掉落阶段：简洁提示 + （SOLO_ALL 奇遇期）「未完成角色自动选」快捷按钮。
func _refresh_ev_stage() -> void:
	if _ev_stage_lbl == null:
		return
	if str(run.phase) == "personal_event":
		_ev_stage_lbl.text = _fullwidth("奇遇阶段 · 可随时按 B 打开技能书整理，或把不要的技能拖至顶部遗忘")
		_ev_auto_btn.visible = net.mode == Net.Mode.SOLO_ALL
	else:
		_ev_stage_lbl.text = _fullwidth("首领掉落阶段 · 可随时按 B 打开技能书整理，或把技能拖至顶部遗忘")
		_ev_auto_btn.visible = false

## 整备：左半首领简报（名 / 破招盾 / 危险冻结列 / 状态提示），右半大号开战 CTA（零卖卡/传授框）。
func _build_prep() -> void:
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prep.add_child(left)
	var boss_card := PanelContainer.new()
	boss_card.add_theme_stylebox_override("panel", _sb(R.BOSS_BG, 10, R.BOSS_BORDER, 1, 6, 10))
	boss_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(boss_card)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 2)
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_card.add_child(bv)
	var head := _hbox(8)
	head.add_child(_label("下一关首领预警", 12, R.RED, 700))
	_boss_name = _label("", 20, R.TEXT, 700)
	head.add_child(_boss_name)
	bv.add_child(head)
	_boss_meta = _label("", 14, R.MUTED, 600, true)
	bv.add_child(_boss_meta)
	_status_lbl = _label("", 12, R.MUTED, 500, true)
	left.add_child(_status_lbl)
	_cta = _btn("开始团本战斗", "primary")
	_cta.custom_minimum_size = Vector2(212.0, 0.0)
	_cta.size_flags_horizontal = Control.SIZE_SHRINK_END
	_cta.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cta.add_theme_font_size_override("font_size", 22)
	_cta.add_theme_font_override("font", D.ui_font(700))
	_cta.pressed.connect(_on_cta_pressed)
	_prep.add_child(_cta)

## 战斗：左列 360px 四英雄实时秒伤/伤害/治疗/承伤 + 血盾条；右列 260px 最近 4 条战报（总高 ≤ 104px 无滚动）。
func _build_combat() -> void:
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.custom_minimum_size = Vector2(360.0, 0.0)
	left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat.add_child(left)
	for r: int in D.ROWS:
		var row_box := VBoxContainer.new()
		row_box.add_theme_constant_override("separation", 1)
		row_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var line := _hbox(4)
		var nm := _label("", 13, R.TEXT, 700)
		nm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		nm.custom_minimum_size = Vector2(104.0, 0.0)
		var st := _label("", 12, R.MUTED, 500, false, HORIZONTAL_ALIGNMENT_RIGHT)
		line.add_child(nm)
		line.add_child(st)
		var bar := PanelContainer.new()
		bar.add_theme_stylebox_override("panel", _sb(R.AXIS, 4, Color.TRANSPARENT, 0, 0, 0))
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.custom_minimum_size = Vector2(0.0, 5.0)
		bar.clip_contents = true
		var fill := PanelContainer.new()
		fill.add_theme_stylebox_override("panel", _sb(R.GREEN, 4, Color.TRANSPARENT, 0, 0, 0))
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(fill)
		var sh := PanelContainer.new()
		sh.add_theme_stylebox_override("panel", _sb(R.ICE, 4, Color.TRANSPARENT, 0, 0, 0))
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sh.visible = false
		sh.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		bar.add_child(sh)
		row_box.add_child(line)
		row_box.add_child(bar)
		left.add_child(row_box)
		_intel_rows.append({"name": nm, "stats": st, "bar": bar, "fill": fill, "shield": sh})
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 2)
	right.custom_minimum_size = Vector2(252.0, 0.0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat.add_child(right)
	var head := _hbox(6)
	head.add_child(_label("关键战报 · 最近 %d 条" % LOG_LINES, 12, R.MUTED, 700))
	_intel_total = _label("", 12, R.CYAN.darkened(0.2), 700, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_intel_total.size_flags_horizontal = Control.SIZE_SHRINK_END
	head.add_child(_intel_total)
	right.add_child(head)
	for i: int in LOG_LINES:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _sb(R.SURFACE_ALT, 6, Color.TRANSPARENT, 0, 2, 6))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.clip_contents = true
		var l := _label("", 12, R.TEXT, 500)
		l.clip_text = true
		p.add_child(l)
		right.add_child(p)
		_log_rows.append({"panel": p, "lbl": l})

func _refresh_prep() -> void:
	var boss: Dictionary = _boss_def()
	var sb: int = 0
	for s: Dictionary in boss.get("skills", []):
		sb = maxi(sb, int(s.get("shield_break", 0)))
	var cols: Array[String] = []
	for c: int in boss.get("danger_cols", []):
		cols.append("C%d" % (int(c) + 1))
	_boss_name.text = _fullwidth(str(boss.get("name", "首领")))
	_boss_meta.text = _fullwidth("生命 %d · 破招盾 %d 格\n危险冻结列：%s" % [int(float(boss.get("hp", 0.0)) * float(run.boss_hp_mult)), sb, " / ".join(cols) if not cols.is_empty() else "无"])
	_sync_cta()

func _sync_cta() -> void:
	if _cta == null:
		return
	if not net.is_multiplayer() or net.mode == Net.Mode.HOST:
		_cta.text = "开始团本战斗"
		_cta.disabled = str(run.phase) != "prep"
	else:
		_cta.text = "等待房主开始战斗"
		_cta.disabled = true

func _on_cta_pressed() -> void:
	_hide_tip()
	if net.is_multiplayer():
		_start_lan_combat()
		return
	if str(run.phase) == "prep":
		_start_battle()

# ── 全宽大巴扎式遭遇舞台（R.ENCOUNTER_RECT 1896×298，免滚动）──────────────────
func _build_encounter() -> void:
	_encounter_panel = PanelContainer.new()
	_encounter_panel.position = R.ENCOUNTER_RECT.position
	_encounter_panel.size = R.ENCOUNTER_RECT.size
	_encounter_panel.add_theme_stylebox_override("panel", _sb(R.CARD, 14, R.EDGE, 1, 10, 12))
	_encounter_panel.z_index = 5
	_encounter_panel.visible = false
	add_child(_encounter_panel)

func _encounter_active() -> bool:
	return run != null and net != null and not net.in_lobby and str(run.phase) in ENCOUNTER_PHASES

func _clear_panel(p: Node) -> void:
	for c: Node in p.get_children():
		p.remove_child(c)
		c.queue_free()

func _refresh_encounter() -> void:
	if _encounter_panel == null:
		return
	if not _encounter_active():
		_ev_row = -1
		_encounter_sig = ""
		_enc_status = null
		_encounter_panel.visible = false
		_clear_panel(_encounter_panel)
		return
	if board.backpack_open:
		# 奇遇期自由开合背包：仅临时隐藏（不清进度、不重建），关闭后原样恢复并露出背包抽屉。
		_encounter_panel.visible = false
		return
	var phase: String = str(run.phase)
	var sig: String = ""
	if phase == "personal_event":
		_ev_row = _pick_event_row()
		if net.mode == Net.Mode.SOLO_ALL and _ev_row >= 0 and int(run.selected_row) != _ev_row:
			run.selected_row = _ev_row
		var ev: Dictionary = run.personal_events[_ev_row] if _ev_row >= 0 and _ev_row < run.personal_events.size() else {}
		var gold: int = int(run.roster[_ev_row].get("gold", 0)) if _ev_row >= 0 and _ev_row < run.roster.size() else 0
		sig = "%s|%d|%d|%d|%d|%s|%s|%s|%s|%s|%s|%s|%s" % [phase, int(run.node_idx), int(run.selected_row), _ev_row, net.mode, str(ev.get("done", false)), str(ev.get("picked", "")), str(ev.get("sub_kind", "")), str(ev.get("choices", [])), str(ev.get("sub_options", [])), str(ev.get("rerolls_left", 0)), str(ev.get("enchant_id", "")), gold]
	else:
		var d: Dictionary = run.boss_drop
		sig = "%s|%d|%d|%s|%s" % [phase, int(run.node_idx), int(run.selected_row), str(d.get("item_id", "")), str(d.get("tier", 0))]
	if _ev_row >= 0 and phase == "personal_event":
		sig += str(run.roster[_ev_row].hero_id)
		if run.personal_events[_ev_row].get("sub_kind") == "trainer":
			sig += str(run.row_items(_ev_row))
	if sig != _encounter_sig:
		_encounter_sig = sig
		_build_encounter_content()
	_encounter_panel.visible = true

## 个人奇遇当前行：单人全控优先当前选中行，否则回落到首个未完成行。
func _pick_event_row() -> int:
	if net.mode == Net.Mode.SOLO_ALL:
		var cur: int = clampi(int(run.selected_row), 0, D.ROWS - 1)
		if cur < run.personal_events.size() and not bool(run.personal_events[cur].get("done", false)):
			return cur
	else:
		var mine: int = net.my_row()
		if mine >= 0 and mine < run.personal_events.size():
			return mine
	for r: int in D.ROWS:
		if r < run.personal_events.size() and not bool(run.personal_events[r].get("done", false)):
			return r
	return -1

func _build_encounter_content() -> void:
	_enc_status = null
	_clear_panel(_encounter_panel)
	var hb := _hbox(8)
	hb.theme = _make_theme()
	_encounter_panel.add_child(hb)
	if str(run.phase) == "personal_event":
		_build_event_side(hb, _ev_row)
		_build_event_main(hb, _ev_row)
	else:
		_build_drop_side(hb)
		_build_drop_main(hb)

# ── 遭遇舞台左栏（固定 224px）────────────────────────────────────────────────
func _enc_left(parent: Node) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(R.SURFACE_ALT, 12, R.EDGE, 1, 8, 10))
	p.custom_minimum_size = Vector2(224.0, 0.0)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	return v

func _enc_top(parent: Node, title: String, color: Color = R.TEXT) -> HBoxContainer:
	var h := _hbox(8)
	h.custom_minimum_size = Vector2(0.0, 34.0)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(h)
	h.add_child(_label(title, 18, color, 700))
	return h

func _enc_action(parent: Node, text_val: String, kind: String, cb: Callable, enabled: bool = true) -> Button:
	var b := _btn(text_val, kind, 34.0)
	b.add_theme_font_size_override("font_size", 14)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.disabled = not enabled
	if cb.is_valid():
		b.pressed.connect(cb)
	parent.add_child(b)
	return b

## 卖卡落点（PanelContainer：mouse_filter IGNORE，拖放命中由 board.sell_drop_rect 接管）。
func _sell_drop(h: float = 38.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color("#FEF2F2"), 10, Color("#F0A5B0"), 1, 4))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(0.0, h)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(_label("拖此遗忘 · 返还 50％", 14, R.RED, 700, false, HORIZONTAL_ALIGNMENT_CENTER))
	return p

func _add_enc_status(parent: Node) -> void:
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(sp)
	_enc_status = _label(_status_txt, 16, R.RED if _status_err else R.TEXT, 700, true)
	parent.add_child(_enc_status)

func _build_event_side(box: Node, row: int) -> void:
	var v := _enc_left(box)
	if row < 0 or row >= D.ROWS or row >= run.roster.size():
		v.add_child(_label("本轮奇遇已全部完成", 15, R.MUTED, 700, true))
		return
	var info: Dictionary = run.roster[row]
	v.add_child(_label("个人奇遇 · %d号 %s" % [row + 1, _hero_name(row)], 16, R.TEXT, 700))
	v.add_child(_label("Lv.%d · %d金" % [int(info.get("level", 1)), int(info.get("gold", 0))], 14, R.GOLD, 700))
	var solo_all: bool = net.mode == Net.Mode.SOLO_ALL
	if solo_all:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(grid)
		for r: int in D.ROWS:
			var done: bool = r < run.personal_events.size() and bool(run.personal_events[r].get("done", false))
			var b := _btn("%d号%s" % [r + 1, "✓" if done else ""], "primary" if (r == row and not done) else "ghost", 28.0)
			b.add_theme_font_size_override("font_size", 13)
			b.disabled = done
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(_on_event_tab.bind(r))
			grid.add_child(b)
	else:
		v.add_child(_label("我操控的角色" if _row_controllable(row) else "等待其他真人队员…", 12, R.CYAN.darkened(0.25), 600, true))
	_add_enc_status(v)

func _build_event_main(box: Node, row: int) -> void:
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(right)
	if row < 0 or row >= run.personal_events.size():
		right.add_child(_label("本轮奇遇已全部完成", 17, R.MUTED, 700, true))
		return
	var ev: Dictionary = run.personal_events[row]
	if bool(ev.get("done", false)):
		right.add_child(_label("本轮奇遇已完成：%s" % str(ev.get("result_text", "")), 18, R.CYAN.darkened(0.25), 700, true))
		return
	match str(ev.get("sub_kind", "")):
		"shop_visit":
			_enc_shop(right, ev, row)
		"trainer", "skill_trainer":
			_enc_trainer(right, ev, row)
		"altar_enchant":
			_enc_altar(right, ev, row)
		"blacksmith":
			_enc_blacksmith(right, ev, row)
		"cross_class":
			_enc_cross(right, ev, row)
		_:
			_enc_choices(right, ev, row)

## 类别语义色：商店晴蓝 / 导师紫 / 附魔祭坛橙 / 锻造金 / 永久微加成绿 / 经典奇遇青。
func _choice_style(id: String) -> Array:
	match id:
		"shop_role", "shop_support", "shop_heavy", "shop_cross", "shop_high":
			return [R.CYAN, "商店"]
		"trainer_offense", "trainer_defense", "trainer_tempo", "skill_trainer", "class_mentor":
			return [R.VIOLET, "导师"]
		"altar_enchant":
			return [R.BURN, "附魔祭坛"]
		"blacksmith":
			return [R.GOLD, "锻造升阶"]
		"event_forge_buff", "event_apothecary", "raid_supply", "event_war_horn", "event_field_medic":
			return [R.GREEN, "永久加成"]
		"event_relic_vault":
			return [R.GOLD, "秘宝奇遇"]
		"event_tactical_drill":
			return [Color("#0891B2"), "战术奇遇"]
	return [Color("#0891B2"), "经典奇遇"]

func _enc_choices(right: Node, ev: Dictionary, row: int) -> void:
	var h := _hbox(10)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(h)
	for id_v: Variant in ev.get("choices", []):
		var id: String = str(id_v)
		var def: Dictionary = D.PERSONAL_EVENTS.get(id, {})
		var st: Array = _choice_style(id)
		var card := BigCard.new()
		card.title = str(def.get("name", id))
		card.tag = str(st[1])
		card.accent = st[0]
		card.body = str(def.get("desc", ""))
		card.hint = "单击选择"
		card.custom_minimum_size = Vector2(0.0, 238.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(card)
		card.clicked.connect(func() -> void: _dispatch_action({"type": "personal_event", "row": row, "event_id": id}))

## 统一悬停入口：鼠标移入卡片显示悬浮窗，移出即隐藏；带 right_clicked 信号的卡片右键打开大号检视。
func _tip(target: Control, info: Dictionary) -> void:
	target.mouse_entered.connect(func() -> void:
		if (board != null and not board.dragging.is_empty()) or _tooltip.is_inspect_open():
			return
		_tooltip.show_info(info, target.get_global_rect(), run, run.sim))
	target.mouse_exited.connect(_tooltip.hide_tooltip)
	if target.has_signal("right_clicked"):
		target.connect("right_clicked", func() -> void: _on_inspect(info))

## 构造统一扁平卡片（尺寸对齐下方 4×8）。
func _mk_slot(offer: Dictionary, price: int, up: bool, afford: bool, can: bool) -> ShopSlot:
	var s := ShopSlot.new()
	s.focus_mode = Control.FOCUS_NONE
	s.offer = offer
	s.shop_price = price
	s.can_upgrade = up
	s.can_afford = afford
	s.disabled = not can
	var def: Dictionary = D.ITEMS.get(str(offer.get("item_id", "")), {})
	s.custom_minimum_size = SLOT_SIZES[clampi(int(def.get("size", 1)), 1, 3)]
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s

## 横向货架：卡片总宽超出可用宽度时统一等比缩小，保持扁平比例且绝不溢出。
func _shelf(parent: Node, children: Array[Control], max_w: float = 1640.0) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(hb)
	if children.is_empty():
		return hb
	var total: float = 0.0
	for c: Control in children:
		total += c.custom_minimum_size.x
	var gaps: float = 8.0 * float(children.size() - 1)
	var k: float = minf(1.0, (max_w - gaps) / maxf(1.0, total))
	for c: Control in children:
		c.custom_minimum_size *= k
		hb.add_child(c)
	return hb

func _enc_shop(right: Node, ev: Dictionary, row: int) -> void:
	var cost: int = int(ev.get("reroll_cost", D.REROLL_COST))
	var left: int = int(ev.get("rerolls_left", 0))
	var gold: int = int(run.roster[row].get("gold", 0))
	var can: bool = _row_controllable(row)
	var shop_name: String = str(D.PERSONAL_EVENTS.get(str(ev.get("shop_kind", "")), {}).get("name", "商店"))
	var head := _enc_top(right, shop_name)
	_enc_action(head, "刷新 %d金（剩 %d 次）" % [cost, left], "ghost", func() -> void: _dispatch_action({"type": "reroll_event_shop", "row": row}), can and left > 0 and gold >= cost)
	_enc_action(head, "离开商店", "primary", func() -> void: _dispatch_action({"type": "leave_personal_event", "row": row}), can)
	var opts: Array = ev.get("sub_options", [])
	var slots: Array[Control] = []
	for i: int in opts.size():
		var o: Dictionary = opts[i]
		var id: String = str(o.get("item_id", ""))
		if not D.ITEMS.has(id):
			continue
		var price: int = run.offer_price(o, row)
		var s := _mk_slot(o, price, run.can_upgrade_offer(row, o), gold >= price, can)
		s.double_clicked.connect(func() -> void: _dispatch_action({"type": "buy_event_offer", "row": row, "offer": i}))
		s.drag_enabled = can
		s.drag_started.connect(func(_c: Control) -> void: _drag_event_offer(row, i))
		_tip(s, {"kind": "offer", "item_id": id, "tier": int(o.get("tier", 0)), "price": price, "upgrade": s.can_upgrade})
		slots.append(s)
	_shelf(right, slots)
	if slots.is_empty():
		right.add_child(_label("货架已空 · 可刷新或离开商店", 14, R.MUTED, 600, true))

func _drag_event_offer(row: int, idx: int) -> void:
	if not _row_controllable(row) or row < 0 or row >= run.personal_events.size():
		return
	_hide_tip()
	var opts: Array = run.personal_events[row].get("sub_options", [])
	var o: Dictionary = opts[idx] if idx >= 0 and idx < opts.size() else {}
	var id: String = str(o.get("item_id", ""))
	if not D.ITEMS.has(id):
		return
	if int(run.roster[row].get("gold", 0)) < run.offer_price(o, row):
		_status("金币不足，无法拖拽研习该技能", true)
		return
	board.begin_external_drag({"source": "event_shop_offer", "kind": "event_shop_offer", "row": row, "offer_idx": idx, "owner_row": row, "item_id": id, "tier": int(o.get("tier", 0)), "size": clampi(int(D.ITEMS[id].get("size", 1)), 1, 3)})

func _enc_trainer(right: Node, ev: Dictionary, row: int) -> void:
	var tid: String = str(ev.get("trainer_id", ""))
	var tdef: Dictionary = D.TRAINERS.get(tid, {})
	var tags: Array = tdef.get("tags", [])
	var tag: String = "、".join(tags) if not tags.is_empty() else "全机制族"
	var title: String = str(tdef.get("name", D.PERSONAL_EVENTS.get(tid, {}).get("name", "天赋导师")))
	var cost: int = int(ev.get("reroll_cost", D.REROLL_COST))
	var left: int = int(ev.get("rerolls_left", 0))
	var gold: int = int(run.roster[row].get("gold", 0))
	var can: bool = _row_controllable(row)
	var head := _enc_top(right, "%s · %s" % [title, tag])
	_enc_action(head, "重掷 %d金（剩 %d 次）" % [cost, left], "ghost", func() -> void: _dispatch_action({"type": "reroll_event_trainer", "row": row}), can and left > 0 and gold >= cost)
	_enc_action(head, "离开导师", "primary", func() -> void: _dispatch_action({"type": "leave_personal_event", "row": row}), can)
	var h := _hbox(8)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(h)
	for o_v: Variant in ev.get("sub_options", []):
		var o: Dictionary = o_v
		var sid: String = str(o.get("id", ""))
		var def: Dictionary = D.SKILLS.get(sid, {})
		if def.is_empty():
			continue
		var cur: int = int(o.get("tier", 0))
		var up: bool = bool(o.get("upgrade", false))
		var show: int = clampi(int(o.get("next_tier", cur + 1)) if up else cur, 0, 3)
		var card := BigCard.new()
		card.title = str(def.get("name", sid))
		card.tag = "%s阶 · %s" % [D.TIER_NAMES[show], str(TAG_NAMES.get(str(def.get("tag", "")), "通用"))]
		card.body = D.format_skill_desc(sid, show)
		card.accent = D.TIER_COLORS[show]
		card.edge = D.TIER_COLORS[show]
		card.edge_w = 3.0
		if up:
			card.badge = "▲ 升阶 %s→%s" % [D.TIER_NAMES[cur], D.TIER_NAMES[mini(cur + 1, 3)]]
			card.badge_col = R.BUFF_RING
		card.hint = "单击升阶（免费）" if up else "单击习得（免费）"
		if sid in ["skill_caster_inferno", "skill_caster_arcane_echo", "skill_steel_honing", "skill_snowstorm", "skill_melee_bloodlust", "skill_melee_parry_stance"]:
			var category := "SPELL" if sid.begins_with("skill_caster_") else "WEAPON"
			var count := 0
			for it in run.row_items(row):
				var item: Dictionary = D.ITEMS[it.item_id]
				if item.category != category: continue
				if sid == "skill_caster_inferno" and not E.item_has_native_dmg(it.item_id): continue
				if sid == "skill_caster_arcane_echo" and item.trigger_mode != "CD": continue
				count += 1
			card.hint += " · 当前装备匹配 %d 件" % count
		card.enabled = can
		card.custom_minimum_size = Vector2(0.0, 232.0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if not can:
			card.modulate = Color(1, 1, 1, 0.6)
		h.add_child(card)
		card.clicked.connect(func() -> void: _dispatch_action({"type": "personal_sub", "row": row, "pick": sid}))
		_tip(card, {"kind": "trainer_talent", "skill_id": sid, "row": row, "tier": show})

func _enc_altar(right: Node, ev: Dictionary, row: int) -> void:
	var en: Dictionary = D.ENCHANTS.get(str(ev.get("enchant_id", "")), {})
	var ec: Color = en.get("color", R.TEXT)
	var can: bool = _row_controllable(row)
	var head := _enc_top(right, "%s · 【%s】" % [str(en.get("altar", "附魔祭坛")), str(en.get("name", ""))], ec.darkened(0.15))
	_enc_action(head, "跳过离开", "ghost", func() -> void: _dispatch_action({"type": "leave_personal_event", "row": row}), can)
	right.add_child(_label(str(en.get("desc", "")), 13, ec.darkened(0.25), 600, true))
	var slots: Array[Control] = []
	for uid_v: Variant in ev.get("sub_options", []):
		var uid: int = int(uid_v)
		var it: Dictionary = run.find_item(uid)
		if it.is_empty():
			continue
		var s := _mk_slot(it, -1, false, true, can)
		if str(it.get("enchant", "")) != "":
			s.note = "将替换旧附魔"
			s.note_col = R.RED
		s.single_clicked.connect(func() -> void: _dispatch_action({"type": "personal_sub", "row": row, "pick": uid}))
		_tip(s, {"kind": "item", "item": it, "uid": uid, "item_id": str(it.get("item_id", "")), "tier": int(it.get("tier", 0))})
		slots.append(s)
	_shelf(right, slots)
	if slots.is_empty():
		right.add_child(_label("没有可附魔的技能", 14, R.MUTED, 600, true))

func _enc_blacksmith(right: Node, ev: Dictionary, row: int) -> void:
	var can: bool = _row_controllable(row)
	var head := _enc_top(right, "技能大师 · 锻造升阶")
	_enc_action(head, "跳过离开", "ghost", func() -> void: _dispatch_action({"type": "leave_personal_event", "row": row}), can)
	right.add_child(_label("点击任意技能免费提升 1 个品阶（已有附魔保留）", 13, R.MUTED, 600, true))
	var slots: Array[Control] = []
	for uid_v: Variant in ev.get("sub_options", []):
		var uid: int = int(uid_v)
		var it: Dictionary = run.find_item(uid)
		if it.is_empty():
			continue
		var tier: int = clampi(int(it.get("tier", 0)), 0, D.Tier.DIAMOND)
		if tier >= D.Tier.DIAMOND:
			continue
		var s := _mk_slot(it, -1, false, true, can)
		s.note = "%s→%s" % [D.TIER_NAMES[tier], D.TIER_NAMES[tier + 1]]
		s.note_col = R.GOLD
		s.single_clicked.connect(func() -> void: _dispatch_action({"type": "personal_sub", "row": row, "pick": uid}))
		_tip(s, {"kind": "item", "item": it, "uid": uid, "item_id": str(it.get("item_id", "")), "tier": tier})
		slots.append(s)
	_shelf(right, slots)
	if slots.is_empty():
		right.add_child(_label("暂无可升阶技能", 14, R.MUTED, 600, true))

func _enc_cross(right: Node, ev: Dictionary, row: int) -> void:
	var can: bool = _row_controllable(row)
	_enc_top(right, "跨职秘传")
	right.add_child(_label("悬停查看详情 · 双击习得 · 拖拽直落下方本角色技能轴或技能书", 13, R.MUTED, 600, true))
	var opts: Array = ev.get("sub_options", [])
	var slots: Array[Control] = []
	for i: int in opts.size():
		var o: Dictionary = opts[i]
		var id: String = str(o.get("item_id", ""))
		if not D.ITEMS.has(id):
			continue
		var t: int = int(o.get("tier", 0))
		var s := _mk_slot({"item_id": id, "tier": t}, -1, false, true, can)
		s.double_clicked.connect(func() -> void: _dispatch_action({"type": "personal_sub", "row": row, "pick": i}))
		s.drag_enabled = can
		s.drag_started.connect(func(_c: Control) -> void: _drag_cross(row, i))
		_tip(s, {"kind": "offer", "item_id": id, "tier": t, "price": 0})
		slots.append(s)
	_shelf(right, slots)
	if slots.is_empty():
		right.add_child(_label("暂无可习得技能", 14, R.MUTED, 600, true))

func _drag_cross(row: int, idx: int) -> void:
	if not _row_controllable(row) or row < 0 or row >= run.personal_events.size():
		return
	_hide_tip()
	var opts: Array = run.personal_events[row].get("sub_options", [])
	var o: Dictionary = opts[idx] if idx >= 0 and idx < opts.size() else {}
	var id: String = str(o.get("item_id", ""))
	if not D.ITEMS.has(id):
		return
	board.begin_external_drag({"source": "event_cross", "row": row, "pick_idx": idx, "owner_row": row, "item_id": id, "tier": int(o.get("tier", 0)), "size": clampi(int(D.ITEMS[id].get("size", 1)), 1, 3)})

# ── 首领单件掉落 ─────────────────────────────────────────────────────────────
func _build_drop_side(box: Node) -> void:
	var v := _enc_left(box)
	var d: Dictionary = run.boss_drop
	v.add_child(_label("首领秘典 · 拖拽分配", 16, R.TEXT, 700))
	v.add_child(_label("点击下方按钮直接发放，或拖拽至任意角色行指定槽位。", 12, R.MUTED, 600, true))
	if net.is_host_or_solo():
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(grid)
		for r: int in D.ROWS:
			var b := _btn("给%d号·%s" % [r + 1, _hero_name(r).left(2)], "primary" if r == int(run.selected_row) else "ghost", 32.0)
			b.add_theme_font_size_override("font_size", 13)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void: _dispatch_action({"type": "boss_drop_assign", "row": r}))
			grid.add_child(b)
		var total: int = int(d.get("sell_gold", 0))
		var each: int = total / D.ROWS
		var rem: int = total % D.ROWS
		var txt: String = ("卖掉平分金币（共 %d 金）\n每人 +%d 金，余 +%d 归房主" % [total, each, rem]) if rem > 0 else ("卖掉平分金币（共 %d 金）\n全员每人 +%d 金" % [total, each])
		var sell := _btn(txt, "gold", 58.0)
		sell.add_theme_font_size_override("font_size", 13)
		sell.clip_text = false
		sell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell.pressed.connect(func() -> void: _dispatch_action({"type": "boss_drop_sell"}))
		v.add_child(sell)
	else:
		v.add_child(_label("等待房主拖拽分配或拆解平分…", 12, R.CYAN.darkened(0.2), 700, true))
	_add_enc_status(v)

func _build_drop_main(box: Node) -> void:
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(right)
	var d: Dictionary = run.boss_drop
	var id: String = str(d.get("item_id", ""))
	var tier: int = int(d.get("tier", 0))
	var def: Dictionary = D.ITEMS.get(id, {})
	_enc_top(right, "首领掉落 · %s" % str(def.get("name", id)), D.TIER_COLORS[clampi(tier, 0, 3)])
	if def.is_empty():
		right.add_child(_label("本轮无首领掉落", 14, R.MUTED, 600, true))
		return
	var host: bool = net.is_host_or_solo()
	var s := _mk_slot({"item_id": id, "tier": tier}, -1, false, true, host)
	s.drag_enabled = host
	s.double_clicked.connect(func() -> void: _dispatch_action({"type": "boss_drop_assign", "row": int(run.selected_row)}))
	s.drag_started.connect(func(_c: Control) -> void: _drag_drop())
	_tip(s, {"kind": "boss_drop", "item_id": id, "tier": tier, "sell_gold": int(d.get("sell_gold", 0))})
	var hb := _shelf(right, [s])
	hb.size_flags_vertical = Control.SIZE_EXPAND_FILL

func _drag_drop() -> void:
	if not net.is_host_or_solo():
		return
	_hide_tip()
	var d: Dictionary = run.boss_drop
	var id: String = str(d.get("item_id", ""))
	if not D.ITEMS.has(id):
		return
	board.begin_external_drag({"source": "boss_drop", "owner_row": int(run.selected_row), "item_id": id, "tier": int(d.get("tier", 0)), "size": clampi(int(D.ITEMS[id].get("size", 1)), 1, 3)})

func _on_event_tab(r: int) -> void:
	if r < 0 or r >= D.ROWS or r >= run.personal_events.size() or bool(run.personal_events[r].get("done", false)):
		return
	run.selected_row = r
	_refresh_all()

# ── 路由 / 联机动作 ───────────────────────────────────────────────────────────
func _row_controllable(row: int) -> bool:
	return net == null or net.can_control_row(row)

func _boss_def() -> Dictionary:
	var idx: int = int(run.current_boss_idx())
	return D.BOSSES[clampi(idx, 0, D.BOSSES.size() - 1)]

func _on_external_drop(payload: Dictionary, to_row: int, to_col: int) -> void:
	var src: String = str(payload.get("source", ""))
	var kind: String = str(payload.get("kind", src))
	if src == "event_cross":
		_dispatch_action({"type": "pick_cross_at", "row": int(payload.get("row", -1)), "pick": int(payload.get("pick_idx", -1)), "to_row": to_row, "to_col": to_col})
	elif kind == "event_shop_offer":
		_dispatch_action({"type": "buy_event_offer_at", "row": int(payload.get("row", -1)), "offer": int(payload.get("offer_idx", -1)), "to_row": to_row, "to_col": to_col})
	elif src == "boss_drop":
		if to_row == -2:
			_dispatch_action({"type": "boss_drop_sell"})
		else:
			var dest: int = to_row if to_row >= 0 else int(run.selected_row)
			_dispatch_action({"type": "boss_drop_at", "to_row": dest, "to_col": to_col})

# ── 战斗面板刷新 ──────────────────────────────────────────────────────────────
func _refresh_combat() -> void:
	var sim: RefCounted = run.sim
	if sim == null:
		return
	var sec: float = maxf(float(sim.time), 0.01)
	var total: int = 0
	for r: int in _intel_rows.size():
		if r >= sim.heroes.size():
			continue
		var row: Dictionary = _intel_rows[r]
		var h: Dictionary = sim.heroes[r]
		var dmg: int = int(h.get("dmg_done", 0))
		total += dmg
		var hc: Color = h.get("theme_color", R.CYAN)
		if hc.get_luminance() > 0.5:
			hc = hc.darkened(0.25)
		_set_label(row["name"], "%d号位 · %s" % [r + 1, str(h.get("name", ""))], hc)
		(row["stats"] as Label).text = "秒伤 %.0f · 伤 %d · 疗 %d · 承 %d" % [float(dmg) / sec, dmg, int(h.get("heal_done", 0)), int(h.get("tank_absorbed", 0))]
		var mx: float = maxf(1.0, float(h.get("max_hp", 1.0)))
		var hp: float = clampf(float(h.get("hp", 0.0)) / mx, 0.0, 1.0)
		var bar: PanelContainer = row["bar"]
		var bw: float = maxf(1.0, bar.size.x)
		var bh: float = maxf(1.0, bar.size.y)
		var fill: PanelContainer = row["fill"]
		fill.add_theme_stylebox_override("panel", _sb(R.GREEN if hp >= 0.35 else R.RED, 4, Color.TRANSPARENT, 0, 0, 0))
		var fw: float = clampf(bw * hp, 0.0, bw)
		fill.position = Vector2.ZERO
		fill.size = Vector2(fw, bh)
		var sh: PanelContainer = row["shield"]
		var sk: float = clampf(float(h.get("shield", 0.0)) / mx, 0.0, 1.0)
		sh.visible = sk > 0.0
		var sw: float = clampf(minf(fw, bw * sk), 0.0, bw)
		sh.position = Vector2(clampf(bw * hp, 0.0, maxf(0.0, bw - sw)), 0.0)
		sh.size = Vector2(sw, bh)
	var links: int = 0
	for h: Dictionary in sim.heroes:
		links += int(h.get("link_triggers", 0))
	_intel_total.text = "%d 伤 · 联动 %d 次" % [total, links]
	_refresh_log()

func _refresh_log() -> void:
	var log: Array = run.sim.combat_log if run.sim != null else []
	_log_drawn = log.size()
	var start: int = maxi(0, log.size() - _log_rows.size())
	for i: int in _log_rows.size():
		var row: Dictionary = _log_rows[i]
		var lbl: Label = row["lbl"]
		var p: PanelContainer = row["panel"]
		var idx: int = start + i
		if idx >= log.size():
			p.visible = false
			continue
		p.visible = true
		var ev: Dictionary = log[idx]
		var typ: String = str(ev.get("event_type", ""))
		var col: Color = LOG_COLORS.get(typ, Color.TRANSPARENT)
		lbl.text = "%05.1f 秒  %s" % [float(ev.get("time", 0.0)), _fullwidth(str(ev.get("summary", "")))]
		p.add_theme_stylebox_override("panel", _sb(Color(col, 0.1) if col.a > 0.0 else R.SURFACE_ALT, 6, Color(col, 0.45) if col.a > 0.0 else R.EDGE, 1, 2, 6))
		lbl.add_theme_color_override("font_color", col.darkened(0.15) if col.a > 0.0 else R.TEXT)

# ── 信号回调 ──────────────────────────────────────────────────────────────────
func _on_state_changed() -> void:
	_refresh_all()

func _on_action_done() -> void:
	_after_phase_change()
	_refresh_all()
	if net.mode == Net.Mode.HOST:
		net.broadcast_snapshot(run.export_snapshot())

func _on_hero_selected(_row: int) -> void:
	_refresh_all()

func _on_hover_changed(info: Dictionary) -> void:
	if (board != null and not board.dragging.is_empty()) or _tooltip.is_inspect_open():
		_tooltip.hide_tooltip()
		return
	if info.is_empty():
		_tooltip.hide_tooltip()
		return
	_tooltip.show_info(info, info.get("rect", Rect2()), run, run.sim)

## 全局右键检视入口（棋盘/首领盘与所有商店/奇遇/掉落/祭坛/锻造/导师卡共用）。
func _on_inspect(info: Dictionary) -> void:
	_audio.play_sfx("panel")
	_tooltip.hide_tooltip()
	_tooltip.show_inspect(info, run, run.sim)

func _on_tactic_clicked(uid: int, rect: Rect2) -> void:
	_tooltip.hide_tooltip()
	_tooltip.show_condition_picker(uid, run.find_item(uid), rect, _on_tactic_cond_picked)

func _on_tactic_cond_picked(uid: int, cond: String) -> void:
	_dispatch_action({"type": "cond", "uid": uid, "cond": cond})

## 右键快捷：场上道具 → 收入背包；背包道具 → 放回所属英雄行。
func _on_bag_quick(uid: int, to_bag: bool) -> void:
	if to_bag:
		_dispatch_action({"type": "move", "uid": uid, "to_row": -1, "to_col": 0, "to_bag": true})
		return
	var it: Dictionary = run.find_item(uid)
	var owner: int = int(it.get("owner_row", -1))
	var cols: Array[int] = run.unlocked_cols()
	if owner >= 0 and not cols.is_empty():
		_dispatch_action({"type": "move", "uid": uid, "to_row": owner, "to_col": cols[0]})

func _on_sell_requested(uid: int) -> void:
	_dispatch_action({"type": "sell", "uid": uid})

## 拖拽移动请求：跨行互赠需二次确认并消耗每幕次数。
func _on_move_requested(uid: int, to_row: int, to_col: int) -> void:
	if run.is_gift_move(uid, to_row):
		if int(run.gifts_left) <= 0:
			_status(run.GIFT_LIMIT_MSG, true)
			return
		_hide_tip()
		var it: Dictionary = run.find_item(uid)
		var owner_row: int = int(it.get("owner_row", -1))
		var to_hero: String = str(D.HEROES.get(str(run.roster[to_row].get("hero_id", "")), {}).get("name", "英雄"))
		modals.show_gift_confirm(uid, str(D.ITEMS[str(it.get("item_id", ""))].get("name", "")), owner_row, to_row, to_col, to_hero, int(run.gifts_left), run.ACT_GIFTS)
		return
	_dispatch_action({"type": "move", "uid": uid, "to_row": to_row, "to_col": to_col})

func _on_gift_confirmed(uid: int, to_row: int, to_col: int) -> void:
	_dispatch_action({"type": "move", "uid": uid, "to_row": to_row, "to_col": to_col})

func _on_gift_cancelled() -> void:
	_status("已取消战术传授", false)
	modals.sync_modal(run, net)

# ── 动作路由（单机直接执行 / 联机房主权威）────────────────────────────────────
func _dispatch_action(action: Dictionary) -> void:
	_hide_tip()
	if net.mode == Net.Mode.CLIENT:
		net.send_action(action)
		return
	_exec_action(net.local_peer_id, action)

func _exec_action(peer_id: int, action: Dictionary) -> void:
	_hide_tip()
	var kind: String = str(action.get("type", ""))
	var merged_before: int = int(run.last_merged_uid)
	var ok: bool = false
	var msg: String = ""
	# 保留点击时的事件引用，最后一人结算后事件表会立即换成下一轮。
	var event_row: int = int(action.get("row", -1))
	var event: Dictionary = run.personal_events[event_row] if event_row >= 0 and event_row < run.personal_events.size() else {}
	if net.mode == Net.Mode.SOLO_ALL and run.phase == "personal_event" and action.has("row") and event_row != _ev_row:
		return
	match kind:
		"sell":
			var uid: int = int(action.get("uid", -1))
			var it: Dictionary = run.find_item(uid)
			if not it.is_empty():
				if _can_act_row(peer_id, int(it.get("owner_row", -1))):
					var id2: String = str(it.get("item_id", ""))
					ok = run.sell_item(uid)
					msg = ("已遗忘「%s」" % str(D.ITEMS[id2].get("name", ""))) if ok else (str(run.status_msg) if str(run.status_msg) != "" else "核心技能不可遗忘")
				else:
					msg = "该行不由你操控"
		"move":
			var uid2: int = int(action.get("uid", -1))
			var to_row: int = int(action.get("to_row", -1))
			var it2: Dictionary = run.find_item(uid2)
			var owner: int = int(it2.get("owner_row", it2.get("row", -1))) if not it2.is_empty() else -1
			var perm: bool = _can_act_row(peer_id, owner) or (not it2.is_empty() and _can_act_row(peer_id, to_row))
			if perm:
				ok = run.move_item(uid2, to_row, int(action.get("to_col", 0)))
				if ok and bool(action.get("to_bag", false)):
					board.toggle_backpack(1)
				elif not ok:
					msg = str(run.status_msg) if str(run.status_msg) != "" else "无法移动到该位置"
			else:
				msg = "该行不由你操控"
		"swap":
			var r1: int = int(action.get("r1", -1))
			var r2: int = int(action.get("r2", -1))
			if _can_act_row(peer_id, r1) or _can_act_row(peer_id, r2):
				ok = run.swap_rows(r1, r2)
		"cond":
			var uid3: int = int(action.get("uid", -1))
			var it3: Dictionary = run.find_item(uid3)
			ok = not it3.is_empty() and _can_act_row(peer_id, int(it3.get("owner_row", it3.get("row", -1)))) and run.set_item_condition(uid3, str(action.get("cond", "")))
			msg = "已切换触发条件" if ok else "无法切换触发条件"
		"personal_event", "personal_sub":
			if _can_act_row(peer_id, event_row):
				if kind == "personal_event":
					ok = run.choose_personal_event(event_row, str(action.get("event_id", "")))
				else:
					ok = run.choose_personal_sub(event_row, action.get("pick"))
				if ok:
					msg = _done_msg(event_row, event)
					_after_phase_change()
		"personal_auto_rest":
			if net.mode == Net.Mode.SOLO_ALL and run.phase == "personal_event":
				AI.auto_handle_personal_events(run, range(D.ROWS))
				msg = "上一轮剩余奇遇已由 AI 处理"
				_after_phase_change()
				ok = true
		"boss_drop_assign":
			var tr: int = int(action.get("row", -1))
			if net.is_host_or_solo() and peer_id == net.local_peer_id:
				var drop_id: String = str(run.boss_drop.get("item_id", ""))
				ok = run.assign_boss_drop(tr)
				if ok:
					var dname: String = str(D.ITEMS.get(drop_id, {}).get("name", drop_id))
					msg = "已发放「%s」给 %d号位%s" % [dname, tr + 1, "（已收入技能书）" if bool(run.last_overflowed) else ""]
					if int(run.last_merged_uid) >= 0:
						board.flash_item(int(run.last_merged_uid))
					if bool(run.last_overflowed):
						board.toggle_backpack(1)
					_after_phase_change()
				else:
					msg = str(run.status_msg) if str(run.status_msg) != "" else "目标行与技能书均已满，无法发放"
		"boss_drop_sell":
			if net.is_host_or_solo() and peer_id == net.local_peer_id:
				ok = run.sell_boss_drop(net.my_row() if net.mode == Net.Mode.HOST else 0)
				if ok:
					msg = "已拆解首领秘典并平分金币"
					_after_phase_change()
		"boss_drop_at":
			if net.is_host_or_solo() and peer_id == net.local_peer_id:
				var tr2: int = int(action.get("to_row", -1))
				var tc2: int = int(action.get("to_col", 0))
				var drop_id2: String = str(run.boss_drop.get("item_id", ""))
				ok = run.assign_boss_drop_at(tr2, tc2)
				if ok:
					msg = "已分配首领秘典「%s」" % str(D.ITEMS.get(drop_id2, {}).get("name", drop_id2))
					if int(run.last_merged_uid) >= 0:
						board.flash_item(int(run.last_merged_uid))
					if bool(run.last_overflowed):
						board.toggle_backpack(1)
					_after_phase_change()
				else:
					msg = str(run.status_msg) if str(run.status_msg) != "" else "无法分配到该位置"
		"pick_cross_at":
			var cr: int = int(action.get("row", -1))
			var cp: int = int(action.get("pick", -1))
			if _can_act_row(peer_id, cr):
				var cid: String = ""
				if cr >= 0 and cr < run.personal_events.size():
					var copts: Array = run.personal_events[cr].get("sub_options", [])
					if cp >= 0 and cp < copts.size():
						cid = str(copts[cp].get("item_id", ""))
				ok = run.pick_cross_class_at(cr, cp, int(action.get("to_row", -1)), int(action.get("to_col", 0)))
				if ok:
					msg = _done_msg(cr, event)
					if msg == "" and cid != "":
						msg = "已习得跨职技能「%s」" % str(D.ITEMS.get(cid, {}).get("name", cid))
					if int(run.last_merged_uid) >= 0:
						board.flash_item(int(run.last_merged_uid))
					if bool(run.last_overflowed):
						board.toggle_backpack(1)
				else:
					msg = str(run.status_msg) if str(run.status_msg) != "" else "无法习得：请拖到本角色技能轴或技能书"
				_after_phase_change()
			else:
				msg = "该行不由你操控"
		"buy_event_offer", "buy_event_offer_at":
			var index: int = int(action.get("offer", -1))
			var options: Array = event.get("sub_options", [])
			if not _can_act_row(peer_id, event_row):
				msg = "该行不由你操控"
			elif index >= 0 and index < options.size() and event.get("sub_kind") == "shop_visit":
				var id: String = options[index].get("item_id", "")
				if id.is_empty(): return
				if kind == "buy_event_offer":
					ok = run.buy_event_offer(event_row, index)
				else:
					ok = run.buy_event_offer_at(event_row, index, int(action.get("to_row", -1)), int(action.get("to_col", 0)))
				if ok:
					msg = "%s：已研习「%s」" % [_hero_tag(event_row), D.ITEMS[id].name]
					if run.last_merged_uid >= 0: board.flash_item(run.last_merged_uid)
					if run.last_overflowed: board.toggle_backpack(1)
				else:
					msg = run.status_msg if run.status_msg != "" else "金币不足或没有可用位置"
		"reroll_event_shop":
			var rr_row: int = int(action.get("row", -1))
			if _can_act_row(peer_id, rr_row):
				var rev: Dictionary = event
				var rcost: int = int(rev.get("reroll_cost", D.REROLL_COST))
				ok = run.reroll_event_shop(rr_row)
				msg = ("已刷新「%s」货架" % str(D.PERSONAL_EVENTS.get(str(rev.get("shop_kind", "")), {}).get("name", "商店"))) if ok else ("刷新次数已用完，或金币不足（需 %d 金）" % rcost)
			else:
				msg = "该行不由你操控"
		"reroll_event_trainer":
			var rt_row: int = int(action.get("row", -1))
			if _can_act_row(peer_id, rt_row):
				var rev2: Dictionary = event
				var tid2: String = str(rev2.get("trainer_id", ""))
				var tname: String = str(D.TRAINERS.get(tid2, {}).get("name", D.PERSONAL_EVENTS.get(tid2, {}).get("name", "导师")))
				ok = run.reroll_event_trainer(rt_row)
				msg = ("已重掷「%s」候选" % tname) if ok else "重掷次数已用完，或金币不足"
			else:
				msg = "该行不由你操控"
		"leave_personal_event":
			var lr: int = int(action.get("row", -1))
			if _can_act_row(peer_id, lr):
				ok = run.leave_personal_event(lr)
				if ok:
					msg = _done_msg(lr, event)
					_after_phase_change()
				else:
					msg = "无法离开当前奇遇"
			else:
				msg = "该行不由你操控"
	if not ok and msg == "":
		return
	if ok:
		_action_sfx(kind, action, merged_before)
	_status(msg, not ok)
	_refresh_all()
	if net.is_host_or_solo():
		net.broadcast_snapshot(run.export_snapshot())

## 有效操作 → SFX：同阶合升统一 upgrade；购买/出售/卖掉落 coin；刷新 reroll；祭坛 enchant；其他 click/drop。
func _action_sfx(kind: String, action: Dictionary, merged_before: int) -> void:
	var merged: int = int(run.last_merged_uid)
	if merged >= 0 and merged != merged_before:
		_play_sfx("upgrade")
		return
	match kind:
		"sell", "buy_event_offer", "buy_event_offer_at", "boss_drop_sell":
			_play_sfx("coin")
		"reroll_event_shop", "reroll_event_trainer":
			_play_sfx("reroll")
		"pick_cross_at":
			_play_sfx("upgrade")
		"boss_drop_assign", "boss_drop_at", "swap":
			_play_sfx("drop")
		"personal_sub":
			var row: int = int(action.get("row", -1))
			var sk: String = str(run.personal_events[row].get("sub_kind", "")) if row >= 0 and row < run.personal_events.size() else ""
			if sk == "altar_enchant":
				_play_sfx("enchant")
			elif sk in ["trainer", "skill_trainer", "blacksmith", "cross_class"]:
				_play_sfx("upgrade")
			else:
				_play_sfx("click")
		"personal_event":
			_play_sfx("click")

func _hero_name(row: int) -> String:
	return D.HEROES[run.roster[row].hero_id].name

func _hero_tag(row: int) -> String:
	return "%d号%s" % [row + 1, _hero_name(row).left(2)]

func _done_msg(row: int, event: Dictionary) -> String:
	var result: String = event.get("result_text", "")
	return "" if result == "" else "%s：%s" % [_hero_tag(row), result]

func _can_act_row(peer_id: int, row: int) -> bool:
	if net.mode == Net.Mode.SOLO_ALL:
		return true
	if row < 0 or row >= net.seats.size():
		return false
	var s: Dictionary = net.seats[row]
	return not bool(s.get("is_ai", false)) and int(s.get("peer_id", 0)) == peer_id

func _on_action_received(peer_id: int, action: Dictionary) -> void:
	_exec_action(peer_id, action)

# ── 单人 / 局域网开局与 AI 自动成长 ────────────────────────────────────────────
func _on_solo_chosen(full_control: bool, picked_row: int) -> void:
	_play_sfx("click")
	_picked_row = clampi(picked_row, 0, D.ROWS - 1)
	_has_active_run = true
	net.start_solo(full_control, _picked_row)
	net.in_lobby = false
	_ev_row = -1
	_encounter_sig = ""
	run.new_run(-1)
	run.selected_row = _picked_row
	_after_phase_change()
	_reset_battle_state()
	_status("", false)
	_sync_bgm()
	_refresh_all()

func _on_lan_host(port: int, player_name: String, picked_row: int) -> void:
	_play_sfx("click")
	_picked_row = clampi(picked_row, 0, D.ROWS - 1)
	if net.host_lan(port, player_name, _picked_row) == OK:
		_status("房间已创建 · 端口 %d" % port, false)
	_refresh_all()

func _on_lan_join(ip: String, port: int, player_name: String) -> void:
	_play_sfx("click")
	if net.join_lan(ip, port, player_name) == OK:
		_status("正在连接 %s:%d …" % [ip, port], false)
	_refresh_all()

func _on_lan_disconnect() -> void:
	net.disconnect_net()
	net.in_lobby = true
	_status("已断开联机，返回主界面", false)
	_sync_bgm()
	_refresh_all()

func _on_lan_start() -> void:
	_play_sfx("click")
	var fresh: bool = not _has_active_run
	_has_active_run = true
	if fresh:
		run.new_run(-1)
		run.selected_row = clampi(net.my_row(), 0, D.ROWS - 1)
	var phase: String = str(run.phase)
	if phase == "personal_event":
		net.in_lobby = false
		_after_phase_change()
		net.broadcast_lobby()
		net.broadcast_snapshot(run.export_snapshot())
		_sync_bgm()
		_refresh_all()
	elif phase == "prep":
		net.in_lobby = false
		net.broadcast_lobby()
		_start_lan_combat()
	else:
		net.in_lobby = false
		net.broadcast_lobby()
		net.broadcast_snapshot(run.export_snapshot())
		_sync_bgm()
		_refresh_all()

func _on_lobby_updated() -> void:
	_refresh_all()

func _on_state_synced(snap: Dictionary) -> void:
	if net.mode == Net.Mode.CLIENT:
		run.import_snapshot(snap)
		if str(run.phase) != "combat":
			_fight_launched = false
			_reset_battle_state()
		_encounter_sig = ""
		_refresh_all()

func _on_combat_started(seed_val: int, snap: Dictionary) -> void:
	net.in_lobby = false
	run.import_snapshot(snap)
	_fight_launched = false
	run.start_battle(seed_val)
	_fight_launched = true
	_phase_before_battle = "prep"
	speed = 1
	paused = false
	_play_sfx("battle_start")
	_sync_bgm()
	_refresh_all()
	net.broadcast_speed(speed, paused)

func _start_lan_combat() -> void:
	if net.mode == Net.Mode.CLIENT or str(run.phase) != "prep":
		return
	_broadcast_lan_combat()

func _broadcast_lan_combat() -> void:
	var rows: Array[int] = net.ai_rows()
	if not rows.is_empty():
		AI.run_prep_for_ai(run, rows)
		run.sync_preview_sim()
	_fight_launched = false
	var seed_val: int = run.rng.randi()
	net.broadcast_start_combat(seed_val, run.export_snapshot())

func _start_battle() -> void:
	if str(run.phase) != "prep":
		return
	var rows: Array[int] = net.ai_rows()
	if not rows.is_empty():
		AI.run_prep_for_ai(run, rows)
		run.sync_preview_sim()
	var seed_val: int = run.rng.randi()
	run.combat_seed = seed_val
	_fight_launched = false
	run.start_battle(seed_val)
	_fight_launched = true
	_phase_before_battle = "prep"
	_reset_battle_state()
	_play_sfx("battle_start")
	_sync_bgm()
	_refresh_all()
	if net.is_multiplayer() and net.mode == Net.Mode.HOST:
		net.broadcast_snapshot(run.export_snapshot())
