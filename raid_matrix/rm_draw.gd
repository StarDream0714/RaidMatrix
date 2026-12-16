extends RefCounted
## Raid Matrix（团队纵横矩阵）MVP v0.1 静态 HUD 绘制：公共图元 + 顶部 Boss 面板 + 左侧 4 英雄状态卡 + 右侧团队统计栏。
## 纯 static、无状态，坐标基于 1920×1080 设计稿。一色一义：CYAN 信息/选中、GOLD 资源/大招、RED 危险/减益、GREEN 生命/回复、ICE 护盾/冻结。

const D := preload("res://raid_matrix/rm_data.gd")

# ── 共享布局（rm_board.gd 复用同一矩形做输入命中）──────────────────────────────
const TOP_RECT := Rect2(0, 0, 1920, 212)
const HERO_RECT := Rect2(16, 224, 296, 712)
const GRID_RECT := Rect2(326, 224, 1268, 712)
const TELEM_RECT := Rect2(1608, 224, 296, 712)
const BOTTOM_RECT := Rect2(0, 948, 1920, 132)
const ROW_H := 178.0
const CARD_H := 166.0
# ── 色板 ──────────────────────────────────────────────────────────────────────
const BG := Color("#080f1d")
const CARD := Color("#0f1b2e")
const EDGE := Color("#243652")
const TEXT := Color("#e8f0fc")
const MUTED := Color("#8da0bc")
const CYAN := Color("#38bdf8")
const GOLD := Color("#f59e0b")
const RED := Color("#fb7185")
const GREEN := Color("#34d399")
const ICE := Color("#67e8f9")
const SILVER := Color("#cbd5e1")
const ROLES := {"TANK": "坦克", "MELEE": "近战", "CASTER": "法系", "HEALER": "治疗"}
const TARGETS := {"ROW_0_AND_1": "1·2 号位", "HATE_TARGET": "仇恨目标", "COLUMN_3": "C4 列",
	"corrupted_claw": "仇恨目标", "poison_breath": "全队", "toxic_nova": "全队", "frostflame_annihilation": "全队"}

# ── 公共图元（第一个参数均为 CanvasItem，字号均 ≥ 12）───────────────────────────
static func rr(c: CanvasItem, rect: Rect2, fill: Color, rad: float, border: Color = Color.TRANSPARENT, bw: int = 0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(int(roundf(rad)))
	s.corner_detail = 6
	if bw > 0:
		s.set_border_width_all(bw)
		s.border_color = border
	c.draw_style_box(s, rect)
static func txt(c: CanvasItem, pos: Vector2, text: String, sz: int, col: Color, w: int = 500, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, max_w: float = -1.0) -> void:
	c.draw_string(D.ui_font(w), pos, text, align, max_w, sz, col)
static func mid(c: CanvasItem, rect: Rect2, text: String, sz: int, col: Color, w: int = 600) -> void:
	txt(c, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + sz * 0.36), text, sz, col, w, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
static func bar(c: CanvasItem, rect: Rect2, ratio: float, fill: Color, bg: Color = Color(1, 1, 1, 0.08)) -> void:
	var rad: float = minf(5.0, rect.size.y * 0.5)
	rr(c, rect, bg, rad)
	var k: float = clampf(ratio, 0.0, 1.0)
	if k > 0.0:
		rr(c, Rect2(rect.position, Vector2(maxf(1.0, rect.size.x * k), rect.size.y)), fill, rad)
static func pill(c: CanvasItem, pos: Vector2, text: String, col: Color, sz: int = 12) -> float:
	var w: float = _pw(text, sz)
	var h: float = sz + 8.0
	rr(c, Rect2(pos.x, pos.y, w, h), Color(col, 0.18), h * 0.5, Color(col, 0.7), 1)
	txt(c, Vector2(pos.x + 8.0, pos.y + h * 0.5 + sz * 0.36), text, sz, col.lightened(0.35), 600)
	return w
static func _pw(text: String, sz: int = 12) -> float:
	return D.ui_font(600).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + 16.0
static func hero_card_rect(row: int) -> Rect2:
	return Rect2(HERO_RECT.position.x, HERO_RECT.position.y + row * ROW_H, HERO_RECT.size.x, CARD_H)
static func swap_btn_rect(row: int) -> Rect2:
	var r: Rect2 = hero_card_rect(row)
	return Rect2(r.end.x - 58.0, r.position.y + 8.0, 46.0, 24.0)

# ── 顶部 Boss 面板 ────────────────────────────────────────────────────────────
static func draw_boss(c: CanvasItem, run: RefCounted, sim: RefCounted, t: float) -> void:
	var boss: Dictionary = sim.boss
	rr(c, TOP_RECT.grow(-8.0), CARD, 16, EDGE, 1)
	# 左列：关卡 / 复活币 / 名称 / 血条 / 状态 / 软狂暴
	var coins: int = int(run.revive_coins)
	var px: float = 20.0 + pill(c, Vector2(20.0, 18.0), "第 %d/%d 关" % [int(run.stage_idx) + 1, D.BOSSES.size()], CYAN) + 8.0
	pill(c, Vector2(px, 18.0), ("复活币 " + "♥".repeat(coins)) if coins > 0 else "复活币 已耗尽", RED if coins > 0 else MUTED)
	txt(c, Vector2(20.0, 84.0), str(boss.get("name", "")), 28, TEXT, 700)
	txt(c, Vector2(420.0, 84.0), "战斗 %05.1fs" % float(sim.time), 16, TEXT, 600, HORIZONTAL_ALIGNMENT_RIGHT, 200.0)
	var hp: float = float(boss.get("hp", 0.0)); var mx: float = maxf(1.0, float(boss.get("max_hp", 1.0)))
	var hp_k: float = clampf(hp / mx, 0.0, 1.0); var enraged: bool = float(sim.time) >= D.ENRAGE_TIME
	bar(c, Rect2(20.0, 98.0, 600.0, 24.0), hp_k, RED if hp_k < 0.35 else GREEN)
	mid(c, Rect2(20.0, 98.0, 600.0, 24.0), "生命 %d / %d（%.0f％）" % [int(ceilf(hp)), int(mx), hp_k * 100.0], 13, TEXT, 700)
	var sh: float = float(boss.get("shield", 0.0))
	bar(c, Rect2(20.0, 126.0, 600.0, 6.0), sh / mx, ICE, Color(1, 1, 1, 0.06))
	var states: Array = []
	if int(boss.get("burn", 0)) > 0: states.append(["灼烧 %d" % int(boss.get("burn", 0)), GOLD])
	if int(boss.get("poison", 0)) > 0: states.append(["剧毒 %d" % int(boss.get("poison", 0)), RED])
	if float(boss.get("exposed_t", 0.0)) > 0.0: states.append(["暴露 %.1fs" % float(boss.get("exposed_t", 0.0)), CYAN])
	if sh > 0.0: states.append(["护盾 %d" % int(sh), ICE])
	if states.is_empty(): txt(c, Vector2(20.0, 156.0), "无异常状态", 12, MUTED)
	px = 20.0
	for s in states: px += pill(c, Vector2(px, 140.0), str(s[0]), s[1]) + 6.0
	txt(c, Vector2(20.0, 184.0), "软狂暴 %.1fs / %ds" % [minf(float(sim.time), D.ENRAGE_TIME), int(D.ENRAGE_TIME)], 12, RED if enraged else MUTED, 600)
	bar(c, Rect2(172.0, 172.0, 300.0, 12.0), float(sim.time) / D.ENRAGE_TIME, RED if enraged else GOLD)
	var rage: int = int(boss.get("enrage_stacks", 0))
	if rage > 0:
		txt(c, Vector2(480.0, 184.0), "狂暴 Lv.%d" % rage, 15, RED.lerp(TEXT, 0.25 + 0.25 * sin(t * 8.0)), 800, HORIZONTAL_ALIGNMENT_RIGHT, 140.0)
	# 右列：技能槽；吟唱槽最后绘制，放大红框盖在相邻槽之上
	var skills: Array = boss.get("skills", [])
	var n: int = maxi(skills.size(), 1)
	var sw: float = (1264.0 - 16.0 * float(n - 1)) / float(n)
	for i in skills.size():
		if not bool(skills[i].get("casting", false)): _boss_slot(c, Rect2(640.0 + i * (sw + 16.0), 52.0, sw, 140.0), skills[i], t)
	for i in skills.size():
		if bool(skills[i].get("casting", false)): _boss_slot(c, Rect2(640.0 + i * (sw + 16.0), 52.0, sw, 140.0), skills[i], t)

# 单个 Boss 技能槽：名称 / 目标短标 / 实时 CD 扫光 / 冻结、免疫、大招锁 / 吟唱破招盾
static func _boss_slot(c: CanvasItem, slot: Rect2, sk: Dictionary, t: float) -> void:
	var casting: bool = bool(sk.get("casting", false))
	var ult: bool = bool(sk.get("is_ultimate", false))
	var thaw: float = float(sk.get("thaw_immunity_t", 0.0))
	var frozen: float = float(sk.get("freeze_t", 0.0))
	var cd: float = maxf(0.01, float(sk.get("cooldown", 1.0)))
	var cur: float = float(sk.get("current_cd", 0.0))
	var prog: float = clampf(cur / cd, 0.0, 1.0)
	var pulse: float = 0.55 + 0.45 * absf(sin(t * 7.0))
	var r: Rect2 = slot.grow(4.0) if casting else slot
	if casting: rr(c, r, Color(RED, 0.10 + 0.06 * pulse), 14, Color(RED, 0.55 + 0.45 * pulse), 3)
	elif thaw > 0.0: rr(c, r, BG.lightened(0.05), 12, SILVER, 4)
	else: rr(c, r, BG.lightened(0.05), 12, EDGE, 1)
	var x: float = r.position.x + 14.0
	var y: float = r.position.y
	var rx: float = r.end.x - 14.0
	var accent: Color = RED if casting else (GOLD if ult else CYAN)
	txt(c, Vector2(x, y + 32.0), str(sk.get("name", "")), 18, Color("#fff1f2") if casting else TEXT, 700)
	if thaw > 0.0: pill(c, Vector2(rx - _pw("免疫 %.1fs" % thaw), y + 10.0), "免疫 %.1fs" % thaw, SILVER)
	var tag: String = str(TARGETS.get(str(sk.get("target", "")), TARGETS.get(str(sk.get("id", "")), "全队")))
	txt(c, Vector2(x, y + 56.0), "目标 " + tag, 13, MUTED)
	if frozen > 0.0 and not casting: pill(c, Vector2(rx - _pw("冻结 %.1fs" % frozen), y + 42.0), "冻结 %.1fs" % frozen, ICE)
	if ult and not casting:
		rr(c, Rect2(x, y + 68.0, r.size.x - 28.0, 26.0), Color(GOLD, 0.16), 7, Color(GOLD, 0.8), 1)
		mid(c, Rect2(x, y + 68.0, r.size.x - 28.0, 26.0), "大招锁", 13, GOLD, 700)
	var st: String = "吟唱中" if casting else ("冻结中" if frozen > 0.0 else ("已就绪" if prog >= 1.0 else "冷却 %.1fs" % (cd - cur)))
	var cd_col: Color = ICE if frozen > 0.0 else accent
	txt(c, Vector2(x, r.end.y - 32.0), st, 13, cd_col, 600)
	txt(c, Vector2(rx - 90.0, r.end.y - 32.0), "%.0f％" % (prog * 100.0), 13, TEXT, 600, HORIZONTAL_ALIGNMENT_RIGHT, 90.0)
	bar(c, Rect2(x, r.end.y - 26.0, r.size.x - 28.0, 10.0), prog, cd_col)
	if casting:
		var left: int = int(sk.get("break_pips", 0))
		var total: int = maxi(left, int(sk.get("shield_break", 0)))
		var label: String = "吟唱 %.1fs" % float(sk.get("cast_rem", 0.0))
		var tw: float = D.ui_font(800).get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var pips_w: float = (float(total) * 27.0 - 5.0) if total > 0 else 0.0
		var sx: float = slot.position.x + slot.size.x * 0.5 - (tw + (pips_w + 10.0 if total > 0 else 0.0)) * 0.5
		txt(c, Vector2(sx, 40.0), label, 16, Color(RED, 0.7 + 0.3 * pulse), 800)
		for k in total:
			var pr: Rect2 = Rect2(sx + tw + 10.0 + k * 27.0, 23.0, 22.0, 17.0)
			if k < left: rr(c, pr, Color(RED, 0.75 + 0.25 * pulse), 4, Color("#fff1f2"), 1)
			else: rr(c, pr, Color(1, 1, 1, 0.04), 4, Color("#64748b"), 1)

# ── 左侧 4 英雄状态卡 ─────────────────────────────────────────────────────────
static func draw_heroes(c: CanvasItem, run: RefCounted, sim: RefCounted, swap_src: int) -> void:
	var hate_row: int = int(sim.get_hate_target().get("row", -1))
	var prep: bool = str(run.phase) == "prep"
	for r in D.ROWS:
		if r >= sim.heroes.size(): break
		var hero: Dictionary = sim.heroes[r]
		var rc: Rect2 = hero_card_rect(r)
		var ox: float = rc.position.x; var oy: float = rc.position.y
		var theme: Color = hero.get("theme_color", CYAN)
		var downed: bool = bool(hero.get("downed", false))
		var sel: bool = int(run.selected_row) == r
		rr(c, rc, CARD, 14, CYAN if sel else EDGE, 3 if sel else 1)
		rr(c, Rect2(ox + 10.0, oy + 12.0, 5.0, rc.size.y - 24.0), theme, 2.5)
		# 行号 / 英雄名 / 独立金币 / 整备期换位按钮
		txt(c, Vector2(ox + 24.0, oy + 32.0), "%d号位" % (r + 1), 12, MUTED, 600)
		txt(c, Vector2(ox + 80.0, oy + 32.0), str(hero.get("name", "")), 19, TEXT, 700)
		txt(c, Vector2(ox + 166.0, oy + 32.0), "%d 金" % int(run.roster[r].get("gold", 0)), 13, GOLD, 600, HORIZONTAL_ALIGNMENT_RIGHT, 64.0)
		if prep:
			var btn: Rect2 = swap_btn_rect(r); var hot_swap: bool = swap_src == r
			rr(c, btn, Color(GOLD, 0.26 if hot_swap else 0.10), 7, GOLD if hot_swap else EDGE, 2 if hot_swap else 1)
			mid(c, btn, "换位", 12, GOLD if hot_swap else MUTED, 700)
		# 职责胶囊 + 右上红色仇恨准星徽章
		pill(c, Vector2(ox + 24.0, oy + 42.0), str(ROLES.get(str(hero.get("role", "")), "职责")), theme)
		if r == hate_row and not downed: pill(c, Vector2(rc.end.x - 14.0 - _pw("◎ 仇恨"), oy + 42.0), "◎ 仇恨", RED)
		# 血条 + 护盾叠条
		var b_rect: Rect2 = Rect2(ox + 24.0, oy + 74.0, rc.size.x - 48.0, 20.0)
		var mx: float = maxf(1.0, float(hero.get("max_hp", 1.0))); var hp: float = float(hero.get("hp", 0.0))
		var hp_k: float = clampf(hp / mx, 0.0, 1.0); var shield: float = float(hero.get("shield", 0.0))
		bar(c, b_rect, hp_k, GREEN if hp_k >= 0.35 else RED)
		if shield > 0.0: rr(c, Rect2(b_rect.position.x + b_rect.size.x * hp_k, b_rect.position.y, b_rect.size.x * minf(shield / mx, 1.0 - hp_k), b_rect.size.y), ICE, 5.0)
		txt(c, Vector2(b_rect.position.x + 10.0, b_rect.position.y + 15.0), "%d / %d" % [int(ceilf(hp)), int(mx)], 12, TEXT, 700)
		if shield > 0.0: txt(c, Vector2(b_rect.end.x - 90.0, b_rect.position.y + 15.0), "盾 %d" % int(shield), 12, BG, 800, HORIZONTAL_ALIGNMENT_RIGHT, 80.0)
		# 状态胶囊：易伤 / 剧毒 / 灼烧 / 再生 / 嘲讽，放不下自动折行
		var states: Array = []
		if int(hero.get("vuln_stacks", 0)) > 0: states.append(["易伤 %d" % int(hero.get("vuln_stacks", 0)), RED])
		if int(hero.get("poison", 0)) > 0: states.append(["剧毒 %d" % int(hero.get("poison", 0)), RED])
		if int(hero.get("burn", 0)) > 0: states.append(["灼烧 %d" % int(hero.get("burn", 0)), GOLD])
		if int(hero.get("regen", 0)) > 0: states.append(["再生 %d" % int(hero.get("regen", 0)), GREEN])
		if float(hero.get("taunt_t", 0.0)) > 0.0: states.append(["嘲讽 %.1fs" % float(hero.get("taunt_t", 0.0)), CYAN])
		var sx: float = ox + 24.0; var sy: float = oy + 102.0
		for s in states:
			if sx + _pw(str(s[0])) > rc.end.x - 12.0 and sx > ox + 24.0: sx = ox + 24.0; sy += 28.0
			sx += pill(c, Vector2(sx, sy), str(s[0]), s[1]) + 4.0
		if downed:
			rr(c, rc, Color(0.16, 0.02, 0.04, 0.74), 14, CYAN if sel else RED.darkened(0.25), 3 if sel else 1)
			mid(c, rc, "已阵亡", 26, RED, 800)

# ── 右侧团队统计栏（内容止于 y=832，848..936 留给倍速按钮）─────────────────────
static func draw_telemetry(c: CanvasItem, sim: RefCounted) -> void:
	rr(c, TELEM_RECT, CARD, 14, EDGE, 1)
	var ox: float = TELEM_RECT.position.x + 16.0
	txt(c, Vector2(ox, TELEM_RECT.position.y + 32.0), "团队实时数据", 18, TEXT, 700)
	var defs: Array = [["总伤害", "dmg_done"], ["治疗量", "heal_done"], ["护盾承伤", "tank_absorbed"], ["联动次数", "link_triggers"]]
	for g in defs.size():
		var key: String = str(defs[g][1]); var top: int = 1
		for hero in sim.heroes: top = maxi(top, int(hero.get(key, 0)))
		txt(c, Vector2(ox, 286.0 + g * 140.0), str(defs[g][0]), 14, TEXT, 700)
		for r in mini(sim.heroes.size(), D.ROWS):
			var hero: Dictionary = sim.heroes[r]
			var v: int = int(hero.get(key, 0)); var cy: float = 312.0 + g * 140.0 + r * 25.0
			bar(c, Rect2(ox, cy - 5.0, 168.0, 10.0), float(v) / float(top), hero.get("theme_color", CYAN), Color(1, 1, 1, 0.06))
			txt(c, Vector2(ox + 176.0, cy + 5.0), str(v), 12, TEXT if v > 0 else MUTED, 600, HORIZONTAL_ALIGNMENT_RIGHT, 88.0)
