extends RefCounted
const C = preload("res://lite/cards.gd")
var rng := RandomNumberGenerator.new()
var s:Dictionary

func start(players:int, fixed_seed:=-1):
	if fixed_seed<0: rng.randomize()
	else: rng.seed=fixed_seed
	s={"rows":[],"offers":[],"gold":[],"ready":[],"stage":0,"attempt":0,"losses":0,"phase":"shop","revision":[]}
	for r in players:
		var first:=[0,10] if players==1 else ([0,20] if r==0 else [10,39])
		s.rows.append([C.card(first[0]),C.card(first[1]),{},{},{},{}])
		s.gold.append(7)
		s.offers.append([])
		s.ready.append(false)
		s.revision.append(0)
	for r in players: refresh(r)

func refresh(r:int):
	var row:Array=s.rows[r]
	var pool:=range(C.LIST.size())
	var choices:Array=[]
	# 每轮至少有一件能响应现有搭档的技能。
	var partner:Array=s.rows[1-r] if s.rows.size()==2 else row
	var tags:=partner.filter(func(k):return not k.is_empty()).map(func(k):return k.tag)
	var match_pool:=pool.filter(func(i):return C.LIST[i][3] in tags)
	for i in 4:
		var src:=match_pool if i==0 and match_pool else pool
		var id:int=src[rng.randi_range(0,src.size()-1)]
		choices.append(C.card(id))
		pool.erase(id)
	s.offers[r]=choices

static func owned(row:Array,id:int) -> int:
	return row.find_custom(func(k): return not k.is_empty() and k.id==id)

static func price(row:Array,id:int) -> int:
	return 2 if not row.has({}) and owned(row,id)<0 else 3

func apply(r:int,cmd:Dictionary) -> bool:
	if s.phase!="shop" or cmd.get("rev")!=s.revision[r]:return false
	var op=cmd.get("op")
	if s.ready[r] and op!="ready":return false
	var i=cmd.get("i",0)
	var j=cmd.get("j",-1)
	if not i is int or not j is int or i<0 or i>=6 or j< -1 or j>=6:return false
	var row:Array=s.rows[r]
	match op:
		"buy":
			if i>=4 or s.offers[r][i].is_empty():return false
			var card:Dictionary=s.offers[r][i]
			var cost:=price(row,card.id)
			if s.gold[r]<cost:return false
			var at:=owned(row,card.id)
			if at>=0:
				row[at]=C.card(card.id,row[at].lv+1)
			elif cost==2:
				if j<0:return false
				row[j]=C.card(card.id,row[j].lv)
			else:
				if j<0:j=row.find({})
				if j<0 or not row[j].is_empty():return false
				row[j]=card
			s.offers[r][i]={}
			s.gold[r]-=cost
		"sell":
			if row[i].is_empty() or row.count({})==5:return false
			s.gold[r]+=row[i].lv
			row[i]={}
		"move":
			if j<0 or i==j or row[i].is_empty():return false
			var tmp:Dictionary=row[i]
			row[i]=row[j]
			row[j]=tmp
		"roll":
			if s.gold[r]<1:return false
			s.gold[r]-=1
			refresh(r)
		"ready":
			if not row.any(func(k):return not k.is_empty()):return false
			s.ready[r]=not s.ready[r]
			if not s.ready.has(false):s.phase="battle"
		_:return false
	s.revision[r]+=1
	return true

func advance(win:bool):
	s.attempt+=1
	if win:s.stage+=1
	else:s.losses+=1
	s.phase="shop"
	for r in s.rows.size():
		s.ready[r]=false
		s.revision[r]+=1
		s.gold[r]+=5 if win else 2
		refresh(r)
