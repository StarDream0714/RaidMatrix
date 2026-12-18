extends SceneTree
const Run=preload("res://lite/run.gd")
const C=preload("res://lite/cards.gd")
const Sim=preload("res://lite/sim.gd")
var failed:=0
func check(ok:bool,what:String):
	if not ok:
		printerr("FAIL ",what)
		failed+=1

func battle(rows:Array,i:int,links:=true):
	var b:=Sim.new()
	b.setup(rows,C.boss(i,rows.size()),C.team(rows.size()),links)
	while b.result=="": b.step()
	return b

func score(rows:Array) -> int:
	var total:=0
	for r in rows.size():
		for c in 6:
			var t:=Sim.target(rows,r,c)
			if t.y<6 and C.matches(rows[r][c],rows[t.x][t.y]): total+=1
	return total

func buy(run,r,independent:=false):
	var row:Array=run.s.rows[r]
	while run.s.gold[r]>=3:
		var best:=-1.0
		var pick:=[]
		for i in 4:
			var item:Dictionary=run.s.offers[r][i]
			if item.is_empty():continue
			var pos:=Run.owned(row,item.id)
			if pos!=-1:
				if best<1:
					pick=[i,pos]
					best=1
				continue
			for j in 6:
				if not row[j].is_empty(): continue
				var t:=Sim.target(run.s.rows,r,j)
				var val:=0.0
				if independent:
					# 不看搭档，优先同名升级，再选约 20 秒内单卡的基础输出。
					var factor:=10.0 if item.act=="burn" else (0.65 if item.act in ["shield","heal"] else 1.0)
					val=item.power*factor/item.cd*0.4
				elif t.y<6:
					var other:Dictionary=run.s.rows[t.x][t.y]
					val=int(C.matches(item,other))+int(C.matches(other,item))
				if val>best:
					best=val
					pick=[i,j]
		if pick.is_empty():
			if run.s.gold[r]<=3: break
			if not run.apply(r,{"op":"roll","rev":run.s.revision[r]}):
				check(false,"roll")
				break
		else:
			var cmd:={"op":"buy","rev":run.s.revision[r],"i":pick[0],"j":pick[1]}
			if not run.apply(r,cmd):
				check(false,"buy")
				break
			check(not run.apply(r,cmd),"repeat")
	if independent:return
	for i in 5:
		for j in range(i+1,6):
			var old:=score(run.s.rows)
			swap(row,i,j)
			if score(run.s.rows)<=old:swap(row,i,j)

func swap(row,i,j):
	var v=row[i]
	row[i]=row[j]
	row[j]=v

func _init():
	for i in C.LIST.size():
		var k:=C.card(i)
		check(ResourceLoader.exists("res://assets/item_icons/item_"+k.icon+".png"),k.name)
	var q:=Run.new()
	q.start(2,713)
	check(q.apply(0,{"op":"ready","rev":0}) and not q.apply(0,{"op":"sell","rev":1}),"lock")
	check(q.apply(1,{"op":"ready","rev":0}) and q.s.phase=="battle","ready")
	var a=battle(q.s.rows,0)
	var b=battle(q.s.rows,0)
	check(a.count>0 and a.tick==b.tick and a.hp==b.hp and a.enemy==b.enemy,"replay")
	q.start(2,43)
	var row:Array=q.s.rows[0]
	for i in range(2,6):row[i]=C.card(i,3)
	q.s.offers[0][0]=C.card(23)
	check(q.apply(0,{"op":"buy","rev":0,"i":0,"j":5}) and row[5].lv==3 and row[5].id==23 and q.s.gold[0]==5,"replace")
	check(q.apply(0,{"op":"move","rev":1,"i":5,"j":4}) and row[4].id==23,"swap")
	check(q.apply(0,{"op":"sell","rev":2,"i":4}) and row[4].is_empty() and q.s.gold[0]==8,"sell")
	q.s.offers[0][0]=C.card(2)
	check(q.apply(0,{"op":"buy","rev":3,"i":0,"j":4}) and row[2].lv==4 and row[4].is_empty(),"upgrade")
	var copy:Array=q.s.rows.duplicate(true)
	var demo=battle(q.s.rows,4)
	check(copy==q.s.rows and demo.tick<=600,"immutable")
	var left:=[C.card(0),{},{},{},{},{}]
	var right:=[C.card(10),{},{},{},{},{}]
	var trial:=Sim.new()
	trial.setup([left,right],C.boss(0,2),520)
	for t in 19:trial.step()
	check(trial.count==2 and trial.enemy==1345,"two-way")
	trial.setup([left,right],C.boss(0,2),520,false)
	for t in 19:trial.step()
	check(trial.count==0 and trial.enemy==1385,"off")
	var n:=int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() else 60
	for players in [1,2]:
		var wins:=[0,0,0,0,0,0]
		var off:=wins.duplicate()
		var mix:=wins.duplicate()
		var passed:=wins.duplicate()
		var ticks:=wins.duplicate()
		var events:=wins.duplicate()
		for seed_id in n:
			q.start(players,7331+seed_id*127)
			var clean:=true
			for i in 6:
				for r in players: buy(q,r)
				var rows:Array=q.s.rows
				var sim=battle(rows,i)
				wins[i]+=int(sim.result=="win")
				ticks[i]+=sim.tick
				events[i]+=sim.count
				clean=clean and sim.result=="win"
				passed[i]+=int(clean)
				off[i]+=int(battle(rows,i,false).result=="win")
				var alt:=rows.duplicate(true)
				alt.back().append(alt.back().pop_front())
				mix[i]+=int(battle(alt,i).result=="win")
				q.advance(true)
		print("players ",players," n ",n," wins ",wins," rotate ",mix," disabled ",off," clean ",passed," ticks ",ticks," links ",events)
	var solo_buy:=[0,0,0,0,0,0]
	var together:=solo_buy.duplicate()
	for seed_id in n:
		q.start(2,7331+seed_id*127)
		for i in 6:
			for r in 2: buy(q,r,true)
			var rows:Array=q.s.rows
			solo_buy[i]+=int(battle(rows,i).result=="win")
			# 不改变技能和星级，只交换副行中一对位置，取接力最多的方案。
			var best:=score(rows)
			var chosen:=rows
			for j in 5:
				for k in range(j+1,6):
					swap(rows[1],j,k)
					var value:=score(rows)
					if value>best:
						best=value
						chosen=rows.duplicate(true)
					swap(rows[1],j,k)
			together[i]+=int(battle(chosen,i).result=="win")
			q.advance(true)
	print("independent ",solo_buy," one swap ",together)
	print("ERRORS ",failed)
	quit(failed)
