'use strict'
require('../web/fight.js');require('../web/team.js')
const assert=require('node:assert/strict')
const g=Guild.fresh()
let t=Camp.start(0,123)
Camp.choose(t,0)
Guild.record(g,t,false)
assert.equal(g.xp,1)
assert.ok(Camp.retry(t));Guild.record(g,t,false)
assert.equal(g.xp,1)
assert.equal(g.runs,1);assert.equal(g.heroes.length,3)
assert.ok(Camp.retry(t,true));Guild.record(g,t,true);assert.equal(g.xp,3)
for(let d=0;d<6;d++){
 const x=Camp.start(Camp.captains[d],47,9,d,1)
 const initial=x.options
 assert.ok(Camp.redraw(x));assert.ok(!Camp.redraw(x))
 assert.ok(x.options.every(id=>!initial.includes(id)))
 assert.equal(x.maxHp,165);assert.equal(x.free,2);assert.equal(x.gold,9)
 for(let n=0;n<9;n++){
  Camp.choose(x,0)
  if(x.phase==='path')Camp.choose(x,1)
  Guild.record(g,x,true)
  const copy=JSON.stringify(g)
  Guild.record(g,x,true);assert.equal(JSON.stringify(g),copy)
  if(n<8)assert.ok(Camp.next(x))
 }
 assert.equal(g.tier,Math.min(5,d+1))
}
assert.equal(g.wins,6);assert.equal(g.runs,7);assert.equal(g.foes.length,9)
assert.equal(Guild.level(g),9);assert.ok(Guild.badges(g).slice(0,6).every(b=>b[1]))
assert.equal(t.maxHp,150)
const h=(id,lv=1)=>({id,lv})
t.board=[[h(17),null],[h(1),null],[h(17),null],[h(1,2),null],[h(17),null],[h(0),h(17)]]
assert.equal(Camp.move(t,6,2),'')
assert.deepEqual(t.board.map(([m])=>m?.power||0),[2,0,2,0,2,0])
assert.equal(t.board[5][1].power,undefined)
assert.equal(Camp.move(t,0,4),'');assert.equal(t.board[2][0].power,4)
t.board[1][1]=h(1)
assert.equal(Camp.move(t,3,2),'');assert.equal(t.board[2][0].power,6)
t.board[1][1]=h(8);t.shop=[8,2,3];t.gold=3
assert.equal(Camp.move(t,12,3),'');assert.equal(t.board[2][0].power,6)
console.log('PASS guild: 6 tiers, base badges, redraw, records, growth, support isolation')
for(const [x,y] of [[1,7],[7,1],[4,4]]){
 t.board=[[h(17),null],[h(2,x),null],[h(2,y),null],[null,null],[null,null],[null,null]]
 assert.equal(Camp.move(t,4,2),'')
 assert.equal(t.board[0][0].power,2*Math.min(x,y))
}