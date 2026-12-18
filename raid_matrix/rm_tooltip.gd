extends Control
## Raid Matrix 悬浮详情窗（明亮星塔风）+ 右键大号检视面板：
## · 悬浮：只保留标题 / 大号冷却·被动·条件胶囊 / 主效果 / 额外联动 / 当前附魔 / 词典子卡；全程 MOUSE_FILTER_IGNORE 不拦棋盘。
## · 检视：全屏暗化 + 居中 1160×680 高对比卡（z_index=70），可切换合法品阶与 8 种附魔预览、对比四阶天赋，零滚动条。
const D := preload("res://raid_matrix/rm_data.gd")
const E := preload("res://raid_matrix/rm_effects.gd")
const R := preload("res://raid_matrix/rm_draw.gd")

const TW := 420.0      # 悬浮主窗宽
const PAD := 16.0      # 悬浮主窗内边距
const GAP := 8.0       # 悬浮段落间距
const GW := 320.0      # 词典小卡宽
const WRAP := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
const SIZE_NAMES := {1: "小型", 2: "中型", 3: "大型"}
const CAT_NAMES := {"ARMOR": "护甲", "WEAPON": "武器", "SPELL": "法术", "TACTIC": "响应", "TOTEM": "图腾"}
const ARCH_NAMES := {"TANK": "铁壁骑士", "MELEE": "狂战先锋", "CASTER": "星火秘术师", "HEALER": "圣泉牧师"}
const ROLE_NAMES := {"TANK": "铁壁骑士专属", "MELEE": "狂战先锋专属", "CASTER": "星火秘术师专属", "HEALER": "圣泉牧师专属"}
const TAG_NAMES := {"OFFENSE": "攻伐", "DEFENSE": "壁垒", "TEMPO": "节律"}
const RESP_COND := {"BOSS_DOT_GTE_50": "首领灼烧与剧毒总层数 ≥ 50", "HERO_SHIELD_GTE_1000": "任一队友护盾 ≥ 1000", "PLAYER_LINKS_10": "全队新增 10 次跨行联动"}
const COND_ROW_H := 30.0
const COND_TITLE_H := 30.0
const COND_PAD := 10.0
const ENCH_ORDER: Array[String] = ["fiery", "toxic", "shielded", "restorative", "turbo", "icy", "shiny", "radiant"]
const HOVER_HINT := "右键检视全部条件、品阶与附魔"
const INSP_W := 1160.0
const INSP_H := 680.0
const INSP_PAD := 20.0
const INSP_TOP_H := 58.0
const INSP_LEFT_W := 360.0
const INSP_BODY_H := 590.0

signal inspect_closed

## 条件浮层的可点击命中节点（唯一接收鼠标的子节点；绘制仍由主窗完成，保持层级一致）。
class CondHit extends Control:
	var tip = null

	func _gui_input(ev: InputEvent) -> void:
		if tip != null:
			tip._cond_input(ev)
			accept_event()

## 右键大号检视层：全屏铺满、z_index=70，所有展示内容由 rm_tooltip 主持绘制。
class InspectLayer extends Control:
	var tip = null

	func _draw() -> void:
		if tip != null:
			tip._draw_inspect(self)

	func _gui_input(ev: InputEvent) -> void:
		if tip != null:
			tip._inspect_input(ev)
		accept_event()

var _sections: Array[Dictionary] = []
var _gloss: Array[Dictionary] = []
var _rect: Rect2 = Rect2()
var _gloss_rect: Rect2 = Rect2()
var _accent: Color = R.CYAN
var _cond_hit: CondHit = null
var _cond_rect: Rect2 = Rect2()
var _cond_rows: Array[Dictionary] = []
var _cond_uid: int = -1
var _cond_on_pick: Callable = Callable()
var _cond_hover: int = -1
var _cond_visible: bool = false

# 检视面板状态
var _inspect_layer: InspectLayer = null
var _inspect_open: bool = false
var _insp_info: Dictionary = {}
var _insp_run: RefCounted = null
var _insp_sim: RefCounted = null
var _insp_kind: String = ""
var _insp_item: Dictionary = {}
var _insp_iid: String = ""
var _insp_def: Dictionary = {}
var _insp_skill_def: Dictionary = {}
var _insp_skill: Dictionary = {}
var _insp_talent_id: String = ""
var _insp_sim_item: Dictionary = {}
var _insp_tiers: Array[int] = []
var _insp_enchants: Array[String] = []
var _insp_tier: int = 0
var _insp_enchant: String = ""
var _insp_btns: Array[Dictionary] = []
var _insp_hover: int = -1
var _insp_sections: Array[Dictionary] = []
var _insp_gloss: Array[String] = []
var _insp_fs: int = 15
var _insp_xfs: int = 14
var _insp_tfs: int = 13
var _insp_total: float = 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_as_relative = false
	z_index = 60
	visible = false
	_cond_hit = CondHit.new()
	_cond_hit.tip = self
	_cond_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	_cond_hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_cond_hit.z_as_relative = false
	_cond_hit.z_index = 65
	_cond_hit.visible = false
	add_child(_cond_hit)
	_inspect_layer = InspectLayer.new()
	_inspect_layer.tip = self
	_inspect_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_inspect_layer.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_inspect_layer.z_as_relative = false
	_inspect_layer.z_index = 70
	_inspect_layer.visible = false
	add_child(_inspect_layer)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inspect_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## 悬浮窗 / 条件浮层 / 检视层三者任一需要显示时保持节点可见（子层随之显示）。
func _sync_visible() -> void:
	visible = _inspect_open or _cond_visible or not _sections.is_empty()

# ── 公开接口：悬浮窗 ──────────────────────────────────────────────────────────
func show_info(info: Dictionary, anchor_rect: Rect2, run: RefCounted, sim: RefCounted) -> void:
	_sections.clear()
	_gloss.clear()
	var kind: String = str(info.get("kind", "none"))
	_accent = R.CYAN
	match kind:
		"item", "offer", "boss_drop":
			_build_item(info, run, sim)
		"talent", "trainer_talent":
			_accent = R.VIOLET
			_build_talent(info, run)
		"boss_skill":
			_accent = R.RED
			_build_boss_skill(info, sim)
		"boss_talent":
			_accent = R.RED
			_build_boss_talent(info)
		"status":
			_build_status(info)
	if _sections.is_empty():
		hide_tooltip()
		return
	_layout(anchor_rect)
	if kind != "status":
		_scan_glossary()
		_layout_glossary()
	_sync_visible()
	queue_redraw()

func hide_tooltip() -> void:
	_sections.clear()
	_gloss.clear()
	_gloss_rect = Rect2()
	_sync_visible()
	queue_redraw()

## 点击 TACTIC 响应技能：在技能旁弹出轻量条件切换菜单；点选后回调 on_pick.call(uid, cond)。
func show_condition_picker(uid: int, item: Dictionary, anchor_rect: Rect2, on_pick: Callable) -> void:
	if get_parent() != null:
		get_parent().move_child(self, get_parent().get_child_count() - 1)
	_cond_rows.clear()
	var def: Dictionary = D.ITEMS.get(str(item.get("item_id", "")), {})
	var conds: Array = def.get("selectable_conditions", [])
	if conds.is_empty():
		hide_condition_picker()
		return
	var cur: String = str(item.get("condition", ""))
	if cur == "":
		cur = str(def.get("default_condition", ""))
	var max_w: float = 0.0
	for c in conds:
		if item.get("row", -1) == 0 and str(c).begins_with("ALLY_ABOVE"): continue
		var label: String = str(D.CONDITION_LABELS.get(str(c), str(c)))
		_cond_rows.append({"cond": str(c), "text": label, "on": str(c) == cur})
		max_w = maxf(max_w, R._tw(label, 14) + 44.0)
	var w: float = clampf(max_w + COND_PAD * 2.0, 280.0, 520.0)
	var h: float = COND_PAD * 2.0 + COND_TITLE_H + COND_ROW_H * float(_cond_rows.size())
	var x: float = anchor_rect.end.x + 8.0
	if x + w > 1912.0:
		x = anchor_rect.position.x - 8.0 - w
	x = clampf(x, 8.0, 1912.0 - w)
	_cond_rect = Rect2(x, clampf(anchor_rect.position.y, 8.0, 1072.0 - h), w, h)
	_cond_uid = uid
	_cond_on_pick = on_pick
	_cond_hover = -1
	_cond_visible = true
	_cond_hit.position = _cond_rect.position
	_cond_hit.size = _cond_rect.size
	_cond_hit.visible = true
	_sync_visible()
	queue_redraw()

func hide_condition_picker() -> void:
	_cond_visible = false
	_cond_rows.clear()
	_cond_uid = -1
	_cond_on_pick = Callable()
	_cond_hover = -1
	if _cond_hit != null:
		_cond_hit.visible = false
	_sync_visible()
	queue_redraw()

# ── 公开接口：右键大号检视面板 ────────────────────────────────────────────────
func show_inspect(info: Dictionary, run: RefCounted, sim: RefCounted) -> void:
	if get_parent() != null:
		get_parent().move_child(self, get_parent().get_child_count() - 1)
	_inspect_layer.position = Vector2.ZERO
	_inspect_layer.size = Vector2(1920.0, 1080.0)
	var kind: String = str(info.get("kind", "none"))
	if not (kind in ["item", "offer", "boss_drop", "talent", "trainer_talent", "boss_skill", "boss_talent"]):
		return
	if _cond_visible:
		hide_condition_picker()
	_sections.clear()
	_gloss.clear()
	_gloss_rect = Rect2()
	_insp_info = info
	_insp_run = run
	_insp_sim = sim
	_insp_kind = kind
	_insp_item = {}
	_insp_iid = ""
	_insp_def = {}
	_insp_skill_def = {}
	_insp_skill = {}
	_insp_talent_id = ""
	_insp_sim_item = {}
	_insp_tiers.clear()
	_insp_enchants.clear()
	_insp_hover = -1
	match kind:
		"item", "offer", "boss_drop":
			var it: Dictionary = info.get("item", {})
			if it.is_empty():
				it = {"item_id": str(info.get("item_id", "")), "tier": int(info.get("tier", 0)), "enchant": str(info.get("enchant", ""))}
			_insp_item = it
			_insp_iid = str(it.get("item_id", ""))
			_insp_def = D.ITEMS.get(_insp_iid, {})
			if _insp_def.is_empty():
				return
			var si: Dictionary = info.get("sim_item", {})
			if si.is_empty() and run != null and sim != null and int(it.get("uid", -1)) >= 0:
				for x in sim.items:
					if int(x.get("uid", -2)) == int(it.get("uid", -1)):
						si = x
						break
			_insp_sim_item = si
			var min_t: int = clampi(int(_insp_def.get("min_tier", 0)), 0, 3)
			for t in range(min_t, 4):
				_insp_tiers.append(t)
			_insp_tier = clampi(int(it.get("tier", info.get("tier", min_t))), min_t, 3)
			var en0: String = str(it.get("enchant", si.get("enchant", "")))
			_insp_enchant = en0 if D.ENCHANTS.has(en0) else ""
			_insp_enchants.append("")
			for eid in ENCH_ORDER:
				_insp_enchants.append(eid)
		"talent", "trainer_talent":
			_insp_skill_def = D.SKILLS.get(str(info.get("skill_id", info.get("id", ""))), {})
			if _insp_skill_def.is_empty():
				return
			var st: int = clampi(int(_insp_skill_def.get("starting_tier", 0)), 0, 3)
			for t in range(st, 4):
				_insp_tiers.append(t)
			var owned: int = -1
			var row: int = int(info.get("row", 0))
			if run != null and row >= 0 and row < run.roster.size():
				for e in run.roster[row].get("skills", []):
					if _entry_id(e) == str(_insp_skill_def.get("id", info.get("skill_id", ""))):
						owned = _entry_tier(e)
						break
			var t0: int = int(info.get("tier", -1))
			if t0 < 0:
				t0 = owned if owned >= 0 else st
			_insp_tier = clampi(t0, st, 3)
		"boss_skill":
			_insp_skill = info.get("skill", {})
			if _insp_skill.is_empty():
				return
		"boss_talent":
			_insp_talent_id = str(info.get("talent_id", ""))
			if not D.BOSS_TALENTS.has(_insp_talent_id):
				return
	_inspect_open = true
	_inspect_layer.visible = true
	_rebuild_inspect()
	_sync_visible()
	queue_redraw()

func hide_inspect() -> void:
	if not _inspect_open:
		return
	_inspect_open = false
	_insp_hover = -1
	_insp_sections.clear()
	_insp_gloss.clear()
	if _inspect_layer != null:
		_inspect_layer.visible = false
	_sync_visible()
	queue_redraw()
	emit_signal("inspect_closed")

func is_inspect_open() -> bool:
	return _inspect_open

# ── 输入路由 ──────────────────────────────────────────────────────────────────
func _input(ev: InputEvent) -> void:
	if _inspect_open:
		# 检视层：Esc / 再次右键关闭（关闭后本次事件不再传给其它层）。
		if ev is InputEventKey and (ev as InputEventKey).pressed and (ev as InputEventKey).keycode == KEY_ESCAPE:
			hide_inspect()
			get_viewport().set_input_as_handled()
			return
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
			hide_inspect()
			get_viewport().set_input_as_handled()
			return
		return
	if not _cond_visible:
		return
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not _cond_rect.has_point(mb.position):
			hide_condition_picker()

func _cond_input(ev: InputEvent) -> void:
	if not _cond_visible:
		return
	if ev is InputEventMouseMotion:
		var hov: int = _cond_row_at((ev as InputEventMouseMotion).position)
		if hov != _cond_hover:
			_cond_hover = hov
			queue_redraw()
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var idx: int = _cond_row_at(mb.position)
			if idx >= 0:
				_pick_cond(idx)

func _cond_row_at(pos: Vector2) -> int:
	var top: float = COND_PAD + COND_TITLE_H
	if pos.y < top: return -1
	var idx: int = int((pos.y - top) / COND_ROW_H)
	return idx if idx < _cond_rows.size() else -1

func _pick_cond(idx: int) -> void:
	var cond: String = str(_cond_rows[idx].get("cond", ""))
	var cb: Callable = _cond_on_pick
	var uid: int = _cond_uid
	hide_condition_picker()
	if cb.is_valid():
		cb.call(uid, cond)

func _inspect_input(ev: InputEvent) -> void:
	if not _inspect_open:
		return
	if ev is InputEventMouseMotion:
		var hov: int = _inspect_btn_at((ev as InputEventMouseMotion).position)
		if hov != _insp_hover:
			_insp_hover = hov
			_inspect_layer.queue_redraw()
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			hide_inspect()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var idx: int = _inspect_btn_at(mb.position)
			if idx >= 0:
				_click_insp_btn(idx)
			elif not _card_rect().has_point(mb.position):
				hide_inspect()

func _inspect_btn_at(pos: Vector2) -> int:
	for i in _insp_btns.size():
		var b: Dictionary = _insp_btns[i]
		if str(b.get("kind", "")) == "label":
			continue
		if (b.rect as Rect2).has_point(pos):
			return i
	return -1

func _click_insp_btn(idx: int) -> void:
	var b: Dictionary = _insp_btns[idx]
	match str(b.get("kind", "")):
		"close":
			hide_inspect()
		"tier":
			var t: int = int(b.get("id", 0))
			if t != _insp_tier:
				_insp_tier = t
				_rebuild_inspect()
		"ench":
			var e: String = str(b.get("id", ""))
			if e != _insp_enchant:
				_insp_enchant = e
				_rebuild_inspect()

# ── 悬浮内容构建 ──────────────────────────────────────────────────────────────
func _build_item(info: Dictionary, run, sim) -> void:
	var item: Dictionary = info.get("item", {})
	if item.is_empty():
		item = {"item_id": str(info.get("item_id", "")), "tier": int(info.get("tier", 0)), "enchant": str(info.get("enchant", ""))}
	var iid: String = str(item.get("item_id", ""))
	if not D.ITEMS.has(iid): return
	var def: Dictionary = D.ITEMS[iid]
	var t: int = clampi(int(item.get("tier", info.get("tier", 0))), 0, D.TIER_NAMES.size() - 1)
	var si: Dictionary = info.get("sim_item", {})
	if si.is_empty() and run != null and sim != null and int(item.get("uid", -1)) >= 0:
		for x in sim.items:
			if int(x.get("uid", -2)) == int(item.get("uid", -1)):
				si = x
				break
	if si.is_empty(): si = item
	var en: Dictionary = {}
	var en_id: String = str(item.get("enchant", si.get("enchant", "")))
	if D.ENCHANTS.has(en_id): en = D.ENCHANTS[en_id]
	_accent = D.CATEGORY_COLORS.get(str(def.get("category", "")), R.CYAN)
	_sections.append({"t": "chips", "items": [
		{"text": str(SIZE_NAMES.get(int(def.get("size", 1)), "小型")), "color": R.MUTED},
		{"text": str(CAT_NAMES.get(str(def.get("category", "")), "技能")), "color": _accent},
		{"text": str(ARCH_NAMES.get(str(def.get("pool_role", "")), str(R.ROLES.get(str(def.get("pool_role", "")), "通用")))), "color": R.VIOLET},
		{"text": D.TIER_NAMES[t] + "阶", "color": D.TIER_COLORS[t]}]})
	_sections.append({"t": "title", "text": str(def.get("name", iid)), "color": R.TEXT,
		"badge": ({"text": "【" + str(en.get("name", "")) + "】", "color": en.get("color", R.GOLD)} if not en.is_empty() else {})})
	if str(def.get("trigger_mode", "")) == "CONDITION":
		var cur: String = _cur_cond(def, item if str(item.get("condition", "")) != "" else si)
		_sections.append({"t": "enchant", "text": "当前触发条件：" + _fw(str(D.CONDITION_LABELS.get(cur, cur))), "color": R.BURN})
	_sections.append({"t": "trig", "items": _trigger_pills(iid, def, t, si, item.get("mods", {}), sim)})
	_sections.append({"t": "body", "text": _fw(E.format_desc(iid, t, si, sim)), "color": R.TEXT})
	var extra: String = _fw(E.format_extra(iid, t))
	if extra != "": _sections.append({"t": "box", "text": extra, "color": R.VIOLET})
	if not en.is_empty():
		_sections.append({"t": "enchant", "text": "【附魔·" + str(en.get("name", "")) + "】" + _enchant_text(en, t), "color": en.get("color", R.GOLD)})
	_sections.append(_hover_hint())

func _build_talent(info: Dictionary, run) -> void:
	var sid: String = str(info.get("skill_id", info.get("id", "")))
	if not D.SKILLS.has(sid): return
	var def: Dictionary = D.SKILLS[sid]
	var row: int = int(info.get("row", 0))
	var owned: int = -1
	if run != null and row >= 0 and row < run.roster.size():
		for e in run.roster[row].get("skills", []):
			if _entry_id(e) == sid:
				owned = _entry_tier(e)
				break
	var t: int = int(info.get("tier", -1))
	if t < 0: t = owned if owned >= 0 else int(def.get("starting_tier", 0))
	t = clampi(t, 0, D.TIER_NAMES.size() - 1)
	var start_t: int = clampi(int(def.get("starting_tier", 0)), 0, 3)
	var is_trainer: bool = str(info.get("kind", "")) == "trainer_talent"
	var tags: Array = [
		{"text": "导师天赋" if is_trainer else "个人天赋", "color": R.VIOLET},
		{"text": str(TAG_NAMES.get(str(def.get("tag", "")), "通用")), "color": R.CYAN},
		{"text": D.TIER_NAMES[t] + "阶", "color": D.TIER_COLORS[t]}]
	var role: String = str(def.get("role", ""))
	if role != "": tags.append({"text": str(ROLE_NAMES.get(role, "职业专属")), "color": R.GOLD})
	if is_trainer and owned >= 0:
		tags.append({"text": "可升阶" if t > owned else "已拥有", "color": R.GOLD})
	_sections.append({"t": "chips", "items": tags})
	_sections.append({"t": "title", "text": str(def.get("name", sid)), "color": R.TEXT, "badge": {}})
	_sections.append({"t": "trig", "items": [
		{"text": "被动", "color": R.GREEN, "sz": 22},
		{"text": "起始 " + D.TIER_NAMES[start_t] + "阶", "color": R.VIOLET, "sz": 15},
		{"text": D.TIER_NAMES[t] + "阶", "color": D.TIER_COLORS[t], "sz": 15}]})
	_sections.append({"t": "body", "text": _fw(D.format_skill_desc(sid, t)), "color": R.TEXT})
	_sections.append(_hover_hint())

func _build_boss_skill(info: Dictionary, sim = null) -> void:
	var sk: Dictionary = info.get("skill", {})
	if sk.is_empty(): return
	var resp: bool = str(sk.get("trigger_mode", "")) == "RESPONSE"
	_sections.append({"t": "chips", "items": [
		{"text": "首领技能", "color": R.RED},
		{"text": "目标 " + R.skill_target_text(sk, sim), "color": R.MUTED},
		{"text": "响应" if resp else ("大招" if bool(sk.get("is_ultimate", false)) else "常规"), "color": R.RED}]})
	_sections.append({"t": "title", "text": str(sk.get("name", "首领技能")), "color": R.RED, "badge": {}})
	_sections.append({"t": "trig", "items": _boss_triggers(sk, resp)})
	_sections.append({"t": "body", "text": _fw(_boss_skill_parts(sk, resp)), "color": R.TEXT})
	for n in _boss_threat_notes(sk, sim): _sections.append(n)
	_sections.append(_hover_hint())

## 首领技能悬停/检视时的实时威胁补充：嘲讽改打目标、二阶段危险列；无则不加行。
func _boss_threat_notes(sk: Dictionary, sim) -> Array:
	var out: Array = []
	if sim == null: return out
	if str(sk.get("target", "HATE_TARGET")) == "HATE_TARGET":
		var h: Dictionary = sim.get_hate_target()
		if not h.is_empty() and float(h.get("taunt_t", 0.0)) > 0.0:
			out.append({"t": "box", "text": "嘲讽生效：本次攻击改打 %d号位（%s）。" % [int(h.get("row", 0)) + 1, str(h.get("name", ""))], "color": R.RED})
	var p2d: Array = (sim.boss.get("phase2_def", {}) as Dictionary).get("danger_cols", [])
	if not p2d.is_empty() and int(sim.boss.get("phase_idx", 1)) < 2:
		var cs: Array[String] = []
		for d in p2d: cs.append("C%d" % (int(d) + 1))
		out.append({"t": "box", "text": "二阶段危险列：" + " / ".join(cs), "color": R.VIOLET})
	return out

func _build_boss_talent(info: Dictionary) -> void:
	var tid: String = str(info.get("talent_id", ""))
	var def: Dictionary = D.BOSS_TALENTS.get(tid, {})
	if def.is_empty(): return
	_sections.append({"t": "chips", "items": [{"text": "首领天赋", "color": R.RED}, {"text": "永久被动", "color": R.MUTED}]})
	_sections.append({"t": "title", "text": str(def.get("name", tid)), "color": R.RED, "badge": {}})
	_sections.append({"t": "trig", "items": [{"text": "永久被动", "color": R.GREEN, "sz": 22}]})
	_sections.append({"t": "body", "text": _fw(str(def.get("desc", ""))), "color": R.TEXT})
	_sections.append(_hover_hint())

## 战中状态悬停：归属 + 类型 + 状态名 + 当前层数/剩余秒数 + 与 rm_sim.gd 一致的效果说明。
func _build_status(info: Dictionary) -> void:
	var key: String = str(info.get("status_key", ""))
	var is_boss: bool = str(info.get("target", "")) == "boss"
	var col: Color = R.RED if is_boss else R.CYAN
	var state: String = key
	var kind: String = "减益"
	var desc: String = ""
	var val: int = int(info.get("value", 0))
	var sec: float = float(info.get("sec", 0.0))
	match key:
		"burn":
			state = "灼烧"; col = R.BURN
			desc = "每秒造成等同于层数的伤害，随后衰减 1 层；持有护盾时该伤害减半。"
		"poison":
			state = "剧毒"; col = R.POISON
			desc = "每秒无视护盾扣除等同于层数的生命，且不衰减。"
		"regen":
			state = "再生"; col = R.GREEN; kind = "增益"
			desc = "每秒回复等同于层数的生命。"
		"vuln":
			state = "易伤"; col = R.RED
			desc = "每层使直接受伤害 +25％，当前共 +%d％；剩余秒数归零时层数清空。" % (val * 25)
		"exposed":
			state = "暴露"; col = R.GOLD
			desc = "剩余秒数内暂停首领技能推进，且首领受伤害 +35％。"
		"taunt":
			state = "嘲讽"; col = R.CYAN; kind = "仇恨机制"
			desc = "强制首领的单体仇恨转向本角色，剩余秒数结束后失效。"
		"hate":
			state = "仇恨"; col = R.RED; kind = "仇恨机制"
			desc = "首领当前的单体仇恨目标：默认选取最前排存活队友，可被嘲讽接管。"
	_accent = col
	var tname: String = str(info.get("target_name", ""))
	if tname == "":
		tname = "首领" if is_boss else "队友"
	var kind_col: Color = R.VIOLET if kind == "仇恨机制" else (R.GREEN if kind == "增益" else R.RED)
	_sections.append({"t": "chips", "items": [
		{"text": ("首领状态 · " if is_boss else "队友状态 · ") + tname, "color": R.RED if is_boss else R.CYAN},
		{"text": kind, "color": kind_col}]})
	_sections.append({"t": "title", "text": state, "color": col, "badge": {}})
	var pills: Array = []
	if val > 0:
		pills.append({"text": "%d 层" % val, "color": col, "sz": 22})
	if sec > 0.0:
		pills.append({"text": "%.1f 秒" % sec, "color": col, "sz": 22})
	if pills.is_empty():
		pills.append({"text": "当前目标" if key == "hate" else "生效中", "color": col, "sz": 22})
	_sections.append({"t": "trig", "items": pills})
	_sections.append({"t": "body", "text": _fw(desc), "color": R.TEXT})

func _hover_hint() -> Dictionary:
	return {"t": "hint", "text": HOVER_HINT, "color": Color("#7C8FA8")}

func _boss_triggers(sk: Dictionary, resp: bool) -> Array:
	var out: Array = []
	if resp:
		out.append({"text": "响应 · %.1f 秒" % float(sk.get("internal_cd", 0.0)), "color": R.GOLD, "sz": 22})
	else:
		out.append({"text": "%.1f 秒" % float(sk.get("cooldown", 0.0)), "color": R.CYAN, "sz": 22})
	if float(sk.get("cast_time", 0.0)) > 0.0:
		out.append({"text": "吟唱 %.1f 秒" % float(sk.get("cast_time", 0.0)), "color": R.RED, "sz": 15})
	if int(sk.get("shield_break", 0)) > 0:
		out.append({"text": "破招盾 %d 格" % int(sk.get("shield_break", 0)), "color": R.VIOLET, "sz": 15})
	return out

func _boss_skill_parts(sk: Dictionary, resp: bool) -> String:
	var parts: Array[String] = []
	var fx: String = R._skill_fx(sk)
	if fx != "": parts.append(fx)
	if resp:
		var rc: String = str(sk.get("response_cond", ""))
		parts.append("响应条件：" + str(RESP_COND.get(rc, rc)))
		if sk.get("id") == "sentinel_jam_pulse": parts.append("减速累计触发最多的一列。")
	if float(sk.get("charge_up", 0.0)) > 0.0: parts.append("为上方相邻首领技能槽充能 %.1f 秒" % float(sk.get("charge_up", 0.0)))
	if float(sk.get("haste_up", 0.0)) > 0.0: parts.append("为上方相邻首领技能槽加速 %.1f 秒" % float(sk.get("haste_up", 0.0)))
	if float(sk.get("boss_shield", 0.0)) > 0.0: parts.append("自身获得 %d 护盾" % int(roundf(float(sk.get("boss_shield", 0.0)))))
	if float(sk.get("boss_regen", 0.0)) > 0.0: parts.append("自身获得 %d 层再生" % int(roundf(float(sk.get("boss_regen", 0.0)))))
	if float(sk.get("clear_shield", 0.0)) > 0.0: parts.append("清空目标护盾")
	if bool(sk.get("is_ultimate", false)): parts.append("大招：需要破招或打断")
	if parts.is_empty(): parts.append("常规攻击")
	return "；".join(parts) + "。"

# ── 通用数值 / 文本辅助 ───────────────────────────────────────────────────────
func _fw(text_val: String) -> String:
	return text_val.replace("%", "％")

func _entry_id(e: Variant) -> String:
	return str((e as Dictionary).get("id", "")) if e is Dictionary else str(e)

func _entry_tier(e: Variant) -> int:
	var st: int = int(D.SKILLS.get(_entry_id(e), {}).get("starting_tier", 0))
	return clampi(int((e as Dictionary).get("tier", st)) if e is Dictionary else st, 0, D.TIER_NAMES.size() - 1)

## 技能触发大胶囊：22px 粗体（冷却/被动/条件）+ 紧随其后的暴击/弹药小胶囊。
func _trigger_pills(iid: String, def: Dictionary, tier: int, si: Dictionary, mods: Dictionary = {}, sim = null) -> Array:
	var mode: String = str(def.get("trigger_mode", "CD"))
	var cd: float = D.effective_cd(iid, tier, mods)
	var out: Array = []
	if mode == "PASSIVE":
		out.append({"text": "被动", "color": R.GREEN, "sz": 22})
	elif mode == "CONDITION":
		var icd: float = float(def.get("internal_cd", 0.0))
		out.append({"text": "条件 · 冷却 %.1f 秒" % icd if icd > 0.0 else "条件触发", "color": R.BURN, "sz": 22})
	else:
		out.append({"text": "%.1f 秒" % cd, "color": R.CYAN, "sz": 22})
	var h: Dictionary = sim._hero_by_row(si.get("row", -1)) if sim != null else {}
	var rate := E.crit_chance(si, h, sim)
	var crit_text := "暴击 %d％" % roundi(rate * 100.0) if rate <= 1.0 else "必暴 ×%.2f" % E.crit_mult(h, si, sim)
	out.append({"text": crit_text, "color": R.VIOLET, "sz": 15})
	var amax: int = int(si.get("ammo_max", def.get("ammo_max", 0)))
	if amax > 0:
		var acur: int = int(si.get("ammo", amax))
		out.append({"text": "弹药 %d/%d" % [acur, amax], "color": (R.RED if acur <= 0 else R.CYAN), "sz": 15})
	return out

func _enchant_text(en: Dictionary, t: int) -> String:
	var desc: String = str(en.get("desc", ""))
	var vals: Array = en.get("t_val", [])
	if vals.size() == D.TIER_NAMES.size():
		var parts: Array[String] = []
		for v in vals: parts.append(str(v))
		var needle: String = "/".join(parts)
		if desc.contains(needle): desc = desc.replace(needle, str(vals[t]))
	return _fw(desc)

## 当前条件（悬浮窗只显示这一条；条件技的其余变体与例外仅在右键检视中列出）。
func _cur_cond(def: Dictionary, holder: Dictionary) -> String:
	var cur: String = str(holder.get("condition", ""))
	return cur if cur != "" else str(def.get("default_condition", ""))

## 检视面板的全部可用条件：当前条件 ●（当前），其余 ○；带 cond_fmt 的条件附上该条件的实际效果。
func _cond_list_text(def: Dictionary, item: Dictionary, tier: int = -1) -> String:
	if str(def.get("trigger_mode", "")) != "CONDITION":
		return ""
	var conds: Array = def.get("selectable_conditions", [])
	if conds.is_empty():
		return ""
	var cur: String = _cur_cond(def, item)
	var cf: Dictionary = def.get("cond_fmt", {})
	var iid: String = str(def.get("id", ""))
	var lines: Array[String] = ["全部可用条件（单击技能可切换）：" if conds.size() > 1 else "触发条件："]
	for c in conds:
		var on: bool = str(c) == cur
		var label: String = str(D.CONDITION_LABELS.get(str(c), str(c)))
		if tier >= 0 and cf.has(str(c)):
			label += "：" + _fw(E.format_desc(iid, tier, {"condition": str(c)}, null))
		lines.append(("● " if on else "○ ") + label + ("（当前）" if on else ""))
	return "\n".join(lines)

func _deep(col: Color) -> Color:
	return Color(col.r * 0.70, col.g * 0.70, col.b * 0.70)

# ── 检视内容构建 ──────────────────────────────────────────────────────────────
func _rebuild_inspect() -> void:
	_insp_sections.clear()
	_insp_gloss.clear()
	match _insp_kind:
		"item", "offer", "boss_drop":
			_build_insp_item()
		"talent", "trainer_talent":
			_build_insp_talent()
		"boss_skill":
			_build_insp_boss_skill()
		"boss_talent":
			_build_insp_boss_talent()
	_scan_insp_gloss()
	if not _insp_gloss.is_empty():
		_insp_sections.append({"t": "gloss", "words": _insp_gloss})
	_layout_inspect()
	_layout_buttons()
	if _inspect_layer != null:
		_inspect_layer.queue_redraw()

func _build_insp_item() -> void:
	var iid: String = _insp_iid
	var def: Dictionary = _insp_def
	var t: int = _insp_tier
	var min_t: int = clampi(int(def.get("min_tier", 0)), 0, 3)
	var cat_col: Color = D.CATEGORY_COLORS.get(str(def.get("category", "")), R.CYAN)
	_insp_sections.append({"t": "chips", "items": [
		{"text": str(SIZE_NAMES.get(int(def.get("size", 1)), "小型")), "color": R.MUTED},
		{"text": str(CAT_NAMES.get(str(def.get("category", "")), "技能")), "color": cat_col},
		{"text": str(ARCH_NAMES.get(str(def.get("pool_role", "")), "通用")), "color": R.VIOLET},
		{"text": "预览 " + D.TIER_NAMES[t] + "阶", "color": D.TIER_COLORS[t]},
		{"text": "起始 " + D.TIER_NAMES[min_t] + "阶", "color": R.MUTED}]})
	_insp_sections.append({"t": "sp", "h": 8.0})
	var badge: Dictionary = {}
	if _insp_enchant != "":
		var en_b: Dictionary = D.ENCHANTS.get(_insp_enchant, {})
		badge = {"text": "【" + str(en_b.get("name", "")) + "】", "color": en_b.get("color", R.GOLD)}
	_insp_sections.append({"t": "title", "text": str(def.get("name", iid)), "color": R.TEXT, "badge": badge})
	_insp_sections.append({"t": "sp", "h": 6.0})
	var pre_si: Dictionary = _insp_preview_sim()
	_insp_sections.append({"t": "trig", "items": _trigger_pills(iid, def, t, pre_si, _insp_item.get("mods", {}), _insp_sim)})
	_insp_sections.append({"t": "sp", "h": 8.0})
	_insp_sections.append({"t": "body", "text": _fw(E.format_desc(iid, t, pre_si, _insp_sim)), "color": R.TEXT})
	var cond_txt: String = _cond_list_text(def, _insp_item, t)
	if cond_txt != "":
		_insp_sections.append({"t": "sp", "h": 6.0})
		_insp_sections.append({"t": "box", "text": _fw(cond_txt), "color": R.BURN})
	var extra: String = _fw(E.format_extra(iid, t))
	if extra != "":
		_insp_sections.append({"t": "sp", "h": 6.0})
		_insp_sections.append({"t": "box", "text": extra, "color": R.VIOLET})
	if _insp_enchant != "":
		var en_n: Dictionary = D.ENCHANTS.get(_insp_enchant, {})
		_insp_sections.append({"t": "sp", "h": 6.0})
		_insp_sections.append({"t": "note", "text": "【附魔·" + str(en_n.get("name", "")) + "（" + D.TIER_NAMES[t] + "阶 · " + str(en_n.get("altar", "")) + "）】" + _enchant_text(en_n, t), "color": en_n.get("color", R.GOLD)})
	else:
		_insp_sections.append({"t": "sp", "h": 6.0})
		_insp_sections.append({"t": "hint", "text": "当前未预览附魔，点击上方附魔按钮即可预览对应效果", "color": Color("#7C8FA8")})
	var ptxt: String = _price_text(def, iid, t)
	if ptxt != "":
		_insp_sections.append({"t": "sp", "h": 8.0})
		_insp_sections.append({"t": "price", "text": ptxt, "color": R.GOLD_INK})

func _build_insp_talent() -> void:
	var sid: String = str(_insp_skill_def.get("id", ""))
	var def: Dictionary = _insp_skill_def
	var t: int = _insp_tier
	var st: int = clampi(int(def.get("starting_tier", 0)), 0, 3)
	var is_trainer: bool = _insp_kind == "trainer_talent"
	var chips: Array = [
		{"text": "导师天赋" if is_trainer else "个人天赋", "color": R.VIOLET},
		{"text": str(TAG_NAMES.get(str(def.get("tag", "")), "通用")), "color": R.CYAN},
		{"text": "预览 " + D.TIER_NAMES[t] + "阶", "color": D.TIER_COLORS[t]},
		{"text": "起始 " + D.TIER_NAMES[st] + "阶", "color": R.MUTED}]
	var role: String = str(def.get("role", ""))
	if role != "": chips.append({"text": str(ROLE_NAMES.get(role, "职业专属")), "color": R.GOLD})
	_insp_sections.append({"t": "chips", "items": chips})
	_insp_sections.append({"t": "sp", "h": 8.0})
	_insp_sections.append({"t": "title", "text": str(def.get("name", sid)), "color": R.TEXT, "badge": {}})
	_insp_sections.append({"t": "sp", "h": 6.0})
	_insp_sections.append({"t": "trig", "items": [
		{"text": "被动", "color": R.GREEN, "sz": 22},
		{"text": "四阶成长", "color": R.VIOLET, "sz": 15},
		{"text": "起始 " + D.TIER_NAMES[st] + "阶", "color": R.MUTED, "sz": 15}]})
	_insp_sections.append({"t": "sp", "h": 8.0})
	_insp_sections.append({"t": "body", "text": _fw(D.format_skill_desc(sid, t)), "color": R.TEXT})
	_insp_sections.append({"t": "sp", "h": 8.0})
	var rows: Array = []
	for k in range(st, 4):
		rows.append({"name": D.TIER_NAMES[k] + "阶", "desc": _fw(D.format_skill_desc(sid, k)), "color": D.TIER_COLORS[k], "selected": k == t})
	_insp_sections.append({"t": "table", "title": "四阶个人天赋对比 · 起始 " + D.TIER_NAMES[st] + "阶 → 钻石阶（点选上方品阶即时切换）", "rows": rows, "name_w": 56.0})

func _build_insp_boss_skill() -> void:
	var sk: Dictionary = _insp_skill
	var resp: bool = str(sk.get("trigger_mode", "")) == "RESPONSE"
	_insp_sections.append({"t": "chips", "items": [
		{"text": "首领技能", "color": R.RED},
		{"text": "目标 " + R.skill_target_text(sk, _insp_sim), "color": R.MUTED},
		{"text": "响应" if resp else ("大招" if bool(sk.get("is_ultimate", false)) else "常规"), "color": R.RED}]})
	_insp_sections.append({"t": "sp", "h": 8.0})
	_insp_sections.append({"t": "title", "text": str(sk.get("name", "首领技能")), "color": R.RED, "badge": {}})
	_insp_sections.append({"t": "sp", "h": 6.0})
	_insp_sections.append({"t": "trig", "items": _boss_triggers(sk, resp)})
	_insp_sections.append({"t": "sp", "h": 8.0})
	_insp_sections.append({"t": "body", "text": _fw(_boss_skill_parts(sk, resp)), "color": R.TEXT})
	for n in _boss_threat_notes(sk, _insp_sim):
		_insp_sections.append({"t": "sp", "h": 6.0})
		_insp_sections.append(n)

func _build_insp_boss_talent() -> void:
	var td: Dictionary = D.BOSS_TALENTS.get(_insp_talent_id, {})
	_insp_sections.append({"t": "chips", "items": [{"text": "首领天赋", "color": R.RED}, {"text": "永久被动", "color": R.MUTED}]})
	_insp_sections.append({"t": "sp", "h": 8.0})
	_insp_sections.append({"t": "title", "text": str(td.get("name", _insp_talent_id)), "color": R.RED, "badge": {}})
	_insp_sections.append({"t": "sp", "h": 6.0})
	_insp_sections.append({"t": "trig", "items": [{"text": "永久被动", "color": R.GREEN, "sz": 22}]})
	_insp_sections.append({"t": "sp", "h": 8.0})
	_insp_sections.append({"t": "body", "text": _fw(str(td.get("desc", ""))), "color": R.TEXT})

func _price_text(def: Dictionary, iid: String, tier: int) -> String:
	if bool(def.get("is_core", false)):
		return "核心技能 · 不可出售"
	if str(_insp_kind) == "offer" or _insp_info.has("price") or _insp_info.has("shop_price"):
		var price: int = int(_insp_info.get("price", _insp_info.get("shop_price", 0)))
		var txt: String = ("研习价 %d 金" % price) if price > 0 else "可研习"
		if bool(_insp_info.get("upgrade", _insp_info.get("can_upgrade", false))): txt += " · ▲ 同阶可合升"
		return txt
	var sell: int = int(_insp_info.get("sell_gold", -1))
	if sell < 0 and _insp_run != null and _insp_run.has_method("item_sell_price"):
		sell = int(_insp_run.item_sell_price(iid, tier))
	return ("出售返还 %d 金" % sell) if sell > 0 else "不可出售"

func _insp_preview_item() -> Dictionary:
	var it: Dictionary = _insp_item.duplicate(true)
	it["item_id"] = _insp_iid
	it["tier"] = _insp_tier
	it["enchant"] = _insp_enchant
	return it

## 预览用 sim_item：保留实时成长值，剔除当前冷却/冻结/减速等战斗中瞬时状态，附魔按当前选择覆盖。
func _insp_preview_sim() -> Dictionary:
	var si: Dictionary = (_insp_sim_item if not _insp_sim_item.is_empty() else _insp_item).duplicate()
	for k in ["current_cd", "freeze_t", "haste_t", "slow_t", "trigger_lock"]:
		si.erase(k)
	if not si.is_empty() or _insp_enchant != "":
		si["enchant"] = _insp_enchant
	return si

func _scan_insp_gloss() -> void:
	var hay: String = ""
	for s in _insp_sections:
		if s.has("text"): hay += str(s.text) + " "
		if s.has("title"): hay += str(s.title) + " "
		if s.has("rows"):
			for row in s.rows:
				hay += str(row.get("name", "")) + " " + str(row.get("desc", "")) + " "
		if s.has("items"):
			for it in s.items: hay += str(it.get("text", "")) + " "
	match _insp_kind:
		"item", "offer", "boss_drop": hay += str(_insp_def.get("name", ""))
		"talent", "trainer_talent": hay += str(_insp_skill_def.get("name", ""))
		"boss_skill": hay += str(_insp_skill.get("name", ""))
		"boss_talent": hay += str((D.BOSS_TALENTS.get(_insp_talent_id, {}) as Dictionary).get("name", ""))
	var used: float = 58.0
	for w in D.GLOSSARY:
		if hay.contains(w):
			var pw: float = R._tw(str(w), 12) + 16.0
			if used + pw + 6.0 > 744.0: break
			_insp_gloss.append(str(w))
			used += pw + 6.0

# ── 悬浮排版 ──────────────────────────────────────────────────────────────────
func _text_h(text_val: String, sz: int, width: float, weight: int = 500) -> float:
	return D.ui_font(weight).get_multiline_string_size(text_val, HORIZONTAL_ALIGNMENT_LEFT, width, sz, -1, WRAP).y

func _layout(anchor_rect: Rect2) -> void:
	var inner_w: float = TW - PAD * 2.0
	var total: float = PAD * 2.0
	for s in _sections:
		match str(s.t):
			"chips": s["h"] = 22.0
			"title": s["h"] = 30.0
			"trig": s["h"] = 36.0
			"hint": s["h"] = 18.0
			"box", "enchant": s["h"] = _text_h(str(s.text), 14, inner_w - 22.0) + 16.0
			_: s["h"] = _text_h(str(s.text), 14, inner_w)
		total += float(s.h)
	total += GAP * float(maxi(0, _sections.size() - 1))
	var x: float = anchor_rect.end.x + 10.0
	if x + TW > 1920.0:
		x = anchor_rect.position.x - 10.0 - TW
	x = clampf(x, 8.0, 1920.0 - TW - 8.0)
	_rect = Rect2(x, clampf(anchor_rect.position.y, 8.0, 1072.0 - total), TW, total)

func _scan_glossary() -> void:
	var hay: String = ""
	for s in _sections:
		if s.has("text"): hay += str(s.text) + " "
		if s.has("items"):
			for it in s.items: hay += str(it.get("text", "")) + " "
	_gloss.clear()
	for w in D.GLOSSARY:
		if hay.contains(w):
			_gloss.append({"word": w, "desc": str(D.GLOSSARY[w])})
			if _gloss.size() >= 4: break

func _layout_glossary() -> void:
	if _gloss.is_empty(): return
	var inner_w: float = GW - 24.0
	var h: float = 12.0 + 18.0 + 6.0 + 12.0
	for i in _gloss.size():
		var dh: float = _text_h(str(_gloss[i].desc), 12, inner_w)
		_gloss[i]["h"] = 18.0 + dh
		h += float(_gloss[i].h) + (6.0 if i < _gloss.size() - 1 else 0.0)
	var pos: Vector2
	if _rect.end.y + 8.0 + h <= 1072.0:
		pos = Vector2(_rect.position.x, _rect.end.y + 8.0)
	elif _rect.position.x - 8.0 - GW >= 8.0:
		pos = Vector2(_rect.position.x - 8.0 - GW, _rect.position.y)
	elif _rect.end.x + 8.0 + GW <= 1912.0:
		pos = Vector2(_rect.end.x + 8.0, _rect.position.y)
	else:
		pos = Vector2(_rect.position.x, _rect.position.y - 8.0 - h)
	pos.x = clampf(pos.x, 8.0, 1912.0 - GW)
	pos.y = clampf(pos.y, 8.0, 1072.0 - h)
	_gloss_rect = Rect2(pos, Vector2(GW, h))

# ── 悬浮绘制 ──────────────────────────────────────────────────────────────────
func _draw() -> void:
	if not _sections.is_empty():
		_draw_main()
		if not _gloss.is_empty(): _draw_gloss()
	if _cond_visible:
		_draw_cond()

func _draw_main() -> void:
	R.rr(self, Rect2(_rect.position + Vector2(3.0, 4.0), _rect.size), Color(0.10, 0.20, 0.38, 0.16), 16.0)
	R.rr(self, _rect, R.CARD, 14.0, R.EDGE, 1.5)
	R.rr(self, Rect2(_rect.position.x, _rect.position.y + 14.0, 5.0, _rect.size.y - 28.0), _accent, 2.5)
	var x: float = _rect.position.x + PAD
	var inner_w: float = _rect.size.x - PAD * 2.0
	var y: float = _rect.position.y + PAD
	for s in _sections:
		_draw_section(s, x, y, inner_w)
		y += float(s.h) + GAP

func _draw_section(s: Dictionary, x: float, y: float, w: float) -> void:
	match str(s.t):
		"chips":
			var cx: float = x
			for it in s.items:
				var col: Color = it.color
				var cw: float = R._tw(str(it.text), 12) + 16.0
				R.rr(self, Rect2(cx, y, cw, 22.0), Color(col, 0.12), 11.0, Color(col, 0.55), 1.0)
				R.mid(self, Rect2(cx, y, cw, 22.0), str(it.text), 12, col, 700)
				cx += cw + 6.0
		"trig":
			_draw_trig(self, s.items, x, y, 36.0)
		"title":
			R.txt(self, Vector2(x, y + 22.0), str(s.text), 20, s.color, 800)
			var b: Dictionary = s.get("badge", {})
			if not b.is_empty():
				var bcol: Color = b.color
				var bw: float = R._tw(str(b.text), 13) + 14.0
				R.rr(self, Rect2(x + w - bw, y + 3.0, bw, 24.0), Color(bcol, 0.14), 8.0, Color(bcol, 0.8), 1.5)
				R.mid(self, Rect2(x + w - bw, y + 3.0, bw, 24.0), str(b.text), 13, bcol, 800)
		"body":
			_wrapped(str(s.text), x, y, w, 14, s.color)
		"box", "enchant":
			var col2: Color = s.color
			var bh: float = float(s.h)
			if str(s.t) == "box":
				R.rr(self, Rect2(x, y, w, bh), R.SURFACE_ALT, 8.0, R.EDGE, 1.0)
				R.rr(self, Rect2(x, y + 6.0, 3.0, bh - 12.0), Color(col2, 0.8), 1.5)
				_wrapped(str(s.text), x + 10.0, y + 8.0, w - 22.0, 14, R.TEXT)
			else:
				R.rr(self, Rect2(x, y, w, bh), Color(col2, 0.12), 8.0, Color(col2, 0.55), 1.2)
				R.rr(self, Rect2(x, y + 4.0, 4.0, bh - 8.0), col2, 2.0)
				_wrapped(str(s.text), x + 12.0, y + 8.0, w - 22.0, 14, col2.darkened(0.3))
		"hint":
			R.txt(self, Vector2(x, y + 13.0), str(s.text), 12, s.color, 500)

## 触发胶囊行（悬浮弹窗与检视面板共用）：22px 粗体深底白字，14–15px 小胶囊排在右侧。
func _draw_trig(c: CanvasItem, items: Array, x: float, y: float, big_h: float) -> void:
	var cx: float = x
	for it in items:
		var sz: int = int(it.get("sz", 15))
		var col: Color = it.get("color", R.CYAN)
		var txt_s: String = str(it.get("text", ""))
		var pw: float = R._tw(txt_s, sz) + (26.0 if sz >= 20 else 18.0)
		var hh: float = float(sz) + (14.0 if sz >= 20 else 12.0)
		var r: Rect2 = Rect2(cx, y + (big_h - hh) * 0.5, pw, hh)
		if sz >= 20:
			R.rr(c, r, _deep(col), hh * 0.5)
			R.mid(c, r, txt_s, sz, R.CARD, 800)
		else:
			R.rr(c, r, Color(col, 0.12), hh * 0.5, Color(col, 0.55), 1.0)
			R.mid(c, r, txt_s, sz, col.darkened(0.25), 700)
		cx += pw + 8.0

func _wrapped(text_val: String, x: float, y: float, w: float, sz: int, col: Color, weight: int = 500) -> void:
	_wrapped_c(self, text_val, x, y, w, sz, col, weight)

func _wrapped_c(c: CanvasItem, text_val: String, x: float, y: float, w: float, sz: int, col: Color, weight: int = 500) -> void:
	var f: Font = D.ui_font(weight)
	c.draw_multiline_string(f, Vector2(x, y + f.get_ascent(sz)), text_val, HORIZONTAL_ALIGNMENT_LEFT, w, sz, -1, col, WRAP)

func _draw_gloss() -> void:
	R.rr(self, Rect2(_gloss_rect.position + Vector2(3.0, 4.0), _gloss_rect.size), Color(0.10, 0.20, 0.38, 0.18), 14.0)
	R.rr(self, _gloss_rect, Color("#16243B"), 12.0, Color("#36527A"), 1.5)
	var x: float = _gloss_rect.position.x + 12.0
	var y: float = _gloss_rect.position.y + 12.0
	var w: float = _gloss_rect.size.x - 24.0
	R.txt(self, Vector2(x, y + 13.0), "专有名词", 12, Color("#7DD3FC"), 700)
	y += 24.0
	for g in _gloss:
		R.txt(self, Vector2(x, y + 13.0), str(g.word), 13, Color("#93C5FD"), 700)
		y += 18.0
		_wrapped(str(g.desc), x, y, w, 12, Color("#E2ECF7"))
		y += float(g.h) - 18.0 + 6.0

## 条件切换浮层：白底青框，可点击行用 CondHit 命中，当前行暖金高亮、悬停行浅青高亮。
func _draw_cond() -> void:
	R.rr(self, Rect2(_cond_rect.position + Vector2(3.0, 4.0), _cond_rect.size), Color(0.10, 0.20, 0.38, 0.18), 14.0)
	R.rr(self, _cond_rect, R.CARD, 12.0, R.CYAN, 1.5)
	R.txt(self, Vector2(_cond_rect.position.x + COND_PAD + 4.0, _cond_rect.position.y + COND_PAD + 14.0), "切换响应条件", 13, R.MUTED, 700)
	var y: float = _cond_rect.position.y + COND_PAD + COND_TITLE_H
	for i in _cond_rows.size():
		var row: Dictionary = _cond_rows[i]
		var rr2: Rect2 = Rect2(_cond_rect.position.x + COND_PAD, y, _cond_rect.size.x - COND_PAD * 2.0, COND_ROW_H - 4.0)
		var on: bool = bool(row.get("on", false))
		if i == _cond_hover:
			R.rr(self, rr2, Color(R.CYAN, 0.10), 8.0, Color(R.CYAN, 0.5), 1.0)
		elif on:
			R.rr(self, rr2, R.GOLD_SOFT, 8.0, R.BUFF_RING, 1.5)
		else:
			R.rr(self, rr2, R.SURFACE_ALT, 8.0, R.EDGE, 1.0)
		R.txt(self, Vector2(rr2.position.x + 10.0, rr2.position.y + 18.0), ("● " if on else "○ ") + str(row.text), 14, R.GOLD_INK if on else R.TEXT, 700 if on else 500, HORIZONTAL_ALIGNMENT_LEFT, rr2.size.x - 20.0)
		y += COND_ROW_H

# ── 检视面板绘制 ──────────────────────────────────────────────────────────────
func _card_rect() -> Rect2:
	return Rect2((1920.0 - INSP_W) * 0.5, (1080.0 - INSP_H) * 0.5, INSP_W, INSP_H)

func _layout_buttons() -> void:
	_insp_btns.clear()
	var cr: Rect2 = _card_rect()
	var x: float = cr.position.x + INSP_PAD
	var y: float = cr.position.y + 11.0
	_insp_btns.append({"kind": "close", "text": "关闭 ×", "rect": Rect2(cr.end.x - INSP_PAD - 92.0, y, 92.0, 36.0), "color": R.RED})
	if not _insp_tiers.is_empty():
		_insp_btns.append({"kind": "label", "text": "品阶", "rect": Rect2(x, y, 32.0, 36.0)})
		x += 36.0
		for t in _insp_tiers:
			var txt_s: String = D.TIER_NAMES[t] + "阶"
			var bw: float = R._tw(txt_s, 14) + 22.0
			_insp_btns.append({"kind": "tier", "id": t, "text": txt_s, "rect": Rect2(x, y, bw, 36.0), "color": D.TIER_COLORS[t], "selected": t == _insp_tier})
			x += bw + 6.0
		x += 16.0
	if not _insp_enchants.is_empty():
		_insp_btns.append({"kind": "label", "text": "附魔", "rect": Rect2(x, y, 32.0, 36.0)})
		x += 36.0
		for e in _insp_enchants:
			var nm: String = "无" if e == "" else str(D.ENCHANTS[e].get("name", ""))
			var col: Color = R.MUTED if e == "" else D.ENCHANTS[e].get("color", R.CYAN)
			var bw2: float = R._tw(nm, 14) + (18.0 if e == "" else 22.0)
			_insp_btns.append({"kind": "ench", "id": e, "text": nm, "rect": Rect2(x, y, bw2, 36.0), "color": col, "selected": e == _insp_enchant})
			x += bw2 + 6.0
	if _insp_tiers.is_empty() and _insp_enchants.is_empty():
		_insp_btns.append({"kind": "label", "text": "详细检视", "rect": Rect2(x, y, 120.0, 36.0)})

func _draw_insp_button(c: CanvasItem, b: Dictionary, hover: bool) -> void:
	var kind: String = str(b.get("kind", ""))
	var r: Rect2 = b.rect
	if kind == "label":
		R.txt(c, Vector2(r.position.x, r.position.y + 24.0), str(b.get("text", "")), 14, R.MUTED, 700)
		return
	var col: Color = b.get("color", R.CYAN)
	if kind == "close":
		R.rr(c, r, Color(R.RED, 0.20 if hover else 0.10), 10.0, Color(R.RED, 0.65), 1.5)
		R.mid(c, r, str(b.text), 15, R.RED, 700)
		return
	if bool(b.get("selected", false)):
		R.rr(c, r, col.darkened(0.28), 10.0, col.darkened(0.15), 2.0)
		R.mid(c, r, str(b.text), 14, R.CARD, 800)
	elif hover:
		R.rr(c, r, Color(col, 0.16), 10.0, col, 1.5)
		R.mid(c, r, str(b.text), 14, col.darkened(0.2), 700)
	else:
		R.rr(c, r, R.SURFACE_ALT, 10.0, R.EDGE, 1.0)
		R.mid(c, r, str(b.text), 14, R.TEXT, 700)

func _draw_inspect(c: CanvasItem) -> void:
	c.draw_rect(Rect2(0.0, 0.0, 1920.0, 1080.0), Color(0.04, 0.07, 0.13, 0.64))
	var cr: Rect2 = _card_rect()
	R.rr(c, Rect2(cr.position + Vector2(0.0, 6.0), cr.size), Color(0.0, 0.0, 0.0, 0.22), 20.0)
	R.rr(c, cr, R.CARD, 18.0, R.EDGE, 1.5)
	# 顶栏：品阶/附魔按钮组 + 关闭
	R.rr(c, Rect2(cr.position.x, cr.position.y, cr.size.x, INSP_TOP_H), R.SURFACE_ALT, 18.0)
	c.draw_rect(Rect2(cr.position.x, cr.position.y + INSP_TOP_H - 20.0, cr.size.x, 20.0), R.SURFACE_ALT)
	c.draw_line(Vector2(cr.position.x + 16.0, cr.position.y + INSP_TOP_H), Vector2(cr.end.x - 16.0, cr.position.y + INSP_TOP_H), R.EDGE, 1.0)
	for i in _insp_btns.size():
		_draw_insp_button(c, _insp_btns[i], i == _insp_hover)
	_draw_inspect_left(c, cr)
	var dx: float = cr.position.x + INSP_PAD + INSP_LEFT_W + 16.0
	var dy: float = cr.position.y + 70.0
	for s in _insp_sections:
		_draw_inspect_section(c, s, dx, dy)
		dy += float(s.h)

func _draw_inspect_left(c: CanvasItem, cr: Rect2) -> void:
	var panel: Rect2 = Rect2(cr.position.x + INSP_PAD, cr.position.y + 70.0, INSP_LEFT_W, INSP_BODY_H)
	R.rr(c, panel, R.SURFACE_ALT, 14.0, R.EDGE, 1.0)
	var label: String = "卡面预览"
	if _insp_kind in ["talent", "trainer_talent"]:
		label = "四阶天赋徽章"
	elif _insp_kind in ["boss_skill", "boss_talent"]:
		label = "首领档案"
	R.txt(c, Vector2(panel.position.x + 16.0, panel.position.y + 28.0), label, 13, R.MUTED, 700)
	var pw: float = 260.0
	var ph: float = 260.0
	if _insp_kind in ["talent", "trainer_talent", "boss_skill", "boss_talent"]:
		pw = 276.0
		ph = 276.0
	else:
		var sz: int = int(_insp_def.get("size", 1))
		if sz >= 2: pw = 300.0
		if sz >= 3: pw = 320.0
	var card: Rect2 = Rect2(panel.position.x + (panel.size.x - pw) * 0.5, panel.position.y + (panel.size.y - ph) * 0.5 - 16.0, pw, ph)
	match _insp_kind:
		"item", "offer", "boss_drop":
			R.draw_item_card(c, card, _insp_preview_item(), _insp_preview_sim(), {}, _insp_sim)
		"talent", "trainer_talent":
			_draw_talent_badge(c, card)
		_:
			_draw_boss_archive(c, card)
	R.mid(c, Rect2(panel.position.x + 12.0, card.end.y + 22.0, panel.size.x - 24.0, 20.0), "预览不改变实际持有属性", 12, R.MUTED, 500)

func _draw_talent_badge(c: CanvasItem, r: Rect2) -> void:
	var t: int = _insp_tier
	var tcol: Color = D.TIER_COLORS[t]
	var st: int = clampi(int(_insp_skill_def.get("starting_tier", 0)), 0, 3)
	R.rr(c, r, R.CARD, 20.0)
	R.rr(c, r, Color.TRANSPARENT, 20.0, tcol, 6.0)
	R.rr(c, r.grow(-9.0), Color.TRANSPARENT, 14.0, Color(tcol, 0.55), 2.0)
	var cx: float = r.get_center().x
	var cy: float = r.position.y + r.size.y * 0.42
	c.draw_circle(Vector2(cx, cy), r.size.x * 0.26, Color(tcol, 0.12))
	R.mid(c, Rect2(r.position.x, cy - 50.0, r.size.x, 96.0), D.TIER_NAMES[t], 72, tcol.darkened(0.08), 800)
	R.mid(c, Rect2(r.position.x + 10.0, r.position.y + 14.0, r.size.x - 20.0, 22.0), "个人天赋" if _insp_kind == "talent" else "导师天赋", 14, R.MUTED, 700)
	R.mid(c, Rect2(r.position.x + 10.0, r.position.y + r.size.y - 74.0, r.size.x - 20.0, 32.0), str(_insp_skill_def.get("name", "")), 22, R.TEXT, 800)
	R.mid(c, Rect2(r.position.x + 10.0, r.position.y + r.size.y - 38.0, r.size.x - 20.0, 20.0), D.TIER_NAMES[t] + "阶 · 起始 " + D.TIER_NAMES[st] + "阶", 13, R.MUTED, 600)
	for p in [Vector2(r.position.x + 20.0, r.position.y + 20.0), Vector2(r.end.x - 20.0, r.position.y + 20.0), Vector2(r.end.x - 20.0, r.end.y - 20.0), Vector2(r.position.x + 20.0, r.end.y - 20.0)]:
		R._diamond(c, p, 6.0, tcol, Color(1, 1, 1, 0.85), 1.5)

func _draw_boss_archive(c: CanvasItem, r: Rect2) -> void:
	var is_talent: bool = _insp_kind == "boss_talent"
	R.rr(c, r, R.CARD, 20.0)
	R.rr(c, r, Color.TRANSPARENT, 20.0, R.RED, 5.0)
	R.rr(c, r.grow(-8.0), Color.TRANSPARENT, 14.0, R.BOSS_BORDER, 1.5)
	R.mid(c, Rect2(r.position.x + 12.0, r.position.y + 16.0, r.size.x - 24.0, 22.0), "首领天赋" if is_talent else "首领技能", 14, R.RED, 700)
	if is_talent:
		var td: Dictionary = D.BOSS_TALENTS.get(_insp_talent_id, {})
		R.mid(c, Rect2(r.position.x + 10.0, r.position.y + 52.0, r.size.x - 20.0, 34.0), str(td.get("name", "")), 22, R.TEXT, 800)
		_wrapped_c(c, _fw(str(td.get("desc", ""))), r.position.x + 28.0, r.position.y + 104.0, r.size.x - 56.0, 14, R.TEXT, 500)
		R.mid(c, Rect2(r.position.x + 10.0, r.end.y - 44.0, r.size.x - 20.0, 20.0), "永久被动", 13, R.MUTED, 600)
	else:
		var sk: Dictionary = _insp_skill
		R._boss_skill_icon(c, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 84.0), sk, bool(sk.get("is_ultimate", false)), false)
		R.mid(c, Rect2(r.position.x + 10.0, r.position.y + 116.0, r.size.x - 20.0, 32.0), str(sk.get("name", "")), 22, R.TEXT, 800)
		_wrapped_c(c, _fw(R._skill_fx(sk)), r.position.x + 28.0, r.position.y + 154.0, r.size.x - 56.0, 14, R.TEXT, 500)
		R.mid(c, Rect2(r.position.x + 10.0, r.end.y - 42.0, r.size.x - 20.0, 20.0), "目标 " + R.skill_target_text(sk, _insp_sim), 13, R.MUTED, 600)

func _draw_inspect_section(c: CanvasItem, s: Dictionary, x: float, y: float) -> void:
	var w: float = 744.0
	match str(s.t):
		"chips":
			var cx: float = x
			for it in s.items:
				var col: Color = it.get("color", R.CYAN)
				var cw: float = R._tw(str(it.get("text", "")), 12) + 16.0
				R.rr(c, Rect2(cx, y, cw, 24.0), Color(col, 0.12), 12.0, Color(col, 0.55), 1.0)
				R.mid(c, Rect2(cx, y, cw, 24.0), str(it.get("text", "")), 12, col.darkened(0.15), 700)
				cx += cw + 6.0
		"title":
			R.txt(c, Vector2(x, y + 27.0), str(s.get("text", "")), 26, s.get("color", R.TEXT), 800)
			var b: Dictionary = s.get("badge", {})
			if not b.is_empty():
				var bcol: Color = b.get("color", R.GOLD)
				var bw: float = R._tw(str(b.get("text", "")), 15) + 18.0
				var br: Rect2 = Rect2(x + w - bw, y + 3.0, bw, 28.0)
				R.rr(c, br, Color(bcol, 0.14), 9.0, Color(bcol, 0.8), 1.5)
				R.mid(c, br, str(b.get("text", "")), 15, bcol.darkened(0.2), 800)
		"trig":
			_draw_trig(c, s.get("items", []), x, y, 36.0)
		"body":
			_wrapped_c(c, str(s.get("text", "")), x, y, w, _insp_fs, s.get("color", R.TEXT), 500)
		"box":
			var col2: Color = s.get("color", R.VIOLET)
			R.rr(c, Rect2(x, y, w, float(s.h)), R.SURFACE_ALT, 9.0, R.EDGE, 1.0)
			R.rr(c, Rect2(x, y + 7.0, 4.0, float(s.h) - 14.0), Color(col2, 0.8), 2.0)
			_wrapped_c(c, str(s.get("text", "")), x + 14.0, y + 8.0, w - 28.0, _insp_xfs, R.TEXT, 500)
		"note":
			var col3: Color = s.get("color", R.GOLD)
			R.rr(c, Rect2(x, y, w, float(s.h)), Color(col3, 0.12), 9.0, Color(col3, 0.55), 1.2)
			R.rr(c, Rect2(x, y + 5.0, 4.0, float(s.h) - 10.0), col3, 2.0)
			_wrapped_c(c, str(s.get("text", "")), x + 14.0, y + 8.0, w - 28.0, _insp_xfs, col3.darkened(0.35), 700)
		"table":
			_draw_insp_table(c, s, x, y, w)
		"price":
			R.rr(c, Rect2(x, y, w, 28.0), R.GOLD_SOFT, 9.0, Color(R.GOLD, 0.55), 1.0)
			R.txt(c, Vector2(x + 12.0, y + 19.5), str(s.get("text", "")), 14, s.get("color", R.GOLD_INK), 800)
		"hint":
			R.txt(c, Vector2(x, y + 14.0), str(s.get("text", "")), 12, s.get("color", R.MUTED), 500)
		"gloss":
			_draw_insp_gloss(c, s, x, y)
		_:
			pass

func _inspect_table_h(s: Dictionary, w: float) -> float:
	var name_w: float = float(s.get("name_w", 64.0))
	var desc_w: float = w - name_w - 14.0
	var hs: Array[float] = []
	var total: float = 22.0
	for row in s.rows:
		var th: float = _text_h(str(row.get("desc", "")), _insp_tfs, desc_w)
		var hh: float = maxf(float(_insp_tfs) + 9.0, th + 8.0)
		hs.append(hh)
		total += hh
	s["heights"] = hs
	return total

func _layout_inspect() -> void:
	var w: float = 744.0
	for cfg in [[15, 14, 13], [14, 13, 12], [13, 12, 12], [12, 12, 11]]:
		_insp_fs = int(cfg[0])
		_insp_xfs = int(cfg[1])
		_insp_tfs = int(cfg[2])
		var total: float = 0.0
		for s in _insp_sections:
			match str(s.t):
				"chips": s["h"] = 24.0
				"title": s["h"] = 36.0
				"trig": s["h"] = 36.0
				"body": s["h"] = _text_h(str(s.text), _insp_fs, w)
				"box", "note": s["h"] = _text_h(str(s.text), _insp_xfs, w - 28.0) + 16.0
				"table": s["h"] = _inspect_table_h(s, w)
				"price": s["h"] = 28.0
				"hint": s["h"] = 20.0
				"gloss": s["h"] = 30.0
				_: s["h"] = float(s.get("h", 6.0))
			total += float(s.h)
		_insp_total = total
		if total <= INSP_BODY_H:
			break

func _draw_insp_table(c: CanvasItem, s: Dictionary, x: float, y: float, w: float) -> void:
	R.txt(c, Vector2(x, y + 15.0), str(s.get("title", "")), 13, R.MUTED, 700)
	var yy: float = y + 22.0
	var name_w: float = float(s.get("name_w", 64.0))
	var heights: Array = s.get("heights", [])
	var rows: Array = s.get("rows", [])
	for i in rows.size():
		var row: Dictionary = rows[i]
		var rh: float = float(heights[i]) if i < heights.size() else 26.0
		var r: Rect2 = Rect2(x, yy, w, rh - 3.0)
		var col: Color = row.get("color", R.CYAN)
		if bool(row.get("selected", false)):
			R.rr(c, r, Color(col, 0.14), 8.0, col, 2.0)
		else:
			R.rr(c, r, R.SURFACE_ALT, 8.0, R.EDGE, 1.0)
		R.txt(c, Vector2(x + 10.0, yy + 4.0 + D.ui_font(800).get_ascent(_insp_tfs)), str(row.get("name", "")), _insp_tfs, col.darkened(0.15), 800)
		_wrapped_c(c, str(row.get("desc", "")), x + name_w + 4.0, yy + 3.0, w - name_w - 14.0, _insp_tfs, R.TEXT, 500)
		yy += rh

func _draw_insp_gloss(c: CanvasItem, s: Dictionary, x: float, y: float) -> void:
	R.txt(c, Vector2(x, y + 20.0), "相关词典", 13, R.MUTED, 700)
	var cx: float = x + 72.0
	for wd in s.get("words", []):
		var pw: float = R._tw(str(wd), 12) + 16.0
		R.rr(c, Rect2(cx, y + 2.0, pw, 24.0), Color("#16243B"), 12.0)
		R.mid(c, Rect2(cx, y + 2.0, pw, 24.0), str(wd), 12, Color("#93C5FD"), 700)
		cx += pw + 6.0
