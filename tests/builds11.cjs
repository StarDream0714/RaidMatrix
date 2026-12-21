'use strict'
const {run}=require('./sim.cjs')
const n=+(process.argv[2]||200)
for(const [j,[p,c]] of [[7,2],[7,2],[7,2],[6,0],[2,2],[1,0],[4,3],[3,1],[5,1],[3,1],[1,0],[3,1]].entries()){
 const rule=j>8?21:20+j, tally=[0,0,0]
 let count=0, example=false
 for(let i=0;count<n;i++){
  const seed=1+(i+17)*7919
  if(Camp.start(c,seed).options[0]!==rule)continue
  const {wins,s}=run(p,seed,true,false,null,{rule,captain:c,shieldSub:j===11})
  count++
  for(let k=0;k<3;k++)if(wins>=3*(k+1))tally[k]++
  if(wins===9&&!example)example=seed
 }
 console.log(Camp.relics[rule][0],Raid.heroes[c].name,j===11?"盾支援":"",tally.join('/'),example)
}
