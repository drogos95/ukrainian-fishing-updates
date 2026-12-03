"""r224 stage 4: recorded water loops, weather-responsive beds, existing context."""
import array,base64,hashlib,json,re,subprocess,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
out=Path('/tmp/r224-stage4-audit');out.mkdir(exist_ok=True)
sources=[
 {'name':'river','url':'https://upload.wikimedia.org/wikipedia/commons/8/84/Swale.ogg','sha1':'4f97748c715d90fda6357073f14a12e68f294d73','credit':'Siddharth Patil (Ksd5), CC0 1.0','page':'https://commons.wikimedia.org/wiki/File:Swale.ogg'},
 {'name':'sea','url':'https://upload.wikimedia.org/wikipedia/commons/d/dc/Ocean_surface_waves_10.ogv','sha1':'32ea4100dc6b5abae85e6a7102e69630fd1faa8a','credit':'Mostafameraji, CC0 1.0','page':'https://commons.wikimedia.org/wiki/File:Ocean_surface_waves_10.ogv'}
]
pack={}
def encode(values,source):
 peak=max(abs(v) for v in values);assert peak>150,(source['name'],peak)
 gain=min(3,16000/peak)
 samples=array.array('h',(round(v*gain) for v in values))
 raw=samples.tobytes()
 return {'rate':24000,'pcm':base64.b64encode(raw).decode(),'credit':source['credit'],'page':source['page'],'loop':True}
for source in sources:
 f=out/(source['name']+'.input')
 subprocess.run(['curl','--fail','--location','--retry','2','--max-time','120','--user-agent','UkrainianFishingAudioBuild/1.0 (github.com/drogos95/ukrainian-fishing-updates)','-o',str(f),source['url']],check=True)
 assert hashlib.sha1(f.read_bytes()).hexdigest()==source['sha1'],source['name']
 pcm=subprocess.check_output(['ffmpeg','-v','error','-ss','1','-i',str(f),'-map','0:a:0','-vn','-t','8','-ac','1','-ar','24000','-af','highpass=f=75','-f','s16le','-'])
 samples=array.array('h');samples.frombytes(pcm)
 n=6000;assert len(samples)>=144000,(source['name'],len(samples))
 vals=list(samples[n:-n])+[round(samples[-n+i]*(1-i/(n-1))+samples[i]*i/(n-1)) for i in range(n)]
 pack[source['name']]=encode(vals,source)
 source.update(duration=len(vals)/24000,loopJump=abs(vals[-1]-vals[0]))
 f.unlink()
# Lake profile uses the recorded gentle water at lower pitch and reduced intensity,
# not an additional independent location recording.
pack['lake']={**pack['river'],'rate':20000}
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
m=re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',s)
assert m
existing=json.loads(m.group(1));existing.update(pack)
s=s[:m.start(1)]+json.dumps(existing,separators=(',',':'))+s[m.end(1):]
edit('if(!loop&&recordedSamples[name]){','if(recordedSamples[name]&&(!loop||recordedSamples[name].loop)){')
edit("function ambient({water='lake',wind=0,rain=0,reeds=0,active=true}={})","function ambient({water='lake',wind=0,rain=0,reeds=0,active=true,gainScale=1}={})")
edit("const wanted=active?{[water]:.48,wind:clamp(wind)*.42,rain:clamp(rain)*.65,reeds:clamp(reeds)*.16}:{};",
     "const wanted=active?{[water]:({lake:.24,river:.42,sea:.48}[water]||.3)*clamp(gainScale),wind:clamp(wind)*.25*clamp(gainScale),rain:clamp(rain)*.40*clamp(gainScale),reeds:clamp(reeds)*.12*clamp(gainScale)}:{};")
edit("root.R224WildlifeAudio={bind,observe,mute,volume,debug:",
     """let ambientState=null;
 function sync(env){
  if(!sound||context?.state!=='running')return false;
  const parent=env.parent,water=parent===4?'sea':parent===1?'lake':'river';
  const rain=Math.max(0,Math.min(1,Number(env.rain)||0)),wind=Math.max(0,Math.min(1,Number(env.wind)||0));
  const v=Math.max(0,Math.min(1,Number(env.volume)||0)),active=!!env.active&&!env.hidden&&v>0;
  if(v!==lastVolume)volume(v);
  sound.ambient({water,rain,wind,reeds:parent===1||parent===0?wind:wind*.3,active,gainScale:env.menu?.45:1});
  ambientState={parent,water,rain,wind,active,volume:v,menu:!!env.menu};
  return true;
 }
 root.R224WildlifeAudio={bind,observe,mute,volume,sync,debug:""")
edit("played,last,engine:sound?.debug()||null","played,last,ambient:ambientState,engine:sound?.debug()||null")
# Keep existing effects/music and original ambient as fallback if audio initialization fails.
start=s.index('const LakeAudio=');end=s.index('function audioSettings()',start)
part=s[start:end]
assert part.count('amb=gain(master);')==1
part=part.replace('amb=gain(master);','amb=gain(master);r224LegacyGate=gain(master,1);amb.disconnect();amb.connect(r224LegacyGate);',1)
m=re.search(r'\bfunction update\(\)\s*\{',part)
assert m,'LakeAudio update hook not found'
hook="""let r224LegacyGate=null;
 """
part=part[:m.start()]+hook+part[m.start():m.end()]+"""
  if(r224LegacyGate&&ac?.state==='running'){
   const w=weatherState().w;
   const wind=Number.isFinite(w.wind)?Math.min(1,Math.max(0,w.wind)):Math.min(1,.12+(Number(w.cloud)||0)*.30+(Number(w.rain)||0)*.25);
   let ok=false;
   try{ok=R224WildlifeAudio.sync({parent:parentWater(s.loc),rain:w.rain,wind,active:s.started,hidden:document.hidden,volume:s.ambientVolume,menu:!!modal});}catch(e){}
   r224LegacyGate.gain.setTargetAtTime(ok?0:1,ac.currentTime,.08);
  }
 """+part[m.end():]
s=s[:start]+part+s[end:]
p.write_text(s)
(out/'sources.json').write_text(json.dumps(sources,ensure_ascii=False,indent=2))
print('WATER_AUDIO_SOURCES',json.dumps(sources,ensure_ascii=False))
