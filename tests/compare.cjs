// 同一整备、同一张招募，分别穷举空位上阵、放入支援栏、升级同名的可行位置。
const {run,plans}=require('./sim.cjs')
const counts=Array(8).fill(0),stages=[0,0,0]
function probe(s){
 if(s.gold<Camp.price(s))return
 for(const [j,id] of s.shop.entries()){
  if(id==null)continue
  let legal=0,wins=0
  for(let i=0;i<12;i++){
   const [m,a]=s.board[i>>1]
   if(i%2?!m||a&&a.id!==id:m&&m.id!==id)continue
   const mode=(i%2?a:m)?.id===id?4:i%2?2:1
   if(wins&mode)continue
   const t=JSON.parse(JSON.stringify(s))
   if(Camp.move(t,j+12,i))continue
   legal|=mode
   if(Raid.fight(t.board,s.round,{...t,fast:true}).win)wins|=mode
  }
  if(legal===7){counts[wins]++;stages[Math.floor(s.round/3)]++}
 }
}
for(let p=0;p<plans.length;p++)for(let j=0;j<300;j++)run(p,1+7919*(j+17),true,false,probe)
console.log('三幕样本',stages,'胜法 0无 1上阵 2支援 4升级，按位相加',counts)
for(const [p,a] of plans.entries()){
 const orig=a[1]
 const results=[0,1,2,3].map(c=>{
  a[1]=c
  return Array.from({length:300},(_,j)=>run(p,1+7919*(j+17)).wins).filter(n=>n===9).length
 })
 a[1]=orig
 console.log(a[0],results)
}