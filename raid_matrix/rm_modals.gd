extends ColorRect
## Raid Matrix 全屏界面：全屏主界面（标题屏 + 内嵌局域网房间）/ 设置 / 复盘 / 通关结算 / 跨行互赠确认。
const D := preload("res://raid_matrix/rm_data.gd")
const E := preload("res://raid_matrix/rm_effects.gd")
signal action_done
signal restart_requested
signal solo_chosen(full_control: bool, picked_row: int)
signal difficulty_chosen(mode: int)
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

# ── 主界面色板：象牙纸底 + 蓝墨线 + 战斗卡面语义色 ────────────────────────────
const PAPER := Color("#FBF8F1"); const PAPER_BLUE := Color("#F1F6FC")
const BLUE := Color("#215FAE"); const BLUE_DEEP := Color("#173F7A"); const BLUE_INK := Color("#2B5C9E"); const BLUE_SOFT := Color("#EAF3FD")
const INK_SOFT := Color("#3D5A80"); const INK_FAINT := Color("#8093AB")
const GOLD_PAPER := Color("#FFF8E8")
const R := preload("res://raid_matrix/rm_draw.gd")
# 主视觉 4×8 矩阵里的技能图标（复用战斗道具图标）：[id, row, col, 语义色]
const ART_TILES: Array = [
	["item_sunder_halberd", 0, 2, GOLD_PRESS], ["item_hex_prism", 0, 5, VIOLET],
	["item_frost_bolt", 1, 3, CYAN], ["item_life_spring", 1, 7, Color("#059669")],
	["item_core_frost_aegis", 2, 0, BLUE], ["item_core_cleave_axe", 2, 4, RED], ["item_dawn_choir", 2, 6, GOLD_PRESS],
	["item_core_pyro_staff", 3, 2, VIOLET], ["item_whirlwind_blade", 3, 5, RED], ["item_core_holy_prayer", 3, 7, Color("#059669")],
]

## 主界面底图：象牙纸、蓝墨坐标格、四职色标与叠卡投影。纯 _draw，零素材。
class _TitleBg extends Control:
	var deck: Rect2 = Rect2(768, 56, 1068, 960)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1920, 1080), PAPER)
		for i in 5:
			draw_circle(Vector2(1830, 90), 420.0 + i * 84.0, Color(BLUE, 0.012 + 0.007 * float(4 - i)))
		for i in 4:
			draw_circle(Vector2(-30, 1120), 360.0 + i * 96.0, Color(GOLD_PRESS, 0.018))
		for x in range(0, 1921, 48):
			draw_line(Vector2(x, 0), Vector2(x, 1080), Color(BLUE_INK, 0.04), 1.0)
		for y in range(0, 1081, 48):
			draw_line(Vector2(0, y), Vector2(1920, y), Color(BLUE_INK, 0.04), 1.0)
		# 右侧主视觉 / 局域网页背后的叠卡
		R.rr(self, Rect2(deck.position + Vector2(18, -14), deck.size), Color(BLUE_DEEP, 0.06), 28)
		R.rr(self, Rect2(deck.position + Vector2(10, -7), deck.size), PAPER_BLUE, 28, EDGE, 1)
		# 品牌标：2×2 四职色块 + 标题下四色短线
		var cols: Array[Color] = []
		for r in D.ROWS:
			cols.append(Color(D.HEROES[D.HERO_ORDER[r]].get("theme_color", GOLD)))
		for i in 4:
			R.rr(self, Rect2(84 + (i % 2) * 17, 60 + int(i / 2.0) * 17, 13, 13), cols[i], 4)
			R.rr(self, Rect2(84 + i * 42, 288, 34, 5), cols[i], 2.5)
		draw_line(Vector2(260, 290.5), Vector2(716, 290.5), Color(BLUE_INK, 0.2), 1.0)

## 主界面职业卡：整卡可点，图标 / 名字 / 核心 / 主控态全部自绘。
class _TitleHeroCard extends Button:
	var index: int = 0
	var hero_title: String = ""
	var role_text: String = ""
	var core_title: String = ""
	var tint: Color = CYAN
	var pic: Texture2D = null
	var picked: bool = false
	var _hover: bool = false

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		flat = true
		for key: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(key, StyleBoxEmpty.new())
		mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
		mouse_exited.connect(func() -> void: _hover = false; queue_redraw())
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var lit: bool = _hover or picked
		if lit:
			R.rr(self, Rect2(1, 5, w - 2, h - 5), Color(0.10, 0.20, 0.36, 0.10 if picked else 0.06), 16)
		R.rr(self, Rect2(0, 0, w, h - (3.0 if lit else 0.0)), GOLD_PAPER if picked else CARD, 14, GOLD_PRESS if picked else (BLUE if _hover else EDGE), 2 if picked else 1)
		R.rr(self, Rect2(10, 14, 4, h - 34), tint, 2)
		R.txt(self, Vector2(22, 30), "%d号位" % (index + 1), 12, MUTED, 700)
		var rw: float = D.ui_font(800).get_string_size(role_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
		R.rr(self, Rect2(w - 10 - rw, 15, rw, 21), Color(tint, 0.14), 10, Color(tint, 0.4), 1)
		R.mid(self, Rect2(w - 10 - rw, 15, rw, 21), role_text, 12, tint.darkened(0.28), 800)
		draw_circle(Vector2(w * 0.5, 85.0), 41.0, Color(tint, 0.12))
		draw_arc(Vector2(w * 0.5, 85.0), 41.0, 0.0, TAU, 40, Color(tint, 0.42), 1.5, true)
		if pic != null:
			draw_texture_rect(pic, Rect2(w * 0.5 - 35, 50, 70, 70), false)
		R.mid(self, Rect2(0, 133, w, 26), hero_title, 19, TEXT, 900)
		R.mid(self, Rect2(0, 160, w, 20), core_title, 13, MUTED, 500)
		R.rr(self, Rect2(12, 184, w - 24, 25), GOLD_PRESS if picked else Color(BLUE, 0.07), 8, GOLD_PRESS if picked else Color(BLUE, 0.32), 1)
		R.mid(self, Rect2(12, 184, w - 24, 25), "已选主控" if picked else "选为主控", 14, CARD if picked else BLUE, 800)

## 主界面「开始冒险」主按钮：蓝墨实底、圆形箭头徽、标题 + 副标题。
class _TitleCta extends Button:
	var sub: String = "主控英雄 + 3 AI"
	var _hover: bool = false
	var _down: bool = false

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		flat = true
		for key: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(key, StyleBoxEmpty.new())
		mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
		mouse_exited.connect(func() -> void: _hover = false; _down = false; queue_redraw())
		button_down.connect(func() -> void: _down = true; queue_redraw())
		button_up.connect(func() -> void: _down = false; queue_redraw())

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y - 5.0
		var cy: float = h * 0.5
		var top: Color = BLUE_DEEP if _down else (Color("#2A6BC4") if _hover else BLUE)
		R.rr(self, Rect2(0, 5, w, h), Color(0.09, 0.19, 0.35, 0.16), 19)
		R.rr(self, Rect2(0, 0, w, h), top, 19, BLUE_DEEP, 1)
		R.rr(self, Rect2(8, 7, w - 16, 22), Color(1, 1, 1, 0.07), 11)
		draw_circle(Vector2(48, cy), 21, Color(1, 1, 1, 0.16))
		draw_colored_polygon(PackedVector2Array([Vector2(42, cy - 10), Vector2(58, cy), Vector2(42, cy + 10)]), Color.WHITE)
		R.txt(self, Vector2(86, cy + 11), "开始冒险", 30, Color.WHITE, 900)
		draw_line(Vector2(254, 22), Vector2(254, h - 22), Color(1, 1, 1, 0.28), 1.5)
		R.txt(self, Vector2(274, cy + 6), sub, 18, Color(1, 1, 1, 0.95), 700)
		draw_polyline(PackedVector2Array([Vector2(w - 54, cy - 11), Vector2(w - 42, cy), Vector2(w - 54, cy + 11)]), Color(1, 1, 1, 0.9), 3.0, true)

## 主视觉：4×8 矩阵 + 霜壁骑士 + 红方首领眼冠 + 四职徽章，全部矢量自绘。
class _TitleArt extends Control:
	var picked: int = 0
	var themes: Array[Color] = []
	var roles: Array[String] = []
	var icons: Array[Texture2D] = []
	var tiles: Dictionary = {}
	const DW := 1068.0
	const DH := 960.0
	const INK := Color("#17314F")
	const STEEL := Color("#DCE9F8")
	const STEEL_D := Color("#A7C2E2")
	const ARMOR := Color("#2F65B3")
	const ARMOR_D := Color("#1E4684")
	const ARMOR_L := Color("#6DA0E2")
	const GOLD_C := Color("#E2A63C")
	const GOLD_L := Color("#F7D38A")
	const CAPE := Color("#27549A")
	const CAPE_L := Color("#3568B8")
	const GLOW := Color("#63C7F5")

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var s: float = minf(size.x / DW, size.y / DH)
		var origin: Vector2 = (size - Vector2(DW, DH) * s) * 0.5
		draw_set_transform(origin, 0.0, Vector2(s, s))
		R.rr(self, Rect2(8, 12, DW - 16, DH - 16), Color(0.10, 0.20, 0.34, 0.05), 30)
		R.rr(self, Rect2(3, 6, DW - 6, DH - 8), Color(0.10, 0.20, 0.34, 0.06), 29)
		R.rr(self, Rect2(0, 0, DW, DH), CARD, 28, EDGE, 1)
		_team_tag(Vector2(40, 32), "蓝方", "远征小队", BLUE, false)
		_team_tag(Vector2(DW - 40, 32), "红方", "团本首领", RED, true)
		# 蓝色光晕 + 刻度环
		var hc: Vector2 = Vector2(560, 505)
		draw_circle(hc, 240, Color(BLUE_SOFT, 0.9))
		draw_arc(hc, 240, 0, TAU, 96, Color(BLUE, 0.22), 2.0, true)
		draw_arc(hc, 212, -2.6, -1.15, 40, Color(BLUE, 0.32), 4.0, true)
		draw_arc(hc, 212, 0.35, 1.9, 40, Color(BLUE, 0.32), 4.0, true)
		draw_arc(hc, 156, 0, TAU, 72, Color(BLUE, 0.1), 1.5, true)
		for i in 24:
			if i % 3 == 0:
				var a: float = TAU * float(i) / 24.0
				draw_line(hc + Vector2(cos(a), sin(a)) * 229.0, hc + Vector2(cos(a), sin(a)) * 247.0, Color(BLUE, 0.25), 2.0, true)
		for i in 4:
			draw_line(Vector2(150, 168 + i * 136), hc, Color(BLUE, 0.13), 2.0, true)
		# 4×8 矩阵与技能图标
		var mx: float = 35.0
		var my: float = 646.0
		for r in 4:
			for c in 8:
				R.rr(self, Rect2(mx + c * 126.0, my + r * 70.0, 116.0, 62.0), Color("#FBFDFF") if (r + c) % 2 == 0 else Color("#F5F9FE"), 11, Color(EDGE, 0.85), 1)
		for t in ART_TILES:
			var tr := Rect2(mx + int(t[2]) * 126.0, my + int(t[1]) * 70.0, 116.0, 62.0)
			var col: Color = t[3]
			R.rr(self, tr.grow(-2), Color(col, 0.08), 9, Color(col, 0.5), 1)
			var tex: Texture2D = tiles.get(str(t[0])) as Texture2D
			if tex != null:
				draw_texture_rect(tex, Rect2(tr.position.x + 34, tr.position.y + 8, 48, 48), false)
		_draw_boss(Vector2(878, 208))
		# 四职徽章（当前主控金环）
		for i in 4:
			var ec: Vector2 = Vector2(106, 168 + i * 136)
			var hc2: Color = themes[i] if i < themes.size() else CYAN
			var on: bool = i == picked
			if on:
				draw_circle(ec, 54, Color(GOLD_PRESS, 0.10))
			draw_circle(ec + Vector2(0, 3), 45, Color(0.12, 0.22, 0.36, 0.10))
			draw_circle(ec, 42, CARD)
			draw_arc(ec, 42, 0, TAU, 48, GOLD_PRESS if on else Color(hc2, 0.72), 3.5 if on else 2.4, true)
			if i < icons.size() and icons[i] != null:
				draw_texture_rect(icons[i], Rect2(ec.x - 32, ec.y - 32, 64, 64), false)
			R.mid(self, Rect2(ec.x - 66, ec.y + 46, 132, 22), (roles[i] if i < roles.size() else "") + (" · 主控" if on else ""), 13, GOLD_PRESS if on else INK_SOFT, 800)
		# 霜壁骑士
		draw_set_transform(origin + Vector2(560, 900) * s, 0.0, Vector2(s * 0.88, s * 0.88))
		_draw_knight()
		draw_set_transform(origin, 0.0, Vector2(s, s))

	func _team_tag(pos: Vector2, side: String, title: String, col: Color, right: bool) -> void:
		var tw: float = 58.0
		var tx: float = pos.x - tw - 70.0 if right else pos.x
		R.rr(self, Rect2(tx, pos.y, tw, 26), Color(col, 0.11), 13, Color(col, 0.55), 1)
		R.mid(self, Rect2(tx, pos.y, tw, 26), side, 14, col, 800)
		if right:
			R.txt(self, Vector2(tx - 118, pos.y + 19), title, 15, INK_SOFT, 800, HORIZONTAL_ALIGNMENT_RIGHT, 110)
		else:
			R.txt(self, Vector2(tx + tw + 10, pos.y + 19), title, 15, INK_SOFT, 800)

	func _draw_boss(c: Vector2) -> void:
		draw_circle(c, 104, Color(RED, 0.035))
		draw_circle(c, 82, Color(RED, 0.06))
		draw_arc(c, 88, 0, TAU, 72, Color(RED, 0.28), 2.0, true)
		for i in 12:
			var a: float = TAU * float(i) / 12.0
			draw_line(c + Vector2(cos(a), sin(a)) * 90.0, c + Vector2(cos(a), sin(a)) * 100.0, Color(RED, 0.35), 2.0, true)
		var cw: float = 46.0
		var by: float = c.y - 62.0
		_poly([Vector2(c.x - cw, by), Vector2(c.x - cw, by - 28), Vector2(c.x - cw * 0.55, by - 14), Vector2(c.x - cw * 0.28, by - 46), Vector2(c.x, by - 22), Vector2(c.x + cw * 0.28, by - 46), Vector2(c.x + cw * 0.55, by - 14), Vector2(c.x + cw, by - 28), Vector2(c.x + cw, by)], GOLD_C, INK, 3.0)
		for gx in [-cw, 0.0, cw]:
			draw_circle(Vector2(c.x + gx, by - (20.0 if gx == 0.0 else 14.0)), 4.2, RED)
		draw_circle(c, 62, Color("#FFF0F3"))
		draw_arc(c, 62, 0, TAU, 64, RED, 2.6, true)
		var eye: Array[Vector2] = []
		for i in 24:
			var a2: float = TAU * float(i) / 24.0
			eye.append(c + Vector2(cos(a2) * 40.0, sin(a2) * 21.0 + 4.0))
		_poly(eye, CARD, RED, 2.4)
		draw_circle(c + Vector2(0, 4), 17, RED)
		R.rr(self, Rect2(c.x - 3.5, c.y - 12, 7, 32), Color("#3B0A14"), 3)
		draw_circle(c + Vector2(-7, -2), 3.5, Color(1, 1, 1, 0.9))
		var bar := Rect2(698, c.y + 106, 360, 14)
		R.rr(self, bar, Color(RED, 0.12), 7)
		R.rr(self, Rect2(bar.position.x, bar.position.y, bar.size.x * 0.64, bar.size.y), RED, 7)
		for i in 5:
			draw_line(Vector2(bar.position.x + bar.size.x * 0.2 * float(i + 1), bar.position.y + 2), Vector2(bar.position.x + bar.size.x * 0.2 * float(i + 1), bar.end.y - 2), Color(1, 1, 1, 0.55), 1.5)

	func _poly(pts: Array, fill: Color, edge: Color = INK, w: float = 3.0) -> void:
		var p := PackedVector2Array(pts)
		draw_colored_polygon(p, fill)
		if w > 0.0:
			p.append(p[0])
			draw_polyline(p, edge, w, true)

	func _gem(c: Vector2, r: float, fill: Color, edge: Color = INK, w: float = 2.2) -> void:
		_poly([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)], fill, edge, w)

	func _star4(c: Vector2, r: float, col: Color, w: float = 2.4) -> void:
		draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), col, w, true)
		draw_line(c + Vector2(0, -r), c + Vector2(0, r), col, w, true)

	func _draw_knight() -> void:
		# 披风
		_poly([Vector2(-86, -424), Vector2(-152, -368), Vector2(-190, -214), Vector2(-178, -40), Vector2(-124, -12), Vector2(-72, -54), Vector2(-38, -22), Vector2(0, -58), Vector2(38, -22), Vector2(72, -54), Vector2(124, -12), Vector2(178, -40), Vector2(190, -214), Vector2(152, -368), Vector2(86, -424)], CAPE, INK, 4.0)
		draw_line(Vector2(-66, -392), Vector2(-104, -66), Color(CAPE_L, 0.85), 5.0, true)
		draw_line(Vector2(66, -392), Vector2(104, -66), Color(CAPE_L, 0.85), 5.0, true)
		# 腿与靴
		_poly([Vector2(-64, -192), Vector2(-14, -192), Vector2(-10, -88), Vector2(-66, -88)], ARMOR_D, INK, 3.2)
		_poly([Vector2(64, -192), Vector2(14, -192), Vector2(10, -88), Vector2(66, -88)], ARMOR_D, INK, 3.2)
		_poly([Vector2(-74, -98), Vector2(-6, -98), Vector2(-2, -36), Vector2(2, 0), Vector2(-82, 0), Vector2(-88, -38)], STEEL, INK, 3.4)
		_poly([Vector2(74, -98), Vector2(6, -98), Vector2(2, -36), Vector2(-2, 0), Vector2(82, 0), Vector2(88, -38)], STEEL, INK, 3.4)
		R.rr(self, Rect2(-80, -100, 70, 14), GOLD_C, 6, INK, 2)
		R.rr(self, Rect2(10, -100, 70, 14), GOLD_C, 6, INK, 2)
		draw_line(Vector2(-66, -80), Vector2(-64, -24), Color(STEEL_D, 0.9), 4.0, true)
		draw_line(Vector2(66, -80), Vector2(64, -24), Color(STEEL_D, 0.9), 4.0, true)
		# 战裙与白色垂布
		_poly([Vector2(-92, -292), Vector2(92, -292), Vector2(120, -142), Vector2(62, -112), Vector2(0, -132), Vector2(-62, -112), Vector2(-120, -142)], ARMOR, INK, 3.6)
		draw_line(Vector2(-72, -274), Vector2(-86, -140), Color(ARMOR_D, 0.9), 4.0, true)
		draw_line(Vector2(72, -274), Vector2(86, -140), Color(ARMOR_D, 0.9), 4.0, true)
		draw_polyline(PackedVector2Array([Vector2(-114, -150), Vector2(-60, -122), Vector2(0, -142), Vector2(60, -122), Vector2(114, -150)]), GOLD_L, 5.0, true)
		_poly([Vector2(-34, -292), Vector2(34, -292), Vector2(44, -120), Vector2(0, -94), Vector2(-44, -120)], STEEL, INK, 3.0)
		_gem(Vector2(0, -196), 17, ARMOR, INK, 2.4)
		draw_circle(Vector2(0, -196), 5.5, GLOW)
		# 胸甲
		_poly([Vector2(-98, -438), Vector2(-92, -370), Vector2(-72, -300), Vector2(72, -300), Vector2(92, -370), Vector2(98, -438), Vector2(56, -456), Vector2(-56, -456)], STEEL, INK, 3.6)
		_poly([Vector2(-98, -438), Vector2(-92, -370), Vector2(-72, -300), Vector2(-26, -300), Vector2(-36, -454), Vector2(-56, -456)], Color(STEEL_D, 0.75), Color.TRANSPARENT, 0.0)
		_poly([Vector2(98, -438), Vector2(92, -370), Vector2(72, -300), Vector2(40, -300), Vector2(64, -444)], Color(1, 1, 1, 0.5), Color.TRANSPARENT, 0.0)
		_gem(Vector2(0, -398), 23, ARMOR, INK, 2.6)
		_gem(Vector2(0, -398), 11, GLOW, Color.TRANSPARENT, 0.0)
		_poly([Vector2(-54, -460), Vector2(54, -460), Vector2(46, -431), Vector2(-46, -431)], GOLD_C, INK, 2.6)
		_gem(Vector2(0, -446), 8, ARMOR, INK, 2.0)
		R.rr(self, Rect2(-74, -314, 148, 28), ARMOR_D, 9, INK, 2.6)
		R.rr(self, Rect2(-20, -320, 40, 40), GOLD_C, 8, INK, 2.6)
		_gem(Vector2(0, -300), 9, GLOW, INK, 2.0)
		# 长剑
		_poly([Vector2(154, -562), Vector2(188, -806), Vector2(198, -840), Vector2(204, -806), Vector2(190, -562)], STEEL, INK, 3.2)
		draw_line(Vector2(170, -566), Vector2(193, -812), Color.WHITE, 3.0, true)
		draw_line(Vector2(184, -566), Vector2(200, -802), Color(STEEL_D, 0.9), 2.2, true)
		_poly([Vector2(120, -574), Vector2(214, -566), Vector2(212, -540), Vector2(118, -548)], GOLD_C, INK, 2.8)
		draw_circle(Vector2(166, -557), 7.0, ARMOR)
		_poly([Vector2(166, -548), Vector2(186, -545), Vector2(178, -438), Vector2(158, -441)], ARMOR_D, INK, 2.8)
		draw_circle(Vector2(161, -430), 13.0, GOLD_C)
		draw_arc(Vector2(161, -430), 13.0, 0, TAU, 24, INK, 2.8, true)
		# 右臂与手甲
		_poly([Vector2(98, -432), Vector2(140, -404), Vector2(160, -346), Vector2(126, -334), Vector2(100, -388)], STEEL_D, INK, 3.0)
		_poly([Vector2(130, -350), Vector2(162, -338), Vector2(190, -444), Vector2(160, -456)], STEEL_D, INK, 3.0)
		_poly([Vector2(146, -352), Vector2(160, -348), Vector2(186, -436), Vector2(174, -442)], Color(STEEL, 0.85), Color.TRANSPARENT, 0.0)
		draw_circle(Vector2(172, -466), 21.0, STEEL)
		draw_arc(Vector2(172, -466), 21.0, 0, TAU, 32, INK, 3.0, true)
		draw_line(Vector2(160, -460), Vector2(184, -452), Color(STEEL_D, 0.9), 2.5, true)
		R.rr(self, Rect2(152, -446, 40, 12), GOLD_C, 5, INK, 2)
		# 左臂（盾后）
		_poly([Vector2(-100, -430), Vector2(-142, -394), Vector2(-174, -306), Vector2(-140, -280), Vector2(-112, -368)], STEEL_D, INK, 3.0)
		# 肩甲
		for sx in [-1.0, 1.0]:
			var pc: Vector2 = Vector2(sx * 112.0, -428.0)
			draw_circle(pc, 44.0, ARMOR)
			draw_arc(pc, 44.0, 0, TAU, 40, INK, 3.4, true)
			draw_arc(pc, 44.0, PI * 1.06, PI * 1.94, 20, GOLD_L, 5.0, true)
			draw_arc(pc, 30.0, PI * 1.1, PI * 1.55, 12, Color(1, 1, 1, 0.32), 6.0, true)
			draw_circle(pc + Vector2(0, 16), 4.5, GOLD_L)
		# 塔盾
		_poly([Vector2(-242, -356), Vector2(-178, -382), Vector2(-110, -356), Vector2(-104, -268), Vector2(-126, -192), Vector2(-178, -98), Vector2(-232, -192), Vector2(-252, -268)], GOLD_C, INK, 4.0)
		_poly([Vector2(-224, -346), Vector2(-178, -366), Vector2(-128, -346), Vector2(-124, -270), Vector2(-142, -204), Vector2(-178, -128), Vector2(-216, -204), Vector2(-232, -270)], ARMOR, GOLD_L, 3.0)
		_poly([Vector2(-220, -338), Vector2(-178, -354), Vector2(-132, -338), Vector2(-132, -300), Vector2(-180, -318), Vector2(-222, -300)], Color(CARD, 0.12), Color.TRANSPARENT, 0.0)
		var sc: Vector2 = Vector2(-178, -256)
		for k in 3:
			var a: float = float(k) * PI / 3.0
			var d: Vector2 = Vector2(cos(a), sin(a)) * 42.0
			draw_line(sc - d, sc + d, CARD, 7.0, true)
			for sgn in [-1.0, 1.0]:
				var b: Vector2 = sc + d * sgn * 0.62
				var n: Vector2 = Vector2(-sin(a), cos(a)) * 10.0
				draw_line(b, b + d.normalized() * sgn * 9.0 + n, CARD, 4.0, true)
				draw_line(b, b + d.normalized() * sgn * 9.0 - n, CARD, 4.0, true)
		draw_circle(sc, 14.0, CARD)
		draw_circle(sc, 8.0, GLOW)
		draw_arc(sc, 14.0, 0, TAU, 24, ARMOR_D, 2.0, true)
		# 羽饰 + 头盔
		_poly([Vector2(-4, -606), Vector2(-26, -652), Vector2(-64, -686), Vector2(-114, -706), Vector2(-154, -694), Vector2(-128, -668), Vector2(-96, -642), Vector2(-64, -606), Vector2(-36, -588)], ARMOR_L, INK, 3.6)
		draw_line(Vector2(-58, -640), Vector2(-118, -682), Color(1, 1, 1, 0.4), 4.0, true)
		var helm: Array[Vector2] = []
		for i in 15:
			var a2: float = PI + PI * float(i) / 14.0
			helm.append(Vector2(cos(a2) * 74.0, -520.0 + sin(a2) * 76.0))
		helm.append(Vector2(72, -504)); helm.append(Vector2(58, -468)); helm.append(Vector2(22, -450)); helm.append(Vector2(-22, -450)); helm.append(Vector2(-58, -468)); helm.append(Vector2(-72, -504))
		_poly(helm, STEEL, INK, 4.0)
		draw_arc(Vector2(0, -520), 61.0, PI * 1.06, PI * 1.42, 14, Color(Color.WHITE, 0.9), 6.0, true)
		# 面甲与发光眼
		R.rr(self, Rect2(-52, -548, 104, 24), Color("#12263F"), 12)
		R.rr(self, Rect2(-11, -548, 22, 54), Color("#12263F"), 8)
		_poly([Vector2(-39, -538), Vector2(-13, -536), Vector2(-15, -526), Vector2(-41, -528)], GLOW, Color("#0B1A2E"), 1.5)
		_poly([Vector2(39, -538), Vector2(13, -536), Vector2(15, -526), Vector2(41, -528)], GLOW, Color("#0B1A2E"), 1.5)
		draw_circle(Vector2(-34, -533), 2.4, CARD)
		draw_circle(Vector2(34, -533), 2.4, CARD)
		_poly([Vector2(-58, -564), Vector2(58, -564), Vector2(52, -548), Vector2(-52, -548)], GOLD_C, INK, 2.4)
		_gem(Vector2(0, -578), 12, ARMOR, INK, 2.2)
		draw_circle(Vector2(0, -578), 4.0, GLOW)
		for sx2 in [-1.0, 1.0]:
			_poly([Vector2(sx2 * 62, -506), Vector2(sx2 * 36, -498), Vector2(sx2 * 40, -466), Vector2(sx2 * 58, -470)], STEEL_D, INK, 2.4)
			draw_circle(Vector2(sx2 * 50, -486), 3.0, INK)
		_poly([Vector2(-16, -612), Vector2(14, -612), Vector2(20, -590), Vector2(-20, -590)], GOLD_C, INK, 2.8)
		_gem(Vector2(-1, -600), 7, GLOW, INK, 1.8)
		# 星屑
		_star4(Vector2(-286, -420), 12, GOLD_C, 3.0)
		_star4(Vector2(238, -700), 10, Color(BLUE, 0.55), 2.6)
		_star4(Vector2(254, -330), 9, GOLD_L, 2.6)

var run: RefCounted = null
var _shown_phase: String = ""
var _net: Node = null
var _picked_row: int = 0
var difficulty: int = 0
var _title_lan_open: bool = false
var _saved_name: String = ""
var _saved_ip: String = "127.0.0.1"
var _saved_port: String = "7777"
var _art_cache: Dictionary = {}
var _name_edit: LineEdit = null
var _ip_edit: LineEdit = null
var _port_edit: LineEdit = null
var _gift_dialog: Dictionary = {}
var _settings: Dictionary = {}
var _settings_modal: bool = false
var _settings_in_run: bool = false
var _return_armed: bool = false
var _detail_open: bool = false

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
		_detail_open = false
		return
	visible = true
	if show_title:
		color = PAPER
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
		_detail_open = false
		var card: Control = box.get_parent()
		card.modulate.a = 0.0
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(card, "modulate:a", 1.0, 0.26)
	match phase:
		"wipe", "gameover":
			if _detail_open: _build_stats(box)
			else: _build_wipe(box)
		"victory":
			if _detail_open: _build_stats(box)
			else: _build_victory(box)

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
	color = SHADE if in_run else PAPER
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

# ── 团灭复盘 / 战报 / 通关结算（同源 sim 数据，缺字段安全回退）────────────────
func _open_detail() -> void:
	_detail_open = true
	sync_modal(run, _net)

func _close_detail() -> void:
	_detail_open = false
	sync_modal(run, _net)

func _is_lane_item(it: Dictionary) -> bool:
	return R._lane_mode(it.item_id, str(it.get("condition", "")))

func _it_name(it: Dictionary) -> String:
	var iid: String = str(it.get("item_id", ""))
	return str(D.ITEMS.get(iid, {}).get("name", iid))

func _name_list(items: Array, limit: int) -> String:
	var parts: Array[String] = []
	for i: int in mini(items.size(), limit):
		parts.append(str((items[i] as Dictionary).get("name", "")))
	return "、".join(parts) + (" 等 %d 件" % items.size() if items.size() > limit else "")

func _link_list(items: Array, limit: int) -> String:
	var parts: Array[String] = []
	for i: int in mini(items.size(), limit):
		parts.append("%s %d 次" % [str((items[i] as Dictionary).get("name", "")), int((items[i] as Dictionary).get("n", 0))])
	return "、".join(parts) + (" 等" if items.size() > limit else "")

func _hero_row(hero_name: String) -> int:
	if run == null or run.sim == null: return -1
	for h in run.sim.heroes:
		if str(h.get("name", "")) == hero_name: return int(h.get("row", -1))
	return -1

func _fd_from_log(ev: Dictionary) -> Dictionary:
	var sm: String = str(ev.get("summary", ""))
	var out: Dictionary = {"time": float(ev.get("time", 0.0)), "hero": str(ev.get("target", "")), "skill": "", "vuln": int(ev.get("vuln_stacks", 0))}
	var i0: int = sm.find("「")
	var i1: int = sm.find("」", i0 + 1)
	if i0 >= 0 and i1 > i0: out["skill"] = sm.substr(i0 + 1, i1 - i0 - 1)
	return out

func _first_down_text(fd: Dictionary) -> String:
	if fd.is_empty(): return "本战无人阵亡" if str(run.phase) == "victory" else "未记录到阵亡事件"
	var who: String = str(fd.get("hero", "?"))
	var row: int = _hero_row(who)
	var parts: Array[String] = ["%.1fs" % float(fd.get("time", 0.0)), ("%d号位 " % (row + 1) if row >= 0 else "") + who]
	var skill: String = str(fd.get("skill", ""))
	parts.append("来源 " + (skill if skill != "" else "—"))
	parts.append("易伤 %d 层" % int(fd.get("vuln", 0)))
	parts.append("缺口 " + (str(int(fd.get("overkill", 0))) if fd.has("overkill") else "—"))
	return " · ".join(parts)

## 从结算 sim 取复盘数据：first_down / lane_hits / taunt_saves / link_count 缺失时取默认值。
func _review() -> Dictionary:
	var sim: RefCounted = run.sim if run != null else null
	var d: Dictionary = {"fd": {}, "broken": 0, "breaker": "", "lane": 0, "no_target": [], "zero": [], "links": 0, "link_items": [], "taunt": 0, "tips": []}
	if sim == null: return d
	var fd: Variant = sim.get("first_down")
	if fd is Dictionary: d["fd"] = (fd as Dictionary).duplicate()
	if (d["fd"] as Dictionary).is_empty():
		for ev in sim.combat_log:
			if str(ev.get("event_type", "")) == "FATAL_HIT": d["fd"] = _fd_from_log(ev); break
	var actors: Dictionary = {}
	for ev in sim.combat_log:
		if str(ev.get("event_type", "")) != "BOSS_BROKEN": continue
		d["broken"] = int(d["broken"]) + 1
		var an: String = str(ev.get("actor", ""))
		if an != "": actors[an] = int(actors.get(an, 0)) + 1
	var top: String = ""
	for k in actors:
		if top == "" or int(actors[k]) > int(actors[top]): top = str(k)
	if top != "": d["breaker"] = "%s %d 次" % [top, int(actors[top])]
	var zero: Array = []; var miss: Array = []; var links: Array = []
	var lane_total: int = 0; var link_total: int = 0; var taunt: int = 0; var has_taunt: bool = false
	for h in sim.heroes: taunt += int(h.get("taunt_saves", 0))
	for it in sim.items:
		var iid: String = str(it.get("item_id", ""))
		var def: Dictionary = D.ITEMS.get(iid, {})
		var lk: int = int(it.get("link_count", 0))
		link_total += lk
		if lk > 0: links.append({"name": _it_name(it), "n": lk})
		if iid == "item_taunt_roar" or (def.get("fx", {}) as Dictionary).has("taunt"): has_taunt = true
		if str(def.get("trigger_mode", "")) == "PASSIVE" and not _is_lane_item(it): continue
		var tc: int = int(it.get("trigger_count", 0))
		if tc == 0: zero.append({"name": _it_name(it)})
		if _is_lane_item(it):
			var lh: int = int(it.get("lane_hits", 0))
			lane_total += lh
			if tc > 0 and lh == 0 and iid != "item_sun_ward" and sim.lane_targets(sim.boss.skills, it).is_empty(): miss.append({"name": _it_name(it)})
	links.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.n) > int(b.n))
	d["lane"] = lane_total; d["no_target"] = miss; d["zero"] = zero
	d["links"] = link_total; d["link_items"] = links; d["taunt"] = taunt
	var tips: Array[String] = []
	var fd2: Dictionary = d["fd"]
	if not fd2.is_empty() and int(fd2.get("overkill", 0)) > 0:
		tips.append("优先为%s补盾、减伤或提前治疗" % str(fd2.get("hero", "队友")))
	if not miss.is_empty(): tips.append("%s 移至敌技所在列" % _name_list(miss, 2))
	if not zero.is_empty(): tips.append("%s 整战未触发，检查冷却/弹药与相邻充能" % _name_list(zero, 2))
	if link_total == 0: tips.append("本战 0 次跨行充能，让上下排技能相接")
	elif tips.size() < 2: tips.append("%s 提供 %d 次跨行支援" % [str((links[0] as Dictionary).name), int((links[0] as Dictionary).n)])
	if taunt == 0 and has_taunt: tips.append("嘲讽 0 次承接攻击，需赶在首领出手前触发")
	if tips.is_empty() and str(run.phase) != "victory": tips.append("按首领技能列调整站位，坦克优先承接伤害")
	d["tips"] = tips.slice(0, 1)
	return d

## 战报共用块：首位阵亡 + 破招 / 有效对位 / 嘲讽保护 / 跨行充能 + 零触发 / 未对位 + 行动建议。
## prominent 用于团灭复盘：把首死时间、致命技能、伤害缺口放大到一眼可读。
func _review_block(box: Node, d: Dictionary, prominent: bool = false) -> void:
	var fd: Dictionary = d.get("fd", {})
	var died: bool = not fd.is_empty()
	var panel := _vbox(box, RED_SOFT if died else BG, RED_EDGE if died else EDGE, 1, 8, 12)
	var head := _hbox(panel, 10)
	_chip(head, "首位阵亡" if died else "全员生还", RED if died else MUTED, 15, true)
	if prominent and died:
		var tm := _label("%.1fs" % float(fd.get("time", 0.0)), 32, RED, 900)
		tm.autowrap_mode = TextServer.AUTOWRAP_OFF
		tm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		head.add_child(tm)
		var who: String = str(fd.get("hero", "?"))
		var row: int = _hero_row(who)
		var who_label := _label(("%d号位 · " % (row + 1) if row >= 0 else "") + who, 20, RED, 800)
		who_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		head.add_child(who_label)
		var gap_text: String = str(int(fd.get("overkill", 0))) if fd.has("overkill") else "—"
		var gap_label := _label("伤害缺口 " + gap_text, 20, RED, 800, HORIZONTAL_ALIGNMENT_RIGHT)
		gap_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		gap_label.size_flags_horizontal = Control.SIZE_SHRINK_END
		head.add_child(gap_label)
		var skill: String = str(fd.get("skill", ""))
		var lane := ""
		for slot in run.sim.boss.skills:
			if slot.name != skill: continue
			var first: int = int(slot.col) + 1
			lane = " · C%d" % first
			if int(slot.size) > 1: lane += "–C%d" % (first + int(slot.size) - 1)
			break
		panel.add_child(_label("致命技能「%s」%s · 易伤 %d 层" % [skill if skill != "" else "—", lane, int(fd.get("vuln", 0))], 17, TEXT, 600))
		for tip in d.tips: panel.add_child(_label(str(tip), 16, TEXT, 500))
		return
	else:
		head.add_child(_label(_first_down_text(fd), 16, RED if died else MUTED, 600 if died else 500))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 4)
	panel.add_child(flow)
	_chip(flow, "破招 %d%s" % [int(d.get("broken", 0)), (" · " + str(d.get("breaker", ""))) if str(d.get("breaker", "")) != "" else ""], VIOLET, 15, true)
	_chip(flow, "有效对位 %d" % int(d.get("lane", 0)), CYAN, 15, true)
	_chip(flow, "嘲讽保护 %d" % int(d.get("taunt", 0)), GOLD_PRESS, 15, true)
	_chip(flow, "跨行支援 %d" % int(d.get("links", 0)), Color("#047857"), 15, true)
	var zero: Array = d.get("zero", [])
	var miss: Array = d.get("no_target", [])
	var links: Array = d.get("link_items", [])
	if not zero.is_empty(): panel.add_child(_label("零触发：" + _name_list(zero, 4), 15, MUTED, 500))
	if not miss.is_empty(): panel.add_child(_label("未对位：" + _name_list(miss, 4), 15, MUTED, 500))
	if not links.is_empty(): panel.add_child(_label("跨行支援  " + _link_list(links, 3), 15, MUTED, 500))
	for tip in d.get("tips", []): panel.add_child(_label("行动建议 · " + str(tip), 15, TEXT, 500))

func _battle_log_row(parent: Node, ev: Dictionary) -> void:
	var et: String = str(ev.get("event_type", ""))
	var fatal: bool = et == "FATAL_HIT"
	var gold: bool = et in ["BOSS_ULT", "ENRAGE"]
	var row := _vbox(parent, RED_SOFT if fatal else BG, RED_EDGE if fatal else (GOLD_PRESS if gold else EDGE), 1, 8, 12)
	var h := _hbox(row, 10)
	_chip(h, "致命" if fatal else ("首领大招" if gold else "事件"), RED if fatal else (GOLD_PRESS if gold else CYAN), 15, true)
	var tm := _label("%05.1fs" % float(ev.get("time", 0.0)), 16, RED if fatal else MUTED, 700)
	tm.autowrap_mode = TextServer.AUTOWRAP_OFF
	tm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tm.custom_minimum_size = Vector2(72, 0)
	h.add_child(tm)
	h.add_child(_label(str(ev.get("summary", "")), 16, RED if fatal else TEXT, 500))

func _detail_button(parent: Node) -> void:
	_button(parent, "详细统计", "ghost", 17, 44.0, _open_detail).size_flags_horizontal = Control.SIZE_SHRINK_END

func _build_wipe(box: Node) -> void:
	var coins: int = int(run.revive_coins)
	_title(box, "团灭复盘", "剩余复活币：" + ("♥".repeat(coins) if coins > 0 else "已耗尽") + " · " + D.DIFFICULTY_NAMES[run.difficulty])
	_review_block(box, _review(), true)
	var foot := _hbox(box)
	foot.add_child(_label("消耗 1 枚复活币" if coins > 0 else "复活币已耗尽，本局结束。", 16, MUTED, 500))
	_detail_button(foot)
	var client: bool = _net != null and _net.is_client()
	if not client:
		_button(foot, "返回主界面", "ghost", 17, 44.0, func() -> void: return_to_title_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_END
	var wipe_btn: Button = _button(foot, "调整阵容" if coins > 0 else "重新开局", "primary", 19, 48.0,
		func() -> void: _act(run.retry_after_wipe()) if coins > 0 else restart_requested.emit())
	wipe_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	if client:
		wipe_btn.text = "等待房主决定…"
		wipe_btn.disabled = true

## 整局累计模拟秒（含本战）；字段缺失或未累计时回退本战时间。
func _battle_total(fallback: float) -> float:
	if run == null or run.sim == null: return fallback
	var t: Variant = run.sim.get("battle_total")
	return float(t) if t != null and float(t) >= fallback else fallback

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

func _build_hero_table(box: Node) -> void:
	var combat_t: float = float(run.sim.time) if run.sim != null else 0.0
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

func _build_victory(box: Node) -> void:
	var final_t: float = float(run.sim.time) if run.sim != null else 0.0
	var total_t: float = _battle_total(final_t)
	var coins: int = int(run.revive_coins)
	_title(box, "团本通关结算", "整局战斗 %.2fs · 终战 %.2fs · 剩余复活币 " % [maxf(total_t, 0.01), maxf(final_t, 0.01)] + ("♥".repeat(coins) if coins > 0 else "已耗尽") + " · " + D.DIFFICULTY_NAMES[run.difficulty])
	_build_hero_table(box)
	_review_block(box, _review())
	var foot := _hbox(box)
	foot.add_child(_label("恭喜通关！", 16, MUTED, 500))
	_detail_button(foot)
	var client: bool = _net != null and _net.is_client()
	if not client:
		_button(foot, "返回主界面", "ghost", 17, 44.0, func() -> void: return_to_title_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_END
	var vic_btn: Button = _button(foot, "再开一局", "primary", 19, 48.0, func() -> void: restart_requested.emit())
	vic_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	if client:
		vic_btn.text = "等待房主决定…"
		vic_btn.disabled = true

func _hero_line(h: Dictionary) -> String:
	var sec: float = maxf(float(run.sim.time) if run.sim != null else 0.0, 0.01)
	return "%d号位 %s · 秒伤 %.1f · 伤害 %d · 治疗 %d · 承伤 %d · 嘲讽保护 %d 次" % [int(h.get("row", 0)) + 1, str(h.get("name", "")), float(h.get("dmg_done", 0.0)) / sec, int(h.get("dmg_done", 0)), int(h.get("heal_done", 0)), int(h.get("tank_absorbed", 0)), int(h.get("taunt_saves", 0))]

func _item_line(it: Dictionary) -> String:
	var iid: String = str(it.get("item_id", ""))
	var tc: int = int(it.get("trigger_count", 0))
	var s: String = "%s：触发 %d，伤害 %d，治疗 %d，护盾 %d" % [_it_name(it), tc, int(it.get("total_dmg", 0)), int(it.get("total_heal", 0)), int(it.get("total_shield", 0))]
	if _is_lane_item(it): s += "，有效对位 %d" % int(it.get("lane_hits", 0))
	if int(it.get("link_count", 0)) > 0: s += "，跨行支援 %d" % int(it.get("link_count", 0))
	if tc == 0 and str(D.ITEMS.get(iid, {}).get("trigger_mode", "")) != "PASSIVE": s += "（未触发）"
	return s

## 详细统计页：英雄与技能明细 + 完整战报（可滚动），入口来自战报 / 通关页。
func _build_stats(box: Node) -> void:
	var final_t: float = float(run.sim.time) if run.sim != null else 0.0
	var total_t: float = _battle_total(final_t)
	_title(box, "战斗统计", "本战 %.2fs · 整局 %.2fs" % [maxf(final_t, 0.01), maxf(total_t, 0.01)])
	var heroes := _vbox(box, BG, EDGE, 1, 12, 16, 10, 4)
	var sim = run.sim
	var caption := "英雄统计"
	if sim != null and (sim.team_dmg_pct > 0 or sim.team_crit_add > 0 or sim.team_armor > 0):
		caption += "　　全队伤害 +%d％　暴击 +%d％　护甲 %d" % [roundi(sim.team_dmg_pct * 100), roundi(sim.team_crit_add * 100), roundi(sim.team_armor * 100)]
	heroes.add_child(_label(caption, 15, MUTED, 700))
	for h in (run.sim.heroes if run.sim != null else []):
		heroes.add_child(_label(_hero_line(h), 16, TEXT, 500))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0.0, 400.0)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	sc.add_child(list)
	if run.phase != "victory": _review_block(list, _review())
	list.add_child(_label("技能统计", 15, MUTED, 700))
	for it in (run.sim.items if run.sim != null else []):
		list.add_child(_label(_item_line(it), 15, TEXT, 500))
	list.add_child(_label("完整战报（%d 条）" % (run.sim.combat_log.size() if run.sim != null else 0), 15, MUTED, 700))
	for ev in (run.sim.combat_log if run.sim != null else []):
		_battle_log_row(list, ev)
	var foot := _hbox(box)
	foot.add_child(_label("", 15, MUTED, 500))
	_button(foot, "返回", "ghost", 17, 44.0, _close_detail).size_flags_horizontal = Control.SIZE_SHRINK_END

# ── 全屏主界面（标题屏）：左 = 标题 + 模式入口；右 = 氛围舞台 + 4 英雄编队 / 内嵌局域网房间 ──────
func _hero_def(r: int) -> Dictionary:
	return D.HEROES.get(D.HERO_ORDER[clampi(r, 0, D.ROWS - 1)], {})

func _in_room() -> bool:
	return _net != null and (int(_net.mode) == 2 or int(_net.mode) == 3)

func _edit_refs_clear() -> void:
	_name_edit = null; _ip_edit = null; _port_edit = null

func _art_icon(id: String) -> Texture2D:
	if not _art_cache.has(id):
		var p: String = "res://assets/item_icons/%s.png" % id
		_art_cache[id] = load(p) as Texture2D if ResourceLoader.exists(p) else null
	return _art_cache[id] as Texture2D

func _core_icon(r: int) -> Texture2D:
	return _art_icon(str(D.CORES.get(str(_hero_def(r).get("default_core_id", "")), {}).get("core_item_id", "")))

## 按 1920×1080 设计稿等比缩放并居中舞台：1280×720 与 1920×1080 视觉一致。
func _fit_stage(host: Control, stage: Control) -> void:
	var s: float = minf(host.size.x / 1920.0, host.size.y / 1080.0)
	stage.scale = Vector2(s, s)
	stage.position = (host.size - Vector2(1920, 1080) * s) * 0.5

## 主界面绝对定位的单行标签。
func _slabel(parent: Control, text: String, fs: int, col: Color, weight: int, pos: Vector2, width: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := _label(text, fs, col, weight, align)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.position = pos
	l.size = Vector2(width, float(fs) * 1.5 + 6.0)
	parent.add_child(l)
	return l

## 主界面 / 局域网页浅色按钮：primary（蓝墨实底）/ gold / outline / soft / ghost / danger。
func _lbtn(parent: Node, text: String, kind: String, fs: int, min_h: float, on_press: Callable = Callable()) -> Button:
	var fill: Color = CARD; var fg: Color = INK_SOFT; var edge: Color = EDGE
	var hov: Color = PAPER_BLUE; var hov_edge: Color = BLUE; var prs: Color = Color("#DCE9F8")
	match kind:
		"primary":
			fill = BLUE; fg = CARD; edge = BLUE_DEEP; hov = Color("#2A6BC4"); hov_edge = BLUE_DEEP; prs = BLUE_DEEP
		"gold":
			fill = GOLD_PRESS; fg = CARD; edge = Color("#B45309"); hov = Color("#E68A12"); hov_edge = Color("#B45309"); prs = Color("#B45309")
		"outline":
			fill = CARD; fg = BLUE; edge = Color("#A9C5E6"); hov = BLUE_SOFT; hov_edge = BLUE; prs = Color("#D3E5FA")
		"soft":
			fill = BLUE_SOFT; fg = BLUE; edge = Color(BLUE, 0.32); hov = Color("#DFEDFC"); hov_edge = BLUE; prs = Color("#D3E5FA")
		"danger":
			fill = RED_SOFT; fg = RED; edge = RED_EDGE; hov = Color("#FEE2E2"); hov_edge = RED; prs = Color("#FECACA")
	var b := Button.new()
	b.text = _fullwidth(text)
	b.focus_mode = Control.FOCUS_NONE
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0.0, min_h)
	b.add_theme_font_override("font", D.ui_font(800 if kind in ["primary", "gold", "outline"] else 700))
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_stylebox_override("normal", _style(fill, 12, edge, 1, 0, 18))
	b.add_theme_stylebox_override("hover", _style(hov, 12, hov_edge, 1, 0, 18))
	b.add_theme_stylebox_override("pressed", _style(prs, 12, hov_edge, 1, 0, 18))
	b.add_theme_stylebox_override("disabled", _style(Color("#F3F6FA"), 12, Color("#DBE5F0"), 1, 0, 18))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, fg)
	b.add_theme_color_override("font_disabled_color", INK_FAINT)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	parent.add_child(b)
	return b

var version := "v" + str(ProjectSettings.get_setting("application/config/version"))

func _build_title_screen() -> void:
	var host := Control.new()
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size = Vector2(1920, 1080)
	host.add_child(stage)
	var bg := _TitleBg.new()
	bg.size = Vector2(1920, 1080)
	if _title_lan_open or _in_room():
		bg.deck = Rect2(768, 86, 1068, 900)
	stage.add_child(bg)
	_build_title_left(stage)
	_build_title_right(stage)
	host.resized.connect(_fit_stage.bind(host, stage))
	_fit_stage(host, stage)

func _build_title_left(stage: Control) -> void:
	_slabel(stage, "RAID MATRIX  ·  " + version, 17, BLUE, 800, Vector2(128, 58), 360)
	var title := HBoxContainer.new()
	title.position = Vector2(84, 96)
	title.size = Vector2(632, 136)
	title.add_theme_constant_override("separation", 0)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(title)
	for part in [["团队", TEXT], ["纵横矩阵", BLUE]]:
		var l := _label(str(part[0]), 98, part[1], 900)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		title.add_child(l)
	_slabel(stage, "房间难度" if _in_room() else "游戏难度", 17, TEXT, 800, Vector2(84, 244), 110)
	_title_difficulty(stage)
	var cta := _TitleCta.new()
	cta.sub = "主控 %d号位 %s · 3 AI" % [_picked_row + 1, str(_hero_def(_picked_row).get("name", ""))]
	cta.accessibility_name = "开始冒险 · " + cta.sub
	cta.position = Vector2(84, 306)
	cta.size = Vector2(632, 86)
	cta.pressed.connect(func() -> void: solo_chosen.emit(false, _picked_row))
	stage.add_child(cta)
	_slabel(stage, "单人主控英雄", 17, TEXT, 800, Vector2(84, 412), 300)
	_slabel(stage, "1 角色 + 3 AI", 14, BLUE, 700, Vector2(500, 415), 216, HORIZONTAL_ALIGNMENT_RIGHT)
	var cards := HBoxContainer.new()
	cards.position = Vector2(84, 444)
	cards.size = Vector2(632, 216)
	cards.add_theme_constant_override("separation", 12)
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(cards)
	for r in D.ROWS:
		var hd: Dictionary = _hero_def(r)
		var core: Dictionary = D.CORES.get(str(hd.get("default_core_id", "")), {})
		var c := _TitleHeroCard.new()
		c.index = r
		c.hero_title = str(hd.get("name", ""))
		c.role_text = str(ROLE_NAMES.get(str(core.get("role", "")), ""))
		c.core_title = str(D.ITEMS.get(str(core.get("core_item_id", "")), {}).get("name", "核心技能"))
		c.tint = Color(hd.get("theme_color", CYAN))
		c.pic = _core_icon(r)
		c.picked = r == _picked_row
		c.accessibility_name = ("已选主控 " if c.picked else "选为主控 ") + c.hero_title
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.custom_minimum_size = Vector2(0, 216)
		c.pressed.connect(func() -> void: _pick_row(r))
		cards.add_child(c)
	var solo := _lbtn(stage, "全队指挥  ·  4 角色全控", "outline", 18, 56.0, func() -> void: solo_chosen.emit(true, _picked_row))
	solo.position = Vector2(84, 676)
	solo.size = Vector2(632, 56)
	var lan_txt: String = "局域网协作  ·  房间进行中" if _in_room() else ("局域网协作  ·  收起房间面板" if _title_lan_open else "局域网协作  ·  创建 / 加入房间")
	var lan := _lbtn(stage, lan_txt, "primary" if (_title_lan_open or _in_room()) else "soft", 18, 58.0, _toggle_title_lan)
	lan.position = Vector2(84, 744)
	lan.size = Vector2(632, 58)
	var util := HBoxContainer.new()
	util.position = Vector2(84, 814)
	util.size = Vector2(632, 50)
	util.add_theme_constant_override("separation", 12)
	stage.add_child(util)
	_lbtn(util, "设置", "ghost", 17, 50.0, func() -> void: settings_open_requested.emit()).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbtn(util, "退出游戏", "ghost", 17, 50.0, func() -> void: get_tree().quit()).size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _build_title_right(stage: Control) -> void:
	if _title_lan_open or _in_room():
		_build_lan_panel(stage)
	else:
		var art := _TitleArt.new()
		art.position = Vector2(768, 56)
		art.size = Vector2(1068, 960)
		art.picked = _picked_row
		for r in D.ROWS:
			var hd: Dictionary = _hero_def(r)
			var core: Dictionary = D.CORES.get(str(hd.get("default_core_id", "")), {})
			art.themes.append(Color(hd.get("theme_color", CYAN)))
			art.roles.append(str(ROLE_NAMES.get(str(core.get("role", "")), "")))
			art.icons.append(_core_icon(r))
		for t in ART_TILES:
			art.tiles[str(t[0])] = _art_icon(str(t[0]))
		stage.add_child(art)
	_slabel(stage, version + "  ·  WINDOWS", 14, INK_FAINT, 700, Vector2(1436, 1022), 400, HORIZONTAL_ALIGNMENT_RIGHT)

## 标题难度三选一：单人 / 全控 / 建房共用本地选择；房间内锁定并只读显示房间难度。
func _title_difficulty(stage: Control) -> void:
	var locked: bool = _in_room()
	var shown: int = _net.difficulty if locked else difficulty
	var row := HBoxContainer.new()
	row.position = Vector2(196, 232)
	row.size = Vector2(520, 48)
	row.add_theme_constant_override("separation", 8)
	stage.add_child(row)
	for i in D.DIFFICULTY_NAMES.size():
		var b := _lbtn(row, str(D.DIFFICULTY_NAMES[i]), "primary" if i == shown else "soft", 18, 48.0, _pick_difficulty.bind(i))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = locked
		if locked and i == shown:
			b.add_theme_stylebox_override("disabled", _style(BLUE, 12, BLUE_DEEP, 1, 0, 18))
			b.add_theme_color_override("font_disabled_color", CARD)

func _pick_difficulty(i: int) -> void:
	if _in_room():
		return
	difficulty = i
	difficulty_chosen.emit(difficulty)
	sync_modal(run, _net)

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

## 局域网页输入框：象牙白底、蓝墨聚焦框；输入值存 _saved_*，认领座位 / 广播刷新后不丢输入。
func _line_edit(parent: Node, text: String, placeholder: String, w: float = 0.0) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = placeholder
	e.focus_mode = Control.FOCUS_ALL
	e.custom_minimum_size = Vector2(w, 46.0)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL if w <= 0.0 else Control.SIZE_SHRINK_BEGIN
	e.add_theme_font_override("font", D.ui_font(500))
	e.add_theme_font_size_override("font_size", 17)
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_color_override("font_selected_color", Color.WHITE)
	e.add_theme_color_override("font_placeholder_color", INK_FAINT)
	e.add_theme_color_override("caret_color", BLUE)
	e.add_theme_color_override("selection_color", Color(BLUE, 0.22))
	e.add_theme_stylebox_override("normal", _style(PAPER_BLUE, 10, EDGE, 1, 8, 14))
	e.add_theme_stylebox_override("focus", _style(Color.WHITE, 10, BLUE, 2, 8, 14))
	e.add_theme_stylebox_override("read_only", _style(Color("#F1F5FA"), 10, EDGE, 1, 8, 14))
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

func _build_lan_panel(stage: Control) -> void:
	var net: Node = _net
	var is_host: bool = int(net.mode) == 2
	var is_client: bool = int(net.mode) == 3
	var in_room: bool = is_host or is_client
	var panel := PanelContainer.new()
	panel.position = Vector2(768, 86)
	panel.size = Vector2(1068, 900)
	panel.add_theme_stylebox_override("panel", _style(CARD, 24, EDGE, 1, 36, 44))
	stage.add_child(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	panel.add_child(box)
	var head := _hbox(box, 16)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 2)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(_label("局域网协作", 36, TEXT, 900))
	titles.add_child(_label("1–4 人同房间协作 · 创建或加入房间", 15, MUTED, 500))
	if not in_room:
		var back := _lbtn(head, "返回编队", "outline", 15, 44.0, _on_lan_back)
		back.size_flags_horizontal = Control.SIZE_SHRINK_END
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		back.custom_minimum_size = Vector2(132.0, 44.0)
	# 本机 IP 与加入提示
	var ips: Array = []
	var sc: Variant = net.get_script()
	if sc != null and sc.has_method("get_lan_ips"):
		ips = sc.get_lan_ips()
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", _style(Color(BLUE, 0.055), 12, Color(BLUE, 0.18), 1, 10, 16))
	box.add_child(banner)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	banner.add_child(bv)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	bv.add_child(brow)
	_chip(brow, "本机 IP", BLUE, 13)
	brow.add_child(_label("  ·  ".join(ips) if not ips.is_empty() else "暂未检测到局域网网卡（本机可用 127.0.0.1）", 16, BLUE, 800))
	if not in_room:
		bv.add_child(_label("两人到齐后，房主可选每人双控", 14, MUTED, 500))
	# 昵称 / 房主 IP / 端口
	var fields := HBoxContainer.new()
	fields.add_theme_constant_override("separation", 16)
	box.add_child(fields)
	for spec in [["昵称", _saved_name if _saved_name != "" else (str(net.local_name) if str(net.local_name) != "" else "玩家"), "玩家", 1.05, "name"], ["房主 IP", _saved_ip, "127.0.0.1", 1.55, "ip"], ["端口", _saved_port, "7777", 0.62, "port"]]:
		var fv := VBoxContainer.new()
		fv.add_theme_constant_override("separation", 6)
		fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fv.size_flags_stretch_ratio = float(spec[3])
		fields.add_child(fv)
		fv.add_child(_label(str(spec[0]), 13, MUTED, 700))
		var le := _line_edit(fv, str(spec[1]), str(spec[2]))
		match str(spec[4]):
			"name":
				_name_edit = le
				le.text_changed.connect(func(t: String) -> void: _saved_name = t)
			"ip":
				_ip_edit = le
				le.text_changed.connect(func(t: String) -> void: _saved_ip = t)
			_:
				_port_edit = le
				le.text_changed.connect(func(t: String) -> void: _saved_port = t)
	# 创建 / 加入 / 断开
	var act := _hbox(box, 12)
	if in_room:
		_lbtn(act, "断开房间", "danger", 16, 48.0, func() -> void: lan_disconnect_requested.emit()).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var st: String = str(net.status_text)
		act.add_child(_label(st if st != "" else ("房间已创建" if is_host else "已连接房主"), 16, BLUE, 800))
	else:
		_lbtn(act, "创建房间", "primary", 18, 58.0, func() -> void: lan_host_requested.emit(_lobby_field_port(), _lobby_field_name(), _picked_row)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lbtn(act, "加入房间", "gold", 18, 58.0, func() -> void: lan_join_requested.emit(_lobby_field_ip(), _lobby_field_port(), _lobby_field_name())).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if str(net.status_text) != "":
			box.add_child(_label(str(net.status_text), 15, RED, 700))
	# 4 个职业座位卡
	var seats: Array[Dictionary] = _lobby_seats()
	var seat_row := HBoxContainer.new()
	seat_row.add_theme_constant_override("separation", 14)
	box.add_child(seat_row)
	var local_peer: int = int(net.local_peer_id)
	for r in D.ROWS:
		var seat: Dictionary = seats[r]
		var hd: Dictionary = _hero_def(r)
		var hc: Color = Color(hd.get("theme_color", CYAN)).darkened(0.25)
		var is_ai: bool = bool(seat.get("is_ai", true))
		var mine: bool = in_room and not is_ai and int(seat.get("peer_id", 0)) == local_peer
		var sel: bool = mine or (not in_room and r == _picked_row)
		var sv := _vbox(seat_row, GOLD_PAPER if sel else Color("#FAFCFF"), GOLD_PRESS if sel else EDGE, 2 if sel else 1, 18, 12, 14, 10)
		(sv.get_parent() as Control).custom_minimum_size.x = 234.0
		var ic := HBoxContainer.new()
		ic.alignment = BoxContainer.ALIGNMENT_CENTER
		sv.add_child(ic)
		var tex: Texture2D = _core_icon(r)
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(80, 80)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.add_child(tr)
		sv.add_child(_label("%d号位" % (r + 1), 14, MUTED, 700, HORIZONTAL_ALIGNMENT_CENTER))
		sv.add_child(_label(str(hd.get("name", "")), 21, hc if sel else TEXT, 800, HORIZONTAL_ALIGNMENT_CENTER))
		var who: String = "AI 托管"
		var who_col: Color = VIOLET
		if not is_ai:
			who = ("副角色 · " if seat.get("extra", false) else "真人 · ") + str(seat.get("name", "玩家")) + ("（我）" if mine else "")
			who_col = BLUE
		var tag := _chip(sv, who, who_col, 13)
		tag.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tag.custom_minimum_size.x = 150.0
		tag.clip_text = true
		tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var btn_txt: String = "认领此角色"
		var kind: String = "outline"
		if sel:
			btn_txt = "已选"; kind = "gold"
		elif not is_ai:
			btn_txt = "已占用"; kind = "ghost"
		var claim := _lbtn(sv, btn_txt, kind, 15, 46.0, func() -> void: _claim_row(r))
		claim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		claim.disabled = (not is_ai) or (sel and in_room)
		if claim.disabled and sel:
			claim.add_theme_stylebox_override("disabled", _style(GOLD_PRESS, 12, GOLD_PRESS, 1, 0, 18))
			claim.add_theme_color_override("font_disabled_color", CARD)
	# 页脚
	var foot := _hbox(box, 12)
	var extra: Array = net.extra_rows()
	var duo := extra.size() == 2
	if is_host:
		if duo or net.ai_rows().size() == 2:
			for pair in [false, true]:
				_lbtn(foot, "每人双控" if pair else "2 真人 + 2 AI", "primary" if pair == duo else "soft", 17, 50.0, net.set_duo.bind(pair))
			if duo:
				_lbtn(foot, "互换副角色", "outline", 16, 50.0, net.swap_seats.bind(extra[0], extra[1]))
		else:
			foot.add_child(_label("两人到齐可选双控" if net.ai_rows().size() == 3 else "空位由 AI 自动接管", 15, MUTED, 600))
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(gap)
		var start := _lbtn(foot, "开始团本冒险", "primary", 19, 58.0, func() -> void: lan_start_requested.emit())
		start.size_flags_horizontal = Control.SIZE_SHRINK_END
		start.custom_minimum_size.x = 240.0
	elif is_client:
		var mode := "每人双控" if duo else ("2 真人 + 2 AI" if net.ai_rows().size() == 2 else "局域网协作")
		foot.add_child(_label(mode + "  ·  等待房主开始", 17, BLUE, 800))
	else:
		foot.add_child(_label("创建房间后，把本机 IP 与端口发给好友。", 15, MUTED, 600))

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
