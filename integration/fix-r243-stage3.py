"""Avoid redundant full-size raster work without changing animation cadence."""
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:100],s.count(a))
 s=s.replace(a,b,1)
# At identical raster dimensions the composed water base is also the exact
# photographic input for vegetation. Keep the original independent composition
# for other dimensions or smoothing modes.
edit(" const isLeaf=kind==='leaf',field=isLeaf?leafBend:depthPlantBend;", " const isLeaf=kind==='leaf',field=isLeaf?leafBend:depthPlantBend;")
# Avoid rebuilding the final foliage composite on an RAF where neither
# constituent animation is due. Invalidation and explicit draws remain intact.
edit("   const expensive=s.graphics==='auto'&&targetFPS()>=50&&plantCost>5.5;", """   const expensive=s.graphics==='auto'&&targetFPS()>=50&&plantCost>5.5;
   const r243Time=t+(last?Math.min(.25,Math.max(0,(now-last)/1000)):0),r243Step=1/targetFPS()-.002;
   if(key===plantPaintKey&&leafBase===baseKey&&grassBase===baseKey&&r243Time>=leafLast&&r243Time>=grassLast&&r243Time-leafLast<r243Step&&r243Time-grassLast<r243Step)return;""")
# Reuse same resolution photo directly, avoiding the full-size duplicate
# only in high mode (both contexts use high smoothing).
edit(" if(windPhotoKey!==key){"," const r243SharedPhoto=graphicsMode()==='high'&&w===W&&h===H&&!!baseKey;\n if(!r243SharedPhoto&&windPhotoKey!==key){")
edit("c.drawImage(windPhoto,px,y,pn-px,yn-y,x,y,xn-x,yn-y)","c.drawImage(r243SharedPhoto?base:windPhoto,px,y,pn-px,yn-y,x,y,xn-x,yn-y)")
p.write_text(s)
