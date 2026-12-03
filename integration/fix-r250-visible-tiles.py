from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
edit("plantTileCache.set(maskCanvas,{id,tiles});","""const visible=Array.from({length:rows},()=>[]);
 for(let i=0;i<rows;i++)for(let j=1;j<=cols;j++)if(tiles[i*cols+j-1])visible[i].push(j);
 r250VisibleTiles.set(tiles,visible);
 plantTileCache.set(maskCanvas,{id,tiles});""")
edit("function plantTiles(maskCanvas,key,w,h,rows,cols){","const r250VisibleTiles=new WeakMap();\nfunction plantTiles(maskCanvas,key,w,h,rows,cols){")
edit("let drawn=0;\n for(let i=0;i<rows;i++){\n  const y=Math.round(i*h/rows),yn=Math.round((i+1)*h/rows),v=(y+yn)*.5/h;\n  let x=0,px=0;\n  for(let j=1;j<=cols;j++){","""let drawn=0;
 const visible=tiles?r250VisibleTiles.get(tiles):null;
 for(let i=0;i<rows;i++){
  const y=Math.round(i*h/rows),yn=Math.round((i+1)*h/rows),v=(y+yn)*.5/h;
  let x=0,px=0,previous=0;
  const active=visible?visible[i]:null;
  for(let k=0;k<(active?active.length:cols);k++){
   const j=active?active[k]:k+1;
   if(j!==previous+1){x=Math.round((j-1)*w/cols);px=NaN}
   previous=j;""")
# Existing tile check remains as a defensive fallback. Source coordinates and
# compositing are untouched; no pixels are dropped beyond the original mask.
p.write_text(s)
