"""r228: natural field recordings for all six ambient beds, keeping r227 wildlife."""
import array,base64,hashlib,html,json,math,re,subprocess,sys,urllib.parse,wave
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='49bddd8ef1975442c306e9bf65344c0970d1c28323502e940206cadbebb8d923'
out=Path('/tmp/r228-recordings');out.mkdir(exist_ok=True)
sources=[
 dict(name='river',file='Shallow small river with stony riverbed.ogg',author='stephan / PDSounds 99',lic='Public domain',license='https://creativecommons.org/publicdomain/mark/1.0/',start=1,duration=15,hp=100,lp=1800,rms=.09),
 dict(name='lake',file='Water on Rocks.ogg',author='Dsw4',lic='CC BY 3.0',license='https://creativecommons.org/licenses/by/3.0/',start=12,duration=33,hp=90,lp=3200,rms=.075),
 dict(name='sea',file='Oceanwavescrushing.ogg',author='Luftrum',lic='CC BY 3.0',license='https://creativecommons.org/licenses/by/3.0/',sha1='3a598af423610eefef04c06bed6bcd6be8a28680',start=10,duration=43,hp=75,lp=6500,rms=.12),
 dict(name='rain',file='Rain (1).ogg',author='ezwa / PDSounds 682',lic='Public domain',license='https://creativecommons.org/publicdomain/mark/1.0/',sha1='893284b4d41ea06c68133e46f12af29b506ea640',start=4,duration=33,hp=160,lp=6000,rms=.09),
 dict(name='wind',file='Wind in Swedish pine forest at 25 mps.ogg',author='W.carter',lic='CC BY-SA 4.0',license='https://creativecommons.org/licenses/by-sa/4.0/',sha1='b091e2a8cedf14e5839d75781834457e856fb603',start=9,duration=32,hp=130,lp=2800,rms=.08),
 dict(name='reeds',file='Vent dans les roseaux 1.ogv',author='Clément Bucco-Lechat',lic='CC BY-SA 3.0',license='https://creativecommons.org/licenses/by-sa/3.0/',sha1='d3a5ae3f01a98dcb5c90e3ac2d6ec9d2d66cb9bd',start=2,duration=26,hp=220,lp=6500,rms=.08),
]
m=re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',s);assert m
pack=json.loads(m.group(1));before={k:v['pcm'] for k,v in pack.items()}
rate=16000
for a in sources:
 file=a['file'].replace(' ','_');md=hashlib.md5(file.encode()).hexdigest();encoded=urllib.parse.quote(file)
 url=f'https://upload.wikimedia.org/wikipedia/commons/{md[0]}/{md[:2]}/{encoded}'
 page='https://commons.wikimedia.org/wiki/File:'+encoded
 f=out/(a['name']+'.source')
 subprocess.run(['curl','--fail','--location','--retry','2','--max-time','180','--user-agent','UkrainianFishingAudioBuild/1.0 (github.com/drogos95/ukrainian-fishing-updates)','-o',str(f),url],check=True)
 sha=hashlib.sha1(f.read_bytes()).hexdigest()
 if 'sha1' in a:assert sha==a['sha1'],(file,sha)
 a['sha1']=sha
 raw=subprocess.check_output(['ffmpeg','-v','error','-ss',str(a['start']),'-i',str(f),'-map','0:a:0','-vn','-t',str(a['duration']),'-ac','1','-ar',str(rate),'-af',f"highpass=f={a['hp']},lowpass=f={a['lp']}",'-f','s16le','-'])
 pcm=array.array('h');pcm.frombytes(raw)
 assert len(pcm)>=rate*(a['duration']-.4),(file,len(pcm))
 # Continuous overlap at the loop boundary, followed by mild soft limiting.
 k=rate*2
 vals=list(pcm[k:-k])+[round(pcm[-k+i]*(1-i/(k-1))+pcm[i]*i/(k-1)) for i in range(k)]
 rms=math.sqrt(sum(v*v for v in vals)/len(vals))/32768;assert rms>.001,(file,rms)
 gain=min(6,a['rms']/rms)
 values=array.array('h',(round(math.tanh(v*gain/32768*2)*.5*32767) for v in vals))
 level=math.sqrt(sum(v*v for v in values)/len(values))/32768
 seam=abs(values[-1]-values[0])/32768
 assert .003<level<.16 and seam<.20,(file,level,seam)
 data=values.tobytes()
 pack[a['name']]={'rate':rate,'pcm':base64.b64encode(data).decode(),'credit':a['author']+'; '+a['lic']+'; filtered, trimmed, crossfaded, mono, level adjusted','page':page,'license':a['license'],'loop':True}
 with wave.open(str(out/(a['name']+'.wav')),'wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(rate);w.writeframes(data)
 a.update(page=page,seconds=len(values)/rate,actualRms=level,seam=seam,pcmsha=hashlib.sha256(data).hexdigest());f.unlink()
 print('R228_FIELD_LOOP',json.dumps(a,ensure_ascii=False))
assert all(pack[k]['pcm']==v for k,v in before.items() if k not in [a['name'] for a in sources])
assert len({pack[a['name']]['pcm'] for a in sources})==6
s=s[:m.start(1)]+json.dumps(pack,separators=(',',':'))+s[m.end(1):]
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
# Near-silent lake in calm weather, richer waves when windy. Storm recording
# contributes only gently at low wind; never loud enough to drown animal calls.
edit("const wanted=active?{[water]:({lake:.055,river:.16,sea:.48}[water]||.3)*clamp(gainScale),wind:clamp(wind)*.25*clamp(gainScale),rain:clamp(rain)*.40*clamp(gainScale),reeds:clamp(reeds)*.12*clamp(gainScale)}:{};",
"""const w=clamp(wind),r=clamp(rain),reed=clamp(reeds),g=clamp(gainScale);
  const wanted=active?{[water]:({lake:.035+.09*w,river:.11+.045*w,sea:.24+.15*w}[water]||.1)*g,wind:(.025*w+.18*w*w)*g,rain:.30*Math.pow(r,1.35)*g,reeds:.095*reed*g}:{};""")
# Replace outdated shared water-source notice; preserve existing animal credits.
pattern=r'<small[^>]*>Водойми: Luftrum, Oceanwavescrushing\.ogg\..*?</small>'
assert len(re.findall(pattern,s,re.S))==1
credits='<details style="max-width:100%;min-width:0;white-space:normal;overflow-wrap:anywhere"><summary>Записи водойм та погоди</summary>'
for a in sources:
 credits+=f'<small style="display:block;white-space:normal;overflow-wrap:anywhere">{html.escape(a["author"])} — <a href="{a["page"]}" target="_blank" rel="noopener noreferrer">запис</a> · <a href="{a["license"]}" target="_blank" rel="noopener noreferrer">{a["lic"]}</a>. Обрізано, фільтровано, моно, плавний цикл.</small>'
credits+='</details>'
s=re.sub(pattern,lambda _:credits,s,count=1,flags=re.S)
# Debug records actual target levels for automated checks (no additional nodes).
edit("loops:[...loops.keys()],voices:voices.size","loops:[...loops.keys()],loopLevels:Object.fromEntries([...loops].map(([k,v])=>[k,v.level])),voices:voices.size")
p.write_text(s)
(out/'sources.json').write_text(json.dumps(sources,ensure_ascii=False,indent=2))
(out/'LICENSES.txt').write_text('\n'.join(f"{a['name']}.wav — {a['author']}; {a['page']}; {a['lic']} {a['license']}; trimmed, filtered, crossfaded, mono, level adjusted. Adapted audio under indicated license." for a in sources))
