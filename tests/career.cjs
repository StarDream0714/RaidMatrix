'use strict'
const {run}=require('./sim.cjs')
// 每份新档持续挑战当前已开放的最高层，按购买偏好固定使用初始四队长之一。
const levels=[],layers=[]
for(let i=0;i<240;i++){
 const g=Guild.fresh()
 for(let j=1;j<=12;j++){
  run(i%8,7919*(100+i*12+j),true,false,null,{guild:g,rank:Guild.level(g),difficulty:g.tier})
  if(!levels[j]){levels[j]=Array(9).fill(0);layers[j]=Array(6).fill(0)}
  levels[j][Guild.level(g)-1]++
  layers[j][g.tier]++
 }
}
for(const j of [1,3,5,8,12])console.log('局数',j,'公会1-9',levels[j].join('/'),'开放0-5',layers[j].join('/'))