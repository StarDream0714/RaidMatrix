'use strict';
const $=q=>document.querySelector(q),{heroes:H,bosses:B}=Raid, {urls,colors}=Art
const key='raid-matrix-h5-11', clone=o=>JSON.parse(JSON.stringify(o)), gold='<i class="coin"></i>'
const idle=()=>({...Camp.start(),phase:'home'})
let s=idle(),lobby=true,guild=Guild.fresh(),tier=0,variant=0,offline=false,pick=-1,swap=false,historyList=[],game=null,pause=false,speed=1,sound=true,tid,pending=false
try{
 const raw=localStorage.getItem(key)??localStorage.getItem('raid-matrix-h5-10')
 if(raw!==null){
  const saved=JSON.parse(raw),t=saved?.s
  if(!saved?.guild||![10,11].includes(saved.version??10)||t?.board?.length!==6||t.round<0||t.round>8||!t.board.every(c=>c.length===2&&c.every(h=>!h||H[h.id]))||!t.relics.every(i=>Camp.relics[i]))throw Error('save')
  ;({s,sound,speed,guild,lobby,tier,variant}=saved)
  if(saved.prefs?.fx===100&&!saved.prefs.fxSet)delete saved.prefs.fx
  Object.assign(prefs,saved.prefs)
  document.documentElement.classList.toggle('simple',prefs.simple)
 }
}catch{offline=true}
function save(){
 if(offline||lesson)return
 try{localStorage.setItem(key,JSON.stringify({version:11,prefs,s,sound,speed,guild,lobby,tier,variant}))}catch{offline=true}
}
function toast(t){
 $('#toast').textContent=T(t)
 clearTimeout(tid);tid=setTimeout(()=>$('#toast').textContent='',1700)
}
const enemy=()=>Raid.enemy(s.round,s.elite,s.difficulty),act=()=>Math.floor(s.round/3)
const who=n=>n<0?null:n<12?s.board[n>>1][n%2]:Camp.offers(s)[n-12]==null?null:{id:Camp.offers(s)[n-12],lv:Camp.level(s)}
const img=id=>'<img src="'+urls[id]+'" alt="">'
const attr=(n,id)=>'data-pos="'+n+'" style="--a:'+(colors[id]||'#fff')+'"'
const coin=n=>'<i>'+gold+n+'</i>'
function icon(){
 $('#audio').innerHTML='<svg width="19" height="19" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2" fill="none" stroke-linecap="round"><path d="M3 9h4l5-5v16l-5-5H3z" fill="currentColor"/><path d="'+(sound?'M16 8q3 4 0 8M19 5q6 7 0 14':'M16 9l6 6m-6 0 6-6')+'"/></svg>'
}
const poolHP=()=>s.maxHp+(s.relics.includes(20)&&s.board.filter(c=>c[0]).length===1?80:0)
function updateHP(hp,shield,blood){
 const max=game?.maxHp||poolHP()
 $('#life').style.width=hp*100/max+'%';$('#health').textContent=Math.ceil(hp)+' / '+max
 teamShield=Math.ceil(shield)
 $('#shield').innerHTML=teamShield>0?glyph('guard',teamShield):''
 $('#monster').style.width=blood*100/enemy().hp+'%';$('#blood').textContent=Math.ceil(blood)+' / '+enemy().hp
}
function tip(id,text){
 if(lesson||lobby||game||guild.tips?.includes(id))return
 ;(guild.tips??=[]).push(id)
 $('#notice').textContent=T(text)
 save()
}
function render(){
 let b=enemy()
 icon()
 const fighting=!!game&&s.phase==='camp'
 $('main').classList.toggle('fighting',fighting)
 const team=$('.team')
 if(fighting)$('#left h2').prepend(team)
 else $('#field').append(team)
 $('#trail').innerHTML=T(Camp.regions[act()]+' '+(act()+1)+'-'+(s.round%3+1)+'<span>'+B.map((_,j)=>'<em class="'+(j<s.round?'done':j===s.round?'now':'')+'"></em>').join('')+'</span>')
 $('#boss').textContent=T((s.elite?'精英·':'')+b.name)
 const mains=s.board.filter(c=>c[0]).length,rule=s.relics.find(n=>n>=22||n>=20&&n===mains+19)??s.relics.find(n=>n>=20)
 $('#kit').textContent=T(rule==null?'✦ 遗物 '+s.relics.length:'✦ '+Camp.relics[rule][0]+(rule<22?(mains===rule-19?' ✓':' '+mains+'/'+(rule-19)):rule===28?' +'+10*s.gold+'%':''))
 if(!lesson&&s.relics.length)$('#kit').innerHTML=emblem('relic',rule??s.relics.at(-1))+$('#kit').textContent.slice(2)
 if(fighting&&!lesson)$('#kit').textContent=T('✦ 遗物')
 $('#clock').textContent=T('每 '+b.cd+'s')
 $('#go').disabled=false
 $('#hint').hidden=!!game||s.phase!=='camp'
 $('#stacks').innerHTML=''
 $('#hint').innerHTML=T(gloss(b.hint.replace('；','，')))
 if(!game||!index)updateHP(poolHP(),(s.captain===0?20:0)+(s.relics.includes(4)?12*s.board.filter(c=>c[1]).length:0),b.hp)
 $('#count').textContent=T((s.difficulty?'进阶 '+s.difficulty+' · ':'')+s.board.filter(x=>x[0]).length+' / 6')
 const levels=Raid.levels(s.board.map(c=>c[0]),s.board.map(c=>c[1]),new Set(s.relics))
 $('#board').innerHTML=T('<svg id="wires" viewBox="0 0 300 200" preserveAspectRatio="none" aria-hidden="true"></svg>'+s.board.map(([m,a],j)=>{
  let k=j*2,bonus=levels[j]-m?.lv
  if(!m)return '<div class="slot"><button class="unit empty" data-pos="'+k+'"><strong>+</strong>空位</button></div>'
  return '<div class="slot full" style="--a:'+colors[m.id]+'"><button class="unit" '+attr(k,m.id)+'>'+(m.cap?'<i class="crown">♛</i>':'')+img(m.id)+'<strong>'+H[m.id].name+'<small>Lv.'+m.lv+(bonus?' +'+bonus:'')+'</small></strong><b style="width:0"></b></button>'+
   '<button class="support '+(!a?'empty':'')+'" '+attr(k+1,a?.id)+'>'+(a?img(a.id)+H[a.id].name+' Lv.'+a.lv:'＋ 支援')+'</button></div>'
 }).join(''))
 $('#undo').hidden=!!game;$('#undo').disabled=!historyList.length
 const panel=$('#panel'),head=$('#shophead')
 $('#go').textContent=T(game?(pause?'继续战斗':'暂停战斗'):'开始讨伐  ▶')
 $('#notice').innerHTML=T(game?'战斗中 · <i id="time">0.0</i> / 45 秒':pick<0?'拖动换位 · 下格支援 · 同名合并':'点亮格放置，或点返回取消')
 if(lesson){coach();if(!game)return}
 if(game){
  head.innerHTML=T('<i>◆</i>战斗统计<span></span><button id="rate">速度 ×'+speed+'</button>')
  panel.innerHTML=T('<div class="report">'+stats()+'</div>');return
 }
 const cost=coin(Camp.price(s)),tab=s.extra?'<button id="tab">'+(s.special?'招募所':'专卖店')+' ⇄</button>':''
 if(pick<0){
  markRetry()
  if(!s.review&&s.phase==='camp'){
   if(mains===6)tip('full','满员了 · 拖到下格做支援')
   else if(!s.round)tip('shop','拖到空位上阵')
  }
  head.innerHTML=T('<i>◆</i>'+(s.special?Camp.stores[s.store][0]:'招募所')+' '+coin(s.gold)+'<span></span>'+tab+(s.special?'':'<button id="roll">⟳ 刷新 '+(Camp.fee(s)?coin(1):'免费')+'</button>'))
  if(s.special&&s.store===7){
   panel.innerHTML=T(s.extra.map((v,j)=>'<button class="offer relic" data-buy="'+j+'" '+(s.gold<5?'disabled':'')+'><i>'+emblem('relic',v)+Camp.relics[v][0]+'</i><small>'+gloss(Camp.relics[v][1])+'</small>'+coin(5)+'</button>').join(''))
   return
  }
  panel.innerHTML=T(Camp.offers(s).map((id,j)=>{
   if(id==null)return '<button class="offer" disabled>已招募</button>'
   let tag=!s.special&&s.lock===j?'锁定':Camp.level(s)>1?'Lv.2':s.board.flat().some(x=>x?.id===id)?'可升级':''
   return '<button class="offer live" '+attr(12+j,id)+'>'+img(id)+'<b>'+H[id].name+'</b><small>'+glyph(school(id),ink[school(id)][1])+'</small><strong>'+cost+'</strong>'+(tag?'<span class="tag">'+tag+'</span>':'')+'</button>'
  }).join(''))
  return
 }
 const {id,lv,cap}=who(pick), h=H[id],inShop=pick>=12,leader=s.board[pick>>1]?.[0]?.cap
 head.innerHTML=T('<i>◆</i>'+(inShop?'招募 '+cost+' / '+coin(s.gold):swap?'选择换位目标':pick%2?'支援成员':cap?'远征队长':'主战成员')+'<span></span>'+(inShop&&!s.special?'<button id="lock">'+(s.lock===pick-12?'解锁':'锁定此卡')+'</button>':'')+'<button id="back">返回</button>')
 let actions=inShop||lesson?'':(pick%2?'':'<button id="swap">'+(swap?'取消换位':'整组换位')+'</button>')+(!leader&&s.board[pick>>1][1]?'<button id="flip">主援互换</button>':'')
 panel.innerHTML=T('<div class="info" style="--a:'+colors[id]+'"><div>'+img(id)+h.name+' Lv.'+lv+(who(pick).power?'　成长 +'+who(pick).power:'')+'</div><p>'+mainText(h,pick<12&&pick%2===0?levels[pick>>1]:lv)+'</p><p>'+(cap?'<b>队长</b>'+gloss(Camp.talents[id]):supportText(h,lv+Number(s.relics.includes(13)),s.relics.includes(13)))+'</p>'+(actions?'<div class="line">'+actions+'</div>':'')+'</div>')
 links(pick)
 if(inShop&&s.board.flat().some(x=>x?.id===id))tip('merge','同名合并升级 · 下格可支援')
 if(!inShop&&!cap)tip('sell','拖回商店遣散 · 可撤回')
 document.querySelectorAll('[data-pos]').forEach(el=>{
  let n=+el.dataset.pos
  if(n===pick)el.classList.add('focus')
  else if(!Camp.move(clone(s),pick,swap?n&~1:n,swap)){
   el.classList.add('target')
   if(!swap&&who(n)?.id===id)el.dataset.up=T('升至 '+(lv+who(n).lv))
  }
 })
}
function cancel(){pick=-1;swap=false}
function change(fn,clip='coin'){
 const prev=clone(s),err=fn()
 if(err){toast(err);return}
 historyList.push(prev);delete s.review;cancel();save();render()
 if(clip!=='sell'){
  const old=edges(prev.board)
  if(Object.keys(edges(s.board)).some(k=>!old[k]))clip='chain'
  else if(s.board.some((c,i)=>c[1]&&!prev.board[i][1]))clip='pair'
 }
 mix.fx(clip)
}
function choose(n){
 if(game||s.phase!=='camp')return
 if(lesson){
  if(lessonMove(pick,n))return trainMove(pick,n)
  pick=pick===n||!who(n)?-1:n;render();return
 }
 if(n===pick){cancel();render();return}
 if(pick<0||n>=12){
  if(!who(n)){toast('先选一名冒险者');return}
  pick=n;swap=false;mix.fx('coin',.29);render()
 }else place(pick,n)
}
const power=t=>t.board.flat().reduce((a,h)=>a+(h?.power||0),0)
function place(from,to,group=swap){
 if(lesson)return trainMove(from,to)
 if(from===to||to>=12)return
 const a=who(from),b=who(to)
 const before=power(s)
 const msg=group?'整组换位':a.id===b?.id?'同名升阶 · Lv.'+(a.lv+b.lv):to%2||b?'阵容调整':'主战上阵'
 change(()=>{let err=Camp.move(s,from,group?to&~1:to,group);if(!err){
  if(group||a.id!==b?.id){if(!group&&(to%2||b))playtest.hit('support');else if(from<12)playtest.hit('move')}
  toast(msg+(power(s)>before?' · 机械成长 +'+(power(s)-before):''))}return err},!group&&a.id===b?.id?'level':from>=12&&!b&&to%2===0?'coin':'link')
}
let drag
const groupDrag=(from,to)=>from<12&&from%2===0&&(to%2===0||swap&&pick===from)
// Slots use pointer events. Suppress the browser's follow-up touch gesture after a drag.
$('#desk').addEventListener('touchstart',e=>{if(e.target.closest('[data-pos]'))e.preventDefault()},{passive:false})
document.addEventListener('pointerdown',e=>{
 let btn=e.target.closest('[data-pos]')
 if(paper.open||!btn||!e.isPrimary||e.button||s.phase!=='camp')return
 if(game){
  if(lesson&&who(+btn.dataset.pos))inspectLesson(+btn.dataset.pos)
  return
 }
 $('#toast').textContent=''
 e.preventDefault()
 drag={x:e.clientX,y:e.clientY,n:+btn.dataset.pos}
})
document.addEventListener('pointermove',e=>{
 if(!drag||!e.isPrimary||!who(drag.n))return
 if(!drag.ghost&&Math.hypot(e.clientX-drag.x,e.clientY-drag.y)>(e.pointerType==='touch'?10:7)){
  const g=drag.ghost=new Image();g.id='ghost';g.src=urls[who(drag.n).id];document.body.append(g)
 }
 if(drag.ghost){
  drag.ghost.style.left=e.clientX+'px';drag.ghost.style.top=(e.clientY-(e.pointerType==='touch'?22:0))+'px'
  document.querySelector('.hover')?.classList.remove('hover')
  const over=document.elementFromPoint(e.clientX,e.clientY)
  const sale=drag.n<12&&!lesson
  const spot=$('#right')
  spot.classList.toggle('selling',sale)
  spot.classList.toggle('drop',sale&&spot.contains(over))
  if(sale){
   const h=who(drag.n)
   spot.dataset.sell=T(h.cap?'队长不可遣散':(spot.contains(over)?'松手遣散 ':'拖到这里遣散 ')+H[h.id].name+'　+'+h.lv+' 金')
   if(spot.contains(over)){links();$('#notice').textContent=T(h.cap?'队长不可遣散':'松手后可撤回');return}
  }
  const hover=over?.closest('#board button')
  if(!hover){links();$('#notice').textContent=T('拖到亮格预览联动');return}
  const n=+hover.dataset.pos,src=who(drag.n),dst=who(n),t=clone(s),group=groupDrag(drag.n,n)
  if(lesson&&!lessonMove(drag.n,n)){links();$('#notice').textContent=T('请按演练提示放置');return}
  const err=Camp.move(t,drag.n,group?n&~1:n,group)
  if(err){links();$('#notice').textContent=T(err);return}
  hover.classList.add('hover')
  const op=group?'整组换位':src.id===dst?.id?'升至 Lv.'+(src.lv+dst.lv):dst||n%2?'调整支援':'独立上阵'
  const gain=power(t)-power(s)
  $('#notice').textContent=T(op+(gain?' · 成长 +'+gain:'')+links(group?n&~1:n,t))
 }
})
// Direction matters for the diff, even if two heroes share a line.
function edges(board){
 const out={}
 board.forEach(([m],i)=>{
  if(!m)return
  const id=m.id,adj=Raid.near(i)
  if(id===5&&adj.length===2)out[i+':corner']=[i,i,'背刺']
  for(const j of adj){
   const [b,a]=board[j]
   const tag=!b?(id===15?'独行':''):id===4?'加速':id===6?'增伤':id===7?'霜刃':id===10?'闪电':id===17?'成长':
    id===12&&fuels(board,j,true)?'火花':id===14&&fuels(board,j,false)?'调和':''
   const key=i+':'+j+':'+id+':'+b?.id
   if(tag)out[key+tag]=[i,j,tag]
   if(b&&(id===18||sources(board,i).includes(18)))out[key+'勇者']=[i,j,'并肩']
   if(b&&s.relics.includes(22)&&b.id===id)out[key+'双生']=[i,j,'双生']
   if(b&&s.relics.includes(23)&&j===i+1&&board[i][1])out[key+'镜像']=[i,j,'镜像']
  }
 })
 return out
}
function wire(i,j,cls){
 if(i===j)return ''
 const x=n=>50+100*(n%3),y=n=>50+100*Math.floor(n/3)
 const dx=x(j)-x(i),dy=y(j)-y(i),off=cls==='broken'?-5:cls==='added'?5:0
 const a=x(i)+(dy?off:0),b=y(i)+(dx?off:0)
 const start=cls==='pulse'?.12:.31
 const line='<path d="M'+(a+dx*start)+' '+(b+dy*start)+'l'+dx*(1-2*start)+' '+dy*(1-2*start)+'"/>'
 return '<g class="'+cls+'">'+line+line+'<circle cx="'+(a+dx/2)+'" cy="'+(b+dy/2)+'" r="3.6"/></g>'
}
function links(n=-1,preview=null){
 const lines=$('#wires')
 if(!lines)return
 const old=edges(s.board),now=preview?edges(preview.board):old,focus=n>>1
 const classes=new Map(),tags=new Set()
 let html='',add=0,drop=0
 for(const key of new Set([...Object.keys(old),...Object.keys(now)])){
  const [a,b,tag]=old[key]||now[key]
  const kind=!now[key]?'broken':!old[key]?'added':'linked'
  if(kind==='linked'&&(n<0||n>=12||n%2&&tag!=='镜像'&&tag!=='并肩'||a!==focus&&b!==focus))continue
  if(kind==='added')add++
  if(kind==='broken')drop++
  else tags.add(tag)
  for(const j of [a,b])if(!classes.has(j)||kind==='added'||classes.get(j)==='linked')classes.set(j,kind)
  html+=wire(a,b,kind)
 }
 lines.innerHTML=html
 document.querySelectorAll('.slot').forEach((el,i)=>{
  el.classList.remove('linked','added','broken')
  if(classes.has(i))el.classList.add(classes.get(i))
 })
 if(preview)return (add?'　+'+add+' 联动':'')+(drop?'　−'+drop+' 联动':'')
 if(tags.size)$('#notice').textContent=T('联动 · '+[...tags].join(' / '))
}
function pulse(i,j){
 const el=$('#wires')
 el.insertAdjacentHTML('beforeend',wire(i,j,'pulse'))
 const path=el.lastElementChild
 setTimeout(()=>path?.remove(),510)
}
function endDrag(){
 if(!drag)return
 $('#right').classList.remove('selling','drop')
 const moving=drag?.ghost
 moving?.remove();drag=null
 if(moving){
  $('#notice').textContent=T(pick<0?'拖动换位 · 下格支援 · 同名合并':'点亮格放置，或点返回取消')
  links(pick)
  if(lesson&&pick<0)coach()
 }
 document.querySelector('.hover')?.classList.remove('hover')
}
document.addEventListener('pointercancel',endDrag)
document.addEventListener('pointerup',e=>{
 if(!drag||!e.isPrimary)return
 const {n,ghost}=drag,over=document.elementFromPoint(e.clientX,e.clientY)
 endDrag()
 if(ghost&&n<12&&!lesson&&$('#right').contains(over)){
  const h=who(n)
  if(h.cap)return toast('队长不可遣散')
  change(()=>Camp.sell(s,n),'sell');toast('遣散 '+H[h.id].name+'　+'+h.lv+' 金')
  return
 }
 const to=over?.closest('[data-pos]')
 if(!to)return
 if(ghost){if(n!==pick)swap=false;place(n,+to.dataset.pos,groupDrag(n,+to.dataset.pos))}
 else if(n===+to.dataset.pos)choose(n)
})
const canvas=$('#view'), ctx=canvas.getContext('2d'),paper=$('dialog')
let teamShield=0,elapsed=0,index=0,loc=[],order=[],hit=[],effects=[],last=0,summary=[]
function stats(){
 return s.board.map(([m],i)=>{
  if(!m)return ''
  const v=summary[i]
  return '<div class="bars">'+img(m.id)+'<strong>'+H[m.id].name+'</strong><span>'+glyph('hit',Math.round(v.dmg))+' '+glyph('guard',Math.round(v.shield))+' '+glyph('heal',Math.round(v.heal))+'</span></div>'
 }).join('')
}
function play(){
 if(s.phase!=='camp')return
 if(game){pause=!pause;mix.sync();$('#go').textContent=T(pause?'继续战斗':'暂停战斗');return}
 $('#toast').textContent='';cancel();delete s.review;mix.fx(s.round%3===2?'bossIn':'link');game=Raid.fight(s.board,s.round,s)
 elapsed=index=0;pause=false;mix.sync();hit=[];effects=[]
 summary=s.board.map(()=>({dmg:0,heal:0,shield:0}))
 order=s.board.map((_,j)=>[0,...game.events.filter(e=>e.i===j).map(e=>e.t)])
 render()
}
function action(e){
 const {i,hp,shield,dmg}=e
 roleNumbers(e,summary)
 summary=e.totals
 const foe=i===-1
 updateHP(hp,shield,e.enemy)
 if(i>=0){
  hit[i]=elapsed
  if(e.parts.heal)hit[8]=elapsed
  if(!prefs.simple&&e.aid)$('[data-pos="'+(i*2+1)+'"]').animate?.([{background:'#387663',color:'#fff'},{}],370)
  for(const {to,amount,tag} of e.links||[]){
   if(prefs.simple)continue
   pulse(i,to)
   if(tag==='闪电')hit[9]=elapsed
   $('[data-pos="'+(to*2)+'"]').animate?.([{boxShadow:'inset 0 0 18px #6effed'},{}],400)
   hit[to]=elapsed

   if(tag!=='调和')effects.push({t:elapsed,x:loc[to],to:.78,c:'#ffdd7a'})
  }
  const m=s.board[i][0]
  order[i].shift()

  if(dmg)effects.push({t:elapsed,x:loc[i],to:.78,c:colors[m.id]})

 }else if(foe){
  hit[6]=elapsed;effects.push({t:elapsed,x:.78,to:.31,c:'#ff8d88'})

 }else hit[7]=elapsed
 burst(e)
 $('#stacks').innerHTML=T((e.fire?glyph('fire',e.fire):'')+(e.poison?glyph('poison',e.poison):''))

}
function dialog(html){$('#paper').innerHTML=T(html);if(!paper.open)paper.showModal();paper.scrollTop=0}
const relicLine=()=>s.relics.map(id=>Camp.relics[id][0]).join(' · ')
function result(win){
 if(lesson)return lessonResult(win)
 const prior=Guild.badges(guild).map(b=>b[1])
 Guild.record(guild,s,win)
 logBattle()
 if(!win)playtest.hit('loss')
 if(s.phase==='clear'||!win&&!s.retries)playtest.hit('finish')
 if(win)Guild.earn(guild,s,game.events)
 if(s.payout.unlock)tier=guild.tier
 s.report={damage:game.stats.reduce((n,a)=>n+a.dmg,0),links:game.events.reduce((n,e)=>n+(e.links?.length||0),0),stats:game.stats,time:game.time,enemy:game.events.at(-1)?.enemy||0}
 if(!win){
  const last=game.events.at(-1)
  s.report.timeout=last?.hp>0
  if(last?.i===-1&&!s.report.timeout)s.report.strike={raw:last.dmg,block:Math.round(last.parts?.absorb||0)}
  s.report.observation=observation(game.events)
 }
 const badges=Guild.badges(guild).filter((b,i)=>b[1]&&!prior[i])
 if(badges.length)s.report.badge=badges.map(b=>b[0]).join(' · ')
 if(win){
  const star=highlight(game.events,game.stats)
  if(s.phase==='clear'||s.previous||star!==s.log.star)s.report.star=star
  s.log.star=star
  Camp.collect(s);celebrate(s.phase==='clear'?'clear':s.payout.rewards.length?'guildUp':badges.length?'badge':'level')
 }
 else mix.fx('block',.95)
 mix.sync();save();outcome()
}
function scene(html){
 $('main').classList.add('between')
 $('main').classList.remove('fighting')
 $('#field').append($('.team'))
 $('#journey').innerHTML=T(html)
 $('#journey').scrollTop=0
}
function outcome(){
 const {time}=s.report,win=s.phase!=='lost',end=s.phase==='clear',again=s.retries>0
 summary=s.report.stats
 const pay=s.payout
 const award=s.report.badge?'<div class="star">★ '+s.report.badge+'</div>':''
 const rewardText=pay?award+'<div class="earn">声望 +'+pay.xp+'　·　本局 +'+s.earned+(s.report.links?'　·　联动 '+s.report.links+' 次':'')+[...pay.rewards,pay.unlock].filter(Boolean).map(x=>'<br>✦ '+x).join('')+'</div>':''
 if(!win)return dialog(defeat(again,typeof window.RaidReward==='function',rewardText))
 if(s.paid==null){Camp.collect(s);save()}
 const next=['前往奇遇','挑选商店','选择遗物'][s.round%3]
 const best=Math.max(1,...summary.map(a=>a.dmg))
 const team=s.board.map(([m],i)=>m?'<div class="resultUnit" style="--share:'+100*summary[i].dmg/best+'%;--a:'+colors[m.id]+'">'+img(m.id)+'<div>'+H[m.id].name+'<small>'+glyph('hit',Math.round(summary[i].dmg))+glyph('guard',Math.round(summary[i].shield))+glyph('heal',Math.round(summary[i].heal))+'</small></div></div>':'').join('')
 const results='<div class="resultTeam">'+team+'</div>'
 const compact=matchMedia('(max-height:770px) and (orientation:portrait)').matches
 scene('<div class="sceneTitle"><h3>'+(end?'远征凯旋':'讨伐成功')+'</h3><b class="loot">'+coin('+'+s.paid)+'　共 '+s.gold+' 金</b></div>'+
 '<p class="subline">'+enemy().name+' · '+time.toFixed(1)+' 秒　'+(end?'九战通关 · 精英 '+s.elites:(s.round+1)+' / 9 战')+'</p>'+(s.report.star?'<div class="star">'+s.report.star+'</div>':'')+(compact?'<details class="showStats"><summary>本场战绩　›</summary>'+results+'</details>':results)+rewardText+
 guildBar()+(end&&guild.recent?.length?'<div class="line"><button id="card">远征纪念卡</button><button id="again">同队长再战</button></div>':'')+'<div class="line"><button id="peek">查看阵容</button><button class="primary" id="'+(end?'reset':'next')+'">'+(end?'返回公会':next+'　▶')+'</button></div>')
}
async function ad(){
 if(pending||s.phase!=='lost'||!s.retries||typeof window.RaidReward!=='function')return
 pending=true
 $('#adnote').textContent=T('等待播放完成…')
 paper.querySelectorAll('button').forEach(b=>b.disabled=true)
 let ok=false,timer
 try{ok=await Promise.race([window.RaidReward('last-stand'),new Promise(r=>timer=setTimeout(r,120000))])===true}catch{}finally{clearTimeout(timer)}
 pending=false
 if(ok)return buttons.retry(true)
 outcome();$('#adnote').textContent=T('未完成观看，未消耗机会。')
}
function route(){
 const phase=s.phase
 if(lobby||phase==='home')return home()
 if(phase==='camp')return
 if(['clear','won','lost'].includes(phase))return outcome()
 let title,note,rows
 switch(phase){
  case 'relic':
   title='选择遗物';note='本次远征生效 · '+H[s.captain].name+'带队'
   rows=s.options.map(i=>[(s.round===0?(i>=20?'变阵':i>=16?'成长':'战斗')+' · ':'')+Camp.relics[i][0],gloss(Camp.relics[i][1]),false,emblem('relic',i)]);break
  case 'event':
   title=Camp.incidents[s.event];note='路边奇遇 · 择一'
   rows=Camp.choices(s).map(([a,b,,d,icon])=>[a,gloss(b),d,icon==null?emblem('relic',s.prize):emblem('event',icon)]);break
  case 'path':
   title='岔路口';note='本幕第二战 · '+B[s.round].name
   rows=[false,true].map(elite=>{
    const b=Raid.enemy(s.round,elite,s.difficulty)
    return [elite?'精英　+4 金　+1 声望':'普通 · 稳步前行','♥ '+b.hp+' 生命　'+b.cd+' 秒<br>'+gloss(b.hint.replace('精英·','')),false,'<img src="'+Art.mobs[s.round].toDataURL()+'">']
   });break
  case 'market':
   title='选择专卖店';note=B[s.round].name+' · '+gloss(enemy().hint)
   rows=s.options.map(i=>[...Camp.stores[i].slice(0,2),false,emblem('shop',i)]);break
 }
 scene('<div class="sceneTitle"><h3>'+title+'</h3>'+coin(s.gold)+'</div><p class="subline">'+note+'</p><div class="routes">'+
 rows.map(([a,b,d,pic],i)=>'<button class="choice" data-choice="'+i+'" '+(d?'disabled':'')+'>'+pic+'<span>'+a+'<small>'+b+'</small></span><i>›</i></button>').join('')+
 '</div><div class="kitline"><span>'+s.relics.length+' / 5 遗物</span>'+(phase==='relic'&&s.redraw?'<button id="redraw">重抽一次</button>':'')+'<button id="peek">查看阵容</button></div>')
}
function kit(){
 if(game&&!pause)play()
 const members=s.board.map(([m,p])=>m?'<div class="bars">'+img(m.id)+H[m.id].name+' Lv.'+m.lv+(p?'　＋ '+img(p.id)+H[p.id].name+' Lv.'+p.lv:'')+'</div>':'').join('')
 const inline=$('main').classList.contains('between')
 const body='<div class="sceneTitle"><h3>出战阵容</h3><button id="'+(inline?'resumeScene':'close')+'">返回</button></div><p class="subline">'+H[s.captain].name+' · '+gloss(Camp.talents[s.captain])+'</p>'+members+'<hr>'+s.relics.map(i=>'<p><b>'+emblem('relic',i)+Camp.relics[i][0]+'</b>'+gloss(Camp.relics[i][1])+'</p>').join('')
 if(inline)scene(body);else dialog(body)
}
function frame(now){
 requestAnimationFrame(frame)
 if(now-last<30||document.hidden||lobby)return
 const dt=Math.min(.1,(now-last)/1000);last=now
 if(game&&!pause){
  elapsed+=dt*speed
  const first=index
  while(index<game.events.length&&game.events[index].t<=elapsed)action(game.events[index++])
  if(first!==index)$('.report').innerHTML=T(stats())
  $('#time').textContent=Math.min(elapsed,game.time).toFixed(1)
  for(let j=0;j<6;j++)if(s.board[j][0]){
   let [a,b]=order[j]
   $('[data-pos="'+j*2+'"] b').style.width=Math.min(100,(elapsed-a)*100/((b||a+H[s.board[j][0].id].cd)-a))+'%'
  }
  if(elapsed>game.time+.65){
   pause=true;summary=game.stats;$('.report').innerHTML=T(stats());result(game.win)
  }
 }
 const w=Math.max(220,Math.round(canvas.clientWidth*144/(canvas.clientHeight||1)))
 if(canvas.width!==w)canvas.width=w
 ctx.imageSmoothingEnabled=false
 const crossing=scenery(w,now)
 const tm=game?elapsed:now*.001
 const count=s.board.filter(x=>x[0]).length
 let n=0,front=0
 const z=Math.min(1,w/350)
 function draw(sprite,x,y,scale,dy){
  let sw=Math.round(sprite.width*scale),sh=Math.round(sprite.height*scale)
  ctx.fillStyle='#0a112889';ctx.beginPath();ctx.ellipse(Math.round(x),y,sw*.39,3,0,0,7);ctx.fill()
  ctx.drawImage(sprite,Math.round(x-sw/2),Math.round(y-sh+dy),sw,sh)
 }
 for(let row of [1,0])for(let j=row*3;j<row*3+3;j++){
  let m=s.board[j][0];if(!m)continue
  let x=loc[j]=.31+((n++-(count-1)/2)*Math.min(count>4?.092:.135,43*z/w))+(row?-.007:0)
  let jump=game?Math.max(0,1-(elapsed-(hit[j]??-1))/.38):0
  const y=row?109:121,scale=z*(row?.97:1.13)
  front=Math.max(front,x*w+17*scale)
  if(jump&&!prefs.simple&&order[j]?.[1]-order[j]?.[0]<1.6){
   ctx.globalAlpha=.26;draw(Art.people[m.id],x*w-6,y,scale,-6*jump);ctx.globalAlpha=1
  }
  draw(Art.people[m.id],x*w+9*jump+crossing*w*.21,y,scale,Math.sin(tm*(crossing?21:3)+j)*(crossing?4:1.4)-8*jump)
 }
 if(teamShield>0&&s.phase==='camp')barrier(Math.min(w*.61,front+11*z),z)
 let lunge=game?Math.max(0,1-(elapsed-(hit[6]??-1))/.35):0
 if(s.phase==='won'||s.phase==='clear')drawChest(w,now)
 else if(!crossing){
  const chief=s.round%3===2,scale=Math.min(z*(chief?1.37:1.26),.62+canvas.clientHeight/260)
  draw(Art.mobs[s.round],w*.785-(chief?23:10)*lunge,119,scale,Math.sin(tm*2)*2-(chief?10:6)*lunge)
 }
 if(!prefs.simple)for(let j=0;j<23;j++){
  let x=Math.round((tm*7+j*j*4)%w),y=Math.round(90+15*Math.sin(j*7+tm))
  ctx.fillStyle=j%2?'#ffe285':'#fff9c6';ctx.fillRect(x,y,1,1)
 }
 if(game&&s.phase==='camp'){
  aura(w)
  effects=effects.filter(f=>elapsed-f.t<.32*Math.sqrt(speed)).slice(prefs.simple?-1:speed===4?-5:-10)
  for(let f of effects){
   let k=(elapsed-f.t)/(.32*Math.sqrt(speed))
   if(f.kind){if(!prefs.simple)strikeFx(f,k,w);continue}
   ctx.fillStyle=f.c
   for(let j=0;j<6;j++){let a=Math.max(0,k-j*.03);ctx.fillRect(Math.round(w*(f.x+(f.to-f.x)*a)),Math.round(90-Math.sin(a*Math.PI)*15),6-j,5-j)}
  }
 }
}
function camp(){$('#crossing')?.remove();journeyAt=0;$('#toast').textContent='';game=null;pause=false;mix.sync();cancel();historyList=[];openedAt=null;$('main').classList.remove('between');$('#journey').replaceChildren();paper.close();$('#paper').replaceChildren();if(!['won','clear','lost'].includes(s.phase))delete s.report;save();render();route()}
function askReset(){
 dialog('<h3>重新出发？</h3><p>放弃本次阵容。声望、图鉴和战绩保留。</p><div class="line"><button id="close">返回</button><button class="primary" id="reset">重新开始</button></div>')
}
const buttons={
 async fullscreen(){
  try{if(document.fullscreenElement)await document.exitFullscreen()
   else await document.documentElement.requestFullscreen()
   settings()
  }catch{$('#fullscreen').textContent=T('浏览器不支持全屏')}
 },
 settings,history:ledger,card(){postcard(guild.recent[0])},again(){playtest.hit('run');s=Camp.start(s.captain,undefined,Guild.level(guild),s.difficulty,variant);camp()},
 firstRun(){leaveLesson(true)},
 practice,leave:leaveLesson,supportLesson,reposition(){lesson.step=1;s.phase='camp';camp()},
 audio(){sound=!sound;mix.unlock();mix.sync();save();icon();mix.fx('coin')},
 returnGuild(){if(lesson)return leaveLesson();if(s.phase==='clear')return this.reset();if(game&&!pause)play();home()},
 help(){
  if(game&&!pause)play()

  dialog('<h3>远征手册</h3><p>九战 · 共享 '+poolHP()+' 生命 · 限时 45 秒</p><p>主战按冷却行动。支援没有独立冷却，随主战行动触发，常驻效果持续生效。</p><p>拖主战换位，拖到下格支援，点同名合并。拖到商店可遣散，撤回可恢复。</p><p>灼烧、中毒每层每秒造成1点基础伤害，叠加到本战结束。上下左右相邻。绿线新增，红线断开。每局可重整两次。</p><div class="legend">'+Object.keys(ink).map(k=>glyph(k,ink[k][1])).join('')+'</div><div class="line"><button id="close" class="primary">继续</button></div>')
 },
 kit(){lesson?leaveLesson():kit()},peek:kit,resumeScene:route,ad,
 reset(){s=idle();lobby=true;camp()},
 home,guild:records,book:()=>book(),abandon:askReset,
 up(){tier=Math.min(guild.tier,tier+1);home()},down(){tier=Math.max(0,tier-1);home()},
 depart(){if(!runActive())return captains();lobby=false;if(game&&s.phase==='camp'){paper.close();mix.sync();return}camp()},
 variant(){variant=1-variant;captains()},
 redraw(){if(Camp.redraw(s)){save();route()}},
 close(){paper.close();if(!lesson)route()},
 go:play,rate(){speed=speed===1?2:speed===2?4:1;$('#rate').textContent=T('速度 ×'+speed);save()},
 back(){cancel();render()},swap(){swap=!swap;render()},flip(){place(pick,pick^1)},
 tab(){mix.fx('tab');s.special=!s.special;save();render()},
 lock(){s.lock=s.lock===pick-12?-1:pick-12;cancel();save();render()},
 roll(){const err=Camp.roll(s);if(err)return toast(err);historyList=[];mix.fx('coin',.35);save();render()},
 undo(){if(historyList.length){s=historyList.pop();cancel();save();render()}},
 next(){
  if(!Camp.next(s))return
  delete s.previous
  camp()
  if(s.round%3===0)travel()
 },
 retry(rewarded=false){if(Camp.retry(s,rewarded)){
  playtest.hit('retry')
  const {enemy,time,links,observation,damage}=s.report
  s.previous={enemy,time,links,damage:damage??s.report.stats.reduce((n,a)=>n+a.dmg,0)};s.review=observation
  camp()
  tip('retry','重排或招募后再战 · '+(s.review?.title||'可拖动换位'))
 }}
}
document.addEventListener('click',e=>{
 const b=e.target.closest('button')
 if(!b||pending)return
 if(b.id&&Object.hasOwn(buttons,b.id))buttons[b.id]()
 else if(b.dataset.record!=null)postcard(guild.recent[+b.dataset.record],true)
 else if(b.dataset.page!=null)book(+b.dataset.page)
 else if(b.dataset.choice!=null){
  const i=+b.dataset.choice
  if(s.phase==='home'){
   if(!unlocked(Camp.captains.indexOf(i))||tier>guild.tier)return
   playtest.hit('run');s=Camp.start(i,undefined,Guild.level(guild),tier,variant);lobby=false
  }
  else if(!Camp.choose(s,i))return
  mix.fx(s.special?'tab':'link',.4);camp()
 }else if(b.dataset.buy!=null)change(()=>Camp.barter(s,+b.dataset.buy))
 else if(e.detail===0&&b.dataset.pos)choose(+b.dataset.pos)
})
paper.oncancel=e=>{e.preventDefault();if(!pending){if(lesson&&!$('#close'))return leaveLesson();if($('#close'))buttons.close();else if($('#home'))home()}}
document.addEventListener('visibilitychange',()=>{endDrag();mix.sync();if(document.hidden&&game&&!pause)play()})
window.onblur=()=>{endDrag();mix.sync();if(game&&!pause)play()}
document.addEventListener('keydown',e=>{if(e.key==='Escape'&&!paper.open&&!game&&s.phase==='camp')buttons.back()})
// A phone requesting the desktop site may report a 980 CSS pixel viewport.
if(self===top&&navigator.maxTouchPoints&&innerWidth>760&&innerHeight>innerWidth){
 const screen=document.createElement('iframe')
 screen.src=location.href
 screen.title=document.title
 document.body.replaceChildren(screen)
 const fit=()=>{
  const zoom=innerWidth/390
  screen.style.cssText='position:fixed;inset:0;border:none;transform-origin:0 0;width:390px;height:'+innerHeight/zoom+'px;transform:scale('+zoom+')'
 }
 fit();window.addEventListener('resize',fit)
}else{render();route();requestAnimationFrame(frame)}
