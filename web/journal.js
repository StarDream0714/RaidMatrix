'use strict'
// Keep only the final lineup and compact aggregates. Never store animation frames.
function logBattle(){
 const log=s.log??={seconds:0,partial:s.round>0||s.retries<2,losses:2-s.retries,damage:0,fire:0,poison:0}
 log.seconds+=game.time
 if(!game.win)log.losses++
 const last=game.events.at(-1)
 for(const k of ['fire','poison'])log[k]=Math.max(log[k],last[k])
 log.damage+=Math.round(game.stats.reduce((a,b)=>a+b.dmg,0))
 if(s.phase!=='clear'&&(game.win||s.retries))return
 const {board,captain,relics,difficulty,round,elites}=s
 const row={...log,board,captain,relics,difficulty,wins:round+Number(game.win),elites}
 guild.recent=[row,...guild.recent||[]].slice(0,5)
}
const scoreTitle=r=>tierName(r.difficulty)+' · '+r.wins+' 胜 '+r.losses+' 败'
function ledger(){
 dialog(nav('最近远征')+(guild.recent||[]).map((r,i)=>'<button class="choice" data-record="'+i+'">'+img(r.captain)+'<span>'+H[r.captain].name+' · '+(r.wins===9?'凯旋':'第 '+(r.wins+1)+' 战止步')+'<small>'+scoreTitle(r)+'</small></span>›</button>').join('')+(!guild.recent?.length?'<p>完成远征后，最近五次战绩会保存在这里。</p>':''))
}
function postcard(r,fromHistory){
 const c=document.createElement('canvas'),g=c.getContext('2d')
 c.width=720;c.height=1000;g.scale(2,2);g.imageSmoothingEnabled=false
 const fill=(color,x,y,w,h)=>{g.fillStyle=color;g.fillRect(x,y,w,h)}
 function label(t,x,y,size=14,color='#143b62',align='center'){
  g.font='bold '+size+'px "Microsoft YaHei",sans-serif'
  g.fillStyle=color;g.textAlign=align;g.fillText(T(t),x,y,y>190&&y<320?99:320)
 }
 const yellow='#974809',accent='#006e60'
 fill('#d2efff',0,0,360,500)
 const map=Art.maps[Math.min(2,Math.floor(r.wins/3))]
 g.drawImage(map,0,0,360,150)
 fill('#0d4877cf',0,0,360,72)
 label('勇者挤一挤！',180,25,12,"#ffe494")
 label(r.wins===9?'远 征 凯 旋':'远 征 纪 念',180,57,26,"#fff")
 const active=r.board.filter(a=>a[0])
 active.forEach(([m],i)=>g.drawImage(Art.people[m.id],154+(i-(active.length-1)/2)*47,85,52,52))
 label(scoreTitle(r)+'  ·  精英 '+r.elites,180,175,16,yellow)
 r.board.forEach(([m,a],i)=>{
  const x=16+i%3*111,y=191+Math.floor(i/3)*65
  fill('#f7fdff',x,y,105,59)
  if(!m)return
  fill(m.cap?'#ffad2e':colors[m.id],x,y,105,2)
  label((m.cap?'♛ ':'')+H[m.id].name+' Lv.'+m.lv,x+52,y+24,12,m.cap?yellow:'#143b62')
  label(a?'＋'+H[a.id].name+' Lv.'+a.lv:'—',x+52,y+45,11,a?accent:'#516183')
 })
 label('遗 物',180,341,13,accent)
 for(let i=0;i<2;i++)label(r.relics.slice(i*3,i*3+3).map(id=>Camp.relics[id][0]).join('  /  '),180,364+i*21,13)
 fill('#95bfdb',24,401,312,1)
 label((r.partial?'已记录伤害 ':'累计伤害 ')+r.damage+'    战斗 '+Math.round(r.seconds)+' 秒',180,429,15,yellow)
 label('最高灼烧 '+r.fire+'    最高中毒 '+r.poison,180,454,13)
 label('◆    '+H[r.captain].name+' 的远征    ◆',180,482,12,accent)
 dialog('<img class="souvenir" alt="远征纪念卡" src="'+c.toDataURL()+'"><div class="line"><button id="'+(fromHistory?'history':'close')+'">返回</button><a class="primary" id="download" download="Scoot-Over-Heroes.png">保存图片</a></div><small>无法下载时可长按图片或截图</small>')
 $('#download').href=$('.souvenir').src
}
