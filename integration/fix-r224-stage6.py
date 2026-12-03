"""r224 stage 6: load-responsive drag, independent mute groups and bounded audio updates."""
import re,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
# Confirm the exact r223 physics state and its percentage scale from the source.
assert "let phase='idle',hold=false,tension=25,energy=100," in s
assert "tension=clamp(tension+dt*" in s
assert "if(tension>=98)over+=dt" in s
assert "tension>78" in s
name='tension'
scale=100
print('R224_LOAD_STATE',name,'verified 0-100 from r223 physics')
# Keep nature and effects independent; use only two bounded buses on the existing context.
edit('master:1};','master:.75};')
edit('function silence(){if(!ctx)return;for(const v of loops.values())stop(v);loops.clear();for(const v of voices)stop(v);voices.clear();}',
'''function silenceGroup(group){if(!ctx)return;for(const [name,v] of loops)if(v.group===group){stop(v);loops.delete(name)}for(const v of voices)if(v.group===group){stop(v);voices.delete(v)}}
 function silence(){silenceGroup('nature');silenceGroup('tackle');}''')
edit('return {unlock,setVolume,ambient,emit,silence,dispose,debug:', 'return {unlock,setVolume,ambient,emit,silence,silenceGroup,dispose,debug:')
edit('if(v===0)mute();','if(v===0)sound.silenceGroup(\'nature\');')
edit("function effectVolume(v){if(sound)sound.setVolume('tackle',v);}","function effectVolume(v){if(sound){sound.setVolume('tackle',v);if(v===0)sound.silenceGroup('tackle');}}")
# Avoid repeatedly resetting equal gain automation targets at the 90ms update interval.
edit('function smooth(param,v,secs=.08){const t=ctx.currentTime;param.cancelScheduledValues(t);param.setTargetAtTime(v,t,secs);}',
'''const targets=new WeakMap();
 function smooth(param,v,secs=.08){if(targets.has(param)&&Math.abs(targets.get(param)-v)<.002&&v!==0)return;if(targets.get(param)===v)return;targets.set(param,v);const t=ctx.currentTime;param.cancelScheduledValues(t);param.setTargetAtTime(v,t,secs);}''')
# One sustained mechanical drag layer, rather than generating nodes on every frame.
start=s.index('const LakeAudio=');end=s.index('function audioSettings()',start)
part=s[start:end]
def local(a,b):
 global part
 assert part.count(a)==1,(a[:120],part.count(a))
 part=part.replace(a,b,1)
local('let r224LegacyGate=null;', '''let r224LegacyGate=null,r224Drag=null,r224DragState={active:false,load:0,target:0};
 function r224InitDrag(){
  const rate=24000,frames=rate*2,b=ac.createBuffer(1,frames,rate),d=b.getChannelData(0);let prev=0;
  for(let i=0;i<frames;i++){const t=i/rate,w=Math.random()*2-1;prev=.84*prev+.16*w;const click=Math.exp(-((t*44)%1)*32),tooth=Math.exp(-((t*88)%1)*40),fade=Math.min(1,i/96,(frames-1-i)/96);d[i]=((w-prev)*(.08+.60*click+.16*tooth)+Math.sin(t*2*Math.PI*1120)*click*.15)*fade;}
  const node=ac.createBufferSource(),bp=filter('bandpass',2100,1.4),g=gain(fx);node.buffer=b;node.loop=true;node.connect(bp);bp.connect(g);node.start();return {node,bp,g};
 }
 function r224UpdateDrag(fishing){
  const raw=Number(LOAD_NAME),load=Math.max(0,Math.min(1,Number.isFinite(raw)?raw/LOAD_SCALE:0));
  const active=!!(fishing&&phase==='fight'&&energy>0&&load>=(r224DragState.active?.66:.78)&&vol('effectsVolume',.75)>0);
  const target=active?.06+.15*Math.min(1,(load-.66)/.34):0;
  if(active&&!r224Drag)r224Drag=r224InitDrag();
  if(r224Drag){ramp(r224Drag.g.gain,target,.04);ramp(r224Drag.bp.frequency,1700+load*1300,.08);ramp(r224Drag.node.playbackRate,.8+load*.8,.08);}
  r224DragState={active,load,target};
 }
 if(window.__fishingLabIsolated)globalThis.__r224DragProbe=(value)=>{LOAD_NAME=value*LOAD_SCALE;return LOAD_NAME;};
 '''.replace('LOAD_NAME',name).replace('LOAD_SCALE',str(scale)))
local("let mechanical=false;let rate=mechanical?17:11+activeItem('reel')*2;","r224UpdateDrag(fishing);let mechanical=false;let rate=mechanical?17:11+activeItem('reel')*2;")
local("wind?(mechanical?.035+.16*clicks:.085+.04*clicks):0","wind?(r224DragState.active?.04:.085+.04*clicks):0")
local("reel:reel?.g.gain.value,loc:previousLoc","reel:reel?.g.gain.value,drag:{...r224DragState,gain:r224Drag?.g.gain.value||0,buffer:r224Drag?.node.buffer.duration||0},loc:previousLoc")
s=s[:start]+part+s[end:]
p.write_text(s)
