extends Control
const Run=preload("res://lite/run.gd")
const C=preload("res://lite/cards.gd")
const Sim=preload("res://lite/sim.gd")
const Art=preload("res://lite/art.gd")
const Net=preload("res://lite/net.gd")
const Sound=preload("res://raid_matrix/rm_audio.gd")
const PORT=7788
const BG=Color("eef2f6")
const NAVY=Color("172440")
const SUB=Color("596980")
const EDGE=Color("d4dfec")
const WHITE=Color.WHITE
const GOLD=Color("ffca5c")
const BLUE=Color("2858cb")
const TEAL=Color("087f77")
const RED=Color("d4473a")
const TINT=[Color("2362ca"),Color("cd4826"),Color("058074"),Color("814ccd")]
var game:=Run.new()
var net:=Net.new()
var audio:=Sound.new()
var address:=LineEdit.new()
var screen:="title"
var mode:="local"
var mine:=0
var selected:=-1
var drag:=""
var origin:=Vector2.ZERO
var pointer:=Vector2(-1,-1)
var icons:={}
var buttons:=[]
var sim:=Sim.new()
var clock:=0.0
var carry:=0.0
var speed:=1
var pops:=[]
var counts:=[]
var row_counts:=[0,0]
var flash:={}
var trigger:={}
var muted:=false
var prompt:=""
var until:=0.0
var last_chime:=-1.0
var pings:={}
var confirm:=false
var font:Font
var heavy:FontVariation
var ip_text:=""
var s:Dictionary:
	get:return game.s

func _notification(what:int):
	if what==NOTIFICATION_WM_CLOSE_REQUEST:quit_game()

func quit_game():
	net.close()
	audio.queue_free()
	set_process(false)
	set_process_input(false)
	await get_tree().create_timer(0.18).timeout
	get_tree().quit()

func _ready():
	get_tree().auto_accept_quit=false
	font=load("res://assets/fonts/NotoSansSC-VF.ttf")
	heavy=FontVariation.new()
	heavy.base_font=font
	heavy.variation_opentype={TextServerManager.get_primary_interface().name_to_tag("wght"):760}
	for item in C.LIST:icons[item[1]]=load("res://assets/item_icons/item_"+item[1]+".png")
	add_child(audio)
	audio.apply_volumes(0.55,0.35,0.75)
	if DisplayServer.get_name()!="headless":audio.play_bgm("lobby")
	net.name="Net"
	add_child(net)
	net.joined.connect(func(): start_game("host"))
	net.intent.connect(remote_action)
	net.synced.connect(receive)
	net.lost.connect(lost)
	address.position=Vector2(873,493)
	address.size=Vector2(388,58)
	address.add_theme_font_size_override("font_size",23)
	address.text="127.0.0.1"
	address.max_length=48
	address.hide()
	add_child(address)
	address.text_submitted.connect(func(_v): action("join"))
	var ips:=Array(IP.get_local_addresses()).filter(func(v):return v.contains(".") and not v.begins_with("127.") and not v.begins_with("169.254."))
	ip_text="   ".join(ips)

func notify_msg(msg:String):
	prompt=msg
	until=clock+2.4

func home():
	net.close()
	mode="local"
	screen="title"
	selected=-1
	drag=""
	confirm=false
	address.hide()
	audio.play_bgm("lobby")

func lost(msg:String):
	if mode=="host" and screen=="game":
		mode="local"
		s.ready.fill(false)
		notify_msg("搭档离开，已转为同屏双人")
	else:
		home()
		notify_msg(msg)

func start_game(kind:String):
	mode=kind
	game.start(1 if kind=="solo" else 2)
	mine=0
	screen="game"
	speed=1
	reset_view()
	broadcast()

func reset_view():
	address.hide()
	selected=-1
	drag=""
	pings.clear()
	flash.clear()
	trigger.clear()
	pops.clear()
	counts.resize(12)
	counts.fill(0)
	row_counts.fill(0)
	carry=0.0
	confirm=false
	until=0
	if s.phase=="battle":
		sim.setup(s.rows,C.boss(s.stage,s.rows.size()),C.team(s.rows.size()))
		audio.play_sfx("battle_start")
		audio.play_bgm("battle")
	else:
		audio.play_bgm("prep")

func broadcast():
	if mode=="host": net.sync({"state":s,"speed":speed})

func receive(data:Dictionary):
	if data.has("ping"):
		mark(data.ping)
		return
	if data.has("speed"): speed=data.speed
	if not data.has("state"): return
	var fresh:bool=screen!="game" or s.attempt!=data.state.attempt or s.phase!=data.state.phase
	mode="guest"
	mine=1
	screen="game"
	game.s=data.state
	if fresh: reset_view()

func mark(c:int):
	pings[c]=clock+3.5
	audio.play_sfx("panel")

func remote_action(cmd:Dictionary):
	if mode!="host" or screen!="game" or cmd.get("attempt")!=s.attempt:return
	if cmd.get("op")=="ping":
		if cmd.get("i") is int and cmd.i>=0 and cmd.i<6:mark(cmd.i)
		return
	if game.apply(1,cmd) and s.phase=="battle":reset_view()
	broadcast()

func order(op:String,i:=0,j:=-1):
	var cmd:={"op":op,"i":i,"j":j,"rev":s.revision[mine],"attempt":s.attempt}
	if mode=="guest":net.send(cmd)
	elif not game.apply(mine,cmd):return
	elif s.phase=="battle":reset_view()
	broadcast()
	audio.play_sfx("coin" if op in ["buy","sell"] else "drop")
	selected=-1

func buy(i:int,j:=-1):
	var item:Dictionary=s.offers[mine][i]
	if item.is_empty():return
	var row:Array=s.rows[mine]
	var cost:=Run.price(row,item.id)
	if s.gold[mine]<cost:
		notify_msg("金币不足")
		return
	if cost==2:
		if j<0:j=selected
		if j<0:
			notify_msg("选中旧技能或直接拖到目标，替换保留星级")
			return
	elif Run.owned(row,item.id)<0:
		if j>=0 and not row[j].is_empty():
			notify_msg("请放到空格")
			return
	order("buy",i,j)

func action(key:String):
	audio.play_sfx("click")
	match key:
		"solo","local":start_game(key)
		"lan":
			screen="lan"
			address.show()
		"host":
			if net.host(PORT)==OK:
				mode="host"
				screen="waiting"
				address.hide()
			else:notify_msg("端口 7788 不可用")
		"join":
			if screen!="lan":return
			var ip:=address.text.strip_edges()
			if ip.is_valid_ip_address() and net.join(ip,PORT)==OK:
				screen="connecting"
				address.hide()
			else:notify_msg("请输入房主 IP")
		"quit":quit_game()
		"back":home()
		"home":confirm=true
		"cancel":confirm=false
		"sound":
			muted=not muted
			audio.apply_volumes(0.0 if muted else 0.55,0.35,0.75)
		"roll":order("roll")
		"sell":
			if s.rows[mine].count({})==5:notify_msg("至少保留一个技能")
			else:order("sell",selected)
		"ready":
			order("ready")
			if mode=="local" and s.phase=="shop" and s.ready[mine]: mine=1-mine
		"switch":
			mine=1-mine
			selected=-1
		"speed":
			speed=3 if speed==1 else 1
			if mode=="host":net.sync({"speed":speed})
		"next":
			if sim.result=="win" and s.stage==5:
				start_game(mode)
				return
			game.advance(sim.result=="win")
			if mode=="local":mine=0
			reset_view()
			broadcast()

func cell(r:int,c:int)->Rect2:
	var y:=365 if s.rows.size()==1 else 277+179*r
	return Rect2(194+226*c,y,214,142)

func offer(i:int)->Rect2:
	return Rect2(194+265*i,665,251,178)

func _input(e:InputEvent):
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F11:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
		if screen!="game":home()
		elif selected>=0:selected=-1
		else:confirm=not confirm
	if not (e is InputEventMouseMotion or e is InputEventMouseButton):return
	pointer=e.position
	if not e is InputEventMouseButton:return
	if e.button_index!=MOUSE_BUTTON_LEFT:
		selected=-1
		drag=""
		return
	if e.pressed:
		origin=pointer
		drag=""
		for b in buttons:
			if b[0].has_point(pointer):
				action(b[1])
				return
		if confirm or screen!="game" or s.phase!="shop":return
		for r in s.rows.size():
			for c in 6:
				if not cell(r,c).has_point(pointer):continue
				if r!=mine:
					if mode=="local":action("switch")
					else:
						mark(c)
						if mode=="host":net.sync({"ping":c})
						else:net.send({"op":"ping","i":c,"attempt":s.attempt})
					return
				if s.ready[mine]:return
				if selected>=0 and c!=selected:
					order("move",selected,c)
				elif not s.rows[mine][c].is_empty():
					selected=-1 if selected==c else c
					drag="cell"
				return
		for i in 4:
			if offer(i).has_point(pointer) and not s.ready[mine]:
				drag="offer"
				return
		selected=-1
	elif drag!="":
		var src:=drag
		drag=""
		if screen!="game" or s.phase!="shop" or confirm:return
		var to:=-1
		for c in 6:
			if cell(mine,c).has_point(pointer):to=c
		if src=="cell" and to>=0:
			for c in 6:
				if c!=to and cell(mine,c).has_point(origin):order("move",c,to)
		if src=="offer":
			for i in 4:
				if offer(i).has_point(origin) and (to>=0 or offer(i).has_point(pointer)):buy(i,to)

func _process(delta:float):
	clock+=delta
	if screen=="game" and s.phase=="battle" and sim.result=="":
		carry+=delta*speed
		while carry>=0.1 and sim.result=="":
			carry-=0.1
			sim.step()
			for hit in sim.hits:
				var id:int=hit.r*6+hit.c
				flash[id]=clock
				if hit.act=="enemy":audio.play_sfx("shield_clang",0.04,-11.0)
				if hit.link:
					if clock-last_chime>0.48:
						last_chime=clock
						audio.play_sfx("charge_bumper",0.09,-16.0)
					trigger[id]=clock
					counts[id]+=1
					row_counts[hit.r]+=1
				var pos:=cell(hit.r,hit.c).position+Vector2(161,80) if hit.r>=0 else Vector2(1390 if hit.act=="enemy" else 723,189)
				var col:Color=GOLD if hit.link else WHITE
				if hit.act=="enemy":col=Color("ff967e")
				var prefix:String={"heal":"+","shield":"盾+","burn":"火+","charge":"快","grow":"升","enemy":"−","dot":"火"}.get(hit.act,"")
				if hit.n>0:
					for old in pops:
						if old[1]==pos:old[0]=clock-1
					pops.append([clock,pos,("✦" if hit.link else "")+prefix+str(hit.n),col])
			if sim.result!="":audio.play_sfx("victory" if sim.result=="win" else "defeat")
	while pops and clock-pops[0][0]>0.75:pops.pop_front()
	queue_redraw()

func box(rect:Rect2,col:Color,radius:=14,edge:=Color.TRANSPARENT,width:=1):
	var style:=StyleBoxFlat.new()
	style.set_corner_radius_all(radius)
	style.bg_color=col
	if edge.a:
		style.border_color=edge
		style.set_border_width_all(width)
	draw_style_box(style,rect)

func label(x:float,y:float,msg:String,size:=20,col:=NAVY,bold:=true,w:float=-1,align:=0):
	draw_string(heavy if bold else font,Vector2(x,y),msg,align,w,size,col)

func mid(rect:Rect2,msg:String,size:=20,col:=NAVY):
	label(rect.position.x,rect.get_center().y+size*0.36,msg,size,col,true,rect.size.x,1)

func btn(rect:Rect2,msg:String,key:String,col:=BLUE,ink:=WHITE,enabled:=true,size:=21):
	var hover:=enabled and rect.has_point(pointer)
	if enabled:buttons.append([rect,key])
	box(rect, (col.lightened(0.13) if hover else col) if enabled else EDGE,13,Color(ink,0.24))
	mid(rect,msg,size,ink if enabled else SUB)

func backdrop():
	draw_rect(Rect2(0,0,1600,900),NAVY)
	for i in 130:
		var p:=Vector2(i*233%1600,i*137%900)
		draw_circle(p,1+i%3,Color(WHITE,0.14+0.11*sin(i+clock*1.8)))
	for j in 3:
		draw_arc(Vector2(402,429),275+70*j,0,TAU,120,Color(WHITE,0.06),2,true)
	Art.beast(self,Vector2(404,403),2,2.15,clock,0)
	label(90,107,"R A I D   /   M A T R I X",21,GOLD)
	label(92,734,"一人一行，一起连招。",40,WHITE)
	label(94,784,"六个格子   /   三位首领   /   一条共享生命",21,Color("bed0f6"),false)
	box(Rect2(780,91,730,720),BG,32)
	label(866,217,"RAID MATRIX",61)
	box(Rect2(1320,162,106,56),GOLD,12)
	mid(Rect2(1320,162,106,56),"LITE",27)
	if screen=="title":
		label(871,272,"把相配的技能排在同一列，自动触发搭档的招式。",20,SUB,false)
		btn(Rect2(870,343,550,83),"同屏双人    ·    共用鼠标","local")
		btn(Rect2(870,446,550,83),"局域网双人","lan",TEAL)
		btn(Rect2(870,549,550,83),"单人练习    ·    从左向右连招","solo",WHITE,BLUE)
		btn(Rect2(870,689,240,54),"音效与音乐  "+("关" if muted else "开"),"sound",WHITE,SUB,true,18)
		btn(Rect2(1180,689,240,54),"退出游戏","quit",WHITE,SUB,true,18)
	else:
		label(872,291,"局域网双人     /     UDP 7788",23,BLUE)
		label(872,346,"本机   "+ip_text,17,SUB,false,535)
		if screen=="lan":
			btn(Rect2(870,368,550,68),"创建房间","host")
			label(873,481,"房主 IP",17)
			btn(Rect2(1270,492,150,58),"加入","join",TEAL)
		else:
			label(872,461,"等待搭档加入…" if screen=="waiting" else "正在连接…",32)
		btn(Rect2(870,677,550,63),"返回主界面","back",WHITE,BLUE)
	label(91,862,"PROTOTYPE    /    01",16,Color("a4b6d5"))

func bar(x:int,y:int,w:int,ratio:float,col:Color):
	box(Rect2(x,y,w,17),Color("344666"),8)
	if ratio>0:box(Rect2(x,y,maxf(7,w*clampf(ratio,0,1)),17),col,8)

func arena(battle:bool):
	var n:int=s.rows.size()
	var boss:=C.boss(s.stage,n)
	var hp:int=sim.hp if battle else C.team(n)
	var enemy:int=sim.enemy if battle else boss.hp
	var time:int=sim.tick if battle else 0
	label(42,46,"RAID MATRIX",27)
	box(Rect2(239,19,61,31),GOLD,7)
	mid(Rect2(239,19,61,31),"LITE",16)
	for i in 6:
		var x:=512+i*92
		if i!=5:draw_line(Vector2(x,36),Vector2(x+92,36),EDGE,5)
		draw_circle(Vector2(x,36),20,BLUE if i==s.stage else (TEAL if i<s.stage else EDGE))
		mid(Rect2(x-20,16,40,40),str(i+1),18,WHITE if i<=s.stage else SUB)
	label(1045,43,["外庭","核心"][s.stage%2],17,SUB)
	btn(Rect2(1300,16,109,41),"静音" if not muted else "开声音","sound",WHITE,SUB,true,16)
	btn(Rect2(1421,16,134,41),"返回主页","home",WHITE,SUB,true,16)
	box(Rect2(40,76,1520,184),NAVY,22)
	for i in 36:draw_circle(Vector2(70+i*73%278,92+i*53%147),1.8,Color(WHITE,0.28))
	var h:=maxf(0,1-(clock-float(flash.get(-7,-99)))*5)
	Art.beast(self,Vector2(195,169),s.stage/2,0.84,clock,0.0)
	label(361,135,boss.name,28,WHITE)
	label(361,136,"%d / %d"%[maxi(enemy,0),boss.hp],22,Color("ffb6a8"),true,510,2)
	bar(360,158,511,float(enemy)/boss.hp,Color("ff7966"))
	label(361,216,"灼烧  %d"%sim.burn if battle else "第 %d 战   /   共 6 战"%(s.stage+1),18,Color("ffbb89"))
	label(361,216,("剩余  %.1f 秒"%(60.0-time*0.1)) if battle else "自动战斗",17,Color("cad6f2"),false,510,2)
	draw_line(Vector2(918,108),Vector2(918,226),Color("40506b"),2)
	label(966,135,"团队生命" if n==2 else "生命",26,WHITE)
	label(966,136,"%d / %d"%[maxi(hp,0),C.team(n)],22,Color("8ce6db"),true,546,2)
	bar(966,158,546,float(hp)/C.team(n),Color("44d4b7").lerp(WHITE,h))
	label(966,216,"护盾  %d"%(sim.shield if battle else 0),18,Color("9cd6ff"))
	if battle:label(966,216,"接力  %d 次"%sim.count,18,GOLD,true,546,2)

func skill(rect:Rect2,k:Dictionary,border:Color,shop:bool,hot:=false):
	var x:float=rect.position.x
	var y:float=rect.position.y
	var col:Color=TINT[k.tag]
	box(rect,WHITE,13,border,3 if hot else 1)
	draw_texture_rect(icons[k.icon],Rect2(x+13,y+13,49,49),false)
	label(x+72,y+32,k.name,20)
	label(x+72,y+55,"%.1fs"%(k.cd*0.1)+("   ★%d"%k.lv if k.lv>1 else ""),15,SUB)
	box(Rect2(rect.end.x-43,y+13,31,31),col,8)
	mid(Rect2(rect.end.x-43,y+13,31,31),C.TAG[k.tag],17,WHITE)
	label(x+14,y+88,C.effect(k.act,k.power),18,NAVY)
	if k.aura:label(rect.end.x-99,y+87,"邻格 +%d%%"%k.aura,14,TEAL)
	var need:Color=TINT[k.need]
	box(Rect2(x+10,y+98,rect.size.x-20,32),need.lightened(0.90),7)
	label(x+17,y+120,C.TAG[k.need]+"  ›  "+C.effect(k.bonus,k.value),16,need)
	if shop:
		var idx:=Run.owned(s.rows[mine],k.id)
		var cost:=Run.price(s.rows[mine],k.id)
		var tip:="替换 · 保星" if cost==2 else "购入"
		if idx>=0:tip="升级到 ★%d"%(s.rows[mine][idx].lv+1)
		label(x+15,y+160,tip,17,TEAL if idx<0 else BLUE)
		label(x+14,y+160,"%d 金"%cost,17,Color("a46614"),true,rect.size.x-31,2)

func arrows(rows:Array,r:int,c:int,battle:bool):
	var t:=Sim.target(rows,r,c)
	if t.y>=6:return
	var src:Dictionary=rows[r][c]
	var dst:Dictionary=rows[t.x][t.y]
	if not C.matches(src,dst):return
	var rect:=cell(r,c)
	var solo:=rows.size()==1
	var active:=battle and clock-float(trigger.get(t.x*6+t.y,-2))<0.36
	var col:Color=TINT[src.tag] if not active else Color("ea8d00")
	if solo:
		mid(Rect2(rect.end.x-9,rect.position.y+44,30,50),"▶",15,col)
	else:
		var x:=rect.get_center().x+(-28 if r==0 else 28)
		var dy:=1 if r==0 else -1
		draw_line(Vector2(x,437-16*dy),Vector2(x,437+12*dy),col,5,true)
		draw_colored_polygon(PackedVector2Array([Vector2(x-8,437+7*dy),Vector2(x+8,437+7*dy),Vector2(x,437+18*dy)]),col)
		label(x+12,443,C.TAG[src.tag],15,col)

func connections(rows:Array)->int:
	var n:=0
	for r in rows.size():
		for c in 6:
			var t:=Sim.target(rows,r,c)
			if t.y<6 and C.matches(rows[r][c],rows[t.x][t.y]):n+=1
	return n

func board(battle:bool):
	var rows:Array=s.rows
	var hover:Dictionary={}
	var dst:=-1
	var from:=-1
	if not battle and not s.ready[mine]:
		for i in 4:
			if offer(i).has_point(origin if drag=="offer" else pointer):hover=s.offers[mine][i]
		for c in 6:
			if cell(mine,c).has_point(pointer):dst=c
			if drag=="cell" and cell(mine,c).has_point(origin):from=c
		if from<0:from=selected
		if dst>=0 and (from>=0 or drag=="offer"):
			rows=s.rows.duplicate(true)
			if drag=="offer":
				if hover and Run.owned(rows[mine],hover.id)<0:
					if rows[mine][dst].is_empty(): rows[mine][dst]=hover
					elif not rows[mine].has({}): rows[mine][dst]=C.card(hover.id,rows[mine][dst].lv)
			else:
				var item:Dictionary=rows[mine][from]
				rows[mine][from]=rows[mine][dst]
				rows[mine][dst]=item
	if not battle:
		var links:=connections(s.rows)
		var after:=connections(rows)
		var hint:="接力  %d"%links
		if after!=links: hint+="  →  %d"%after
		label(1290,216,hint,19,GOLD,true,222,2)
	if rows.size()==1:
		label(195,333,"从左向右    /    左卡右上角符号与下一张底部相同即可接力",19,BLUE)
	for r in rows.size():
		var owner:Color=BLUE if r==0 else TEAL
		var y:=cell(r,0).position.y
		var side:=Rect2(40,y,140,142)
		var current:bool=r==mine and not battle
		box(side,owner if current else WHITE,14,owner)
		mid(Rect2(40,y+16,140,38),"P%d"%(r+1),28,WHITE if current else owner)
		var who:="操作中" if current else "搭档"
		if mode=="local":who="操作中" if current else "点击切换"
		if s.ready[r]:who="已就绪"
		if battle:who="接力 %d"%row_counts[r]
		mid(Rect2(40,y+66,140,43),who,18,WHITE if current else owner)
		if not battle and mode=="local" and not current:buttons.append([side,"switch"])
		for c in 6:
			var k:Dictionary=rows[r][c]
			var rect:=cell(r,c)
			var id:=r*6+c
			var hot:=current and (selected==c or dst==c)
			var hint:=false
			if hover and r!=mine:
				hint=C.matches(hover,k) or C.matches(k,hover)
			var edge:Color=GOLD if pings.get(c,-1)>clock else (TEAL if hint else (owner if hot else EDGE))
			if k.is_empty():
				box(rect,Color("e5ebf4"),14,edge if hot or edge==GOLD else Color("cdd9e8"),2)
				mid(rect,"＋",27,Color("9fafc6"))
			else:
				skill(rect,k,edge,false,hot or hint or edge==GOLD)
				var source:Dictionary=rows[1-r][c] if rows.size()==2 else (rows[r][c-1] if c>0 else {})
				if not C.matches(source,k):box(Rect2(rect.position+Vector2(9,96),Vector2(196,35)),Color(WHITE,0.47),7)
				if battle:
					var p:float=1.0-float(sim.cool[r][c])/k.cd
					box(Rect2(rect.position+Vector2(9,134),Vector2(196*p,5)),TINT[k.tag],2)
					if clock-flash.get(id,-1)<0.2:box(rect,Color(WHITE,0.25),14,TINT[k.tag],3)
	for r in rows.size():
		for c in 6:arrows(rows,r,c,battle)

func shop():
	var owner:Color=BLUE if mine==0 else TEAL
	box(Rect2(40,622,1520,251),Color("dfe7f2"),19)
	label(57,704,"P%d 商店"%(mine+1),22,owner)
	label(57,745,"%d 金"%s.gold[mine],26,Color("925818"))
	btn(Rect2(53,782,125,53),"刷新  1 金","roll",WHITE,BLUE,s.gold[mine]>0 and not s.ready[mine],17)
	label(194,651,"点击购买或拖入空格   ·   同名升级" if s.rows[mine].has({}) else "拖到旧技能上替换   ·   同名升级",16,SUB)
	var guide:="上下同列  ·  右上角符号触发对方同符号的底栏" if s.rows.size()==2 else "亮起的底栏可接力"
	if selected>=0:guide="点另一格换位，右键取消"
	label(590,651,guide,16,BLUE)
	for i in 4:
		var k:Dictionary=s.offers[mine][i]
		var rect:=offer(i)
		if k.is_empty():
			box(rect,Color("d7dfeb"),13,EDGE)
			mid(rect,"已购入",20,SUB)
		else:
			var hot:=rect.has_point(pointer) or (drag=="offer" and rect.has_point(origin))
			skill(rect,k,owner if hot else EDGE,true,hot)
	if selected>=0 and not s.rows[mine][selected].is_empty() and not s.ready[mine]:
		btn(Rect2(1270,665,267,58),"出售  +%d 金"%s.rows[mine][selected].lv,"sell",WHITE,RED)
	elif mode=="local":
		btn(Rect2(1270,665,267,58),"切换到 P%d"%(2-mine),"switch",WHITE,owner)
	else:
		mid(Rect2(1260,665,281,58),"点搭档的格子可标记" if mode!="solo" else "选中技能可移动或出售",17,SUB)
	var ready:bool=s.ready[mine]
	btn(Rect2(1270,738,267,105),"取消就绪" if ready else ("开战" if s.rows.size()==1 else "我已就绪"),"ready",owner,WHITE,s.rows[mine].any(func(k):return not k.is_empty()),24)
	if drag=="offer" and pointer.distance_to(origin)>14:
		for i in 4:
			var item:Dictionary=s.offers[mine][i]
			if offer(i).has_point(origin) and item:draw_texture_rect(icons[item.icon],Rect2(pointer-Vector2(32,32),Vector2(64,64)),false,Color(WHITE,0.84))

func report():
	var end:=sim.result!=""
	var won:=sim.result=="win"
	var final:bool=won and s.stage==5
	box(Rect2(40,622,1520,251),NAVY,19)
	var title:="战斗中"
	if end:title=("六战通关" if final else "击破首领") if won else ("时间耗尽" if sim.tick>=600 else "团队倒下")
	label(88,703,title,34,GOLD)
	label(88,754,"%.1f 秒   /   %d 次接力"%[sim.tick*0.1,sim.count],22,WHITE)
	var tip:="响应同列技能时触发接力" if s.rows.size()==2 else "从左向右接力"
	if end:tip=("全程重试 %d 次"%s.losses if final else "每人获得 5 金") if won else "保留构筑，每人补给 2 金"
	label(88,810,tip,18,Color("bfd3ec"))
	label(573,692,"接力最多",18,Color("bfd3ec"))
	var best:int=counts.find(counts.max())
	var top:Dictionary=s.rows[best/6][best%6]
	if counts[best]>0:
		draw_texture_rect(icons[top.icon],Rect2(574,715,73,73),false)
		label(671,743,"P%d  ·  %s   ×%d"%[best/6+1,top.name,counts[best]],25,WHITE)
		label(671,783,"每次  "+C.effect(top.bonus,top.value),18,GOLD)
	else: label(572,750,"未触发",23,WHITE)
	if mode=="guest":
		mid(Rect2(1160,695,330,84),"等待房主继续" if end else "%d 倍速"%speed,22,WHITE)
	elif end:
		btn(Rect2(1160,695,330,84),("再来一局" if final else "进入下一战") if won else "调整阵容","next",GOLD,NAVY)
	else:
		btn(Rect2(1160,695,330,84),"%d ×    切换速度"%speed,"speed",WHITE,NAVY)
	if end:return
	for p in pops:
		var age:float=clock-p[0]
		if age>0.75:continue
		var center:Vector2=p[1]-Vector2(0,age*33)
		box(Rect2(center-Vector2(43,17),Vector2(86,34)),Color(NAVY,0.95-age*0.5),10)
		mid(Rect2(center-Vector2(43,17),Vector2(86,34)),p[2],18,p[3])

func _draw():
	buttons.clear()
	if screen!="game":backdrop()
	else:
		draw_rect(Rect2(0,0,1600,900),BG)
		var battle:bool=s.phase=="battle"
		arena(battle)
		board(battle)
		if battle:report()
		else:shop()
	if confirm:
		buttons.clear()
		draw_rect(Rect2(0,0,1600,900),Color(NAVY,0.65))
		box(Rect2(500,330,600,240),WHITE,24)
		mid(Rect2(500,360,600,76),"退出当前对局？",27)
		btn(Rect2(550,466,234,60),"继续","cancel")
		btn(Rect2(815,466,234,60),"返回主页","back",RED)
	if clock<until:
		box(Rect2(480,77,640,55),GOLD,12)
		mid(Rect2(480,77,640,55),prompt)
