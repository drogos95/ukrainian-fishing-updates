from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a,s.count(a));s=s.replace(a,b)
edit('angle+=swing;shiftX+=4*Math.sin(Math.PI*clamp01(e/1.68));shiftY-=3*Math.sin(Math.PI*clamp01(e/1.68));}', 'const side=castSide<0?-1:1,strength=.72+.28*Math.abs(castSide);angle+=side*strength*swing;shiftX+=side*strength*4*Math.sin(Math.PI*clamp01(e/1.68));shiftY-=3*Math.sin(Math.PI*clamp01(e/1.68));}')
edit('return {frame,CAST_MS,RET_MS,clear:()=>{cache=null},test:get};','''// Read the existing simulation payout curve without changing any physics frames.
function lineLength(nx,ny,elapsed){const f=get(nx,ny).retrieve,t=clamp(elapsed/RET_MS)*f[f.length-1].t;let lo=0,hi=f.length-1;while(lo+1<hi){const m=(lo+hi)>>1;if(f[m].t<=t)lo=m;else hi=m;}return mix(f[lo].L,f[hi].L,clamp((t-f[lo].t)/(f[hi].t-f[lo].t||1)));}
return {frame,CAST_MS,RET_MS,lineLength,clear:()=>{cache=null},test:get};''')
edit('return {begin,casting,finish,interrupt,retrieve,retrieveFrame,pose,camera,castFrame,state,lineSlack,retrieving:', '''// Reel rotation follows actual line take-up, and stops when the simulation stops shortening it.
function retrieveWind(now,dt){if(!retrieval||phase!=='idle'||retrieval.loc!==s.loc||retrieval.mode!==mode()||modal||document.hidden||magnetMode||dt<=0)return 0;const duration=retrieval.mode==='float'?FloatPhysicsV2.RET_MS:2100,elapsed=now-retrieval.start;if(elapsed<0||elapsed>duration)return 0;const before=Math.max(0,elapsed-dt*1000);if(retrieval.mode==='float'){const a=FloatPhysicsV2.lineLength(...retrieval.from,before),b=FloatPhysicsV2.lineLength(...retrieval.from,elapsed);return Math.max(0,a-b)*360/.80;}return (smooth(elapsed/duration)-smooth(before/duration))*1440;}
return {begin,casting,finish,interrupt,retrieve,retrieveFrame,retrieveWind,pose,camera,castFrame,state,lineSlack,retrieving:''')
edit("const winding=(phase==='fight'||phase==='spin')&&hold&&!modal&&!document.hidden;if(winding){Tackle3D.wind(dt,520+activeItem('reel')*65);reelAngle=(reelAngle+dt*(520+activeItem('reel')*65))%360;", "const held=(phase==='fight'||phase==='spin')&&hold&&!modal&&!document.hidden;const delta=held?dt*(520+activeItem('reel')*65):LabV7.retrieveWind(now,dt);const winding=delta>1e-6;if(winding){Tackle3D.wind(dt,delta/dt);reelAngle=(reelAngle+delta)%360;")
Path(sys.argv[2]).write_text(s)
