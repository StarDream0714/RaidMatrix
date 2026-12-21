// Original low-resolution sprites. Integer scanlines keep the outlines crisp on phones.
const Art = (() => {
const colors=['#62caff','#a4e363','#ff8460','#ffe299','#77eadb','#cc94ff','#ffab55','#8eeaff','#b0e352','#ff655f','#ffe468','#bc9afe','#ff9769','#ffd76e','#5aefc4','#75b7ff','#ff6999','#ffd689','#5d8cff']
const dark='#151329',white='#fff5d5',gold='#ffbe52',skin='#ffc08a',metal='#95b3d4'
function tint(s,f){return '#'+s.slice(1).match(/../g).map(n=>Math.min(255,Math.round(parseInt(n,16)*f)).toString(16).padStart(2,'0')).join('')}
function pen(w,h){
 const b=document.createElement('canvas');b.width=w;b.height=h
 const c=b.getContext('2d')
 function r(x,y,w,h,col){c.fillStyle=col;c.fillRect(Math.round(x),Math.round(y),Math.round(w),Math.round(h))}
 function p(col,...a){
  const y=a.filter((_,i)=>i%2)
  for(let j=Math.min(...y);j<Math.max(...y);j++){
   const x=[]
   for(let i=0;i<a.length;i+=2){
    let k=(i+2)%a.length
    if((a[i+1]>j)!=(a[k+1]>j))x.push(Math.round(a[i]+(j-a[i+1])*(a[k]-a[i])/(a[k+1]-a[i+1])))
   }
   x.sort((a,b)=>a-b)
   for(let i=0;i<x.length;i+=2)r(x[i],j,x[i+1]-x[i]+1,1,col)
  }
 }
 function e(x,y,rx,ry,col){
  for(let i=-ry;i<=ry;i++){let q=Math.round(rx*Math.sqrt(1-i*i/(ry*ry)));r(x-q,y+i,q*2+1,1,col)}
 }
 function star(x,y,s,col){r(x-s,y,s*2+1,1,col);r(x,y-s,1,2*s+1,col)}
 return {b,c,r,p,e,star}
}
function outlined(b){
 const {b:o,c}=pen(b.width,b.height)
 for(let x=-1;x<=1;x++)for(let y=-1;y<=1;y++)c.drawImage(b,x,y)
 c.globalCompositeOperation='source-in';c.fillStyle=dark;c.fillRect(0,0,o.width,o.height)
 c.globalCompositeOperation='source-over';c.drawImage(b,0,0);return o
}
function hero(i){
 const {b,r,p,e,star}=pen(36,36),a=colors[i],s=tint(a,.58),hi=tint(a,1.32),hair=['#784763','#ffda71','#803f53','#fff0b2','#63427b','#9ba6e8','#f26c32','#d1fdff','#7d95a5','#dc5541','#fff3ac','#9776db','#e94f3c','#fff3a5','#b6ffe5','#503c99','#ffd5e6','#935230','#ffd75e'][i]
 const armor=[0,6,9,11,13].includes(i), hat=[2,7,10,14].includes(i)
 if(i===18){
  // 红披风、金发、蓝衣的星剑勇者
  p('#8d3550',9,20,27,20,29,29,24,31,12,31,7,28)
  p('#c73a4b',11,21,25,21,27,29,22,30,14,30,9,28)
  r(11,29,6,5,dark);r(20,29,6,5,dark);r(12,31,4,2,'#6b4b5a');r(21,31,4,2,'#6b4b5a')
  p('#244a95',11,20,25,20,25,30,11,30)
  p('#3c7ce0',12,21,24,21,23,28,13,28)
  r(11,26,14,2,gold);r(17,26,2,2,'#fff2b0')
  e(9,24,3,3,'#3c7ce0');r(7,22,3,2,'#7fc0ff');r(8,26,3,3,skin)
  e(26,24,3,3,'#3c7ce0');r(25,22,3,2,'#7fc0ff');r(26,26,3,3,skin)
  p('#e33b45',11,19,25,19,28,22,24,24,12,24,8,22)
  r(12,20,13,2,'#ff6f66');r(21,20,8,3,'#e33b45');r(23,23,8,7,'#b42638');r(24,23,4,2,'#ff6f66')
  e(16,11,10,8,'#c8912f');e(16,10,9,7,'#ffd75e');r(8,11,17,6,'#ffd75e')
  r(11,14,13,7,skin);r(13,16,10,4,'#ffe2b0')
  p('#ffd75e',8,10,25,10,25,15,21,13,18,17,17,13,14,17,12,14,8,15)
  r(15,13,4,2,'#fff4b0')
  p('#f2ab3b',7,13,6,6,9,8,12,2,15,5,20,1,20,6,26,4,24,10,21,8,18,12,16,8,12,11,10,10)
  p('#ffeb86',7,10,11,6,13,7,18,4,16,8,13,9,12,8)
  r(10,13,2,6,'#f6b644');r(12,15,12,5,'#ffda99')
  for(const x of [13,21]){r(x,15,3,5,dark);r(x,15,1,1,white);r(x,19,2,1,'#347ab5')}
  r(17,19,2,1,'#af573b')
  r(11,21,2,1,'#ed8671');r(21,21,2,1,'#ed8671')
  r(30,6,2,21,'#e8f5ff');r(31,6,1,21,'#9fd0ff');r(29,8,1,18,'#5f93d8')
  r(28,27,6,2,gold);r(30,25,2,3,'#b07626');r(29,30,4,4,gold);r(30,31,2,2,'#ffe9a0')
  star(31,9,3,gold);star(31,9,2,white)
  return outlined(b)
 }
 // cape, boots and tunic
 p(s,10,19,20,20,20,31,4,31,1,27,6,27,4,24,8,24)
 p(a,12,18,4,27,10,26,6,29,13,27)
 r(11,29,5,5,dark);r(19,29,5,5,dark);r(12,31,3,2,'#76505e');r(20,31,3,2,'#76505e')
 p(dark,11,20,22,20,25,31,9,31)
 p(armor?metal:s,12,21,21,21,23,29,11,29)
 r(15,21,5,7,armor?white:a);r(12,26,11,2,'#5b3242');r(16,26,3,2,gold)
 e(10,23,3,3,armor?metal:a);r(8,22,4,1,hi);r(9,25,3,3,skin)
 e(23,23,3,3,armor?metal:a);r(22,22,3,1,hi)
 // hair, eyes and collar
 e(16,14,10,9,s);e(16,13,9,8,hair);r(9,15,16,6,hair)
 r(12,14,12,6,skin);r(14,16,9,5,'#ffe1af')
 p(hair,9,10,23,10,24,15,20,13,17,16,17,13,13,17,11,14)
 r(15,16,2,3,dark);r(21,16,2,3,dark);r(15,16,1,1,white);r(21,16,1,1,white)
 r(12,19,2,1,'#ed8671');r(11,21,12,2,a);r(13,22,6,2,s);r(19,22,2,2,gold)
 if(armor){
  if(i!==6){
   e(16,12,10,7,'#536180');e(17,11,9,6,metal);r(8,12,18,6,metal)
   p('#536180',8,13,14,15,13,21,8,18);r(13,14,13,5,dark);r(15,15,3,2,a);r(22,15,3,2,a)
   r(18,7,3,14,gold);r(19,7,1,12,white);r(10,11,16,2,white);r(12,8,5,2,'#ddefff')
   if(i===0){p('#e34052',18,7,17,3,9,2,4,5,3,11,9,7,13,6);r(8,4,8,1,'#ff9655')}
   else for(let x of [7,23])p(i===9?white:a,x+2,12,x-2,8,x-3,2,x+1,6,x+5,9)
  }
  if(i===6||i===9){
   p(hair,10,17,15,20,24,19,24,24,20,28,14,26,11,23);r(15,21,6,1,'#ffb053');r(17,23,2,2,'#ffac57')
   if(i===6){r(7,9,18,4,'#684440');for(let x of [11,19]){r(x,8,7,6,gold);r(x+1,9,5,4,dark);r(x+2,9,2,3,'#95f5ff')}}
  }
 }else if(hat){
  p(s,4,14,8,10,14,3,22,2,29,7,23,6,24,11,31,14)
  p(a,8,11,14,4,20,3,17,7,20,11)
  r(9,10,16,2,'#633049');r(5,12,23,2,gold);star(21,10,2,white);r(6,14,8,1,s)
 }else if([1,5,8].includes(i)){
  p(s,4,19,7,9,3,6,14,4,22,6,26,13,21,11,13,14,10,21)
  p(a,5,17,8,9,5,7,15,5,21,7,24,11,18,9,10,13)
  if(i!==1){r(13,14,12,7,dark);r(15,16,3,1,hi);r(21,16,3,1,hi);r(13,18,11,3,s)}
  if(i===8)p(white,16,17,24,17,29,22,21,21)
  if(i===1)p(white,9,10,2,6,3,2,8,4,12,10)
 }else if(i===17){
  r(6,9,20,4,s);for(let x of [10,19]){e(x+2,11,4,4,gold);e(x+2,11,3,3,dark);r(x,9,3,2,'#75f1ff')}
 }else if(i===16||i===12){
  for(let x of [8,22])p(i===12?gold:s,x,11,x-3,2,x+3,6,x+4,11)
  star(17,10,3,a);star(17,10,1,white)
 }else if(i===3){
  e(16,4,9,2,gold);r(9,3,15,2,dark);r(10,2,12,1,white)
  p(white,5,23,6,11,10,7,20,6,24,11,15,9,11,14,9,23);star(10,12,2,gold)
 }else{
  e(15,9,10,4,a);r(9,11,17,2,gold);p('#ff696e',9,11,4,8,2,2,8,4,12,10)
 }
 // signature props
 if(i===1){
  for(let j=-10;j<=10;j++){let x=31-Math.floor(j*j*.06);r(x,21+j,2,1,gold);r(25,21+j,1,1,white)}
  r(22,21,12,1,'#efb686');p(white,30,19,34,21,30,24)
 }else if(i===4){
  r(26,14,3,13,'#b36b38');e(24,26,5,5,gold);e(24,26,3,3,'#814451');r(25,16,1,12,white);r(28,13,3,4,gold)
 }else if(i===17){
  r(26,13,3,18,metal);e(27,15,5,5,metal);e(27,13,3,4,dark);r(24,8,7,4,dark)
 }else if(i===12){
  p(s,21,25,33,20,34,10,28,15,27,8,22,17);p(gold,23,22,32,15,28,22);star(29,18,2,white)
 }else if(i===14){
  r(26,14,4,8,white);e(28,23,5,5,white);e(28,24,4,3,a);r(25,13,6,2,gold);star(32,11,2,a)
 }else if(armor||i===5||i===15){
  r(27,16,2,14,'#7d4551');r(23,23,10,2,gold)
  if(i===6||i===9){r(23,11,10,8,'#5d718d');r(23,11,10,3,white);r(27,12,2,7,gold)}
  else{p(metal,26,23,26,11,28,7,30,11,30,23);r(27,10,2,13,white)}
  if(i===0||i===11||i===13){
   p(gold,3,20,10,18,16,21,15,28,10,33,4,28)
   p(s,5,21,10,20,14,22,13,27,10,31,6,27)
   r(9,21,2,8,white);r(7,23,6,2,white)
  }
 }else{
  r(27,17,2,14,'#b96638');r(28,19,1,11,gold)
  e(28,16,4,4,gold);e(28,15,3,3,a)
  if(i===2)p('#ff531e',25,17,24,12,27,13,28,8,32,15,30,19)
  star(28,15,2,white);star(32,10,1,hi)
 }
 r(26,25,3,3,skin)
 return outlined(b)
}
function enemy(i){
 const {b,c,r,e,p,star}=pen(74,60)
 const a=['#42dbad','#97b0fa','#a7b1c9','#be82ff','#fe945d','#ef4b59','#59ccc2','#f5a0ed','#ffaa52'][i],s=tint(a,.55),h=tint(a,1.3)
 if(!i){
  for(let [x,y,n] of [[10,48,8],[60,48,8],[35,38,25]]){
   e(x,y,n,n===8?7:18,s);e(x-1,y-4,n-2,n===8?5:16,a)
   if(n===8){r(x-4,y-2,2,3,dark);r(x+1,y-2,2,3,dark);r(x-3,y-7,4,1,h);continue}
   e(33,27,17,10,a);e(31,22,11,4,h)
   r(16,31,4,3,h);r(19,27,5,4,white);r(26,24,5,2,white)
   p('#2e8497',15,48,25,51,37,46,43,48,56,44,51,52,24,54)
   for(let k of [21,38]){
    r(k,37,5,7,dark);r(k,37,2,2,white);r(k-3,44,5,2,'#ed7e96')
   }
   p(dark,29,43,32,45,35,43,35,46,32,48,29,46)
  }
  p('#b45b31',24,20,21,6,29,12,34,3,41,12,49,6,45,20)
  p(gold,25,18,21,6,29,12,34,3,41,12,49,6,44,18);r(24,17,22,3,gold);r(25,17,12,1,white)
  p('#e7386b',31,14,34,10,37,14,34,18);star(22,5,3,white)
 }else if(i>=6){
  for(let x of [0,1]){
   c.save();if(x){c.translate(73,0);c.scale(-1,1)}
   if(i===7)p(s,31,22,14,6,1,6,8,19,1,32,17,28,6,45,24,38,34,48)
   else p(s,28,34,21,9,12,1,12,14,3,10,9,24,2,25,15,39,25,46)
   p(a,25,29,13,15,17,26,10,25,24,38);star(12,19,2,h)
   c.restore()
  }
  e(36,34,17,19,s);e(35,30,15,16,a);e(34,30,12,10,dark)
  if(i===7){e(33,29,7,8,white);e(30,29,4,6,s);star(29,25,2,white)}
  else for(let x of [25,36]){r(x,28,6,4,h);r(x,28,3,3,white)}
  p(a,24,37,31,44,42,42,50,32,46,48,55,51,44,56,28,51)
  star(35,45,4,white)
  if(i===8)p(gold,26,16,29,6,34,11,36,1,44,18)
  if(i===6)for(let x of [10,56]){e(x,43,6,7,a);star(x,43,3,white)}
 }else if(i===2||i===4){
  for(let x of [5,24,46]){
   const y=x===24?8:20
   e(x+10,y+17,12,16,s);r(x,y,21,27,'#434460')
   for(let j=0;j<3;j++){
    r(x,y+j*11,20,9,i===4?'#813b47':s)
    r(x,y+j*11,20,2,a);r(x,y+j*11,3,8,i===4?'#ca4b3e':a)
   }
   r(x-1,y+25,22,8,s);r(x,y+25,20,2,h)
  }
  e(35,17,14,12,s);r(24,9,20,15,a);r(21,15,26,6,dark);r(24,16,6,3,gold);r(36,16,6,3,gold)
  p(dark,24,32,35,24,45,32,35,45);p(i===4?gold:'#6cfbff',28,33,35,27,42,33,35,41);star(35,33,4,white)
  for(let k of [22,38]){r(k,43,12,12,s);r(k-3,49,15,7,a)}
 }else if(i===3){
  p(s,4,54,19,29,5,34,12,21,27,24,35,15,55,22,68,38,55,33,68,54,44,46,35,58,22,48)
  p(a,10,55,28,26,42,24,63,54,44,48,35,55,29,46)
  e(35,20,13,14,s);e(33,21,10,9,dark);r(25,20,5,2,'#ff64c4');r(35,20,5,2,'#ff64c4')
  p(gold,23,16,19,3,30,11,34,1,40,10,52,3,46,16,36,14,33,20)
  star(34,11,3,white);star(35,34,5,white)
  for(let x of [8,61]){e(x,22,6,7,a);star(x,22,4,white)}
 }else{
  if(i===5){
   p(s,30,31,36,11,66,1,56,12,69,10,60,19,68,28,54,25,45,41)
   p(a,36,32,41,14,61,5,48,15,53,15,43,30);p(gold,42,15,63,4,40,18)
  }
  p(s,35,46,66,31,71,19,71,36,65,45,55,49)
  e(39,40,22,12,s);e(36,34,19,10,a)
  for(let x of [19,31,46,55]){r(x,41,7,13,s);r(x-4,51,9,5,a);r(x-4,54,2,2,white)}
  p(a,5,36,15,20,11,5,24,15,43,6,37,18,45,32,36,30,43,41,27,39,18,43)
  p(h,6,35,16,22,27,17,34,19,17,29,29,30,20,39)
  p(white,13,16,13,7,19,16);p(gold,24,21,42,5,37,17)
  p(dark,15,24,30,21,21,29);r(20,24,5,2,'#ffde62');r(5,34,7,4,dark)
  p(dark,10,38,25,34,19,41);p(white,13,38,17,37,15,42)
 }
 return outlined(b)
}
function world(region){
 const {b,c,r,e,p,star}=pen(480,144)
 let seed=8823+region
 const rand=()=>(seed=seed*16807%2147483647)/2147483647
 const sky=c.createLinearGradient(0,0,0,104)
 sky.addColorStop(0,['#399eee','#4fbaed','#55ade8'][region])
 sky.addColorStop(.66,['#a3edff','#b8f2fb','#c3ebff'][region])
 sky.addColorStop(1,['#fffcda','#fbf9e6','#ffefd6'][region])
 r(0,0,480,144,sky)
 for(const [x,y,w] of [[12,28,81],[112,47,58],[292,28,83],[384,54,92],[194,14,45]]){
  r(x+w*.24,y-4,w*.36,4,'#fff');r(x+w*.1,y,w*.8,5,'#fff');r(x,y+5,w,6,'#fff');r(x+w*.08,y+11,w*.84,3,'#d9efff')
 }
 const peak=(x,y,w,lit,shade)=>{
  p(lit,x-w,112,x,y,x+w,112)
  p(shade,x,112,x-Math.round(w*.12),y+Math.round((112-y)*.39),x,y,x+w,112)
 }
 const ridge=(base,amp,freq,phase,col)=>{
  for(let x=0;x<480;x++)r(x,Math.round(base-amp*Math.sin(x*freq+phase)),1,144,col)
 }
 if(region===0){
  for(const [x,y,w] of [[48,63,68],[432,56,62],[121,46,88],[353,41,96]]){
   peak(x,y,w,'#89bce5','#6897d3')
   const a=Math.round(w*17/(112-y))
   p('#fff',x-a,y+17,x,y,x+a,y+17,x+9,y+11,x+5,y+15,x-4,y+10,x-12,y+16,x-13,y+13)
  }
  ridge(98,8,.011,.4,'#8ecfad');ridge(104,7,.016,2.1,'#74bf88')
  const wall='#eef7fd',shade='#bdd8eb'
  const roof=(x,y,b,w)=>p('#306bc3',x-w/2,b,x,y,x+w/2,b)
  for(const [x,y,w,h] of [[208,66,16,42],[266,62,16,46],[232,54,28,54]]){r(x,y,w,h,wall);r(x+w-4,y,4,h,shade);r(x,y,2,h,'#ffffff')}
  roof(216,50,66,24);roof(274,46,62,24);roof(246,34,54,36)
  for(const [x,y] of [[246,24],[216,40],[274,36]]){r(x,y,1,10,'#6b5a4a');r(x+1,y,7,4,'#ffd15c');r(x+1,y,7,1,'#fff0b0');r(x+1,y+3,5,1,'#ffab45')}
  r(222,86,48,22,wall);r(222,86,48,3,'#ffffff');r(222,106,48,2,shade)
  for(let x=222;x<270;x+=8)r(x,82,5,4,wall)
  r(242,90,9,18,'#40417e');r(244,88,5,3,'#40417e');r(246,92,1,16,'#ffd15c')
  for(const [x,y] of [[234,62],[252,62],[212,74],[270,70]]){r(x,y,4,6,'#3f5d9e');r(x+1,y+1,2,3,'#ffe08a')}
  ridge(112,3,.02,3.4,'#82ca6d')
  for(let i=0;i<16;i++){const x=rand()*480,y=106+rand()*9;e(x,y,3+rand()*3,2.4,'#4f9d62');e(x-1,y-1,1.8,1.6,'#7cc877')}
  for(const [x,y,h] of [[30,117,26],[64,115,18],[128,116,22],[162,114,15],[326,114,16],[362,116,23],[432,117,27],[464,115,17]]){
   r(x,y-h*.55,2,h*.55,'#6b4a35')
   e(x+1,y-h*.62,h*.34,h*.3,'#3f9167');e(x-1,y-h*.7,h*.24,h*.22,'#62b97d');e(x+h*.2,y-h*.48,h*.22,h*.18,'#3f9167')
  }
  for(let i=0;i<170;i++){const x=rand()*480,y=112+rand()*31;r(x,y,2+rand()*9,1,rand()<.35?'#6ab95e':'#a6e08a')}
  for(let i=0;i<36;i++){const x=rand()*480,y=116+rand()*20;r(x,y,2,2,['#fff6d8','#ffe27a','#ffd0d8'][i%3])}
  r(0,128,480,16,'#2c5a4e22')
 }else if(region===1){
  // 林间日光
  ridge(85,10,.023,1,'#91d3c6');ridge(94,6,.04,1,'#65b8ab')
  for(let x=-6;x<490;x+=17){
   const h=26+rand()*27
   r(x,100-h,4,h,'#6ca6a8')
   e(x,103-h,16,12,'#75c8ae');e(x+6,99-h,12,9,'#9ae1b7')
  }
  ridge(97,5,.015,.8,'#449a90');ridge(107,4,.022,2.4,'#67c393');ridge(117,3,.03,4,'#479c88')
  const magicTree=(x,base,tw,th,cr)=>{
   r(x-tw/2,base-th,tw,th,'#5a5988');r(x-tw/2,base-th,2,th,'#9181ae');r(x+tw/2-2,base-th,2,th,'#423d69')
   p('#5a5988',x-tw/2,base,x-tw/2-6,base-5,x-tw/2+tw+6,base-5,x+tw/2,base)
   e(x,base-th-cr*.4,cr,cr*.7,'#527cb1');e(x-cr*.55,base-th-cr*.25,cr*.62,cr*.52,'#527cb1')
   e(x+cr*.6,base-th-cr*.5,cr*.6,cr*.55,'#607fc8');e(x-cr*.2,base-th-cr*.85,cr*.58,cr*.48,'#607fc8')
   e(x-cr*.3,base-th-cr*.88,cr*.4,cr*.3,'#8dbffa');e(x-cr*.65,base-th-cr*.55,cr*.3,cr*.22,'#81dcce')
   e(x+cr*.35,base-th-cr*.6,cr*.35,cr*.24,'#81dcce')
  }
  magicTree(26,114,18,70,60);magicTree(456,116,18,77,62)
  magicTree(146,103,9,49,36);magicTree(327,106,10,60,36)
  for(const x of [172,198,288])p('#ffffcf48',x,0,x+12,0,x-54,109,x-76,109)
  const shard=(cx,y,h,w,c1,c2,c3)=>{
   p(c1,cx-w/2,y,cx,y-h,cx+w/2,y);p(c3,cx,y-h,cx+w/2,y,cx+1,y);r(cx,y-h+1,1,h-1,c2)
  }
  const crystals=(x,y,h,c)=>{
   e(x,y-4,h*1.5,h*.42,'#9ff4ff22')
   shard(x-h*.34,y,h*.55,h*.26,...c);shard(x+h*.3,y,h*.7,h*.28,...c);shard(x,y,h,h*.36,...c)
  }
  const blue=['#77f3ff','#ecffff','#2582d5'],violet=['#bd8fff','#f5ecff','#7759c5']
  crystals(65,114,37,blue);crystals(430,107,44,violet);crystals(269,104,49,violet);crystals(244,106,27,blue)
  for(let i=0;i<175;i++)r(rand()*480,108+rand()*36,2+rand()*7,2,rand()<.52?'#7edaac':'#42958f')
  const dots=['#d9fbff','#8fefff','#dcc8ff','#fff6d8']
  for(let i=0;i<58;i++){
   const x=rand()*480,y=16+rand()*90
   star(x,y,rand()<.16?1:0,dots[i%4])
   if(i%8===0)e(x,y,3+i%3,3+i%3,'#9ff4ff16')
  }
 }else{
  // 赤焰山脉
  for(const [x,y,w] of [[0,51,65],[185,66,92],[303,45,82],[450,36,92]])peak(x,y,w,'#dbab85','#be8171')
  ridge(95,12,.029,2,'#db9262')
  const vx=229,vt=47
  for(let x=vx-64;x<=vx+64;x++){
   const y=Math.round(vt+Math.max(0,Math.abs(x-vx)-10)/54*52)
   r(x,y,1,108-y,x>vx?'#8f5051':'#bf6640')
  }
  for(const [x,y,w] of [[0,39,8],[-6,31,13],[-21,22,16],[-40,15,19]]){
   e(x+vx,y,w,7,'#b3a7a1');e(x+vx-2,y-3,w-1,6,'#f2e3cd')
  }
  r(vx-11,vt-3,22,4,'#ff8a3a');r(vx-7,vt-4,14,3,'#ffd166');r(vx-2,vt-5,4,2,'#fff1b0')
  for(let i=0;i<34;i++){const x=Math.round(vx+8+i*.95+Math.sin(i*.5)*2),y=Math.round(vt+2+i*1.35);r(x,y,2,2,'#ff6b2e');r(x,y,1,1,'#ffd166')}
  for(let i=0;i<12;i++)star(vx-18+rand()*36,22+rand()*30,i%4?0:1,['#ffb347','#ffd76e','#ff7a3a'][i%3])
  for(const [x,y,w] of [[12,63,69],[351,64,92],[467,53,62]])peak(x,y,w,'#c67951','#995751')
  r(0,105,480,39,'#a05d46');r(0,105,480,14,'#da9152');r(0,105,480,3,'#ffce7e')
  for(let i=0;i<130;i++){
   const y=108+rand()*34
   r(rand()*480,y,2+rand()*9,2,y>120?'#bb7650':'#eeb663')
  }
  const crack=pts=>{
   for(let i=0;i<pts.length-1;i++){
    const [x1,y1]=pts[i],[x2,y2]=pts[i+1],n=Math.abs(x2-x1)
    for(let k=0;k<=n;k++){
     const x=Math.round(x1+(x2-x1)*k/n),y=Math.round(y1+(y2-y1)*k/n)
     r(x,y-1,3,4,'#ff5a2222');r(x,y,3,2,'#e8461f');r(x,y,2,1,'#ffb347');r(x,y,1,1,'#fff0a8')
    }
   }
  }
  crack([[18,137],[44,131],[66,135],[92,128],[116,133],[140,127]])
  crack([[170,131],[196,136],[220,130],[244,137],[268,131]])
  crack([[304,133],[328,126],[352,131],[378,124],[404,132]])
  crack([[432,137],[452,130],[474,134]])
 }
 return b
}
const people=colors.map((_,i)=>hero(i)),mobs=[0,1,2,6,7,3,8,4,5].map(enemy),maps=[0,1,2].map(world)
return {colors,people,mobs,maps,urls:people.map(b=>b.toDataURL())}
})()