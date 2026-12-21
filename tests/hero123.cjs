'use strict'
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm')
require('../web/fight.js')
require('../web/team.js')
const unit=(id,lv=1,cap=false)=>({id,lv,...cap?{cap:true}:{}})
const cells=rows=>Array.from({length:6},(_,i)=>[rows[i]?.[0]??null,rows[i]?.[1]??null])
const run=(rows,rd=0,opt={})=>Raid.fight(cells(rows),rd,opt)
const ev=(f,i)=>f.events.find(e=>e.i===i)
const H=Raid.heroes[18]

// 新英雄与越界校验
assert.equal(Raid.heroes.length,19)
assert.deepEqual([H.name,H.cd,H.main,H.sub],['勇者',2.4,'并肩：@hit4L，每名相邻主战追加@hit2L','助阵：每次行动每名相邻主战追加@hit1L'])
assert.throws(()=>run([[unit(19)]]),/0\.\.18/)
assert.doesNotThrow(()=>run([[unit(18)]]))

// 主战并肩：基础4L，每名相邻主战追加2L；CD 2.4
assert.equal(ev(run([[unit(18)]]),0).t,2.4)
assert.equal(ev(run([[unit(18)]]),0).dmg,8)
assert.equal(ev(run([[unit(18)],[unit(0)]]),0).dmg,12)
assert.equal(ev(run([[unit(0)],[unit(18)],[unit(0)]]),1).dmg,16)

// 支援助阵：以宿主为中心，每名相邻主战追加1L，含共享支援
assert.equal(ev(run([[unit(0),unit(18)]]),0).dmg,6)
assert.equal(ev(run([[unit(0),unit(18)],[unit(0)]]),0).dmg,8)
assert.equal(ev(run([[unit(0),unit(18,3)],[unit(0)]]),0).dmg,10)
assert.equal(ev(run([[unit(0),unit(18)],[unit(0)]],0,{relics:[23]}),1).dmg,8)

// 队长天赋：仅带cap标记的勇者主战给相邻主战+15%攻速
assert.equal(ev(run([[unit(2,1)],[unit(18)]]),0).t,2.8)
assert.equal(ev(run([[unit(2,1)],[unit(18,1,true)]]),0).t,2.4)

// 招募、解锁、奖励、队友方案、专卖店
assert.equal(Camp.captains.at(-1),18)
assert.equal(Camp.captains.length,7)
assert.equal(Camp.required.at(-1),2)
assert.equal(Camp.talents[18],'与勇者队长相邻的主战攻速 +15%')
assert.deepEqual(Camp.pairs[0].at(-1),[0,1])
assert.deepEqual(Camp.pairs[1].at(-1),[4,6])
assert.ok(Camp.stores[0][1].includes('勇者')&&Camp.stores[0][2].includes(18))
assert.ok(Guild.rewards[1].includes('勇者'))
assert.equal(Guild.level({xp:5}),2)
const a=Camp.start(18,47),b=Camp.start(18,47,9,0,1)
assert.deepEqual(a.board.slice(0,3).map(([m])=>m.id),[18,0,1])
assert.equal(a.board[0][0].cap,true)
assert.deepEqual(b.board.slice(0,3).map(([m])=>m.id),[18,4,6])
let recruited=false
for(let seed=1;seed<=500&&!recruited;seed++)recruited=Camp.start(0,seed).shop.includes(18)
assert.ok(recruited)

// 六面旗帜保留原六位队长条件，加入勇者后仍可达成
const badge=g=>Guild.badges(g).find(x=>x[0]==='六面旗帜')[1]
const g=Guild.fresh()
g.clears={0:0,1:0,2:0,3:0,4:0,6:0}
assert.ok(badge(g))
g.clears[18]=0
assert.ok(badge(g))
delete g.clears[6]
assert.ok(!badge(g))

// 美术colors/people同步为19名英雄
const canvas=()=>({width:0,height:0,getContext:()=>({fillStyle:'',globalCompositeOperation:'',fillRect(){},drawImage(){},save(){},restore(){},translate(){},scale(){},createLinearGradient:()=>({addColorStop(){}})}),toDataURL:()=>'data:image/png;base64,'})
const Art=vm.runInNewContext(fs.readFileSync(__dirname+'/../web/art.js','utf8')+';globalThis.Art=Art',{document:{createElement:canvas}})
assert.equal(Art.colors.length,Raid.heroes.length)
assert.equal(Art.people.length,Raid.heroes.length)
assert.equal(Art.urls.length,Raid.heroes.length)
assert.ok(Art.people[18]&&Art.people[18]!==Art.people[17])

console.log('PASS hero123: 勇者 CD/主战/支援/队长/招募/奖励/六面旗帜/美术')
