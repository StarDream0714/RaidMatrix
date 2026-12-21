from pathlib import Path
import subprocess as sp, base64,json
import sys
F=sys.argv[2] if len(sys.argv)>2 else 'ffmpeg'
P=Path(sys.argv[1])
Path('build').mkdir(exist_ok=True)
s={x['id']:P/x['file'] for x in json.loads((P/'sfx.json').read_text(encoding='utf8'))}
bank={}
def enc(id,files,filters,rate='80k',ch=1):
 args=[F,'-hide_banner','-loglevel','error']
 for f in files:args+=['-i',str(f)]
 buf=sp.check_output(args+['-filter_complex',filters,'-map','[out]','-codec:a','libmp3lame','-ar','44100','-ac',str(ch),'-b:a',rate,'-f','mp3','-'])
 print(id,len(buf))
 bank[id]=base64.b64encode(buf).decode()
for name,key in [('coin','recruit'),('link','pair_link'),('hit','iron_guard'),('zap','arc_chain')]:
 enc(name,[s[key]],'[0:a]anull[out]')
for name,key,ai,vol,length in [('block','iron_wall','buckler3',.42,.68),('burn','ember_burst','ignition4',.67,.88),('bolt','thunder_bolt','spark3',.36,.67),('level','rank_up','promote',.53,1.03)]:
 enc(name,[s[key],P/'stable'/(ai+'.wav')],f'[0:a]apad=whole_len=54000[a];[1:a]apad=whole_len=54000,volume={vol}[b];[a][b]amix=inputs=2,volume=1.68,alimiter=limit=0.82:level=0,atrim=duration={length},afade=t=out:st={length-.18}:d=0.17[out]')
# pre-crossfade: rotate a short intro onto the outro, split at matching samples
for id in ['march','boss']:
 import array,math,wave
 tmp=Path('build')/(id+'-loop.wav')
 raw=sp.check_output([F,'-loglevel','error','-i',str(P/'music'/(id+'.wav')),'-ar','44100','-ac','2','-f','s16le','-'])
 pcm=array.array('h',raw)[8820:-99666];n=123480
 for i in range(n):
  t=i*math.pi/(2*n)
  pcm[i-n]=min(32767,max(-32767,int(pcm[i-n]*math.cos(t)+pcm[i]*math.sin(t))))
 with wave.open(str(tmp),'wb') as w:
  w.setparams((2,2,44100,0,'NONE','NONE'));w.writeframes(pcm[n:].tobytes())
 enc(id,[tmp],'[0:a]anull[out]','112k',2)
bank['guild']='pending'
Path('web/clips.js').write_text('const clips='+json.dumps(bank,separators=(',',':'))+'\n',encoding='utf8')
sp.run(['node','tools/prelude.cjs',F],check=True)
