"""r224 stage 5: positional splash, cast swish, mechanical reel texture.
Preserve the existing LakeAudio event paths, UI sounds and bell.
"""
import re,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
# One-shot effects share the existing context and respect the existing volume.
edit("root.R224WildlifeAudio={bind,observe,mute,volume,sync,debug:",
"""let tackleCount={cast:0,splash:0},lastTackle=null;
 function tackle(name,env){
  if(!sound||context?.state!=='running'||env.hidden||env.menu||!env.active||!Number.isFinite(env.volume))return false;
  sound.setVolume('tackle',env.volume);
  if(env.volume<=0)return true;
  const pan=Math.max(-1,Math.min(1,(env.u-.5)*1.6)),depth=1/(1+.075*Math.max(0,env.distance-2));
  const level=Math.max(.04,Math.min(.85,env.level||.45));
  if(!sound.emit(name,{group:'tackle',pan,depth,level}))return false;
  tackleCount[name]=(tackleCount[name]||0)+1;lastTackle={name,pan,depth,level};return true;
 }
 function effectVolume(v){if(sound)sound.setVolume('tackle',v);}
 root.R224WildlifeAudio={bind,observe,mute,volume,sync,tackle,effectVolume,debug:""")
edit("played,last,ambient:ambientState,engine:sound?.debug()||null","played,last,ambient:ambientState,tackleCount:{...tackleCount},lastTackle,engine:sound?.debug()||null")
edit("if(name==='splash')x=low*.8+(w-low)*Math.exp(-t*18)*.4;",
"""if(name==='splash'){
     const impact=Math.exp(-t*23),bubbles=Math.sin(2*Math.PI*(180*t+58*Math.sin(t*9)/(2*Math.PI)))*Math.exp(-t*7);
     x=(low*.85+(w-low)*impact*.5)*(.6+.4*Math.sin(t*37)**2)+bubbles*.13;
   }
   if(name==='cast')x=(w-low)*Math.sin(Math.PI*Math.min(1,t/dur))**2*.65+low*.17;""")
# Volume updates affect the new sound bus immediately.
edit("if(k==='ambientVolume')R224WildlifeAudio.volume(next);","if(k==='ambientVolume')R224WildlifeAudio.volume(next);if(k==='effectsVolume')R224WildlifeAudio.effectVolume(next);")
start=s.index('const LakeAudio=');end=s.index('function audioSettings()',start)
part=s[start:end]
# The original game already triggers splash at its established event locations.
# Replace only its sound implementation, retaining a fallback when WebAudio is unavailable.
a="function splash(amp=.30,scale=1){if(!ready())return;"
assert part.count(a)==1
part=part.replace(a,a+"""
  if(R224WildlifeAudio.tackle('splash',{active:s.started,hidden:document.hidden,menu:!!modal,volume:s.effectsVolume,u:Number.isFinite(x)?x:.5,distance:castDistance(Number.isFinite(x)?x:.5,Number.isFinite(y)?y:.7),level:amp*1.8}))return;
 """,1)
# Replace the stationary broadband reel source with a bounded mechanical texture.
a="let n=noiseNode(true),bp=filter('bandpass',1400,1.6)"
assert part.count(a)==1
part=part.replace(a,"let n=r224ReelNoise(),bp=filter('bandpass',1400,1.6)",1)
a=" function init(){if(ac)return true;"
assert part.count(a)==1
part=part.replace(a,""" function r224ReelNoise(){
  const rate=24000,count=rate*2,buf=ac.createBuffer(1,count,rate),data=buf.getChannelData(0);
  let low=0;
  for(let i=0;i<count;i++){
   const t=i/rate,w=Math.random()*2-1;low=.91*low+.09*w;
   const gear=Math.exp(-((t*26)%1)*22),fine=Math.exp(-((t*78)%1)*18),envelope=Math.min(1,i/120,(count-1-i)/120);
   data[i]=((w-low)*(.12+.42*gear+.16*fine)+Math.sin(t*2*Math.PI*520)*gear*.07)*envelope;
  }
  const node=ac.createBufferSource();node.buffer=buf;node.loop=true;return node;
 }
"""+a,1)
# Existing code may already dispatch a cast event; only hook actual solver start
# if there is no existing cast dispatch. Audit the choice in the build log.
calls=re.findall(r"LakeAudio\.play\(\s*['\"]([^'\"]+)['\"]",s)
print('R224_EXISTING_EVENTS',sorted(set(calls)))
m=re.search(r'\bfunction play\(\s*(\w+)[^)]*\)\s*\{',part)
if 'cast' in calls and m:
 arg=m.group(1)
 part=part[:m.end()]+f"""
  if({arg}==='cast'&&R224WildlifeAudio.tackle('cast',{{active:s.started,hidden:document.hidden,menu:!!modal,volume:s.effectsVolume,u:.5,distance:2,level:.48}})){{splash(.23,.8);return;}}
 """+part[m.end():]
 print('R224_CAST_HOOK','existing event')
else:
 a="function updateReel(now){"
 assert s.count(a)==1
 s=s.replace(a,"""let r224CastingSound=false;
 function updateReel(now){
 const castingSound=!!LabV7.casting(now);
 if(castingSound&&!r224CastingSound)R224WildlifeAudio.tackle('cast',{active:s.started,hidden:document.hidden,menu:!!modal,volume:s.effectsVolume,u:.5,distance:2,level:.48});
 r224CastingSound=castingSound;
 """,1)
 print('R224_CAST_HOOK','solver transition')
# Lab-only probes invoke the actual existing audio functions and inspect its reel buffer.
a="function splash(amp=.30,scale=1){"
assert part.count(a)==1
part=part.replace(a,"if(window.__fishingLabIsolated)globalThis.__r224SplashProbe=()=>splash();\n "+a,1)
a="reel={n,bp,g};"
assert part.count(a)==1
part=part.replace(a,a+"if(window.__fishingLabIsolated)globalThis.__r224ReelAudioProbe=()=>({duration:reel.n.buffer.duration,loop:reel.n.loop,rate:reel.n.buffer.sampleRate});",1)
# Recompute offsets after adding the solver hook.
start=s.index('const LakeAudio=');end=s.index('function audioSettings()',start)
s=s[:start]+part+s[end:]
# Test through the same splash implementation, not a separate audio fixture.
m=re.search(r'return\s*\{[^{}\n]*\bunlock\b[^{}\n]*\bplay\b[^{}\n]*\}',part)
if m: print('R224_AUDIO_EXPORT',m.group(0)[:800])
# Inspect the old continuous reel and event conditions for subsequent drag work.
for name in ('update','play'):
 m=re.search(r'\bfunction '+name+r'\(',part)
 if m: print('R224_LEGACY_'+name.upper(),part[m.start():m.start()+2800])
p.write_text(s)
