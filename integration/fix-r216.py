from pathlib import Path
import sys,hashlib
p,out=map(Path,sys.argv[1:3])
raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='ae18ace0d70e49acd60a881c81d56c6c6e8317c8b1b24c7ff684b2b43d7bdb6a'
s=raw.decode()
def replace(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b)
# Only admit routes that pass through the water to the opposite screen edge.
replace('Only enter where water actually touches a screen edge. Prefer through passages, otherwise return to the entry edge.',
        'Only admit continuous water passages between screen edges; never turn a duck around.')
replace('if(length<.12)continue;const route=wildlifeBand',
        'if(length<.12||length<span-.0001)continue;const route=wildlifeBand')
# Keep the original perspective, bobbing, reflections and geometry. A scared duck
# continues along the same route, with a latched escape speed until it is offscreen.
replace('turn:0,turnFrom:dir,done:false','escaping:false,done:false')
start=s.index('  const turn=()=>{d.turn=.85;')
end=s.index('  const width=size(d.v,d.u)',start)
s=s[:start]+"""  if(active&&dist(d.u,d.v,tx,ty)<.12)d.alarm=Math.max(d.alarm,1.7);
  if(d.alarm>0)d.escaping=true;
  if(d.escaping)d.rest=0;
  else{d.rest=Math.max(0,d.rest-dt);if(d.age>=d.restAt){d.rest=.65+Math.random()*1.6;d.restAt=d.age+7+Math.random()*15;}}
  const speed=duckForwardSpeed(d),q=d.q+speed*dt,[u,v]=position(q),outside=q<0||q>span;
  // A cast can accelerate the animal, never reverse its heading. The admitted
  // path is water-safe; if a live mask changes, do not swim onto dry land.
  if(outside||safe(u,v)){d.q=q;d.u=u;d.v=v;}
"""+s[end:]
replace('function wildlifeDraw(weather,mode,time,a,b,dark){',"""function duckForwardSpeed(d){return d.speed*(1+.09*Math.sin(d.age*2.1))*(d.escaping?1.85:d.rest>0?.10:.70);}
function wildlifeDraw(weather,mode,time,a,b,dark){""")
replace("(d.dir===d.entryDir&&d.through&&d.q>span+d.pad)||(d.dir!==d.entryDir&&d.q< -d.pad)","d.q>span+d.pad")
replace('distance(d.u,d.v),width,d.turn);','distance(d.u,d.v),width,0);')
replace('nc.scale(d.turn>0?d.turnFrom*Math.cos(Math.PI*(1-d.turn/.85)):d.dir,1);','nc.scale(d.dir,1);')
replace('alpha*(d.turn>0?.07:.23)','alpha*.23')
replace('p.duck.alarm=2.8;p.duck.away=[u,v];','p.duck.alarm=2.8;p.duck.escaping=true;')
replace('dir:p.duck.dir,alarm:p.duck.alarm','dir:p.duck.dir,escaping:p.duck.escaping,alarm:p.duck.alarm')
replace('return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,','''return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,duckEscapeAudit:()=>{if(!wildlifeLab())return null;return [-1,1].map(dir=>{const d={dir,age:0,speed:.03,rest:0,escaping:false};const normal=duckForwardSpeed(d);d.escaping=true;const escape=duckForwardSpeed(d);let q=0;for(let i=0;i<180;i++){d.age+=1/60;q+=duckForwardSpeed(d)/60;}return {dir,normal,escape,q};});},''')
assert s[:s.index('const WaterFX=')]==raw.decode()[:raw.decode().index('const WaterFX=')]
block=s[s.index('function wildlifeDraw(weather'):s.index('function wildlifeCastBlocked')]
assert 'd.dir=-d.dir' not in block and 'd.turn' not in block and 'nc.scale(d.dir,1)' in block
out.write_bytes(s.encode())
