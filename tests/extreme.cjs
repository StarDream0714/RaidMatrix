'use strict'
require('../web/fight.js')
const assert=require('node:assert/strict')
// 自由给定阵容，上下限探针。每队 18 级总量、3 遗物，未考虑招募概率。
const builds=[
 ['盾墙',0,[4,5,14],[[0,4,0,2],[13,4,0,2],[13,3,0,1],[4,2]]],
 ['圣火',3,[6,13,1],[[3,4,3,2],[1,3,3,2],[4,2],[16,3,9,2]]],
 ['毒雨',1,[7,13,1],[[1,3,1,2],[4,2,14,2],[1,2,14,2],[8,3,1,2]]],
 ['焚城',2,[8,13,1],[[2,4,12,2],[4,2,12,1],[12,4,4,1],[1,2,12,2]]],
 ['焚城换防',2,[8,13,1],[[2,4,12,2],[4,2,12,1],[12,4,4,1],[1,2,0,2]]],
 ['孤狼',1,[0,3,12],[[1,1],[15,17]]],
 ['冰封',0,[10,0,2],[[0,2],[7,4],[7,3],[7,3],[11,4],[4,2]]],
 ['龙枪',1,[3,11,12],[[1,1],[11,12,4,5]]],
 ['龙枪换防',1,[3,11,12],[[1,1],[11,10,4,5],[7,2]]],
 ['满编',0,[2,1,13],[[0,2,1,1],[4,2,7,1],[1,2,10,1],[13,2,12,1],[17,2,3,1],[5,2,11,1]]],
 ['闪电阵',4,[1,13,11],[[1,2,1,1],[10,4,3,1],[1,2,0,1],[7,1],[4,3],[1,3]]],
 ['烈焰阵',2,[8,1,13],[[2,3,0,1],[12,3,4,1],[1,1,12,2],[7,2],[1,2,12,1],[3,2]]],
 ['锻造阵',6,[10,2,11],[[5,4],[6,3],[5,3],[1,1,13,2],[7,2],[0,3]]],
 ['全牧',3,[0,1,4],[[3,18]]]
]
for(const [name,captain,relics,rows] of builds){
 const board=Array.from({length:6},(_,i)=>{
  const [id,lv,k,n]=rows[i]||[]
  return [id==null?null:{id,lv},k==null?null:{id:k,lv:n}]
 })
 assert.equal(board.flat().reduce((n,h)=>n+(h?.lv||0),0),18)
 const x=Raid.fight(board,8,{captain,relics}),e=x.events.at(-1)
 assert.ok(x.time<=45&&x.events.length<3000)
 assert.ok(x.events.every(e=>e.hp>=0&&e.hp<=150&&e.shield>=0&&e.enemy>=0))
 assert.equal(x.win,Raid.fight(board,8,{captain,relics,fast:true}).win)
 const pro=Raid.fight(board,8,{captain,relics,difficulty:5,maxHp:165,fast:true})
 console.log(name,'联动',x.events.flatMap(e=>e.links||[]).length,'进阶V',pro.win?'胜':'负',x.win?'胜':'负',x.time,'队伍',e.hp,'盾',e.shield,'敌',e.enemy)
}