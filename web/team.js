'use strict'
const Camp = (() => {
 const regions=['风铃原野','幽影森林','赤焰山脉']
 const talents=['开场获得 20 护盾','全队首次行动提前 1 秒','全队灼烧伤害 +50%','过量治疗的 50% 转为护盾','全队攻速 +8%',null,'全队直接伤害 +12%']
 const captains=[0,1,2,3,4,6,18],required=[1,1,1,1,3,5,2]
 const pairs=[[[1,2],[0,8],[0,1],[5,10],[10,0],[0,5],[0,1]],[[13,6],[14,7],[12,3],[16,9],[17,7],[17,3],[4,6]]]
 talents[18]='与勇者队长相邻的主战攻速 +15%'
 const relics=[...Raid.relics,['镀金罗盘','每次胜利额外获得 2 金'],['行商印章','每场整备首次刷新免费'],['旧日勋章','获得时，队长升 2 级'],['双面银币','每战首名普通招募只需 1 金']]
 relics.push(...Raid.extras)
 const stores=[
  ['铁壁军营','盾骑士、圣武士、铁匠、勇者',[0,13,6,18]],
  ['星火塔','火法师、焰舞者、雷术师',[2,12,10]],
  ['绿荫药房','游侠、毒师、炼金师',[1,8,14]],
  ['夜行公会','刺客、决斗家、吟游诗人',[5,15,4]],
  ['晨曦圣堂','牧师、冰巫、血术士',[3,7,16]],
  ['镜中集市','复制在队职业，均为 1 级'],
  ['黑帆码头','随机 2 级冒险者，每人 5 金'],
  ['遗物摊','任选一件遗物，需 5 金'],
  ['齿轮工坊','机械师、龙骑士、狂战士',[17,11,9]]
 ]
 const ids=n=>Array.from({length:n},(_,i)=>i)
 const all=ids(Raid.heroes.length)
 const cap=s=>s.board.find(([m])=>m?.cap)[0]
 const has=(s,id)=>s.relics.includes(id)
 function sample(s,pool,n=3){
  const a=[...pool],out=[]
  while(a.length&&out.length<n){
   s.seed=s.seed*16807%2147483647
   out.push(a.splice(Math.floor(s.seed/2147483647*a.length),1)[0])
  }
  return out
 }
 function start(captain=0,seed=1+Math.floor(Math.random()*2147483645),rank=1,difficulty=0,variant=0){
  const ids=[captain,...pairs[rank>=8&&variant?1:0][captains.indexOf(captain)]]
  const s={captain,seed,rank,difficulty,maxHp:150+5*([2,4,7].filter(x=>rank>=x).length),redraw:rank>=6,board:Array.from({length:6},(_,i)=>[i<3?{id:ids[i],lv:1}:null,null]),
   shop:[],gold:6+[2,7,9].filter(x=>rank>=x).length,round:0,phase:'relic',relics:[],visited:[],elite:false,elites:0,retries:2,free:Number(rank>=4)+Number(rank>=9),lock:-1}
  s.board[0][0].cap=true
  s.shop=[...sample(s,all.filter(id=>id!==captain),2),captain]
  draft(s)
  return s
 }
 const full=s=>s.relics.length>=3+Math.floor(s.round/3)
 function available(s){
  const party=s.board.flat().map(h=>h?.id)
  return ids(relics.length).filter(id=>!has(s,id)&&(s.round<6||
   id!==16&&(id!==10||party.includes(7))&&(id!==26||party.includes(16))))
 }
 function draft(s,skip=[]){
  s.phase='relic'
  const pool=available(s).filter(i=>!skip.includes(i))
  s.options=s.round?sample(s,pool):[pool.filter(i=>i>=20),pool.filter(i=>i<16),pool.filter(i=>i>=16&&i<20)].map(group=>sample(s,group,1)[0])
 }
 function redraw(s){
  if(!s.redraw||s.phase!=='relic')return false
  s.redraw=false
  draft(s,s.options)
  return true
 }
 function grant(s,id){
  s.relics.push(id)
  if(id===18)cap(s).lv+=2
  if(id===28)s.gold+=3
 }
 function draw(s){
  const keep=s.shop[s.lock]
  s.shop=sample(s,all.filter(id=>id!==keep),keep==null?3:2)
  if(keep!=null)s.shop.splice(s.lock,0,keep)
 }
 const offers=s=>s.special?s.extra:s.shop
 const level=s=>s.special&&s.store===6?2:1
 const price=s=>s.special?(s.store===6?5:3):has(s,19)&&!s.bought?1:3
 const fee=s=>s.free||has(s,17)&&!s.rolled?0:1
 function roll(s){
  if(s.special)return '请先返回招募所'
  if(s.gold<fee(s))return '金币不足'
  s.gold-=fee(s)
  if(s.free)s.free--
  else s.rolled=true
  draw(s)
  return ''
 }
 const income=s=>5+(s.elite?4:0)+(has(s,16)?2:0)
 const incidents=['向风铃许愿','魔镜的另一面','落难的学徒','边境拍卖会','古战场的回声','铁砧旁的赌约']
 function choices(s){
  const a=s.board.flat(), sup=s.board.find(c=>c[1])?.[1], other=a.find(x=>x&&!x.cap)
  const name=h=>Raid.heroes[h.id].name
  const up=(h,n)=>[name(h)+' Lv.'+h.lv,'提升 '+n+' 级',()=>h.lv+=n,false,1]
  const money=n=>['收下路费','获得 '+n+' 金',()=>s.gold+=n,false,2]
  const free=['商旅通票','获得 3 次免费刷新',()=>s.free+=3,false,3]
  const buy=(n)=>full(s)?up(cap(s),1):[relics[s.prize][0],n+' 金 · '+relics[s.prize][1],()=>{s.gold-=n;grant(s,s.prize)},s.gold<n]
  const weakest=a.filter(h=>h&&!h.cap).sort((x,y)=>x.lv-y.lv)[0]||cap(s)
  switch(s.event){
   case 0:return [['献祭队员',other?'遣散 '+name(other)+' Lv.'+other.lv+'，队长升 2 级':'无可遣散队员',()=>{pull(s,a.indexOf(other));cap(s).lv+=2},!other,0],buy(5),money(3)]
   case 1:return [up(cap(s),1),sup?up(sup,2):money(3),free]
   case 2:return [up(weakest,2),buy(a.some(h=>h?.id===3)?0:4),money(3)]
   case 3:return [buy(3),free,money(3)]
   case 4:return [up(cap(s),1),['磨练副手','全体支援升 1 级',()=>s.board.forEach(([,p])=>{if(p)p.lv++}),!sup,4],money(4)]
   case 5:return [['回炉重锻','花费 3 金，队长升 2 级',()=>{s.gold-=3;cap(s).lv+=2},s.gold<3,5],up(weakest,1),free]
  }
 }
 function choose(s,n){
  if(!Number.isInteger(n)||n<0||n>2)return false
  const v=s.options?.[n]
  switch(s.phase){
   case 'relic':
    if(v==null)return false
    grant(s,v);break
   case 'event':{
    const c=choices(s)[n]
    if(c[3])return false
    c[2]();s.phase='path';return true
   }
   case 'path':
    if(n>1)return false
    s.elite=!!n;break
   case 'market':
    if(v==null)return false
    s.store=v
    s.extra=v===7?sample(s,available(s)):v===5?sample(s,new Set(s.board.flat().filter(Boolean).map(h=>h.id))):sample(s,stores[v][2]||all)
    s.special=true;break
   default:return false
  }
  delete s.options
  s.phase='camp'
  return true
 }
 function collect(s){
  if((s.phase!=='won'&&s.phase!=='clear')||s.paid!=null)return
  s.paid=income(s)
  s.gold+=s.paid
 }
 function next(s){
  if(s.phase!=='won'||s.round>=8)return false
  collect(s);delete s.paid
  if(s.elite)s.elites++
  s.round++
  s.bought=s.rolled=s.special=s.elite=false
  delete s.extra;delete s.store
  draw(s)
  if(s.round%3===0)draft(s)
  else if(s.round%3===1){
   s.phase='event'
   s.event=sample(s,ids(incidents.length).filter(i=>!s.visited.includes(i)),1)[0]
   s.visited.push(s.event)
   s.prize=sample(s,available(s),1)[0]
  }else{
   s.phase='market'
   const pool=ids(stores.length).filter(i=>i!==7||!full(s))
   const team=new Set(s.board.flat().filter(Boolean).map(h=>h.id))
   const related=i=>stores[i][2]?.some(id=>team.has(id))
   const a=sample(s,pool.filter(related),1)[0]
   const b=sample(s,pool.filter(i=>!related(i)),1)[0]
   s.options=[a,b,...sample(s,pool.filter(i=>i!==a&&i!==b),1)]
  }
  return true
 }
 function retry(s,rewarded=false){
  if(s.phase!=='lost'||!(s.retries>0))return false
  s.retries--
  if(rewarded)s.gold+=3
  s.phase='camp'
  return true
 }
 function pull(s,n){
  const c=s.board[n>>1]
  if(!(n%2))c[0]=c[1]
  c[1]=null
 }
 function sell(s,n){
  const h=s.board[n>>1]?.[n%2]
  if(!h||h.cap)return '队长不可遣散'
  s.gold+=h.lv;pull(s,n)
  return ''
 }
 function mergeInto(s,to,h){
  const target=s.board[to>>1][to%2]
  const growth=2*Math.min(target.lv,h.lv)
  target.lv+=h.lv
  if(h.power)target.power=(target.power||0)+h.power
  if(to%2===0)for(const j of Raid.near(to>>1)){
   const m=s.board[j][0]
   if(m?.id===17)m.power=(m.power||0)+growth
  }
 }
 function move(s,from,to,swap=false){
  if(!Number.isInteger(from)||from<0||from>14||!Number.isInteger(to)||to<0||to>=12||from===to)return '位置无效'
  const src=s.board[from>>1],dst=s.board[to>>1],i=from%2,j=to%2,k=from-12
  if(swap){
   if(!src?.[0]||i||j)return '请选择主战'
   s.board[from>>1]=dst;s.board[to>>1]=src
   return ''
  }
  const hero=src?src[i]:{id:offers(s)[k],lv:level(s)}
  if(hero?.id==null||(!src&&s.special&&s.store===7))return '位置为空'
  if(!src&&s.gold<price(s))return '金币不足'
  const target=dst[j]
  if(hero.cap&&(j||target))return '队长须任主战，可用整组换位'
  if(src===dst){
   if(!target||dst[0].cap&&hero.id!==target.id)return '队长须任主战'
   if(hero.id===target.id){mergeInto(s,to&~1,dst[1]);dst[1]=null}
   else dst.reverse()
   return ''
  }
  const merge=target?.id===hero.id
  if(!dst[0]&&j)return '支援需要主战'
  if(target&&!merge){
   if(j&&!src||!j&&dst[1])return '该位置已满'
   if(j){src[i]=target;dst[1]=hero;return ''}
  }
  if(src)pull(s,from)
  else{
   s.gold-=price(s)
   offers(s)[k]=null
   if(!s.special){s.bought=true;if(k===s.lock)s.lock=-1}
  }
  if(merge)mergeInto(s,to,hero)
  else dst[target?1:j]=hero
  return ''
 }
 function barter(s,i){
  if(!s.special||s.store!==7||s.extra[i]==null||s.gold<5||full(s))return '无法购买'
  s.gold-=5;grant(s,s.extra[i]);delete s.extra;s.special=false
  return ''
 }
 return {regions,captains,pairs,required,redraw,talents,relics,stores,incidents,choices,choose,start,collect,next,retry,offers,level,price,fee,income,roll,sell,move,barter}
})()
globalThis.Camp=Camp

// Guild rewards are snapshotted on departure. One record covers profile + expedition.
const Guild=(()=>{
 const steps=[0,5,12,21,31,43,57,73,92]
 const rewards=['四位初始队长','解锁勇者队长、开局 +1 金、生命 +5','解锁吟游诗人队长','免费刷新 +1、生命 +5','解锁铁匠队长','每局可重抽一次遗物','开局 +1 金、生命 +5','每位队长可选第二套队友','开局 +1 金、免费刷新 +1']
 const ranks=['普通','进阶 I','进阶 II','进阶 III','进阶 IV','进阶 V']
 const level=g=>steps.filter(n=>g.xp>=n).length
 const fresh=()=>({xp:0,runs:0,wins:0,tier:0,heroes:[],relics:[],foes:[],clears:{},best:0,elite:0,clean:0})
 const special=[['二人远征','仅两名主战通关'],['孤胆英雄','仅一名主战通关'],['黄金时代','领取终战奖励前持有 20 金'],['烈火燎原','单场叠至 50 层灼烧'],['剧毒蔓延','单场叠至 50 层中毒'],['不动如山','单场抵挡 300 伤害'],['绝处逢生','剩余 5 生命以内取胜'],['屡败屡战','两次重整后通关']]
 const badges=g=>[['踏上旅程',g.best>=1,'首次战胜敌人'],['披荆斩棘',g.elite>=3,'累计击败三名精英'],['屠龙者',g.wins>0,'完成九场讨伐'],['一鼓作气',g.clean>0,'无重整通关'],['六面旗帜',[0,1,2,3,4,6].every(id=>g.clears[id]!=null),'六位队长都通关'],['登峰',Object.values(g.clears).includes(5),'通关进阶 V'],
  ...special.map(([name,how],i)=>[name,!!g.earned?.includes(i),how]),
  ['全员集结',g.heroes.length===Raid.heroes.length,'点亮全部英雄'],['遗物收藏家',g.relics.length===Camp.relics.length,'点亮全部遗物']]
 function earn(g,s,events){
  const last=events.at(-1),n=s.board.filter(c=>c[0]).length,end=s.phase==='clear'
  const checks=[end&&n===2,end&&n===1,end&&s.gold>=20,last.fire>=50,last.poison>=50,
   events.reduce((v,e)=>v+e.parts.absorb,0)>=300,last.hp>0&&last.hp<=5,end&&!s.retries]
  g.earned??=[]
  checks.forEach((ok,i)=>{if(ok&&!g.earned.includes(i))g.earned.push(i)})
 }
 function record(g,s,win){
  if(s.phase!=='camp')return
  const prev=level(g),tier=g.tier
  if(!s.started){s.started=true;g.runs++}
  for(const h of s.board.flat())if(h&&!g.heroes.includes(h.id))g.heroes.push(h.id)
  for(const r of s.relics)if(!g.relics.includes(r))g.relics.push(r)
  s.phase=win?(s.round===8?'clear':'won'):'lost'
  let xp=0
  if(win){
   if(!g.foes.includes(s.round))g.foes.push(s.round)
   g.best=Math.max(g.best,s.round+1)
   g.elite+=Number(s.elite)
   xp=2+Number(s.elite)+(s.round%3===2?2+s.difficulty:0)
   if(s.phase==='clear'){
    g.wins++
    if(s.retries===2)g.clean++
    g.clears[s.captain]=Math.max(g.clears[s.captain]||0,s.difficulty)
    g.tier=Math.max(tier,Math.min(5,s.difficulty+1))
   }
  }else if(!s.consolation){s.consolation=true;xp=1}
  g.xp+=xp
  s.earned=(s.earned||0)+xp
  s.payout={xp,rewards:rewards.slice(prev,level(g)),unlock:g.tier>tier?ranks[g.tier]:''}
 }
 return {steps,rewards,ranks,fresh,level,badges,record,earn}
})()
globalThis.Guild=Guild
