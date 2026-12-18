extends RefCounted

var tick: int = 0
var hp: int = 0
var shield: int = 0
var burn: int = 0
var enemy: int = 0
var result: String = ""
var cool: Array = []
var growth: Array = []
var count: int = 0
var hits: Array = []

var _max_hp:int
var _rows: Array = []
var _boss: Dictionary = {}
var _links: bool = true

func setup(rows: Array, boss: Dictionary, team_hp: int, links: bool = true) -> void:
	_rows = rows
	_boss = boss
	_links = links
	tick = 0
	_max_hp = team_hp
	hp = team_hp
	shield = 0
	burn = 0
	enemy = int(boss.get("hp", 0))
	result = ""
	count = 0
	hits.clear()
	cool.clear()
	growth.clear()
	for row: Array in rows:
		var cds: Array = []
		var gr: Array = []
		for cell: Dictionary in row:
			cds.append(0 if cell.is_empty() else int(cell.get("cd", 0)))
			gr.append(0)
		cool.append(cds)
		growth.append(gr)

func step() -> void:
	if result != "":
		return
	tick += 1
	hits.clear()
	# 先统一结算时钟，避免快进效果因扫描顺序在本帧重复触发。
	for cds in cool:
		for c in cds.size(): cds[c] = maxi(0,cds[c]-1)
	for r in _rows.size():
		for c in _rows[r].size():
			var sk:Dictionary = _rows[r][c]
			if sk.is_empty() or cool[r][c]>0: continue
			cool[r][c] = sk.cd
			_apply(r, c, sk.act, _power(r,c), false)
			_link(r, c, sk)
	if burn > 0 and tick % 10 == 0:
		enemy -= burn
		_log(-1, -1, "dot", burn, false)
	if enemy <= 0:
		result = "win"
		return
	var interval: int = int(_boss.get("interval", 0))
	if interval > 0 and tick % interval == 0:
		var dmg: int = int(_boss.get("damage", 0))
		var absorbed: int = mini(shield, dmg)
		shield -= absorbed
		hp -= dmg - absorbed
		_log(-1, -1, "enemy", dmg, false)
	if hp <= 0 or tick >= 600:
		result = "loss"

@warning_ignore("integer_division")
func _power(r: int, c: int) -> int:
	var row: Array = _rows[r]
	var sk: Dictionary = row[c]
	var pct: int = 100
	for nc in range(maxi(0, c - 1), mini(row.size(), c + 2)):
		if nc == c:
			continue
		var nb: Dictionary = row[nc]
		if not nb.is_empty():
			pct += int(nb.get("aura", 0))
	var base: int = int(sk.get("power", 0)) + int(growth[r][c])
	return maxi(0, roundi(base * pct / 100.0))

static func target(rows:Array,r:int,c:int) -> Vector2i:
	return Vector2i(1-r,c) if rows.size()==2 else Vector2i(0,c+1)

func _link(r:int,c:int,sk:Dictionary):
	if not _links: return
	var t:=target(_rows,r,c)
	if t.y>=6: return
	var other:Dictionary=_rows[t.x][t.y]
	if other.is_empty() or other.need!=sk.tag: return
	count+=1
	_apply(t.x,t.y,other.bonus,other.value,true)

@warning_ignore("integer_division")
func _apply(r: int, c: int, act: String, n: int, link: bool) -> void:
	match act:
		"hit":
			enemy -= n
		"shield":
			shield += n
		"heal":
			n = mini(n,_max_hp-hp)
			hp += n
		"burn":
			burn += n
		"grow":
			growth[r][c] = int(growth[r][c]) + n
		"charge":
			if int(cool[r][c]) > 0:
				cool[r][c] = maxi(1, int(cool[r][c]) - n)
		"bash":
			n += shield / 4
			enemy -= n
		"burst":
			n += burn * 2
			enemy -= n
		_:
			return
	_log(r, c, act, n, link)

func _log(r: int, c: int, act: String, n: int, link: bool) -> void:
	hits.append({"r": r, "c": c, "act": act, "n": n, "link": link})
