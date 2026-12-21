'use strict'
// The payout is persisted with the win. Reopening the scene just draws an open chest.
let openedAt=null
function celebrate(cue="level"){
 openedAt=performance.now()
 mix.fx(cue,.72)
 const start=openedAt
 setTimeout(()=>{if(start===openedAt&&!lobby&&document.hasFocus())mix.fx('coins',.41)},340)
}
function drawChest(w,now){
 const t=openedAt===null?2:(now-openedAt)/1000
 const quiet=prefs.simple||matchMedia('(prefers-reduced-motion: reduce)').matches
 const x=Math.round(w*.785)
 const rect=(x,y,b,h,c)=>{ctx.fillStyle=c;ctx.fillRect(Math.round(x),Math.round(y),b,h)}
 const dark='#291727',gold='#ffbf40',light='#fff298',wood='#b75227'
 ctx.save()
 ctx.translate(x,118)
 if(!quiet&&t<.32)ctx.translate(0,-12*Math.sin(Math.PI*t/.32))
 const open=t>=.32||quiet
 rect(-29,-4,58,6,'#0d142681')
 if(open){
  const glow=ctx.createRadialGradient(0,-28,5,0,-28,63)
  glow.addColorStop(0,'#fff5b5');glow.addColorStop(1,'#ffb42200')
  rect(-64,-92,128,120,glow)
 }
 if(s.round%3===2){
  for(const side of [-1,1])for(let i=0;i<3;i++)rect(side*(26+i*4)-2,-20-6*i,5,16-i*3,i===1?'#ffda55':'#eee6ff')
 }
 const top=open?-49:-38
 rect(-24,top,48,20,dark);rect(-21,top+3,42,14,gold)
 rect(-18,top+6,36,10,open?'#6b3340':wood)
 if(open){
  rect(-24,-31,48,10,light)
  for(let i=0;i<7;i++)rect(-22+i*6,-31-(i*7%5),6,7,i%2?gold:light)
 }
 rect(-26,-24,52,24,dark);rect(-23,-21,46,17,wood)
 rect(-22,-10,44,5,'#79302a')
 for(const a of [-19,14])rect(a,-21,5,17,gold)
 rect(-23,-22,46,4,gold);rect(-23,-22,46,2,light)
 rect(-7,-23,14,13,dark);rect(-5,-22,10,10,gold);rect(-2,-20,4,6,dark)
 if(open&&!quiet&&t<1.55)for(let i=0;i<14;i++){
  const p=(t-.32-i*.021)/.87
  if(p<0||p>1)continue
  const a=(i%2?1:-1)*(24+i*3)*p,b=-30-4*p*(1-p)*(36+i%5*8)+29*p
  ctx.globalAlpha=Math.min(1,(1-p)*5)
  const r=1+Math.round(3*Math.abs(Math.cos(12*p+i)))
  rect(a-r-1,b-1,2*r+2,11,'#ad5917');rect(a-r,b,r*2,8,gold);rect(a-r,b,r,5,light)
 }
 ctx.restore()
}
