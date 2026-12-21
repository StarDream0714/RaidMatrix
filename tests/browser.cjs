const {chromium}=require('../build/node_modules/playwright-core')
const path=require('node:path'),fs=require('node:fs'), assert=require('node:assert/strict')
;(async()=>{
const browser=await chromium.launch({executablePath:'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',headless:true,args:['--allow-file-access-from-files']})
try{
 const p=await browser.newPage({locale:'zh-CN',viewport:{width:390,height:844},hasTouch:true,isMobile:true})
 let errs=[]
 p.on('pageerror',e=>{errs.push(e.message);console.log('ERROR',e)})
 p.on('console',m=>{if(m.type()==='error')console.log(m.text())})
 const click=q=>p.locator(q).first().tap({timeout:6500}), pos=n=>'[data-pos="'+n+'"]',tap=n=>click(pos(n)), shot=async(name)=>{await p.waitForTimeout(250);await p.screenshot({path:'build/'+name+'.png'})}
 const target='file:///'+path.resolve('web/index.html').replaceAll('\\','/')

 await p.addInitScript(()=>{let rng=707;Math.random=()=> (rng=16807*rng%2147483647)/2147483647})
 await p.goto(process.argv[2]||target)
 const choice=i=>click('[data-choice="'+i+'"]')
 await shot('home10')
 await click('#guild');await shot('guild10');await click('#home')
 await click('#book');await click('summary');await shot('book10');await click('[data-page="1"]');await click('[data-page="2"]');await click('#home')
 await p.setViewportSize({width:844,height:390});await shot('wide10')
 await p.setViewportSize({width:360,height:640});await shot('homeSmall10')
 await click('#depart');await shot('leadersSmall')
 await p.setViewportSize({width:390,height:844})
 await shot('captains')
 await choice(0);await shot('relic');await choice(0);await shot('mobile')
 const get=()=>p.evaluate(()=>s)
 async function dragSlot(a,b){
  const center=async n=>{let x=await p.locator(pos(n)).boundingBox();return {x:x.x+x.width/2,y:x.y+x.height/2}}
  const src=await center(a),dst=await center(b)
  const c=await p.context().newCDPSession(p)
  for(let [type,points] of [['touchStart',[src]],['touchMove',[dst]],['touchEnd',[]]])await c.send('Input.dispatchTouchEvent',{type,touchPoints:points})
  await c.detach();await p.waitForTimeout(330)
 }
 const {shop:startShop,board:initial}=await get()
 const k=startShop[0]===1?1:0
 await dragSlot(14,0);assert.equal((await get()).board[0][0].lv,initial[0][0].lv+1)
 await click('#undo')
 await tap(12+k);await tap(2);assert.equal((await get()).board[1][1].id,startShop[k])
 await tap(3);await click('#flip');assert.equal((await get()).board[1][0].id,startShop[k])
 await dragSlot(3,6);assert.equal((await get()).board[3][0].id,1)
 await tap(6);await click('#swap');await tap(2)
 assert.equal((await get()).board[1][0].id,1)
 await tap(13-k);await click("#lock");await click("#roll");assert.equal((await get()).shop[1-k],startShop[1-k])
 const before=await get()
 await p.reload();assert.deepEqual(await get(),before)
 await click('#returnGuild');await p.reload();await click('#depart')
 assert.deepEqual(await get(),before)
 await click('#returnGuild');await click('#abandon');await click('#reset');await click('#depart')
 await choice(2);await choice(0)
 await tap(13);await shot('detail');await click('#back')
 await click('#audio');assert.equal(await p.evaluate(()=>sound),false)
 await click('#audio')
 await p.setViewportSize({width:844,height:390});await shot('landscape')
 await p.setViewportSize({width:1280,height:800});await shot('desktop')
 await p.setViewportSize({width:360,height:640});await shot('small')
 await p.setViewportSize({width:390,height:844})
 for(let i=0;i<12;i++){
  for(let j=0;j<4;j++){
   if(await p.evaluate(()=>s.round===8&&Raid.fight(s.board,8,s).win))break
   const move=await p.evaluate(()=>{
    if(s.gold<Camp.price(s))return null
    let top=-Infinity,best
    for(let a=12;a<15;a++)for(let b=0;b<12;b++){
     const copy=clone(s)
     if(Camp.move(copy,a,b))continue
     const f=Raid.fight(copy.board,s.round,copy),last=f.events.at(-1)
     const score=(f.win?3000:0)-last.enemy+last.hp*.6+Math.min(120,last.shield)*.25-f.time*5
     if(score>top){top=score;best=[a,b]}
    }
    return best
   })
   if(!move)break
   await tap(move[0]);await tap(move[1])
  }
  await click('#go')
  if(i===0){
   await click('#go');assert.ok(await p.evaluate(()=>pause));await click('#go')
   await click('#rate');await click('#rate')
   await p.waitForTimeout(1470);await shot('fight')
  }
  await p.locator('dialog[open],main.between #journey').waitFor({timeout:18000})
  console.log('RESULT',await p.locator('dialog[open] #paper,main.between #journey').textContent())
  if(await p.locator('#next').count()){
   if((await get()).round===0){
    await p.waitForTimeout(550);await shot('payout')
    const paid=await get()
    assert.equal(paid.paid,5)
    await p.reload()
    assert.equal((await get()).gold,paid.gold)
    await click('#peek');await click('#resumeScene')
    assert.equal((await get()).gold,paid.gold)
   }
   await click('#next')
   const state=await get()
   if(state.phase==='event'){
    await shot('event');await click('#peek');await click('#resumeScene');await choice(2);await shot('path');await choice(0)
   }else if(state.phase==='market'){
    await shot('market');await choice(state.options.findIndex(x=>x!==7))
    await shot('shop');await click('#tab')
   }else await choice(0)
   continue
  }
  if(await p.locator('#retry').count()){
   await click('#retry')
   const shift=await p.evaluate(()=>{
    for(let a=0;a<12;a+=2)for(let b=0;b<12;b+=2){
     const t=clone(s)
     if(!Camp.move(t,a,b,true)&&Raid.fight(t.board,t.round,t).win)return [a,b]
    }
   })
   if(shift){
    console.log('REPOSITION',shift)
    await tap(shift[0]);await click('#swap');await tap(shift[1])
   }else if((await get()).gold>3)await click('#roll')
   continue
  }
  await shot('end');assert.equal(await p.locator('h3').textContent(),'远征凯旋')
  const xp=await p.evaluate(()=>guild.xp)
  assert.ok(xp>=24)
  await p.reload();assert.equal(await p.evaluate(()=>guild.xp),xp)
  assert.equal(await p.evaluate(()=>guild.tier),1)
  await click('#reset');assert.equal((await get()).round,0);break
 }
 assert.equal((await get()).round,0)
 await click('#guild');await shot('earned10');await click('#home');await click('#down')
 await click('#depart');await choice(3);await choice(0);await click('#help');await click('#close')
 const funds=(await get()).gold
 await dragSlot(0,12);assert.equal((await get()).gold,funds)
 await dragSlot(2,12);assert.equal((await get()).gold,funds+1)
 await click('#undo');assert.equal((await get()).gold,funds)
 await dragSlot(2,12);await dragSlot(4,13)
 assert.equal((await get()).board.filter(c=>c[0]).length,1)
 await click('#go')
 await p.waitForFunction(()=>!!game,undefined,{timeout:2500});await p.locator('#retry').waitFor({timeout:27000});await shot('lost')
 await p.reload();assert.equal((await get()).phase,'lost')
 const priorLoss=await get()
 assert.equal(await p.locator('#ad').count(),0)
 await click('#retry');assert.equal((await get()).retries,1);assert.equal((await get()).gold,priorLoss.gold)
 await p.evaluate(()=>{s.phase='lost';s.report={stats:summary,enemy:20,time:45};window.RaidReward=async()=>false;save();outcome()})
 for(const result of ['cancel','error']){
  if(result==='error')await p.evaluate(()=>{window.RaidReward=async()=>{throw Error('offline')}})
  await click('#ad')
  assert.equal((await get()).retries,1);assert.equal((await get()).gold,priorLoss.gold)
 }
 await p.evaluate(()=>{window.RaidReward=async()=>true})
 await click('#ad')
 await p.reload()
 const retried=await get()
 assert.equal(retried.phase,'camp');assert.equal(retried.retries,0)
 assert.equal(retried.gold,priorLoss.gold+3);assert.deepEqual(retried.board,priorLoss.board)
 assert.deepEqual(errs,[]);console.log('PASS browser')
}finally{await browser.close()}
})()