from pathlib import Path
import sys,hashlib
p,out=map(Path,sys.argv[1:3])
raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='728d74c48308050b31a78ec4c06a8b7e8f76742a0017309dc108285e4d358d54'
s=raw.decode()
def replace(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b)
# Render nature independently of the adaptive water cadence. Keep all simulation
# math, habitat rules, anchors, and collision checks from the verified r214.
replace("const a=Math.max(1,Math.round(W*.5)),b=Math.max(1,Math.round(H*.5));\n  natureCanvas.width=skyMask.width=a;natureCanvas.height=skyMask.height=b;",
"""const rect=natureCanvas.getBoundingClientRect(),cw=rect.width||W/Math.max(.1,ratio),ch=rect.height||H/Math.max(.1,ratio);
  const dpr=Math.min(Math.max(1,devicePixelRatio||1),1.5,Math.sqrt(850000/Math.max(1,cw*ch)));
  const a=Math.max(1,Math.round(cw*dpr)),b=Math.max(1,Math.round(ch*dpr));
  natureCanvas.width=skyMask.width=a;natureCanvas.height=skyMask.height=b;
  natureCtx.imageSmoothingEnabled=true;natureCtx.imageSmoothingQuality='high';""")
replace("nc=c.getContext('2d');nc.setTransform(1,0,0,1,0,0);", "nc=c.getContext('2d');nc.imageSmoothingEnabled=true;nc.imageSmoothingQuality='high';nc.setTransform(1,0,0,1,0,0);")
replace("const step=mode==='eco'?1/10:1/16,dt=Math.min(.3,Math.max(0,time-natureLast));\n  if(!force&&time-natureLast<step)return;",
"""const step=1/targetFPS(),dt=Math.min(.3,Math.max(0,time-natureLast));
  if(!force&&time-natureLast<step-.002)return;
  natureFrameCount++;""")
replace("const blend=1-Math.exp(-Math.max(.06,dt)*1.2);","const blend=1-Math.exp(-dt*1.2);")
replace("drawGrass(weather,mode);natureDraw(weather,mode)}","drawGrass(weather,mode)}")
replace(" let nextFrame=0,windowStart=0,", """ let natureFrameCount=0,natureCost=0,natureFault=false;
 function renderNature(now,mode){
  if(!ready||!maskKey)return;
  const time=t+(last?Math.min(.25,Math.max(0,(now-last)/1000)):0),start=performance.now(),count=natureFrameCount;
  try{natureDraw(weatherState().w,mode,time)}catch(err){if(!natureFault){natureFault=true;console.warn('Nature rendering recovery',err)}}
  if(natureFrameCount!==count)natureCost=natureCost*.9+(performance.now()-start)*.1;
 }
 let nextFrame=0,windowStart=0,""")
replace("if(!waterDirty&&!wasPaused&&nextFrame&&now+2.5<nextFrame)return;", "if(!waterDirty&&!wasPaused&&nextFrame&&now+2.5<nextFrame){renderNature(now,mode);return;}")
replace("drawCost=drawCost*.9+(performance.now()-start)*.1;","drawCost=drawCost*.9+(performance.now()-start)*.1;renderNature(now,mode);")
replace("return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,", "return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,naturePerformance:()=>({frames:natureFrameCount,cost:natureCost,target:targetFPS(),width:natureCanvas.width,height:natureCanvas.height,cssWidth:natureCanvas.getBoundingClientRect().width,cssHeight:natureCanvas.getBoundingClientRect().height,fault:natureFault}),")
# Preserve the entire fishing engine preceding WaterFX and all existing sprites.
assert s[:s.index('const WaterFX=')]==raw.decode()[:raw.decode().index('const WaterFX=')]
out.write_bytes(s.encode())
