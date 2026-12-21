'use strict'
const {chromium}=require('../build/node_modules/playwright-core')
const assert=require('node:assert/strict')
const {pathToFileURL}=require('node:url')
;(async()=>{
 const b=await chromium.launch({channel:'msedge',headless:true,args:['--allow-file-access-from-files']})
 try{
  const errors=[],url=pathToFileURL('build/RaidMatrix.html').href
  const p=await b.newPage({locale:'zh-CN',viewport:{width:354,height:626},hasTouch:true,isMobile:true})
  p.on('pageerror',e=>errors.push(e.message))
  await p.goto(url)
  const old=await p.evaluate(()=>{
   const o=Camp.start(2,166300)
   Camp.choose(o,1)
   const data=JSON.stringify({s:o,sound:true,speed:2,guild:Guild.fresh(),lobby:false,tier:0,variant:0})
   localStorage.setItem('raid-matrix-h5-10',data)
   localStorage.removeItem(key)
   return data
  })
  await p.reload()
  assert.deepEqual(await p.evaluate(()=>[s.captain,s.phase,speed]),[2,'camp',2])
  await p.tap('#help')
  assert.equal(await p.locator('#music,#restart,#sell').count(),0)
  await p.tap('#close');await p.tap('#audio')
  assert.equal(await p.evaluate(()=>localStorage.getItem('raid-matrix-h5-10')),old)
  await p.reload()
  assert.equal(await p.evaluate(()=>sound),false)
  const clipsTest=await p.evaluate(async()=>{
   const ac=new OfflineAudioContext(2,44100,44100)
   return Promise.all(Object.values(clips).map(async data=>{
    const buf=await ac.decodeAudioData(Uint8Array.from(atob(data),x=>x.charCodeAt(0)).buffer)
    return buf.getChannelData(0).reduce((a,v)=>Math.max(a,Math.abs(v)),0)
   }))
  })
  console.log('Decoded peaks',clipsTest.map(n=>n.toFixed(3)))
  assert.equal(clipsTest.length,11)
  assert.ok(clipsTest.every(n=>n>0.001&&n<1))
  for(const [width,height] of [[320,568],[354,626],[390,844],[980,1740]]){
   await p.setViewportSize({width,height})
   await p.reload()
   const f=width>760?p.frames()[1]:p
   await f.waitForSelector('#go')
   const dims=await f.evaluate(()=>[document.documentElement.scrollWidth-innerWidth,document.querySelector('#go').getBoundingClientRect().bottom-innerHeight,getComputedStyle(document.querySelector('#desk')).display])
   console.log(width,height,dims)
   assert.ok(dims[0]<=1&&dims[1]<=1&&dims[2]==='block')
   await f.tap('#go')
   await f.tap('#go')
   assert.ok(await f.evaluate(()=>pause))
  }
  assert.deepEqual(errors,[])
  console.log('PASS v10 save, sound settings, decoded audio, touch portrait')
 }finally{await b.close()}
})()
