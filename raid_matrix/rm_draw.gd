extends RefCounted
## Raid Matrix 纯静态渲染工具（1920×1080）：顶部 52px HUD / 132px 剧场 / 首领 2×8 + 左侧 600×252 信息卡 / 英雄 600×144 信息卡 / 4×8 矩阵 / 顶部展开背包 / 144×144 道具卡 / 拖拽连线 / 战斗光束。
## 纯 static、无状态；明亮星塔风，语义色对齐 D.THEME_LIGHT。

const D := preload("res://raid_matrix/rm_data.gd")
const E := preload("res://raid_matrix/rm_effects.gd")

static var _icon_cache: Dictionary = {}

# ── 全宽 1920×1080 布局预算（rm_board.gd / rm_main.gd 复用做输入命中）───────────
# 顶部 52 HUD + 132 剧场（y 52..184）→ 首领 2×8（y 190..442）→ 列头 446..470 → 4×8 矩阵（474..1068）。
# BOSS 2×8、背包 1×8、列标 C1..C8 与玩家 4×8 共用 GRID_X / CELL_W；BOSS 信息卡与 4 行英雄信息卡共用 HERO_X / HERO_W。
# 网格右缘 640 + 8*144 + 7*10 = 1862；矩阵底缘 474 + 4*144 + 3*6 = 1068（底留 12px）；首领 190 + 2*122 + 8 = 442（紧贴列头 446）。
const TOP_HUD_H := 52.0
const THEATER_H := 132.0
const TOP_RIGHT_STAGE := Rect2(1252.0, 56.0, 644.0, 124.0) # 原 BOSS 血量位，现放开战按钮 / 战中 DPS 统计
const WORK_Y := 190.0
const BOSS_Y := 190.0
const BOSS_ROW_H := 122.0
const BOSS_ROW_GAP := 8.0
const BOSS_H := 252.0
const HERO_X := 24.0
const HERO_W := 600.0
const BOSS_INFO_W := 600.0
const GRID_X := 640.0
const BOSS_GRID_X := 640.0
const CELL_W := 144.0
const CELL_H := 144.0
const BOSS_CELL_W := 144.0
const COL_GAP := 10.0
const BOSS_COL_GAP := 10.0
const ROW_GAP := 6.0
const COL_HDR_Y := 446.0
const COL_HDR_H := 24.0
const GRID_Y := 474.0
const UPPER_RIGHT_RECT := TOP_RIGHT_STAGE
const RIGHT_RECT := TOP_RIGHT_STAGE
const ENCOUNTER_RECT := Rect2(24.0, 190.0, 1838.0, 252.0) # 与下方总宽 24..1862 严格齐平
const BAG_RECT := Rect2(632.0, 190.0, 1238.0, 252.0)
const BAG_Y := 272.0
const BAG_CELL_H := 144.0
# 可自由整理（打开背包 / 拖拽换位 / 跨行传授 / 卖卡 / 换位 / 响应技切条件）的时段。
const EDIT_PHASES: Array[String] = ["prep", "personal_event", "boss_drop"]
const BAR_TRACK := Color("#64748B")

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
const Sim := preload("res://raid_matrix/rm_sim.gd")
const ARROWS := {"UP": "↑", "DOWN": "↓", "LEFT": "←", "RIGHT": "→"}
const LINK_NEW := Color("#00C896")    # 拖拽联动预览：有效供给（青绿实线 + 箭头）
const LINK_COND := Color("#EAB308")   # 条件供给（黄）
const LINK_GONE := Color("#FF5A36")   # 断开（红橙虚线 + −）
const LINK_MISS := Color("#94A3B8")   # 缺供能（灰色虚线）
const MARK_BLUE := Color("#2563EB")   # 对位敌技蓝色标记
const BOSS_TARGETS := {"HATE_TARGET": "1号位", "ALL_ALLIES": "全队", "FRONT_TWO": "前排", "FRONT": "前排", "BACK": "后排", "ROW_0": "1号位", "ROW_1": "2号位", "ROW_2": "3号位", "ROW_3": "4号位"}
const BADGE_COLORS := {"dmg": RED, "burn": BURN, "poison": POISON, "heal": GREEN, "regen": Color("#10B981"), "shield": ICE, "vuln": VIOLET, "freeze": ICE, "charge": CYAN, "haste": GOLD, "slow": VIOLET}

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

## 带 1px 深色描边的文字：保证血条数字在彩色填充与浅色底槽上都清晰可读。
static func _txt_out(c: CanvasItem, pos: Vector2, text: String, sz: int, col: Color, weight: int = 800, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, max_w: float = -1.0, halo: Color = Color(0.03, 0.07, 0.14, 0.7)) -> void:
	for off in [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, -1.0), Vector2(0.0, 1.0)]:
		c.draw_string(D.ui_font(weight), pos + off, text, align, max_w, sz, halo)
	c.draw_string(D.ui_font(weight), pos, text, align, max_w, sz, col)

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

static func _tag(c: CanvasItem, pos: Vector2, text: String, col: Color, sz: int = 12, solid: bool = false) -> float:
	var w: float = _tw(text, sz) + 12.0
	var h: float = float(sz) + 7.0
	rr(c, Rect2(pos, Vector2(w, h)), col if solid else Color(col, 0.12), 5.0, Color(col, 0.65), 1.0)
	txt(c, Vector2(pos.x + 6.0, pos.y + h * 0.5 + sz * 0.36), text, sz, CARD if solid else col, 700)
	return w

static func _dash_box(c: CanvasItem, r: Rect2, col: Color, w: float = 2.0) -> void:
	c.draw_dashed_line(r.position, Vector2(r.end.x, r.position.y), col, w, 8.0)
	c.draw_dashed_line(Vector2(r.end.x, r.position.y), r.end, col, w, 8.0)
	c.draw_dashed_line(r.end, Vector2(r.position.x, r.end.y), col, w, 8.0)
	c.draw_dashed_line(Vector2(r.position.x, r.end.y), r.position, col, w, 8.0)

static func _pulse(rate: float = 0.004) -> float:
	return 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * rate))

## 大巴扎式冷却遮罩：卡片边框内侧从底部向上平滑升起半透明遮罩，顶部画亮色液面线。
## 绘制层级位于纯白底色之上、稀有度外框/图标/文字/价格胶囊之下。
static func _draw_cd_veil(c: CanvasItem, rect: Rect2, ratio: float, veil_col: Color = Color(1.0, 0.80, 0.12, 0.28), line_col: Color = Color("#F59E0B", 0.88), inset: float = 5.5) -> void:
	var k: float = clampf(ratio, 0.0, 1.0)
	if k <= 0.002: return
	var inner: Rect2 = rect.grow(-inset)
	var rad: float = minf(6.0, inner.size.x * 0.5)
	var h: float = inner.size.y * k
	var veil: Rect2 = Rect2(inner.position.x, inner.end.y - h, inner.size.x, maxf(2.0, h))
	rr(c, veil, veil_col, rad)
	if k < 0.998:
		var ly: float = inner.end.y - h
		if k * inner.size.y >= 1.5:
			c.draw_line(Vector2(inner.position.x, ly), Vector2(inner.end.x, ly), line_col, 2.5, true)

# ── 几何辅助 ──────────────────────────────────────────────────────────────────
static func cell_rect(row: int, col: int, size: int = 1) -> Rect2:
	return Rect2(GRID_X + float(col) * (CELL_W + COL_GAP), GRID_Y + float(row) * (CELL_H + ROW_GAP), CELL_W * float(size) + COL_GAP * float(size - 1), CELL_H)

static func boss_header_rect() -> Rect2:
	return Rect2(HERO_X, BOSS_Y, BOSS_INFO_W, BOSS_H)

## row 0 = A1–A8 主攻/大招，row 1 = B1–B8 供能/响应；列宽 144 + 间距 10 与下方 4×8 矩阵严格同列。
static func boss_cell_rect(row: int, col: int, size: int = 1) -> Rect2:
	return Rect2(BOSS_GRID_X + float(col) * (BOSS_CELL_W + BOSS_COL_GAP), BOSS_Y + float(row) * (BOSS_ROW_H + BOSS_ROW_GAP), BOSS_CELL_W * float(size) + BOSS_COL_GAP * float(maxi(0, size - 1)), BOSS_ROW_H)

## 首领信息卡右子栏（244px 宽）：最多 3 枚 244×30 天赋胶囊，单列纵排，悬停/右键命中同一矩形。
static func boss_talent_rect(idx: int) -> Rect2:
	return Rect2(HERO_X + 344.0, BOSS_Y + 90.0 + float(clampi(idx, 0, 2)) * 36.0, 244.0, 30.0)

static func hero_rect(row: int) -> Rect2:
	return Rect2(HERO_X, GRID_Y + float(row) * (CELL_H + ROW_GAP), HERO_W, CELL_H)

## 英雄信息卡左子栏（304px 宽）第 2 行的 [换位] 按钮。
static func swap_btn_rect(row: int) -> Rect2:
	var r: Rect2 = hero_rect(row)
	return Rect2(r.position.x + 238.0, r.position.y + 31.0, 76.0, 24.0)

## 背包 8 格与下方 C1–C8 共用 GRID_X / CELL_W / COL_GAP，严格 1:1 对齐（同一 x 与宽度）。
static func bag_cell_rect(col: int, size: int = 1) -> Rect2:
	return Rect2(GRID_X + float(col) * (CELL_W + COL_GAP), BAG_Y, CELL_W * float(size) + COL_GAP * float(size - 1), BAG_CELL_H)

static func bag_close_rect() -> Rect2:
	return Rect2(BAG_RECT.end.x - 38.0, BAG_RECT.position.y + 4.0, 30.0, 28.0)

## 英雄信息卡右子栏（272px 宽）4 阶个人天赋：每行 4 枚 66×24 胶囊（间距 2），最多 10 枚排 3 行。
## rm_board.gd 用同一矩形做悬停/右键命中，把 {kind:"talent", rect} 交给 rm_tooltip。
static func hero_skill_rect(row: int, idx: int) -> Rect2:
	var r: Rect2 = hero_rect(row)
	var i: int = clampi(idx, 0, 9)
	return Rect2(r.position.x + 318.0 + float(i % 4) * 68.0, r.position.y + 30.0 + float(int(i / 4.0)) * 28.0, 66.0, 24.0)

static func skill_id_of(v: Variant) -> String:
	return str((v as Dictionary).get("id", "")) if v is Dictionary else str(v)

## 4 阶个人天赋条目 {"id","tier"}，兼容旧字符串（按 starting_tier 取阶）。
static func skill_tier_of(v: Variant) -> int:
	var sid: String = skill_id_of(v)
	var st: int = int(D.SKILLS.get(sid, {}).get("starting_tier", 0))
	return clampi(int((v as Dictionary).get("tier", st)) if v is Dictionary else st, 0, D.Tier.DIAMOND)

static func _sim_by_uid(run: RefCounted, uid: int) -> Dictionary:
	if run == null or run.sim == null: return {}
	for it in run.sim.items:
		if int(it.get("uid", -1)) == uid: return it
	return {}

# ── 顶部 52px HUD ─────────────────────────────────────────────────────────────
static func draw_top_hud(c: CanvasItem, run: RefCounted, _unused: int = -1) -> void:
	c.draw_rect(Rect2(0.0, 0.0, 1920.0, TOP_HUD_H), CARD)
	c.draw_rect(Rect2(0.0, TOP_HUD_H - 1.0, 1920.0, 1.0), EDGE)
	var battle: int = run.node_idx % 9 / 3
	var stage: String = "营地" if run.phase == "personal_event" else ("战利品" if run.phase == "boss_drop" else "第 %d 战" % (battle + 1))
	txt(c, Vector2(12, 33), "第 %d 幕 · %s" % [run.current_act(), stage], 16, TEXT, 700)
	txt(c, Vector2(151, 33), D.DIFFICULTY_NAMES[run.difficulty], 15, [GREEN, GOLD_INK, RED][run.difficulty], 700)
	for i in 3:
		var box := Rect2(192 + i * 122, 13, 112, 26)
		rr(c, box, GREEN if i < battle else (GOLD if i == battle else LOCK_EDGE), 7)
		mid(c, box, ["遭遇", "精英", "首领"][i], 14, CARD if i <= battle else MUTED, 700)
	var coins: int = int(run.revive_coins) if run != null else 0
	for i in D.REVIVE_COINS:
		txt(c, Vector2(576.0 + float(i) * 22.0, 33.0), "♥", 17, RED if i < coins else LOCK_EDGE, 700)
# ── 工作区背景 ────────────────────────────────────────────────────────────────
static func draw_workspace_bg(c: CanvasItem, _run = null) -> void:
	# 旧的中间/下方右框（UPPER_RIGHT_RECT）已迁移到剧场右侧 TOP_RIGHT_STAGE，由 rm_main 的整备/战中面板接管。
	c.draw_rect(Rect2(0.0, WORK_Y - 4.0, 1920.0, 1080.0 - (WORK_Y - 4.0)), BG)

# ── 首领 1×8 技能盘（与矩阵 C1–C8 严格纵向对齐）────────────────────────────────
static func _target_label(t: String) -> String:
	if t == "SELF": return "自身"
	if t == "ROW_0_AND_1": return "1·2号"
	if BOSS_TARGETS.has(t): return str(BOSS_TARGETS[t])
	if t.begins_with("COLUMN_"):
		var parts: PackedStringArray = t.substr(7).split("_AND_")
		var out: Array[String] = []
		for p in parts: out.append("C%d" % (int(p) + 1))
		return "指定列 " + "·".join(out)
	if t.begins_with("COL_"): return "指定列 C%d" % (int(t.substr(4)) + 1)
	return t

## 当前生效的目标文案：仇恨目标按存活与嘲讽实时解析，霜焰反噬同时标出 4 号位与 C4 冻结。
static func skill_target_text(sk: Dictionary, sim = null) -> String:
	var t: String = str(sk.get("target", "HATE_TARGET"))
	if str(sk.get("id", "")) == "twin_backfreeze": return "4号位·C4冻结"
	if sk.get("id") == "sentinel_jam_pulse" and sim != null: return "高频 C%d" % (sim.busiest_col()+1)
	if t.begins_with("COLUMN_") and sim != null and sim.boss.danger_cols:
		return "·".join(sim.boss.danger_cols.map(func(c): return "C%d" % (c+1)))
	if sim != null and (t in ["HATE_TARGET", "FRONT", ""] or t.begins_with("ROW_")):
		var targets: Array = sim.boss_attack_targets(sk)
		if targets.is_empty(): return "落空"
		var redirected: bool = t in ["HATE_TARGET", "FRONT", ""] or t.begins_with("ROW_0")
		var tag := "·嘲讽" if redirected and targets[0].taunt_t > 0.0 else ""
		return "·".join(targets.map(func(h): return str(h.row+1))) + "号位" + tag
	return _target_label(t)

## 预览与实际攻击共用目标去重规则。
static func skill_threat(sk: Dictionary, sim = null) -> Dictionary:
	var out: Dictionary = {"rows": [], "cols": []}
	if str(sk.get("id", "")) == "twin_backfreeze":
		out.rows = [3]; out.cols = [3]
		return out
	var t: String = str(sk.get("target", "HATE_TARGET"))
	if sim != null and not t.begins_with("COL"):
		out.rows = sim.boss_attack_targets(sk).map(func(h): return h.row)
	elif sim != null and not sim.boss.danger_cols.is_empty():
		out.cols = sim.boss.danger_cols.duplicate()
	elif t == "ALL_ALLIES":
		for r in D.ROWS: out.rows.append(r)
	elif t == "HATE_TARGET" or t == "":
		if sim != null:
			var h: Dictionary = sim.get_hate_target()
			if not h.is_empty(): out.rows.append(int(h.get("row", 0)))
		if out.rows.is_empty(): out.rows.append(0)
	elif t == "FRONT" or t == "FRONT_TWO" or t == "ROW_0_AND_1":
		out.rows = [0, 1]
	elif t == "BACK":
		out.rows = [2, 3]
	elif t.begins_with("ROW_"):
		for p in t.substr(4).split("_AND_"):
			if int(p) >= 0 and int(p) < D.ROWS and not out.rows.has(int(p)): out.rows.append(int(p))
	elif t.begins_with("COLUMN_"):
		for p in t.substr(7).split("_AND_"):
			if int(p) >= 0 and int(p) < D.MAX_SLOTS and not out.cols.has(int(p)): out.cols.append(int(p))
	elif t.begins_with("COL_"):
		out.cols.append(int(t.substr(4)))
	return out

## 敌方接下来两次行动将威胁的行列（整备时按最短冷却计，战斗中按剩余冷却计）。
static func threat(sim = null) -> Dictionary:
	var out: Dictionary = {"rows": [], "cols": []}
	if sim == null: return out
	var cand: Array = []
	for s in sim.boss.get("skills", []):
		var t: String = str(s.get("target", "HATE_TARGET"))
		if t == "SELF" or str(s.get("trigger_mode", "")) == "RESPONSE": continue
		if float(s.get("freeze_t", 0.0)) > 0.0 and not bool(s.get("casting", false)): continue
		var rem: float = 0.0
		if not bool(s.get("casting", false)):
			rem = maxf(0.0, float(s.get("cooldown", 1.0)) - float(s.get("current_cd", 0.0)))
			if bool(s.get("is_ultimate", false)): rem += float(s.get("cast_time", 0.0))
		cand.append({"s": s, "rem": rem})
	cand.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.rem) < float(y.rem))
	for i in mini(2, cand.size()):
		var th: Dictionary = skill_threat(cand[i].s, sim)
		for r in th.rows:
			if not out.rows.has(int(r)): out.rows.append(int(r))
		for c in th.cols:
			if not out.cols.has(int(c)): out.cols.append(int(c))
	return out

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

## 首领技能中央矢量图标：大招星冠 / 冻结冰晶 / 灼烧烈焰 / 剧毒毒滴 / 挥砍交叉刃。
static func _boss_skill_icon(c: CanvasItem, center: Vector2, sk: Dictionary, ult: bool, cast_mode: bool) -> void:
	var ic: Color = RED if cast_mode else (BURN if int(sk.get("burn", 0)) > 0 else (POISON if int(sk.get("poison", 0)) > 0 else (ICE if float(sk.get("freeze", 0.0)) > 0.0 else (GOLD if ult else RED))))
	rr(c, Rect2(center.x - 18.0, center.y - 18.0, 36.0, 36.0), Color(ic, 0.12), 10.0, Color(ic, 0.5), 1.5)
	var p: Vector2 = center
	if ult:
		for dx in [-12.0, -6.0, 0.0, 6.0, 12.0]:
			var hk: float = 7.0 - absf(dx) * 0.3
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(dx - 3.0, 4.0), p + Vector2(dx, -hk), p + Vector2(dx + 3.0, 4.0), p + Vector2(dx, 4.0)]), ic)
		rr(c, Rect2(p.x - 13.0, p.y + 3.0, 26.0, 6.0), ic, 2.0)
	elif float(sk.get("freeze", 0.0)) > 0.0:
		for k in 3:
			var a: float = float(k) * PI / 3.0
			var dv: Vector2 = Vector2(cos(a), sin(a)) * 11.0
			c.draw_line(p - dv, p + dv, ic, 2.6, true)
			c.draw_line(p - dv, p - dv * 0.55 + Vector2(-sin(a), cos(a)) * 4.0, ic, 2.0, true)
			c.draw_line(p - dv, p - dv * 0.55 - Vector2(-sin(a), cos(a)) * 4.0, ic, 2.0, true)
		_diamond(c, p, 4.0, CARD, ic, 1.8)
	elif int(sk.get("burn", 0)) > 0:
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -13), p + Vector2(8, -2), p + Vector2(5, 8), p + Vector2(0, 11), p + Vector2(-5, 8), p + Vector2(-8, -2), p + Vector2(-2, -6)]), ic)
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, 0), p + Vector2(4, 5), p + Vector2(0, 9), p + Vector2(-4, 5)]), CARD)
	elif int(sk.get("poison", 0)) > 0:
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -13), p + Vector2(9, 2), p + Vector2(6, 9), p + Vector2(0, 12), p + Vector2(-6, 9), p + Vector2(-9, 2)]), ic)
		c.draw_circle(p + Vector2(-3, 4), 2.2, CARD)
	else:
		c.draw_line(p + Vector2(-10, 10), p + Vector2(10, -10), ic, 4.0, true)
		c.draw_line(p + Vector2(-10, -8), p + Vector2(10, 8), ic, 4.0, true)
		c.draw_line(p + Vector2(-9, 9), p + Vector2(9, 9), ic.darkened(0.2), 3.0, true)

## 首领技能卡：与玩家道具卡同语言（粗框 + 顶部实底胶囊 + 中央矢量图标 + 粗体名 + 目标胶囊 + 从下往上冷却遮罩），适配 144×122 行高。
static func _draw_boss_skill(c: CanvasItem, i: int, sk: Dictionary, hovered: bool, boss: Dictionary, in_combat: bool, sub_dt: float, sim = null) -> void:
	var col: int = clampi(int(sk.get("col", i)), 0, D.MAX_SLOTS - 1)
	var row: int = clampi(int(sk.get("row", 0)), 0, 1)
	var size: int = clampi(int(sk.get("size", 1)), 1, D.MAX_SLOTS - col)
	var r: Rect2 = boss_cell_rect(row, col, size)
	var x: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	var ult: bool = bool(sk.get("is_ultimate", false))
	var cast_mode: bool = bool(sk.get("casting", false)) or float(sk.get("cast_rem", 0.0)) > 0.0
	var thaw: bool = float(sk.get("thaw_immunity_t", 0.0)) > 0.0
	var frozen: bool = float(sk.get("freeze_t", 0.0)) > 0.0
	var exposed: bool = float(boss.get("exposed_t", 0.0)) > 0.0
	var response: bool = str(sk.get("trigger_mode", "")) == "RESPONSE"
	var res_ready: bool = response and in_combat and float(sk.get("current_cd", 0.0)) <= 0.02
	# 底色保持明亮浅底；从下往上黄色/玫红半透明遮罩位于底色之上、外框与文字之下
	var fill: Color = Color("#FFE8EC") if cast_mode else (GOLD_SOFT if ult else BOSS_BG)
	rr(c, r, fill, 9.0)
	if in_combat:
		if cast_mode:
			var vis_rem: float = maxf(0.0, float(sk.get("cast_rem", 0.0)) - sub_dt)
			_draw_cd_veil(c, r, 1.0 - vis_rem / maxf(0.01, float(sk.get("cast_time", 1.0))), Color(0.92, 0.15, 0.30, 0.24), Color("#BE123C", 0.88), 4.0)
		elif not frozen and not exposed and not res_ready:
			var total_cd: float = maxf(0.01, float(sk.get("cooldown", sk.get("internal_cd", 1.0))))
			var mult: float = 1.0 if ult else (1.0 + 0.2 * float(boss.get("enrage_stacks", 0))) * (0.5 if float(sk.get("slow_t", 0.0)) > 0.0 else 1.0)
			var vcd: float = clampf(float(sk.get("current_cd", 0.0)) + sub_dt * mult, 0.0, total_cd)
			_draw_cd_veil(c, r, vcd / total_cd, Color(1.0, 0.80, 0.12, 0.28), Color("#F59E0B", 0.88), 4.0)
	var edge: Color = CYAN if hovered else (RED if cast_mode else (GOLD if ult else (GOLD if response else RED)))
	rr(c, r, Color.TRANSPARENT, 9.0, edge, 2.5)
	if cast_mode:
		var pk: float = _pulse(0.008)
		rr(c, r.grow(2.5), Color(RED, 0.05 + 0.08 * pk), 11.0, Color(RED, 0.45 + 0.55 * pk), 2.5)
	if res_ready:
		var rp: float = _pulse(0.010)
		rr(c, r, Color(GOLD, 0.08 + 0.10 * rp), 9.0, Color(GOLD, 0.55 + 0.45 * rp), 3.5)
	if frozen:
		rr(c, r.grow(-1.5), Color(ICE, 0.16), 9.0, Color(ICE, 0.9), 2.0)
	if thaw:
		rr(c, r.grow(-2.0), Color.TRANSPARENT, 8.0, Color(ICE, 0.6), 2.0)
	# 顶部彩色数值胶囊（y+6，高 20px；E.boss_skill_badges：dmg/burn/poison/vuln/freeze/charge/haste/shield，buffed 加金环与 ↑）
	var badges: Array[Dictionary] = E.boss_skill_badges(sk)
	var gap: float = 2.0
	var bsz: int = 12
	var bpad: float = 12.0
	var bw_list: Array[float] = []
	var total: float = 0.0
	for attempt in 4:
		bw_list.clear()
		total = 0.0
		for b in badges:
			var vtxt: String = str(b.get("val", ""))
			if str(b.get("kind", "")) == "freeze": vtxt = "%.1f秒" % float(vtxt)
			bw_list.append(_tw(("↑" if bool(b.get("buffed", false)) else "") + vtxt, bsz) + bpad)
			total += bw_list[-1] + gap
		total -= gap
		if total <= w - 8.0:
			break
		bsz -= 1
		bpad = maxf(6.0, bpad - 2.0)
	# 仍超出（3 枚以上长胶囊）时从末尾裁掉，确保绝不越出卡片/互相压盖
	while badges.size() > 1 and total > w - 8.0:
		badges.pop_back()
		bw_list.pop_back()
		total = -gap
		for bw in bw_list: total += bw + gap
	var bh: float = 20.0
	var bx: float = x + maxf(4.0, (w - total) * 0.5)
	for k in badges.size():
		var b: Dictionary = badges[k]
		var bc: Color = BADGE_COLORS.get(str(b.get("kind", "")), CYAN)
		var buffed: bool = bool(b.get("buffed", false))
		var br: Rect2 = Rect2(bx, y + 6.0, bw_list[k], bh)
		rr(c, br, bc, bh * 0.5)
		if buffed: rr(c, br.grow(-1.5), Color.TRANSPARENT, bh * 0.5, BUFF_RING, 1.5)
		var vtxt2: String = str(b.get("val", ""))
		if str(b.get("kind", "")) == "freeze": vtxt2 = "%.1f秒" % float(vtxt2)
		mid(c, br, ("↑" if buffed else "") + vtxt2, bsz, CARD, 800)
		bx += bw_list[k] + gap
	# 若含 "UP" 方向箭头，在卡片左上侧清晰绘制 ↑ 蓝色箭头标
	if (sk.get("directions", []) as Array).has("UP"):
		var ar: Rect2 = Rect2(x + 4.0, y + 30.0, 18.0, 18.0)
		rr(c, ar, Color(CYAN, 0.16), 6.0, Color(CYAN, 0.85), 1.5)
		mid(c, ar, "↑", 14, CYAN, 800)
	# 中部（y+32..86）：小图标 + 15px 粗体技能名；底部（y+101..120）：破招盾菱形 / 目标 / 冻结 / 解冻免疫胶囊
	_boss_skill_icon(c, Vector2(x + w * 0.5, y + 50.0), sk, ult, cast_mode)
	mid(c, Rect2(x + 4.0, y + 71.0, w - 8.0, 20.0), str(sk.get("name", "")), 15, TEXT, 800)
	if cast_mode:
		var mx2: int = maxi(1, int(sk.get("max_pips", sk.get("shield_break", 1))))
		var left: int = clampi(int(sk.get("break_pips", mx2)), 0, mx2)
		var cy: float = y + 111.0
		var step: float = 22.0 if mx2 >= 3 else 26.0
		for k in mx2:
			var cx: float = x + w * 0.5 + (float(k) - float(mx2 - 1) * 0.5) * step
			_diamond(c, Vector2(cx, cy), 9.0, RED if k < left else Color("#E8EEF6"), RED if k < left else LOCK_EDGE, 1.8)
	else:
		var tl: String = "冻结" if frozen else ("解冻免疫" if thaw else skill_target_text(sk, sim))
		var pw: float = _pw(tl, 11)
		pill(c, Vector2(x + (w - pw) * 0.5, y + 101.0), tl, ICE if (frozen or thaw) else (GOLD if (ult or res_ready) else CYAN), 11)

## 首领状态胶囊（灼烧 / 剧毒 / 暴露 / 再生）：绘制与悬停命中共用同一矩形，最大宽 312。
static func boss_status_pills(boss: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if int(boss.get("burn", 0)) > 0:
		var burn: int = int(boss.get("burn", 0))
		out.append({"key": "burn", "label": "灼烧 %d" % burn, "value": burn, "sec": 0.0, "color": BURN})
	if int(boss.get("poison", 0)) > 0:
		var poison: int = int(boss.get("poison", 0))
		out.append({"key": "poison", "label": "剧毒 %d" % poison, "value": poison, "sec": 0.0, "color": POISON})
	var exposed: float = maxf(0.0, float(boss.get("exposed_t", 0.0)))
	if exposed > 0.0:
		out.append({"key": "exposed", "label": "暴露 %.1f秒" % exposed, "value": 0, "sec": exposed, "color": GOLD})
	if int(boss.get("regen", 0)) > 0:
		var regen: int = int(boss.get("regen", 0))
		out.append({"key": "regen", "label": "再生 %d" % regen, "value": regen, "sec": 0.0, "color": GREEN})
	if out.is_empty():
		return out
	var sz: int = 12
	var total: float = 0.0
	for p in out:
		total += _pw(str(p.label), sz) + 6.0
	if total - 6.0 > 312.0:
		sz = 11
	var x: float = HERO_X + 12.0
	var y: float = BOSS_Y + 144.0
	for p in out:
		var w: float = _pw(str(p.label), sz)
		p["sz"] = sz
		p["rect"] = Rect2(x, y, w, float(sz) + 8.0)
		x += w + 6.0
	return out

## 英雄状态胶囊：第 5 行易伤/剧毒/灼烧/再生 + 第 2 行职责右侧的仇恨/嘲讽；绘制与悬停命中共用同一矩形。
static func hero_status_pills(row: int, hero: Dictionary, is_hate: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if hero.is_empty():
		return out
	var rc: Rect2 = hero_rect(row)
	var lx: float = rc.position.x + 10.0
	var y: float = rc.position.y
	var tx: float = lx + _tw(str(ROLES.get(str(hero.get("role", "")), "职责")), 12) + 12.0 + 4.0
	if is_hate and not bool(hero.get("downed", false)):
		var hr: Rect2 = Rect2(tx, y + 34.0, _tw("◎仇恨", 12) + 12.0, 19.0)
		out.append({"key": "hate", "label": "◎仇恨", "value": 0, "sec": 0.0, "color": RED, "rect": hr, "line": 2})
		tx += hr.size.x + 4.0
	var taunt: float = float(hero.get("taunt_t", 0.0))
	if taunt > 0.0:
		out.append({"key": "taunt", "label": "嘲讽", "value": 0, "sec": taunt, "color": CYAN, "rect": Rect2(tx, y + 34.0, _tw("嘲讽", 12) + 12.0, 19.0), "line": 2})
	var sx: float = lx
	for t in [
		["vuln", "易伤", int(hero.get("vuln_stacks", 0)), RED, float(hero.get("vuln_t", 0.0))],
		["poison", "剧毒", int(hero.get("poison", 0)), POISON, 0.0],
		["burn", "灼烧", int(hero.get("burn", 0)), BURN, 0.0],
		["regen", "再生", int(hero.get("regen", 0)), GREEN, 0.0]]:
		var v: int = int(t[2])
		if v <= 0:
			continue
		var label: String = "%s%d" % [str(t[1]), v]
		var sr: Rect2 = Rect2(sx, y + 111.0, _tw(label, 12) + 12.0, 19.0)
		out.append({"key": str(t[0]), "label": label, "value": v, "sec": float(t[4]), "color": t[3], "rect": sr, "line": 5})
		sx += sr.size.x + 4.0
	return out

## 首领信息卡（600×252，两栏）：左 324px 名称/幕数/阶段/血盾/异常/软狂暴；右 244px 矩阵标签/冻结列/首领天赋命中区。
static func _draw_boss_info(c: CanvasItem, run: RefCounted, sim: RefCounted, boss: Dictionary, hovered_talent: int) -> void:
	var r: Rect2 = boss_header_rect()
	rr(c, r, BOSS_BG, 12.0, BOSS_BORDER, 1.5)
	rr(c, Rect2(r.position.x, r.position.y + 12.0, 5.0, r.size.y - 24.0), RED, 2.5)
	var lx: float = r.position.x + 12.0
	var ly: float = r.position.y + 10.0
	var lw: float = 324.0
	var rx: float = r.position.x + 344.0
	var rw: float = 244.0
	c.draw_line(Vector2(rx - 4.0, r.position.y + 16.0), Vector2(rx - 4.0, r.end.y - 16.0), EDGE, 1.0)
	# 名称 + 幕数
	var name_txt: String = str(boss.get("name", "首领"))
	txt(c, Vector2(lx, ly + 22.0), name_txt, 20, TEXT, 800, HORIZONTAL_ALIGNMENT_LEFT, lw - 62.0)
	var act: int = int(run.current_act()) if run != null and run.has_method("current_act") else int(boss.get("act", 1))
	var act_txt: String = "第%d幕" % act
	pill(c, Vector2(lx + lw - _pw(act_txt, 12), ly + 4.0), act_txt, MUTED, 12)
	# 阶段胶囊
	var ph_x: float = lx
	var ph: int = int(boss.get("phase_idx", 1))
	if ph >= 2:
		_tag(c, Vector2(ph_x, ly + 36.0), "二阶段 狂怒", RED, 12)
	elif not (boss.get("phase2_def", {}) as Dictionary).is_empty():
		ph_x += _tag(c, Vector2(ph_x, ly + 36.0), "一阶段", Color("#64748B"), 12) + 4.0
		_tag(c, Vector2(ph_x, ly + 36.0), "50％转阶段", GOLD, 12)
	else:
		_tag(c, Vector2(ph_x, ly + 36.0), "一阶段", Color("#64748B"), 12)
	# 大号红血条（HP/MaxHP + 百分比）
	var mx: float = maxf(1.0, float(boss.get("max_hp", 1.0)))
	var hp_v: float = float(boss.get("hp", 0.0))
	var hp: float = clampf(hp_v / mx, 0.0, 1.0)
	var hbr := Rect2(lx, r.position.y + 68.0, lw, 38.0)
	bar(c, hbr, hp, RED, BAR_TRACK)
	_txt_out(c, Vector2(hbr.position.x + 10.0, hbr.position.y + 25.0), "生命 %d/%d" % [int(roundf(hp_v)), int(roundf(mx))], 15, CARD)
	_txt_out(c, Vector2(hbr.end.x - 74.0, hbr.position.y + 26.0), "%d％" % int(roundf(hp * 100.0)), 17, CARD, 800, HORIZONTAL_ALIGNMENT_RIGHT, 64.0)
	# 护盾蓝条
	var sh: float = maxf(0.0, float(boss.get("shield", 0.0)))
	var sbr := Rect2(lx, r.position.y + 112.0, lw, 22.0)
	bar(c, sbr, minf(sh / mx, 1.0), ICE, BAR_TRACK)
	_txt_out(c, Vector2(sbr.position.x + 10.0, sbr.position.y + 16.0), "护盾 %d" % int(roundf(sh)), 13, CARD)
	# 异常状态胶囊（灼烧 / 剧毒 / 暴露 / 再生）
	var st_list: Array[Dictionary] = boss_status_pills(boss)
	if not st_list.is_empty():
		for p in st_list:
			pill(c, (p.rect as Rect2).position, str(p.label), p.color, int(p.sz))
	# 30s 软狂暴进度条 + 计时
	var tm: float = float(sim.time) if sim != null else 0.0
	var enr: bool = tm >= D.ENRAGE_TIME
	bar(c, Rect2(lx, r.position.y + 200.0, lw, 24.0), tm / D.ENRAGE_TIME, RED if enr else GOLD, BAR_TRACK)
	var est: int = int(boss.get("enrage_stacks", 0))
	txt(c, Vector2(lx, r.position.y + 191.0), "软狂暴 %.0f秒" % D.ENRAGE_TIME, 12, GOLD_INK, 700)
	var etxt: String = ("已触发 ×%d · 攻击 +%d％" % [est, est * 20]) if enr else ("剩余 %.1fs" % maxf(0.0, D.ENRAGE_TIME - tm))
	txt(c, Vector2(lx + lw - 160.0, r.position.y + 191.0), etxt, 12, RED if enr else TEXT, 700, HORIZONTAL_ALIGNMENT_RIGHT, 160.0)
	# 右子栏：矩阵类型 + 危险冻结列 + 首领天赋（命中区见 boss_talent_rect）
	var rows_n: int = int(boss.get("rows", 1))
	_tag(c, Vector2(rx, r.position.y + 8.0), ("首领 2×8 协同矩阵" if rows_n >= 2 else "小怪 1×8 技能盘"), RED, 13)
	var danger: Array = boss.get("danger_cols", [])
	var dl: Array[String] = []
	for d in danger: dl.append("C%d" % (int(d) + 1))
	var p2d: Array = (boss.get("phase2_def", {}) as Dictionary).get("danger_cols", [])
	var dtxt: String = "危险冻结列：" + (" / ".join(dl) if not dl.is_empty() else "无")
	if not p2d.is_empty() and int(boss.get("phase_idx", 1)) < 2:
		var p2l: Array[String] = []
		for d in p2d: p2l.append("C%d" % (int(d) + 1))
		dtxt = "危险列 " + ("/".join(dl) if not dl.is_empty() else "无") + " · 二阶段 " + "/".join(p2l)
	if dl or p2d: txt(c, Vector2(rx, r.position.y + 46.0), dtxt, 12, VIOLET if (not dl.is_empty() or not p2d.is_empty()) else MUTED, 700, HORIZONTAL_ALIGNMENT_LEFT, rw)
	c.draw_line(Vector2(rx, r.position.y + 56.0), Vector2(rx + rw, r.position.y + 56.0), EDGE, 1.0)
	var talents: Array = boss.get("talents", [])
	if not talents.is_empty():
		txt(c, Vector2(rx, r.position.y + 76.0), "首领天赋", 12, MUTED, 700)
		for i in mini(talents.size(), 3):
			var tr: Rect2 = boss_talent_rect(i)
			var td: Dictionary = D.BOSS_TALENTS.get(str(talents[i]), {})
			var hot: bool = i == hovered_talent
			var tc: Color = RED if i == 0 else (GOLD if i == 1 else VIOLET)
			rr(c, tr, Color(tc, 0.16 if hot else 0.08), 15.0, CYAN if hot else Color(tc, 0.55), 2.0 if hot else 1.0)
			mid(c, tr, str(td.get("name", str(talents[i]))), 13, TEXT if hot else tc, 700)

static func draw_boss_board(c: CanvasItem, run: RefCounted, hovered_skill: int, sub_dt: float = 0.0, hovered_talent: int = -1) -> void:
	var sim: RefCounted = run.sim if run != null else null
	var boss: Dictionary = sim.boss if sim != null else {}
	var in_combat: bool = sim != null and bool(sim.get("in_combat"))
	_draw_boss_info(c, run, sim, boss, hovered_talent)
	var rows_n: int = int(boss.get("rows", 1))
	# 中央 2×8 槽底（144px 列宽，与下方 4×8 严格同列）
	for col in D.MAX_SLOTS:
		var sr: Rect2 = boss_cell_rect(0, col)
		rr(c, sr, Color("#FFEAEE"), 9.0, BOSS_BORDER, 1.0)
		txt(c, Vector2(sr.position.x + 7.0, sr.position.y + 40.0), "A%d" % (col + 1), 13, Color("#E3A7B4"), 700)
	var row1: Rect2 = Rect2(BOSS_GRID_X, BOSS_Y + BOSS_ROW_H + BOSS_ROW_GAP, (BOSS_CELL_W + BOSS_COL_GAP) * D.MAX_SLOTS - BOSS_COL_GAP, BOSS_ROW_H)
	if rows_n >= 2:
		for col in D.MAX_SLOTS:
			var sb: Rect2 = boss_cell_rect(1, col)
			rr(c, sb, Color("#FFEAEE"), 9.0, BOSS_BORDER, 1.0)
			txt(c, Vector2(sb.position.x + 7.0, sb.position.y + 40.0), "B%d" % (col + 1), 13, Color("#E3A7B4"), 700)
	else:
		rr(c, row1, Color("#FBF0F3"), 9.0, Color("#F3D5DC"), 1.0)
	# 首领 1/2/3 格技能卡（按行 0 / 行 1 分层绘制）
	var skills: Array = boss.get("skills", [])
	for r_idx in 2:
		for i in skills.size():
			if not (skills[i] is Dictionary): continue
			if int(skills[i].get("row", 0)) != r_idx: continue
			_draw_boss_skill(c, i, skills[i], i == hovered_skill, boss, in_combat, sub_dt, sim)

## 首战整备引导：给初始法师的冰霜箭与同列首领目标画脉冲环 + 竖直引导带 + 箭头（纯视觉、无文案）。
static func draw_first_battle_guide(c: CanvasItem, run: RefCounted) -> void:
	if run == null or run.sim == null or str(run.phase) != "prep" or int(run.node_idx) != 2 or float(run.battle_total) > 0.0:
		return
	var card: Dictionary = {}
	for it in run.loadout:
		if int(it.get("row", -1)) == 2 and str(it.get("item_id", "")) == "item_frost_bolt":
			card = it
			break
	if card.is_empty(): return
	var targets: Array = Sim.lane_targets(run.sim.boss.get("skills", []), card)
	if targets.is_empty(): return
	var src: Rect2 = cell_rect(int(card.row), int(card.col), int(card.size))
	var pk: float = _pulse(0.007)
	var top: float = src.position.y
	for sk in targets:
		if not (sk is Dictionary): continue
		var tr: Rect2 = boss_cell_rect(int(sk.get("row", 0)), int(sk.get("col", 0)), int(sk.get("size", 1)))
		top = minf(top, tr.end.y)
		rr(c, tr.grow(3.0 + 2.0 * pk), Color(ICE, 0.05 + 0.07 * pk), 12.0, Color(ICE, 0.55 + 0.4 * pk), 3.0)
	var band: Rect2 = Rect2(src.position.x, top, src.size.x, maxf(0.0, src.position.y - top))
	if band.size.y > 4.0:
		rr(c, band, Color(ICE, 0.05), 9.0)
		_dash_box(c, band.grow(-1.0), Color(ICE, 0.5), 2.0)
		var tip: Vector2 = Vector2(band.get_center().x, band.position.y + 2.0)
		c.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-8.0, 13.0), tip + Vector2(8.0, 13.0)]), Color(ICE, 0.85))
	rr(c, src.grow(3.0 + 2.0 * pk), Color(ICE, 0.04 + 0.06 * pk), 12.0, Color(ICE, 0.55 + 0.4 * pk), 3.0)

# ── 左侧 4 行英雄行头 ─────────────────────────────────────────────────────────
static func _hero_of(run: RefCounted, sim: RefCounted, r: int) -> Dictionary:
	if sim != null and r < sim.heroes.size(): return sim.heroes[r]
	if r < run.roster.size():
		var h: Dictionary = D.HEROES.get(str(run.roster[r].get("hero_id", "")), {})
		var core: Dictionary = D.CORES.get(str(run.roster[r].get("core_id", "")), {})
		return {"name": str(h.get("name", "")), "role": str(core.get("role", "")), "theme_color": h.get("theme_color", CYAN)}
	return {}

## net 可传 rm_net.gd 实例（读 seats[row] 的 name / is_ai）或 Array[Dictionary] 座位表；null 则不绘制身份胶囊。
## 600×144 两栏：左 304px 行号/名字/职责/金币/换位/血盾/状态；右 272px 4 阶个人天赋（每行 4 枚，最多 3 行）。
## 阶段减法：经验永不展示；战斗隐藏金币/换位/等级/天赋文字并强化血盾与异常；奇遇只突出当前角色金币。
static func draw_hero_headers(c: CanvasItem, run: RefCounted, swap_src: int, net = null, hover_skill: Vector2i = Vector2i(-1, -1)) -> void:
	if run == null: return
	var sim: RefCounted = run.sim
	var seats = net.seats if net != null and not (net is Array) else net
	var hate_row: int = int(sim.get_hate_target().get("row", -1)) if sim != null else -1
	var phase: String = str(run.phase)
	var edit: bool = phase in EDIT_PHASES
	var combat: bool = phase == "combat"
	var event: bool = phase == "personal_event"
	for r in D.ROWS:
		var rc: Rect2 = hero_rect(r)
		var x: float = rc.position.x
		var y: float = rc.position.y
		var lx: float = x + 10.0
		var lw: float = 304.0
		var rx: float = x + 318.0
		var hero: Dictionary = _hero_of(run, sim, r)
		var theme: Color = hero.get("theme_color", CYAN)
		var sel: bool = int(run.selected_row) == r
		var downed: bool = bool(hero.get("downed", false))
		rr(c, rc, CARD, 12.0, CYAN if sel else EDGE, 2.5 if sel else 1.0)
		rr(c, Rect2(x, y + 12.0, 5.0, rc.size.y - 24.0), theme, 2.5)
		c.draw_line(Vector2(x + 316.0, y + 12.0), Vector2(x + 316.0, rc.end.y - 12.0), EDGE, 1.0)
		# 第 1 行：行号 + 角色名（18px 粗体）+ 右对齐 玩家/AI托管 胶囊
		rr(c, Rect2(lx, y + 4.0, 44.0, 24.0), Color(MUTED, 0.10), 6.0)
		mid(c, Rect2(lx, y + 4.0, 44.0, 24.0), "%d号位" % (r + 1), 12, MUTED, 700)
		var name_w: float = lw - 52.0
		if seats != null and r < seats.size() and seats[r] is Dictionary:
			var seat: Dictionary = seats[r]
			var is_ai: bool = bool(seat.get("is_ai", false))
			var pname: String = str(seat.get("name", "")).strip_edges()
			var label: String = "AI托管" if is_ai else (pname if pname != "" else "玩家")
			if net is Node and net.is_multiplayer() and net.can_control_row(r):
				label = "我"
			var pw: float = _pw(label, 12)
			pill(c, Vector2(lx + lw - pw, y + 6.0), label, VIOLET if is_ai else CYAN, 12)
			name_w -= pw + 6.0
		txt(c, Vector2(lx + 52.0, y + 23.0), str(hero.get("name", "")), 18, TEXT, 800, HORIZONTAL_ALIGNMENT_LEFT, maxf(60.0, name_w))
		# 第 2 行：职责 / 仇恨 / 嘲讽 + 金币 + [换位]（战斗隐藏金币/换位）
		var statuses: Array[Dictionary] = hero_status_pills(r, hero, r == hate_row)
		_tag(c, Vector2(lx, y + 34.0), str(ROLES.get(str(hero.get("role", "")), "职责")), theme, 12)
		for p in statuses:
			if int(p.line) == 2:
				_tag(c, (p.rect as Rect2).position, str(p.label), p.color, 12, combat)
		var ro: Dictionary = run.roster[r] if r < run.roster.size() else {}
		var btn: Rect2 = swap_btn_rect(r)
		if not combat and not (event and r != int(run.selected_row)):
			var gold_txt: String = "金币 %d" % int(ro.get("gold", 0))
			if event:
				var gw: float = _pw(gold_txt, 13)
				var gr: Rect2 = Rect2(btn.position.x - gw - 6.0, y + 33.0, gw, 23.0)
				rr(c, gr, GOLD_SOFT, 11.5, Color(GOLD, 0.8), 1.5)
				mid(c, gr, gold_txt, 13, GOLD_INK, 800)
			else:
				txt(c, Vector2(btn.position.x - 86.0, y + 49.0), gold_txt, 13, GOLD, 800, HORIZONTAL_ALIGNMENT_RIGHT, 80.0)
		if not combat:
			var hot_swap: bool = swap_src == r
			if edit:
				rr(c, btn, GOLD if hot_swap else GOLD_SOFT, 7.0, GOLD if hot_swap else EDGE, 2.0 if hot_swap else 1.0)
				mid(c, btn, "选目标行" if hot_swap else "换位", 14, CARD if hot_swap else GOLD_INK, 800 if hot_swap else 700)
			else:
				rr(c, btn, LOCK_BG, 7.0, LOCK_EDGE, 1.0)
				mid(c, btn, "换位", 14, MUTED, 600)
		# 第 3 行：大号血条（HP/MaxHP + 内嵌护盾段）
		var br: Rect2 = Rect2(lx, y + 56.0, lw, 30.0)
		var mx: float = maxf(1.0, float(hero.get("max_hp", 1.0)))
		var hp: float = float(hero.get("hp", 0.0))
		var hk: float = clampf(hp / mx, 0.0, 1.0)
		var sh: float = maxf(0.0, float(hero.get("shield", 0.0)))
		bar(c, br, hk, GREEN if hk >= 0.35 else RED, BAR_TRACK)
		if sh > 0.0:
			rr(c, Rect2(br.position.x + br.size.x * hk, br.position.y, br.size.x * minf(sh / mx, 1.0 - hk), br.size.y), ICE, 5.0)
		_txt_out(c, Vector2(br.position.x + 9.0, br.position.y + 21.0), "%d/%d" % [int(ceilf(hp)), int(mx)], 16, CARD, 800)
		# 第 4 行：等级（战斗中隐藏）+ 独立护盾条（战斗中常显，其余有盾才显）；经验不再展示
		var lv: int = int(ro.get("level", 1))
		var sx: float = lx
		if not combat:
			var lr: Rect2 = Rect2(lx, y + 90.0, 44.0, 18.0)
			rr(c, lr, VIOLET, 5.0)
			mid(c, lr, "Lv.%d" % lv, 12, CARD, 800)
			sx = lr.end.x + 6.0
		if combat or sh > 0.0:
			var shr: Rect2 = Rect2(sx, y + 90.0, lx + lw - sx, 18.0)
			bar(c, shr, minf(sh / mx, 1.0), ICE, BAR_TRACK)
			_txt_out(c, Vector2(shr.position.x + 8.0, shr.position.y + 13.5), "护盾 %d" % int(roundf(sh)), 12, CARD if sh > 0.0 else Color("#E2E8F0"), 800)
		# 第 5 行：战斗状态胶囊（易伤 / 剧毒 / 灼烧 / 再生；战斗中实底高对比）
		for p in statuses:
			if int(p.line) == 5:
				_tag(c, (p.rect as Rect2).position, str(p.label), p.color, 12, combat)
		# 右子栏：4 阶个人天赋（非战斗完整展示；战斗只留品阶徽记，悬停/右键热区不变）
		var skills: Array = ro.get("skills", [])
		if combat:
			for i in mini(skills.size(), 10):
				var sr: Rect2 = hero_skill_rect(r, i)
				var tcol: Color = D.TIER_COLORS[skill_tier_of(skills[i])]
				var hot: bool = hover_skill == Vector2i(r, i)
				rr(c, sr, Color(tcol, 0.16 if hot else 0.06), 7.0, CYAN if hot else Color(tcol, 0.55), 2.0 if hot else 1.0)
				_diamond(c, sr.get_center(), 7.0, tcol, Color(tcol.darkened(0.2), 0.9), 1.2)
		else:
			if skills: txt(c, Vector2(rx, y + 20.0), "天赋", 12, MUTED, 700)
			for i in mini(skills.size(), 10):
				var sr: Rect2 = hero_skill_rect(r, i)
				var hot: bool = hover_skill == Vector2i(r, i)
				var sid: String = skill_id_of(skills[i])
				var tier: int = skill_tier_of(skills[i])
				var tcol: Color = D.TIER_COLORS[tier]
				rr(c, sr, Color(tcol, 0.18 if hot else 0.08), 7.0, CYAN if hot else Color(tcol, 0.8), 2.0 if hot else 1.3)
				var nm: String = str(D.SKILLS.get(sid, {}).get("name", sid))
				txt(c, Vector2(sr.position.x + 4.0, sr.position.y + 16.5), nm, 12, TEXT, 700)
				txt(c, Vector2(sr.position.x + 5.0 + minf(_tw(nm, 12), 48.0), sr.position.y + 16.5), D.TIER_NAMES[tier], 12, tcol.darkened(0.1), 800)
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
		if not hot:
			mid(c, hd, lock_txt, 15, TEXT if open else MUTED, 800)
		else:
			var full: Rect2 = Rect2(cr.position.x, GRID_Y, cr.size.x, cell_rect(D.ROWS - 1, col).end.y - GRID_Y)
			rr(c, full, Color(dcol, 0.07), 10.0)
			_dash_box(c, full.grow(2.0), dcol, 2.5)
			rr(c, hd, Color(dcol, 0.18), 7.0, dcol, 1.5)
			mid(c, hd, "⚠ C%d 冻结" % (col + 1), 15, VIOLET if fight else ICE, 800)

# ── 道具卡 ────────────────────────────────────────────────────────────────────
## 分类图标：整体按 s 缩放（144×144 卡 s=1，检视放大约 260×260 时 s≈1.8）。
static func _item_icon(id: String) -> Texture2D:
	if id == "": return null
	if not _icon_cache.has(id):
		var path: String = "res://assets/item_icons/%s.png" % id
		if not ResourceLoader.exists(path): path = "res://assets/item_icons/%s.svg" % id
		_icon_cache[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _icon_cache[id] as Texture2D

static func _badge(c: CanvasItem, p: Vector2, def: Dictionary, col: Color, a: float, s: float = 1.0) -> void:
	var tex: Texture2D = _item_icon(str(def.get("id", "")))
	if tex != null:
		c.draw_texture_rect(tex, Rect2(p.x - 21.0 * s, p.y - 21.0 * s, 42.0 * s, 42.0 * s), false, Color(1.0, 1.0, 1.0, a))
		return
	var r: float = 15.0 * s
	rr(c, Rect2(p.x - r, p.y - r, r * 2.0, r * 2.0), Color(col, 0.10 * a), 8.0 * s, Color(col, 0.55 * a), 1.5 * s)
	var w: float = 3.2 * s
	var c1: Color = Color(col, a)
	match str(def.get("category", "")):
		"ARMOR":
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -10) * s, p + Vector2(9, -5) * s, p + Vector2(6, 7) * s, p + Vector2(0, 10) * s, p + Vector2(-6, 7) * s, p + Vector2(-9, -5) * s]), c1)
		"WEAPON":
			c.draw_line(p + Vector2(-8, 8) * s, p + Vector2(8, -8) * s, c1, w + s, true)
			c.draw_line(p + Vector2(-7, -3) * s, p + Vector2(3, 7) * s, c1, w, true)
		"SPELL":
			for k in 4:
				var ang: float = float(k) * PI * 0.5 - PI * 0.5
				c.draw_colored_polygon(PackedVector2Array([
					p + Vector2(cos(ang), sin(ang)) * 10.0 * s,
					p + Vector2(cos(ang + 2.4), sin(ang + 2.4)) * 3.5 * s, p,
					p + Vector2(cos(ang - 2.4), sin(ang - 2.4)) * 3.5 * s]), c1)
		"TACTIC":
			c.draw_polyline(PackedVector2Array([p + Vector2(-7, -7) * s, p + Vector2(7, -7) * s, p, p + Vector2(7, 7) * s, p + Vector2(-7, 7) * s, p]), c1, w, true)
		_:
			if bool(def.get("is_core", false)) or bool(def.get("is_artifact", false)):
				c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -10) * s, p + Vector2(8, 0) * s, p + Vector2(0, 10) * s, p + Vector2(-8, 0) * s]), c1)
			else:
				c.draw_line(p + Vector2(-1, -8) * s, p + Vector2(-1, 8) * s, c1, w, true)
				c.draw_arc(p + Vector2(5, 6) * s, 3.0 * s, -PI * 0.5, PI * 0.5, 8, c1, w, true)

## 附魔徽章与弹药徽章独立绘制：数值胶囊只保留伤害/灼烧/剧毒/治疗/再生/护盾。
static func _enchant_of(item: Dictionary, sim_item: Dictionary) -> Dictionary:
	var e: String = str(item.get("enchant", ""))
	if e == "":
		e = str(sim_item.get("enchant", ""))
	return D.ENCHANTS.get(e, {})

## (当前弹药, 最大弹药)；非弹药技能 y=0。
static func _ammo_of(def: Dictionary, sim_item: Dictionary) -> Vector2i:
	var mx: int = int(sim_item.get("ammo_max", def.get("ammo_max", 0)))
	return Vector2i(int(sim_item.get("ammo", mx)), mx) if mx > 0 else Vector2i.ZERO

## 卡内顶部实时数值胶囊：左右各让出 7*s 安全边，并被弹药/附魔徽章占用宽度裁剪；
## 拥挤时逐级缩字号、缩内边距，仍放不下则裁掉末尾胶囊，绝不越卡、不压附魔徽章。
static func _draw_badges(c: CanvasItem, rect: Rect2, item: Dictionary, sim_item: Dictionary, sim: RefCounted, fade: float, clip_l: float = 0.0, clip_r: float = 0.0, s: float = 1.0) -> void:
	var raw: Array[Dictionary] = E.display_badges(item, sim_item, sim)
	var badges: Array[Dictionary] = []
	for b in raw:
		if str(b.get("kind", "")) == "ammo" or str(b.get("kind", "")) == "enchant":
			continue
		badges.append(b)
	if badges.is_empty(): return
	var gap: float = 3.0 * s
	var sz: int = int(round(11.0 * s))
	var min_sz: int = maxi(9, int(round(9.0 * s)))
	var pad: float = 8.0 * s
	var inset: float = 7.0 * s
	var left: float = rect.position.x + inset + clip_l
	var right: float = rect.end.x - inset - clip_r
	var widths: Array[float] = []
	var total: float = 0.0
	while true:
		widths.clear()
		total = 0.0
		for b in badges:
			var w: float = _tw(("↑" if bool(b.get("buffed", false)) else "") + str(b.get("val", "")), sz) + pad + (8.0 * s if bool(b.get("buffed", false)) else 0.0)
			widths.append(w)
			total += w + gap
		total -= gap
		if total <= right - left or sz <= min_sz: break
		sz -= 1
		pad = maxf(4.0 * s, pad - 1.0 * s)
	while badges.size() > 1 and total > right - left:
		badges.pop_back()
		widths.pop_back()
		total = -gap
		for w in widths: total += w + gap
	if badges.is_empty() or total > right - left: return
	var bh: float = float(sz) + 8.0 * s
	var bx: float = clampf((left + right - total) * 0.5, left, maxf(left, right - total))
	var by: float = rect.position.y + inset
	for i in badges.size():
		var b: Dictionary = badges[i]
		var col: Color = BADGE_COLORS.get(str(b.get("kind", "")), CYAN)
		var buffed: bool = bool(b.get("buffed", false))
		var br: Rect2 = Rect2(bx, by, widths[i], bh)
		rr(c, br, Color(col, fade), bh * 0.5)
		if buffed:
			rr(c, br.grow(-1.5), Color.TRANSPARENT, bh * 0.5, Color(BUFF_RING, fade), 2.0)
		mid(c, br, ("↑" if buffed else "") + str(b.val), sz, Color(1, 1, 1, fade), 800)
		bx += widths[i] + gap

## 稀有度仅改变边框：粗外框 + 贴边内衬线（全部收在 bw 边框带内，让出 ≥7*s 的内容安全带）。
## 不描底色矩形，仅用可见边着色，保留首层 rr 绘制的纯白圆角底。
static func _draw_rarity_frame(c: CanvasItem, rect: Rect2, tier: int, fade: float, s: float = 1.0) -> void:
	var line: Color
	var inner: Color
	var bw: float = 5.0 * s
	match clampi(tier, 0, D.Tier.DIAMOND):
		0: line = Color("#B45309"); inner = Color("#92400E")
		1: line = Color("#64748B"); inner = Color("#CBD5E1")
		2: line = Color("#EAB308"); inner = Color("#FEF08A"); bw = 6.0 * s
		_: line = Color("#06B6D4"); inner = Color("#67E8F9"); bw = 6.0 * s
	rr(c, rect, Color.TRANSPARENT, 11.0 * s, Color(line, fade), bw)
	rr(c, rect.grow(-(bw - 1.0 * s)), Color.TRANSPARENT, maxf(3.0, 12.0 * s - bw), Color(inner, (0.55 + 0.45 * _pulse()) * fade if tier == D.Tier.DIAMOND else fade), 1.5 * s)

## 正方形技能卡（基准 144×144；2 格 298×144、3 格 452×144；检视放大按 min(w,h)/144 等比缩放）。
## 安全带：顶部数值/弹药/附魔徽章 → 中央 32px 图标与 15px 名称 → 四向箭头 → 右下卖价 / 左下 UP 或 ▲升阶。
static func draw_item_card(c: CanvasItem, rect: Rect2, item: Dictionary, sim_item: Dictionary, opts: Dictionary = {}, sim = null, sub_dt: float = 0.0) -> void:
	var id: String = str(item.get("item_id", ""))
	var def: Dictionary = D.ITEMS.get(id, {})
	if def.is_empty(): return
	var tier: int = clampi(int(item.get("tier", 0)), 0, D.Tier.DIAMOND)
	var cat: Color = D.CATEGORY_COLORS.get(str(def.get("category", "")), CYAN)
	var x: float = rect.position.x
	var y: float = rect.position.y
	var w: float = rect.size.x
	var s: float = minf(w, rect.size.y) / 144.0
	var inset: float = 7.0 * s
	var a: float = float(opts.get("alpha", 1.0))
	var dim: bool = bool(opts.get("dim", false))
	var fade: float = (0.32 if dim else 1.0) * a
	var is_core: bool = bool(def.get("is_core", false))
	var en: Dictionary = _enchant_of(item, sim_item)
	var ammo: Vector2i = _ammo_of(def, sim_item)
	var frozen: bool = float(sim_item.get("freeze_t", 0.0)) > 0.0
	var slowed: bool = float(sim_item.get("slow_t", 0.0)) > 0.0
	var hasted: bool = float(sim_item.get("haste_t", 0.0)) > 0.0
	# 1) 纯白卡面（所有品阶底色一律 CARD）
	rr(c, rect, Color(CARD, a), 11.0 * s)
	# 2) 从下往上的冷却遮罩（纯白底之上、外框/文字之下）
	var mode: String = str(def.get("trigger_mode", "CD"))
	if sim != null and bool(sim.get("in_combat")) and mode != "PASSIVE" and not sim_item.is_empty():
		var ratio: float = 0.0
		if mode == "CD" and not frozen:
			var spd: float = (2.0 if hasted else 1.0) * (0.5 if slowed else 1.0)
			var cd_total: float = maxf(0.01, D.effective_cd(id, tier, item.get("mods", {})))
			ratio = clampf(float(sim_item.get("current_cd", 0.0)) + sub_dt * spd, 0.0, cd_total) / cd_total
		elif mode == "CONDITION":
			var lock: float = float(sim_item.get("trigger_lock", 0.0))
			if lock > 0.0: ratio = 1.0 - maxf(0.0, lock - sub_dt) / maxf(0.01, float(def.get("internal_cd", 1.0)))
		_draw_cd_veil(c, rect, ratio, Color(1.0, 0.80, 0.12, 0.28 * a), Color("#F59E0B", 0.88 * a), 5.5 * s)
	# 3) 稀有度粗边框
	_draw_rarity_frame(c, rect, tier, fade, s)
	# 4) 中央图标（中心 y+52*s）
	var cx: float = x + w * 0.5
	_badge(c, Vector2(cx, y + 52.0 * s), def, cat, fade, s)
	# 5) 技能名（15*s 粗体，居中于左右箭头之间；过长自动缩字号）
	var name_txt: String = str(def.get("name", ""))
	var name_sz: int = int(round(15.0 * s))
	var min_name_sz: int = maxi(11, int(round(11.0 * s)))
	var name_avail: float = maxf(40.0, w - 60.0 * s)
	while name_sz > min_name_sz and _tw(name_txt, name_sz) > name_avail:
		name_sz -= 1
	mid(c, Rect2(x + 30.0 * s, y + 76.0 * s, w - 60.0 * s, 22.0 * s), name_txt, name_sz, Color(TEXT, fade), 800)
	# 6) 四向箭头：LEFT/RIGHT 贴左右中部，DOWN 底部居中，UP 左下角；有 ▲升阶 时 UP 改到左上安全带下方
	var dirs := _card_directions(item, en.get("id", ""))
	var up_ribbon: bool = bool(opts.get("upgrade_ribbon", false))
	var asz: float = 20.0 * s
	var asz_i: int = int(round(12.0 * s))
	for d in dirs:
		var dr: Rect2
		match str(d):
			"LEFT": dr = Rect2(x + inset, y + 72.0 * s - asz * 0.5, asz, asz)
			"RIGHT": dr = Rect2(rect.end.x - inset - asz, y + 72.0 * s - asz * 0.5, asz, asz)
			"UP": dr = Rect2(x + inset, (y + 30.0 * s) if up_ribbon else (rect.end.y - inset - asz), asz, asz)
			"DOWN": dr = Rect2(cx - asz * 0.5, rect.end.y - inset - asz, asz, asz)
			_: continue
		rr(c, dr, Color(cat, 0.16 * fade), 6.0 * s, Color(cat, 0.8 * fade), 1.5 * s)
		mid(c, dr, str(ARROWS.get(str(d), "")), asz_i, Color(cat, fade), 800)
	# 7) 右下角卖价/核心胶囊（sell_price=false 时只在商店/奇遇等显式 shop_price 场景展示价格）
	var price: int = -1
	if opts.has("shop_price"): price = int(opts.get("shop_price", 0))
	elif bool(opts.get("sell_price", true)) and not is_core and int(def.get("cost", 0)) > 0:
		price = maxi(1, int(round(float(def.get("cost", 0)) * [0.5, 0.75, 1.1, 1.6][tier])))
	var pr_txt: String = "%d金" % price if price >= 0 else ("核心" if is_core else "")
	if pr_txt != "":
		var psz: int = int(round(13.0 * s))
		var ph: float = 20.0 * s
		var pw: float = _tw(pr_txt, psz) + 12.0 * s
		var pr: Rect2 = Rect2(rect.end.x - inset - pw, rect.end.y - inset - ph, pw, ph)
		rr(c, pr, Color("#FEF3C7", fade), ph * 0.5, Color("#F59E0B", fade), 1.0)
		mid(c, pr, pr_txt, psz, Color(GOLD_INK, fade), 800)
	# 8) 左下角 ▲升阶 胶囊（紧凑宽度，绝不碰到底部居中的 ↓）
	if up_ribbon:
		var usz: int = maxi(10, int(round(11.0 * s)))
		var uw: float = _tw("▲升阶", usz) + 10.0 * s
		var ur: Rect2 = Rect2(x + inset, rect.end.y - inset - 20.0 * s, uw, 20.0 * s)
		rr(c, ur, Color(BUFF_RING, fade), 10.0 * s, Color("#B45309", fade), 1.0)
		mid(c, ur, "▲升阶", usz, Color("#78350F", fade), 800)
	# 9) 顶部安全带：左弹药 → 居中数值胶囊 → 右上附魔徽章（右留 28*s）
	if not dim:
		var clip_l: float = 0.0
		var clip_r: float = 0.0
		if ammo.y > 0:
			var atxt: String = "弹 %d/%d" % [ammo.x, ammo.y]
			var asz_a: int = int(round(11.0 * s))
			var ah: float = 20.0 * s
			var aw: float = _tw(atxt, asz_a) + 12.0 * s
			var acol: Color = RED if ammo.x <= 0 else (GOLD if ammo.x < ammo.y else CYAN)
			var ar: Rect2 = Rect2(x + inset, y + inset, aw, ah)
			rr(c, ar, Color(acol, fade), ah * 0.5)
			mid(c, ar, atxt, asz_a, Color(1, 1, 1, fade), 800)
			clip_l = aw + 4.0 * s
		if not en.is_empty():
			var esz: float = 22.0 * s
			var er: Rect2 = Rect2(rect.end.x - inset - esz, y + inset, esz, esz)
			rr(c, er, Color(en.color, fade), esz * 0.5, Color(CARD, fade), 1.5 * s)
			mid(c, er, str(en.get("short", "")), int(round(12.0 * s)), Color(1, 1, 1, fade), 800)
			clip_r = 28.0 * s
		if frozen or slowed:
			var stxt: String = "冻结" if frozen else "减速"
			var scol: Color = ICE if frozen else VIOLET
			var ssz: int = int(round(11.0 * s))
			var sh2: float = 20.0 * s
			var sw2: float = _tw(stxt, ssz) + 14.0 * s
			var lft: float = x + inset + clip_l
			var rgt: float = rect.end.x - inset - clip_r
			var sr: Rect2 = Rect2(lft + (rgt - lft - sw2) * 0.5, y + inset, sw2, sh2)
			rr(c, sr, Color(scol, fade), sh2 * 0.5)
			mid(c, sr, stxt, ssz, Color(1, 1, 1, fade), 800)
		else:
			_draw_badges(c, rect, item, sim_item, sim, fade, clip_l, clip_r, s)
	# 10) 战斗状态细框（冻结 / 加速 / 减速）
	if frozen: rr(c, rect.grow(-1.5 * s), Color(ICE, 0.16 * fade), 10.0 * s, Color(ICE, 0.9 * fade), 2.0 * s)
	if hasted: rr(c, rect.grow(-1.5 * s), Color(GOLD, 0.06 * fade), 10.0 * s, Color(GOLD, 0.9 * fade), 2.0 * s)
	if slowed: rr(c, rect.grow(-1.5 * s), Color(VIOLET, 0.05 * fade), 10.0 * s, Color(VIOLET, 0.9 * fade), 2.0 * s)
	# 11) 交互高亮（外扩仅 3–4px，不超过格间距）
	if dim: rr(c, rect, Color(BG, 0.45), 11.0 * s)
	if bool(opts.get("highlight", false)): rr(c, rect.grow(3.0 * s), Color.TRANSPARENT, 13.0 * s, CYAN, 3.0 * s)
	if bool(opts.get("merge_glow", false)): rr(c, rect.grow(4.0 * s), Color(GOLD, 0.10), 14.0 * s, GOLD, 5.0 * s)

# ── 可折叠 8 格备用背包抽屉（顶部展开于首领行）────────────────────────────────
static func draw_backpack_drawer(c: CanvasItem, run: RefCounted, drag_state: Dictionary, hover_uid: int) -> void:
	if run == null: return
	var cr: Rect2 = bag_close_rect()
	if not bool(drag_state.get("bag_open", false)):
		return
	rr(c, Rect2(BAG_RECT.position + Vector2(-2.0, 3.0), BAG_RECT.size + Vector2(4.0, 4.0)), BAG_SHADOW, 16.0)
	rr(c, BAG_RECT, CARD, 14.0, CYAN, 2.0)
	var sel_row: int = int(run.selected_row)
	var used: int = int(run.stash_used_slots(sel_row)) if run.has_method("stash_used_slots") else 0
	var stash_items: Array = run.stash_of(sel_row) if run.has_method("stash_of") else []
	txt(c, Vector2(BAG_RECT.position.x + 12.0, BAG_RECT.position.y + 22.0), "%d号位 · %s 技能书（按 B 收起）· 已用 %d / %d 格" % [sel_row + 1, str(D.HEROES.get(str(run.roster[sel_row].get("hero_id", "")), {}).get("name", "")), used, D.STASH_SLOTS], 15, TEXT, 700)
	txt(c, Vector2(BAG_RECT.position.x + 12.0, BAG_RECT.position.y + 46.0), "B1–B8 与下方 C1–C8 同列对齐 · 拖至棋盘放置 · Shift+左键快捷存取 · 右键检视", 13, MUTED, 600)
	rr(c, cr, Color(RED, 0.10), 7.0, Color(RED, 0.6), 1.0)
	mid(c, cr, "×", 18, RED, 700)
	var sim: RefCounted = run.sim
	for i in D.STASH_SLOTS:
		var br: Rect2 = bag_cell_rect(i)
		rr(c, br, SURFACE_ALT, 9.0, EDGE, 1.0)
		txt(c, Vector2(br.position.x + 6.0, br.position.y + 16.0), "B%d" % (i + 1), 12, Color("#7A93B0"), 600)
	var show_sell: bool = str(run.phase) in ["personal_event", "boss_drop"]
	var d_uid: int = int(drag_state.get("uid", -1))
	var d_id: String = str(drag_state.get("item_id", ""))
	var d_sz: int = maxi(1, int(drag_state.get("size", 1)))
	var to_bag: bool = bool(drag_state.get("to_bag", false))
	var p_col: int = int(drag_state.get("to_col", -1))
	var m_col: int = int(drag_state.get("merge_col", -1))
	var moving: Dictionary = {}
	for mv in drag_state.get("moves", []): moving[int(mv.get("uid", -1))] = int(mv.get("col", 0))
	var occ: Dictionary = {}
	for it in stash_items:
		var uid: int = int(it.get("uid", -1))
		var c0: int = int(it.get("col", 0))
		var sz: int = int(it.get("size", 1))
		var cur_col: int = c0 if d_uid == uid and to_bag else int(moving.get(uid, c0))
		var opts: Dictionary = {"sell_price": show_sell}
		var rc: Rect2 = bag_cell_rect(cur_col, sz)
		if d_uid == uid and not to_bag: opts["dim"] = true
		elif moving.has(uid):
			rc = bag_cell_rect(int(moving[uid]), sz)
			opts["highlight"] = true
		if uid == hover_uid: opts["highlight"] = true
		if m_col >= 0 and c0 == m_col and str(it.get("item_id", "")) == d_id: opts["merge_glow"] = true
		for k in sz: occ[cur_col + k] = true
		draw_item_card(c, rc, it, _sim_by_uid(run, uid), opts, sim)
	for i in D.STASH_SLOTS:
		if not occ.has(i): mid(c, bag_cell_rect(i), "空", 13, Color("#8AA1BD"), 600)
	if to_bag and p_col >= 0 and p_col + d_sz <= D.STASH_SLOTS:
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
	txt(c, Vector2(BAG_RECT.position.x + 14.0, BAG_RECT.end.y - 18.0), "拖至棋盘放置 · Shift+左键快捷存取 · 同种同阶相邻可合成升阶", 13, MUTED, 600)

# ── 拖拽联动连线 / 落点 / 合成预览 / 浮卡 ────────────────────────────────────
# 卡面标出依赖的邻位。连线箭头单独表达事件或效果的流向。
const ABOVE_TRIGGER := ["item_core_holy_prayer", "item_relic_godslayer_blades", "item_relic_world_tree",
	"item_vamp_cleaver", "item_spirit_link", "item_resonance_drum", "item_rune_conduit", "item_seraph_feather",
	"item_mana_siphon", "item_chain_flail", "item_weld_spark", "item_radiant_lance", "item_meteor_tome"]

static func _card_directions(card: Dictionary, enchant: String = "") -> Array:
	var def: Dictionary = D.ITEMS[card.item_id]
	if def.trigger_mode != "PASSIVE" and (enchant == "turbo" or card.get("enchant") == "turbo"):
		return ["UP", "DOWN", "LEFT", "RIGHT"]
	if card.item_id in ["item_guard_stance", "item_taunt_roar"] and not E._cond(card).begins_with("ALLY_ABOVE"): return []
	return def.directions

## 会按列锁定首领技能槽的卡；空对位警告只在这些卡上出现。
const LANE_IDS: Array[String] = ["item_frost_guard", "item_counter_cut", "item_ice_loop", "item_sun_ward", "item_frost_hammer", "item_frost_banner", "item_ice_shard", "item_frost_bolt"]

static func _fed_from_above(board: Array, card: Dictionary) -> bool:
	for up in Sim.adjacent_in(board, card, "UP"):
		var fx: Dictionary = D.ITEMS[up.item_id].get("fx", {})
		if "DOWN" in fx.get("charge_dirs", []) or "DOWN" in fx.get("crit_charge_dirs", []): return true
		if up.item_id in ["item_core_frost_aegis", "item_bastion_totem", "item_venom_flask", "item_ammo_pack", "item_frost_crystal", "item_nightshade_vial", "item_relic_colossus_wall", "item_aegis_conduit", "item_counter_cut"]: return true
		if up.item_id in ["item_resonance_drum", "item_rune_conduit"] and _has_source(board, up): return true
	return false

static func _has_source(board: Array, card: Dictionary) -> bool:
	var dir := "LEFT" if card.item_id in ["item_time_prism", "item_arcane_orb"] else "UP"
	for src in Sim.adjacent_in(board, card, dir):
		var def: Dictionary = D.ITEMS[src.item_id]
		if def.trigger_mode != "PASSIVE" and (card.item_id != "item_mana_siphon" or E._is_shield_or_heal(def)): return true
	return false

static func _edge(edges: Dictionary, a: Dictionary, b: Dictionary, cond: bool) -> void:
	var key := Vector2i(mini(a.uid, b.uid), maxi(a.uid, b.uid))
	if not edges.has(key):
		edges[key] = {"a": a, "b": b, "both": false, "cond": cond}
	elif edges[key].a.uid != a.uid:
		edges[key].both = true
		edges[key].cond = edges[key].cond or cond
	else:
		edges[key].cond = edges[key].cond and cond

static func _link_edges(board: Array) -> Dictionary:
	var edges := {}
	for a in board:
		var id: String = a.item_id
		var def: Dictionary = D.ITEMS[id]
		for dir in _card_directions(a):
			for b in Sim.adjacent_in(board, a, dir):
				var other: Dictionary = D.ITEMS[b.item_id]
				var active: bool = other.trigger_mode != "PASSIVE"
				if a.get("enchant") == "turbo" and def.trigger_mode != "PASSIVE" and active:
					_edge(edges, a, b, def.trigger_mode == "CONDITION")
				if dir not in def.directions or id in ["item_taunt_roar", "item_guard_stance", "item_resolve_emblem", "item_frost_guard"]: continue
				if dir == "UP" and (id == "item_core_cleave_axe" or def.has("ammo_max")): continue
				if (dir == "UP" and id in ABOVE_TRIGGER) or (dir == "LEFT" and id in ["item_time_prism", "item_arcane_orb", "item_switchblade"]):
					if active and (id != "item_mana_siphon" or E._is_shield_or_heal(other)): _edge(edges, b, a, true)
					continue
				if id in ["item_whetstone", "item_blood_oath"]:
					if other.category == "WEAPON": _edge(edges, a, b, true)
					continue
				if id == "item_spike_bulwark":
					_edge(edges, b, a, true)
					continue
				if not active: continue
				if id in ["item_powder_horn", "item_diamond_warhorn"] and other.get("ammo_max", 0) == 0: continue
				if id == "item_core_cleave_axe" and not _fed_from_above(board, a): continue
				if id == "item_resonance_drum": _edge(edges, b, a, true)
				if id in ["item_resonance_drum", "item_rune_conduit", "item_seraph_feather", "item_mana_siphon", "item_time_prism"] and not _has_source(board, a): continue
				var cond: bool = def.trigger_mode != "CD" or id in ["item_armor_dagger", "item_relic_godslayer_blades", "item_core_cleave_axe", "item_remedy_incense", "item_ice_loop"] or def.get("fx", {}).has("crit_charge_dirs")
				_edge(edges, a, b, cond)
	return edges


## 直接使用推挤结果，移除合并、入包或被挤出的卡，不改动真实棋盘。
static func _link_items_after(run: RefCounted, drag: Dictionary, preview: Dictionary) -> Array:
	var uid: int = -999 if drag.has("source") else drag.uid
	var removed := [uid]
	var cols := {}
	var board := []
	if not preview.get("to_bag", false):
		for it in preview.get("overflow", []): removed.append(it.uid)
		for p in preview.get("placed", []): cols[p.uid] = p.col
		if cols.has(uid):
			var moved: Dictionary = drag.get("item", drag).duplicate()
			moved.merge({"uid": uid, "item_id": drag.item_id, "size": drag.size, "row": preview.row, "col": cols[uid]}, true)
			board.append(moved)
	for it in run.loadout:
		if it.uid in removed: continue
		var card: Dictionary = it
		if cols.has(it.uid):
			card = it.duplicate()
			card.col = cols[it.uid]
		board.append(card)
	return board

static func _drag_link_plan(run: RefCounted, drag: Dictionary, preview: Dictionary) -> Dictionary:
	# 只保留实际变化与缺位；位置变了但关系没变的连线不再高亮。
	var plan := {"new": [], "gone": [], "missing": []}
	if not preview.get("ok", false): return plan
	var before := _link_edges(run.loadout)
	var board := _link_items_after(run, drag, preview)
	var after := _link_edges(board)
	for key in after:
		var edge: Dictionary = after[key]
		var old: Dictionary = before.get(key, {})
		if old.is_empty() or old.both != edge.both or old.cond != edge.cond or (not edge.both and int(old.a.uid) != int(edge.a.uid)):
			plan.new.append(edge)
			if not old.is_empty(): plan.gone.append(old)
	for key in before:
		if not after.has(key): plan.gone.append(before[key])
	if not preview.get("to_bag", false) and int(preview.get("row", -1)) >= 0 and not bool(preview.get("merge", false)):
		var duid: int = -999 if drag.has("source") else int(drag.get("uid", -1))
		var dcard: Dictionary = {}
		for it in board:
			if int(it.get("uid", -2)) == duid:
				dcard = it
				break
		if not dcard.is_empty():
			if dcard.item_id == "item_core_cleave_axe" and not _fed_from_above(board, dcard):
				plan.missing.append({"card": dcard, "text": "缺上方充能"})
			elif dcard.item_id in ABOVE_TRIGGER and not _has_source(board, dcard):
				plan.missing.append({"card": dcard, "text": "缺上方盾疗" if dcard.item_id == "item_mana_siphon" else "缺上方触发"})
	return plan

static func _draw_link_line(c: CanvasItem, e: Dictionary, col: Color) -> void:
	var a := cell_rect(e.a.row, e.a.col, e.a.size).get_center()
	var b := cell_rect(e.b.row, e.b.col, e.b.size).get_center()
	var center := (a + b) * 0.5
	var u := a.direction_to(b)
	var n := u.orthogonal()
	if col == LINK_GONE or col == LINK_MISS:
		c.draw_dashed_line(a, b, col, 4.0, 10.0)
	else:
		c.draw_line(a, b, Color(col, 0.22), 12.0, true)
		c.draw_line(a, b, col, 4.0, true)
		for d in [u, -u] if e.both else [u]:
			var tip: Vector2 = center + d * 34.0
			c.draw_polyline([tip - d * 12 + n * 9, tip, tip - d * 12 - n * 9], col, 5.0, true)
	c.draw_circle(center, 15.0, CARD)
	c.draw_arc(center, 14.0, 0.0, TAU, 24, col, 3.0, true)
	c.draw_line(center - Vector2(8, 0), center + Vector2(8, 0), col, 4.0)
	if col == LINK_NEW or col == LINK_COND: c.draw_line(center - Vector2(0, 8), center + Vector2(0, 8), col, 4.0)

static func _draw_missing(c: CanvasItem, m: Dictionary) -> void:
	var card: Dictionary = m.card
	var r: Rect2 = cell_rect(int(card.row), int(card.col), int(card.size))
	var p: Vector2 = Vector2(r.position.x + r.size.x * 0.5, r.position.y)
	c.draw_dashed_line(p, p - Vector2(0.0, 20.0), LINK_MISS, 3.0, 6.0)
	var w: float = _pw(str(m.text), 12)
	var pr: Rect2 = Rect2(p.x - w * 0.5, p.y + 6.0, w, 20.0)
	rr(c, pr, Color("#F1F5F9"), 10.0, LINK_MISS, 1.5)
	mid(c, pr, str(m.text), 12, Color("#475569"), 700)

static func _draw_drag_links(c: CanvasItem, plan: Dictionary) -> void:
	for e in plan.gone: _draw_link_line(c, e, LINK_GONE)
	for e in plan.new: _draw_link_line(c, e, LINK_COND if bool(e.get("cond", false)) else LINK_NEW)
	for m in plan.missing: _draw_missing(c, m)

# ── 拖拽落点：敌我列 / 对位敌技 / 即将威胁行列 ─────────────────────────────────
static func _lane_mode(id: String, cond: String) -> bool:
	if id == "item_frost_hammer": return cond in ["BOSS_NORMAL_CD_GTE_80", "LANE_CASTING_ULTIMATE"]
	return id in LANE_IDS

static func _threat_marks(c: CanvasItem, sim: RefCounted) -> void:
	var th: Dictionary = threat(sim)
	for r in th.rows:
		var rr0: Rect2 = Rect2(GRID_X - 4.0, cell_rect(int(r), 0).position.y, cell_rect(0, D.MAX_SLOTS - 1).end.x - GRID_X + 8.0, CELL_H)
		rr(c, rr0, Color(RED, 0.05), 12.0, Color(RED, 0.5), 2.0)
		rr(c, Rect2(GRID_X - 9.0, rr0.position.y + 12.0, 4.0, CELL_H - 24.0), RED, 2.0)
	for col in th.cols:
		var cr: Rect2 = cell_rect(0, int(col))
		var full: Rect2 = Rect2(cr.position.x, COL_HDR_Y, cr.size.x, cell_rect(D.ROWS - 1, int(col)).end.y - COL_HDR_Y)
		rr(c, full, Color(RED, 0.05), 10.0, Color(RED, 0.55), 2.0)
		rr(c, Rect2(cr.position.x, COL_HDR_Y, cr.size.x, COL_HDR_H), Color(RED, 0.18), 7.0, RED, 1.5)

## 画敌我列高亮、威胁行/列与对位敌技蓝框；空对位直接把短标签钉在列头上。
static func _draw_lane_assist(c: CanvasItem, sim: RefCounted, drag: Dictionary, preview: Dictionary) -> void:
	if sim == null: return
	var col: int = int(preview.get("col", -1))
	var row: int = int(preview.get("row", -1))
	var sz: int = maxi(1, int(drag.get("size", 1)))
	if col < 0 or row < 0: return
	var n: int = mini(sz, D.MAX_SLOTS - col)
	var lx: float = cell_rect(0, col).position.x
	var lw: float = cell_rect(0, col + n - 1).end.x - lx
	var boss_rows: int = maxi(1, int(sim.boss.get("rows", 1)))
	var boss_bottom: float = BOSS_Y + (BOSS_ROW_H + BOSS_ROW_GAP) * float(boss_rows) - BOSS_ROW_GAP
	for band in [Rect2(lx, BOSS_Y, lw, boss_bottom - BOSS_Y), Rect2(lx, GRID_Y, lw, cell_rect(D.ROWS - 1, col).end.y - GRID_Y)]:
		rr(c, band, Color(CYAN, 0.05), 10.0, Color(CYAN, 0.5), 2.0)
	_threat_marks(c, sim)
	var id: String = str(drag.get("item_id", ""))
	var cond: String = str((drag.get("item", {}) as Dictionary).get("condition", drag.get("condition", "")))
	if cond == "": cond = str((D.ITEMS.get(id, {}) as Dictionary).get("default_condition", ""))
	if not _lane_mode(id, cond) or id == "item_sun_ward": return
	var targets: Array = Sim.lane_targets(sim.boss.get("skills", []), {"item_id": id, "col": col, "size": sz, "condition": cond})
	for sk in targets:
		if not (sk is Dictionary): continue
		var tr: Rect2 = boss_cell_rect(int(sk.get("row", 0)), int(sk.get("col", 0)), int(sk.get("size", 1))).grow(4.0)
		rr(c, tr, Color(MARK_BLUE, 0.10), 12.0, MARK_BLUE, 3.5)
		var tag: Rect2 = Rect2(tr.position.x + 4.0, tr.position.y + 4.0, _tw("对位", 11) + 12.0, 18.0)
		rr(c, tag, MARK_BLUE, 9.0)
		mid(c, tag, "对位", 11, CARD, 800)
	if targets.is_empty() and id != "item_frost_bolt":
		var hr: Rect2 = Rect2(lx + (lw - 54.0) * 0.5, COL_HDR_Y, 54.0, COL_HDR_H)
		rr(c, hr, GOLD, 10.0)
		mid(c, hr, "空对位", 12, CARD, 800)

static func draw_drag_overlay(c: CanvasItem, run: RefCounted, drag: Dictionary, preview: Dictionary) -> void:
	if run == null: return
	var sz: int = maxi(1, int(drag.get("size", 1)))
	var id: String = str(drag.get("item_id", ""))
	var mouse: Vector2 = drag.get("mouse", preview.get("mouse", Vector2(480.0, 520.0)))
	var src: String = str(drag.get("source", ""))
	var verb: String = "放置"
	if bool(preview.get("to_bag", false)): verb = "放置"
	elif src == "event_cross" or (not src.is_empty() and src != "boss_drop" and src != "shop"): verb = "习得"
	elif src == "boss_drop": verb = "分配"
	elif src == "shop": verb = "研习"
	if bool(preview.get("merge", false)): verb = "【合成升阶】"
	var plan: Dictionary = _drag_link_plan(run, drag, preview)
	if bool(preview.get("ok", false)) and not bool(preview.get("to_bag", false)) and not bool(preview.get("merge", false)) and int(preview.get("row", -1)) >= 0 and (str(run.phase) != "boss_drop" and (run.phase != "personal_event" or drag.get("scouting", false))):
		_draw_lane_assist(c, run.sim, drag, preview)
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
			mid(c, tr, ("互赠" if bool(preview.get("gift", false)) else verb), 16, gc, 800)
		else:
			rr(c, tr, Color(RED, 0.08), 11.0, RED, 2.0)
			mid(c, tr, "不可放置", 14, RED, 700)
	# 跟随鼠标的半透明浮卡 + 动词预览胶囊
	if id != "" and D.ITEMS.has(id):
		var fs: Vector2 = cell_rect(0, 0, sz).size
		var it_copy: Dictionary = drag.get("item", {})
		if it_copy.is_empty(): it_copy = {"item_id": id, "tier": int(drag.get("tier", 0)), "enchant": drag.get("enchant", ""), "mods": drag.get("mods", {})}
		var card_r: Rect2 = Rect2(mouse - fs * 0.5, fs)
		draw_item_card(c, card_r, it_copy, drag.get("sim_item", {}), {"alpha": 0.86, "sell_price": false}, run.sim)
		if not src.is_empty():
			var vw: float = _pw(verb, 13) + 10.0
			var vr: Rect2 = Rect2(card_r.position.x + (card_r.size.x - vw) * 0.5, card_r.position.y - 26.0, vw, 22.0)
			var vc: Color = GOLD if verb == "【合成升阶】" else (CYAN if verb == "习得" else (RED if verb == "分配" else GREEN))
			rr(c, vr, vc, 11.0, CARD, 1.5)
			mid(c, vr, verb, 13, CARD, 800)

	_draw_drag_links(c, plan)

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
