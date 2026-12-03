import hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]); raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='40dc83aeed6f193158ed40dff23db6aa77ca119109208903f044b8738957ab2a'
s=raw.decode()
def edit(a,b):
 global s
 assert s.count(a)==1,(a,s.count(a))
 s=s.replace(a,b,1)
# Keep native raster resolution. Avoid clearing/compositing the unchanged
# combined foliage surface on callbacks where neither layer is due.
edit("const expensive=s.graphics==='auto'&&targetFPS()>=50&&plantCost>5.5;", """const time=t+(last?Math.min(.25,Math.max(0,(now-last)/1000)):0);
  const due=1/targetFPS()-.002;
  if(key===plantPaintKey&&leafBase===baseKey&&grassBase===baseKey&&time-leafLast<due&&time-grassLast<due){plantDeferred++;return;}
  const expensive=s.graphics==='auto'&&targetFPS()>=50&&plantCost>5.5;""")
edit("const start=performance.now(),time=t+(last?Math.min(.25,Math.max(0,(now-last)/1000)):0);\n  try{foliageSizeFrame=null;clearFoliage();","const start=performance.now();\n  try{foliageSizeFrame=null;clearFoliage();")
# The tile masks are exact; limit clearing and masking to occupied bounds,
# without altering tile geometry or sampling.
edit("const plantTileCache=new WeakMap();","const plantTileCache=new WeakMap(),r243Bounds=new WeakMap();")
edit("plantTileCache.set(maskCanvas,{id,tiles});","""let x0=w,y0=h,x1=0,y1=0;
 for(let i=0;i<rows;i++)for(let j=0;j<cols;j++)if(tiles[i*cols+j]){
  x0=Math.min(x0,Math.round(j*w/cols));x1=Math.max(x1,Math.round((j+1)*w/cols));
  y0=Math.min(y0,Math.round(i*h/rows));y1=Math.max(y1,Math.round((i+1)*h/rows));
 }
 r243Bounds.set(tiles,x1>x0&&y1>y0?[x0,y0,x1-x0,y1-y0]:[0,0,0,0]);
 plantTileCache.set(maskCanvas,{id,tiles});""")
# Keep full clear for changed masks and reference renderer; reuse exact
# previous occupied rectangle when the same cached tile layout is used.
edit("const windPhoto=document.createElement('canvas');","const windPhoto=document.createElement('canvas'),r243PreviousTiles=new WeakMap();")
edit("c.clearRect(0,0,w,h);c.imageSmoothingEnabled=true;c.imageSmoothingQuality=graphicsMode()==='high'?'high':'low';","""const previous=r243PreviousTiles.get(c.canvas);
 if(tiles&&previous===tiles){const b=r243Bounds.get(tiles);c.clearRect(...b);}
 else c.clearRect(0,0,w,h);
 r243PreviousTiles.set(c.canvas,tiles);
 c.imageSmoothingEnabled=true;c.imageSmoothingQuality=graphicsMode()==='high'?'high':'low';""")
p.write_bytes(s.encode())
