const assert=require('node:assert/strict')
require('../web/fight.js');require('../web/team.js')
let n=0,seed=77
Math.random=()=> (seed=seed*16807%2147483647)/2147483647
const mass=s=>s.board.flat().reduce((sum,p)=>sum+(p?.lv||0),0)
for(let j=0;j<150;j++){
 const s=Camp.start(j%4);Camp.choose(s,0)
 for(let t=0;t<70;t++){
  const prev=JSON.stringify(s),m=mass(s),g=s.gold
  const src=Math.floor(Math.random()*15),dst=Math.floor(Math.random()*12)
  const price=Camp.price(s),level=Camp.level(s)
  const err=Camp.move(s,src,dst,src%2===0&&src<12&&Math.random()<.15)
  if(err)assert.equal(JSON.stringify(s),prev)
  else{
   n++
   assert.equal(mass(s),m+level*Number(src>=12))
   assert.equal(s.gold,g-price*Number(src>=12))
   assert.ok(s.board.every(([a,b])=>!b||a))
  }
  assert.equal(s.board.filter(([m])=>m?.cap).length,1)
  if(t%12===11){s.gold+=6;Camp.roll(s)}
 }
}
console.log('10500 moves,',n,'applied. PASS level, gold, support, invalid move rollback')