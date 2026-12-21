'use strict'
let audio
const mix=(()=>{
 const decoded={}, last={}, FX=.65, MUSIC=.29
 const pct=k=>typeof prefs==='undefined'||!Number.isFinite(+prefs[k])?100:Math.max(0,Math.min(100,+prefs[k]))
 const synth={
  pair:[[0,660,.09,'triangle',.16],[.07,990,.14,'triangle',.16]],
  chain:[[0,523,.07,'triangle',.14],[.06,784,.07,'triangle',.14],[.12,1046,.14,'triangle',.15]],
  sell:[[0,880,.07,'triangle',.14],[.06,587,.14,'triangle',.12]],
  tab:[[0,620,.04,'triangle',.12]],
  bossIn:[[0,150,.55,'sawtooth',.1,55],[0,75,.7,'triangle',.22,48],[.05,220,.16,'square',.04,110]],
  travel:[[0,440,.2,'triangle',.1,880],[.12,660,.2,'triangle',.09,1320]],
  guildUp:[[0,523,.1,'triangle',.14],[.09,659,.1,'triangle',.14],[.18,784,.1,'triangle',.14],[.27,1046,.3,'triangle',.16]],
  badge:[[0,1319,.09,'sine',.14],[.06,1760,.09,'sine',.12],[.12,2093,.24,'sine',.11]],
  clear:[[0,523,.12,'triangle',.15],[.11,659,.12,'triangle',.15],[.22,784,.12,'triangle',.15],[.33,1046,.34,'triangle',.18],[.52,784,.1,'triangle',.11],[.62,1046,.42,'triangle',.17]]
 },gaps={bossIn:700,travel:600,guildUp:500,badge:400,clear:900}
 let fx,bgm,track='',song,voices=0,offset=0,started=0
 function unlock(){
  if(!window.AudioContext||!sound)return
  if(!audio){
   audio=new AudioContext()
   const limiter=audio.createDynamicsCompressor()
   limiter.threshold.value=-9;limiter.ratio.value=6
   limiter.connect(audio.destination)
   fx=audio.createGain();bgm=audio.createGain()
   fx.connect(limiter);bgm.connect(limiter)
   fx.gain.value=FX;bgm.gain.value=MUSIC
  }
  if(audio.state==='suspended')audio.resume().catch(()=>{})
  sync()
 }
 function duck(){
  const t=audio.currentTime,m=pct('music')/100
  bgm.gain.cancelScheduledValues(t)
  bgm.gain.setTargetAtTime((MUSIC-.14*pct('fx')/100)*m,t,.02);bgm.gain.setTargetAtTime(MUSIC*m,t+.22,.12)
 }
 function playSynth(name,volume){
  const t=audio.currentTime+.01,notes=synth[name]
  let end
  for(const [delay,freq,dur,type,gain,to] of notes){
   const o=audio.createOscillator(),g=audio.createGain()
   o.type=type;o.frequency.setValueAtTime(freq,t+delay)
   if(to)o.frequency.exponentialRampToValueAtTime(to,t+delay+dur)
   g.gain.setValueAtTime(.0001,t+delay)
   g.gain.exponentialRampToValueAtTime(gain*volume,t+delay+.012)
   g.gain.exponentialRampToValueAtTime(.0001,t+delay+dur)
   o.connect(g).connect(fx)
   o.start(t+delay);o.stop(t+delay+dur+.03)
   end=o
  }
  voices++;end.onended=()=>voices--
 }
 async function play(name,isSong,volume){
  if(!audio||!sound||document.hidden)return
  if(!isSong&&pct('fx')<=0)return
  const now=performance.now()
  const normal=name==='hit'||name==='zap',limit=name==='coins'?Infinity:normal?3:6
  if(!isSong){
   if(now-(last[name]??-1000)<(synth[name]?gaps[name]??80:normal?110:80)||voices>=limit)return
   last[name]=now
   if(synth[name]){
    if(volume>0)playSynth(name,Math.min(1.5,volume))
    if(volume>.78)duck()
    return
   }
  }
  try{
   decoded[name]??=audio.decodeAudioData(Uint8Array.from(atob(clips[name==='coins'?'coin':name]),c=>c.charCodeAt(0)).buffer)
   const buf=await decoded[name]
   if(!sound||document.hidden||(isSong?name!==track:voices>=limit||performance.now()-now>350))return
   const src=audio.createBufferSource()
   src.buffer=buf
   if(isSong){
    if(song)return
    src.loop=true;src.connect(bgm);song=src
   }else{
    const g=audio.createGain();g.gain.value=volume
    src.connect(g).connect(fx);voices++;src.onended=()=>voices--
    if(name==='coins'){
     for(const [i,rate] of [1.18,.94,1.36,1.07,1.55].entries()){
      const ring=audio.createBufferSource()
      ring.buffer=buf;ring.playbackRate.value=rate
      ring.connect(g);ring.start(audio.currentTime+.065+i*.074)
     }
    }
    if(volume>.78)duck()
   }
   if(name==='guild'){started=audio.currentTime;src.start(0,offset%buf.duration)}
   else src.start()
  }catch{if(isSong&&track===name)track=''}
 }
 function sync(){
  if(!audio)return
  const silence=!sound||document.hidden||!document.hasFocus(),m=pct('music')/100
  fx.gain.value=silence?0:FX*pct('fx')/100
  const t=audio.currentTime
  bgm.gain.cancelScheduledValues(t);bgm.gain.value=MUSIC*m
  const fight=game&&!lobby&&s.phase==='camp'
  const next=silence||fight&&pause?'':fight?s.round%3===2?'boss':'march':'guild'
  if(next===track)return
  if(song&&track==='guild')offset+=audio.currentTime-started
  song?.stop();song=null;track=next
  if(next)play(next,true,1)
 }
 document.addEventListener('pointerdown',unlock,{passive:true})
 document.addEventListener('keydown',unlock)
 window.addEventListener('focus',sync)
 return {unlock,sync,fx:(name,v=.6)=>play(name,false,v)}
})()
