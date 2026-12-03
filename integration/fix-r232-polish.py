"""r232: menu-only music, continuous duck swimming, distinct natural inland water beds."""
import array,base64,hashlib,html,json,math,re,subprocess,sys,wave
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='c6605e0572925bca0cf42efea2ebf35b421f84ed1727440af246d08437fabec2'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:160],s.count(a))
 s=s.replace(a,b,1)
# Explicit menu visibility, no sticky homeOrigin flag keeping music playing
# during fishing. The main menu (intro) and actual menu panel qualify.
edit("function isHome(){return !sessionEnded&&!document.hidden && (getComputedStyle(intro).display!=='none'||homeOrigin)}",
"function isHome(){return !sessionEnded&&!document.hidden&&(getComputedStyle(intro).display!=='none'||modal==='menu'||(!!homeOrigin&&!!modal))}\n if(window.__fishingLabIsolated===true)window.__r232MusicState=()=>({allowed:isHome(),target:lastTarget,ready:!!ctx&&!!gain,volume:volume()});")
# Original rest multiplier .10 versus .70 causes a conspicuous 7x drop.
# Smooth the motion instead, preserving the established escape acceleration.
edit("function duckForwardSpeed(d){return d.speed*(1+.09*Math.sin(d.age*2.1))*(d.escaping?1.85:d.rest>0?.10:.70);}",
"""function duckForwardSpeed(d){
 const pause=d.rest>0&&d.restLength>0?Math.sin(Math.PI*Math.max(0,Math.min(1,d.rest/d.restLength))):0;
 return d.speed*(1+.045*Math.sin(d.age*2.1))*(d.escaping?1.85:.86-.25*pause*pause);
}""")
edit("speed=.024+Math.random()*.018;","speed=.032+Math.random()*.016;")
edit("d.rest=.65+Math.random()*1.6;d.restAt=d.age+7+Math.random()*15;","d.rest=d.restLength=.65+Math.random()*1.1;d.restAt=d.age+7+Math.random()*15;")
# Route admission samples the same mask more densely, with the original
# water footprint and cast avoidance unchanged. Near-zero slopes are
# accepted first; never move on shore to fix a stalled duck.
edit("const span=(right-left)/aspect;let length=0;const step=.022;","const span=(right-left)/aspect;let length=0;const step=.006;")
# Preserve each already-verified nonwater recording and Ros/sea. Replace
# lake and mountain beds and introduce a distinct Dnipro bed.
out=Path('/tmp/r232-water');out.mkdir(exist_ok=True)
sources=[
 dict(name='lake',author='TRP',id=573163,title='Gentle lapping lake water waves',start=4,duration=56,rms=.055),
 dict(name='dnipro',author='Garuda1982',id=707576,title='gentle river flow',start=8,duration=56,rms=.055),
 dict(name='river',author='bassimat',id=869104,title='Mountain Stream Flowing Past from the Riverbank',start=20,duration=56,rms=.065),
]
m=re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',s);assert m
pack=json.loads(m.group(1));before={k:v['pcm'] for k,v in pack.items()}
rate=24000
for a in sources:
 sid=a['id'];page=f"https://freesound.org/people/{a['author']}/sounds/{sid}/"
 markup=subprocess.check_output(['curl','--fail','--location','--retry','2','--max-time','45','--user-agent','Mozilla/5.0',page],text=True)
 matches=re.findall(r'https://cdn\.freesound\.org/previews/'+str(sid//1000)+'/'+str(sid)+r'_[0-9]+-(?:hq|lq)\.mp3',html.unescape(markup))
 assert matches,('No preview',page)
 url=next((u for u in matches if '-hq.mp3' in u),matches[0]);src=out/(a['name']+'.mp3')
 subprocess.run(['curl','--fail','--location','--retry','2','--retry-all-errors','--connect-timeout','30','--max-time','300','--retry-max-time','620','--silent','--show-error','-o',str(src),url],check=True)
 # Keep original dynamics and open-air high frequencies; remove only
 # sub-bass wind rumble, no artificial reverberation or low-pass shaping.
 raw=subprocess.check_output(['ffmpeg','-v','error','-ss',str(a['start']),'-i',str(src),'-t',str(a['duration']),'-ac','1','-ar',str(rate),'-af','highpass=f=45','-f','s16le','-'])
 pcm=array.array('h');pcm.frombytes(raw);assert len(pcm)>=rate*55,(page,len(pcm))
 k=rate*3
 vals=list(pcm[k:-k])+[round(pcm[-k+i]*(1-i/(k-1))+pcm[i]*i/(k-1)) for i in range(k)]
 rms=math.sqrt(sum(v*v for v in vals)/len(vals))/32768;peak=max(abs(v) for v in vals)/32768
 assert rms>.001 and peak>0
 gain=min(3,a['rms']/rms,.8/peak)
 values=array.array('h',(round(v*gain) for v in vals));data=values.tobytes()
 actual=math.sqrt(sum(v*v for v in values)/len(values))/32768;seam=abs(values[-1]-values[0])/32768
 assert .002<actual<.09 and seam<.12
 pack[a['name']]={'rate':rate,'pcm':base64.b64encode(data).decode(),'credit':a['author']+'; CC0 1.0; trimmed, mono, sub-bass filtered, crossfaded, gain adjusted','page':page,'license':'https://creativecommons.org/publicdomain/zero/1.0/','loop':True}
 with wave.open(str(out/(a['name']+'.wav')),'wb') as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(rate);w.writeframes(data)
 a.update(page=page,preview=url,preview_sha256=hashlib.sha256(src.read_bytes()).hexdigest(),pcmsha=hashlib.sha256(data).hexdigest(),seconds=len(values)/rate,actualRms=actual,seam=seam);src.unlink()
 print('R232_NATURAL_WATER',json.dumps(a,ensure_ascii=False))
assert all(pack[k]['pcm']==v for k,v in before.items() if k not in ['lake','river'])
s=s[:m.start(1)]+json.dumps(pack,separators=(',',':'))+s[m.end(1):]
edit('river:[470,.8],lake:[210,.4]','dnipro:[470,.8],river:[470,.8],lake:[210,.4]')
m=re.search(r'const r229Profiles=(\[.*?\]);',s);assert m
profiles=json.loads(m.group(1))
for i,base,waveGain in [(1,.035,.055),(8,.022,.035),(9,.030,.045),(10,.038,.065)]:
 assert profiles[i]['name'].startswith('Світязь');profiles[i].update(base=base,wave=waveGain)
for i,base,waveGain in [(2,.060,.055),(11,.025,.032),(12,.080,.070),(13,.018,.025)]:
 assert profiles[i]['name'].startswith('Дніпро');profiles[i].update(bed='dnipro',base=base,wave=waveGain)
for i,base,waveGain in [(3,.115,.020),(14,.090,.018),(15,.080,.018),(16,.048,.015)]:
 assert profiles[i]['name'].startswith('Прут');profiles[i].update(base=base,wave=waveGain)
s=s[:m.start(1)]+json.dumps(profiles,ensure_ascii=False,separators=(',',':'))+s[m.end(1):]
# Remove outdated lake/river recording credits, retain all other sources.
for author in ['stephan / PDSounds 99','Dsw4']:
 pat=r'<small[^>]*>'+re.escape(author)+r' — .*?</small>'
 assert len(re.findall(pat,s,re.S))==1,author
 s=re.sub(pat,'',s,count=1,flags=re.S)
credits=''
for a in sources:
 credits+=f'<small style="display:block;white-space:normal;overflow-wrap:anywhere">{a["author"]} — <a href="{a["page"]}" target="_blank" rel="noopener noreferrer">{a["title"]}</a> · <a href="https://creativecommons.org/publicdomain/zero/1.0/" target="_blank" rel="noopener noreferrer">CC0 1.0</a>. Польовий запис, моно, плавний цикл.</small>'
edit('<summary>Записи водойм та погоди</summary>','<summary>Записи водойм та погоди</summary>'+credits)
p.write_text(s)
Path('/tmp/r229-profiles.json').write_text(json.dumps(profiles,ensure_ascii=False))
(out/'sources.json').write_text(json.dumps(sources,ensure_ascii=False,indent=2))
