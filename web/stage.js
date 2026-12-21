'use strict'
let journeyAt=0
function travel(){
 mix.fx('travel')
 if(prefs.simple)return
 journeyAt=performance.now()
 const b=document.createElement('button')
 b.id='crossing';b.textContent=T('第 '+(act()+1)+' 幕　'+Camp.regions[act()])
 b.onclick=()=>{journeyAt=0;b.remove()}
 $('#field').append(b)
 setTimeout(()=>b.remove(),1050)
}
function scenery(w,now){
 let t=(now-journeyAt)/950
 if(!journeyAt||t>=1||s.phase!=='relic'||!act()){
  journeyAt=0
  ctx.drawImage(Art.maps[act()],0,0,w,144)
  return 0
 }
 const dx=Math.round(w*t*t*(3-2*t))
 ctx.drawImage(Art.maps[act()-1],-dx,0,w,144)
 ctx.drawImage(Art.maps[act()],w-dx,0,w,144)
 return Math.sin(Math.PI*t)
}
// 前排的静态屏障也用于简化特效模式。
function barrier(x,z){
 const hitFlash=game&&!prefs.simple&&elapsed-hit[6]<.18*Math.sqrt(speed)
 ctx.save()
 ctx.translate(Math.round(x),91);ctx.scale(z,z)
 ctx.beginPath()
 ctx.moveTo(-5,-29);ctx.lineTo(6,-21);ctx.lineTo(10,-10);ctx.lineTo(10,10);ctx.lineTo(6,21);ctx.lineTo(-5,29)
 ctx.fillStyle=hitFlash?'#ddffffcf':'#199cec77';ctx.fill()
 ctx.lineJoin='round';ctx.lineWidth=5;ctx.strokeStyle='#1169a7cc';ctx.stroke()
 ctx.lineWidth=2;ctx.strokeStyle=hitFlash?'white':'#8cffff';ctx.stroke()
 ctx.beginPath();ctx.moveTo(4,-9);ctx.lineTo(11,0);ctx.lineTo(4,9);ctx.lineTo(-2,0);ctx.closePath()
 ctx.fillStyle='#0670c5';ctx.fill();ctx.stroke();ctx.fillStyle='white';ctx.fillRect(3,-3,2,6)
 ctx.restore()
}
function aura(w){
 if(prefs.simple||!index)return
 const e=game.events[index-1],x=.785*w
 function pixel(a,b,c,h,color){
  ctx.fillStyle=color;ctx.fillRect(Math.round(a),Math.round(b),c,h)
 }
 const tick=elapsed/Math.sqrt(speed)
 for(let i=0;i<12;i++){
  const p=(tick*1.75+i*.618)%1,xx=x+(i*19%86)-42
  if(e.fire&&i<4+e.fire/4){
   const a=117-p*(10+Math.min(27,e.fire))
   pixel(xx,a,5,6,'#ff4f2388');pixel(xx,a+3,3,5,'#ffc637cc')
  }
  if(e.poison&&i<4+e.poison/4)pixel(xx+4*Math.sin(tick+i),121-p*15,8,4,'#a3fd39aa')
  if(elapsed-hit[8]<.32*Math.sqrt(speed))pixel(w*.31+(i-6)*14,105-p*34,4,4,'#66ffc6')
 }
 if(elapsed-hit[9]<.26*Math.sqrt(speed)){
  ctx.strokeStyle='#acfaff';ctx.lineWidth=2;ctx.beginPath()
  loc.forEach((f,i)=>{if(s.board[i][0]){ctx.lineTo(w*f-13,70+i%3*6);ctx.lineTo(w*f,89)}});ctx.stroke()
 }
}
