extends Control
## Raid Matrix（团队纵横矩阵）MVP v0.1 中央矩阵画布：网格 / 道具砖块 / 相邻高亮 / 拖拽虚影 / 战斗特效 / 悬停详情。
## 全部几何由 R.GRID_RECT 与 D.ROWS / D.MAX_SLOTS 动态计算；rm_main.gd 读取公开字段并调用 hit_* / tick / consume_fx 驱动。
const D := preload("res://raid_matrix/rm_data.gd")
const R := preload("res://raid_matrix/rm_draw.gd")
const GAP := 8.0
const HEAD := 32.0
const BOSS_FX_POS := Vector2(1272.0, 122.0)  # rm_draw.draw_boss 右侧技能槽区（640..1904 × 52..192）中心
const ARROWS := {"UP": "↑", "DOWN": "↓", "LEFT": "←", "RIGHT": "→"}
const OPP := {"LEFT": "RIGHT", "RIGHT": "LEFT", "UP": "DOWN", "DOWN": "UP"}
const CAT_NAMES := {"ARMOR": "护甲", "WEAPON": "武器", "SPELL": "法术", "TACTIC": "战术", "TOTEM": "图腾"}
var run: RefCounted = null
var drag_active: bool = false
var drag_item: Dictionary = {}
var drag_pos: Vector2 = Vector2.ZERO
var hover_cell: Vector2i = Vector2i(-1, -1)
var hover_item_uid: int = -1
var swap_source_row: int = -1
var _t: float = 0.0
var _fx: Array[Dictionary] = []
func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
# ── 几何与命中 ────────────────────────────────────────────────────────────────
func cell_rect(row: int, col: int, size: int = 1) -> Rect2:
	var cw: float = (R.GRID_RECT.size.x - GAP * float(D.MAX_SLOTS - 1)) / float(D.MAX_SLOTS)
	var ch: float = (R.GRID_RECT.size.y - HEAD - GAP * float(D.ROWS - 1)) / float(D.ROWS)
	return Rect2(R.GRID_RECT.position.x + float(col) * (cw + GAP), R.GRID_RECT.position.y + HEAD + float(row) * (ch + GAP), cw * float(size) + GAP * float(size - 1), ch)
func hit_cell(pos: Vector2) -> Vector2i:
	var p: Vector2 = pos - R.GRID_RECT.position - Vector2(0.0, HEAD)
	if p.x < 0.0 or p.y < 0.0: return Vector2i(-1, -1)
	var cell: Vector2 = cell_rect(0, 0).size
	var c: int = int(p.x / (cell.x + GAP)); var r: int = int(p.y / (cell.y + GAP))
	return Vector2i(c, r) if c < D.MAX_SLOTS and r < D.ROWS and cell_rect(r, c).has_point(pos) else Vector2i(-1, -1)
func hit_item(pos: Vector2) -> Dictionary:
	if run == null or run.sim == null: return {}
	for it in run.sim.items: if cell_rect(int(it.row), int(it.col), int(it.size)).has_point(pos): return it
	return {}
func hit_hero_row(pos: Vector2) -> int:
	for r in D.ROWS: if R.hero_card_rect(r).has_point(pos): return r
	return -1
func hit_swap_row(pos: Vector2) -> int:
	for r in D.ROWS: if R.swap_btn_rect(r).has_point(pos): return r
	return -1
func _find_item(uid: int) -> Dictionary:
	if run != null and run.sim != null:
		for it in run.sim.items: if int(it.uid) == uid: return it
	return {}
# ── 相邻聚焦 ──────────────────────────────────────────────────────────────────
func _focus() -> Dictionary:
	if run == null or run.sim == null: return {}
	if not drag_active: return _find_item(hover_item_uid) if hover_item_uid >= 0 else {}
	if drag_item.is_empty() or hover_cell.x < 0 or hover_cell.x >= D.MAX_SLOTS or hover_cell.y < 0 or hover_cell.y >= D.ROWS: return {}
	return {"uid": int(drag_item.get("uid", -1)), "item_id": str(drag_item.get("item_id", "")), "row": hover_cell.y, "col": hover_cell.x, "size": int(drag_item.get("size", 1))}
func _links(focus: Dictionary) -> Array:
	var fdef: Dictionary = D.ITEMS.get(str(focus.get("item_id", "")), {})
	var out: Array = []
	if fdef.is_empty(): return out
	var dirs: Array = fdef.get("directions", [])
	for d in (dirs if not dirs.is_empty() else ["LEFT", "RIGHT", "UP", "DOWN"]):
		for it in run.sim.get_adjacent_items(focus, str(d)):
			if dirs.has(d) or D.ITEMS.get(str(it.item_id), {}).get("directions", []).has(OPP[str(d)]): out.append(it)
	return out
func _draw_links(focus: Dictionary, links: Array) -> void:
	var a: Vector2 = cell_rect(int(focus.row), int(focus.col), int(focus.size)).get_center()
	for it in links:
		var b: Vector2 = cell_rect(int(it.row), int(it.col), int(it.size)).get_center()
		if (b - a).length() < 12.0: continue
		var n: Vector2 = (b - a).normalized(); var side: Vector2 = Vector2(-n.y, n.x) * 10.0
		draw_line(a, b, Color(R.CYAN, 0.24), 14.0, true); draw_line(a, b - n * 10.0, Color(R.GOLD, 0.92), 5.0, true); draw_line(a, b - n * 10.0, Color(1.0, 0.97, 0.85, 0.95), 2.0, true)
		draw_colored_polygon(PackedVector2Array([b, b - n * 24.0 + side, b - n * 24.0 - side]), R.GOLD.lightened(0.3))
# ── 特效 ──────────────────────────────────────────────────────────────────────
func _cell_of(ev: Dictionary, rk: String, ck: String) -> Vector2: return cell_rect(int(ev.get(rk, 0)), int(ev.get(ck, 0))).get_center()
func consume_fx(evs: Array[Dictionary]) -> void:
	for ev in evs:
		match str(ev.get("kind", "")):
			"beam":
				var col: Color = ev.get("color", R.CYAN)
				if not ev.has("color"):
					match str(ev.get("type", "")):
						"haste": col = R.GOLD
						"heal": col = R.GREEN
				_fx.append({"kind": "beam", "t": 0.25, "dur": 0.25, "a": _cell_of(ev, "from_row", "from_col"), "b": _cell_of(ev, "to_row", "to_col"), "col": col})
			"text":
				_fx.append({"kind": "text", "t": 0.9, "dur": 0.9, "p": _cell_of(ev, "row", "col"), "text": str(ev.get("text", "")), "col": ev.get("color", R.TEXT)})
			"pip_break":
				_fx.assign(_fx.filter(func(f: Dictionary) -> bool: return str(f.get("kind", "")) != "big"))
				_fx.append({"kind": "big", "t": 0.8, "dur": 0.8, "p": BOSS_FX_POS, "text": "破招 -1!", "col": R.GOLD})
			"boss_exposed":
				_fx.assign(_fx.filter(func(f: Dictionary) -> bool: return str(f.get("kind", "")) != "big"))
				_fx.append({"kind": "big", "t": 1.1, "dur": 1.1, "p": BOSS_FX_POS, "text": "破招成功！Boss 暴露 %.1fs" % float(ev.get("sec", D.EXPOSED_DURATION)), "col": R.CYAN})
func clear_fx() -> void: _fx.clear(); queue_redraw()
func tick(dt: float) -> void:
	_t += dt
	for i in range(_fx.size() - 1, -1, -1):
		_fx[i]["t"] = float(_fx[i].t) - dt
		if float(_fx[i].t) <= 0.0: _fx.remove_at(i)
	queue_redraw()
func _draw_fx() -> void:
	if run != null and str(run.phase) != "combat": return
	for f in _fx:
		var t: float = float(f.get("t", 0.0)); var k: float = clampf(t / maxf(0.01, float(f.get("dur", 0.25))), 0.0, 1.0)
		match str(f.get("kind", "")):
			"beam":
				var a: Vector2 = f.get("a", Vector2.ZERO); var b: Vector2 = f.get("b", Vector2.ZERO); var col: Color = f.get("col", R.CYAN)
				draw_line(a, b, Color(col, 0.22 * k), 18.0, true); draw_line(a, b, Color(col, 0.9 * k), 7.0, true); draw_line(a, b, Color(1, 1, 1, 0.95 * k), 2.5, true)
			"text":
				var p: Vector2 = f.get("p", Vector2.ZERO); var s: String = str(f.get("text", "")); var ty: float = p.y - 16.0 - (float(f.get("dur", 0.9)) - t) * 38.0
				R.txt(self, Vector2(p.x - 158.0, ty + 2.0), s, 24, Color(R.BG, 0.9 * k), 800, HORIZONTAL_ALIGNMENT_CENTER, 320.0)
				R.txt(self, Vector2(p.x - 160.0, ty), s, 24, Color(f.get("col", R.TEXT), k), 800, HORIZONTAL_ALIGNMENT_CENTER, 320.0)
			"big":
				var bp: Vector2 = f.get("p", BOSS_FX_POS); var bs: String = str(f.get("text", "")); var bc: Color = f.get("col", R.GOLD)
				var tw: float = D.ui_font(800).get_string_size(bs, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
				var box: Rect2 = Rect2(bp.x - tw * 0.5 - 22.0, bp.y - 26.0 + (1.0 - k) * 10.0, tw + 44.0, 52.0)
				R.rr(self, box, Color(R.BG, 0.84 * k), 16.0, Color(bc, 0.85 * k), 2)
				R.mid(self, box, bs, 30, Color(bc.lightened(0.35), k), 800)
# ── 绘制 ──────────────────────────────────────────────────────────────────────
func _a(col: Color, a: float) -> Color: return Color(col, col.a * a)
func _pill(pos: Vector2, text: String, col: Color, sz: int, a: float) -> void:
	var h: float = float(sz) + 6.0
	R.rr(self, Rect2(pos.x, pos.y, R._pw(text, sz), h), Color(col, 0.20 * a), h * 0.5, Color(col, 0.8 * a), 1)
	R.txt(self, Vector2(pos.x + 8.0, pos.y + h * 0.5 + float(sz) * 0.36), text, sz, Color(col.lightened(0.35), a), 600)
func _draw_grid(sim: RefCounted) -> void:
	R.rr(self, R.GRID_RECT, R.CARD.darkened(0.35), 16.0, R.EDGE, 1)
	for r in D.ROWS:
		for c in D.MAX_SLOTS: R.rr(self, cell_rect(r, c), R.CARD.lightened(0.02), 10.0, R.EDGE, 1)
	var danger: Array = sim.boss.get("danger_cols", [])
	for c in danger:
		var col: int = int(c)
		if col < 0 or col >= D.MAX_SLOTS: continue
		var rc: Rect2 = cell_rect(0, col, 1)
		rc.size = Vector2(rc.size.x, cell_rect(D.ROWS - 1, col).end.y - rc.position.y)
		R.rr(self, rc, Color(R.ICE, 0.10), 12.0)
		var ice: Color = Color(R.ICE, 0.9)
		draw_dashed_line(rc.position, Vector2(rc.end.x, rc.position.y), ice, 2.0, 8.0); draw_dashed_line(Vector2(rc.end.x, rc.position.y), rc.end, ice, 2.0, 8.0)
		draw_dashed_line(rc.end, Vector2(rc.position.x, rc.end.y), ice, 2.0, 8.0); draw_dashed_line(Vector2(rc.position.x, rc.end.y), rc.position, ice, 2.0, 8.0)
	for c in D.MAX_SLOTS:
		var cr: Rect2 = cell_rect(0, c); var hot: bool = danger.has(c)
		R.mid(self, Rect2(cr.position.x, R.GRID_RECT.position.y, cr.size.x, HEAD), ("⚠ C%d 冻结列" % (c + 1)) if hot else ("C%d" % (c + 1)), 14, R.RED if hot else R.MUTED, 700)
func _draw_item(sim: RefCounted, it: Dictionary, a: float) -> void:
	var def: Dictionary = D.ITEMS.get(str(it.get("item_id", "")), {})
	if def.is_empty(): return
	var rc: Rect2 = cell_rect(int(it.row), int(it.col), int(it.size))
	var cat: Color = D.CATEGORY_COLORS.get(str(def.get("category", "")), R.CYAN)
	var x: float = rc.position.x; var y: float = rc.position.y; var is_cond: bool = str(def.get("trigger_mode", "")) == "CONDITION"
	var arrows: String = ""
	for d in def.get("directions", []): arrows += str(ARROWS.get(str(d), ""))
	# 同心圆角：砖块外框 12，内缩 5 的顶色条取 7
	R.rr(self, rc, _a(R.CARD.lightened(0.04), a), 12.0, _a(cat.lerp(R.EDGE, 0.3), a), 2)
	R.rr(self, Rect2(x + 5.0, y + 5.0, rc.size.x - 10.0, 8.0), _a(cat, a), 7.0)
	R.txt(self, Vector2(x + 12.0, y + 52.0), str(def.get("name", "")), 18, _a(R.TEXT, a), 700)
	R.txt(self, Vector2(x + 12.0, y + 74.0), arrows, 15, _a(cat.lightened(0.35), a), 700)
	if is_cond: R.txt(self, Vector2(x + 16.0 + D.ui_font(700).get_string_size(arrows, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x, y + 74.0), "条件▾", 13, _a(R.GOLD, a), 700)
	if bool(def.get("is_core", false)): _pill(Vector2(rc.end.x - 12.0 - R._pw("核心", 12), y + 15.0), "核心", R.GOLD, 12, a)
	if str(it.item_id) == "item_arcane_orb": _pill(Vector2(x + 12.0, rc.end.y - 42.0), "奥术珠 %d/3" % int(it.get("arcane_stacks", 0)), R.CYAN, 12, a)
	elif str(it.item_id) == "item_core_cleave_axe": _pill(Vector2(x + 12.0, rc.end.y - 42.0), "战斧 +%d" % int(it.get("charge_bonus", 0)), R.GOLD, 12, a)
	if bool(sim.in_combat) and str(def.get("trigger_mode", "")) != "PASSIVE":
		var total: float = maxf(0.01, float(def.get("internal_cd", 0.0) if is_cond else def.get("cooldown", 0.0)))
		var k: float = clampf(float(it.get("current_cd", 0.0)) / total, 0.0, 1.0)
		if k < 1.0: R.rr(self, Rect2(x + 5.0, y + 16.0, (rc.size.x - 10.0) * (1.0 - k), rc.size.y - 32.0), Color(0.0, 0.0, 0.0, 0.30 * a), 8.0)
		R.bar(self, Rect2(x + 12.0, rc.end.y - 16.0, rc.size.x - 24.0, 6.0), k, _a(cat, a), Color(1, 1, 1, 0.08 * a))
		R.txt(self, Vector2(rc.end.x - 96.0, rc.end.y - 24.0), "%.0f％" % (k * 100.0), 12, _a(R.TEXT, a), 700, HORIZONTAL_ALIGNMENT_RIGHT, 84.0)
	if float(it.get("freeze_t", 0.0)) > 0.0:
		R.rr(self, rc, Color(R.ICE, 0.24 * a), 12.0, Color(R.ICE, 0.85 * a), 2)
		_pill(Vector2(x + 12.0, y + 15.0), "冻 %.1fs" % float(it.get("freeze_t", 0.0)), R.ICE, 12, a)
	if float(it.get("haste_t", 0.0)) > 0.0: R.rr(self, rc, Color.TRANSPARENT, 12.0, _a(R.GOLD, a), 3)
	if float(it.get("flash_t", 0.0)) > 0.0: R.rr(self, rc, Color(1.0, 0.95, 0.8, 0.36 * a * clampf(float(it.get("flash_t", 0.0)) / 0.25, 0.0, 1.0)), 12.0, Color(1, 1, 1, 0.75 * a), 1)
func _draw_drag() -> void:
	if hover_cell.x >= 0:
		var sz: int = int(drag_item.get("size", 1))
		var ignore_uid: int = int(drag_item.get("uid", -1)) if str(drag_item.get("source", "")) == "board" else -1
		var ok: bool = not drag_item.is_empty() and bool(run.can_place(hover_cell.y, hover_cell.x, sz, ignore_uid))
		var rc: Rect2 = cell_rect(hover_cell.y, hover_cell.x, sz); var col: Color = R.GREEN if ok else R.RED
		R.rr(self, rc, Color(col, 0.15), 12.0, col, 3)
		R.mid(self, rc, "放置" if ok else "不可放置", 16, col.lightened(0.2), 800)
	if drag_item.is_empty(): return
	var def: Dictionary = D.ITEMS.get(str(drag_item.get("item_id", "")), {})
	var cat: Color = D.CATEGORY_COLORS.get(str(def.get("category", "")), R.CYAN)
	var sz2: Vector2 = cell_rect(0, 0, int(drag_item.get("size", 1))).size * 0.92
	var g: Rect2 = Rect2(drag_pos - sz2 * 0.5, sz2)
	R.rr(self, g, Color(R.CARD, 0.80), 12.0, Color(cat, 0.9), 2)
	R.rr(self, Rect2(g.position.x + 5.0, g.position.y + 5.0, g.size.x - 10.0, 8.0), Color(cat, 0.85), 7.0)
	R.txt(self, Vector2(g.position.x + 12.0, g.position.y + 52.0), str(def.get("name", "")), 18, Color(R.TEXT, 0.9), 700)
func _draw_tooltip() -> void:
	var it: Dictionary = _find_item(hover_item_uid); var def: Dictionary = D.ITEMS.get(str(it.get("item_id", "")), {})
	if def.is_empty(): return
	var w: float = 360.0; var mode: String = str(def.get("trigger_mode", "")); var cat_key: String = str(def.get("category", ""))
	var cat: Color = D.CATEGORY_COLORS.get(cat_key, R.CYAN); var cat_name: String = str(CAT_NAMES.get(cat_key, "道具"))
	var desc: String = str(def.get("desc", "")).replace("%", "％"); var lines: PackedStringArray = _wrap(desc, 13, w - 28.0)
	var cond: String = str(it.get("condition", def.get("default_condition", ""))); var cond_lines := PackedStringArray()
	if cond != "": cond_lines = _wrap("条件：" + str(D.CONDITION_LABELS.get(cond, cond)).replace("%", "％"), 13, w - 28.0)
	var h: float = 12.0 + 28.0 + 24.0 + float(cond_lines.size()) * 19.0 + (4.0 if not cond_lines.is_empty() else 0.0) + float(lines.size()) * 20.0 + 10.0
	var ir: Rect2 = cell_rect(int(it.row), int(it.col), int(it.size)); var vp: Vector2 = get_viewport_rect().size
	var x: float = ir.end.x + 10.0
	if x + w > vp.x - 8.0: x = ir.position.x - w - 10.0
	x = clampf(x, 8.0, vp.x - w - 8.0); var y: float = clampf(ir.position.y + 12.0, 8.0, vp.y - h - 8.0)
	R.rr(self, Rect2(x, y, w, h), Color(R.CARD.lightened(0.05), 0.98), 14.0, Color(cat, 0.8), 1)
	var cy: float = y + 12.0
	R.txt(self, Vector2(x + 14.0, cy + 20.0), str(def.get("name", "")), 20, R.TEXT, 700); cy += 28.0
	_pill(Vector2(x + 14.0, cy), cat_name, cat, 12, 1.0)
	var cd_txt: String = ("%.1fs" % float(def.get("cooldown", 0.0))) if mode == "CD" else "—"
	var icd_txt: String = ("%.1fs" % float(def.get("internal_cd", 0.0))) if mode == "CONDITION" else "—"
	R.txt(self, Vector2(x + 22.0 + R._pw(cat_name, 12), cy + 15.0), "占 %d 格 · CD %s · 内置CD %s" % [int(def.get("size", 1)), cd_txt, icd_txt], 12, R.MUTED); cy += 24.0
	for line in cond_lines:
		R.txt(self, Vector2(x + 14.0, cy + 13.0), line, 13, R.GOLD, 600); cy += 19.0
	if not cond_lines.is_empty(): cy += 4.0
	for line in lines:
		R.txt(self, Vector2(x + 14.0, cy + 13.0), line, 13, R.TEXT, 500); cy += 20.0
func _wrap(text: String, sz: int, w: float) -> PackedStringArray:
	var f: Font = D.ui_font(500); var out := PackedStringArray(); var line: String = ""
	for ch in text:
		if line != "" and f.get_string_size(line + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w: out.append(line); line = ""
		line += ch
	if line != "": out.append(line)
	return out
func _draw() -> void:
	draw_rect(get_viewport_rect(), R.BG); draw_rect(R.BOTTOM_RECT, R.CARD.darkened(0.45))
	if run == null or run.sim == null: return
	var sim: RefCounted = run.sim
	R.draw_boss(self, run, sim, _t); R.draw_heroes(self, run, sim, swap_source_row); R.draw_telemetry(self, sim)
	_draw_grid(sim)
	var focus: Dictionary = _focus()
	var links: Array = _links(focus) if not focus.is_empty() else []
	var hot: Dictionary = {}
	if not focus.is_empty():
		hot[int(focus.get("uid", -1))] = true
		for it in links: hot[int(it.uid)] = true
	for it in sim.items: _draw_item(sim, it, 1.0 if hot.is_empty() or hot.has(int(it.uid)) else 0.35)
	if not links.is_empty(): _draw_links(focus, links)
	if drag_active: _draw_drag()
	_draw_fx()
	if not drag_active and hover_item_uid >= 0: _draw_tooltip()
