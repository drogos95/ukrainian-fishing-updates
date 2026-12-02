from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:140],s.count(a));s=s.replace(a,b)
# Distance measured in the same world space as V2's cast target.
edit('function get(nx,ny){const key=nx.toFixed(5)', '''function castTarget(nx,ny){const d=clamp(1.58*1.52/Math.max(.08,ny-.34),7.2,17);return V(clamp((nx-.5)*d/.84,-7,7),d-2.15,.015);}
function swingGain(nx,ny){const target=castTarget(nx,ny);return .48+.52*S((Math.hypot(target.x-GRIP.x,target.y-GRIP.y)-4.4)/10.2);}
function get(nx,ny){const key=nx.toFixed(5)''')
edit('const d=clamp(1.58*1.52/Math.max(.08,ny-.34),7.2,17),target=V(clamp((nx-.5)*d/.84,-7,7),d-2.15,.015);const run=build(target);if(nx>=.5){const right=build(target,true,true),original=run.cast,end=right.cast[right.cast.length-1].t,oldEnd=original[original.length-1].t;', 'const target=castTarget(nx,ny),gain=swingGain(nx,ny),run=build(target);if(nx>=.5||gain<.999999){const right=build(target,nx>=.5,true,gain),original=run.cast,end=right.cast[right.cast.length-1].t,oldEnd=original[original.length-1].t;')
edit('const rodAt=(t,aim,ret=0,mirror=false)=>{if(mirror)aim=-.44-aim;let yaw=-.22,pitch=.31,bend=0;', 'const rodAt=(t,aim,ret=0,mirror=false,gain=1)=>{if(mirror)aim=-.44-aim;const back=mix(-.22,.65,gain);let yaw=-.22,pitch=.31,bend=0;')
edit('yaw=mix(-.22,.65,S(t/.48));pitch=mix(.31,.46,S(t/.48));bend=.06*S(t/.48)', 'yaw=mix(-.22,back,S(t/.48));pitch=mix(.31,mix(.31,.46,gain),S(t/.48));bend=.06*gain*S(t/.48)')
edit('yaw=mix(.65,aim,u);pitch=mix(.46,.39,u);bend=.21*Math.sin(Math.PI*u)', 'yaw=mix(back,aim,u);pitch=mix(mix(.31,.46,gain),mix(.31,.39,gain),u);bend=.21*gain*Math.sin(Math.PI*u)')
edit('pitch=mix(.39,.31,u);bend=.045*Math.exp', 'pitch=mix(mix(.31,.39,gain),.31,u);bend=.045*gain*Math.exp')
edit('function build(target,mirror=false,castOnly=false){let rod=rodAt(0,0,0,mirror),','function build(target,mirror=false,castOnly=false,gain=1){let rod=rodAt(0,0,0,mirror,gain),')
assert s.count('rod=rodAt(at,aim,0,mirror);')==3
s=s.replace('rod=rodAt(at,aim,0,mirror);','rod=rodAt(at,aim,0,mirror,gain);')
edit('return {frame,CAST_MS,RET_MS,lineLength,clear:', 'return {frame,CAST_MS,RET_MS,lineLength,swingGain,clear:')
edit('rangeGain=.55+.60*smooth(clamp01((castDistance(...target)-4)/25)),gain=(reduced?.70:1)*(.86+.14*Math.abs(castSide))*rangeGain;/* r192:', 'gain=(reduced?.70:1)*(.86+.14*Math.abs(castSide))*FloatPhysicsV2.swingGain(...target);/* r192:')
Path(sys.argv[2]).write_text(s)
