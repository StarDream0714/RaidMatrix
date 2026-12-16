extends Control
## Raid Matrix 主控：顶部右侧控制条 + 2D 剧场联动 + 右侧上下文抽屉（整备 ↔ 战斗）+ 1–4 人 UU 局域网与 AI 托管。
## 布局统一使用 Theme + 容器自动排版：仅 BAR_RECT（控制条）与 R.RIGHT_RECT（抽屉）两处锚定区域，零手写子控件坐标。

## 商店/奇遇/掉落槽位：统一《大巴扎》1:1 卡面；单击看详情、双击购买、按住拖动直接拖放。
class ShopSlot extends Control:
	signal single_clicked
	signal double_clicked
	signal drag_started(slot: Control)
	var offer: Dictionary = {}
	var shop_price: int = 0
	var can_upgrade: bool = false
	var selected: bool = false
	var can_afford: bool = true
	var disabled: bool = false
	var drag_enabled: bool = false
	var _pressed: bool = false
	var _press_pos: Vector2 = Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _draw() -> void:
		if offer.is_empty():
			R._dash_box(self, Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0)), Color(R.EDGE, 0.9), 2.0)
			R.mid(self, Rect2(Vector2.ZERO, size), "已售罄", 16, R.MUTED, 700)
			return
		R.draw_item_card(self, Rect2(Vector2.ZERO, size), {"item_id": str(offer.item_id), "tier": int(offer.tier)}, {},
			{"shop_price": shop_price, "upgrade_ribbon": can_upgrade, "highlight": selected, "alpha": 1.0 if (can_afford and not disabled) else 0.70})

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			accept_event()
			if mb.pressed:
				if mb.double_click:
					_pressed = false
					if not disabled:
						double_clicked.emit()
					return
				_pressed = true
				_press_pos = mb.position
				single_clicked.emit()
			elif _pressed:
				_pressed = false
		elif ev is InputEventMouseMotion and _pressed:
			if drag_enabled and not offer.is_empty() and not disabled and (ev as InputEventMouseMotion).position.distance_to(_press_pos) >= 10.0:
				_pressed = false
				drag_started.emit(self)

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
const Sfx := preload("res://game/v4_sfx.gd")

const BAR_RECT := Rect2(1188.0, 6.0, 720.0, 32.0)
const SETTINGS_PATH := "user://rm_settings.cfg"
const SLOT_SIZES: Dictionary = {1: Vector2(128.0, 156.0), 2: Vector2(262.0, 156.0), 3: Vector2(396.0, 156.0)}
const SPEED_LABELS: Array[String] = ["暂停", "1×", "2×", "3×"]
const ENCOUNTER_PHASES: Array[String] = ["personal_event", "boss_drop"]
const HERO_SHORT: Array[String] = ["铁壁骑士", "狂战先锋", "星火秘术师", "圣泉牧师"]
const SIZE_NAMES: Dictionary = {1: "小型", 2: "中型", 3: "大型"}
const CAT_NAMES: Dictionary = {"ARMOR": "主动·防御", "WEAPON": "主动·攻击", "SPELL": "主动·法术", "TACTIC": "响应技能", "TOTEM": "被动技能"}
const TARGET_NAMES: Dictionary = {"HATE_TARGET": "仇恨", "ALL_ALLIES": "全队", "FRONT_TWO": "前排", "FRONT": "前排", "ROW_0": "1号位", "ROW_1": "2号位", "ROW_2": "3号位", "ROW_3": "4号位", "ROW_0_AND_1": "1、2号位", "COLUMN_2": "C3列", "COLUMN_3": "C4列", "COLUMN_2_AND_5": "C3、C6列", "BACK": "后排"}
const SKILL_WARN: Array = [["poison", "剧毒 %d 层", "int"], ["burn", "灼烧 %d 层", "int"], ["freeze", "冻结 %.1f 秒", "float"], ["vuln", "易伤 +%d", "int"]]
const LOG_COLORS: Dictionary = {"FATAL_HIT": R.RED, "BREAK": R.GOLD, "BOSS_BROKEN": R.GOLD, "BOSS_ULT": R.BURN, "ENRAGE": R.BURN, "TAUNT": R.CYAN, "DISPEL": R.GREEN}
const FX_SFX: Dictionary = {"beam": "bounce", "pip_break": "boss_break", "boss_exposed": "boss_break"}
const LOG_SFX: Dictionary = {"FATAL_HIT": "shatter", "BOSS_BROKEN": "boss_break"}
const LOG_LINES := 12

@onready var board: Board = $RMBoard
@onready var theater: Theater = $RMTheater
@onready var sfx: Sfx = $V4Sfx

var run: RMRun = null
var net: Net = null
var modals: Modals = null
var speed: int = 1
var paused: bool = false
var acc: float = 0.0
var _log_seen: int = 0
var _hud_t: float = 0.0
var _locked_uid: int = -1
var _picked_row: int = 0
var _hover: Dictionary = {"kind": "none", "uid": -1, "relic_id": "", "skill_idx": -1}
var _preview_tier: int = -1
var _locked_offer: int = -1
var _status_txt: String = ""
var _status_err: bool = false
var _fight_launched: bool = false
var _phase_before_battle: String = ""
var _settings: Dictionary = {"width": 1920, "height": 1080, "fullscreen": false, "volume": 0.8, "muted": false}
var _shelf_top: HBoxContainer = null
var _shelf_bot: HBoxContainer = null
var _shelf_sig: String = ""
var _encounter_panel: PanelContainer = null
var _encounter_sig: String = ""
var _restart_btn: Button = null
var _ev_row: int = -1
var _drag_layer: DragLayer = null

var _bar_nets: Button = null
var _bag_btn: Button = null
var _speed_btns: Array[Button] = []
var _prep: VBoxContainer = null
var _combat: VBoxContainer = null
var _shop_name: Label = null
var _shop_gold: Label = null
var _discount_lbl: Label = null
var _reroll_btn: Button = null
var _shop_slots: Array[ShopSlot] = []
var _sell_panel: PanelContainer = null
var _gift_panel: PanelContainer = null
var _gift_lbl: Label = null
var _detail_head: HFlowContainer = null
var _tag_slot: Label = null
var _tag_cat: Label = null
var _tag_tier: Label = null
var _detail_name: Label = null
var _unlock_btn: Button = null
var _buy_btn: Button = null
var _cd_badge: Label = null
var _desc_lbl: Label = null
var _crit_lbl: Label = null
var _extra_box: PanelContainer = null
var _extra_lbl: Label = null
var _tier_btns: Array[Button] = []
var _gloss_row: HFlowContainer = null
var _gloss_pop: PanelContainer = null
var _gloss_title: Label = null
var _gloss_body: Label = null
var _gloss_holder: Control = null
var _cond_box: VBoxContainer = null
var _cond_btns: Array[Button] = []
var _status_lbl: Label = null
var _cta: Button = null
var _intel_total: Label = null
var _intel_rows: Array[Dictionary] = []
var _log_rows: Array[Dictionary] = []

# ── 初始化 / 主循环 ───────────────────────────────────────────────────────────
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	run = RMRun.new()
	run.new_run(2026)
	net = Net.new()
	add_child(net)
	board.net = net
	board.run = run
	board.theater = theater
	theater.run = run
	theater.position = Vector2(0.0, 44.0)
	theater.size = Vector2(1920.0, 112.0)
	_drag_layer = DragLayer.new()
	_drag_layer.board_ref = board
	add_child(_drag_layer)
	_drag_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.drag_overlay = _drag_layer
	modals = Modals.new()
	modals.run = run
	add_child(modals)
	modals.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wire()
	_build_bar()
	_build_encounter()
	_build_drawer()
	_build_glossary()
	move_child(_drag_layer, -1)
	move_child(modals, -1)
	modals.z_index = 20
	_gloss_holder.z_index = 30
	_load_settings()
	_apply_settings()
	_ensure_modals()
	_refresh_all()

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		for k: String in _settings:
			_settings[k] = cf.get_value("settings", k, _settings[k])

func _apply_settings() -> void:
	var vol: float = clampf(float(_settings.get("volume", 0.8)), 0.0, 1.0)
	var muted: bool = bool(_settings.get("muted", false))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, vol)))
	AudioServer.set_bus_mute(0, muted or vol <= 0.001)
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
	modals.sync_modal(run, net)
	_encounter_sig = ""
	_refresh_all()

func _wire() -> void:
	board.state_changed.connect(_on_state_changed)
	board.hero_selected.connect(_on_hero_selected)
	board.hover_changed.connect(_on_hover_changed)
	board.sell_requested.connect(_on_sell_requested)
	board.bag_quick_requested.connect(_on_bag_quick)
	board.item_clicked.connect(_on_item_clicked)
	board.unlock_requested.connect(_on_unlock)
	board.move_requested.connect(_on_move_requested)
	board.swap_requested.connect(func(r1: int, r2: int) -> void: _dispatch_action({"type": "swap", "r1": r1, "r2": r2}))
	board.external_drop_requested.connect(_on_external_drop)
	modals.action_done.connect(_on_action_done)
	modals.gift_confirmed.connect(_on_gift_confirmed)
	modals.gift_cancelled.connect(_on_gift_cancelled)
	modals.restart_requested.connect(_on_restart)
	modals.solo_chosen.connect(_on_solo_chosen)
	modals.lan_host_requested.connect(_on_lan_host)
	modals.lan_join_requested.connect(_on_lan_join)
	modals.lan_start_requested.connect(_on_lan_start)
	modals.lan_seat_claimed.connect(func(row: int) -> void: net.claim_seat(row))
	modals.lan_disconnect_requested.connect(_on_lan_disconnect)
	modals.settings_changed.connect(_on_settings_changed)
	modals.settings_closed.connect(_on_settings_closed)
	net.lobby_updated.connect(_on_lobby_updated)
	net.state_synced.connect(_on_state_synced)
	net.combat_started.connect(_on_combat_started)
	net.action_received.connect(_on_action_received)
	net.speed_synced.connect(_on_speed_synced)
	net.connection_failed.connect(func(reason: String) -> void: _status(reason, true))

func _process(delta: float) -> void:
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
			_play_sfx(str(FX_SFX.get(str(ev.get("kind", "")), "")))
	_sync_log()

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

func _play_sfx(sfx_name: String) -> void:
	if sfx_name != "":
		sfx.play(sfx_name)

func _finish_battle() -> void:
	_drain_fx()
	run.on_battle_finished()
	_fight_launched = false
	_reset_battle_state()
	_after_phase_change()
	_refresh_all()
	if net.is_host_or_solo():
		net.broadcast_snapshot(run.export_snapshot())

## 阶段变化后：AI 队友自动完成个人奇遇成长。
func _after_phase_change() -> void:
	if str(run.phase) == "personal_event" and net.is_host_or_solo():
		AI.auto_handle_personal_events(run, net.ai_rows())
		run.sync_preview_sim()

func _reset_battle_state() -> void:
	acc = 0.0
	_hud_t = 0.0
	paused = false
	board.visual_sub_dt = 0.0
	_log_seen = 0
	board.clear_fx()
	theater.clear_fx()
	board.toggle_backpack(0)
	board.cancel_drag()
	_clear_lock()
	board.swap_src = -1

func _ensure_modals() -> void:
	modals.sync_modal(run, net)

func _refresh_all() -> void:
	var phase: String = str(run.phase)
	_prep.visible = phase == "prep" or phase in ENCOUNTER_PHASES
	_combat.visible = phase == "combat"
	_bag_btn.disabled = phase != "prep"
	_sync_bag()
	_sync_speed()
	_refresh_encounter()
	if _prep.visible:
		_refresh_prep()
	if _combat.visible:
		_refresh_combat()
	_sync_detail()
	modals.sync_modal(run, net)
	board.queue_redraw()
	theater.queue_redraw()
	call_deferred("_sync_drop_rects")

func _sync_drop_rects() -> void:
	if _sell_panel != null and _sell_panel.visible:
		board.sell_drop_rect = _sell_panel.get_global_rect()
	else:
		board.sell_drop_rect = Rect2()
	if _bag_btn != null:
		board.bag_drop_rect = _bag_btn.get_global_rect()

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
			board.cancel_drag()
			board.toggle_backpack(0)
			_sync_bag()
			if _locked_uid >= 0 or _locked_offer >= 0:
				_on_unlock()
				_refresh_offers(int(run.selected_row))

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

func _vbox(bg: Color = R.CARD, edge: Color = R.EDGE, bw: int = 1, pad: int = 0, sep: int = 8, rad: int = 10) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	if bg.a > 0.0:
		b.add_theme_stylebox_override("panel", _sb(bg, rad, edge, bw, pad, pad + 4))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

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
	if _status_lbl != null:
		_status_lbl.text = _fullwidth(text_val)
		_status_lbl.add_theme_color_override("font_color", R.RED if is_error else (R.MUTED if text_val == "" else R.TEXT))

# ── 顶部右侧控制条 ────────────────────────────────────────────────────────────
func _build_bar() -> void:
	var bar := _hbox(6)
	bar.theme = _make_theme()
	bar.position = BAR_RECT.position
	bar.size = BAR_RECT.size
	add_child(bar)
	var set_btn := _btn("设置")
	set_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_btn.pressed.connect(func() -> void: modals.show_settings(_settings))
	bar.add_child(set_btn)
	_bar_nets = _btn("联机大厅")
	_bar_nets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_nets.pressed.connect(_on_open_lobby)
	bar.add_child(_bar_nets)
	_bag_btn = _btn("技能书 B · 0/%d" % D.STASH_SLOTS)
	_bag_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		(c as Button).add_theme_font_size_override("font_size", 15)
		(c as Button).add_theme_font_override("font", D.ui_font(700))

func _toggle_bag() -> void:
	if not _bag_btn.disabled:
		board.toggle_backpack()
	_sync_bag()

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

func _on_open_lobby() -> void:
	net.in_lobby = true
	net.broadcast_lobby()
	_ensure_modals()

func _on_restart() -> void:
	net.disconnect_net()
	net.in_lobby = true
	speed = 1
	_fight_launched = false
	_ev_row = -1
	_encounter_sig = ""
	run.new_run(2026)
	_reset_battle_state()
	_status("", false)
	_refresh_all()

# ── 右侧上下文抽屉 ────────────────────────────────────────────────────────────
func _build_drawer() -> void:
	_prep = _vbox(Color.TRANSPARENT, R.EDGE, 0, 0, 8)
	_prep.theme = _make_theme()
	_combat = _vbox(Color.TRANSPARENT, R.EDGE, 0, 0, 12)
	_combat.theme = _make_theme()
	_prep.position = R.RIGHT_RECT.position + Vector2(12.0, 12.0)
	_prep.size = R.RIGHT_RECT.size - Vector2(24.0, 24.0)
	_combat.position = _prep.position
	_combat.size = _prep.size
	add_child(_prep)
	add_child(_combat)
	_build_prep()
	_build_combat()
	_combat.visible = false

func _build_prep() -> void:
	# 1. 商店顶栏
	var head := _hbox(6)
	_shop_name = _label("", 19, R.TEXT, 700)
	_shop_gold = _label("", 18, R.GOLD, 700, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_shop_gold.size_flags_horizontal = Control.SIZE_SHRINK_END
	_discount_lbl = _label("6折", 12, R.RED, 700, false, HORIZONTAL_ALIGNMENT_CENTER)
	_discount_lbl.add_theme_stylebox_override("normal", _sb(Color("#FEF2F2"), 8, Color("#FCA5A5"), 1, 2, 6))
	_discount_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	_reroll_btn = _btn("刷新", "ghost", 32.0)
	_reroll_btn.add_theme_font_size_override("font_size", 15)
	_reroll_btn.add_theme_font_override("font", D.ui_font(700))
	_reroll_btn.pressed.connect(_on_reroll)
	head.add_child(_shop_name)
	head.add_child(_shop_gold)
	head.add_child(_discount_lbl)
	head.add_child(_reroll_btn)
	_prep.add_child(head)
	# 2. 双货架 1:1 真实比例卡片（每架上限 3 格）
	_shelf_top = _hbox(8)
	_shelf_top.custom_minimum_size = Vector2(0.0, 156.0)
	_shelf_top.alignment = BoxContainer.ALIGNMENT_BEGIN
	_prep.add_child(_shelf_top)
	_shelf_bot = _hbox(8)
	_shelf_bot.custom_minimum_size = Vector2(0.0, 156.0)
	_shelf_bot.alignment = BoxContainer.ALIGNMENT_BEGIN
	_prep.add_child(_shelf_bot)
	for i: int in RMRun.SHOP_OFFERS:
		_make_offer(i)
	# 3. 工具条（高 44px）：拖此出售 + 本幕互赠
	var tools_row := _hbox(8)
	tools_row.custom_minimum_size = Vector2(0.0, 44.0)
	_prep.add_child(tools_row)
	_sell_panel = PanelContainer.new()
	_sell_panel.add_theme_stylebox_override("panel", _sb(Color("#FEF2F2"), 10, Color("#F0A5B0"), 1, 4))
	_sell_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sell_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sell_panel.custom_minimum_size = Vector2(0.0, 44.0)
	_sell_panel.add_child(_label("拖此遗忘 · 返还 50％", 15, R.RED, 700, false, HORIZONTAL_ALIGNMENT_CENTER))
	tools_row.add_child(_sell_panel)
	_gift_panel = PanelContainer.new()
	_gift_panel.add_theme_stylebox_override("panel", _sb(Color("#FFF8E6"), 10, R.BUFF_RING, 1, 4))
	_gift_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gift_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gift_panel.custom_minimum_size = Vector2(0.0, 44.0)
	_gift_lbl = _label("战术传授 %d/%d" % [run.ACT_GIFTS, run.ACT_GIFTS], 15, R.TEXT, 700, false, HORIZONTAL_ALIGNMENT_CENTER)
	_gift_panel.add_child(_gift_lbl)
	tools_row.add_child(_gift_panel)
	# 4. 分层固定详情面板
	var detail := PanelContainer.new()
	detail.add_theme_stylebox_override("panel", _sb(R.CARD, 10, R.EDGE, 1, 10, 12))
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.custom_minimum_size = Vector2(0.0, 300.0)
	_prep.add_child(detail)
	var dbox := _vbox(Color.TRANSPARENT, R.EDGE, 0, 0, 8)
	detail.add_child(dbox)
	# 顶部标签合一：尺寸 / 分类 / 身份 / 品阶 同行 + 解锁 ×
	var top := _hbox(6)
	_detail_head = HFlowContainer.new()
	_detail_head.add_theme_constant_override("h_separation", 4)
	_detail_head.add_theme_constant_override("v_separation", 4)
	_detail_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for tag: Label in [_label("", 14, R.MUTED, 700, false, HORIZONTAL_ALIGNMENT_CENTER), _label("", 14, R.MUTED, 700, false, HORIZONTAL_ALIGNMENT_CENTER), _label("", 14, R.TEXT, 700, false, HORIZONTAL_ALIGNMENT_CENTER)]:
		tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tag.add_theme_stylebox_override("normal", _sb(R.SURFACE_ALT, 7, R.EDGE, 1, 2, 8))
		_detail_head.add_child(tag)
	_tag_slot = _detail_head.get_child(0)
	_tag_cat = _detail_head.get_child(1)
	_tag_tier = _detail_head.get_child(2)
	_unlock_btn = _btn("解锁 ×", "danger", 28.0)
	_unlock_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_unlock_btn.pressed.connect(_on_unlock)
	top.add_child(_detail_head)
	top.add_child(_unlock_btn)
	dbox.add_child(top)
	_detail_name = _label("", 22, R.TEXT, 700)
	dbox.add_child(_detail_name)
	var main_row := _hbox(8)
	_cd_badge = _label("", 16, Color.WHITE, 700, false, HORIZONTAL_ALIGNMENT_CENTER)
	_cd_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_cd_badge.custom_minimum_size = Vector2(72.0, 32.0)
	_cd_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_desc_lbl = _label("", 16, R.TEXT, 500, true)
	_desc_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	main_row.add_child(_cd_badge)
	main_row.add_child(_desc_lbl)
	dbox.add_child(main_row)
	dbox.add_child(_label("─", 10, R.EDGE, 400, false, HORIZONTAL_ALIGNMENT_FILL))
	_crit_lbl = _label("", 15, R.TEXT, 700, true)
	dbox.add_child(_crit_lbl)
	_extra_box = PanelContainer.new()
	_extra_box.add_theme_stylebox_override("panel", _sb(R.SURFACE_ALT, 8, R.EDGE, 1, 6, 10))
	_extra_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extra_lbl = _label("", 15, R.TEXT, 500, true)
	_extra_box.add_child(_extra_lbl)
	dbox.add_child(_extra_box)
	var tier_row := _hbox(6)
	for i: int in D.TIER_NAMES.size():
		var tb := _btn("", "ghost", 32.0)
		tb.add_theme_font_size_override("font_size", 15)
		tb.add_theme_font_override("font", D.ui_font(700))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(_on_tier_pick.bind(i))
		tier_row.add_child(tb)
		_tier_btns.append(tb)
	dbox.add_child(tier_row)
	_gloss_row = HFlowContainer.new()
	_gloss_row.add_theme_constant_override("h_separation", 6)
	_gloss_row.add_theme_constant_override("v_separation", 6)
	_gloss_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dbox.add_child(_gloss_row)
	_cond_box = _vbox(Color.TRANSPARENT, R.EDGE, 0, 0, 4)
	for i: int in 3:
		var cb := _btn("", "ghost", 30.0)
		cb.add_theme_font_size_override("font_size", 15)
		cb.pressed.connect(_on_cond_pick.bind(i))
		_cond_box.add_child(cb)
		_cond_btns.append(cb)
	dbox.add_child(_cond_box)
	_buy_btn = _btn("", "gold", 40.0)
	_buy_btn.add_theme_font_size_override("font_size", 17)
	_buy_btn.visible = false
	_buy_btn.pressed.connect(_on_buy_locked)
	dbox.add_child(_buy_btn)
	# 5. 状态提示条 + 全宽主 CTA
	_status_lbl = _label("", 12, R.MUTED, 500)
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_status_lbl.clip_text = true
	_prep.add_child(_status_lbl)
	_cta = _btn("开始团本战斗", "primary", 50.0)
	_cta.add_theme_font_size_override("font_size", 20)
	_cta.add_theme_font_override("font", D.ui_font(700))
	_cta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cta.pressed.connect(_on_cta_pressed)
	_prep.add_child(_cta)

func _make_offer(i: int) -> ShopSlot:
	var s := ShopSlot.new()
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = SLOT_SIZES[1]
	s.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	s.single_clicked.connect(_on_offer_click.bind(i))
	s.double_clicked.connect(_on_buy.bind(i))
	s.drag_enabled = true
	s.drag_started.connect(func(_slot: Control) -> void: _on_offer_drag(i))
	_shop_slots.append(s)
	return s

# ── 主画面内嵌《大巴扎》式奇遇与首领掉落带 ─────────────────────────────────────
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

func _refresh_encounter() -> void:
	if _encounter_panel == null:
		return
	if not _encounter_active():
		_ev_row = -1
		_encounter_sig = ""
		_encounter_panel.visible = false
		for c: Node in _encounter_panel.get_children():
			c.queue_free()
		return
	var phase: String = str(run.phase)
	var sig: String = ""
	if phase == "personal_event":
		_ev_row = _pick_event_row()
		if net.mode == Net.Mode.SOLO_ALL and _ev_row >= 0 and int(run.selected_row) != _ev_row:
			run.selected_row = _ev_row
		var ev: Dictionary = run.personal_events[_ev_row] if _ev_row >= 0 and _ev_row < run.personal_events.size() else {}
		sig = "%s|%d|%d|%d|%s|%s|%s|%s|%s|%s" % [phase, int(run.node_idx), int(run.selected_row), _ev_row, str(ev.get("done", false)), str(ev.get("picked", "")), str(ev.get("sub_kind", "")), str(ev.get("choices", [])), str(ev.get("sub_options", [])), str(run.boss_drop)]
	else:
		var d: Dictionary = run.boss_drop
		sig = "%s|%d|%s|%s" % [phase, int(run.node_idx), str(d.get("item_id", "")), str(d.get("tier", 0))]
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
	for c: Node in _encounter_panel.get_children():
		_encounter_panel.remove_child(c)
		c.queue_free()
	var hb := _hbox(8)
	hb.theme = _make_theme()
	_encounter_panel.add_child(hb)
	if str(run.phase) == "personal_event":
		_build_event_side(hb, _ev_row)
		_build_event_choices(hb, _ev_row)
	else:
		_build_drop_side(hb)
		_build_drop_choices(hb)

## 奇遇卡片外壳：必须用 PanelContainer 才能渲染圆角边框，内部返回 VBoxContainer。
func _enc_panel(parent: Node, bg: Color, edge: Color, min_w: float = 0.0, sep: int = 4) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(bg, 12, edge, 1, 8, 10))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if min_w > 0.0:
		p.custom_minimum_size = Vector2(min_w, 0.0)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	return v

func _enc_left(parent: Node) -> VBoxContainer:
	var v := _enc_panel(parent, R.SURFACE_ALT, R.EDGE, 276.0)
	var shell: Control = v.get_parent()
	shell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return v

func _enc_card(parent: Node, edge: Color, min_w: float = 0.0) -> VBoxContainer:
	return _enc_panel(parent, R.CARD, edge, min_w)

func _enc_btn(parent: Node, text_val: String, kind: String = "ghost", fs: int = 15, min_h: float = 34.0) -> Button:
	var b := _btn(text_val, kind, min_h)
	b.add_theme_font_size_override("font_size", fs)
	b.clip_text = false
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	return b

func _preview_key(info: Dictionary) -> String:
	return str(info.get("kind", "")) + "|" + str(info.get("uid", -1)) + "|" + str(info.get("item_id", "")) + "|" + str(info.get("skill_id", "")) + "|" + str(info.get("tier", 0)) + "|" + str(info.get("_pv", -1))

## 悬停预览：外层卡片或按钮通用；移出仅当仍是同一悬停目标时还原详情栏。
func _bind_preview(target: Control, info: Dictionary) -> void:
	var key: String = _preview_key(info)
	target.mouse_filter = Control.MOUSE_FILTER_STOP
	target.mouse_entered.connect(func() -> void:
		if _locked_uid < 0 and _locked_offer < 0:
			_hover = info.duplicate()
			_preview_tier = int(info.get("_pv", -1))
			_hide_glossary()
			_sync_detail())
	target.mouse_exited.connect(func() -> void:
		if _preview_key(_hover) == key:
			_hover = {"kind": "none", "uid": -1, "relic_id": "", "skill_idx": -1}
			_preview_tier = -1
			_hide_glossary()
			_sync_detail())

func _build_event_side(box: Node, row: int) -> void:
	if row < 0 or row >= D.ROWS:
		_enc_left(box).add_child(_label("本轮奇遇已全部完成", 16, R.MUTED, 700, true))
		return
	var info: Dictionary = run.roster[clampi(row, 0, D.ROWS - 1)]
	var v: VBoxContainer = _enc_left(box)
	v.add_child(_label("个人奇遇 · %d号 %s" % [row + 1, HERO_SHORT[clampi(row, 0, 3)]], 17, R.TEXT, 700))
	v.add_child(_label("Lv.%d · %d金" % [int(info.get("level", 1)), int(info.get("gold", 0))], 15, R.GOLD, 700))
	var solo_all: bool = net.mode == Net.Mode.SOLO_ALL
	if not solo_all:
		v.add_child(_label("已完成，等待其他真人队员…" if bool(run.personal_events[row].get("done", false)) else "我操控的角色", 14, R.MUTED, 600, true))
		return
	var tabs := _hbox(4)
	v.add_child(tabs)
	for r: int in D.ROWS:
		var done: bool = bool(run.personal_events[r].get("done", false))
		var b := _btn("%d号%s" % [r + 1, "✓" if done else ""], "primary" if (r == row and not done) else "ghost", 30.0)
		b.add_theme_font_size_override("font_size", 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_event_tab.bind(r))
		tabs.add_child(b)
	var auto: Button = _enc_btn(v, "其余角色自动选", "gold", 15, 36.0)
	auto.pressed.connect(func() -> void: _dispatch_action({"type": "personal_auto_rest"}))

func _on_event_tab(r: int) -> void:
	if r < 0 or r >= D.ROWS or bool(run.personal_events[r].get("done", false)):
		return
	run.selected_row = r
	_refresh_all()

func _build_event_choices(box: Node, row: int) -> void:
	var v := _hbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size = Vector2(1054.0, 0.0)
	box.add_child(v)
	if row < 0 or row >= run.personal_events.size():
		v.add_child(_label("本轮奇遇已全部完成", 17, R.MUTED, 700, true))
		return
	var ev: Dictionary = run.personal_events[row]
	if bool(ev.get("done", false)):
		v.add_child(_label("本轮奇遇已完成：%s" % str(ev.get("result_text", "")), 17, R.CYAN.darkened(0.25), 700, true))
		return
	var sk: String = str(ev.get("sub_kind", ""))
	if sk == "":
		for id_v: Variant in ev.get("choices", []):
			var id: String = str(id_v)
			var def: Dictionary = D.PERSONAL_EVENTS.get(id, {})
			var c: VBoxContainer = _enc_card(v, R.EDGE)
			var nm := _label(str(def.get("name", id)), 18, R.TEXT, 700)
			c.add_child(nm)
			var desc := _label(str(def.get("desc", "")), 14, R.MUTED, 500, true)
			desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
			c.add_child(desc)
			var b: Button = _enc_btn(c, "选择此项", "primary", 15, 36.0)
			b.pressed.connect(func() -> void: _dispatch_action({"type": "personal_event", "row": row, "event_id": id}))
		return
	if sk == "cross_class":
		var cc := VBoxContainer.new()
		cc.add_theme_constant_override("separation", 8)
		cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(cc)
		cc.add_child(_label("跨职秘传 · 悬停查看详情，直接拖动 1 张技能卡到下方本角色技能轴或「技能书」即可习得", 15, R.MUTED, 600, true))
		var cc_row := _hbox(14)
		cc_row.alignment = BoxContainer.ALIGNMENT_CENTER
		cc_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cc_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cc.add_child(cc_row)
		var cc_ok: bool = _row_controllable(row)
		for i: int in (ev.get("sub_options", []) as Array).size():
			var o: Dictionary = ev.sub_options[i]
			var id2: String = str(o.get("item_id", ""))
			var def2: Dictionary = D.ITEMS.get(id2, {})
			var t: int = int(o.get("tier", 0))
			var sz: int = clampi(int(def2.get("size", 1)), 1, 3)
			var cs := ShopSlot.new()
			cs.focus_mode = Control.FOCUS_NONE
			cs.offer = {"item_id": id2, "tier": t}
			cs.shop_price = -1
			cs.drag_enabled = true
			cs.disabled = not cc_ok
			cs.custom_minimum_size = SLOT_SIZES[sz]
			cs.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			cs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cc_row.add_child(cs)
			_bind_preview(cs, {"kind": "item", "item_id": id2, "tier": t, "uid": -1, "skill_idx": -1})
			cs.drag_started.connect(func(_slot: Control) -> void:
				board.begin_external_drag({"source": "event_cross", "row": row, "pick_idx": i, "owner_row": row, "item_id": id2, "tier": t, "size": sz}))
		return
	if sk == "skill_trainer":
		for sid_v: Variant in ev.get("sub_options", []):
			var sid: String = str(sid_v)
			var def3: Dictionary = D.SKILLS.get(sid, {})
			var c3: VBoxContainer = _enc_card(v, Color(R.CYAN, 0.6))
			var nm3 := _label(str(def3.get("name", sid)), 18, R.CYAN.darkened(0.25), 700)
			c3.add_child(nm3)
			var d3 := _label(str(def3.get("desc", "")), 14, R.TEXT, 500, true)
			d3.size_flags_vertical = Control.SIZE_EXPAND_FILL
			c3.add_child(d3)
			var b3: Button = _enc_btn(c3, "习得此天赋", "primary", 15, 36.0)
			b3.pressed.connect(func() -> void: _dispatch_action({"type": "personal_sub", "row": row, "pick": sid}))
			_bind_preview(c3.get_parent() as Control, {"kind": "skill_passive", "skill_id": sid, "row": row, "uid": -1, "skill_idx": -1})
		return
	if sk == "blacksmith":
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 8)
		bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(bv)
		bv.add_child(_label("选择 1 个技能免费提升 1 个品阶（悬停右侧可预览升阶后属性）", 15, R.MUTED, 600, true))
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bv.add_child(grid)
		var shown: int = 0
		for uid_v: Variant in ev.get("sub_options", []):
			var uid: int = int(uid_v)
			var it: Dictionary = run.find_item(uid)
			if it.is_empty():
				continue
			var tier: int = clampi(int(it.get("tier", 0)), 0, D.Tier.DIAMOND)
			if tier >= D.Tier.DIAMOND:
				continue
			var item_name: String = str(D.ITEMS.get(str(it.get("item_id", "")), {}).get("name", ""))
			var where_txt: String = "[技能书] " if int(it.get("row", -1)) < 0 else ""
			var b4 := _btn("%s%s · %s→%s" % [where_txt, item_name, D.TIER_NAMES[tier], D.TIER_NAMES[mini(tier + 1, D.Tier.DIAMOND)]], "ghost", 44.0)
			var tc: Color = D.TIER_COLORS[tier]
			b4.add_theme_font_override("font", D.ui_font(700))
			b4.add_theme_font_size_override("font_size", 15)
			b4.clip_text = false
			b4.autowrap_mode = TextServer.AUTOWRAP_OFF
			b4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b4.custom_minimum_size = Vector2(220.0, 44.0)
			for st: String in ["normal", "hover", "pressed"]:
				b4.add_theme_stylebox_override(st, _sb(Color(tc, 0.08) if st == "normal" else Color(tc, 0.18 if st == "hover" else 0.28), 8, tc, 2, 4, 10))
			for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b4.add_theme_color_override(k, R.TEXT)
			b4.pressed.connect(func() -> void: _dispatch_action({"type": "personal_sub", "row": row, "pick": uid}))
			grid.add_child(b4)
			_bind_preview(b4, {"kind": "item", "item_id": str(it.get("item_id", "")), "tier": tier, "uid": uid, "skill_idx": -1, "_pv": mini(tier + 1, D.Tier.DIAMOND)})
			shown += 1
		if shown == 0:
			bv.add_child(_label("暂无可升阶技能", 15, R.MUTED, 600, true))

func _build_drop_side(box: Node) -> void:
	var d: Dictionary = run.boss_drop
	var v: VBoxContainer = _enc_left(box)
	v.add_child(_label("首领秘典 · 拖拽分配", 17, R.TEXT, 700))
	v.add_child(_label("拖动右侧技能卡至任意角色行即可分配；也可拆解平分金币。", 14, R.MUTED, 500, true))
	if not net.is_host_or_solo():
		v.add_child(_label("等待房主拖拽分配或拆解平分…", 14, R.CYAN.darkened(0.25), 700, true))
		return
	var total: int = int(d.get("sell_gold", 0))
	var each: int = total / D.ROWS
	var rem: int = total % D.ROWS
	var txt: String = "拆解平分（共 %d 金）\n每人 +%d 金，余 +%d 归房主" % [total, each, rem] if rem > 0 else "拆解平分（共 %d 金）\n全员每人 +%d 金" % [total, each]
	var b := _btn(txt, "gold", 46.0)
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 14)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = false
	b.pressed.connect(func() -> void: _dispatch_action({"type": "boss_drop_sell"}))
	v.add_child(b)

func _build_drop_choices(box: Node) -> void:
	var d: Dictionary = run.boss_drop
	var id: String = str(d.get("item_id", ""))
	var tier: int = int(d.get("tier", 0))
	var def: Dictionary = D.ITEMS.get(id, {})
	var sz: int = clampi(int(def.get("size", 1)), 1, 3)
	var v := _hbox(12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size = Vector2(1054.0, 0.0)
	box.add_child(v)
	var host: bool = net.is_host_or_solo()
	var slot := ShopSlot.new()
	slot.focus_mode = Control.FOCUS_NONE
	slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.offer = {"item_id": id, "tier": tier}
	slot.shop_price = -1
	slot.drag_enabled = host
	slot.disabled = not host
	slot.custom_minimum_size = SLOT_SIZES[sz]
	v.add_child(slot)
	_bind_preview(slot, {"kind": "item", "item_id": id, "tier": tier, "uid": -1, "skill_idx": -1})
	slot.drag_started.connect(func(_slot: Control) -> void:
		board.begin_external_drag({"source": "boss_drop", "owner_row": int(run.selected_row), "item_id": id, "tier": tier, "size": sz}))
	var info := _vbox(Color.TRANSPARENT, R.EDGE, 0, 0, 4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(info)
	var nm := _label(str(def.get("name", id)), 19, R.TEXT, 700)
	info.add_child(nm)
	var ident: String = "核心技能" if bool(def.get("is_core", false)) else ("终极技能" if bool(def.get("is_artifact", false)) else ("%d格" % int(def.get("size", 1))))
	info.add_child(_label("%s阶 · %s · %s" % [D.TIER_NAMES[clampi(tier, 0, 3)], str(R.ROLES.get(str(def.get("pool_role", "")), "")), ident], 14, D.TIER_COLORS[clampi(tier, 0, 3)], 700))
	var desc := _label(E.format_desc(id, tier), 14, R.TEXT, 500, true)
	info.add_child(desc)
	var extra: String = E.format_extra(id, tier)
	if extra != "":
		info.add_child(_label(extra, 13, R.MUTED, 500, true))
	if host:
		var tip := _label("← 拖动此技能卡至下方任意角色行即可分配", 15, R.CYAN.darkened(0.2), 700, true)
		info.add_child(tip)
	else:
		info.add_child(_label("等待房主拖拽分配或拆解平分…", 15, R.CYAN.darkened(0.2), 700, true))

func _build_combat() -> void:
	# 1. 团队实时数据卡
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _sb(R.CARD, 10, R.EDGE, 1, 10, 12))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combat.add_child(card)
	var v := _vbox(Color.TRANSPARENT, R.EDGE, 0, 0, 6)
	card.add_child(v)
	var head := _hbox(6)
	_intel_total = _label("", 15, R.CYAN.darkened(0.2), 700, false, HORIZONTAL_ALIGNMENT_RIGHT)
	_intel_total.size_flags_horizontal = Control.SIZE_SHRINK_END
	head.add_child(_label("团队实时数据", 17, R.TEXT, 700))
	head.add_child(_intel_total)
	v.add_child(head)
	for r: int in D.ROWS:
		var row_box := _vbox(Color.TRANSPARENT, R.EDGE, 0, 0, 2)
		var line := _hbox(4)
		var nm := _label("", 15, R.TEXT, 700)
		var st := _label("", 15, R.MUTED, 500, false, HORIZONTAL_ALIGNMENT_RIGHT)
		st.size_flags_horizontal = Control.SIZE_SHRINK_END
		line.add_child(nm)
		line.add_child(st)
		var bar := PanelContainer.new()
		bar.add_theme_stylebox_override("panel", _sb(R.AXIS, 4, Color.TRANSPARENT, 0, 0, 0))
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.custom_minimum_size = Vector2(0.0, 10.0)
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
		v.add_child(row_box)
		_intel_rows.append({"name": nm, "stats": st, "bar": bar, "fill": fill, "shield": sh})
	# 2. 彩色关键战报流卡
	var log_card := PanelContainer.new()
	log_card.add_theme_stylebox_override("panel", _sb(R.CARD, 10, R.EDGE, 1, 10, 12))
	log_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_combat.add_child(log_card)
	var lv := _vbox(Color.TRANSPARENT, R.EDGE, 0, 0, 4)
	log_card.add_child(lv)
	lv.add_child(_label("关键战报流 · 最近 %d 条" % LOG_LINES, 14, R.MUTED, 700))
	for i: int in LOG_LINES:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _sb(R.SURFACE_ALT, 6, Color.TRANSPARENT, 0, 3, 6))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var l := _label("", 14, R.TEXT, 500, true)
		p.add_child(l)
		lv.add_child(p)
		_log_rows.append({"panel": p, "lbl": l})

## 专有名词独立悬浮窗：置于最上层、不拦截鼠标，悬停关键词胶囊时显示。
func _build_glossary() -> void:
	_gloss_holder = Control.new()
	_gloss_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gloss_holder.position = Vector2.ZERO
	_gloss_holder.size = size
	add_child(_gloss_holder)
	_gloss_holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gloss_holder.theme = _make_theme()
	_gloss_holder.z_index = 30
	_gloss_pop = PanelContainer.new()
	_gloss_pop.add_theme_stylebox_override("panel", _sb(R.CARD, 10, R.CYAN, 1, 10, 14))
	_gloss_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gloss_pop.custom_minimum_size = Vector2(300.0, 0.0)
	_gloss_pop.visible = false
	_gloss_pop.z_index = 30
	var gv := _vbox(Color.TRANSPARENT, R.EDGE, 0, 0, 4)
	_gloss_pop.add_child(gv)
	_gloss_title = _label("", 17, R.CYAN.darkened(0.3), 700)
	_gloss_body = _label("", 15, R.TEXT, 500, true)
	gv.add_child(_gloss_title)
	gv.add_child(_gloss_body)
	_gloss_holder.add_child(_gloss_pop)

func _show_glossary(word: String, anchor: Control) -> void:
	if _gloss_pop == null or _gloss_holder == null:
		return
	_gloss_title.text = word
	_gloss_body.text = _fullwidth(str(D.GLOSSARY.get(word, "")))
	_gloss_pop.visible = true
	_gloss_pop.reset_size()
	var top_ctrl: Control = modals if modals != null else self
	var box: Rect2 = top_ctrl.get_global_rect()
	var ar: Rect2 = anchor.get_global_rect()
	var w: float = maxf(_gloss_pop.get_combined_minimum_size().x, 260.0)
	_gloss_pop.size = Vector2(w, _gloss_pop.get_combined_minimum_size().y)
	var gx: float = clampf(ar.position.x - box.position.x, 8.0, maxf(8.0, box.size.x - w - 8.0))
	var gy: float = clampf(ar.position.y - box.position.y - _gloss_pop.size.y - 8.0, 8.0, maxf(8.0, box.size.y - _gloss_pop.size.y - 8.0))
	_gloss_pop.position = Vector2(gx, gy)

func _hide_glossary() -> void:
	if _gloss_pop != null:
		_gloss_pop.visible = false

# ── 整备面板刷新 ──────────────────────────────────────────────────────────────
func _row_controllable(row: int) -> bool:
	return net == null or net.can_control_row(row)

func _refresh_prep() -> void:
	var row: int = clampi(int(run.selected_row), 0, D.ROWS - 1)
	var info: Dictionary = run.roster[row]
	var hero: Dictionary = D.HEROES.get(str(info.get("hero_id", "")), {})
	var seat: Dictionary = _seat_of(row)
	var can: bool = _row_controllable(row)
	var who: String = "%d号位 · %s（职业研习）" % [row + 1, str(hero.get("name", "英雄"))]
	if bool(seat.get("is_ai", false)):
		who += " · AI 托管"
	if net.is_multiplayer() and not can:
		who += " · 只读"
	_shop_name.text = who
	_set_label(_shop_gold, "%d 金" % int(info.get("gold", 0)), R.GOLD)
	var free: bool = bool(info.get("free_reroll", false))
	_discount_lbl.visible = bool(info.get("discount", false))
	_reroll_btn.text = "免费刷新" if free else "刷新 %d金" % D.REROLL_COST
	_refresh_offers(row)
	var encounter: bool = str(run.phase) in ENCOUNTER_PHASES
	_reroll_btn.disabled = encounter or not _row_controllable(row) or (not free and int(info.get("gold", 0)) < D.REROLL_COST)
	for s: ShopSlot in _shop_slots:
		s.disabled = s.disabled or encounter
	var left: int = int(run.gifts_left)
	_set_label(_gift_lbl, "战术传授 %d/%d" % [left, run.ACT_GIFTS], R.TEXT if left > 0 else R.MUTED)
	_gift_panel.add_theme_stylebox_override("panel", _sb(Color("#FFF8E6") if left > 0 else R.SURFACE_ALT, 10, R.BUFF_RING if left > 0 else R.EDGE, 1, 4))
	_sync_cta()
	_sync_drop_rects()

func _seat_of(row: int) -> Dictionary:
	if net != null and row >= 0 and row < net.seats.size():
		return net.seats[row]
	return {"is_ai": bool(net != null and net.mode == Net.Mode.SOLO_AI and row != _picked_row)}

func _refresh_offers(row: int) -> void:
	var offers: Array = run.shops[row]
	var can: bool = _row_controllable(row)
	var gold: int = int(run.roster[row]["gold"])
	var sizes: Array[int] = []
	for i: int in RMRun.SHOP_OFFERS:
		var s: ShopSlot = _shop_slots[i]
		var offer: Dictionary = offers[i] if i < offers.size() else {}
		var id: String = str(offer.get("item_id", ""))
		var sold: bool = id == "" or not D.ITEMS.has(id)
		if sold and _locked_offer == i:
			_locked_offer = -1
		s.offer = {} if sold else offer
		s.shop_price = 0 if sold else run.offer_price(offer, row)
		s.can_upgrade = not sold and run.can_upgrade_offer(row, offer)
		s.can_afford = not sold and gold >= s.shop_price
		s.disabled = not can
		s.selected = _locked_offer == i
		var sz: int = 1 if sold else clampi(int(D.ITEMS[id].size), 1, 3)
		sizes.append(sz)
		s.custom_minimum_size = SLOT_SIZES[sz]
		s.queue_redraw()
	# 按格数贪心装入两条 3 格货架：大件优先
	var sig: String = str(sizes)
	if sig != _shelf_sig:
		_shelf_sig = sig
		for shelf: HBoxContainer in [_shelf_top, _shelf_bot]:
			for c: Node in shelf.get_children():
				shelf.remove_child(c)
		var order: Array[int] = [0, 1, 2, 3]
		order.sort_custom(func(a: int, b: int) -> bool: return sizes[a] > sizes[b])
		var free: Array[int] = [3, 3]
		for i: int in order:
			var sh: int = 0
			if sizes[i] > free[0] and sizes[i] <= free[1]:
				sh = 1
			free[sh] -= sizes[i]
			(_shelf_top if sh == 0 else _shelf_bot).add_child(_shop_slots[i])
	_reroll_btn.disabled = not can or (not bool(run.roster[row].get("free_reroll", false)) and gold < D.REROLL_COST)

func _on_offer_click(i: int) -> void:
	if str(run.phase) not in ["prep", "personal_event", "boss_drop"]:
		return
	_clear_lock()
	_preview_tier = -1
	_hide_glossary()
	if _locked_offer == i:
		_locked_offer = -1
	else:
		var offers: Array = run.shops[int(run.selected_row)]
		var offer: Dictionary = offers[i] if i < offers.size() else {}
		_locked_offer = i if str(offer.get("item_id", "")) != "" else -1
	_refresh_offers(int(run.selected_row))
	_sync_detail()

func _locked_offer_data() -> Dictionary:
	if _locked_offer < 0:
		return {}
	var offers: Array = run.shops[int(run.selected_row)] if int(run.selected_row) < run.shops.size() else []
	var offer: Dictionary = offers[_locked_offer] if _locked_offer < offers.size() else {}
	return offer if D.ITEMS.has(str(offer.get("item_id", ""))) else {}

func _on_buy_locked() -> void:
	if _locked_offer < 0:
		return
	var offer: Dictionary = _locked_offer_data()
	if not offer.is_empty() and int(run.roster[int(run.selected_row)]["gold"]) < run.offer_price(offer, int(run.selected_row)):
		_status("金币不足：购入需 %d 金" % run.offer_price(offer, int(run.selected_row)), true)
		return
	_on_buy(_locked_offer)

func _sync_cta() -> void:
	if _cta == null:
		return
	var ph: String = str(run.phase)
	if ph in ENCOUNTER_PHASES:
		_cta.text = "请先完成上方奇遇抉择" if ph == "personal_event" else "请先拖拽分配上方首领秘典"
		_cta.disabled = true
		return
	if not net.is_multiplayer():
		_cta.text = "开始团本战斗"
		_cta.disabled = str(run.phase) != "prep"
		return
	var my: int = net.my_row()
	var ready: bool = my >= 0 and my < net.seats.size() and bool(net.seats[my].get("ready", false))
	if net.mode == Net.Mode.HOST:
		_cta.text = "已准备 ✓ · 开始团本战斗" if ready else "准备开战"
		_cta.disabled = str(run.phase) != "prep" and not net.in_lobby
	else:
		_cta.text = "已准备 ✓" if ready else "准备开战 (%d/%d)" % [_ready_humans(), _humans()]
		_cta.disabled = false

func _humans() -> int:
	var n: int = 0
	for s: Dictionary in net.seats:
		if not bool(s.get("is_ai", true)):
			n += 1
	return n

func _ready_humans() -> int:
	var n: int = 0
	for s: Dictionary in net.seats:
		if not bool(s.get("is_ai", true)) and bool(s.get("ready", false)):
			n += 1
	return n

func _on_cta_pressed() -> void:
	if net.is_multiplayer():
		_start_lan_combat()
		return
	if str(run.phase) == "prep":
		_start_battle()

func _on_buy(i: int) -> void:
	if str(run.phase) != "prep":
		_status("请先完成上方抉择，再研习技能", true)
		return
	var row: int = int(run.selected_row)
	if not _row_controllable(row):
		_status("当前行为只读浏览，无法研习", true)
		return
	_dispatch_action({"type": "buy", "row": row, "offer": i})

func _on_offer_drag(i: int) -> void:
	if str(run.phase) != "prep":
		return
	var row: int = int(run.selected_row)
	if not _row_controllable(row):
		_status("当前行为只读浏览，无法拖拽研习", true)
		return
	var offers: Array = run.shops[row] if row < run.shops.size() else []
	var offer: Dictionary = offers[i] if i >= 0 and i < offers.size() else {}
	var id: String = str(offer.get("item_id", ""))
	if not D.ITEMS.has(id) or int(run.roster[row]["gold"]) < run.offer_price(offer, row):
		_status("金币不足，无法拖拽研习该技能", true)
		return
	_clear_lock()
	board.begin_external_drag({"source": "shop", "row": row, "offer_idx": i, "owner_row": row, "item_id": id, "tier": int(offer.get("tier", 0)), "size": clampi(int(D.ITEMS[id].get("size", 1)), 1, 3)})

## 外部拖拽落点路由：跨职秘传 / 首领秘典 / 职业研习 统一分发。
func _on_external_drop(payload: Dictionary, to_row: int, to_col: int) -> void:
	var src: String = str(payload.get("source", ""))
	if src == "event_cross":
		_dispatch_action({"type": "pick_cross_at", "row": int(payload.get("row", -1)), "pick": int(payload.get("pick_idx", -1)), "to_row": to_row, "to_col": to_col})
	elif src == "boss_drop":
		if to_row == -2:
			_dispatch_action({"type": "boss_drop_sell"})
		else:
			var dest: int = to_row if to_row >= 0 else int(run.selected_row)
			_dispatch_action({"type": "boss_drop_at", "to_row": dest, "to_col": to_col})
	elif src == "shop":
		_dispatch_action({"type": "buy_at", "row": int(payload.get("row", -1)), "offer": int(payload.get("offer_idx", -1)), "to_row": to_row, "to_col": to_col})

func _on_reroll() -> void:
	if str(run.phase) != "prep":
		return
	var row: int = int(run.selected_row)
	if not _row_controllable(row):
		_status("当前行为只读浏览，无法刷新研习", true)
		return
	_dispatch_action({"type": "reroll", "row": row})

# ── 固定详情（《大巴扎》分层） ────────────────────────────────────────────────
func _set_hover(info: Dictionary) -> void:
	if info == _hover and _preview_tier == -1:
		return
	_hover = info
	_preview_tier = -1
	_hide_glossary()
	_sync_detail()

func _clear_lock() -> void:
	_locked_uid = -1
	board.locked_uid = -1
	_locked_offer = -1

func _clear_offer_lock() -> void:
	_locked_offer = -1

func _sync_detail() -> void:
	if not _prep.visible:
		return
	if _locked_uid >= 0:
		var locked_it: Dictionary = run.find_item(_locked_uid)
		if locked_it.is_empty():
			_clear_lock()
		else:
			_show_item_detail(str(locked_it.get("item_id", "")), int(locked_it.get("tier", 0)), locked_it)
			return
	var lo: Dictionary = _locked_offer_data()
	if not lo.is_empty():
		_show_item_detail(str(lo.get("item_id", "")), int(lo.get("tier", 0)), {})
		return
	match str(_hover.get("kind", "none")):
		"item":
			_show_item_detail(str(_hover.get("item_id", "")), int(_hover.get("tier", 0)), _hover_item())
		"relic":
			_show_relic_detail(str(_hover.get("relic_id", "")))
		"skill":
			_show_skill_detail(int(_hover.get("skill_idx", -1)))
		"skill_passive":
			_show_personal_skill_detail(str(_hover.get("skill_id", "")), int(_hover.get("row", 0)))
		"boss_talent":
			_show_boss_talent_detail(str(_hover.get("talent_id", "")))
		_:
			_show_default_detail()

func _set_tag(tag: Label, txt: String, col: Color, visible_now: bool = true) -> void:
	tag.visible = visible_now and txt != ""
	tag.text = txt
	tag.add_theme_color_override("font_color", col)
	tag.add_theme_stylebox_override("normal", _sb(Color(col, 0.10), 7, Color(col, 0.55), 1, 2, 8))

func _reset_detail_tags() -> void:
	_tag_slot.visible = false
	_tag_cat.visible = false
	_tag_tier.visible = false
	_buy_btn.visible = false

func _show_item_detail(id: String, tier: int, it: Dictionary) -> void:
	var def: Dictionary = D.ITEMS.get(id, {})
	if def.is_empty():
		_show_default_detail()
		return
	var t: int = clampi(tier, 0, D.Tier.DIAMOND) if _preview_tier < 0 else clampi(_preview_tier, 0, D.Tier.DIAMOND)
	var on_board: bool = not it.is_empty() and int(it.get("row", -1)) >= 0
	var is_offer: bool = it.is_empty() and not _locked_offer_data().is_empty()
	var live_it: Dictionary = {}
	if not is_offer and not it.get("sim_item", {}).is_empty():
		live_it = it.sim_item
	elif not is_offer and run.sim != null:
		for si: Dictionary in run.sim.items:
			if int(si.get("uid", -2)) == int(it.get("uid", -1)):
				live_it = si
				break
	# 顶部标签合一：尺寸 · 分类 · 身份 · 当前/预览品阶
	_set_tag(_tag_slot, str(SIZE_NAMES.get(int(def.get("size", 1)), "小型")), R.MUTED)
	_set_tag(_tag_cat, str(CAT_NAMES.get(str(def.get("category", "")), "技能")), R.MUTED)
	var ident: String = "核心技能" if bool(def.get("is_core", false)) else ("终极技能" if bool(def.get("is_artifact", false)) else "")
	_set_tag(_tag_tier, (ident + " · " if ident != "" else "") + D.TIER_NAMES[t] + "阶", D.TIER_COLORS[t])
	_unlock_btn.visible = _locked_uid >= 0
	_set_label(_detail_name, str(def.get("name", id)), R.TEXT)
	var mode: String = str(def.get("trigger_mode", "CD"))
	var cd_txt: String = "被动"
	var cd_col: Color = D.TIER_COLORS[t]
	if mode == "PASSIVE":
		cd_col = Color("#64748B")
	elif mode == "CONDITION":
		cd_txt = "条件"
		cd_col = R.BUFF_RING
	else:
		cd_txt = "%.1f 秒" % D.effective_cd(id, t, {} if live_it.is_empty() else it.get("mods", {}))
		cd_col = R.CYAN
	_cd_badge.text = cd_txt
	_cd_badge.add_theme_stylebox_override("normal", _sb(cd_col, 14, cd_col.darkened(0.1), 1, 4, 10))
	# 稀有度预览：预览态用该阶静态真实数值；实际态用战斗中实时数值
	var previewing: bool = _preview_tier >= 0
	var desc_txt: String = E.format_desc(id, t, {}) if previewing else E.format_desc(id, t, live_it, null if live_it.is_empty() else run.sim)
	_desc_lbl.text = _fullwidth(desc_txt)
	_crit_lbl.text = "暴击率：◎ %d％" % int(round(E.crit_chance(live_it if not live_it.is_empty() else {"item_id": id, "tier": t}) * 100.0))
	var extra_txt: String = E.format_extra(id, t)
	_extra_box.visible = extra_txt != ""
	_extra_lbl.text = _fullwidth(extra_txt)
	_tier_btns_visible(true)
	for i: int in _tier_btns.size():
		var tb: Button = _tier_btns[i]
		var on: bool = i == t
		var pv_parts: Array[String] = []
		for b: Dictionary in E.display_badges({"item_id": id, "tier": i}, {}):
			pv_parts.append(str(int(b.val)))
		tb.text = D.TIER_NAMES[i] + ((" " + "/".join(pv_parts)) if not pv_parts.is_empty() else "")
		_skin_tier(tb, i, on)
	_scan_glossary(str(def.get("name", "")) + " " + desc_txt + " " + extra_txt)
	_gloss_row.visible = true
	var conds: Array = def.get("selectable_conditions", [])
	var show_cond: bool = on_board and str(def.get("category", "")) == "TACTIC" and not conds.is_empty()
	_cond_box.visible = show_cond
	if show_cond:
		var cur: String = str(it.get("condition", ""))
		if cur == "":
			cur = str(def.get("default_condition", ""))
		for i: int in _cond_btns.size():
			var b: Button = _cond_btns[i]
			b.visible = i < conds.size()
			if b.visible:
				var c: String = str(conds[i])
				b.text = _fullwidth(str(D.CONDITION_LABELS.get(c, c)))
				_skin_cond(b, c == cur)
	# 单机锁定商店商品：底部便捷购入按钮
	var offer: Dictionary = _locked_offer_data()
	_buy_btn.visible = is_offer and not offer.is_empty()
	if _buy_btn.visible:
		_buy_btn.text = _fullwidth("双击或拖拽研习 · 点此研习（%d 金）" % run.offer_price(offer, int(run.selected_row)))
		_buy_btn.disabled = not _row_controllable(int(run.selected_row)) or int(run.roster[int(run.selected_row)]["gold"]) < run.offer_price(offer, int(run.selected_row))

func _skin_tier(tb: Button, tier: int, on: bool) -> void:
	var tc: Color = D.TIER_COLORS[tier]
	tb.add_theme_stylebox_override("normal", _sb(Color(tc, 0.18) if on else R.CARD, 8, tc if on else R.EDGE, 2 if on else 1, 4))
	tb.add_theme_stylebox_override("hover", _sb(Color(tc, 0.24), 8, tc, 2, 4))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		tb.add_theme_color_override(k, tc.darkened(0.15) if on else R.TEXT)

func _skin_cond(b: Button, on: bool) -> void:
	b.add_theme_stylebox_override("normal", _sb(Color("#FFF8E6") if on else R.SURFACE_ALT, 8, R.BUFF_RING if on else R.EDGE, 1, 4))
	b.add_theme_stylebox_override("hover", _sb(Color("#FFF8E6"), 8, R.BUFF_RING, 1, 4))
	for k: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, R.TEXT if on else R.MUTED)

func _scan_glossary(text_val: String) -> void:
	for c: Node in _gloss_row.get_children():
		_gloss_row.remove_child(c)
		c.queue_free()
	var words: Array[String] = []
	for w: String in D.GLOSSARY:
		if text_val.contains(w):
			words.append(w)
			if words.size() >= 6:
				break
	for w: String in words:
		var cap := Label.new()
		cap.text = w
		cap.mouse_filter = Control.MOUSE_FILTER_STOP
		cap.mouse_default_cursor_shape = Control.CURSOR_HELP
		cap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		cap.add_theme_font_override("font", D.ui_font(700))
		cap.add_theme_font_size_override("font_size", 14)
		cap.add_theme_color_override("font_color", R.CYAN.darkened(0.3))
		cap.add_theme_stylebox_override("normal", _sb(Color(R.CYAN, 0.1), 10, Color(R.CYAN, 0.55), 1, 3, 9))
		cap.mouse_entered.connect(_show_glossary.bind(w, cap))
		cap.mouse_exited.connect(_hide_glossary)
		_gloss_row.add_child(cap)

## 四阶预览：对已拥有道具与单机锁定的商店商品同样生效。
func _on_tier_pick(i: int) -> void:
	_preview_tier = -1 if _preview_tier == i else i
	_sync_detail()

func _on_cond_pick(i: int) -> void:
	var uid: int = _locked_uid
	if uid < 0 and not _hover_item().is_empty():
		uid = int(_hover_item().get("uid", -1))
		_locked_uid = uid
		board.locked_uid = uid
	var it: Dictionary = run.find_item(uid)
	var conds: Array = D.ITEMS.get(str(it.get("item_id", "")), {}).get("selectable_conditions", [])
	if i < conds.size():
		_dispatch_action({"type": "cond", "uid": uid, "cond": str(conds[i])})

func _hover_item() -> Dictionary:
	if str(_hover.get("kind", "none")) != "item":
		return {}
	return run.find_item(int(_hover.get("uid", -1)))

func _show_relic_detail(relic_id: String) -> void:
	var def: Dictionary = D.RELICS.get(relic_id, {})
	_reset_detail_tags()
	_set_tag(_tag_cat, "团队天赋", R.GOLD)
	_set_tag(_tag_tier, "永久被动", R.GOLD)
	_unlock_btn.visible = false
	_set_label(_detail_name, str(def.get("name", "团队天赋")), R.TEXT)
	_cd_badge.text = "被动"
	_cd_badge.add_theme_stylebox_override("normal", _sb(Color("#64748B"), 14, Color("#475569"), 1, 4, 10))
	_desc_lbl.text = _fullwidth(str(def.get("desc", "")))
	_crit_lbl.text = ""
	_extra_box.visible = false
	_tier_btns_visible(false)
	_cond_box.visible = false
	_scan_glossary(str(def.get("name", "")) + " " + str(def.get("desc", "")))
	_gloss_row.visible = true

## 首领天赋详情：玫红「首领天赋」标签 + 天赋名 + 完整机制说明 + 词条胶囊。
func _show_boss_talent_detail(talent_id: String) -> void:
	var def: Dictionary = D.BOSS_TALENTS.get(talent_id, {})
	if def.is_empty():
		_show_default_detail()
		return
	var desc: String = str(def.get("desc", ""))
	_reset_detail_tags()
	_set_tag(_tag_cat, "首领天赋", R.RED)
	_set_tag(_tag_tier, "被动", R.MUTED)
	_unlock_btn.visible = false
	_set_label(_detail_name, str(def.get("name", talent_id)), R.RED)
	_cd_badge.text = "天赋"
	_cd_badge.add_theme_stylebox_override("normal", _sb(R.RED, 14, R.RED.darkened(0.15), 1, 4, 10))
	_desc_lbl.text = _fullwidth(desc)
	_crit_lbl.text = ""
	_extra_box.visible = false
	_tier_btns_visible(false)
	_cond_box.visible = false
	_scan_glossary(str(def.get("name", "")) + " " + desc)
	_gloss_row.visible = true

func _show_skill_detail(si: int) -> void:
	var skills: Array = run.sim.boss.get("skills", []) if run.sim != null else []
	if si < 0 or si >= skills.size():
		_show_default_detail()
		return
	var s: Dictionary = skills[si]
	var target: String = str(s.get("target", "HATE_TARGET"))
	var resp: bool = str(s.get("trigger_mode", "")) == "RESPONSE"
	_reset_detail_tags()
	_set_tag(_tag_slot, "占 %d 格" % int(s.get("size", 1)), R.MUTED)
	_set_tag(_tag_cat, ("响应技能" if resp else ("大招" if bool(s.get("is_ultimate", false)) else "常规技能")), R.RED)
	_set_tag(_tag_tier, ("目标 自身" if target == "SELF" else "目标 %s" % _target_name(target)), R.MUTED)
	_unlock_btn.visible = false
	_set_label(_detail_name, str(s.get("name", "首领技能")), R.RED)
	var cd_v: float = float(s.get("internal_cd", 0.0)) if resp else float(s.get("cooldown", 0.0))
	_cd_badge.text = "响应" if resp else "%.1f 秒" % cd_v
	_cd_badge.add_theme_stylebox_override("normal", _sb(R.RED, 14, R.RED.darkened(0.15), 1, 4, 10))
	_desc_lbl.text = _fullwidth(_skill_desc(s))
	_crit_lbl.text = "破招盾 %d 格" % int(s.get("shield_break", 0))
	_extra_box.visible = false
	_tier_btns_visible(false)
	_cond_box.visible = false
	_scan_glossary(str(s.get("name", "")) + " " + _skill_desc(s))
	_gloss_row.visible = true

func _target_name(target: String) -> String:
	if target == "SELF":
		return "自身"
	if TARGET_NAMES.has(target):
		return str(TARGET_NAMES[target])
	if target.begins_with("COLUMN_"):
		return "C%s列" % target.trim_prefix("COLUMN_").replace("_AND_", "、C")
	return "全队"

func _skill_desc(s: Dictionary) -> String:
	var parts: Array = []
	var target: String = str(s.get("target", "HATE_TARGET"))
	var base: float = float(s.get("damage", 0.0))
	base = base if base > 0.0 else E.boss_skill_base_dmg(s)
	var dmg: float = E.boss_skill_dmg(s, base)
	var ct: float = float(s.get("cast_time", 0.0))
	var sb: int = int(s.get("shield_break", 0))
	if dmg > 0.0:
		parts.append("造成 %d 伤害" % int(roundf(dmg)))
	if ct > 0.0:
		parts.append("吟唱 %.1f 秒 · 破招盾 %d 格" % [ct, sb])
	if bool(s.get("is_ultimate", false)):
		parts.append("大招：需要破招或打断")
	var warn: Array = []
	for w: Array in SKILL_WARN:
		var key: String = str(w[0])
		var v: float = float(s.get(key, 0.0))
		if key in ["burn", "poison"]:
			v = float(E.boss_skill_stacks(s, int(v)))
		elif key == "vuln":
			v = float(int(s.get("vuln", 0)))
		if v > 0.0:
			warn.append(str(w[1]) % (int(v) if str(w[2]) == "int" else v))
	var ex: float = float(s.get("execute_damage", 0.0))
	if ex > 0.0:
		warn.append("易伤 %d 层时追加 %d 伤害" % [int(s.get("execute_vuln", 0)), int(roundf(E.boss_skill_dmg(s, ex)))])
	if float(s.get("clear_shield", 0.0)) > 0.0:
		warn.append("清空护盾")
	if not warn.is_empty():
		parts.append("机制：" + "、".join(warn))
	# 2×8 下行机制说明：充能 / 加速 / 护盾 / 再生 / 响应条件
	if target == "SELF":
		if float(s.get("charge_up", 0.0)) > 0.0:
			parts.append("为上方相邻首领技能槽充能 %.1f 秒" % float(s.get("charge_up", 0.0)))
		if float(s.get("haste_up", 0.0)) > 0.0:
			parts.append("为上方相邻首领技能槽加速 %.1f 秒" % float(s.get("haste_up", 0.0)))
		if float(s.get("boss_shield", 0.0)) > 0.0:
			parts.append("自身获得 %d 护盾" % int(roundf(float(s.get("boss_shield", 0.0)))))
		if float(s.get("boss_regen", 0.0)) > 0.0:
			parts.append("自身获得 %d 层再生" % int(roundf(float(s.get("boss_regen", 0.0)))))
	if str(s.get("trigger_mode", "")) == "RESPONSE":
		var cond_txt: String = "满足条件时立刻触发"
		match str(s.get("response_cond", "")):
			"BOSS_DOT_GTE_50": cond_txt = "首领灼烧与剧毒总层数 ≥ 50 时立刻触发，清除半数毒火"
			"HERO_SHIELD_GTE_1000": cond_txt = "任一队友护盾 ≥ 1000 时立刻触发，削减护盾并伴生伤害"
			"PLAYER_LINKS_10": cond_txt = "全队新增 10 次跨行联动时立刻触发，减速随机 2 个技能"
		parts.append("响应：%s（内部冷却 %.1f 秒）" % [cond_txt, float(s.get("internal_cd", 0.0))])
	if float(s.get("freeze", 0.0)) > 0.0 and target != "HATE_TARGET" and not target.begins_with("COLUMN_"):
		parts.append("冻结目标 %d 个技能 %.1f 秒" % [maxi(1, int(s.get("freeze_items", 1))), float(s.get("freeze", 0.0))])
	return "；".join(parts) if not parts.is_empty() else "常规攻击"

func _show_personal_skill_detail(skill_id: String, row: int) -> void:
	var def: Dictionary = D.SKILLS.get(skill_id, {})
	_reset_detail_tags()
	_set_tag(_tag_cat, "个人天赋", R.CYAN)
	_set_tag(_tag_tier, "永久被动", R.VIOLET)
	_unlock_btn.visible = false
	var hero: String = str(D.HEROES[D.HERO_ORDER[clampi(row, 0, D.ROWS - 1)]].name)
	_set_label(_detail_name, str(def.get("name", skill_id)), R.TEXT)
	_cd_badge.text = "被动"
	_cd_badge.add_theme_stylebox_override("normal", _sb(Color("#64748B"), 14, Color("#475569"), 1, 4, 10))
	_desc_lbl.text = "所属角色：%d号位 · %s" % [row + 1, hero]
	var desc: String = str(def.get("desc", ""))
	_crit_lbl.text = _fullwidth(desc)
	_extra_box.visible = false
	_tier_btns_visible(false)
	_cond_box.visible = false
	_scan_glossary(str(def.get("name", "")) + " " + desc)
	_gloss_row.visible = true

func _show_default_detail() -> void:
	var boss: Dictionary = _boss_def()
	_reset_detail_tags()
	_set_tag(_tag_cat, "下一关首领预警", R.GOLD)
	_unlock_btn.visible = false
	_set_label(_detail_name, "%s · 生命 %d" % [str(boss.get("name", "—")), int(float(boss.get("hp", 0.0)) * float(run.boss_hp_mult))], R.TEXT)
	_cd_badge.text = "首领"
	_cd_badge.add_theme_stylebox_override("normal", _sb(R.RED, 14, R.RED.darkened(0.15), 1, 4, 10))
	var parts: Array = []
	var danger: Array = boss.get("danger_cols", [])
	if not danger.is_empty():
		var cols: Array = []
		for c: int in danger:
			cols.append("C%d" % (int(c) + 1))
		parts.append("危险冻结列 " + " / ".join(cols))
	var max_shield: int = 0
	for s: Dictionary in boss.get("skills", []):
		max_shield = maxi(max_shield, int(s.get("shield_break", 0)))
	parts.append("破招要求：大招盾 %d 格" % max_shield)
	parts.append("拖拽推挤 · 右键快捷存取技能书 · B 键开合技能书")
	_desc_lbl.text = _fullwidth(" · ".join(parts))
	_crit_lbl.text = ""
	_extra_box.visible = false
	_tier_btns_visible(false)
	_cond_box.visible = false
	_scan_glossary(str(boss.get("name", "")))
	_gloss_row.visible = true

func _tier_btns_visible(on: bool) -> void:
	for tb: Button in _tier_btns:
		tb.visible = on

func _boss_def() -> Dictionary:
	var idx: int = int(run.current_boss_idx())
	return D.BOSSES[clampi(idx, 0, D.BOSSES.size() - 1)]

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
		(row["stats"] as Label).text = "伤 %d · 秒伤 %.0f · 疗 %d · 承 %d" % [dmg, float(dmg) / sec, int(h.get("heal_done", 0)), int(h.get("tank_absorbed", 0))]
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
	var start: int = maxi(0, log.size() - _log_rows.size())
	for i: int in _log_rows.size():
		var row: Dictionary = _log_rows[i]
		var lbl: Label = row["lbl"]
		var p: PanelContainer = row["panel"]
		var idx: int = start + i
		if idx >= log.size():
			lbl.text = ""
			p.add_theme_stylebox_override("panel", _sb(Color.TRANSPARENT, 6, Color.TRANSPARENT, 0, 3, 6))
			continue
		var ev: Dictionary = log[idx]
		var typ: String = str(ev.get("event_type", ""))
		var col: Color = LOG_COLORS.get(typ, Color.TRANSPARENT)
		lbl.text = "%05.1f 秒  %s" % [float(ev.get("time", 0.0)), _fullwidth(str(ev.get("summary", "")))]
		p.add_theme_stylebox_override("panel", _sb(Color(col, 0.1) if col.a > 0.0 else R.SURFACE_ALT, 6, Color(col, 0.45) if col.a > 0.0 else R.EDGE, 1, 3, 6))
		lbl.add_theme_color_override("font_color", col.darkened(0.15) if col.a > 0.0 else R.TEXT)

# ── 信号回调 ──────────────────────────────────────────────────────────────────
func _on_state_changed() -> void:
	_refresh_all()

func _on_action_done() -> void:
	if _locked_offer >= 0:
		var offers: Array = run.shops[int(run.selected_row)] if int(run.selected_row) < run.shops.size() else []
		var offer: Dictionary = offers[_locked_offer] if _locked_offer < offers.size() else {}
		if not D.ITEMS.has(str(offer.get("item_id", ""))):
			_locked_offer = -1
	_after_phase_change()
	_refresh_all()
	if net.is_host_or_solo() and not net.is_multiplayer():
		net.broadcast_snapshot(run.export_snapshot())

func _on_hero_selected(_row: int) -> void:
	_clear_lock()
	_clear_offer_lock()
	_hover = {"kind": "none", "uid": -1, "relic_id": "", "skill_idx": -1}
	_preview_tier = -1
	_ev_row = -1
	_encounter_sig = ""
	_refresh_all()

func _on_item_clicked(uid: int) -> void:
	if run.find_item(uid).is_empty():
		return
	_locked_uid = uid
	board.locked_uid = uid
	_clear_offer_lock()
	_preview_tier = -1
	_hide_glossary()
	_sync_detail()

func _on_unlock() -> void:
	_clear_lock()
	_clear_offer_lock()
	_preview_tier = -1
	_hide_glossary()
	_sync_detail()
	board.queue_redraw()

func _on_hover_changed(info: Dictionary) -> void:
	if _locked_uid < 0:
		_set_hover(info)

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
	if net.mode == Net.Mode.CLIENT:
		net.send_action(action)
		return
	_exec_action(net.local_peer_id, action)

func _exec_action(peer_id: int, action: Dictionary) -> void:
	var kind: String = str(action.get("type", ""))
	var ok: bool = false
	var msg: String = ""
	match kind:
		"buy":
			var row: int = int(action.get("row", -1))
			var idx: int = int(action.get("offer", -1))
			if _can_act_row(peer_id, row):
				var offers: Array = run.shops[row] if row < run.shops.size() else []
				var id: String = str(offers[idx].get("item_id", "")) if idx >= 0 and idx < offers.size() else ""
				ok = id != "" and run.buy_offer(row, idx)
				if ok:
					msg = "已研习「%s」" % str(D.ITEMS[id].get("name", id))
					if int(run.last_merged_uid) >= 0:
						board.flash_item(int(run.last_merged_uid))
					if bool(run.last_overflowed):
						board.toggle_backpack(1)
				else:
					msg = str(run.status_msg) if str(run.status_msg) != "" else "金币不足，或技能轴与技能书均无空位"
		"reroll":
			var row2: int = int(action.get("row", -1))
			if _can_act_row(peer_id, row2):
				ok = run.reroll_shop(row2)
				msg = ("已刷新 %d号位研习列表" % (row2 + 1)) if ok else ("金币不足：刷新需 %d 金" % D.REROLL_COST)
		"sell":
			var uid: int = int(action.get("uid", -1))
			var it: Dictionary = run.find_item(uid)
			var owner: int = int(it.get("owner_row", -1)) if not it.is_empty() else -1
			if not it.is_empty():
				if _can_act_row(peer_id, owner):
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
			_status(msg, not ok)
			if ok and _locked_uid == uid3:
				_show_item_detail(str(it3.get("item_id", "")), int(it3.get("tier", 0)), it3)
			_refresh_all()
			if net.mode == Net.Mode.HOST and net.is_multiplayer():
				net.broadcast_snapshot(run.export_snapshot())
			return
		"personal_event":
			var pr: int = int(action.get("row", -1))
			if _can_act_row(peer_id, pr):
				ok = run.choose_personal_event(pr, str(action.get("event_id", "")))
				if ok:
					msg = _event_result_text(pr)
				_after_phase_change()
		"personal_sub":
			var pr2: int = int(action.get("row", -1))
			if _can_act_row(peer_id, pr2):
				ok = run.choose_personal_sub(pr2, action.get("pick"))
				if ok:
					msg = _event_result_text(pr2)
				_after_phase_change()
		"personal_auto_rest":
			if peer_id == net.local_peer_id or net.mode == Net.Mode.SOLO_ALL:
				for r: int in D.ROWS:
					run.auto_finish_row_event(r)
				_after_phase_change()
				ok = true
		"boss_drop_assign":
			var tr: int = int(action.get("row", -1))
			if peer_id == net.local_peer_id or net.mode == Net.Mode.SOLO_ALL:
				ok = run.assign_boss_drop(tr)
				msg = str(run.status_msg)
		"boss_drop_sell":
			if peer_id == net.local_peer_id or net.mode == Net.Mode.SOLO_ALL:
				ok = run.sell_boss_drop(net.my_row() if net.mode == Net.Mode.HOST else 0)
		"boss_drop_at":
			if peer_id == net.local_peer_id or net.mode == Net.Mode.SOLO_ALL:
				var tr2: int = int(action.get("to_row", -1))
				var tc2: int = int(action.get("to_col", 0))
				var drop_id: String = str(run.boss_drop.get("item_id", ""))
				ok = run.assign_boss_drop_at(tr2, tc2)
				if ok:
					msg = "已分配首领秘典「%s」" % str(D.ITEMS.get(drop_id, {}).get("name", drop_id))
					if int(run.last_merged_uid) >= 0:
						board.flash_item(int(run.last_merged_uid))
					if bool(run.last_overflowed):
						board.toggle_backpack(1)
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
					msg = _event_result_text(cr)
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
		"buy_at":
			var br: int = int(action.get("row", -1))
			var bi: int = int(action.get("offer", -1))
			if _can_act_row(peer_id, br):
				var boffers: Array = run.shops[br] if br >= 0 and br < run.shops.size() else []
				var bid: String = str(boffers[bi].get("item_id", "")) if bi >= 0 and bi < boffers.size() else ""
				ok = bid != "" and run.buy_offer_at(br, bi, int(action.get("to_row", -1)), int(action.get("to_col", 0)))
				if ok:
					msg = "已研习「%s」" % str(D.ITEMS.get(bid, {}).get("name", bid))
					if int(run.last_merged_uid) >= 0:
						board.flash_item(int(run.last_merged_uid))
					if bool(run.last_overflowed):
						board.toggle_backpack(1)
				else:
					msg = str(run.status_msg) if str(run.status_msg) != "" else "金币不足，或无法放到该位置"
			else:
				msg = "该行不由你操控"
		"ready":
			net.set_ready(bool(action.get("val", true)))
			return
	if not ok and msg == "":
		return
	_status(msg, not ok)
	_refresh_all()
	if net.is_host_or_solo():
		net.broadcast_snapshot(run.export_snapshot())


func _event_result_text(row: int) -> String:
	if row < 0 or row >= run.personal_events.size():
		return ""
	var ev: Dictionary = run.personal_events[row]
	if not bool(ev.get("done", false)):
		return ""
	return str(ev.get("result_text", ""))

func _can_act_row(peer_id: int, row: int) -> bool:
	if net.mode == Net.Mode.SOLO_ALL:
		return true
	if row < 0 or row >= net.seats.size():
		return false
	var s: Dictionary = net.seats[row]
	return not bool(s.get("is_ai", false)) and int(s.get("peer_id", 0)) == peer_id

func _on_action_received(peer_id: int, action: Dictionary) -> void:
	_exec_action(peer_id, action)

# ── 联机大厅与 AI 自动成长 ─────────────────────────────────────────────────────
func _on_solo_chosen(full_control: bool, picked_row: int) -> void:
	_picked_row = clampi(picked_row, 0, D.ROWS - 1)
	net.start_solo(full_control, _picked_row)
	net.in_lobby = false
	_ev_row = -1
	_encounter_sig = ""
	run.new_run(2026)
	_after_phase_change()
	_reset_battle_state()
	_status("", false)
	_refresh_all()

func _on_lan_host(port: int, player_name: String, picked_row: int) -> void:
	_picked_row = clampi(picked_row, 0, D.ROWS - 1)
	if net.host_lan(port, player_name, _picked_row) == OK:
		_status("房间已创建 · 端口 %d" % port, false)
	_refresh_all()

func _on_lan_join(ip: String, port: int, player_name: String) -> void:
	if net.join_lan(ip, port, player_name) == OK:
		_status("正在连接 %s:%d …" % [ip, port], false)
	_refresh_all()

func _on_lan_disconnect() -> void:
	net.disconnect_net()
	net.in_lobby = true
	_status("已断开联机，返回大厅", false)
	_refresh_all()

func _on_lan_start() -> void:
	var phase: String = str(run.phase)
	if phase == "personal_event":
		net.in_lobby = false
		_after_phase_change()
		net.broadcast_snapshot(run.export_snapshot())
		_refresh_all()
	elif phase == "prep":
		_start_lan_combat()

func _on_lobby_updated() -> void:
	_sync_cta()
	_refresh_all()

func _on_state_synced(snap: Dictionary) -> void:
	if net.mode == Net.Mode.CLIENT:
		run.import_snapshot(snap)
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
	_refresh_all()
	net.broadcast_speed(speed, paused)

func _start_lan_combat() -> void:
	if net.mode == Net.Mode.CLIENT:
		net.send_action({"type": "ready", "val": true})
		return
	if str(run.phase) != "prep":
		return
	if not net.all_humans_ready():
		var my: int = net.my_row()
		if my >= 0 and my < net.seats.size() and not bool(net.seats[my].get("ready", false)):
			net.set_ready(true)
		_status("等待队员准备 (%d/%d)" % [_ready_humans(), _humans()], false)
		_refresh_all()
		return
	_broadcast_lan_combat()

func _broadcast_lan_combat() -> void:
	var rows: Array[int] = net.ai_rows()
	if not rows.is_empty():
		AI.run_prep_for_ai(run, rows)
		run.sync_preview_sim()
	net.clear_ready()
	_fight_launched = false
	var seed_val: int = run.rng.randi()
	net.broadcast_start_combat(seed_val, run.export_snapshot())
	run.start_battle(seed_val)
	_fight_launched = true
	_refresh_all()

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
	_refresh_all()
	if net.is_multiplayer() and net.mode == Net.Mode.HOST:
		net.broadcast_snapshot(run.export_snapshot())
