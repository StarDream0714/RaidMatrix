'use strict'
const {run,plans}=require('./sim.cjs')
const N=+(process.argv[2]||300)
const seed=j=>1+(j+17)*7919
const batch=(p,opt)=>Array.from({length:N},(_,j)=>run(p,seed(j),true,false,null,opt))
const tri=rows=>[3,6,9].map(k=>rows.filter(x=>x.wins>=k).length)
const sum=[0,1,2,3,4,5].map(()=>[0,0,0])
for(let p=0;p<8;p++){
 const line=[plans[p][0],tri(batch(p,{rank:1})).join('/')]
 for(let d=0;d<=5;d++){
  const a=tri(batch(p,{rank:9,difficulty:d}))
  a.forEach((x,i)=>sum[d][i]+=x)
  line.push(a[2])
 }
 console.log(...line)
}
console.log('满级分幕',JSON.stringify(sum))
for(const [p,c] of [[6,4],[7,6]])for(let v=0;v<=1;v++)console.log('新队长',c,'队友',v,[0,3,5].map(d=>tri(batch(p,{rank:9,captain:c,variant:v,difficulty:d}))))
// 固定已买完的阵容，只比较每局每幕首次首领战原阵和所有合法单次整组换位。只观察，不改出牌或后续分支。
const byAct=Array.from({length:3},()=>({all:0,diff:0,lose:0,save:0}))
function before(s){
 if(s.round%3!==2||s.round===last)return
 last=s.round
 const r=byAct[(last/3)|0],opt={...s,fast:true}
 const base=Raid.fight(s.board,last,opt).win
 r.all++
 if(!base)r.lose++
 for(let i=0;i<6;i++)for(let j=i+1;j<6;j++){
  if(!s.board[i][0]&&!s.board[j][0])continue
  const b=s.board.slice()
  ;[b[i],b[j]]=[b[j],b[i]]
  if(Raid.fight(b,last,opt).win!==base){
   r.diff++
   if(!base)r.save++
   return
  }
 }
}
let last
for(let p=0;p<8;p++)for(let j=0;j<N;j++){last=-1;run(p,seed(j),true,false,null,{before})}
console.log('换位',JSON.stringify(byAct))