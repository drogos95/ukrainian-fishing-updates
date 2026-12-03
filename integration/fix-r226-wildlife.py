"""r226: visible wildlife entry audio and distinct calls, preserving r225 water."""
import re,sys,hashlib
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='6d13cfcde21e3d4667c318359ef2eb928ebe9a84cc8e0264949a9a04ffa0f912'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
edit("const types={songbird:'songbird',bird:'bird',gull:'bird',frog:'frog',dragonfly:'insect',duck:'bird'};",
"const types={songbird:'songbird',bird:'bird',gull:'gull',frog:'frog',dragonfly:'insect',duck:'duck'};")
edit("const levels={songbird:.48,bird:.24,gull:.34,frog:.46,dragonfly:.09,duck:.25};",
"const levels={songbird:.82,bird:.52,gull:.65,frog:.78,dragonfly:.12,duck:.60};")
a=s.index(' function observe(entity,pose,env){')
b=s.index(' function mute()',a)
s=s[:a]+""" function observe(entity,pose,env){
  if(!sound||context?.state!=='running'||!env.active||env.hidden||env.menu||env.volume<=0)return false;
  const kind=pose?.kind,name=types[kind],now=env.now;
  if(!name||!Number.isFinite(now)||!Number.isFinite(pose.u)||!Number.isFinite(pose.v)||!Number.isFinite(pose.depth)||!Number.isFinite(pose.distance))return false;
  // Offscreen flight is silent until its first genuinely visible frame.
  if(pose.u<.02||pose.u>.98||pose.v<.02||pose.v>.98)return false;
  if(env.loc!==lastLoc){lastLoc=env.loc;seen=new WeakMap();}
  if((seen.get(entity)||0)>now)return false;
  if(env.volume!==lastVolume){lastVolume=env.volume;sound.setVolume('nature',env.volume);}
  const pan=Math.max(-1,Math.min(1,(pose.u-.5)*1.6)),depth=1/(1+.028*Math.max(0,pose.distance-2)),level=levels[kind];
  if(!sound.emit(name,{group:'nature',pan,depth,level}))return false;
  seen.set(entity,now+9000+Math.random()*6000);played++;last={kind,name,pan,depth,level,loc:env.loc};return true;
 }
"""+s[b:]
# Add distinct short animal calls; preserve recorded frog/songbird and water.
edit("river:[470,.8],lake:[210,.4]","gull:[1150,1.05],duck:[420,.75],river:[470,.8],lake:[210,.4]")
edit("if(name==='reel'||name==='drag')", """if(name==='gull'){
    const t2=t/dur,pulse=Math.sin(Math.PI*Math.min(1,t2))**1.6;
    phase+=2*Math.PI*(680+780*Math.sin(Math.PI*t2)+65*Math.sin(t*36))/rate;
    x=(Math.sin(phase)+.28*Math.sin(phase*2)+.11*(w-low))*pulse*.5;
   }
   if(name==='duck'){
    const q=t<.32?t:t-.38,call=q>=0&&q<.23?Math.sin(Math.PI*q/.23)**1.4:0;
    phase+=2*Math.PI*(320+170*Math.exp(-Math.max(0,q)*12))/rate;
    x=(Math.sin(phase)+.45*Math.sin(phase*2)+.24*Math.sin(phase*3)+.22*(w-low))*call*.48;
   }
   if(name==='reel'||name==='drag')""")
# Expose only existing lab controls, not a new synthetic audio test.
edit("return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,","return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,r226Spawn:(kind)=>wildlifeLab()?wildlifeSetMode(kind,'spawn'):false,r226Mode:(kind,mode)=>wildlifeLab()?wildlifeSetMode(kind,mode):false,")
p.write_text(s)
