'use strict'
require('../web/fight.js')
require('../web/team.js')
const C=Camp
const plans=[
 ['顺买',0,[],[]],
 ['盾反',0,[0,13,6,4,7,10,11],[5,14,4,12,2,1]],
 ['火舞',2,[12,2,4,6,11,5,7],[8,11,1,13,2,12]],
 ['毒速',1,[1,8,14,4,10,17,7],[7,1,13,11,2,17]],
 ['圣疗',3,[3,16,13,9,4,5,2],[6,5,12,1,2,4]],
 ['独行',1,[15,11,5,6,4,2,10],[0,12,3,11,18,2]],
 ['支援',0,[17,1,4,10,12,8,11],[13,1,4,2,11,7]],
 ['叠级',2,[2,4,12,6,11,10],[12,18,0,11,8,2]]
]
const rank=(a,n)=>a.includes(n)?a.length-a.indexOf(n):0
function run(plan,seed,retry=true,elite=false,probe,opt={}){
 const [name,captain,ids,rs]=plans[plan],s=C.start(opt.captain??captain,seed,opt.rank,opt.difficulty,opt.variant)
 let t=0,count=0,tries=0
 const rule=opt.rule,limit=rule===20?2:rule===21?4:12
 if(rule!=null&&s.options[0]!==rule)throw Error('missing opener')
 function buy(){
  if(probe&&!s.special)probe(s)
  let max=-Infinity,best
  for(const [k,id] of C.offers(s).entries()){
   if(id==null||s.gold<C.price(s)+(rule===28&&s.round>=4?6:0))continue
   const own=s.board.flat().some(h=>h?.id===id)
   const score=rank(ids,id)+(plan===7&&own?9:0)
   for(let i=0;i<limit;i++){
    const [m,p]=s.board[i>>1],h=i%2?p:m
    const up=h?.id===id
    if(i%2&&(!m||p&&!up)||!(i%2)&&m&&!up)continue
    let w=score
    if(up)w+=plan===7?8:plan===5?6:1
    else if(i%2){
     w+=plan===6?3:plan===5?-5:0
     if(plan&&[1,10,12,0,3,14].includes(id)&&m.id===1)w+=3
     if(plan&&[4,6,11].includes(id)&&[11,5,15,2,10].includes(m.id))w+=2
    }else w+=2+(i===8&&[4,6,10].includes(id)?1:0)
    if(!plan)w=-(k*30+(i%2?13:0)+i)
    if(rule===22&&id===s.captain&&i===6&&!h)w+=25
    if(rule===26&&id===16&&!(i%2))w+=20
    if(limit<12)w+=up?20:0
    if(w>max){max=w;best=[k+12,i]}
   }
  }
  if(!best)return false
  const err=C.move(s,...best);if(err)throw Error(err)
  return true
 }
 while(true){
  if(rule!=null&&!s.relics.length){
   C.choose(s,0)
   if(opt.shieldSub){C.move(s,2,1);C.move(s,4,2)}
   else if(limit<12){C.move(s,4,1);if(limit===2)C.sell(s,2)}
  }
  if(s.phase==='relic')C.choose(s,s.options.map(x=>rank(rs,x)).indexOf(Math.max(...s.options.map(x=>rank(rs,x)))))
  if(s.phase==='event'){
   const rows=C.choices(s)
   let j=rows.findIndex(([title,,,d])=>!d&&rank(rs,s.prize)>0&&title===C.relics[s.prize][0])
   if(j===-1)j=plan===7&&[1,4,5].includes(s.event)&&!rows[0][3]?0:2
   C.choose(s,j);C.choose(s,+elite)
  }
  if(s.phase==='market'){
   const weights=s.options.map(i=>i===5?3:i===6?4:i===7?1:(C.stores[i][2]||[]).reduce((t,id)=>t+rank(ids,id),0))
   C.choose(s,weights.indexOf(Math.max(...weights)))
   if(s.store===7)C.barter(s,0)
   else while(buy()){}
   s.special=false
  }
  while(buy()){}
  if(limit<12)for(let n=0;n<3&&s.gold>=4;n++){C.roll(s);while(buy()){}}
  if(plan&&(!C.fee(s)||s.gold>=4)&&!C.roll(s))while(buy()){}
  if(s.phase!=='camp')throw Error(s.phase)
  if(opt.before)opt.before(s)
  const f=Raid.fight(s.board,s.round,{...s,fast:true})
  t+=f.time;count++
  if(opt.guild)Guild.record(opt.guild,s,f.win)
  if(f.win){
   if(s.round===8)return {wins:9,count,t,tries,s}
   s.phase='won';C.next(s)
  }else{
   s.phase='lost'
   if(!retry||!C.retry(s))return {wins:s.round,count,t,tries,s}
   tries++
  }
 }
}
if(require.main===module){
 const N=+(process.argv[2]||300)
 for(const [i,[name]] of plans.entries()){
  let line=[name]
  for(const [retry,elite] of [[false,false],[true,false],[true,true]]){
   const f=Array.from({length:N},(_,j)=>run(i,1+(j+17)*7919,retry,elite))
   line.push([3,6,9].map(k=>f.filter(x=>x.wins>=k).length).join('/'))
   if(retry&&!elite)line.push('耗时'+Math.round(f.reduce((t,x)=>t+x.t,0)/N)+'s','败点'+Array.from({length:9},(_,j)=>f.filter(x=>x.wins===j).length))
  }
  console.log(...line)
 }
}
module.exports={plans,run}