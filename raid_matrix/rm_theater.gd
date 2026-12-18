extends Control
## Raid Matrix 顶部 2D 对峙剧场（1244×132，置于 x=0,y=52..184）：左 4 英雄梯队，中弹道/事件横幅，右 首领形象。
## 右上 644×124 已让给 rm_main 的开战按钮/战中 DPS；首领血条与状态已迁移到 BOSS 2×8 左侧信息卡。
## 明亮星塔风（Light Airy Daylight Arena）：纯 _process(dt) + _draw()，零子节点；配色统一取 D.THEME_LIGHT。
const D := preload("res://raid_matrix/rm_data.gd")
const STAGE := Vector2(1244.0, 132.0)
const STAGE_POS := Vector2(0.0, 52.0)
const SKY_H := 96.0
const HERO_X: Array[float] = [560.0, 404.0, 252.0, 104.0]  # 下标 = row，row0 主坦在最右直面首领
const HERO_Y := 56.0
const HERO_SCALE := 0.68
const HERO_BASE_Y := 86.0
const BOSS_POS := Vector2(1010.0, 62.0)
const BOSS_SCALE := 0.94
const BOSS_BASE_Y := 108.0
const BOSS_SHAPES := {"boss_plague_digger": 0, "boss_corrupted_warden": 1, "boss_twin_frostflame": 2, "boss_frostflame_baal": 3, "boss_void_sentinel": 4, "boss_void_weaver": 5, "boss_charred_butcher": 6, "boss_frost_sentry": 7, "boss_void_stalker": 8, "boss_octo_captain": 9, "boss_barnacle_tycoon": 10, "boss_infernal_lord": 11}
const HERO_SHAPES := {"hero_paladin": 0, "hero_berserker": 1, "hero_arcanist": 2, "hero_priest": 3}
# 天空 / 地平线 / 角色描边 / 轻柔地面投影（严禁脏黑阴影）
const SKY_C := Color("#E4F0FC")
const GROUND_C := Color("#D3E4F5")
const HORIZON_C := Color("#AEC7E2")
const INK := Color("#1E293B")
const SHADOW_C := Color(0.15, 0.25, 0.42, 0.20)
const FLOAT_GLOW := Color(1, 1, 1, 0.85)
# 语义色（SHIELD_C / HEAL_C 与 THEME_LIGHT 的 shield / heal 对齐）
const SHIELD_C := Color("#0284C7")
const HEAL_C := Color("#059669")
const CRIT_C := Color("#D97706")
const BURN_C := Color("#EA580C")
const POISON_C := Color("#15803D")
const WARN_C := Color("#EA580C")
const DEATH_C := Color("#E11D48")
const SMALL_MERGE_MULT := 3  # 小额同源飘字按 3 倍时间窗合并

var run: RefCounted = null
var hovered_skill: int = -1
var _t: float = 0.0
var _tex: Dictionary = {}  # 路径 → Texture2D / null
var _orbs: Array[Dictionary] = []
var _floats: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _banners: Array[Dictionary] = []
var _lunge: Dictionary = {}  # "hero:<row>" / "boss" → {"t","dur","dist"}
var _flash: Dictionary = {}  # 同上 → 剩余秒
var _shake_t: float = 0.0
var _shake_dur: float = 0.18
var _seen_run: RefCounted = null
var _first_down_shown: bool = false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = STAGE
	size = STAGE
	position = STAGE_POS
	clip_contents = true

func _ready() -> void:
	position = STAGE_POS
	size = STAGE
	queue_redraw()

func clear_fx() -> void:
	_orbs.clear(); _floats.clear(); _rings.clear(); _banners.clear(); _lunge.clear(); _flash.clear()
	_shake_t = 0.0; hovered_skill = -1; _first_down_shown = false

## 保留空壳：首领技能悬停由下方 2×8 首领技能盘接管，旧调用安全返回 -1。
func hit_boss_skill(_pos: Vector2) -> int:
	return -1

# ── 事件消费 ──────────────────────────────────────────────────────────────────
func consume_events(events: Array) -> void:
	for ev in events:
		if ev is Dictionary: _consume(ev)
	_check_first_down()
	queue_redraw()

func _consume(e: Dictionary) -> void:
	var kind: String = str(e.get("kind", ""))
	if kind == "actor_action":
		var r: int = int(e.get("row", 0))
		_lunge["hero:%d" % r] = {"t": 0.0, "dur": 0.22, "dist": 16.0}
		var act: String = str(e.get("act", "attack"))
		if act == "heal" or act == "shield":
			var c: Color = HEAL_C if act == "heal" else SHIELD_C
			var tr: int = int(e.get("target_row", r))
			if tr == r:
				_rings.append({"pos": Vector2(_hero_x(tr), HERO_BASE_Y), "t": 0.0, "dur": 0.35, "color": c, "r0": 8.0, "r1": 34.0})
			else:
				_orbs.append({"from": _hero_hi(r), "to": _hero_hi(tr), "t": 0.0, "dur": 0.3, "color": c, "size": 7.0})
		else:
			_orbs.append({"from": _hero_hi(r), "to": BOSS_POS + Vector2(-20.0, -16.0), "t": 0.0, "dur": 0.26, "color": SHIELD_C if act == "freeze" else _hero_col(r), "size": 9.0})
	elif kind == "boss_action":
		_lunge["boss"] = {"t": 0.0, "dur": 0.24, "dist": 22.0}
		var rows: Array = [int(e["row"])] if e.has("row") else ([0, 1, 2, 3] if e.get("all", false) else _front_rows())
		for r in rows:
			_orbs.append({"from": BOSS_POS + Vector2(-30.0, -14.0), "to": _hero_hi(int(r)), "t": 0.0, "dur": 0.3, "color": _skill_color(e), "size": 11.0})
	elif kind == "dmg_num" or kind == "heal_num":
		var is_b: bool = kind == "dmg_num" and str(e.get("target", "")) == "boss"
		var row: int = int(e.get("row", 0))
		var key: String = "boss" if is_b else "hero:%d" % row
		var at: Vector2 = (BOSS_POS + Vector2(0.0, -40.0)) if is_b else (_hero_hi(row) + Vector2(0.0, -22.0))
		var val: float = float(e.get("val", e.get("value", 0.0)))
		var dk: String = "heal" if kind == "heal_num" else ("crit" if bool(e.get("crit", false)) else "dmg")
		if int(e.get("shield", 0)) > 0:
			_num_float(at + Vector2(-44, 12), e.shield, "shield", key)
			_rings.append({"pos": Vector2(at.x, HERO_BASE_Y), "t": 0.0, "dur": 0.32, "color": SHIELD_C, "r0": 8.0, "r1": 30.0})
		_flash[key] = 0.12
		_shake_t = 0.0; _shake_dur = 0.18
		if dk == "heal" or dk == "crit": at += Vector2(48, 12)
		_num_float(at, val, dk, key)
		if kind == "heal_num":
			var hh: Dictionary = _hero(row)
			if float(hh.get("max_hp", 0.0)) > 0.0 and val >= float(hh.max_hp) * 0.5:
				_banner("关键救援！%s +%d" % [str(hh.get("name", "")), int(roundf(val))], HEAL_C, HEAL_C.darkened(0.3), 2)
	elif kind == "pip_break" and e.left > 0:
		_banner("破招 · 还需 %d 格" % e.left, _s("gold"), CRIT_C, 3)
	elif kind == "boss_exposed":
		_shake_t = 0.0; _shake_dur = 0.22
		var actor: String = str(e.get("actor", ""))
		var nm: String = str(e.get("name", ""))
		_banner("破招成功！%s%s" % [actor, ("打断「%s」" % nm) if nm != "" else "打断首领施法"], _s("gold"), CRIT_C, 4)
		var sec: float = float(e.get("sec", 0.0))
		var ftxt: String = "破绽 %.1f 秒" % sec
		if sec > 0.0:
			_floats.append({"pos": BOSS_POS + Vector2(0.0, 56.0), "txt": ftxt, "color": CRIT_C, "t": 0.0, "dur": 1.0})
	elif kind == "cleanse" or kind == "dispel":
		var cr: int = int(e.get("row", -1))
		if cr >= 0: _banner("净化 · %s" % str(_hero(cr).get("name", "%d号位" % (cr + 1))), HEAL_C, HEAL_C.darkened(0.3), 2)
	elif kind == "boss_cast": _banner("正在吟唱 · " + str(e.skill), _s("boss_accent"), _s("dmg"), 2)
	elif kind == "taunt": _banner("嘲讽 · %d号位" % (int(e.get("row", 0)) + 1), WARN_C, CRIT_C, 2)
	elif kind == "enrage":
		var st: int = int(e.get("stacks", 0))
		if st <= 0 and run != null and run.sim != null: st = int(run.sim.boss.get("enrage_stacks", 0))
		_banner(("狂暴 ×%d" % st) if st > 0 else "首领狂暴！", CRIT_C, CRIT_C, 2)
	elif kind == "big":
		var bc: Color = e["color"] if e.get("color", null) is Color else _s("gold")
		_banner(str(e.get("text", "")), bc, bc, 3)

func _front_rows() -> Array:
	if run != null and run.sim != null:
		var ht: Dictionary = run.sim.get_hate_target()
		if not ht.is_empty(): return [int(ht.get("row", 0))]
	return [0, 1, 2, 3]

func _num_txt(v: float, kind: String) -> String:
	var s: String = str(int(roundf(v)))
	if kind == "heal": return "+" + s
	if kind == "shield": return "盾−" + s
	return s + "暴击!" if kind == "crit" else s
## 固定时间窗，避免连续伤害不断重置计时或把普通伤害算成暴击；小额同源数字用 3 倍窗口合并。
func _num_float(at: Vector2, val: float, kind: String, target: String) -> void:
	if val <= 0.0: return
	var key := kind + target
	var small: bool = _small_num(val, target)
	for fl in _floats:
		if fl.get("key") != key: continue
		var both: bool = small and bool(fl.get("small", false))
		if float(fl["t"]) < (0.35 * SMALL_MERGE_MULT if both else 0.35):
			fl.value += val
			fl.txt = _num_txt(fl.value, kind)
			return
	_floats.append({"pos": at, "txt": _num_txt(val, kind), "color": _num_col(kind), "t": 0.0, "dur": 1.2 if small else 0.85, "key": key, "value": val, "small": small})

## 小额：不超过目标生命上限的 4％（12～80），用于 3 倍同源数字合并。
func _small_num(val: float, target: String) -> bool:
	if run == null or run.sim == null: return false
	var mx: float = 0.0
	if target == "boss": mx = float(run.sim.boss.get("max_hp", 0.0))
	elif target.begins_with("hero:"): mx = float(_hero(int(target.trim_prefix("hero:"))).get("max_hp", 0.0))
	return val <= clampf(mx * 0.04, 12.0, 80.0)
func _num_col(kind: String) -> Color:
	match kind:
		"crit": return CRIT_C
		"burn": return BURN_C
		"poison": return POISON_C
		"heal": return HEAL_C
		"shield": return SHIELD_C
	return INK

## 横幅按优先级节流：同文去重；高优先级可抢占，同级/低级需等当前横幅显示足够久。
func _banner(text: String, bg: Color, fg: Color, prio: int = 2) -> void:
	if text.is_empty(): return
	if not _banners.is_empty():
		var cur: Dictionary = _banners[0]
		if str(cur.get("text", "")) == text: return
		if float(cur["t"]) < 0.35 + 0.2 * float(int(cur.get("prio", 2))) and prio <= int(cur.get("prio", 2)): return
	_banners = [{"text": text, "bg": bg, "fg": fg, "t": 0.0, "dur": 1.15, "prio": prio}]

func _skill_color(e: Dictionary) -> Color:
	var sid: String = str(e.get("skill_id", str(e.get("skill", ""))))
	var nm: String = sid
	if run != null and run.sim != null:
		for s in run.sim.boss.get("skills", []):
			if str(s.get("id", "")) == sid: nm = str(s.get("name", sid)); break
	return SHIELD_C if nm.contains("霜") or nm.contains("凛冬") or nm.contains("禁锢") or nm.contains("封锁") else _s("boss_accent")

func _hero_x(row: int) -> float: return HERO_X[clampi(row, 0, 3)]
func _hero_hi(row: int) -> Vector2: return Vector2(_hero_x(row), HERO_Y - 20.0)
func _hero(row: int) -> Dictionary:
	if run == null or run.sim == null: return {}
	for h in run.sim.heroes:
		if int(h.get("row", -1)) == row: return h
	return {}
func _hero_col(row: int) -> Color:
	var h: Dictionary = _hero(row)
	for k in ["color", "theme_color"]:
		if h.get(k, null) is Color: return h[k]
	return D.HEROES.get(str(h.get("hero_id", "")), {}).get("theme_color", Color("#4A90E2"))
func _alive(h: Dictionary) -> bool: return bool(h.get("alive", not bool(h.get("downed", false))))

## 首位阵亡关键反馈：优先读 sim.first_down，缺失时回退为“第一名倒地的英雄”。
func _check_first_down() -> void:
	if _first_down_shown or run == null or run.sim == null: return
	var sim: RefCounted = run.sim
	var hero: String = ""
	var fd: Variant = sim.get("first_down")
	if fd is Dictionary: hero = str((fd as Dictionary).get("hero", ""))
	if hero == "":
		for h in sim.heroes:
			if bool(h.get("downed", false)): hero = str(h.get("name", "")); break
	if hero == "": return
	_first_down_shown = true
	var row: int = -1
	for h in sim.heroes:
		if str(h.get("name", "")) == hero: row = int(h.get("row", -1)); break
	_banner("首位阵亡 · " + ("%d号位 " % (row + 1) if row >= 0 else "") + hero, DEATH_C, DEATH_C, 5)

# ── 帧更新 ────────────────────────────────────────────────────────────────────
func _process(dt: float) -> void:
	# rm_main 在 Batch 4 接管该定位前的兜底：始终保持在 52..184 的 1244×132 舞台内，防止旧尺寸裁切。
	if size != STAGE: size = STAGE
	if position != STAGE_POS: position = STAGE_POS
	_t += dt
	if run != null and run != _seen_run:
		_seen_run = run; clear_fx()
	_check_first_down()
	for arr in [_orbs, _floats, _rings, _banners]:
		for k in range(arr.size() - 1, -1, -1):
			arr[k]["t"] = float(arr[k]["t"]) + dt
			if float(arr[k]["t"]) >= float(arr[k]["dur"]): arr.remove_at(k)
	for k in _lunge.keys():
		_lunge[k]["t"] = float(_lunge[k]["t"]) + dt
		if float(_lunge[k]["t"]) >= float(_lunge[k]["dur"]): _lunge.erase(k)
	for k in _flash.keys():
		_flash[k] = float(_flash[k]) - dt
		if float(_flash[k]) <= 0.0: _flash.erase(k)
	if _shake_t > 0.0:
		_shake_t += dt
		if _shake_t >= _shake_dur: _shake_t = 0.0
	queue_redraw()

func _shake_off() -> Vector2:
	if _shake_t <= 0.0: return Vector2.ZERO
	return Vector2(sin(_t * 97.0) * 4.0 * (1.0 - clampf(_shake_t / _shake_dur, 0.0, 1.0)), 0.0)

func _lunge_x(key: String, dir: float) -> float:
	if not _lunge.has(key): return 0.0
	var l: Dictionary = _lunge[key]
	return sin(clampf(float(l["t"]) / float(l["dur"]), 0.0, 1.0) * PI) * dir * float(l["dist"])

# ── 明亮星塔风绘制辅助 ────────────────────────────────────────────────────────
func _s(key: String, fallback: String = "bg") -> Color:
	return D.THEME_LIGHT.get(key, D.THEME_LIGHT.get(fallback, Color.WHITE))
## 圆角矩形（圆角受 w/h 约束，描边为内描边）
func _box(x: float, y: float, w: float, h: float, fill: Color, rad: float, border: Color = Color.TRANSPARENT, bw: float = 0.0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.anti_aliasing = true
	s.corner_detail = 8
	s.set_corner_radius_all(int(roundf(minf(rad, minf(w, h) * 0.5))))
	if bw > 0.0:
		s.set_border_width_all(int(roundf(bw)))
		s.border_color = border
	draw_style_box(s, Rect2(x, y, w, h))
## 文字描边：先画 8 向轮廓再填色，使亮底上的角色与白色双翼清晰立体
func _str_outlined(pos: Vector2, text: String, w_box: float, sz: int, col: Color, ow: float = 2.0) -> void:
	var f: Font = D.ui_font(500)
	for k in 8:
		var a: float = float(k) * PI * 0.25
		draw_string(f, pos + Vector2(cos(a), sin(a)) * ow, text, HORIZONTAL_ALIGNMENT_CENTER, w_box, sz, INK)
	draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_CENTER, w_box, sz, col)
## 折线描边：沿多边形各边画墨蓝轮廓（顶点闭合）
func _stroke(pts: Array, col: Color, w: float) -> void:
	var n: int = pts.size()
	for i in n:
		draw_line(pts[i], pts[(i + 1) % n], col, w)
## 带描边的多边形：填充后沿边描墨蓝轮廓
func _poly(pts: Array, fill: Color, ow: float = 2.2) -> void:
	draw_colored_polygon(PackedVector2Array(pts), fill)
	if ow > 0.0: _stroke(pts, INK, ow)
## 带描边的圆
func _disc(c: Vector2, r: float, fill: Color, ow: float = 2.2) -> void:
	draw_circle(c, r, fill)
	if ow > 0.0: draw_arc(c, r - ow * 0.5, 0.0, TAU, 30, INK, ow)
## 带描边的矩形
func _rect(b: Rect2, fill: Color, ow: float = 2.2) -> void:
	draw_rect(b, fill)
	if ow > 0.0: draw_rect(b, INK, false, ow)
## 带描边的线段（粗线 + 两侧细描边）
func _line(a: Vector2, b: Vector2, col: Color, w: float, ow: float = 1.4) -> void:
	draw_line(a, b, INK, w + ow * 2.0)
	draw_line(a, b, col, w)

# ── 绘制入口 ──────────────────────────────────────────────────────────────────
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, STAGE), SKY_C)
	draw_rect(Rect2(0.0, SKY_H, STAGE.x, STAGE.y - SKY_H), GROUND_C)
	draw_line(Vector2(0.0, SKY_H), Vector2(STAGE.x, SKY_H), HORIZON_C, 2.0)
	if run == null or run.sim == null: return
	var so: Vector2 = _shake_off()
	for r in [3, 2, 1, 0]: _draw_hero(r, so)
	_draw_boss(so)
	_draw_orbs(so); _draw_rings(so)
	_draw_floats(so); _draw_banner()

# ── 4 名英雄梯队（x 104..560，中心 y 56，比例 0.68）────────────────────────────
func _sprite(path: String) -> Texture2D:
	if not _tex.has(path): _tex[path] = (load(path) as Texture2D) if ResourceLoader.exists(path) else null
	return _tex[path]

func _draw_hero(row: int, so: Vector2) -> void:
	var h: Dictionary = _hero(row)
	if h.is_empty(): return
	var alive: bool = _alive(h)
	var cx: float = _hero_x(row) + so.x + _lunge_x("hero:%d" % row, 1.0)
	var bob: float = sin(_t * 2.2 + float(row) * 0.9) * 1.6 if alive else 0.0
	var alpha: float = 1.0 if alive else 0.4
	draw_circle(Vector2(cx, HERO_BASE_Y + 2.0), 20.0, Color(SHADOW_C, SHADOW_C.a * alpha))
	var fl: bool = _flash.has("hero:%d" % row)
	draw_set_transform(Vector2(cx, HERO_Y + bob), 0.32 if not alive else 0.0, Vector2(HERO_SCALE, HERO_SCALE))
	var tex: Texture2D = _sprite("res://assets/sprites/heroes/%s.png" % str(h.get("hero_id", "")))
	if tex != null:
		var hh: float = 92.0 * tex.get_size().y / maxf(1.0, tex.get_size().x)
		# 亮底描边：白色轮廓先画在底层，受击闪白覆盖其上
		draw_texture_rect(tex, Rect2(-48.0, -51.0, 96.0, hh + 4.0), false, Color(INK, 0.9 * alpha))
		draw_texture_rect(tex, Rect2(-46.0, -50.0, 92.0, hh), false, Color(1, 1, 1, alpha))
	else:
		_draw_hero_vec(HERO_SHAPES.get(str(h.get("hero_id", "")), 0), _hero_col(row), alpha, fl)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hero_plate(row, h, cx, alive)

func _draw_hero_vec(shape: int, col: Color, alpha: float, fl: bool) -> void:
	var c: Color = Color(2, 2, 2, alpha) if fl else Color(col.r, col.g, col.b, alpha)
	var lt: Color = Color(0.93, 0.96, 0.99, alpha)
	match shape:
		0:  # 铁壁骑士：蓝甲塔盾 + 羽盔
			_poly([Vector2(-14, -10), Vector2(14, -10), Vector2(14, 26), Vector2(-14, 26)], c)
			_disc(Vector2(0, -22), 11.0, Color(c.r, c.g, c.b, alpha).lightened(0.25))
			_poly([Vector2(-16, -34), Vector2(16, -34), Vector2(16, -28), Vector2(-16, -28)], Color(INK, alpha), 0.0)
			_poly([Vector2(-2, -34), Vector2(6, -52), Vector2(12, -34)], lt, 1.8)
			_poly([Vector2(12, -28), Vector2(36, -28), Vector2(36, 16), Vector2(12, 16)], lt, 2.2)
			_poly([Vector2(16, -22), Vector2(32, -22), Vector2(32, 10), Vector2(16, 10)], Color(c.r, c.g, c.b, alpha).darkened(0.15), 1.6)
		1:  # 狂战先锋：红甲双战斧
			_poly([Vector2(-14, -10), Vector2(14, -10), Vector2(14, 26), Vector2(-14, 26)], c.darkened(0.1))
			_disc(Vector2(0, -23), 11.0, Color(0.93, 0.78, 0.66, alpha))
			_poly([Vector2(-14, -31), Vector2(14, -31), Vector2(14, -25), Vector2(-14, -25)], Color(0.3, 0.14, 0.1, alpha), 1.8)
			for sx in [-1.0, 1.0]:
				_line(Vector2(sx * 16, -26), Vector2(sx * 28, 26), Color(0.6, 0.45, 0.3, alpha), 4.0)
				_poly([Vector2(sx * 20, -34), Vector2(sx * 44, -22), Vector2(sx * 28, -6)], lt, 2.0)
		2:  # 星火秘术师：紫袍星环法杖
			_poly([Vector2(-20, 26), Vector2(0, -16), Vector2(20, 26)], c)
			_disc(Vector2(0, -23), 11.0, Color(0.86, 0.8, 0.94, alpha))
			_line(Vector2(22, -40), Vector2(26, 28), Color(0.55, 0.42, 0.3, alpha), 4.0)
			draw_arc(Vector2(22, -46), 10.0, _t * 2.0, _t * 2.0 + TAU, 18, INK, 4.0)
			draw_arc(Vector2(22, -46), 10.0, _t * 2.0, _t * 2.0 + TAU, 18, Color("#9B59B6"), 2.4)
			_disc(Vector2(22, -46), 4.0, Color("#F3E8FF"), 1.6)
		_:  # 圣泉牧师：圣光双翼（白色 + 墨蓝描边）+ 金环
			for sx in [-1.0, 1.0]:
				var wing: Array = [Vector2(sx * 10, -6), Vector2(sx * 44, -30), Vector2(sx * 34, 4), Vector2(sx * 14, 8)]
				_poly(wing, Color(1.0, 0.98, 0.9, 0.92 * alpha), 2.2)
			_poly([Vector2(-14, 26), Vector2(0, -12), Vector2(14, 26)], Color(2, 2, 2, alpha) if fl else Color(0.95, 0.97, 0.94, alpha))
			_disc(Vector2(0, -20), 11.0, Color(0.95, 0.82, 0.7, alpha))
			draw_arc(Vector2(0, -38), 9.0, 0.0, TAU, 24, INK, 4.0)
			draw_arc(Vector2(0, -38), 9.0, 0.0, TAU, 24, CRIT_C, 2.6)

func _draw_hero_plate(row: int, h: Dictionary, cx: float, alive: bool) -> void:
	# 名牌 / 血盾条 / 状态文字放大后排在 y 90..128（名字 102 / 血条 104..109 / 盾条 110..114 / 状态 126），落在 0..132 内
	draw_string(D.ui_font(700), Vector2(cx - 66.0, 102.0), "%d号位 %s" % [row + 1, str(h.get("name", ""))], HORIZONTAL_ALIGNMENT_CENTER, 132.0, 13, _s("text") if alive else _s("muted"))
	var mx: float = maxf(1.0, float(h.get("max_hp", 1.0)))
	var hp: float = clampf(float(h.get("hp", 0.0)) / mx, 0.0, 1.0)
	var sh: float = clampf(float(h.get("shield", 0.0)) / mx, 0.0, 1.0)
	var bx: float = cx - 56.0
	_box(bx, 104.0, 112.0, 5.0, _s("border"), 2.5, _s("border_strong"), 1.0)
	if hp > 0.0: _box(bx, 104.0, maxf(6.0, 112.0 * hp), 5.0, HEAL_C if hp > 0.35 else WARN_C, 2.5)
	_box(bx, 110.0, 112.0, 4.0, _s("border"), 2.0, _s("border_strong"), 1.0)
	if sh > 0.0: _box(bx, 110.0, maxf(5.0, 112.0 * sh), 4.0, SHIELD_C, 2.0)
	var tags: Array[String] = []
	for pair in [["vuln_stacks", "易伤"], ["poison", "毒"], ["burn", "烧"], ["regen", "再生"]]:
		if int(h.get(pair[0], 0)) > 0: tags.append(pair[1])
	if not tags.is_empty():
		_str_outlined(Vector2(cx - 56.0, 126.0), " ".join(tags), 112.0, 11, CRIT_C, 1.2)
	var ht: Dictionary = run.sim.get_hate_target()
	if alive and int(ht.get("row", -1)) == row:
		# 头顶仇恨准星置于 y=16 绝不裁切
		var pulse: float = 0.5 + 0.5 * sin(_t * 6.0)
		var c: Vector2 = Vector2(cx, 16.0)
		var rc: Color = Color(0.88, 0.11, 0.28, 0.55 + 0.45 * pulse)
		draw_arc(c, 8.0 + pulse * 2.0, 0.0, TAU, 20, rc, 2.2)
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * 7.0, c + d * (13.0 + pulse * 2.0), rc, 2.2)
		if float(h.get("taunt_t", 0.0)) > 0.0:
			_str_outlined(Vector2(cx - 30.0, 34.0), "嘲讽", 60.0, 11, WARN_C, 1.4)

# ── 首领形象（x 1010, y 62，比例 0.94）─────────────────────────────────────────
func _draw_boss(so: Vector2) -> void:
	var b: Dictionary = run.sim.boss
	var p: Vector2 = BOSS_POS + so + Vector2(_lunge_x("boss", -1.0), 0.0)
	var casting: bool = b.get("skills", []).any(func(s: Dictionary) -> bool: return bool(s.get("casting", false)))
	var fl: bool = _flash.has("boss")
	draw_circle(Vector2(p.x, BOSS_BASE_Y), 44.0, SHADOW_C)
	if casting:
		var pr: float = 0.0
		for s in b.get("skills", []):
			if bool(s.get("casting", false)): pr = maxf(pr, 1.0 - float(s.get("cast_rem", 0.0)) / maxf(0.01, float(s.get("cast_time", 1.0))))
		draw_arc(Vector2(p.x, p.y + 8.0), 38.0 + 18.0 * clampf(pr, 0.0, 1.0), 0.0, TAU, 40, Color(0.88, 0.11, 0.28, 0.85), 4.0)
		draw_circle(p, 38.0, Color(0.88, 0.11, 0.28, 0.08 + 0.05 * sin(_t * 30.0)))
	draw_set_transform(p + Vector2(sin(_t * 40.0) * 1.5 if casting else 0.0, 0.0), 0.0, Vector2(BOSS_SCALE, BOSS_SCALE))
	var tex: Texture2D = _sprite("res://assets/sprites/bosses/%s.png" % str(b.get("id", "")))
	if tex != null:
		var th: float = 96.0 * tex.get_size().y / maxf(1.0, tex.get_size().x)
		draw_texture_rect(tex, Rect2(-50.0, -50.0, 100.0, th + 4.0), false, Color(INK, 0.85))
		draw_texture_rect(tex, Rect2(-48.0, -48.0, 96.0, th), false, Color(1, 1, 1))
	else:
		_draw_boss_vec(BOSS_SHAPES.get(str(b.get("id", "")), 0), fl)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if float(b.get("exposed_t", 0.0)) > 0.0:  # 头顶晕眩星环 y=18，绝不裁切
		var sy: float = 18.0
		for i in 3:
			var a: float = _t * 3.0 + float(i) * TAU / 3.0
			_disc(Vector2(p.x + cos(a) * 16.0, sy + sin(a) * 4.0), 3.2, CRIT_C, 1.2)
		draw_arc(Vector2(p.x, sy), 16.0, 0.0, TAU, 24, Color(0.85, 0.47, 0.02, 0.55), 2.0)

func _draw_boss_vec(shape: int, fl: bool) -> void:
	var dim: float = 1.45 if fl else 1.0
	var poly := func(pts: Array, cc: Color) -> void: _poly(pts, cc)
	match shape:
		0:  # 疫病掘墓者：兜帽 + 铁铲
			poly.call([Vector2(-30, 36), Vector2(0, -44), Vector2(30, 36)], Color(0.42, 0.46, 0.56) * dim)
			_disc(Vector2(0, -6), 12.0, Color(0.14, 0.16, 0.22))
			_disc(Vector2(-4, -7), 2.5, Color("#A3E635"), 0.0); _disc(Vector2(4, -7), 2.5, Color("#A3E635"), 0.0)
			_line(Vector2(30, -42), Vector2(44, 40), Color(0.66, 0.72, 0.8), 4.0)
			poly.call([Vector2(36, 36), Vector2(56, 30), Vector2(54, 52), Vector2(38, 54)], Color(0.52, 0.6, 0.72) * dim)
		1:  # 腐化看守者：毒刺甲壳
			poly.call([Vector2(-44, 28), Vector2(-30, -12), Vector2(0, -32), Vector2(30, -12), Vector2(44, 28)], Color(0.42, 0.2, 0.52) * dim)
			for i in 5:
				var x: float = -32.0 + float(i) * 16.0
				poly.call([Vector2(x - 6, -8), Vector2(x, -40 - absf(x) * 0.25), Vector2(x + 6, -8)], Color("#84CC16") * dim)
			_disc(Vector2(0, 4), 13.0, Color("#22C55E")); _disc(Vector2(0, 4), 5.0, Color(0.14, 0.16, 0.22), 1.0)
		2:  # 双生寒焰卫士：冰火双角
			_disc(Vector2(0, 2), 28.0, Color(0.22, 0.26, 0.36) * dim)
			poly.call([Vector2(-22, -14), Vector2(-54, -46), Vector2(-8, -28)], Color("#38BDF8"))
			poly.call([Vector2(22, -14), Vector2(54, -46), Vector2(8, -28)], Color("#F97316"))
			_disc(Vector2(-10, -2), 5.0, Color("#7DD3FC"), 0.0); _disc(Vector2(10, -2), 5.0, Color("#FDBA74"), 0.0)
		3:  # 熔霜巨像·巴尔：熔霜双色重装
			_rect(Rect2(-42, -24, 44, 58), Color("#1E3A5F") * dim)
			_rect(Rect2(-10, -30, 48, 64), Color("#9A4A1C") * dim)
			poly.call([Vector2(-36, -24), Vector2(-20, -50), Vector2(-8, -24)], Color("#7DD3FC"))
			poly.call([Vector2(4, -30), Vector2(22, -54), Vector2(34, -30)], Color("#FDBA74"))
			_rect(Rect2(-30, -8, 52, 8), Color(0.36, 0.44, 0.56), 1.8)
			_rect(Rect2(-28, 22, 56, 10), Color(0.72, 0.78, 0.86), 1.8)
		4:  # 虚空守门者：独眼方碑
			_rect(Rect2(-28, -46, 56, 88), Color(0.26, 0.18, 0.5) * dim, 2.4)
			_rect(Rect2(-28, -46, 56, 88), Color("#7C3AED"), 0.0)
			_rect(Rect2(-25, -43, 50, 82), Color(0.26, 0.18, 0.5) * dim, 0.0)
			_disc(Vector2(0, -8), 15.0, Color("#A78BFA"))
			_disc(Vector2(sin(_t * 2.0) * 4.0, -8), 5.0, Color(0.05, 0.02, 0.12), 0.0)
		5:  # 虚空织网者·萨拉：六足蛛形
			for i in 6:
				var sx: float = -1.0 if i < 3 else 1.0
				var k: float = float(i % 3) - 1.0
				_line(Vector2(sx * 8.0, 8.0 + k * 8.0), Vector2(sx * 44.0, -12.0 + k * 24.0), Color("#A78BFA") * dim, 3.0)
			_disc(Vector2(0, 10), 20.0, Color(0.3, 0.16, 0.52) * dim); _disc(Vector2(0, -16), 12.0, Color(0.42, 0.22, 0.64) * dim)
			for i in 3: _disc(Vector2(-8 + float(i) * 8.0, -16), 2.5, Color("#E879F9"), 0.0)
		6:  # 焦骨屠夫：粗壮焦红身躯 + 弯月骨刀 + 橙焰双角
			poly.call([Vector2(-34, 36), Vector2(-30, -6), Vector2(-16, -26), Vector2(16, -26), Vector2(30, -6), Vector2(34, 36)], Color("#7F1D1D") * dim)
			poly.call([Vector2(-18, -22), Vector2(0, -54), Vector2(18, -22)], Color("#DC2626") * dim)
			for sx in [-1.0, 1.0]:
				poly.call([Vector2(sx * 14, -30), Vector2(sx * 34, -62), Vector2(sx * 22, -26)], Color("#FB923C"))
			_disc(Vector2(0, -8), 12.0, Color("#1C1917"))
			_disc(Vector2(-4, -9), 2.8, Color("#FDBA74"), 0.0); _disc(Vector2(4, -9), 2.8, Color("#FDBA74"), 0.0)
			_line(Vector2(38, -34), Vector2(44, 38), Color("#E7E5E4"), 5.0)
			draw_arc(Vector2(22, -10), 26.0, -1.1, 1.1, 18, INK, 11.0)
			draw_arc(Vector2(22, -10), 26.0, -1.1, 1.1, 18, Color("#F5F5F4") * dim, 7.0)
		7:  # 霜刃巡卫：冰蓝重甲卫士 + 高耸晶冰长枪 + 发光青色护目镜
			poly.call([Vector2(-30, 36), Vector2(-34, -4), Vector2(-24, -30), Vector2(24, -30), Vector2(34, -4), Vector2(30, 36)], Color("#1E3A8A") * dim)
			poly.call([Vector2(-20, -20), Vector2(-20, 22), Vector2(-34, 16), Vector2(-34, -10)], Color("#60A5FA") * dim)
			poly.call([Vector2(20, -20), Vector2(20, 22), Vector2(34, 16), Vector2(34, -10)], Color("#60A5FA") * dim)
			_rect(Rect2(-16, -40, 32, 24), Color("#93C5FD") * dim, 2.2)
			_rect(Rect2(-14, -30, 28, 8), Color("#0E7490"), 1.6)
			_rect(Rect2(-11, -27, 22, 3), Color("#22D3EE"), 0.0)
			_line(Vector2(44, -66), Vector2(44, 44), Color("#BAE6FD"), 5.0)
			poly.call([Vector2(36, -66), Vector2(44, -90), Vector2(52, -66), Vector2(44, -58)], Color("#38BDF8"))
			_poly([Vector2(38, -62), Vector2(44, -76), Vector2(50, -62), Vector2(44, -54)], Color("#E0F2FE"), 0.0)
		8:  # 虚空掠食者：紫黑虚空猎犬剪影 + 锯齿背刺 + 三只洋红光眼
			poly.call([Vector2(-16, 30), Vector2(-8, -8), Vector2(18, -22), Vector2(44, -12), Vector2(56, 2), Vector2(44, 10), Vector2(20, 10), Vector2(12, 34), Vector2(2, 34), Vector2(4, 12), Vector2(-8, 32)], Color("#1E1B4B") * dim)
			for i in 5:
				var bx: float = -8.0 + float(i) * 9.0
				poly.call([Vector2(bx - 5, -14 - i * 3), Vector2(bx, -40 - i * 3), Vector2(bx + 5, -16 - i * 3)], Color("#7C3AED") * dim)
			poly.call([Vector2(50, -2), Vector2(70, 6), Vector2(52, 14)], Color("#1E1B4B") * dim)
			_disc(Vector2(40, -10), 3.2, Color("#F472B6"), 0.0); _disc(Vector2(48, -6), 2.6, Color("#F472B6"), 0.0); _disc(Vector2(40, 2), 2.6, Color("#E879F9"), 0.0)
			_line(Vector2(-4, 32), Vector2(-14, 44), Color("#3B0764"), 4.0); _line(Vector2(8, 34), Vector2(16, 45), Color("#3B0764"), 4.0)
		9:  # 狂刃船长·达维：章鱼舵手 + 三角海盗帽 + 交叉弯刃
			for i in 6:
				var a9: float = -1.15 + float(i) * 0.46
				_line(Vector2(0, 24), Vector2(sin(a9) * 42.0, 34.0 + cos(a9) * 14.0), Color(0.45, 0.20, 0.44) * dim, 4.0)
			_disc(Vector2(0, 0), 30.0, Color(0.52, 0.24, 0.52) * dim)
			poly.call([Vector2(-48, -22), Vector2(-18, -46), Vector2(0, -32), Vector2(18, -46), Vector2(48, -22), Vector2(0, -14)], Color(0.10, 0.12, 0.20) * dim)
			_poly([Vector2(-30, -25), Vector2(0, -18), Vector2(30, -25), Vector2(0, -21)], Color("#F59E0B") * dim, 0.0)
			_disc(Vector2(-10, 0), 5.0, Color("#E2E8F0"), 0.0); _disc(Vector2(10, 0), 5.0, Color("#E2E8F0"), 0.0)
			_disc(Vector2(-10, 0), 2.0, Color(0.1, 0.1, 0.16), 0.0); _disc(Vector2(10, 0), 2.0, Color(0.1, 0.1, 0.16), 0.0)
			for sx in [-1.0, 1.0]:
				_line(Vector2(sx * 30.0, 16.0), Vector2(sx * 56.0, -34.0), Color("#E2E8F0") * dim, 5.0)
				draw_arc(Vector2(sx * 50.0, -34.0), 14.0, 0.0, PI * 1.1, 12, Color("#FDE68A") * dim, 4.0)
		10:  # 深渊甲壳·藤壶领主：厚重甲壳 + 藤壶簇 + 一对巨钳
			_disc(Vector2(0, 8), 38.0, Color(0.42, 0.22, 0.5) * dim)
			draw_arc(Vector2(0, 8), 38.0, PI, TAU, 24, INK, 4.0)
			for i in 5:
				var bx: float = -26.0 + float(i) * 13.0
				_disc(Vector2(bx, -8.0 - sin(float(i)) * 6.0), 6.0, Color("#C4B5FD") * dim, 1.8)
			for sx in [-1.0, 1.0]:
				poly.call([Vector2(sx * 30.0, -2.0), Vector2(sx * 52.0, -26.0), Vector2(sx * 66.0, -16.0), Vector2(sx * 56.0, 4.0), Vector2(sx * 40.0, 12.0)], Color("#7C3AED") * dim)
				_line(Vector2(sx * 52.0, -26.0), Vector2(sx * 62.0, -34.0), INK, 2.4)
			_disc(Vector2(-12, 10), 5.0, Color("#FBBF24"), 0.0); _disc(Vector2(12, 10), 5.0, Color("#FBBF24"), 0.0)
			_poly([Vector2(-14, 24), Vector2(0, 34), Vector2(14, 24), Vector2(0, 28)], Color("#1E1B4B") * dim, 0.0)
		11:  # 炼狱炎魔·阿兹：熔岩双角 + 炎翼 + 燃烧巨躯
			for sx in [-1.0, 1.0]:
				poly.call([Vector2(sx * 18.0, 2.0), Vector2(sx * 60.0, -40.0), Vector2(sx * 52.0, 4.0), Vector2(sx * 70.0, 24.0), Vector2(sx * 30.0, 32.0)], Color("#F97316") * dim)
				poly.call([Vector2(sx * 14.0, -20.0), Vector2(sx * 30.0, -66.0), Vector2(sx * 36.0, -24.0)], Color("#7F1D1D") * dim)
			poly.call([Vector2(-26, 44), Vector2(-32, 0), Vector2(-18, -24), Vector2(18, -24), Vector2(32, 0), Vector2(26, 44)], Color("#991B1B") * dim)
			poly.call([Vector2(-16, -18), Vector2(0, -48), Vector2(16, -18)], Color("#DC2626") * dim)
			_disc(Vector2(-9, -4), 4.5, Color("#FDE047"), 0.0); _disc(Vector2(9, -4), 4.5, Color("#FDE047"), 0.0)
			_poly([Vector2(-10, 12), Vector2(0, 22), Vector2(10, 12), Vector2(0, 16)], Color("#1C1917") * dim, 0.0)
			_line(Vector2(-30, 46), Vector2(-44, 20), Color("#F97316") * dim, 4.0)
			_line(Vector2(30, 46), Vector2(44, 20), Color("#F97316") * dim, 4.0)
		_:
			_disc(Vector2(0, 0), 32.0, Color(0.36, 0.44, 0.56) * dim); _disc(Vector2(0, -4), 12.0, Color(0.14, 0.16, 0.22))
			_disc(Vector2(-6, -6), 3.0, Color("#F87171"), 0.0); _disc(Vector2(6, -6), 3.0, Color("#F87171"), 0.0)

# ── 特效层（旧右上首领信息卡已整体迁移至 rm_draw 的 BOSS 2×8 左侧 600×252 卡片）──────
func _draw_orbs(so: Vector2) -> void:
	for o in _orbs:
		var k: float = clampf(float(o["t"]) / float(o["dur"]), 0.0, 1.0)
		var p: Vector2 = (o["from"] as Vector2).lerp(o["to"], k) + so + Vector2(0.0, -sin(k * PI) * 14.0)
		var c: Color = o["color"]
		draw_circle(p, float(o["size"]) + 5.0, Color(c.r, c.g, c.b, 0.25))
		draw_circle(p, float(o["size"]) * 0.7, c)

func _draw_rings(so: Vector2) -> void:
	for rg in _rings:
		var k: float = clampf(float(rg["t"]) / float(rg["dur"]), 0.0, 1.0)
		var c: Color = rg["color"]
		draw_arc((rg["pos"] as Vector2) + so, lerpf(float(rg["r0"]), float(rg["r1"]), k), 0.0, TAU, 24, Color(c.r, c.g, c.b, 1.0 - k), 2.5)

func _draw_floats(so: Vector2) -> void:
	var f: Font = D.ui_font(700)
	for fl in _floats:
		var k: float = clampf(float(fl["t"]) / float(fl["dur"]), 0.0, 1.0)
		var txt: String = str(fl["txt"])
		var p: Vector2 = (fl["pos"] as Vector2) + so + Vector2(0.0, -30.0 * k)
		p.y = maxf(20.0, p.y)
		var c: Color = fl["color"]
		var sz: int = 26 if txt.ends_with("!") else 19
		var a: float = 1.0 - k * k
		for k2 in 8:
			var ang: float = float(k2) * PI * 0.25
			draw_string(f, p + Vector2(-60.0, 1.0) + Vector2(cos(ang), sin(ang)), txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, sz, Color(FLOAT_GLOW, FLOAT_GLOW.a * a))
		draw_string(f, p + Vector2(-60.0, 0.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, sz, Color(c.r, c.g, c.b, a))

## 事件横幅：居中于 600..940 的中间带（不压住 560 处英雄与 963+ 的首领），字号随文本长度自适应。
func _draw_banner() -> void:
	if _banners.is_empty(): return
	var bn: Dictionary = _banners[0]
	var k: float = clampf(float(bn["t"]) / float(bn["dur"]), 0.0, 1.0)
	var a: float = clampf(minf(k * 8.0, (1.0 - k) * 5.0), 0.0, 1.0)
	var bg: Color = bn["bg"]
	var fg: Color = bn["fg"]
	var txt_s: String = str(bn["text"])
	var w: float = 340.0
	var fs: int = 24
	while fs > 15 and D.ui_font(700).get_string_size(txt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - 36.0:
		fs -= 1
	var r: Rect2 = Rect2(770.0 - w * 0.5, 28.0, w, 50.0)
	_box(r.position.x, r.position.y, w, r.size.y, Color(_s("surface"), a), 25.0, Color(bg, 0.9 * a), 2.5)
	draw_string(D.ui_font(700), Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.36), txt_s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color(fg, a))
