'use strict'
const {chromium}=require('../build/node_modules/playwright-core')
const assert=require('node:assert/strict'),http=require('node:http'),fs=require('node:fs')
const listen=fn=>new Promise(resolve=>{const s=http.createServer(fn).listen(0,'127.0.0.1',()=>resolve(s))})
;(async()=>{
 const game=await listen((req,res)=>{res.setHeader('Content-Type','text/html;charset=utf-8');res.end(fs.readFileSync('build/RaidMatrix.html'))})
 const host=await listen((req,res)=>res.writeHead(200,{'Content-Type':'text/html'}).end('<!doctype html><meta name="viewport" content="width=device-width"><style>html,body{height:100%}*{margin:0;border:0}iframe{display:block;width:100%;height:100%}</style><iframe allowfullscreen sandbox="allow-scripts '+(req.url==='/blocked'?'':'allow-same-origin')+'" src="http://127.0.0.1:'+game.address().port+'/"></iframe>'))
 const b=await chromium.launch({channel:'msedge'})
 const test=async(locale,width,height,blocked=false)=>{
  const touch=width<600,errors=[]
  const p=await b.newPage({locale,viewport:{width,height},isMobile:touch,hasTouch:touch})
  p.on('pageerror',e=>errors.push(e.message));p.setDefaultTimeout(5000)
  await p.goto('http://127.0.0.1:'+host.address().port+(blocked?'/blocked':'/'))
  let f=p.frames()[1]
  const tap=q=>f.locator(q).first()[touch?'tap':'click']()
  const language=locale.split('-')[0]
  await f.waitForSelector('#depart')
  assert.equal(await f.evaluate(()=>lang),language)
  const scan=async label=>{
   const [untranslated,clip]=await f.evaluate(()=>[lang==='en'?document.body.innerText.replace(/中文|日本語/g,'').match(/[\u3400-\u9fff]+/g):null,document.documentElement.scrollWidth-innerWidth])
   if(untranslated||clip>1)errors.push([locale,width,label,untranslated,clip].join(" "))
  }
  await scan('home')
  if(blocked){
   assert.equal(await f.evaluate(()=>offline),true)
   await tap('#depart');await tap('[data-choice]');await tap('[data-choice]');await tap('#go')
   assert.ok(await f.evaluate(()=>game.time>0));await p.close();return
  }
  await tap('#settings');assert.equal(await f.isChecked('[data-pt-on]'),false)
  await tap('[data-pt-on]');await scan('settings')
  if(width===960){
   await tap('#fullscreen');await f.waitForFunction(()=>!!document.fullscreenElement)
   await f.evaluate(()=>document.exitFullscreen())
  }
  await tap('#home')
  for(const q of ['#guild','#book','[data-page="1"]','[data-page="2"]']){
   if(q==='#book')await tap('#home')
   await tap(q)
   await f.evaluate(()=>document.querySelectorAll('details').forEach(e=>e.open=true));await scan(q)
  }
  await tap('#home');await tap('#practice');await scan('tutorial')
  const fight=async end=>{await tap('#go');await f.evaluate(()=>elapsed=46);await f.waitForSelector(end);await scan(end)}
  await fight('#reposition');await tap('#reposition')
  const pos=n=>'[data-pos="'+n+'"]'
  await tap(pos(0));await tap(pos(2));await scan('swap')
  await fight('#supportLesson');await tap('#supportLesson');await scan('support')
  await tap(pos(0));await tap(pos(5));await fight('#leave');await tap('#leave')
  await tap('#depart');await scan('captains');await tap('[data-choice="2"]');await scan('draft');await tap('[data-choice="1"]')
  await scan('camp')
  await f.evaluate(()=>{s.board[1][0]={id:18,lv:1};s.board[2][0]={id:1,lv:1};render()})
  await tap(pos(2));await scan('hero');await tap('#back')
  await tap(pos(4));await tap(pos(3));await scan('move')
  await f.evaluate(()=>{s.captain=3;s.relics=[];s.board=[[{id:3,lv:1,cap:true},null],...Array.from({length:5},()=>[null,null])];camp()})
  await fight('#retry')
  assert.equal(await f.locator('#ad').count(),0)
  await tap('#retry');await tap('#returnGuild');await tap('#settings')
  const out=await f.inputValue('.pt-out')
  assert.match(out,/run=1 finish=0 lesson=1 move=0 support=1 loss=1 retry=1/)
  await tap('[data-pt-on]');assert.ok(await f.evaluate(()=>localStorage.getItem('raid-matrix-h5-playtest')===null))
  const other=language==='en'?'ja':'en'
  await f.selectOption('.language',other)
  await p.reload();f=p.frames()[1];await f.waitForSelector('#depart')
  assert.deepEqual(await f.evaluate(()=>[lang,s.retries]),[other,1])
  await tap('#depart');await scan('resume')
  await f.evaluate(()=>{guild.xp=5;buttons.reset();Math.random=()=>0.25})
  await tap('#depart');await tap('[data-choice="18"]');await tap('[data-choice="1"]')
  await tap(pos(0));await tap('#swap');await tap(pos(2))
  assert.equal(await f.evaluate(()=>s.board[1][0].id),18)
  await tap(pos(2));await scan('hero captain');await tap('#back')
  await fight('#next');await tap('#next');await scan('event')
  await tap('[data-choice="2"]');await scan('path');await tap('[data-choice="0"]')
  await tap('#help');await scan('help');await tap('#close')
  assert.deepEqual(errors,[]);await p.close()
  console.log('PASS',locale,width,height,out)
 }
 try{
  await Promise.all([test('en-US',960,640),test('ja-JP',390,844),test('zh-CN',354,626)])
  await Promise.all([test('en-US',354,626),test('ja-JP',1280,720),test('en-US',390,844,true)])
  console.log('PASS iframe, fullscreen, restricted storage, language, lessons, support, retry, opt-in and delete')
 }finally{await b.close();host.close();game.close()}
})()