"""r230: bounded wildlife pairs, existing route checks, serialized animal calls."""
import hashlib,re,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='ddfe7ee21cbd5cd1344fd6c93144ba00f304f46309e71f555111784ab8755e48'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:180],s.count(a))
 s=s.replace(a,b,1)
# A secondary slot per eligible species, never an extra animation loop.
# Reserve its route through the original wildlifeFree check.
edit("function wildlifeFree(box){const key=s.loc+':'+sourceKey;for(const kind of Object.keys(wildlifeModels)){const f=wildlifeTestState(kind);",
"""function wildlifeFree(box){const key=s.loc+':'+sourceKey;for(const [kind,f] of [...Object.keys(wildlifeModels).map(k=>[k,wildlifeTestState(k)]),...Object.entries(r230Secondary)]){""")
edit("const wildlifeForce=new Set();",
"""const r230Secondary={
 duck:{key:null,ducks:[],drawn:[],last:0,next:Infinity,retry:0,passes:0,blocked:0},
 butterfly:{key:null,items:[],last:0,next:Infinity,art:null,drawn:0},
 dragonfly:{key:null,items:[],last:0,next:Infinity,art:null,drawn:0},
 gull:{key:null,last:0,next:Infinity,item:null,drawn:null}
 };
 const r230Choices=Object.create(null),r230LabCount=Object.create(null);let r230Forcing=null;
 const r230Count=f=>f.ducks?f.ducks.length:f.items?f.items.length:f.item?1:0;
 function r230Clear(kind){const f=r230Secondary[kind];if(!f)return;f.key=null;f.item=null;if(f.ducks)f.ducks.length=0;if(f.items)f.items.length=0;f.drawn=f.ducks?[]:f.items?0:null;f.next=Infinity;f.retry=0;f.last=0;delete r230Choices[kind];}
 function r230RunPair(kind,primary,time,draw){
  const secondary=r230Secondary[kind];if(!secondary)return;
  const key=s.loc+':'+sourceKey;
  if(secondary.key!==key){r230Clear(kind);secondary.key=key;secondary.last=time;}
  const count=r230Count(primary);
  if(!count&&!r230Count(secondary)){delete r230Choices[kind];secondary.next=Infinity;return;}
  if(count&&!r230Choices[kind]){
   const paired=wildlifeLab()&&r230LabCount[kind]!=null?r230LabCount[kind]===2:Math.random()<.45;
   r230Choices[kind]={paired,admitted:false};secondary.next=paired?time+.4+Math.random()*.8:Infinity;secondary.retry=0;
  }
  const choice=r230Choices[kind];
  if(!choice?.paired)return;
  const existing=r230Count(secondary);
  if(!existing&&(choice.admitted||!count))return;
  secondary.last=Math.max(secondary.last||time,time-.12);
  if(!existing&&time<secondary.next)return;
  const oldForce=r230Forcing;r230Forcing=!existing&&wildlifeLab()&&r230LabCount[kind]===2?kind:null;
  try{draw(secondary)}finally{r230Forcing=oldForce;}
  if(r230Count(secondary))choice.admitted=true;
 }
 const wildlifeForce=new Set();""")
edit("function wildlifeForced(kind){return wildlifeLab()&&wildlifeForce.has(kind);}", "function wildlifeForced(kind){return wildlifeLab()&&(wildlifeForce.has(kind)||r230Forcing===kind);}")
# Clear secondary state along with primary controls and scene resets.
edit("wildlifeTestModes[kind]=mode;wildlifeForce.delete(kind);f.retry=0;",
"wildlifeTestModes[kind]=mode;wildlifeForce.delete(kind);f.retry=0;if(mode==='off')r230Clear(kind);")
edit("function wildlifeReset(){","function wildlifeReset(){for(const kind of Object.keys(r230Secondary))r230Clear(kind);")
# Butterflies use a narrower primary flight reservation first, so a second can
# fly independently in another safe band, with the broad route as fallback.
edit("const bands=[[.19,1.05],...wildlifeShuffle([[.22,.48],[.43,.70],[.68,.98],[.23,.67],[.55,1.05]])];",
"const bands=[...wildlifeShuffle([[.22,.32],[.83,1.01]]),...wildlifeShuffle([[.22,.48],[.43,.70],[.68,.98],[.23,.67],[.55,1.05]]),[.19,1.05]];")
# Gull pair paths: two distinct sky lanes, bounded by actual vertical sprite
# extent plus the existing sinusoidal flight displacement. Keep birds above
# the water; use the original flight motion, never teleport.
edit("const q=top+.045+Math.random()*.075,lane=wildlifeBand(q,q+.018,.067);if(wildlifeFree(lane)){v=q;route=lane;break;}", """const pad=kind==='gull'?Math.max(.012,Math.max(wildlifeScale('gull',.86),wildlifeScale('gull',.97))*.56+.004):.067;
    const offsets=kind==='gull'?[Math.max(.045,pad+.012),Math.max(.045,pad+.012)+2*pad+.035]:[.045+Math.random()*.075];
    const ordered=kind==='gull'&&Math.random()<.5?offsets.slice().reverse():offsets;
    for(const offset of ordered){const q=top+offset;
     const lane=wildlifeBand(q,q+.018,pad);
     if(wildlifeFree(lane)){v=q;route=lane;break;}}
    if(route)break;""")
# Existing bird/insect drawing functions keep all motion and habitat checks.
edit("function birdDrawOne(weather,mode,time,a,b,dark,f,only){",
"""function birdDrawOne(weather,mode,time,a,b,dark,f,only){
  r230BirdDrawOne(weather,mode,time,a,b,dark,f,only);
  if(only==='gull'&&wildlifeAllowed(only))r230RunPair(only,f,time,other=>r230BirdDrawOne(weather,mode,time,a,b,dark,other,only));
 }
 function r230BirdDrawOne(weather,mode,time,a,b,dark,f,only){""")
edit("function insectDrawOne(weather,mode,time,a,b,dark,f,only){",
"""function insectDrawOne(weather,mode,time,a,b,dark,f,only){
  r230InsectDrawOne(weather,mode,time,a,b,dark,f,only);
  if(wildlifeAllowed(only))r230RunPair(only,f,time,other=>{if(!other.art)other.art=f.art;r230InsectDrawOne(weather,mode,time,a,b,dark,other,only);});
 }
 function r230InsectDrawOne(weather,mode,time,a,b,dark,f,only){""")
# Ducks naturally swim in loose single file. A shared verified water path
# avoids requiring two disjoint full-width bands on narrow waterways.
# The follower trails the leader by more than two maximum body widths;
# the existing route is reserved for the group and never crosses dry land.
edit("w.ducks.push(make(0,Math.random()<.5));w.passes++;",
"""const male=Math.random()<.5,leader=make(0,male);
    const paired=wildlifeLab()&&r230LabCount.duck!=null?r230LabCount.duck===2:Math.random()<.45;
    if(paired){
      const gap=.17+Math.random()*.08,follower=make(gap,Math.random()<.5);
      follower.r230Leader=leader;follower.r230Gap=gap;follower.r230Follower=true;
      w.ducks.push(follower);
    }
    w.ducks.push(leader);w.passes++;""")
# Existing renderer iterates from the end of the list (leader first).
# A follower advances along the same already validated route, keeping its
# body separation even when the leader rests or flees. After the leader
# exits, the follower continues with the unmodified swimming behaviour.
a=s.index("if(active&&dist(d.u,d.v,tx,ty)<.12)d.alarm",s.index("function wildlifeDraw("))
b=s.index("const width=size(d.v,d.u)*b",a)
original=s[a:b]
s=s[:a]+"""if(d.r230Leader&&w.ducks.includes(d.r230Leader)){
    const leader=d.r230Leader,q=leader.q-d.r230Gap,[u,v]=position(q);
    if(u<left||u>right||safe(u,v)){d.q=q;d.u=u;d.v=v;}
    d.escaping=leader.escaping;d.rest=leader.rest;
   }else{
    d.r230Leader=null;
    """+original+"\n   }\n   "+s[b:]
# Ensure only one animal call plays at a time, including second members of a pair.
# Existing per-entity delay is preserved. Check actual AudioContext voices rather
# than guessing clip lengths. Nature beds and tackle remain independent.
edit(" function observe(entity,pose,env){"," let r230VoiceWasActive=false;\n function observe(entity,pose,env){")
edit("if((seen.get(entity)||0)>now)return false;",
"if(sound.natureVoiceActive()){r230VoiceWasActive=true;return false;}if(r230VoiceWasActive){r230VoiceWasActive=false;nextAt=now+350+Math.random()*400;}if((seen.get(entity)||0)>now||now<nextAt)return false;")
edit("seen.set(entity,now+9000+Math.random()*6000);played++;",
"seen.set(entity,now+9000+Math.random()*6000);r230VoiceWasActive=true;played++;")
edit("voices:voices.size,bufferCount:buffers.size","voices:voices.size,natureVoices:[...voices].filter(v=>v.group==='nature').length,bufferCount:buffers.size")
edit("return {unlock,setVolume,ambient,emit,silence,silenceGroup,dispose,debug:", "return {unlock,setVolume,ambient,emit,silence,silenceGroup,dispose,natureVoiceActive:()=>{for(const v of voices)if(v.group==='nature')return true;return false;},debug:")
# Clear choice when actual scene changes; old audio voice remains serialized
# until natural end. Test-only count overrides never ship as player UI.
edit("r226Spawn:(kind)=>wildlifeLab()?wildlifeSetMode(kind,'spawn'):false,",
"""r226Spawn:(kind)=>wildlifeLab()?wildlifeSetMode(kind,'spawn'):false,
 r230PairMode:(kind,n)=>{if(!wildlifeLab()||!r230Secondary[kind]||![1,2].includes(n))return false;r230LabCount[kind]=n;return true;},
 r230PairDebug:()=>wildlifeLab()?Object.fromEntries(Object.keys(wildlifeModels).map(k=>{const a=wildlifeTestState(k),b=r230Secondary[k];const items=f=>f?(f.ducks||f.items||(f.item?[f.item]:[])):[];const pack=p=>({route:p.route,q:p.q,gap:p.r230Gap,pose:p.pose?{u:p.pose.u,v:p.pose.v,size:p.pose.size}:null});const primary=k==='duck'?items(a).filter(p=>!p.r230Follower):items(a),secondary=k==='duck'?items(a).filter(p=>p.r230Follower):items(b);return [k,{count:primary.length+secondary.length,primary:primary.map(pack),secondary:secondary.map(pack),choice:r230Choices[k]||null}]})):null,""")
p.write_text(s)
