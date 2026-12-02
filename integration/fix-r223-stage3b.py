"""r223 stage 3b: restrained, local plant motion adjustments."""
from pathlib import Path
import sys
base,out=map(Path,sys.argv[1:3])
raw=base.read_bytes()
s=raw.decode()
def edit(a,b):
    global s
    assert s.count(a)==1,(a[:100],s.count(a))
    s=s.replace(a,b,1)
# Keep the original wind phase, mask, depth and anchored roots. Increase only
# the displacement of the affected plant classes, not the complete photograph.
edit("function depthPlantBend(x,y,time,weather){",
     "function depthPlantBend(x,y,time,weather,reference=false){")
edit("sum+=weight*d;}",
     """const gain=reference?1:s.loc===2?(type==='grass'?1.28:type==='reed'?1.12:1):(s.loc===9||s.loc===18)&&type==='leaf'?1.25:1;sum+=weight*d*gain;}""")
# Odessa's reviewed canopy occupies a very narrow strip at the left edge.
# The coarse grid can sample only the pinned edge and a point outside the
# canopy, leaving the visible texture static. Refine sampling only there.
# Keep the same displacement, original mask, and wind timing. Invisible
# tiles are still skipped by the existing plantTiles cache.
edit("const dense=[0,5,6,7].includes(s.loc)&&graphicsMode()!=='high';const rows=Math.max(10,Math.ceil(h/(isLeaf?(dense?33:27):(dense?42:34)))),cols=isLeaf?(dense?8:10):(dense?6:7);",
     "const dense=[0,5,6,7].includes(s.loc)&&graphicsMode()!=='high',sparseEdge=s.loc===18&&nativePlants();const rows=Math.max(10,Math.ceil(h/(sparseEdge?18:isLeaf?(dense?33:27):(dense?42:34)))),cols=sparseEdge?24:isLeaf?(dense?8:10):(dense?6:7);")
# Lab-only paired comparison of old and new displacement at identical time,
# viewport, weather and geometry. No effect on production rendering.
edit("plantDepthBendAt:(x,y,time,w)=>depthPlantBend(x,y,time,w),",
     """plantDepthBendAt:(x,y,time,w)=>depthPlantBend(x,y,time,w),
plantMotionR223Audit:()=>{if(!wildlifeLab())return null;const weather={clear:1,cloud:0,rain:0,fog:0},regions=plantRegions[s.loc]||[],rows=[];
 for(const z of regions){const [type,depth,l,t,r,b]=z;let before=0,after=0,points=0;
  for(let iy=1;iy<30;iy++)for(let ix=1;ix<30;ix++){const x=ix/30,y=iy/30,[u,v]=plantUV(x,y);
   if(u<l||u>r||v<t||v>b)continue;if(regions.some(other=>other!==z&&plantRegionWeight(other,u,v,.035)>0))continue;
   points++;for(const time of [0,1,2,3,4,5,6,7,8]){before=Math.max(before,Math.abs(depthPlantBend(x,y,time,weather,true)));after=Math.max(after,Math.abs(depthPlantBend(x,y,time,weather)));}}
  rows.push({type,depth,points,before,after});}
 return rows;},""")
assert s.split('const WaterFX=')[0]==raw.decode().split('const WaterFX=')[0]
out.write_bytes(s.encode())
