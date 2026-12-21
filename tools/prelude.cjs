// 《晨光驿站》16 bars in G major. Wrap note tails and room reflections into beat one.
const fs=require('node:fs'),{execFileSync}=require('node:child_process')
const sr=44100,beat=.72,N=Math.round(sr*beat*64),mix=new Float32Array(N*2)
function note(at,pitch,len,gain,pan,soft=false){
 const w=2*Math.PI*440*2**((pitch-69)/12)/sr, start=Math.round(at*beat*sr)
 for(let i=0;i<len*beat*sr;i++){
  const j=((start+i)%N)*2,t=i/sr,x=w*i
  const env=gain*(1-Math.exp(-t*(soft?48:140)))*Math.exp(-t*(soft?1.4:3.2))*Math.min(1,(len*beat-t)*7)
  const y=env*(Math.sin(x)+.28*Math.sin(2*x)*Math.exp(-t*2)+.13*Math.sin(3*x)*Math.exp(-t*5)+.035*Math.sin(x*4))
  mix[j]+=y*(1-pan);mix[j+1]+=y*(1+pan)
 }
}
const G=[43,50,59,62],D=[42,50,57,62],E=[40,47,55,59],C=[36,48,55,64],A=[45,52,55,60],V=[38,50,57,62]
const chords=[G,D,E,C,G,A,C,V,G,D,E,C,A,G,C,V]
const tune=[
 [71,,69,67,,62],[69,,,66,,62],[64,,67,69,71],[67,,,,64],
 [62,,67,,71,69],[69,,,67,64],[64,,62,,60,,64],[62,,,,,69],
 [71,,74,,,71],[69,,66,67,69],[67,,64,,59,,62],[64,,,67,64],
 [69,,67,,64,62],[59,,62,,67],[64,,67,69,67,64],[62,,,,,66,69]]
chords.forEach(([b,f,t,h],i)=>{
 const a=4*i
 note(a,b,3.8,.138,0,true)
 ;[f,t,h,t,f,h,t,h].forEach((p,j)=>note(a+j*.5+(j%2?.026:0),p,1.55,j%4===0?.094:.058,j%2?.24:-.26))
 tune[i].forEach((p,j)=>note(a+j*.5+.014,p,1.95,.123,-.06,true))
})
const dry=mix.slice()
for(const [d,g] of [[.041,.13],[.091,.09],[.18,.055],[.36,.048],[.54,.032]]){
 const shift=2*(N-Math.round(sr*d))
 for(let i=0;i<N*2;i++)mix[i]+=dry[((i+shift)%(2*N))^1]*g
}
fs.mkdirSync('build',{recursive:true})
const file='build/Morning-Inn.mp3'
execFileSync(process.argv[2]||'ffmpeg',['-loglevel','error','-y','-f','f32le','-ar','44100','-ac','2','-i','pipe:0','-b:a','112k',file],{input:Buffer.from(mix.buffer)})
const bank='web/clips.js'
fs.writeFileSync(bank,fs.readFileSync(bank,'utf8').replace(/"guild":"[^"]+"/,'"guild":"'+fs.readFileSync(file).toString('base64')+'"'))
