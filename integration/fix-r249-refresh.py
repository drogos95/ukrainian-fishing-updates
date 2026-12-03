from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
# Keep legacy simulation and rig sampling targetFPS unchanged. Only visual
# effects use the independent display-paced mode (0 = no software cap).
edit("frameRate:Number(data.frameRate)===30?30:60","frameRate:Number(data.frameRate)===0?0:Number(data.frameRate)===30?30:60")
edit("function targetFPS(){return Number(s.frameRate)===30?30:60}","function targetFPS(){return Number(s.frameRate)===30?30:60}\nfunction visualFPS(){return Number(s.frameRate)===0?Infinity:targetFPS()}")
edit("if(n!==30&&n!==60)return;s.frameRate=n;","if(n!==0&&n!==30&&n!==60)return;s.frameRate=n;")
edit("[30,60].map(n=>b(n+' FPS',","[30,60,0].map(n=>b(n===0?'Максимум':n+' FPS',")
edit("targetFPS()===n?'primary':'')).join('')","Number(s.frameRate)===n?'primary':'')).join('')")
edit("const waterFPS=Math.min(targetFPS(),action?20:home?24:mode==='eco'?24:mode==='high'?48:40);","const unlimited=Number(s.frameRate)===0&&!home&&mode!=='eco';const waterFPS=unlimited?Infinity:Math.min(targetFPS(),action?20:home?24:mode==='eco'?24:mode==='high'?48:40);")
edit("const interval=1000/waterFPS;if(!waterDirty","const interval=unlimited?0:1000/waterFPS;if(!waterDirty")
edit("if(!nextFrame||wasPaused||now-nextFrame>interval*3)nextFrame=now+interval;else nextFrame+=interval*Math.max(1,Math.floor((now-nextFrame)/interval)+1);const dt=wasPaused?interval/1000:last?Math.min(.25,Math.max(0,(now-last)/1000)):interval/1000;","if(unlimited)nextFrame=0;else if(!nextFrame||wasPaused||now-nextFrame>interval*3)nextFrame=now+interval;else nextFrame+=interval*Math.max(1,Math.floor((now-nextFrame)/interval)+1);const dt=wasPaused?(unlimited?1/60:interval/1000):last?Math.min(.25,Math.max(0,(now-last)/1000)):(unlimited?1/60:interval/1000);")
# Do not force the dynamic resolution controller to chase infinity.
edit("const target=waterFPS;slowWindows=","const target=unlimited?Math.min(targetFPS(),mode==='high'?48:40):waterFPS;slowWindows=")
# Only animation sampling intervals change; no changes to gameplay clocks.
assert s.count("const hz=targetFPS();")==2
s=s.replace("const hz=targetFPS();","const hz=visualFPS();")
edit("const step=1/targetFPS(),dt=","const step=1/visualFPS(),dt=")
edit("const interval=rainRasterInterval(rasterMode,targetFPS());","const interval=rainRasterInterval(rasterMode,visualFPS());")
edit("const expensive=s.graphics==='auto'&&targetFPS()>=50&&plantCost>5.5;","const expensive=Number(s.frameRate)!==0&&s.graphics==='auto'&&targetFPS()>=50&&plantCost>5.5;")
p.write_text(s)
