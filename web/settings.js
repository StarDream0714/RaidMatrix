'use strict'
const prefs={music:100,fx:40,simple:false,vibrate:false}
const reduceMotion=matchMedia('(prefers-reduced-motion: reduce)')
let simplePref=reduceMotion.matches
Object.defineProperty(prefs,'simple',{enumerable:true,get:()=>simplePref||reduceMotion.matches,set:v=>{simplePref=!!v}})
function prefPct(k){return Math.max(0,Math.min(100,Number.isFinite(+prefs[k])?+prefs[k]:100))}
function settings(){
 const reduce=reduceMotion.matches
 const bar=(id,label,v)=>'<label class="row" for="'+id+'"><b>'+label+'</b><input id="'+id+'" type="range" min="0" max="100" step="1" value="'+v+'" style="flex:1;min-width:0;accent-color:var(--gold)"><small id="'+id+'Out" style="margin-left:0;width:3.4em;text-align:right">'+v+'%</small></label>'
 const toggle=(id,label,on,note,off)=>'<label class="row"><input id="'+id+'" type="checkbox" style="width:18px;height:18px;accent-color:var(--mint)"'+(on?' checked':'')+(off?' disabled':'')+'><b>'+label+'</b><small>'+note+'</small></label>'
 dialog(nav('设置')+
  '<div class="row"><b>语言</b>'+languageMenu()+(document.fullscreenEnabled?'<button id="fullscreen">'+(document.fullscreenElement?'退出全屏':'全屏')+'</button>':'')+'</div>'+playtest.panel()+
  bar('prefMusic','音乐',prefPct('music'))+bar('prefFx','音效',prefPct('fx'))+
  toggle('prefSimple','简化特效',prefs.simple,reduce?'已跟随系统减少动态效果':'减少粒子和动态效果',reduce)+
  (typeof navigator.vibrate==='function'?toggle('prefVibrate','震动',prefs.vibrate,'组合、升级与关键节点'):'')+
  '<details><summary class="row">玩法说明<small>⌄</small></summary><p>九战 · 共享 150+ 生命 · 限时 45 秒<br>主战按冷却行动。支援没有独立冷却，随主战行动触发，常驻效果持续生效。<br>拖主战换位，拖到下格支援，点同名合并。拖到商店可遣散，撤回可恢复。<br>灼烧、中毒每层每秒造成1点基础伤害，叠加到本战结束。上下左右相邻。绿线新增，红线断开。每局可重整两次。</p></details>'+
  '<details><summary class="row">版本与制作信息<small>⌄</small></summary><p><b>勇者挤一挤！ v0.12.3</b><br>纯本地 H5，无账号、广告或付费。像素画面由 Canvas 与 SVG 绘制。<br>公会曲《晨光驿站》 · 战斗曲《风铃原野》《古龙之门》</p></details>'+
  '<p class="subline" style="font-size:12px">静音后音乐与音效全部关闭，切到后台自动静音。</p>')
}
function settingsInput(e){
 const t=e.target
 if(!t||!t.id)return
 if(t.id==='prefMusic'||t.id==='prefFx'){
  const k=t.id==='prefMusic'?'music':'fx',v=Math.max(0,Math.min(100,+t.value||0))
  if(prefPct(k)===v)return
  prefs[k]=v
  if(k==='fx')prefs.fxSet=true
  const out=document.getElementById(t.id+'Out');if(out)out.textContent=v+'%'
 }else if(t.id==='prefSimple'||t.id==='prefVibrate'){
  const k=t.id==='prefSimple'?'simple':'vibrate',v=!!t.checked
  if(prefs[k]===v)return
  prefs[k]=v
  if(k==='vibrate'&&typeof navigator.vibrate==='function')navigator.vibrate(v?18:0)
 }else return
 mix.sync()
 document.documentElement.classList.toggle('simple',prefs.simple)
 if(typeof save==='function')save()
}
document.addEventListener('input',settingsInput)
document.documentElement.classList.toggle('simple',prefs.simple)
reduceMotion.addEventListener?.('change',e=>{
 if(e.matches)prefs.simple=true
 const c=document.getElementById('prefSimple')
 if(c){c.checked=prefs.simple;c.disabled=e.matches}
})
const settingsVibes={level:18,pair:14,chain:[10,24,12],sell:12,tab:6,bossIn:[36,50,90],travel:[10,36,10],guildUp:[14,36,14,36,22],badge:[12,36,16],clear:[22,50,22,50,60]},
 settingsVibeGap={bossIn:900,clear:1000,guildUp:800,badge:600}
const settingsFx=mix.fx,settingsVibed={}
mix.fx=(name,v)=>{
 const now=performance.now(),gap=settingsVibeGap[name]??110
 if(settingsVibes[name]&&prefs.vibrate&&typeof navigator.vibrate==='function'&&!document.hidden&&document.hasFocus()&&now-(settingsVibed[name]??-1e9)>gap){
  settingsVibed[name]=now;navigator.vibrate(settingsVibes[name])
 }
 return settingsFx(name,v)
}
addEventListener('blur',()=>{if(typeof navigator.vibrate==='function')navigator.vibrate(0)})
document.addEventListener('visibilitychange',()=>{if(document.hidden&&typeof navigator.vibrate==='function')navigator.vibrate(0)})
