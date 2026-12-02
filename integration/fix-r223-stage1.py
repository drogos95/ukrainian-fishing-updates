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
# Cache the invariant phase offsets of the vegetation mesh and root anchoring
# factors. Dynamic wind and time still drive each vertex at the original speed.
edit("entries.push([type,q*plantDepth[depth],height]);weights+=q;",
     "entries.push([type,q*plantDepth[depth],height,height*height,-u*13.2+v*4,-u*20+v*12,-u*8.5+v*5,-u*19.8+v*14.2]);weights+=q;")
edit("g={u,v,edge,entries,weights};if(plantGeometry.size>=4096)plantGeometry.clear();plantGeometry.set(id,g);",
     "g={u,v,edge,entries,weights,gustOffset:-u*6.1+v*2.7+s.loc*.43};if(plantGeometry.size>=4096)plantGeometry.clear();plantGeometry.set(id,g);")
edit("const {u,v,edge,entries,weights}=g, strength=(.72+.22*(weather.cloud||0)+.30*(weather.rain||0))*weatherWindScale(weather),gust=plantSmooth(.5+.5*Math.sin(time*.55-u*6.1+v*2.7+s.loc*.43));let sum=0;",
     "const {edge,entries,weights,gustOffset}=g, strength=(.72+.22*(weather.cloud||0)+.30*(weather.rain||0))*weatherWindScale(weather),gust=plantSmooth(.5+.5*Math.sin(time*.55+gustOffset));let sum=0;")
edit("for(const [type,weight,height] of entries){let d;if(type==='reed')d=height*height*(.32+2.75*gust+.47*Math.sin(time*1.12-u*13.2+v*4));else if(type==='grass')d=height*(.25+1.45*gust+.38*Math.sin(time*2.25-u*20+v*12));else d=1.22*Math.sin(time*.83-u*8.5+v*5)+.65*Math.sin(time*2.9-u*19.8+v*14.2);sum+=weight*d;}",
     "for(const [type,weight,height,height2,reedPhase,grassPhase,leafSlow,leafFast] of entries){let d;if(type==='reed')d=height2*(.32+2.75*gust+.47*Math.sin(time*1.12+reedPhase));else if(type==='grass')d=height*(.25+1.45*gust+.38*Math.sin(time*2.25+grassPhase));else d=1.22*Math.sin(time*.83+leafSlow)+.65*Math.sin(time*2.9+leafFast);sum+=weight*d;}")
# Scene-specific raster budgets for the four measured expensive plant scenes.
# Keep all masks, native photographs and sprite resolutions untouched; high
# graphics mode retains the r222 mesh density. Auto mode still targets 60 FPS.
edit("const scale=Math.min(devicePixelRatio||1,1.25,Math.sqrt(420000/Math.max(1,rect.width*rect.height)))*Math.max(.82,qualityFactor);",
     "const dense=[0,5,6,7].includes(s.loc)&&graphicsMode()!=='high',budget=dense?300000:420000;const scale=Math.min(devicePixelRatio||1,1.25,Math.sqrt(budget/Math.max(1,rect.width*rect.height)))*Math.max(.82,qualityFactor);")
edit("const rows=Math.max(10,Math.ceil(h/(isLeaf?27:34))),cols=isLeaf?10:7;",
     "const dense=[0,5,6,7].includes(s.loc)&&graphicsMode()!=='high';const rows=Math.max(10,Math.ceil(h/(isLeaf?(dense?33:27):(dense?42:34)))),cols=isLeaf?(dense?8:10):(dense?6:7);")
# Lab-only introspection, no persistent state or public interface changes.
edit("return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,",
     "return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,projectionR223Audit:()=>wildlifeLab()?{samples:[-1,0,.1,.3,.6,.83,1,2,NaN,Infinity].map(projectSceneDepth),cacheSize:plantGeometry.size,cacheLimit:4096}:null,")
assert s.split('const WaterFX=')[0]==raw.decode().split('const WaterFX=')[0]
out.write_bytes(s.encode())
