'use strict'
const assert=require('node:assert/strict')
require('../web/fight.js')
require('../web/team.js')
const C=Camp
const start=()=>{let s=C.start(0,47);s.shop=[3,4,0];s.options=[0,1,2];C.choose(s,0);return s}
const s=start()
const reject=(f)=>{const before=JSON.stringify(s);assert.ok(f());assert.equal(JSON.stringify(s),before)}
reject(()=>C.sell(s,0));reject(()=>C.move(s,0,2));reject(()=>C.move(s,0,1))
assert.equal(C.move(s,14,0),'');assert.equal(s.board[0][0].lv,2)
assert.equal(C.move(s,12,2),'');assert.equal(s.board[1][1].id,3)
assert.equal(C.move(s,3,2),'');assert.equal(s.board[1][0].id,3)
assert.equal(C.move(s,3,6),'');assert.equal(s.board[3][0].id,1)
assert.equal(C.move(s,6,0,true),'');assert.ok(s.board[3][0].cap)
assert.equal(C.sell(s,0),'');assert.equal(s.gold,1)
s.lock=1;assert.equal(C.roll(s),'');assert.equal(s.shop[1],4)
reject(()=>C.roll(s));reject(()=>C.move(s,12,0))
s.phase='won';assert.ok(C.next(s));assert.equal(s.shop[1],4);assert.ok(!C.next(s))
s.phase='lost'
const funds=s.gold,board=JSON.stringify(s.board)
s.shop.fill(null)
assert.ok(C.retry(s));assert.equal(s.gold,funds);assert.equal(s.retries,1)
assert.ok(s.shop.every(x=>x==null));assert.ok(!C.retry(s,true))
s.phase='lost';assert.ok(C.retry(s,true));assert.equal(s.gold,funds+3);assert.equal(s.retries,0)
assert.equal(JSON.stringify(s.board),board)
s.phase='lost';assert.ok(!C.retry(s,true));assert.ok(!C.retry(s))
for(const i of C.stores.keys()){
 const t=start()
 t.phase='market';t.options=[i];assert.ok(C.choose(t,0))
 if(i===7){
  assert.equal(C.barter(t,0),'');assert.equal(t.gold,1);assert.ok(C.barter(t,1))
 }else{
  assert.equal(C.move(t,12,6),'');assert.equal(t.board[3][0].lv,i===6?2:1)
  assert.equal(t.gold,i===6?1:3)
 }
}
for(let i=0;i<6;i++)for(let n=0;n<3;n++){
 const t=start();t.phase='event';t.prize=6;t.event=i
 const allowed=!C.choices(t)[n][3];assert.equal(C.choose(t,n),allowed)
 assert.ok(t.board.some(([m])=>m?.cap))
}
for(let seed=1;seed<=150;seed++){
 let t=C.start(seed%4,seed*8881)
 for(let r=0;r<9;r++){
  t=JSON.parse(JSON.stringify(t))
  assert.equal(t.round,r)
  if(r%3===0){
   assert.equal(t.phase,'relic');assert.equal(new Set(t.options).size,3)
   assert.ok(t.options.every(id=>!t.relics.includes(id)));C.choose(t,seed%3)
  }else if(r%3===1){
   assert.equal(t.phase,'event');const c=C.choices(t)
   C.choose(t,c[seed%3][3]?2:seed%3);assert.equal(t.phase,'path')
   C.choose(t,seed%2)
  }else{
   assert.equal(t.phase,'market');C.choose(t,seed%3);if(t.store===7)C.barter(t,0)
  }
  assert.equal(t.phase,'camp')
  assert.ok(t.relics.length<=5);assert.equal(new Set(t.relics).size,t.relics.length)
  if(r!==8){t.phase='won';C.next(t)}
 }
 assert.equal(new Set(t.visited).size,3)
}
console.log('PASS 150 runs, 9 stores, 18 event choices, captain, lock, free & rewarded retry')