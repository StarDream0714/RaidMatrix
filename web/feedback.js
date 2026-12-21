'use strict'
// One visual language for recruitment, the battle field and the ledger.
const ink={
 hit:['#ffe7ac','直伤','M2 1l4 1 6 6 2-2 1 2-2 2 3 4-2 2-4-3-2 2-2-1 2-2-6-6z'],
 fire:['#ff9147','灼烧','M6 0q7 3 5 8l3-3q4 9-5 11 3-4-1-7-4 3-2 7Q-2 13 3 5l2 3q3-3 1-8'],
 poison:['#c2f965','中毒','M5 0h6v2h-1v4l5 7-1 2H2l-1-2 5-7V2H5zM7 2v5L5 9h6L9 7V2zM6 11H4v2h2z'],
 bolt:['#ffdd48','闪电','M8 0h6L9 6h5L4 16l2-7H1z'],
 heal:['#69f5b5','治疗','M5 1h6v4h4v6h-4v4H5v-4H1V5h4z'],
 guard:['#70ccff','护盾','M1 3l7-3 7 3v5q-1 5-7 8-6-3-7-8zM8 3v10q5-3 5-9z'],
 absorb:['#b4efff','抵挡','M1 2h14v6l-7 8-7-8zM4 6v2h8V6z'],
 hurt:['#ff817a','受伤','M0 4l3-3h3l2 2 2-2h3l3 3v4l-8 8-8-8z'],
 cost:['#ff608b','自损','M8 0q7 8 6 11a6 6 0 0 1-12 0Q1 8 8 0M5 10v2h6v-2z'],
 reflect:['#d6a0ff','反击','M0 6l7-6v4q9 0 8 11-2-7-8-7v4z'],
 fast:['#65eadc','攻速','M0 2h4l5 6-5 6H0l5-6zM7 2h4l5 6-5 6H7l5-6z'],
 slow:['#97ebff','减速','M7 0h2v5l5-3 1 2-5 4 5 4-1 2-5-3v5H7v-5l-5 3-1-2 5-4-5-4 1-2 5 3z']
}
const deepInk={hit:'#8a5208',fire:'#b53908',poison:'#4d6d00',bolt:'#975000',heal:'#00713f',guard:'#0066a6',absorb:'#006280',hurt:'#b32a36',cost:'#ad1454',reflect:'#78399a',fast:'#036958',slow:'#176681',spent:'#374fae'}
function glyph(k,v=''){
 const [c,label,d]=ink[k]
 return '<span class="val" style="--bright:'+c+';--deep:'+deepInk[k]+'" title="'+label+'"><svg role="img" aria-label="'+label+'" viewBox="0 0 16 16"><path fill="currentColor" fill-rule="evenodd" d="'+d+'"/></svg>'+v+'</span>'
}
ink.spent=['#88afff','耗盾',ink.guard[2]]
const pict={直接伤害:'hit',直伤:'hit',灼烧:'fire',点燃:'fire',中毒:'poison',施毒:'poison',护盾:'guard',治疗:'heal',闪电:'bolt',反伤:'reflect',攻速:'fast',减速:'slow',伤害:'hit'}
const gloss=t=>{
 if(lang!=='zh'){
  if(t.includes('：'))return t.replace(/造成(\d+)伤害/,(_,n)=>glyph('hit',n))
  const stat=t.match(/直接伤害|直伤|灼烧|点燃|中毒|施毒|护盾|治疗|闪电|反伤|攻速|减速|伤害/)
  return (stat?glyph(pict[stat[0]]):'')+t
 }
 return t.replace(/造成(\d+)点?伤害|直接伤害|直伤|灼烧|点燃|中毒|施毒|护盾|治疗|闪电|反伤|攻速|减速|伤害/g,(x,n)=>n?glyph("hit",n):glyph(pict[x])+x)
}
function brief(str,lv){
 if(lang!=='zh')str=skills.get(str)[Number(lang==='ja')]
 return str.split('：').pop()
  .replace(/(\d+)%×\(Lv\+1\)/g,(_,n)=>n*(lv+1)+'%')
  .replace(/(\d+)L(?:\+(\d+))?/g,(_,n,b=0)=>n*(lv+1)+Number(b))
  .replaceAll('等级',lv).replaceAll('半级',Math.ceil(lv/2))
  .replace(/@([a-z]+)(\+?\d+%?)?/g,(_,kind,n)=>glyph(kind,n))
}
function school(id){
 return ['guard','hit','fire','heal','fast','hit','hit','slow','poison','hit','bolt','hit','fire','guard','poison','hit','cost','hit','hit'][id]
}
function sources(board,i){
 const a=[board[i][1]],live=board.flatMap(([m],j)=>m?[j]:[])
 if(s.relics.includes(21)&&live.length===2)a.push(board[live.find(j=>i!==j)][1])
 else if(s.relics.includes(23)&&i%3)a.push(board[i-1][1])
 return a.filter(Boolean).map(p=>p.id)
}
const fuels=(board,i,fire)=> (fire?[2]:[8,14]).includes(board[i][0]?.id)||sources(board,i).some(id=>(fire?[2,12]:[1,14]).includes(id))
function observation(events){
 const all=s.board.flatMap(([m],i)=>m?[i]:[]),miss=[]
 if(!events?.length)return
 const total=events.at(-1)?.totals||game?.stats||[]
 const count=(i,tag)=>events.reduce((n,e)=>n+(e.links||[]).filter(a=>a.to===i&&a.tag===tag).length,0)
 const last=events.at(-1),d=enemy()
 if(last?.hp<=0&&d.pierce&&last.shield>0)return {title:'穿盾 · 余盾 '+Math.round(last.shield),text:'每击有 '+d.pierce+' 点无视护盾，可尝试加快治疗'}
 const dealt=total.reduce((v,a)=>v+a.dmg,0),acted=events.filter(e=>e.i>=0).length
 if(total.length&&dealt<=0)return {title:'全队无伤害',text:acted?'主战 '+acted+' 次行动，合计 0 伤害，试试招募输出角色':'主战尚未出手即倒下，可补护盾或治疗'}
 for(const i of all){
  const id=s.board[i][0].id,near=Raid.near(i)
  if(id===12||id===14){
   const fire=id===12,tag=fire?'火花':'调和'
   const src=all.filter(j=>i!==j&&fuels(s.board,j,fire)),linked=src.filter(j=>near.includes(j)).length
   if(linked<src.length&&linked<near.length)return {cells:[i,...src],title:H[id].name+' · '+tag+' '+count(i,tag)+' 次',text:src.length+' 组'+(fire?'点燃':'施毒')+'来源，仅 '+linked+' 组相邻'}
  }
  if(id===5&&near.length===3)miss.push({cells:[i],title:'刺客 · 背刺',text:'未在角落，少了 30% 直伤'})
  if(id===15&&s.board[i][1])miss.push({cells:[i],title:'决斗家 · 独行',text:'有支援，未触发双倍伤害'})
  if(id===10&&near.some(j=>!s.board[j][0])&&all.length-1>near.filter(j=>s.board[j][0]).length)miss.push({cells:[i],title:'雷术师 · 放电 '+count(i,'闪电')+' 次',text:'邻位有空缺，邻位行动可充能'})
 }
 if(miss.length)return miss[0]
 if(s.relics.includes(21)&&all.length===2&&s.board.filter(c=>c[1]).length<2)return {cells:all,title:'双子星 · 支援未齐',text:'两名主战各有支援时，两人等级 +2'}
 const blood=events.reduce((v,e)=>v+(s.board[e.i]?.[0]?.id===16?e.parts?.cost||0:0),0)
 const healed=total.reduce((v,a)=>v+a.heal,0)
 if(blood>healed)return {cells:all.filter(i=>s.board[i][0].id===16),title:'自损 '+blood+' · 有效治疗 '+Math.round(healed),text:'血术士每次血祭扣 10 生命，治疗未跟上，试试加快治疗'}
 if(last.hp>0&&last.enemy>0)return {title:'超时 · 敌方剩 '+Math.ceil(last.enemy),text:'45 秒内造成 '+Math.round(dealt)+' 伤害，主战行动 '+acted+' 次，试试补充持续伤害'}
 if(!all.length)return
 const best=all.reduce((a,b)=>total[a].dmg>=total[b].dmg?a:b)
 if(!(total[best]?.dmg>0))return
 return {cells:[best],title:'主力 · '+H[s.board[best][0].id].name,text:'贡献 '+Math.round(total[best].dmg)+' 伤害 · '+events.filter(e=>e.i===best).length+' 次行动'}
}
function highlight(events,stats){
 const last=events?.at(-1)
 if(!last||(last.enemy??0)>0||last.hp<=0)return ''
 const link=events.reduce((n,e)=>n+(e.links?.length||0),0)
 const prev=s.previous
 if(prev)return '逆转胜利　'+(link>prev.links?'联动 '+prev.links+' → '+link+' 次':'上次敌人剩余 '+Math.ceil(prev.enemy)+' 生命')
 const absorb=events.reduce((n,e)=>n+e.parts.absorb,0)
 if(last.hp<=10)return '绝处逢生 · 仅剩 '+Math.ceil(last.hp)+' 生命'
 if(last.fire>=20&&last.poison>=20)return '火毒交织 · 灼烧 '+last.fire+' 层　中毒 '+last.poison+' 层'
 if(s.board.filter(c=>c[0]).length===1)return '孤胆英雄 · 独自取胜'
 if(absorb>=300)return '铜墙铁壁 · 抵挡 '+Math.round(absorb)+' 伤害'
 if(last.fire>=30)return '烈焰风暴 · 灼烧 '+last.fire+' 层'
 if(last.poison>=30)return '致命剧毒 · 中毒 '+last.poison+' 层'
 if(link>=5)return '连锁爆发 · 联动 '+link+' 次'
 if(absorb>=150)return '铜墙铁壁 · 抵挡 '+Math.round(absorb)+' 伤害'
 const heal=Math.round(stats.reduce((v,a)=>v+a.heal,0))
 if(heal>=120)return '绝境救援 · 恢复 '+heal+' 生命'
 if(last.t<=8)return '闪电讨伐 · '+last.t.toFixed(1)+' 秒'
 return ''
}
function markRetry(){
 if(!s.review||pick!==-1||game)return
 for(const i of s.review.cells||[])$('[data-pos="'+i*2+'"]')?.closest('.slot').classList.add('review')
 $('#notice').textContent=T(s.review.title)
}
function defeat(again,reward,prizes){
 const r=s.report,foe=enemy(),hint=r.observation,prev=s.previous
 const last=r.strike,gain=prev&&Number.isFinite(prev.enemy)&&Number.isFinite(prev.time)?[Math.round(r.damage-prev.damage),r.time-prev.time]:null
 const more=gain?(gain[0]||gain[1]>=.05?[(gain[0]?(gain[0]>0?'多造成 ':'少造成 ')+Math.abs(gain[0])+' 伤害':''),gain[1]>=.05?'多坚持 '+gain[1].toFixed(1)+' 秒':''].filter(Boolean).join(' · '):'伤害持平'):''
 return '<div class="loss"><small>'+foe.name+' · '+r.time.toFixed(1)+' s</small><h3>'+(again?'讨伐失败':'远征终止')+'</h3><div class="remain"><u style="width:'+r.enemy/foe.hp*100+'%"></u></div><p>'+(r.enemy?'剩余 '+Math.ceil(r.enemy)+' / '+foe.hp:'同归于尽 · 小队须存活')+'　'+(r.timeout?'时间耗尽':last?foe.skill+' '+glyph('hit',last.raw)+' '+glyph('absorb',last.block):'队伍力竭')+'</p>'+
 (more?'<p>比前次'+more+'</p>':'')+
 (hint?'<div class="clue"><b>'+hint.title+'</b><br>'+hint.text+'</div>':'')+
 '<details><summary>本场战绩　›</summary>'+stats()+'<small>'+relicLine()+'</small></details>'+prizes+
 (again?'<div class="retryRow"><button id="retry" class="primary">调整阵容<small>再试一次</small></button>'+
 (reward?'<button id="ad">看广告 +3 金<small>调整后重试</small></button>':'')+'</div>'+
 '<small id="adnote" role="status">剩余重试 '+s.retries+' 次</small>':'<div class="line"><button class="primary" id="reset">返回公会</button></div>')+'</div>'
}

function burst(e){
 const a=e.parts
 if(e.i===-1){
  mix.fx(a.absorb?'block':'hit',.91)
  if(!prefs.simple&&a.absorb&&e.shield===0)$('#shield').parentNode.animate?.([{filter:'brightness(2)'},{}],240)
 }else if(a.bolt)mix.fx('bolt',.82)
 else if(a.fire&&e.i>=0)mix.fx('burn',.82)
 else if(e.i>=0&&s.board[e.i][0].id===10)mix.fx('zap',.32)
 else if(e.i>=0)mix.fx(a.heal&&!a.hit?'link':a.guard?'block':'hit',speed===4?.18:.29)
 if(a.bolt||a.fire&&e.i>=0||e.i===-3||a.reflect){
  effects.push({t:elapsed,kind:a.bolt?'bolt':a.fire?'fire':'reflect'})
 }
}
function strikeFx(f,k,w){
 const x=.78*w,y=89
 ctx.fillStyle=ink[f.kind][0]
 ctx.globalAlpha=1-k
 if(f.kind==='bolt'){
  ctx.beginPath();ctx.strokeStyle='#ffe344';ctx.lineWidth=4
  ctx.moveTo(x-19,31);ctx.lineTo(x+3,58);ctx.lineTo(x-6,58);ctx.lineTo(x+7,88);ctx.stroke()
  ctx.strokeStyle='#fff';ctx.lineWidth=1.6;ctx.stroke()
 }
 for(let i=0;i<12;i++){
  const a=i*2.4,r=(14+34*k)*(1+i%3*.22)
  ctx.fillRect(Math.round(x+Math.cos(a)*r),Math.round(y+Math.sin(a)*r*.61-11*k),5-i%3,5-i%3)
 }
 ctx.globalAlpha=1
}

function mainText(h,lv){
 return '<b>主战 · '+h.cd+' 秒</b>'+brief(h.main,lv)
}
function supportText(h,lv,up=false){
 const timing=h.sub.includes('行动')?'随主战':'常驻'
 return '<b>支援'+(up?'+1':'')+' · '+timing+'</b>'+brief(h.sub,lv)
}
function popup(target,kind,value){
 if(!value)return
 const now=performance.now()
 let el=target.querySelector('.pop')
 if(!el){
  el=document.createElement('em');el.className='pop'
  target.append(el)
 }
 if(!el.at||now-el.at>(speed===4?320:160)){
  el.at=now;el.amounts={}
 }
 el.amounts[kind]=(el.amounts[kind]||0)+value
 el.innerHTML=T(Object.entries(el.amounts).map(([k,n])=>glyph(k,Math.round(n))).join(''))
 clearTimeout(el.timer);el.timer=setTimeout(()=>el.remove(),620)
}
function roleNumbers(e,prev){
 const a=e.parts
 if(e.i===-1){
  popup($('.foe'),'hit',e.dmg)
  popup($('.team'),'hurt',-a.hurt)
  popup($('.team'),'absorb',a.absorb)
 }
 const unit=i=>$('[data-pos="'+i*2+'"]')
 const extra={}
 for(const [i,k,v] of e.ticks||[]){
  popup(unit(i),k,v)
  extra[i]=(extra[i]||0)+v
 }
 for(const l of e.links||[])if(l.tag!=='调和'){
  popup(unit(l.to),l.tag==='闪电'?'bolt':'fire',l.amount)
  extra[l.to]=(extra[l.to]||0)+l.amount
 }
 e.totals.forEach((v,i)=>{
  const b=prev[i],btn=unit(i)
  if(!btn)return
  let dmg=v.dmg-b.dmg-(extra[i]||0)
  if(i===e.i){
   const fire=a.fire-(e.links||[]).reduce((n,l)=>n+(l.tag==='火花'?l.amount:0),0)
   popup(btn,'fire',fire);popup(btn,'reflect',a.reflect)
   dmg-=fire+a.reflect
   popup(btn,s.board[i][0].id===16?'cost':'spent',-a.cost)
  }
  popup(btn,e.i===-1?'reflect':'hit',dmg)
  popup(btn,'guard',v.shield-b.shield)
  popup(btn,'heal',v.heal-b.heal)
 })
 if(e.i===-3)popup($('.team'),'spent',-a.cost)
}
