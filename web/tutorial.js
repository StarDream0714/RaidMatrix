'use strict'
let lesson
function practice(){
 lesson={run:s,speed,step:0}
 s=Camp.start(2,1)
 s.phase='camp';s.round=1
 s.board[0][0].lv=2
 s.board[1][0]={id:1,lv:1}
 s.board[2][0]={id:12,lv:2}
 speed=2;lobby=false;camp()
}
function leaveLesson(launch=false){
 const start=launch&&!lesson.run.started&&lesson.run.phase==='home'
 if(lesson.step===4&&s.phase==='won')guild.trained=true
 s=lesson.run;speed=lesson.speed
 lesson=null;lobby=true;camp()
 if(start)captains()
}
function supportLesson(){
 lesson.step=3
 s.phase='camp';s.round=2
 s.board=[1,2,5,3,null,null].map((id,i)=>[id==null?null:{id,lv:i?2:1,cap:id===2},null])
 lesson.left=Raid.fight(s.board,s.round,s).events.at(-1).enemy
 camp()
}
function lessonDetail(n){
 const {id,lv,cap}=who(n),h=H[id]
 return '<div class="info" style="--a:'+colors[id]+'"><div>'+img(id)+h.name+' Lv.'+lv+'</div><p>'+mainText(h,lv)+'</p><p>'+(cap?'<b>队长</b>'+gloss(Camp.talents[id]):supportText(h,lv))+'</p></div>'
}
function inspectLesson(n){
 if(!pause)play()
 dialog(lessonDetail(n)+'<div class="line"><button id="close">返回</button></div>')
}
function coach(){
 const step=lesson.step
 $('#trail').textContent=T('演练 · '+(step+1)+'/5')
 $('#kit').textContent=T('退出演练')
 $('#undo').hidden=true
 $('#go').disabled=step===1||step===3
 if(game)return
 const [title,body,action]=[
  ['认识阵容','点角色查看技能。空位上阵，同名升级，下格支援。<br>战斗自动进行，先看看谁能触发火花。','开始演练'],
  ['拖动换位','把火法师拖到游侠身上，或依次点两人。<br>主战换位时，支援同行。','等待换位'],
  ['火花已就绪','火法师每次点燃，旁边的焰舞者都会追加伤害。<br>上下左右才算相邻。再试一次。','重新挑战'],
  ['让游侠支援刺客','各自上阵，守卫会剩 '+lesson.left+' 生命。<br>把游侠拖到刺客下方的「＋ 支援」。','等待支援'],
  ['淬毒已就绪','支援没有独立冷却。<br>刺客每次行动，游侠就施加 '+glyph('poison',1)+'。','挑战守卫']
 ][step]
 $('#shophead').innerHTML=T('<i>◆</i>'+title+(pick<0?'':'<span></span><button id="back">收起详情</button>'))
 $('#panel').innerHTML=T(pick<0?'<div class="info coach"><span>'+body+'</span></div>':lessonDetail(pick))
 $('#notice').textContent=T(['点角色查看详情','火法师 → 游侠','点燃 → 火花','游侠 → 刺客支援格','随主战行动施毒'][step])
 $('#go').textContent=T(action)
 if(pick>=0)$('[data-pos="'+pick+'"]').classList.add('focus')
 if(step===1||step===3){
  $('[data-pos="0"]').parentNode.classList.add('guide')
  if(step===1)$('[data-pos="2"]').parentNode.classList.add('review')
  else $('[data-pos="5"]').classList.add('focus','target')
 }
 if(step===2)links(2)
}
function lessonMove(a,b){
 return lesson.step===1&&(a===0&&b===2||a===2&&b===0)||lesson.step===3&&a===0&&b===5
}
function trainMove(a,b){
 if(!lessonMove(a,b))return toast(lesson.step===3?'请拖到刺客下方的支援格':'请按演练提示操作')
 if(Camp.move(s,a,b,lesson.step===1))return
 lesson.step++;mix.fx('link');camp()
}
function lessonResult(win){
 const e=game.events.at(-1),final=lesson.step===4
 s.phase=win?'won':'lost';mix.sync()
 if(!win){
  mix.fx('block')
  return dialog('<h3>'+enemy().name+'还剩 '+e.enemy+' 生命</h3><p>'+glyph('fire')+' 焰舞者 · 火花 0 次</p><p>火法师离焰舞者太远，没能触发火花。</p><div class="line"><button class="primary" id="reposition">调整阵容</button></div>')
 }
 if(final)playtest.hit('lesson')
 const sparks=game.events.flatMap(a=>a.links||[]).filter(l=>l.tag==='火花').length
 celebrate()
 scene('<div class="sceneTitle"><h3>'+(final?'演练完成':'击败狼王')+'</h3></div><p class="subline">'+(final?glyph('poison',e.poison)+' 游侠随刺客行动，持续施毒。':glyph('fire')+' 火花从 0 次变成 '+sparks+' 次。')+'</p><div class="line">'+(final?'<button id="leave">返回公会</button>'+(lesson.run.phase==='home'?'<button class="primary" id="firstRun">'+(guild.runs?'开始远征':'开始第一次远征')+'</button>':''):'<button class="primary" id="supportLesson">下一步 · 支援</button>')+'</div>')
}
