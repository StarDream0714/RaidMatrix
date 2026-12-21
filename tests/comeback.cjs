const {chromium}=require('../build/node_modules/playwright-core')
const path=require('node:path'),fs=require('node:fs'), assert=require('node:assert/strict')
;(async()=>{
const browser=await chromium.launch({executablePath:'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',headless:true,args:['--allow-file-access-from-files']})
try{
 const p=await browser.newPage({locale:'zh-CN',viewport:{width:390,height:844},hasTouch:true,isMobile:true})
 let errs=[]
 p.on('pageerror',e=>{errs.push(e.message);console.log('ERROR',e)})
 p.on('console',m=>{if(m.type()==='error')console.log(m.text())})
 const click=q=>p.locator(q).first().tap({timeout:3000}), pos=n=>'[data-pos="'+n+'"]',tap=n=>click(pos(n)), shot=async(name)=>{await p.waitForTimeout(250);await p.screenshot({path:'build/'+name+'.png'})}
 const target='file:///'+path.resolve('web/index.html').replaceAll('\\','/')

 await p.addInitScript(()=>{let rng=707;Math.random=()=> (rng=16807*rng%2147483647)/2147483647})
 await p.goto(process.argv[2]||target)
 const choice=i=>click('[data-choice="'+i+'"]')
 // Freeze the actual v0.11.2 seed 166300 save. Later drafts may legitimately offer different relics.
 const fixture=JSON.stringify({captain:2,seed:1805178251,rank:1,difficulty:0,maxHp:150,redraw:false,
  board:[[2,4,4,1],[0,1,5,1],[1,1,3,2],[2,1,7,2],[6,2],[12,4]].map(([id,lv,a,n],i)=>[{id,lv,cap:!i},a==null?null:{id:a,lv:n}]),
  shop:[15,11,14],gold:1,round:8,phase:'camp',relics:[8,20,23],visited:[5,0,1],elite:false,elites:0,retries:2,adUsed:false,free:1,lock:-1,store:1,extra:[null,null,10]})
 await p.evaluate(json=>{s=JSON.parse(json);lobby=false;speed=4;camp()},fixture)
 const play=async()=>{
  await click('#go')
  await p.locator('dialog[open],main.between #journey').waitFor({timeout:16000})
  return p.evaluate(()=>[s.phase,s.report.enemy,s.report.time,game.events.flatMap(e=>e.links||[]).filter(x=>x.tag==='火花').length])
 }
 const first=await play()
 assert.deepEqual(first,['lost',77,17,0])
 await shot('defeat11');assert.equal(await p.locator('.clue').innerText().then(x=>x.includes('火花 0 次')),true)
 await click('#retry');assert.equal(await p.locator('.slot.review').count(),3);await tap(0);await click('#swap');await tap(8)
 await tap(10);await shot('comeback11');await click('#back')
 const second=await play()
 assert.deepEqual(second,['clear',0,16.8,7])
 assert.match(await p.locator('#journey').innerText(),/逆转胜利.*联动 0 → 7/)
 await shot('comebackWin11')
 await click('#card');await shot('card12')
 assert.ok(await p.locator('#download').getAttribute('href').then(x=>x.startsWith('data:image/png')))
 await click('#close')
 await click('#again')
 assert.deepEqual(await p.evaluate(()=>[s.captain,s.round,s.phase,guild.recent.length]),[2,0,'relic',1])
 assert.deepEqual(errs,[]);console.log('PASS fixed seed / swap 0 & 4',first,second)
}finally{await browser.close()}
})()