"""r223 stage 1: shared projection guardrails and cached plant geometry.
Run against the exact r222 artifact; do not mutate gameplay or publish here.
"""
from pathlib import Path
import hashlib,sys
base,out=map(Path,sys.argv[1:3])
raw=base.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='27834ab36c0235b6a2907ea6bc1f4430efd3dd9ce91da783dccfe9b5329f9bbf'
s=raw.decode()
def edit(a,b):
    global s
    assert s.count(a)==1,(a[:120],s.count(a))
    s=s.replace(a,b,1)
# The same normalized projection governs all existing wildlife classes.
# Keep raw screen Y for airborne altitude; clamp only in the perspective model.
edit("function sceneDepth(v,r,sr){return (r.top+v*r.height-sr.top)/sr.height;}",
     "function sceneDepth(v,r,sr){const h=sr.height;return Number.isFinite(h)&&h>0?(r.top+v*r.height-sr.top)/h:0;}")
edit("function projectSceneDepth(depth){const z=Math.max(0,Math.min(1,depth));const distance=castDistance(.67,z);return {z,distance,scale:1/(1+.095*distance),layer:z<.30?0:z<.60?1:z<.83?2:3};}",
     """function projectSceneDepth(depth){const z=Number.isFinite(depth)?Math.max(0,Math.min(1,depth)):0;
 const d=castDistance(.67,z),distance=Number.isFinite(d)?Math.max(0,d):0;
 return {z,distance,scale:1/(1+.095*distance),layer:z<.30?0:z<.60?1:z<.83?2:3};}""")
# Scene-specific raster budgets for the four measured expensive plant scenes.
# Keep all masks, native photographs and sprite resolutions untouched; high
# graphics mode retains the r222 mesh density. Auto mode still targets 60 FPS.
edit("const scale=Math.min(devicePixelRatio||1,1.25,Math.sqrt(420000/Math.max(1,rect.width*rect.height)))*Math.max(.82,qualityFactor);",
     "const dense=[0,5,6,7].includes(s.loc)&&graphicsMode()!=='high',budget=dense?300000:420000;const scale=Math.min(devicePixelRatio||1,1.25,Math.sqrt(budget/Math.max(1,rect.width*rect.height)))*Math.max(.82,qualityFactor);")
edit("const rows=Math.max(10,Math.ceil(h/(isLeaf?27:34))),cols=isLeaf?10:7;",
     "const dense=[0,5,6,7].includes(s.loc)&&graphicsMode()!=='high';const rows=Math.max(10,Math.ceil(h/(isLeaf?(dense?33:27):(dense?42:34)))),cols=isLeaf?(dense?8:10):(dense?6:7);")
# Give wildlife first use of each display frame. Only defer expensive plant
# raster passes in Auto mode when the last measured cost exceeds the budget.
# The previous plant canvas remains visible; wind time is never slowed.
edit("let plantCost=0,plantFault=false;",
     "let plantCost=0,plantFault=false,plantPaintAt=-Infinity,plantPaintKey='',plantDeferred=0;")
edit("if(!ready||!maskKey)return;\\n  const start=performance.now(),time=t+(last?Math.min(.25,Math.max(0,(now-last)/1000)):0);",
     """if(!ready||!maskKey)return;
  const key=[s.loc,maskKey,W,H,mode,qualityFactor].join(':');
  const expensive=s.graphics==='auto'&&targetFPS()>=50&&plantCost>5.5;
  if(expensive&&key===plantPaintKey&&now-plantPaintAt<26){plantDeferred++;return;}
  plantPaintAt=now;plantPaintKey=key;
  const start=performance.now(),time=t+(last?Math.min(.25,Math.max(0,(now-last)/1000)):0);""")
# Both scheduler paths formerly painted foliage before wildlife.
assert s.count("renderPlants(now,mode);renderNature(now,mode);")==2
s=s.replace("renderPlants(now,mode);renderNature(now,mode);","renderNature(now,mode);renderPlants(now,mode);")
edit("plantPerformance:()=>({cost:plantCost,fault:plantFault,target:targetFPS()})",
     "plantPerformance:()=>({cost:plantCost,fault:plantFault,target:targetFPS(),deferred:plantDeferred})")
# Lab-only introspection, no persistent state or public interface changes.
edit("return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,",
     "return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,projectionR223Audit:()=>wildlifeLab()?{samples:[-1,0,.1,.3,.6,.83,1,2,NaN,Infinity].map(projectSceneDepth),cacheSize:plantGeometry.size,cacheLimit:4096}:null,")
assert s.split('const WaterFX=')[0]==raw.decode().split('const WaterFX=')[0]
out.write_bytes(s.encode())
