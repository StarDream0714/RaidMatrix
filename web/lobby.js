const tierName=d=>Guild.ranks[d]
const unlocked=i=>Guild.level(guild)>=Camp.required[i]
const runActive=()=>s.phase!=='home'
function guildBar(){
 const lv=Guild.level(guild),xp=guild.xp,next=Guild.steps[lv],prev=Guild.steps[lv-1]
 return '<div class="standing"><b>公会 Lv.'+lv+'</b><small>声望 '+xp+(next?' / '+next:' · 满级')+'</small><div><u style="width:'+(next?(xp-prev)*100/(next-prev):100)+'%"></u></div></div>'
}

const hallVer='v0.12.3'
function hallSprite(rows,palette,scale,x,y,glow){
 let out=''
 rows.forEach((row,gy)=>{
  for(let gx=0;gx<row.length;){
   const ch=row[gx]
   let e=gx+1
   while(e<row.length&&row[e]===ch)e++
   if(ch!=='.'&&palette[ch])out+='<rect x="'+(x+gx*scale)+'" y="'+(y+gy*scale)+'" width="'+((e-gx)*scale)+'" height="'+scale+'" fill="'+palette[ch]+'"'+(glow&&glow.includes(ch)?' class="hall-eye"':'')+'/>'
   gx=e
  }
 })
 return out
}
const hallCrown=['c..c..c','cc.c.cc','ccccccc','cgcgcgc','ccccccc']
const hallShield=['.ooooooo.','oBBBBBBBo','oBwwwwwBo','oBwRRRwBo','oBwRgRwBo','oBwRRRwBo','oBwwwwwBo','oBBBBBBBo','.oBBBBBo.','..oBBBo..','...ooo...']
const hallDragon=[
 'oo...........oo.......................','oioo.........oio......................','.oiiiooo.....oIioo....................',
 '..oIiiiiooo...oIiioo..................','...oIIiiiIIioooIIiIo.oo...............','....ooIIiiiiIiiioIIooHo...............',
 '..oooo.ooIIiiIIIioohHho...............','..oHHhooRooiIIIIohhRRRoo..............','...orRhHRRroooRHHHHhhhhRo.............',
 '....orrRRRhhRRdddrrhhHHhRo.....oooo...','.ooooorRRRRRhhgGggodrRhhHhooooohHHhoo.','..ohHhhRRRRRrdgGogggoRRRRhhhhhhRdooRRo',
 '...orrRRRhhRRrdgggddRRRRRhhhRRRRRoRRho','....oorRRRrRRRrdddRRRRRRRRRRRRRRRRRRho','...oorRrrrRRhhRRRRRRrrrddooorrrrrrroo.',
 '..ohHRRRrdRrrRRRrroooowwwmowwommwwwo..','.orrRRRroRRRRRRrommmmowwomowommmowwo..','..ooorroRRRhRRRrommmmoIwommmmmmmowoo..',
 '....orrRRRrRRRroomtttmowommmmmmmmoo...','..oorrRRRrdRRRrrowwttttmmoowoommo.....','.ohhRRRrrodrRRRRowwrrrrrrowwooooooo...',
 '.orRRRRrodrrrRRRRrroooorrrrRRRRRRRo...','..oorRrodrRrrrRRRRRRRRRhhhhHHHHHho....','...orrodrRRrrooorrrRRRRRRRRRRRRoo.....',
 '..orrodrRRroo...oooorrrrrrroooo.......','..oroIrRRro.........ooooooo...........','...ooIIrRro...........................',
 '....oIIrrro...........................','.....oooooo...........................'
]
function hallWord(){
 return '<strong class="gameName">'+({zh:'勇者挤一挤！',en:'Scoot Over,<br>Heroes!',ja:'勇者さん、<br>ちょっと詰めて！'})[lang]+'</strong>'
}
function hallScene(claim){
 let seams=''
 for(const [y,h,off] of [[221,12,0],[235,12,40],[249,12,16],[263,7,30]])for(let x=off;x<480;x+=84)
  seams+='<rect x="'+x+'" y="'+y+'" width="2" height="'+h+'" fill="#d69755"/>'
 const bannerAt=(x,fill,edge,cls)=>`<g class="hall-banner ${cls}">
  <rect x="${x+11}" y="28" width="3" height="15" fill="#1b121d"/>
  <rect x="${x}" y="42" width="26" height="4" fill="${edge}"/>
  <path d="M${x+2} 46h22v58l-11-8-11 8z" fill="${edge}"/>
  <path d="M${x+4} 48h18v52l-9-7-9 7z" fill="${fill}"/>
  <rect x="${x+4}" y="48" width="18" height="3" fill="#ffffff22"/>
  <rect x="${x+19}" y="51" width="3" height="44" fill="#00000030"/>
  ${hallSprite(hallCrown,{c:'#ffd777',g:'#fff1bd'},2,x+6,62)}
 </g>`
 const barrel=x=>`<g>
  <rect x="${x+4}" y="193" width="30" height="59" fill="#1b111d"/>
  <rect x="${x+2}" y="199" width="34" height="47" fill="#4a2c2a"/>
  <rect x="${x+5}" y="203" width="28" height="39" fill="#5c352f"/>
  <rect x="${x+2}" y="209" width="34" height="4" fill="#8a613a"/>
  <rect x="${x+2}" y="233" width="34" height="4" fill="#8a613a"/>
  <rect x="${x+4}" y="193" width="30" height="7" fill="#33201f"/>
  <rect x="${x+6}" y="202" width="4" height="39" fill="#ffffff12"/>
 </g>`
 const crate=x=>`<g>
  <rect x="${x}" y="204" width="42" height="46" fill="#1a111d"/>
  <rect x="${x+2}" y="206" width="38" height="42" fill="#482b28"/>
  <rect x="${x+2}" y="206" width="38" height="5" fill="#744431"/>
  <rect x="${x+4}" y="227" width="34" height="3" fill="#28171b"/>
  <rect x="${x+19}" y="206" width="4" height="42" fill="#28171b"/>
 </g>`
 const chest=claim?`<g class="hall-loot on">
  <ellipse class="hall-loot-glow" cx="289" cy="102" rx="34" ry="25" fill="url(#hallLootG)"/>
  <rect x="276" y="92" width="28" height="8" fill="#2a1420"/>
  <rect x="278" y="94" width="24" height="5" fill="#c48a3a"/>
  <rect x="276" y="100" width="28" height="16" fill="#2a1420"/>
  <rect x="278" y="102" width="24" height="12" fill="#7a4a28"/>
  <rect x="278" y="102" width="24" height="4" fill="#ffd56e"/>
  <rect x="284" y="98" width="4" height="6" fill="#ffe9a8"/>
  <rect x="290" y="99" width="3" height="5" fill="#ffd56e"/>
  <rect x="279" y="110" width="22" height="2" fill="#5a3420"/>
  <rect class="hall-spark s3" x="283" y="90" width="2" height="2" fill="#ffe9a8"/>
 </g>`:`<g class="hall-loot">
  <rect x="276" y="100" width="28" height="15" fill="#2a1720"/>
  <rect x="276" y="100" width="28" height="4" fill="#6a4029"/>
  <rect x="278" y="104" width="24" height="9" fill="#452726"/>
  <rect x="287" y="103" width="5" height="6" fill="#8a6a3f"/>
 </g>`
 return `<svg class="hall-scene" viewBox="0 0 480 270" preserveAspectRatio="xMidYMid slice" shape-rendering="crispEdges" role="img" aria-label="公会大厅：炉火、旗帜与龙首战利品">
<defs>
 <linearGradient id="hallWallG" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4fbbfa"/><stop offset=".55" stop-color="#bdebff"/><stop offset="1" stop-color="#ffface"/></linearGradient>
 <radialGradient id="hallFireG"><stop offset="0" stop-color="#ffd27a" stop-opacity=".6"/><stop offset=".55" stop-color="#ff8a3a" stop-opacity=".2"/><stop offset="1" stop-color="#ff8a3a" stop-opacity="0"/></radialGradient>
 <radialGradient id="hallLootG"><stop offset="0" stop-color="#ffe28a" stop-opacity=".55"/><stop offset=".55" stop-color="#ffb347" stop-opacity=".18"/><stop offset="1" stop-color="#ffb347" stop-opacity="0"/></radialGradient>
<g id="hallSide"><path fill="#fffef2" d="M62 89h18v-6h9v-6h21v5h6v7h18v5H62z M116 141h10v-5h13v-8h21v5h7v8h16v4h-67z"/><path fill="#9acfea" d="M0 175l65-41 29 19 33-36 64 59v38H0z"/><path fill="#ffffef" d="M111 134l16-17 18 17-16-7-3 6-4-6z"/><path fill="#53b0a4" d="M0 190l95-24 31 15 68-19v53H0z"/><path fill="#ffffffcc" d="M0 182h195v5H0z M80 186h6v29h-6z M126 186h6v29h-6z M171 186h6v29h-6z"/></g>
<g id="hallSprig">
 <path fill="#287d58" d="M0 0H17V5H6V11H1V17H-5V11H-10V5H0Z M18 0H36V6H30V14H25V9H18Z M39 0H52V7H45V11H39Z"/>
 <path fill="#80c757" d="M-6 3H4V9H-2V7H-6Z M21 2H29V7H21Z M35 0H43V5H35Z"/>
 <path fill="#ff8885" d="M10 3h4v-4h5v4h4v5h-4v4h-5V8h-4z"/><rect x="14" y="3" width="5" height="5" fill="#ffe770"/>
</g>
</defs>
<rect width="480" height="270" fill="url(#hallWallG)"/>
<use href="#hallSide"/><use href="#hallSide" transform="translate(480) scale(-1 1)"/>
<rect y="0" width="480" height="14" fill="#9e5f43"/>
<rect y="22" width="480" height="10" fill="#d48e5e"/>
<rect y="22" width="480" height="3" fill="#f6ba77"/>
<rect x="12" y="0" width="12" height="214" fill="#d48e5e"/>
<rect x="12" y="0" width="3" height="214" fill="#f6ba77"/>
<rect x="456" y="0" width="12" height="214" fill="#d48e5e"/>
<rect x="456" y="0" width="3" height="214" fill="#f6ba77"/>
<use href="#hallSprig" x="104" y="28"/><use href="#hallSprig" x="118" y="28" transform="translate(480) scale(-1 1)"/>
<path d="M352 31v48m11-48v48" stroke="#9e5f43" stroke-width="2"/>
${hallSprite(hallShield,{o:'#170d1b',B:'#7d2b34',w:'#e7b56a',R:'#2f1b2d',g:'#ffd96e'},3,344,78)}
${bannerAt(148,'#2379d8','#ffd76e','b1')}
${bannerAt(306,'#fe6e48','#ffd76e','b2')}
<rect y="214" width="480" height="56" fill="#f2bd76"/>
<rect y="214" width="480" height="4" fill="#994f2d"/>
<rect y="218" width="480" height="3" fill="#ffe3a9"/>
<rect y="233" width="480" height="2" fill="#d69755"/>
<rect y="247" width="480" height="2" fill="#d69755"/>
<rect y="261" width="480" height="2" fill="#d69755"/>
${seams}
<ellipse cx="240" cy="244" rx="150" ry="30" fill="#ff9d45" opacity=".07"/>
<rect x="196" y="224" width="88" height="7" fill="#268eca"/>
<rect x="178" y="231" width="124" height="9" fill="#268eca"/>
<rect x="160" y="240" width="160" height="14" fill="#268eca"/>
<rect x="144" y="254" width="192" height="14" fill="#1676b5"/>
<rect x="196" y="224" width="88" height="2" fill="#b17a42"/>
<rect x="178" y="231" width="124" height="2" fill="#b17a42"/>
<rect x="160" y="240" width="160" height="2" fill="#b17a42"/>
<rect x="144" y="254" width="192" height="2" fill="#b17a42"/>
<rect x="144" y="266" width="192" height="2" fill="#b17a42"/>
<rect x="232" y="244" width="16" height="8" fill="#7e3146"/>
<rect x="236" y="242" width="8" height="12" fill="#7e3146"/>
<rect x="238" y="244" width="4" height="8" fill="#c48e52"/>
<rect x="192" y="0" width="96" height="116" fill="#e8eff7"/>
<rect x="192" y="0" width="96" height="3" fill="#ffffff"/>
<rect x="192" y="0" width="3" height="116" fill="#ffffff"/>
<rect x="285" y="0" width="3" height="116" fill="#a0b8d1"/>
<rect x="206" y="18" width="26" height="11" fill="#fffcf6"/>
<rect x="252" y="22" width="30" height="12" fill="#fffcf6"/>
<rect x="216" y="40" width="20" height="10" fill="#d2e0ee"/>
<rect x="260" y="46" width="22" height="10" fill="#d2e0ee"/>
<rect x="200" y="78" width="20" height="12" fill="#fffcf6"/>
<rect x="262" y="82" width="24" height="11" fill="#fffcf6"/>
<rect x="174" y="112" width="132" height="10" fill="#a25733"/>
<rect x="174" y="112" width="132" height="4" fill="#f2ac50"/>
<rect x="180" y="122" width="120" height="4" fill="#91422b"/>
<rect x="184" y="126" width="112" height="113" fill="#d48e5e"/>
<rect x="184" y="126" width="112" height="4" fill="#f6ba77"/>
<rect x="196" y="138" width="88" height="101" fill="#9e5f43"/>
<rect x="204" y="146" width="72" height="93" fill="#522637"/>
<rect x="200" y="142" width="80" height="6" fill="#522637"/>
<rect x="187" y="132" width="7" height="9" fill="#f9bf7c"/>
<rect x="187" y="146" width="7" height="9" fill="#f2a273"/>
<rect x="187" y="160" width="7" height="9" fill="#f9bf7c"/>
<rect x="187" y="174" width="7" height="9" fill="#f2a273"/>
<rect x="286" y="132" width="7" height="9" fill="#c47246"/>
<rect x="286" y="146" width="7" height="9" fill="#db7f51"/>
<rect x="286" y="160" width="7" height="9" fill="#c47246"/>
<rect x="286" y="174" width="7" height="9" fill="#db7f51"/>
<rect x="176" y="238" width="128" height="10" fill="#ba6947"/>
<rect x="176" y="238" width="128" height="3" fill="#ffd78e"/>
<rect x="184" y="248" width="112" height="5" fill="#844427"/>
<ellipse class="hall-glow" cx="240" cy="206" rx="86" ry="62" fill="url(#hallFireG)"/>
<rect x="214" y="228" width="52" height="6" fill="#3c1f1e"/>
<rect x="218" y="233" width="44" height="5" fill="#5a2f24"/>
<rect x="222" y="224" width="36" height="5" fill="#6b3a28"/>
<path class="hall-fire f1" d="M218 232H262V222H258V212H252V202H246V190H242V176H238V190H232V202H226V212H222V222H218Z" fill="#ee5a28"/>
<path class="hall-fire f2" d="M226 230H254V220H250V208H246V196H242V184H238V196H234V208H230V220H226Z" fill="#ff9f3c"/>
<path class="hall-fire f3" d="M234 228H246V216H242V204H238V216H234Z" fill="#ffe184"/>
<rect class="hall-spark s1" x="232" y="178" width="2" height="2" fill="#ffd98a"/>
<rect class="hall-spark s2" x="248" y="166" width="2" height="2" fill="#ffb85c"/>
<rect class="hall-spark s3" x="240" y="160" width="2" height="2" fill="#ffe9a8"/>
<rect x="190" y="102" width="4" height="10" fill="#e6d8bc"/>
<rect x="198" y="98" width="4" height="14" fill="#efe2c5"/>
<rect x="188" y="110" width="16" height="2" fill="#8a5a32"/>
<rect class="hall-candle c1" x="191" y="95" width="2" height="6" fill="#ffcf66"/>
<rect class="hall-candle c2" x="199" y="90" width="2" height="7" fill="#ffd978"/>
<rect x="206" y="44" width="68" height="52" fill="#29557b"/>
<rect x="212" y="96" width="56" height="8" fill="#29557b"/>
<rect x="222" y="104" width="36" height="7" fill="#29557b"/>
<rect x="208" y="46" width="64" height="3" fill="#8b5a35"/>
<rect x="208" y="46" width="3" height="50" fill="#6b422a"/>
<rect x="269" y="46" width="3" height="50" fill="#6b422a"/>
<rect x="211" y="49" width="3" height="3" fill="#ffd77a"/>
<rect x="266" y="49" width="3" height="3" fill="#ffd77a"/>
${claim?hallSprite(hallDragon,{o:'#180d1d',d:'#3d1121',r:'#7c2532',R:'#b0383b',h:'#e0664c',H:'#ffb05c',g:'#ffc84d',G:'#fff3b0',w:'#fff3d4',i:'#f3e2bd',I:'#c4a574',m:'#260c18',t:'#a33f4d'},2,202,45,'gG'):hallSprite(hallCrown,{c:'#f9ba54',g:'#fff7bd'},6,219,58)}
${chest}
${barrel(20)}${barrel(58)}${barrel(372)}${crate(416)}
</svg>`
}

let hallCastIds=[],hallCastKey=''
function hallCast(){
 const seen=(guild.heroes||[]).filter(i=>H[i])
 const base=Camp.captains.filter((id,i)=>unlocked(i))
 const pool=[...new Set([...seen,...base])]
 const key=pool.join(',')
 if(key!==hallCastKey){
  hallCastKey=key
  for(let i=pool.length-1;i>0;i--){const j=Math.floor(Math.random()*(i+1));[pool[i],pool[j]]=[pool[j],pool[i]]}
  hallCastIds=pool.slice(0,5)
 }
 return hallCastIds
}

function home(){
 lobby=true;cancel();save();mix.sync()
 const active=runActive(),lv=Guild.level(guild),d=active?s.difficulty:tier
 const claim=(guild.wins||0)>0||(guild.foes||[]).includes(8)
 const fresh=!guild.trained&&!(guild.runs||0)&&!active
 const cast=active?s.board.filter(c=>c[0]).map(c=>c[0].id):hallCast()
 const status=active?'远征进行中 · '+Camp.regions[act()]+' '+(s.round+1)+'/9':
  claim?'已收藏赤焰古龙战利品':guild.runs?'整装待发 · 已出征 '+guild.runs+' 次':guild.trained?'演练完成 · 整装待发':'推荐先练习换位与支援'
 dialog('<div class="hall'+(prefs.simple?' calm':'')+'">'+
  '<header class="hall-top">'+
   '<div class="hall-mark"><span class="hall-app">'+emblem('app',0)+'</span>'+
    '<div class="hall-title">'+hallWord()+'</div>'+
   '</div>'+
   '<div class="hall-top-actions"><small class="hall-ver">'+hallVer+'</small>'+languageMenu()+'<button id="settings" class="hall-gear" aria-label="设置" title="设置">设置</button></div>'+
  '</header>'+
  '<div class="hall-stage">'+hallScene(claim)+
   '<div class="hall-cast'+(cast.length>4?' dense':'')+'" aria-hidden="true">'+cast.map((id,i)=>'<img src="'+urls[id]+'" alt="" style="--i:'+i+'">').join('')+'</div>'+
  '</div>'+
  '<section class="hall-panel">'+
   guildBar()+
   '<p class="hall-live"><i></i><span>'+status+'</span></p>'+
   '<p class="reward">'+(Guild.rewards[lv]?'下一级 · '+Guild.rewards[lv]:'公会已满级 · 挑战进阶 V')+'</p>'+
   (active?'<div class="tier">'+img(s.captain)+'<b>'+Camp.regions[act()]+'　'+(s.round+1)+'/9</b><small>'+tierName(d)+'</small></div>':
    '<div class="tier"><button id="down" aria-label="降低难度" '+(d?'':'disabled')+'>‹</button><span>'+tierName(d)+'<small>'+(d?'敌人生命 +'+d*8+'%　伤害 +'+d*5+'%':'通关逐级解锁进阶难度')+'</small></span><button id="up" aria-label="提高难度" '+(d>=guild.tier?'disabled':'')+'>›</button></div>')+
   '<div class="hall-actions">'+
    (fresh?'<button id="practice" class="primary">新手演练　▶</button>':'')+
    '<button id="depart" class="'+(fresh?'':'primary')+'">'+(active?'继续远征':'开始远征')+'　▶</button>'+
   '</div>'+
   '<div class="line hall-links"><button id="guild">公会战绩</button><button id="book">图鉴 '+(guild.heroes.length+guild.relics.length+guild.foes.length)+'/'+(H.length+Camp.relics.length+B.length)+'</button></div>'+
   (!fresh?'<button id="practice">重温新手演练</button>':'')+
   (active?'<button id="abandon">结束本局</button>':'')+
   (offline?'<small class="hall-offline">存储不可用，关闭页面后进度会丢失</small>':'')+
  '</section>'+
 '</div>')
}

const nav=(title,tool)=>'<div class="nav hall-nav"><span class="hall-navmark">'+(emblem('app',0)||'◆')+'</span><h3>'+title+'</h3>'+(tool||'')+'<button id="home">返回</button></div>'
function records(){
 const lv=Guild.level(guild),clears=guild.clears||{}
 dialog('<div class="hallpage recordpage'+(prefs.simple?' calm':'')+'">'+
  nav('公会战绩','<button id="history" class="hall-history">最近五场</button>')+
  '<div class="hpage-body">'+
   guildBar()+
   '<div class="statgrid">'+[['出征',guild.runs||0],['凯旋',guild.wins||0],['精英',guild.elite||0]].map(([k,v])=>'<div class="stat"><b>'+v+'</b><small>'+k+'</small></div>').join('')+'</div>'+
   '<h4>公会奖励 · 下次出征生效</h4>'+
   Guild.rewards.map((x,i)=>'<div class="row '+(i<lv?'lit':'')+'"><b>Lv.'+(i+1)+'</b><span>'+x+'</span><small>'+Guild.steps[i]+' 点</small></div>').join('')+
   '<h4>队长最高通关</h4><div class="rankgrid">'+
   Camp.captains.map(id=>{
    const r=clears[id],sig=r==null?'':emblem('rank',r)
    return '<div class="rankcard'+(r==null?'':' lit')+'">'+img(id)+'<div><b>'+H[id].name+'</b><small>'+(r==null?'尚未通关':tierName(r))+'</small></div>'+(r==null?'':'<span class="rank-ico">'+(sig||'★')+'</span>')+'</div>'
   }).join('')+
   '</div>'+
   '<h4>勋章</h4><div class="medals">'+
   Guild.badges(guild).map(([name,on,how],i)=>'<div class="medal'+(on?' lit':'')+'"><span class="medal-ico">'+(emblem('medal',i)||(on?'★':'☆'))+'</span><b>'+name+'</b><small>'+how+'</small></div>').join('')+
   '</div>'+
   '<p class="note">胜利 +2 声望，精英再 +1，首领再 +2 与进阶层数。每局首次失败 +1。</p>'+
  '</div></div>')
}
function book(tab=0){
 const seen=[guild.heroes,guild.relics,guild.foes],items=[H,Camp.relics,B]
 const hints=['出战点亮 · 显示 1 级效果','携带参战后点亮','击败点亮 · 普通难度']
 dialog('<div class="hallpage codexpage'+(prefs.simple?' calm':'')+'">'+nav('远征图鉴')+
  '<div class="hpage-body">'+
   '<div class="shelf">'+['队员','遗物','敌人'].map((n,i)=>'<button data-page="'+i+'" class="'+(tab===i?'lit':'')+'">'+n+'<small>'+seen[i].length+'/'+items[i].length+'</small></button>').join('')+'</div>'+
   '<p class="reward">'+hints[tab]+'</p>'+
   '<div class="codex">'+
   items[tab].map((x,i)=>{
    const title=tab===1?x[0]:x.name,pic=tab===0?img(i):tab===1?(emblem('relic',i)||'<i>✦</i>'):'<img src="'+Art.mobs[i].toDataURL()+'">'
    const body=tab===0?mainText(x,1)+'<br>'+supportText(x,1)+(Camp.talents[i]?'<br><b>队长</b>'+gloss(Camp.talents[i]):''):tab===1?gloss(x[1]):x.hp+' 生命 · 每 '+x.cd+' 秒 · '+gloss(x.hint)
    const on=seen[tab].includes(i)
    return '<details class="codex-card'+(on?' lit':'')+'"><summary><span class="codex-pic">'+pic+'</span><b>'+title+'</b><small>'+(on?'◆':'◇')+'</small></summary><p>'+body+'</p></details>'
   }).join('')+
   '</div>'+
  '</div></div>')
}
function captains(){
 const pickTeam=Guild.level(guild)>=8,clears=guild.clears||{}
 dialog('<div class="hallpage leaderpage'+(prefs.simple?' calm':'')+'">'+nav('选择队长')+
  '<div class="hpage-body">'+
   '<div class="subline"><span>'+tierName(tier)+' · 三幕九战</span>'+(pickTeam?'<button id="variant">队友方案 '+(variant?'B':'A')+' ⇄</button>':'')+'</div>'+
   '<div class="leaders">'+
   Camp.captains.map((id,i)=>{
    const ok=unlocked(i),r=clears[id],sig=r==null?'':emblem('rank',r)
    return '<button class="choice hall-leader" data-choice="'+id+'" '+(ok?'':'disabled')+'>'+
     '<span class="leader-pic">'+img(id)+(sig?'<span class="leader-rank">'+sig+'</span>':'')+'</span>'+
     '<span class="leader-info"><b>'+H[id].name+'</b><small>'+(ok?gloss(Camp.talents[id]):'公会 Lv.'+Camp.required[i]+' 解锁')+'</small></span>'+
     '<span class="leader-team">'+Camp.pairs[variant][i].map(img).join('')+'</span>'+
    '</button>'
   }).join('')+
   '</div>'+
  '</div></div>')
}
