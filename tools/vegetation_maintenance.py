"""Skip invisible vegetation tiles, avoid intermediate frame copies; preserve pixel output."""
from ros_night_masks import source_value

HELPER=r"""
// Maintenance v6: only draw tiles that can survive the exact plant mask.
// The cache is bounded to one layout per layer, and has no per-frame readback.
const plantTileCache=new WeakMap();
let plantWork={leaf:{drawn:0,total:0},grass:{drawn:0,total:0}};
function plantTiles(maskCanvas,key,w,h,rows,cols){
 const id=[key,w,h,rows,cols].join(':');
 const cached=plantTileCache.get(maskCanvas);
 if(cached?.id===id)return cached.tiles;
 const mw=maskCanvas.width,mh=maskCanvas.height;
 const data=maskCanvas.getContext('2d').getImageData(0,0,mw,mh).data;
 const tiles=new Uint8Array(rows*cols);
 for(let i=0;i<rows;i++){
  const y=Math.round(i*h/rows),yn=Math.round((i+1)*h/rows);
  const top=Math.max(0,Math.floor(y*mh/h)-1),bottom=Math.min(mh,Math.ceil(yn*mh/h)+1);
  for(let j=0;j<cols;j++){
   const x=Math.round(j*w/cols),xn=Math.round((j+1)*w/cols);
   const left=Math.max(0,Math.floor(x*mw/w)-1),right=Math.min(mw,Math.ceil(xn*mw/w)+1);
   scan:for(let yy=top;yy<bottom;yy++)for(let xx=left;xx<right;xx++){
    if(data[(yy*mw+xx)*4+3]){tiles[i*cols+j]=1;break scan;}
   }
  }
 }
 plantTileCache.set(maskCanvas,{id,tiles});
 return tiles;
}
"""
def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('maintenance anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    edit("const windPhoto=document.createElement('canvas'),windFrame=document.createElement('canvas'),leafWindFrame=document.createElement('canvas');\nlet windPhotoKey='',windFrameKey='',leafWindFrameKey='';",
         "const windPhoto=document.createElement('canvas');\nlet windPhotoKey='';\n"+HELPER)
    edit("function renderSeamlessFoliage(c,weather,time=t,kind='grass'){",
         "function renderSeamlessFoliage(c,weather,time=t,kind='grass',fullReference=false){")
    edit("pc.globalAlpha=1;windPhotoKey=key;windFrameKey='';leafWindFrameKey='';","pc.globalAlpha=1;windPhotoKey=key;")
    a=s.index(" // Reuse one deformed frame for the two plant masks.")
    b=s.index("\nfunction drawFoliageLayer(",a)
    s=s[:a]+r"""
 const isLeaf=kind==='leaf',field=isLeaf?leafBend:depthPlantBend;
 const rows=Math.max(12,Math.ceil(h/(isLeaf?15:20))),cols=isLeaf?14:9;
 const tiles=fullReference?null:plantTiles(isLeaf?leafMaskCanvas:grassMask,isLeaf?leafLayout:grassKey,w,h,rows,cols);
 c.setTransform(1,0,0,1,0,0);c.globalCompositeOperation='source-over';c.globalAlpha=1;
 c.clearRect(0,0,w,h);c.imageSmoothingEnabled=true;c.imageSmoothingQuality='high';
 let drawn=0;
 for(let i=0;i<rows;i++){
  const y=Math.round(i*h/rows),yn=Math.round((i+1)*h/rows),v=(y+yn)*.5/h;
  let x=0,px=0;
  for(let j=1;j<=cols;j++){
   const xn=Math.round(j*w/cols);
   // The same mapping and shared boundaries as the full renderer.
   // Skip the field evaluation too if neither neighbor is visible.
   if(tiles&&!tiles[i*cols+j-1]){
    x=xn;px=NaN;continue;
   }
   if(!Number.isFinite(px))px=Math.max(0,Math.min(w,x-field(x/w,v,time,weather)*sx));
   const pn=Math.max(0,Math.min(w,xn-field(xn/w,v,time,weather)*sx));
   if(xn>x&&pn>px){c.drawImage(windPhoto,px,y,pn-px,yn-y,x,y,xn-x,yn-y);drawn++}
   x=xn;px=pn;
  }
 }
 if(!fullReference)plantWork[kind]={drawn,total:rows*cols};
}
"""+s[b:]
    # Mask canvases may be regenerated at the same size/key after recovery.
    edit("c.putImageData(softened,0,0);\n  const data=softened.data;",
         "c.putImageData(softened,0,0);plantTileCache.delete(leafMaskCanvas);\n  const data=softened.data;")
    edit("g.putImageData(featherPlantMask(maskData),0,0);",
         "g.putImageData(featherPlantMask(maskData),0,0);plantTileCache.delete(grassMask);")
    # Clear diagnostic counts when scene is replaced, not the persistent game.
    edit("grassFailed=false;plantReview={location:-1",
         "grassFailed=false;plantWork={leaf:{drawn:0,total:0},grass:{drawn:0,total:0}};plantReview={location:-1")
    edit("plantReview:()=>", "plantWork:()=>({leaf:{...plantWork.leaf},grass:{...plantWork.grass}}),plantReview:()=>")
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('MAINTENANCE_V6_ORIGINALS_UNCHANGED',before)
    from maximum_weather import patch as weather_patch
    return weather_patch(s)
