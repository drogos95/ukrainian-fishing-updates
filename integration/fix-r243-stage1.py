"""r243 stage 1: retain exact high-DPI plant mesh and eliminate redundant geometry work."""
import hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]); raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()=="40dc83aeed6f193158ed40dff23db6aa77ca119109208903f044b8738957ab2a"
s=raw.decode()
def edit(a,b):
 global s
 assert s.count(a)==1,(a,s.count(a))
 s=s.replace(a,b,1)
# One geometry layout per location and raster; retain enough entries for
# the native 24-column edge mesh without clearing it mid-frame.
edit("if(plantGeometry.size>=4096)plantGeometry.clear();","if(plantGeometry.size>=16384)plantGeometry.clear();")
edit("cacheLimit:4096","cacheLimit:16384")
# Static per-layout native photo identity; avoid repeating the photo lookup
# for every vertex, while preserving invalidation on source change.
edit("let plantGeometryKey='',plantGeometry=new Map();","let plantGeometryKey='',plantGeometry=new Map(),plantNativeKey='',plantNativeValue=false;")
edit("if(!nativePlants())return foliageBend(x,y,time,weather);","const source=images[0];if(plantNativeKey!==source){plantNativeKey=source;plantNativeValue=nativePlants()}if(!plantNativeValue)return foliageBend(x,y,time,weather);")
# Compute row-invariant harmonics once per vertex rather than per region.
edit("let sum=0;\n for(const [type,weight,height] of entries){let d;if(type==='reed')d=height*height*(.32+2.75*gust+.47*Math.sin(time*1.12-u*13.2+v*4));else if(type==='grass')d=height*(.25+1.45*gust+.38*Math.sin(time*2.25-u*20+v*12));else d=1.22*Math.sin(time*.83-u*8.5+v*5)+.65*Math.sin(time*2.9-u*19.8+v*14.2);","let sum=0,reed,grass,leaf;\n for(const [type,weight,height] of entries){let d;if(type==='reed')d=height*height*(reed??=(.32+2.75*gust+.47*Math.sin(time*1.12-u*13.2+v*4)));else if(type==='grass')d=height*(grass??=(.25+1.45*gust+.38*Math.sin(time*2.25-u*20+v*12)));else d=(leaf??=(1.22*Math.sin(time*.83-u*8.5+v*5)+.65*Math.sin(time*2.9-u*19.8+v*14.2)));")
p.write_bytes(s.encode())
