"""Spatial wind gusts, not a rigid back-and-forth photo transform."""
from ros_night_masks import source_value

WIND=r"""
// Living wind v4. Gusts propagate in one direction across the vegetation.
// The texture bends locally, with a stationary root and fixed image edges.
// Wind is always a bend in the same direction, then a slow elastic recovery.
function foliageBend(x,y,time,weather){
 const u=Math.max(0,Math.min(1,x)),v=Math.max(0,Math.min(1,y));
 const q=time*.44-u*4.8+s.loc*.37+v*.9;
 const wave=.5+.5*Math.sin(q),gust=wave*wave*(3-2*wave);
 const secondary=.5+.5*Math.sin(time*.83-u*8.2+v*2.1+s.loc*.61);
 const slow=.5+.5*Math.sin(time*.17-u*2.7+s.loc*.29);
 const strength=.62+.23*(weather.cloud||0)+.26*(weather.rain||0);
 const edge=Math.min(1,u*10,(1-u)*10);
 const root=(1-v)*(1-v);
 const tips=.23+.77*root;
 // At the bottom the roots are stationary. No whole-picture movement.
 // Local canopy flutter, phased by position, fades out above the grass roots.
 const canopyQ=Math.max(0,Math.min(1,(.78-v)/.32)),canopy=canopyQ*canopyQ*(3-2*canopyQ);
 const flutter=.5+.5*Math.sin(time*1.32-u*11.7+v*7.1+s.loc*.91);
 return ratio*strength*edge*(1-v)*(tips*(.25+2.0*gust+.64*secondary+.42*slow)+canopy*(.25+1.65*flutter));
}
const windPhoto=document.createElement('canvas'),windFrame=document.createElement('canvas');
let windPhotoKey='',windFrameKey='';
function renderSeamlessFoliage(c,weather,time=t){
 const [w,h]=foliageSize(),sx=w/Math.max(1,W);
 if(c.canvas.width!==w)c.canvas.width=w;
 if(c.canvas.height!==h)c.canvas.height=h;
 const key=[s.loc,baseKey,w,h].join(':');
 if(windPhotoKey!==key){
  windPhoto.width=w;windPhoto.height=h;
  const pc=windPhoto.getContext('2d');pc.imageSmoothingEnabled=true;pc.imageSmoothingQuality='high';
  const cover=im=>{
   const k=Math.max(w/im.naturalWidth,h/im.naturalHeight),dw=im.naturalWidth*k,dh=im.naturalHeight*k;
   pc.drawImage(im,(w-dw)/2,(h-dh)/2,dw,dh);
  };
  pc.globalAlpha=1;cover(images[0]);
  if(images.length>1&&lightQuant){
   let cumulative=Math.max(0,lightQuant[0]);
   for(let j=1;j<images.length;j++){
    cumulative+=lightQuant[j]||0;
    if(lightQuant[j]>0){pc.globalAlpha=lightQuant[j]/Math.max(.001,cumulative);cover(images[j]);}
   }
  }
  pc.globalAlpha=1;windPhotoKey=key;windFrameKey='';
 }
 // Reuse one deformed frame for the two plant masks. Shared monotonic
 // source boundaries and tiny row-to-row displacement changes prevent gaps.
 const frameKey=[key,time,weather.cloud||0,weather.rain||0].join(':');
 if(windFrameKey!==frameKey){
  if(windFrame.width!==w)windFrame.width=w;if(windFrame.height!==h)windFrame.height=h;
  const wc=windFrame.getContext('2d');wc.setTransform(1,0,0,1,0,0);
  wc.imageSmoothingEnabled=true;wc.imageSmoothingQuality='high';
  const rows=Math.max(12,Math.ceil(h/20)),cols=9;
  for(let i=0;i<rows;i++){
   const y=Math.round(i*h/rows),yn=Math.round((i+1)*h/rows),v=(y+yn)*.5/h;
   const edge=x=>Math.max(0,Math.min(w,x-foliageBend(x/w,v,time,weather)*sx));
   let x=0,px=edge(0);
   for(let j=1;j<=cols;j++){
    const xn=Math.round(j*w/cols),pn=edge(xn);
    if(xn>x&&pn>px)wc.drawImage(windPhoto,px,y,pn-px,yn-y,x,y,xn-x,yn-y);
    x=xn;px=pn;
   }
  }
  windFrameKey=frameKey;
 }
 c.setTransform(1,0,0,1,0,0);c.clearRect(0,0,w,h);c.globalAlpha=1;
 c.drawImage(windFrame,0,0);
}
"""

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks')}
    a=s.index('function renderSeamlessFoliage(')
    b=s.index('function drawFoliageLayer(',a)
    s=s[:a]+WIND+s[b:]
    a=s.index('function foliageTransform(')
    b=s.index('// Sharp foliage v3:',a)
    s=s[:a]+s[b:]
    old='foliageTransformAt:(time,w)=>foliageTransform(time,w),'
    assert s.count(old)==1
    s=s.replace(old,'foliageBendAt:(x,y,time,w)=>foliageBend(x,y,time,w),',1)
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('LIVING_WIND_V4_ORIGINALS_UNCHANGED',before)
    return s
