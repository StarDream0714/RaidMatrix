extends RefCounted
## Raid Matrix 纯静态渲染工具（1920×1080）：顶部 44px HUD / 剧场 / 首领 1×8 技能盘 / 英雄行头 / 4×8 矩阵 / 顶部展开背包 / 道具卡 / 拖拽连线 / 战斗光束。
## 纯 static、无状态；明亮星塔风，语义色对齐 D.THEME_LIGHT。

const D := preload("res://raid_matrix/rm_data.gd")
const E := preload("res://raid_matrix/rm_effects.gd")

# ── 布局常量（rm_board.gd / rm_main.gd 复用做输入命中）──────────────────────────
const TOP_HUD_H := 44.0
const WORK_Y := 232.0
const BOSS_Y := 232.0
const BOSS_H := 128.0
const COL_HDR_Y := 366.0
const COL_HDR_H := 26.0
const HERO_X := 12.0
const HERO_W := 200.0
const GRID_X := 224.0
const GRID_Y := 398.0
const CELL_W := 140.0
const CELL_H := 160.0
const COL_GAP := 8.0
const ROW_GAP := 10.0
const RIGHT_RECT := Rect2(1412.0, 232.0, 496.0, 836.0)
# 背包展开于首领 1×8 行正上方（y=208..392），绝不遮挡 1~4 号位矩阵行；B1..B8 与 C1..C8 同列对齐
const BAG_RECT := Rect2(216.0, 224.0, 1192.0, 170.0)
const BAG_Y := 256.0
const BAG_CELL_H := 132.0

# ── 明亮星塔风色板（对齐 D.THEME_LIGHT）────────────────────────────────────────
const BG := Color("#EEF4FB")
const CARD := Color("#FFFFFF")
const SURFACE_ALT := Color("#F6FAFF")
const EDGE := Color("#C5D7EC")
const TEXT := Color("#16243B")
const MUTED := Color("#526885")
const CYAN := Color("#0EA5E9")
const GOLD := Color("#D97706")
const GOLD_SOFT := Color("#FFF8E6")
const GOLD_INK := Color("#92400E")
const RED := Color("#E11D48")
const BURN := Color("#EA580C")
const POISON := Color("#16A34A")
const GREEN := Color("#059669")
const ICE := Color("#0284C7")
const VIOLET := Color("#7C3AED")
const BOSS_BG := Color("#FFF4F6")
const BOSS_BORDER := Color("#F0BECA")
const LOCK_BG := Color("#E5EEF8")
const LOCK_EDGE := Color("#CFDDEC")
const BUFF_RING := Color("#F59E0B")
const BAG_SHADOW := Color(0.1, 0.2, 0.38, 0.14)
const AXIS := Color("#DCE8F5")
const ROLES := {"TANK": "坦克", "MELEE": "近战", "CASTER": "法系", "HEALER": "治疗"}
const OPP := {"LEFT": "RIGHT", "RIGHT": "LEFT", "UP": "DOWN", "DOWN": "UP"}
const ARROWS := {"UP": "↑", "DOWN": "↓", "LEFT": "←", "RIGHT": "→"}
const BOSS_TARGETS := {"HATE_TARGET": "仇恨", "ALL_ALLIES": "全队", "FRONT_TWO": "前排", "FRONT": "前排", "BACK": "后排", "ROW_0": "1号位", "ROW_1": "2号位", "ROW_2": "3号位", "ROW_3": "4号位", "COLUMN_0": "C1", "COLUMN_1": "C2", "COLUMN_2": "C3", "COLUMN_3": "C4", "COLUMN_4": "C5", "COLUMN_5": "C6", "COLUMN_6": "C7", "COLUMN_7": "C8"}
const BADGE_COLORS := {"dmg": RED, "burn": BURN, "poison": POISON, "heal": GREEN, "regen": Color("#10B981"), "shield": ICE}

# ── 公共图元 ──────────────────────────────────────────────────────────────────
static func rr(c: CanvasItem, rect: Rect2, fill: Color, rad: float, border: Color = Color.TRANSPARENT, bw: float = 0.0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(int(roundf(rad)))
	s.corner_detail = 6
	if bw > 0.0:
		s.set_border_width_all(int(roundf(bw)))
		s.border_color = border
	c.draw_style_box(s, rect)

static func txt(c: CanvasItem, pos: Vector2, text: String, sz: int, col: Color, w: int = 500, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, max_w: float = -1.0) -> void:
	c.draw_string(D.ui_font(w), pos, text, align, max_w, sz, col)

static func mid(c: CanvasItem, rect: Rect2, text: String, sz: int, col: Color, w: int = 600) -> void:
	txt(c, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + sz * 0.36), text, sz, col, w, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)

## 从左往右填充进度条（0 空 → 1 满）。
static func bar(c: CanvasItem, rect: Rect2, ratio: float, fill: Color, bg: Color = AXIS) -> void:
	var rad: float = minf(5.0, rect.size.y * 0.5)
	rr(c, rect, bg, rad)
	var k: float = clampf(ratio, 0.0, 1.0)
	if k > 0.0:
		rr(c, Rect2(rect.position, Vector2(maxf(1.0, rect.size.x * k), rect.size.y)), fill, rad)

static func _tw(text: String, sz: int = 12) -> float:
	return D.ui_font(600).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x

static func _pw(text: String, sz: int = 12) -> float:
	return _tw(text, sz) + 16.0

static func pill(c: CanvasItem, pos: Vector2, text: String, col: Color, sz: int = 12) -> float:
	var w: float = _pw(text, sz)
	var h: float = sz + 8.0
	rr(c, Rect2(pos.x, pos.y, w, h), Color(col, 0.12), h * 0.5, Color(col, 0.75), 1)
	txt(c, Vector2(pos.x + 8.0, pos.y + h * 0.5 + sz * 0.36), text, sz, col, 700)
	return w

static func _tag(c: CanvasItem, pos: Vector2, text: String, col: Color, sz: int = 12) -> float:
	var w: float = _tw(text, sz) + 10.0
	var h: float = sz + 6.0
	rr(c, Rect2(pos, Vector2(w, h)), Color(col, 0.12), 5.0, Color(col, 0.65), 1.0)
	txt(c, Vector2(pos.x + 5.0, pos.y + h * 0.5 + sz * 0.36), text, sz, col, 700)
	return w

static func _dash_box(c: CanvasItem, r: Rect2, col: Color, w: float = 2.0) -> void:
	c.draw_dashed_line(r.position, Vector2(r.end.x, r.position.y), col, w, 8.0)
	c.draw_dashed_line(Vector2(r.end.x, r.position.y), r.end, col, w, 8.0)
	c.draw_dashed_line(r.end, Vector2(r.position.x, r.end.y), col, w, 8.0)
	c.draw_dashed_line(Vector2(r.position.x, r.end.y), r.position, col, w, 8.0)

static func _pulse(rate: float = 0.004) -> float:
	return 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * rate))

# ── 几何辅助 ──────────────────────────────────────────────────────────────────
static func cell_rect(row: int, col: int, size: int = 1) -> Rect2:
	return Rect2(GRID_X + float(col) * (CELL_W + COL_GAP), GRID_Y + float(row) * (CELL_H + ROW_GAP), CELL_W * float(size) + COL_GAP * float(size - 1), CELL_H)

static func boss_header_rect() -> Rect2:
	return Rect2(HERO_X, BOSS_Y, HERO_W, BOSS_H)

static func boss_cell_rect(col: int, size: int = 1) -> Rect2:
	return Rect2(GRID_X + float(col) * (CELL_W + COL_GAP), BOSS_Y, CELL_W * float(size) + COL_GAP * float(maxi(0, size - 1)), BOSS_H)

static func hero_rect(row: int) -> Rect2:
	return Rect2(HERO_X, GRID_Y + float(row) * (CELL_H + ROW_GAP), HERO_W, CELL_H)

static func swap_btn_rect(row: int) -> Rect2:
	var r: Rect2 = hero_rect(row)
	return Rect2(r.end.x - 86.0, r.end.y - 34.0, 80.0, 28.0)

static func bag_cell_rect(col: int, size: int = 1) -> Rect2:
	return Rect2(GRID_X + float(col) * (CELL_W + COL_GAP), BAG_Y, CELL_W * float(size) + COL_GAP * float(size - 1), BAG_CELL_H)

static func bag_close_rect() -> Rect2:
	return Rect2(BAG_RECT.end.x - 38.0, BAG_RECT.position.y + 4.0, 30.0, 28.0)

static func relic_rect(idx: int) -> Rect2:
	return Rect2(576.0 + float(idx) * 104.0, 6.0, 96.0, 32.0)

static func _sim_by_uid(run: RefCounted, uid: int) -> Dictionary:
	if run == null or run.sim == null: return {}
	for it in run.sim.items:
		if int(it.get("uid", -1)) == uid: return it
	return {}

# ── 顶部 44px HUD ─────────────────────────────────────────────────────────────
static func draw_top_hud(c: CanvasItem, run: RefCounted, hovered_relic: int) -> void:
	c.draw_rect(Rect2(0.0, 0.0, 1920.0, TOP_HUD_H), CARD)
	c.draw_rect(Rect2(0.0, TOP_HUD_H - 1.0, 1920.0, 1.0), EDGE)
	var node: Dictionary = run.current_node() if run != null else {}
	var idx: int = clampi(int(run.node_idx), 0, D.CAMPAIGN.size() - 1) if run != null else 0
	txt(c, Vector2(16.0, 29.0), "第 %d 幕 · %s" % [int(node.get("act", 1)), str(node.get("label", ""))], 17, TEXT, 700)
	var dx: float = 196.0
	for i in D.CAMPAIGN.size():
		if i == idx: rr(c, Rect2(dx - 3.0, 15.0, 12.0, 14.0), Color(GOLD, 0.18), 6.0)
		rr(c, Rect2(dx, 18.0, 6.0, 8.0), GOLD if i == idx else (GREEN if i < idx else LOCK_EDGE), 3.0)
		dx += 15.0
	var coins: int = int(run.revive_coins) if run != null else 0
	for i in maxi(D.REVIVE_COINS, coins):
		txt(c, Vector2(358.0 + float(i) * 24.0, 29.0), "♥", 17, RED if i < coins else LOCK_EDGE, 700)
	var relics: Array = run.relics if run != null else []
	if relics.is_empty():
		txt(c, Vector2(576.0, 28.0), "圣物槽：探索秘宝圣坛获得", 14, MUTED, 500)
	for i in relics.size():
		var r: Rect2 = relic_rect(i)
		if r.end.x > 1412.0: break
		var hot: bool = i == hovered_relic
		var def: Dictionary = D.RELICS.get(str(relics[i]), {})
		rr(c, r, GOLD_SOFT if hot else Color(GOLD, 0.06), 7.0, GOLD if hot else Color(GOLD, 0.45), 2.0 if hot else 1.0)
		mid(c, r, str(def.get("name", "")), 14, GOLD_INK, 700)

# ── 工作区背景 ────────────────────────────────────────────────────────────────
static func draw_workspace_bg(c: CanvasItem) -> void:
	c.draw_rect(Rect2(0.0, WORK_Y - 4.0, 1920.0, 1080.0 - (WORK_Y - 4.0)), BG)
	rr(c, RIGHT_RECT, CARD, 12.0, EDGE, 1.0)

# ── 首领 1×8 技能盘（与矩阵 C1–C8 严格纵向对齐）────────────────────────────────
static func _target_label(t: String) -> String:
	if t == "ROW_0_AND_1": return "前排"
	if BOSS_TARGETS.has(t): return str(BOSS_TARGETS[t])
	if t.begins_with("COLUMN_"):
		var parts: PackedStringArray = t.substr(7).split("_AND_")
		var out: Array[String] = []
		for p in parts: out.append("C%d" % (int(p) + 1))
		return "+".join(out)
	if t.begins_with("COL_"): return "C%d" % (int(t.substr(4)) + 1)
	return t

## 效果文本：基础数值来自 E.BOSS_SKILL_BASE，live_dmg / live_stacks 为本次战斗累计成长。
static func _skill_fx(s: Dictionary) -> String:
	var parts: Array = []
	var base: float = E.boss_skill_base_dmg(s)
	var live_dmg: float = E.boss_skill_dmg(s, base) if base > 0.0 else 0.0
	if live_dmg > 0.0: parts.append("伤害%d%s" % [int(roundf(live_dmg)), "↑" if live_dmg > base else ""])
	elif float(s.get("damage", 0.0)) > 0.0: parts.append("伤害%d" % int(roundf(float(s.damage))))
	if int(s.get("vuln", 0)) > 0: parts.append("易伤%d" % int(s.vuln))
	var st: Dictionary = E.boss_skill_base_stacks(s)
	var grown: bool = int(s.get("live_stacks", 0)) > 0
	for pair in [["poison", "剧毒"], ["burn", "灼烧"]]:
		var b: int = int(st[pair[0]])
		if b > 0: parts.append("%s%d%s" % [pair[1], E.boss_skill_stacks(s, b), "↑" if grown else ""])
	if float(s.get("freeze", 0.0)) > 0.0: parts.append("冻结%.1f秒" % float(s.freeze))
	if bool(s.get("clear_shield", false)): parts.append("清盾")
	return " · ".join(parts)

static func _diamond(c: CanvasItem, center: Vector2, r: float, fill: Color, edge: Color, bw: float = 1.5) -> void:
	var pts := PackedVector2Array([center + Vector2(0, -r), center + Vector2(r, 0), center + Vector2(0, r), center + Vector2(-r, 0)])
	c.draw_colored_polygon(pts, fill)
	c.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), edge, bw, true)

static func _draw_boss_skill(c: CanvasItem, i: int, sk: Dictionary, hovered: bool) -> void:
	var col: int = clampi(int(sk.get("col", i)), 0, D.MAX_SLOTS - 1)
	var size: int = clampi(int(sk.get("size", 1)), 1, D.MAX_SLOTS - col)
	var r: Rect2 = boss_cell_rect(col, size)
	var x: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	var ult: bool = bool(sk.get("is_ultimate", false))
	var cast_mode: bool = bool(sk.get("casting", false)) or float(sk.get("cast_rem", 0.0)) > 0.0
	var thaw: bool = float(sk.get("thaw_immunity_t", 0.0)) > 0.0
	var edge: Color = CYAN if hovered else (RED if cast_mode else (GOLD if ult else BOSS_BORDER))
	var fill: Color = Color("#FFE8EC") if cast_mode else (GOLD_SOFT if ult else BOSS_BG)
	rr(c, r, fill, 10.0, edge, 3.0 if (hovered or cast_mode) else 2.0)
	if cast_mode:
		var pk: float = _pulse(0.008)
		rr(c, r.grow(3.0), Color(RED, 0.05 + 0.08 * pk), 12.0, Color(RED, 0.45 + 0.55 * pk), 3.0)
	if thaw:
		rr(c, r.grow(-2.5), Color.TRANSPARENT, 9.0, Color(ICE, 0.6), 2.5)
		rr(c, Rect2(x + w - 76.0, y + 28.0, 70.0, 22.0), CARD, 6.0, ICE, 1.0)
		mid(c, Rect2(x + w - 76.0, y + 28.0, 70.0, 22.0), "解冻免疫", 13, ICE, 700)
	# 顶部 26px 色带：占格标 + 类型标（左） / 冷却或吟唱倒计时（右）
	var hc: Color = GOLD if ult else RED
	rr(c, Rect2(x + 2.0, y + 2.0, w - 4.0, 26.0), Color(hc, 0.09), 8.0)
	var tx: float = x + 8.0
	tx += _tag(c, Vector2(tx, y + 6.0), "%d格" % size, hc, 13) + 4.0
	_tag(c, Vector2(tx, y + 6.0), "大招" if ult else "技能", hc, 13)
	var sk_cd: float = maxf(0.1, float(sk.get("cooldown", 1.0)))
	var cur_cd: float = float(sk.get("current_cd", 0.0))
	var cd_txt: String = ("吟唱 %.1f秒" % maxf(0.0, float(sk.get("cast_rem", 0.0)))) if cast_mode else ("冷却 %.1f秒" % (sk_cd if cur_cd <= 0.001 else maxf(0.0, sk_cd - cur_cd)))
	txt(c, Vector2(x + w - _tw(cd_txt, 14) - 8.0, y + 22.0), cd_txt, 14, RED if cast_mode else CYAN, 700)
	# 中部：技能名 + 目标胶囊 + 1 行效果（成长数值金色 ↑ 标注）
	mid(c, Rect2(x + 4.0, y + 30.0, w - 8.0, 24.0), str(sk.get("name", "")), 17 if w < 260.0 else 18, TEXT, 800)
	var tl: String = _target_label(str(sk.get("target", "HATE_TARGET")))
	var pw: float = _pw(tl, 13)
	pill(c, Vector2(x + (w - pw) * 0.5, y + 56.0), tl, GOLD if ult else CYAN, 13)
	if cast_mode:
		# 吟唱期：大号红色菱形破招盾 + 吟唱进度条
		var mx: int = maxi(1, int(sk.get("max_pips", sk.get("shield_break", 1))))
		var left: int = clampi(int(sk.get("break_pips", mx)), 0, mx)
		var pr: float = 1.0 - float(sk.get("cast_rem", 0.0)) / maxf(0.01, float(sk.get("cast_time", 1.0)))
		var cy: float = y + 92.0
		var step: float = 30.0 if mx >= 3 else 34.0
		var cfx: String = _skill_fx(sk)
		if cfx != "":
			var cg: bool = float(sk.get("live_dmg", 0.0)) > 0.0 or int(sk.get("live_stacks", 0)) > 0
			txt(c, Vector2(x + 8.0, y + 70.0), cfx, 13, GOLD if cg else MUTED, 700 if cg else 600, HORIZONTAL_ALIGNMENT_LEFT, w - 16.0)
		for k in mx:
			var cx: float = x + w * 0.5 + (float(k) - float(mx - 1) * 0.5) * step
			_diamond(c, Vector2(cx, cy), 13.0, RED if k < left else Color("#E8EEF6"), RED if k < left else LOCK_EDGE, 2.0)
		bar(c, Rect2(x + 10.0, y + 110.0, w - 20.0, 6.0), pr, RED)
		mid(c, Rect2(x + 4.0, y + 114.0, w - 8.0, 14.0), "破招 %d/%d" % [left, mx], 12, RED, 700)
	else:
		# 常规期底部 6px 实时冷却条（从左往右填满即施放）
		var total: float = maxf(0.01, float(sk.get("cooldown", 1.0)))
		var k: float = clampf(float(sk.get("current_cd", 0.0)) / total, 0.0, 1.0)
		bar(c, Rect2(x + 8.0, y + r.size.y - 12.0, w - 16.0, 6.0), k, GOLD if ult else RED)
		var fx: String = _skill_fx(sk)
		var grown: bool = float(sk.get("live_dmg", 0.0)) > 0.0 or int(sk.get("live_stacks", 0)) > 0
		if fx != "":
			txt(c, Vector2(x + 8.0, y + 100.0), fx, 14, GOLD if grown else MUTED, 700 if grown else 600, HORIZONTAL_ALIGNMENT_LEFT, w - 16.0)
		if grown:
			# 战中成长：金色 ↑ 醒目标注（右下角胶囊，浮于效果行之上、冷却条之上）
			var gp: Rect2 = Rect2(x + w - 34.0, y + 82.0, 26.0, 22.0)
			rr(c, gp, Color(BUFF_RING, 0.16), 11.0, BUFF_RING, 1.5)
			mid(c, gp, "↑", 16, GOLD, 800)
		if float(sk.get("freeze_t", 0.0)) > 0.0:
			rr(c, Rect2(x + 8.0, y + r.size.y - 14.0, w - 16.0, 10.0), Color(ICE, 0.30), 4.0)
			rr(c, Rect2(x + 8.0, y + r.size.y - 36.0, 18.0, 18.0), CARD, 6.0, ICE, 1.0)
			mid(c, Rect2(x + 8.0, y + r.size.y - 36.0, 18.0, 18.0), "冻", 11, ICE, 700)
		if float(sk.get("slow_t", 0.0)) > 0.0:
			rr(c, Rect2(x + 8.0, y + r.size.y - 14.0, w - 16.0, 10.0), Color(VIOLET, 0.35), 4.0)

static func draw_boss_board(c: CanvasItem, run: RefCounted, hovered_skill: int) -> void:
	var sim: RefCounted = run.sim if run != null else null
	var boss: Dictionary = sim.boss if sim != null else {}
	# 左侧 200×128 首领行头
	var hr: Rect2 = boss_header_rect()
	rr(c, hr, BOSS_BG, 12.0, BOSS_BORDER, 1.5)
	rr(c, Rect2(hr.position.x, hr.position.y + 12.0, 5.0, hr.size.y - 24.0), RED, 2.5)
	var hx: float = hr.position.x + 14.0
	txt(c, Vector2(hx, hr.position.y + 22.0), "首领", 12, RED, 700)
	txt(c, Vector2(hx, hr.position.y + 46.0), str(boss.get("name", "首领")), 17, TEXT, 800, HORIZONTAL_ALIGNMENT_LEFT, hr.size.x - 22.0)
	var px: float = hx
	px += _tag(c, Vector2(px, hr.position.y + 56.0), "首领 8 格技能盘", RED, 11) + 4.0
	var exposed: bool = float(boss.get("exposed_t", 0.0)) > 0.0
	var enrage: int = int(boss.get("enrage_stacks", 0))
	if exposed:
		pill(c, Vector2(hx, hr.position.y + 88.0), "暴露 %.1f秒" % maxf(0.0, float(boss.get("exposed_t", 0.0))), GOLD, 12)
	elif enrage > 0:
		rr(c, Rect2(hx, hr.position.y + 88.0, _pw("狂暴×%d" % enrage, 12), 24.0), Color(RED, 0.10), 12.0, RED, 1.0)
		txt(c, Vector2(hx + 8.0, hr.position.y + 105.0), "狂暴×%d" % enrage, 12, RED, 700)
	else:
		rr(c, Rect2(hx, hr.position.y + 88.0, _pw("常规运转", 12), 24.0), Color(GREEN, 0.10), 12.0, Color(GREEN, 0.6), 1.0)
		txt(c, Vector2(hx + 8.0, hr.position.y + 105.0), "常规运转", 12, GREEN, 700)
	# 中央 1×8 首领槽底（与玩家 C1–C8 列严格同宽）
	for col in D.MAX_SLOTS:
		var sr: Rect2 = boss_cell_rect(col, 1)
		rr(c, sr, Color("#FFEAEE"), 9.0, BOSS_BORDER, 1.0)
		txt(c, Vector2(sr.position.x + 7.0, sr.position.y + 40.0), "B%d" % (col + 1), 13, Color("#E3A7B4"), 700)
	# 首领 1/2/3 格技能卡
	var skills: Array = boss.get("skills", [])
	for i in skills.size():
		if not (skills[i] is Dictionary): continue
		_draw_boss_skill(c, i, skills[i], i == hovered_skill)

# ── 左侧 4 行英雄行头 ─────────────────────────────────────────────────────────
static func _hero_of(run: RefCounted, sim: RefCounted, r: int) -> Dictionary:
	if sim != null and r < sim.heroes.size(): return sim.heroes[r]
	if r < run.roster.size():
		var h: Dictionary = D.HEROES.get(str(run.roster[r].get("hero_id", "")), {})
		var core: Dictionary = D.CORES.get(str(run.roster[r].get("core_id", "")), {})
		return {"name": str(h.get("name", "")), "role": str(core.get("role", "")), "theme_color": h.get("theme_color", CYAN)}
	return {}

## net 可传 rm_net.gd 实例（读 seats[row] 的 name / is_ai）或 Array[Dictionary] 座位表；null 则不绘制身份胶囊。
static func draw_hero_headers(c: CanvasItem, run: RefCounted, swap_src: int, net = null) -> void:
	if run == null: return
	var sim: RefCounted = run.sim
	var seats = net.seats if net != null and not (net is Array) else net
	var hate_row: int = int(sim.get_hate_target().get("row", -1)) if sim != null else -1
	var phase: String = str(run.phase)
	var prep: bool = phase.begins_with("prep")
	for r in D.ROWS:
		var rc: Rect2 = hero_rect(r)
		var x: float = rc.position.x
		var y: float = rc.position.y
		var hero: Dictionary = _hero_of(run, sim, r)
		var theme: Color = hero.get("theme_color", CYAN)
		var sel: bool = int(run.selected_row) == r
		var downed: bool = bool(hero.get("downed", false))
		rr(c, rc, CARD, 12.0, CYAN if sel else EDGE, 2.5 if sel else 1.0)
		rr(c, Rect2(x, y + 12.0, 5.0, rc.size.y - 24.0), theme, 2.5)
		rr(c, Rect2(x + 12.0, y + 8.0, 48.0, 22.0), Color(MUTED, 0.10), 6.0)
		mid(c, Rect2(x + 12.0, y + 8.0, 48.0, 22.0), "%d号位" % (r + 1), 13, MUTED, 700)
		txt(c, Vector2(x + 66.0, y + 26.0), str(hero.get("name", "")), 18, TEXT, 800, HORIZONTAL_ALIGNMENT_LEFT, rc.size.x - 70.0)
		var gold: int = int(run.roster[r].get("gold", 0)) if r < run.roster.size() else 0
		var gt: String = "★%d" % gold
		var gw: float = _tw(gt, 16) + 14.0
		rr(c, Rect2(x + 12.0, rc.end.y - 32.0, gw, 26.0), GOLD_SOFT, 7.0, Color(GOLD, 0.5), 1.0)
		mid(c, Rect2(x + 12.0, rc.end.y - 32.0, gw, 26.0), gt, 16, GOLD_INK, 800)
		# 联机/AI 身份胶囊（金币旁）
		if seats != null and r < seats.size() and seats[r] is Dictionary:
			var seat: Dictionary = seats[r]
			var is_ai: bool = bool(seat.get("is_ai", false))
			var pname: String = str(seat.get("name", "")).strip_edges()
			var label: String = "AI托管" if is_ai else (pname if pname != "" else "玩家")
			var scol: Color = VIOLET if is_ai else CYAN
			var pw: float = _pw(label, 13)
			pill(c, Vector2(x + rc.size.x - 8.0 - pw, y + 30.0), label, scol, 13)
		# 职责 + 仇恨 / 嘲讽标记
		var role_txt: String = str(ROLES.get(str(hero.get("role", "")), "职责"))
		_tag(c, Vector2(x + 12.0, y + 32.0), role_txt, theme, 13)
		var tx: float = x + 12.0 + _tw(role_txt, 13) + 10.0
		if r == hate_row and not downed:
			_tag(c, Vector2(tx, y + 32.0), "◎仇恨", RED, 13)
		elif float(hero.get("taunt_t", 0.0)) > 0.0:
			_tag(c, Vector2(tx, y + 32.0), "嘲讽", CYAN, 13)
		# 生命条 + 护盾叠条
		var br: Rect2 = Rect2(x + 14.0, y + 62.0, rc.size.x - 28.0, 18.0)
		var mx: float = maxf(1.0, float(hero.get("max_hp", 1.0)))
		var hp: float = float(hero.get("hp", 0.0))
		var hk: float = clampf(hp / mx, 0.0, 1.0)
		bar(c, br, hk, GREEN if hk >= 0.35 else RED)
		var sh: float = float(hero.get("shield", 0.0))
		if sh > 0.0:
			rr(c, Rect2(br.position.x + br.size.x * hk, br.position.y, br.size.x * minf(sh / mx, 1.0 - hk), br.size.y), ICE, 5.0)
		txt(c, Vector2(br.position.x + 8.0, br.position.y + 15.0), "%d/%d" % [int(ceilf(hp)), int(mx)], 14, TEXT, 700)
		if sh > 0.0:
			txt(c, Vector2(br.end.x - 70.0, br.position.y + 15.0), "护盾%d" % int(sh), 14, CARD, 800, HORIZONTAL_ALIGNMENT_RIGHT, 64.0)
		# 战斗状态短标
		if not prep:
			var tags: Array = []
			if int(hero.get("vuln_stacks", 0)) > 0: tags.append(["易伤%d" % int(hero.get("vuln_stacks", 0)), RED])
			if int(hero.get("poison", 0)) > 0: tags.append(["剧毒%d" % int(hero.get("poison", 0)), POISON])
			if int(hero.get("burn", 0)) > 0: tags.append(["灼烧%d" % int(hero.get("burn", 0)), BURN])
			if int(hero.get("regen", 0)) > 0: tags.append(["再生%d" % int(hero.get("regen", 0)), GREEN])
			var sx: float = x + 14.0
			for t in tags:
				sx += _tag(c, Vector2(sx, y + 86.0), str(t[0]), t[1] as Color) + 4.0
		# 整备期换位按钮：选源行时暖金底白字高对比
		if prep:
			var btn: Rect2 = swap_btn_rect(r)
			var hot_swap: bool = swap_src == r
			rr(c, btn, GOLD if hot_swap else GOLD_SOFT, 7.0, GOLD if hot_swap else EDGE, 2.0 if hot_swap else 1.0)
			mid(c, btn, "选目标行" if hot_swap else "换位", 14, CARD if hot_swap else GOLD_INK, 800 if hot_swap else 700)
		if downed:
			rr(c, rc, Color(1, 1, 1, 0.78), 12.0, CYAN if sel else RED, 2.5 if sel else 1.5)
			mid(c, rc, "已阵亡", 22, RED, 800)

# ── 列标题 / 未解锁列 / 危险列预警 ───────────────────────────────────────────
static func draw_matrix_grid(c: CanvasItem, run: RefCounted) -> void:
	var unlocked: Array = run.unlocked_cols() if run != null else []
	var sim: RefCounted = run.sim if run != null else null
	var fight: bool = run != null and str(run.phase) == "combat" or (sim != null and bool(sim.get("in_combat")))
	var danger: Array = sim.boss.get("danger_cols", []) if sim != null else []
	for row in D.ROWS:
		for col in D.MAX_SLOTS:
			var open_cell: bool = unlocked.has(col)
			rr(c, cell_rect(row, col), SURFACE_ALT if open_cell else LOCK_BG, 9.0, EDGE if open_cell else LOCK_EDGE, 1.0)
	var dcol: Color = VIOLET if fight else ICE
	# 共享 C1–C8 列标题栏：夹在首领 1×8 技能盘与玩家矩阵之间
	for col in D.MAX_SLOTS:
		var cr: Rect2 = cell_rect(0, col)
		var hd: Rect2 = Rect2(cr.position.x, COL_HDR_Y, cr.size.x, COL_HDR_H)
		var open: bool = unlocked.has(col)
		var hot: bool = danger.has(col)
		rr(c, hd, Color(dcol, 0.12) if hot else LOCK_BG, 7.0, dcol if hot else EDGE, 1.5 if hot else 1.0)
		var lock_txt: String = ("C%d" % (col + 1)) if open else ("第%d幕" % (2 if D.ACT_UNLOCKED_COLS[2].has(col) else 3))
		mid(c, hd, lock_txt, 15, TEXT if open else MUTED, 800)
		if hot:
			var full: Rect2 = Rect2(cr.position.x, GRID_Y, cr.size.x, cell_rect(D.ROWS - 1, col).end.y - GRID_Y)
			rr(c, full, Color(dcol, 0.07), 10.0)
			_dash_box(c, full.grow(2.0), dcol, 2.5)
			rr(c, hd, Color(dcol, 0.18), 7.0, dcol, 1.5)
			mid(c, hd, "⚠ C%d 冻结" % (col + 1), 15, VIOLET if fight else ICE, 800)

# ── 道具卡 ────────────────────────────────────────────────────────────────────
static func _summary(id: String, def: Dictionary, tier: int) -> String:
	var parts: Array = []
	if def.has("t_dmg"): parts.append("伤害%d" % int(round(D.tier_val(id, "dmg", tier))))
	if def.has("t_shield"): parts.append("护盾%d" % int(round(D.tier_val(id, "shield", tier))))
	if def.has("t_heal"): parts.append("治疗%d" % int(round(D.tier_val(id, "heal", tier))))
	if def.has("t_charge"): parts.append("充%.1f秒" % D.tier_val(id, "charge", tier))
	if parts.is_empty() and def.has("t_stacks"): parts.append("%d层" % int(round(D.tier_val(id, "stacks", tier))))
	if not parts.is_empty(): return " · ".join(parts)
	var d: String = str(def.get("desc", "")).replace("%", "％")
	var cut: int = d.find("；")
	if cut < 0: cut = d.find("。")
	if cut > 18: cut = 18
	return d.substr(0, cut).strip_edges() + ("…" if cut < d.length() else "")

static func _badge(c: CanvasItem, p: Vector2, def: Dictionary, col: Color, a: float) -> void:
	var r: float = 15.0
	rr(c, Rect2(p.x - r, p.y - r, r * 2.0, r * 2.0), Color(col, 0.10 * a), 8.0, Color(col, 0.55 * a), 1.5)
	var w: float = 3.2
	var c1: Color = Color(col, a)
	match str(def.get("category", "")):
		"ARMOR":
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -10), p + Vector2(9, -5), p + Vector2(6, 7), p + Vector2(0, 10), p + Vector2(-6, 7), p + Vector2(-9, -5)]), c1)
		"WEAPON":
			c.draw_line(p + Vector2(-8, 8), p + Vector2(8, -8), c1, w + 1.0, true)
			c.draw_line(p + Vector2(-7, -3), p + Vector2(3, 7), c1, w, true)
		"SPELL":
			for k in 4:
				var ang: float = float(k) * PI * 0.5 - PI * 0.5
				c.draw_colored_polygon(PackedVector2Array([
					p + Vector2(cos(ang), sin(ang)) * 10.0,
					p + Vector2(cos(ang + 2.4), sin(ang + 2.4)) * 3.5, p,
					p + Vector2(cos(ang - 2.4), sin(ang - 2.4)) * 3.5]), c1)
		"TACTIC":
			c.draw_polyline(PackedVector2Array([p + Vector2(-7, -7), p + Vector2(7, -7), p, p + Vector2(7, 7), p + Vector2(-7, 7), p]), c1, w, true)
		_:
			if bool(def.get("is_core", false)) or bool(def.get("is_artifact", false)):
				c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -10), p + Vector2(8, 0), p + Vector2(0, 10), p + Vector2(-8, 0)]), c1)
			else:
				c.draw_line(p + Vector2(-1, -8), p + Vector2(-1, 8), c1, w, true)
				c.draw_arc(p + Vector2(5, 6), 3.0, -PI * 0.5, PI * 0.5, 8, c1, w, true)

static func _pin(c: CanvasItem, r: Rect2, d: String, col: Color, a: float) -> void:
	var pr: Rect2
	match d:
		"UP": pr = Rect2(r.position.x + (r.size.x - 20.0) * 0.5, r.position.y + 27.0, 20.0, 20.0)
		"DOWN": pr = Rect2(r.position.x + (r.size.x - 20.0) * 0.5, r.end.y - 34.0, 20.0, 20.0)
		"LEFT": pr = Rect2(r.position.x + 3.0, r.position.y + r.size.y * 0.5 - 10.0, 20.0, 20.0)
		"RIGHT": pr = Rect2(r.end.x - 23.0, r.position.y + r.size.y * 0.5 - 10.0, 20.0, 20.0)
		_: return
	rr(c, pr, Color(col, 0.14 * a), 8.0, Color(col, 0.75 * a), 1.5)
	mid(c, pr, str(ARROWS.get(d, "")), 13, Color(col, a), 800)

## 卡内顶部实时数值胶囊（y+6 严格位于卡片内部；彩色实底 + 白色粗体；成长后加金环与 ↑ 前缀）。
static func _draw_badges(c: CanvasItem, rect: Rect2, item: Dictionary, sim_item: Dictionary, sim: RefCounted, fade: float) -> void:
	var badges: Array[Dictionary] = E.display_badges(item, sim_item, sim)
	if badges.is_empty(): return
	var gap: float = 4.0
	var widths: Array[float] = []
	var total: float = 0.0
	for b in badges:
		var w: float = _tw(str(b.val), 15) + (14.0 if bool(b.get("buffed", false)) else 0.0) + 14.0
		widths.append(w)
		total += w + gap
	total -= gap
	var bh: float = 24.0
	var bx: float = rect.position.x + (rect.size.x - total) * 0.5
	var by: float = rect.position.y + 6.0
	for i in badges.size():
		var b: Dictionary = badges[i]
		var col: Color = BADGE_COLORS.get(str(b.get("kind", "")), CYAN)
		var buffed: bool = bool(b.get("buffed", false))
		var br: Rect2 = Rect2(bx, by, widths[i], bh)
		rr(c, br, Color(col, fade), bh * 0.5)
		if buffed:
			rr(c, br.grow(-1.5), Color.TRANSPARENT, bh * 0.5, Color(BUFF_RING, fade), 2.0)
		mid(c, br, ("↑" if buffed else "") + str(b.val), 15, Color(1, 1, 1, fade), 800)
		bx += widths[i] + gap

static func draw_item_card(c: CanvasItem, rect: Rect2, item: Dictionary, sim_item: Dictionary, opts: Dictionary = {}, sim = null) -> void:
	var id: String = str(item.get("item_id", ""))
	var def: Dictionary = D.ITEMS.get(id, {})
	if def.is_empty(): return
	var tier: int = clampi(int(item.get("tier", 0)), 0, D.Tier.DIAMOND)
	var tcol: Color = D.TIER_COLORS[tier]
	var cat: Color = D.CATEGORY_COLORS.get(str(def.get("category", "")), CYAN)
	var x: float = rect.position.x
	var y: float = rect.position.y
	var w: float = rect.size.x
	var h: float = rect.size.y
	var a: float = float(opts.get("alpha", 1.0))
	var dim: bool = bool(opts.get("dim", false))
	var fade: float = (0.32 if dim else 1.0) * a
	var is_core: bool = bool(def.get("is_core", false))
	# 1) 稀有度外框 3px：金阶暖白底、钻阶晶青底 + 微脉冲内框
	var fill: Color = Color("#FFFDF5") if tier == D.Tier.GOLD else (Color("#F0FDFF") if tier == D.Tier.DIAMOND else CARD)
	rr(c, rect, Color(fill, a), 11.0, Color(tcol, fade), 3.0)
	if tier == D.Tier.DIAMOND: rr(c, rect.grow(-4.0), Color.TRANSPARENT, 8.0, Color(tcol, 0.5 * _pulse() * fade), 1.5)
	# 3) 四边方向箭头（上 y+32 / 下 end.y-34 / 左右边中点）
	for d in def.get("directions", []):
		var dr: Rect2
		match str(d):
			"UP": dr = Rect2(x + (w - 24.0) * 0.5, y + 32.0, 24.0, 24.0)
			"DOWN": dr = Rect2(x + (w - 24.0) * 0.5, rect.end.y - 34.0, 24.0, 24.0)
			"LEFT": dr = Rect2(x + 3.0, y + h * 0.5 - 12.0, 24.0, 24.0)
			"RIGHT": dr = Rect2(rect.end.x - 27.0, y + h * 0.5 - 12.0, 24.0, 24.0)
			_: continue
		rr(c, dr, Color(cat, 0.16 * fade), 9.0, Color(cat, 0.8 * fade), 1.8)
		mid(c, dr, str(ARROWS.get(str(d), "")), 16, Color(cat, fade), 800)
	# 4) 中央清晰大图标
	_badge(c, Vector2(x + w * 0.5, y + h * 0.48), def, cat, fade)
	# 5) 大号清晰道具名称（y+h*0.64）
	mid(c, Rect2(x + 4.0, y + h * 0.64 - 11.0, w - 8.0, 22.0), str(def.get("name", "")), 17 if w < 200.0 else 18, Color(TEXT, fade), 800)
	# 6) 右下角价格胶囊（购入价 / 售出价；核心显示极简锁标）
	var price: int = -1
	if opts.has("shop_price"): price = int(opts.get("shop_price", 0))
	elif not is_core: price = maxi(1, int(round(float(def.get("cost", 0)) * [0.5, 0.75, 1.1, 1.6][tier]))) if int(def.get("cost", 0)) > 0 else -1
	var pr_txt: String = "%d金" % price if price >= 0 else ("🔒" if is_core else "")
	if pr_txt != "":
		var pw: float = _tw(pr_txt, 13) + 14.0
		var pr: Rect2 = Rect2(rect.end.x - pw - 5.0, rect.end.y - 24.0, pw, 20.0)
		rr(c, pr, Color("#FEF3C7", fade), 10.0, Color("#F59E0B", fade), 1.0)
		mid(c, pr, pr_txt, 13, Color(GOLD_INK, fade), 800)
	# 7) 战斗期底部 6px 冷却进度条（左→右）；商店可升阶时左下角暖金胶囊
	var mode: String = str(def.get("trigger_mode", "CD"))
	if mode != "PASSIVE" and not sim_item.is_empty():
		var cdv: float = float(sim_item.get("current_cd", 0.0))
		var cd_total: float = D.effective_cd(id, tier, item.get("mods", {}))
		if mode == "CONDITION":
			cdv = float(sim_item.get("trigger_lock", 0.0))
			cd_total = maxf(1.0, float(def.get("internal_cd", 1.0)))
		bar(c, Rect2(x + 6.0, y + h - 9.0, w - 12.0, 6.0), clampf(cdv / cd_total, 0.0, 1.0), cat)
	if bool(opts.get("upgrade_ribbon", false)):
		var uw: float = _tw("▲ 升阶", 13) + 14.0
		var ur: Rect2 = Rect2(x + 6.0, rect.end.y - 25.0, uw, 21.0)
		rr(c, ur, Color(BUFF_RING, fade), 10.0, Color("#B45309", fade), 1.0)
		mid(c, ur, "▲ 升阶", 13, Color(CARD, fade), 800)
	# 战斗状态覆盖层（冻结 / 加速 / 减速）
	if float(sim_item.get("freeze_t", 0.0)) > 0.0:
		rr(c, rect.grow(-1.5), Color(ICE, 0.16 * fade), 10.0, Color(ICE, 0.9 * fade), 2.0)
		rr(c, Rect2(x + 4.0, y + h * 0.5 - 11.0, 22.0, 22.0), CARD, 6.0, ICE, 1.0)
		mid(c, Rect2(x + 4.0, y + h * 0.5 - 11.0, 22.0, 22.0), "冻", 12, ICE, 800)
	if float(sim_item.get("haste_t", 0.0)) > 0.0: rr(c, rect.grow(-1.5), Color(GOLD, 0.06 * fade), 10.0, Color(GOLD, 0.9 * fade), 2.0)
	var slow: float = float(sim_item.get("slow_t", 0.0))
	if slow > 0.0: rr(c, Rect2(x + 6.0, y + h - 12.0, (w - 12.0) * clampf(slow, 0.0, 1.0), 8.0), Color(VIOLET, 0.35 * fade), 4.0)
	# 交互高亮
	if dim: rr(c, rect, Color(BG, 0.45), 11.0)
	if bool(opts.get("highlight", false)): rr(c, rect.grow(3.0), Color.TRANSPARENT, 13.0, CYAN, 3.0)
	if bool(opts.get("merge_glow", false)):
		rr(c, rect.grow(4.0), Color(GOLD, 0.10), 14.0, GOLD, 5.0)
		var mr: Rect2 = Rect2(x + w * 0.5 - 58.0, y - 24.0, 116.0, 24.0)
		rr(c, mr, GOLD, 8.0, CARD, 1.0)
		mid(c, mr, "▲ 合成升阶", 13, CARD, 800)
	# 2) 卡内顶部实时数值胶囊（最上层，严格位于卡片内部；场上/背包/商店全显示）
	if not dim: _draw_badges(c, rect, item, sim_item, sim, fade)

# ── 可折叠 8 格备用背包抽屉（顶部展开于首领行）────────────────────────────────
static func draw_backpack_drawer(c: CanvasItem, run: RefCounted, drag_state: Dictionary, hover_uid: int) -> void:
	if run == null: return
	var cr: Rect2 = bag_close_rect()
	if not bool(drag_state.get("bag_open", false)):
		return
	rr(c, Rect2(BAG_RECT.position + Vector2(-2.0, 3.0), BAG_RECT.size + Vector2(4.0, 4.0)), BAG_SHADOW, 16.0)
	rr(c, BAG_RECT, CARD, 14.0, CYAN, 2.0)
	var used: int = int(run.stash_used_slots()) if run.has_method("stash_used_slots") else 0
	txt(c, Vector2(BAG_RECT.position.x + 12.0, BAG_RECT.position.y + 24.0), "备用背包（按 B 收起） · 已用 %d / %d 格 · 可放核心，支持推挤与合成" % [used, D.STASH_SLOTS], 16, TEXT, 700)
	rr(c, cr, Color(RED, 0.10), 7.0, Color(RED, 0.6), 1.0)
	mid(c, cr, "×", 18, RED, 700)
	var sim: RefCounted = run.sim
	for i in D.STASH_SLOTS:
		var br: Rect2 = bag_cell_rect(i)
		rr(c, br, SURFACE_ALT, 9.0, EDGE, 1.0)
		txt(c, Vector2(br.position.x + 6.0, br.position.y + 16.0), "B%d" % (i + 1), 12, Color("#7A93B0"), 600)
	var d_uid: int = int(drag_state.get("uid", -1))
	var d_id: String = str(drag_state.get("item_id", ""))
	var d_sz: int = maxi(1, int(drag_state.get("size", 1)))
	var to_bag: bool = bool(drag_state.get("to_bag", false))
	var p_col: int = int(drag_state.get("to_col", -1))
	var m_col: int = int(drag_state.get("merge_col", -1))
	var moving: Dictionary = {}
	for mv in drag_state.get("moves", []): moving[int(mv.get("uid", -1))] = int(mv.get("col", 0))
	var cols: Dictionary = {}
	var occ: Dictionary = {}
	for it in run.stash_items:
		var uid: int = int(it.get("uid", -1))
		var c0: int = int(it.get("col", 0))
		var sz: int = int(it.get("size", 1))
		var cur_col: int = c0 if d_uid == uid and to_bag else int(moving.get(uid, c0))
		var opts: Dictionary = {}
		var rc: Rect2 = bag_cell_rect(cur_col, sz)
		if d_uid == uid and not to_bag: opts["dim"] = true
		elif moving.has(uid):
			rc = bag_cell_rect(int(moving[uid]), sz)
			opts["highlight"] = true
		cols[c0] = rc
		if uid == hover_uid: opts["highlight"] = true
		if m_col >= 0 and c0 == m_col and str(it.get("item_id", "")) == d_id: opts["merge_glow"] = true
		for k in sz: occ[cur_col + k] = true
		draw_item_card(c, rc, it, _sim_by_uid(run, uid), opts, sim)
	for i in D.STASH_SLOTS:
		if not occ.has(i): mid(c, bag_cell_rect(i), "空", 13, Color("#8AA1BD"), 600)
	if d_uid >= 0 and to_bag and p_col >= 0 and p_col + d_sz <= D.STASH_SLOTS:
		var drop: Rect2 = bag_cell_rect(p_col, d_sz)
		if m_col >= 0:
			rr(c, bag_cell_rect(m_col, d_sz).grow(3.0), Color(GOLD, 0.10), 12.0, GOLD, 4.0)
			var mr: Rect2 = Rect2(drop.position.x + drop.size.x * 0.5 - 58.0, drop.position.y - 14.0, 116.0, 24.0)
			rr(c, mr, GOLD, 8.0, CARD, 1.0)
			mid(c, mr, "▲ 合成升阶", 13, CARD, 800)
		elif bool(drag_state.get("ok", false)):
			rr(c, drop, Color(GREEN, 0.10), 10.0, GREEN, 3.0)
			_dash_box(c, drop, GREEN, 2.0)
		else:
			rr(c, drop, Color(RED, 0.08), 10.0, RED, 2.0)
	# 背包内拖拽：到相邻列道具的联动连线
	if bool(drag_state.get("from_bag", false)) and cols.has(int(drag_state.get("from_col", -1))):
		var a: Vector2 = (cols[int(drag_state.get("from_col", -1))] as Rect2).get_center()
		for i in cols:
			var ic: int = int(i)
			if ic != p_col + d_sz and ic != p_col - int(drag_state.get("src_size", d_sz)): continue
			var b: Vector2 = (cols[i] as Rect2).get_center()
			c.draw_line(a, b, Color(CYAN, 0.25), 10.0, true)
			c.draw_line(a, b, CYAN, 3.0, true)
			rr(c, Rect2(b.x - 5.0, b.y - 5.0, 10.0, 10.0), CARD, 5.0, CYAN, 1.5)

# ── 拖拽联动连线 / 落点 / 合成预览 / 浮卡 ────────────────────────────────────
static func _links(run: RefCounted, focus: Dictionary) -> Array:
	var dirs: Array = D.ITEMS.get(str(focus.get("item_id", "")), {}).get("directions", [])
	var out: Array = []
	for d in (dirs if not dirs.is_empty() else ["LEFT", "RIGHT", "UP", "DOWN"]):
		for it in run.sim.get_adjacent_items(focus, str(d)):
			var tdirs: Array = D.ITEMS.get(str(it.get("item_id", "")), {}).get("directions", [])
			if dirs.has(d) or tdirs.has(str(OPP.get(str(d), ""))): out.append(it)
	return out

static func draw_drag_overlay(c: CanvasItem, run: RefCounted, drag: Dictionary, preview: Dictionary) -> void:
	if run == null: return
	var sz: int = maxi(1, int(drag.get("size", 1)))
	var id: String = str(drag.get("item_id", ""))
	var mouse: Vector2 = drag.get("mouse", preview.get("mouse", Vector2(480.0, 520.0)))
	if preview.has("row") and int(preview.get("row", -1)) >= 0:
		var tr: Rect2 = cell_rect(int(preview.get("row", 0)), int(preview.get("col", 0)), sz)
		if bool(preview.get("merge", false)):
			rr(c, tr, Color(GOLD, 0.10), 11.0, GOLD, 4.5)
			var mr: Rect2 = Rect2(tr.position.x + tr.size.x * 0.5 - 62.0, tr.position.y - 28.0, 124.0, 26.0)
			rr(c, mr, GOLD, 8.0, CARD, 1.5)
			mid(c, mr, "【合成升阶】", 14, CARD, 800)
		elif bool(preview.get("ok", false)):
			var gc: Color = GOLD if bool(preview.get("gift", false)) else GREEN
			rr(c, tr, Color(gc, 0.10), 11.0, gc, 3.0)
			_dash_box(c, tr, gc, 2.0)
			mid(c, tr, "互赠" if bool(preview.get("gift", false)) else "放置", 16, gc, 800)
		else:
			rr(c, tr, Color(RED, 0.08), 11.0, RED, 2.0)
			mid(c, tr, "不可放置", 14, RED, 700)
		# 跨格相邻联动连线
		var a: Vector2 = tr.get_center()
		var lc: Color = GOLD if (D.ITEMS.get(id, {}).get("directions", []) as Array).is_empty() else CYAN
		for it in _links(run, preview):
			var b: Vector2 = cell_rect(int(it.row), int(it.col), int(it.size)).get_center()
			c.draw_line(a, b, Color(lc, 0.25), 10.0, true)
			c.draw_line(a, b, lc, 3.0, true)
			rr(c, Rect2(b.x - 5.0, b.y - 5.0, 10.0, 10.0), CARD, 5.0, lc, 1.5)
	# 跟随鼠标的半透明浮卡
	if id != "" and D.ITEMS.has(id):
		var fs: Vector2 = cell_rect(0, 0, sz).size
		var it_copy: Dictionary = drag.get("item", {})
		if it_copy.is_empty(): it_copy = {"item_id": id, "tier": int(drag.get("tier", 0)), "mods": drag.get("mods", {})}
		draw_item_card(c, Rect2(mouse - fs * 0.5, fs), it_copy, drag.get("sim_item", {}), {"alpha": 0.86}, run.sim)

# ── 战斗光束与触发闪光 ────────────────────────────────────────────────────────
static func draw_board_fx(c: CanvasItem, beams: Array, flashes: Array) -> void:
	for f in flashes:
		var fr: Rect2 = f.get("rect", cell_rect(int(f.get("row", 0)), int(f.get("col", 0)), int(f.get("size", 1)))).grow(3.0)
		var fc: Color = f.get("color", GOLD)
		var fk: float = clampf(float(f.get("k", f.get("alpha", 1.0))), 0.0, 1.0)
		rr(c, fr, Color(fc, 0.12 * fk), 12.0, Color(fc, 0.9 * fk), 3.0)
	for b in beams:
		var col: Color = b.get("color", CYAN)
		var ak: float = clampf(float(b.get("k", b.get("alpha", 1.0))), 0.0, 1.0)
		var pa: Vector2 = b.get("a", Vector2.ZERO)
		var pb: Vector2 = b.get("b", Vector2.ZERO)
		if pa == Vector2.ZERO and b.has("from"):
			pa = cell_rect(int(b.from.row), int(b.from.col), int(b.from.get("size", 1))).get_center()
		if pb == Vector2.ZERO and b.has("to"):
			pb = cell_rect(int(b.to.row), int(b.to.col), int(b.to.get("size", 1))).get_center()
		c.draw_line(pa, pb, Color(col, 0.18 * ak), 16.0, true)
		c.draw_line(pa, pb, Color(col, 0.85 * ak), 6.0, true)
		c.draw_line(pa, pb, Color(1, 1, 1, 0.9 * ak), 2.0, true)
