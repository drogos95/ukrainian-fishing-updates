"""Reduce render work without reducing weather density, water or plant fidelity."""
from ros_night_masks import source_value

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks','photoSkyMattes')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('deep performance anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    edit("let maskKey='',maskBounds=null,maskPolyRef=null;",
         """let maskKey='',maskBounds=null,maskPolyRef=null;
let maskRevision=0,maskReadRevision=-1,maskReadPixels=null;
function weatherMaskPixels(){
 if(maskReadRevision!==maskRevision||!maskReadPixels){maskReadPixels=mc.getImageData(0,0,W,H).data;maskReadRevision=maskRevision}
 return maskReadPixels;
}
let riverSpanKey='',riverSpans=[],riverFullReference=false,riverTileWork={drawn:0,total:0};
function riverVisibleSpans(key,rows){
 const id=maskRevision+':'+key;
 if(riverSpanKey===id)return riverSpans;
 riverSpanKey=id;riverSpans=[];
 const pixels=weatherMaskPixels();
 for(const [y,h] of rows){
  let left=W,right=0;
  for(let yy=y;yy<y+h;yy++){
   const off=yy*W*4+3;
   // Search only outside the accumulated bounds; retain every nonzero
   // antialias pixel, including low-alpha edges.
   for(let x=0;x<left;x++)if(pixels[off+x*4]){left=x;break}
   for(let x=W-1;x>=right;x--)if(pixels[off+x*4]){right=x+1;break}
  }
  riverSpans.push([left,right]);
 }
 return riverSpans;
}""")
    edit("maskKey=key;maskPolyRef=activePoly;mc.clearRect(0,0,W,H);","maskKey=key;maskPolyRef=activePoly;maskRevision++;maskReadPixels=null;mc.clearRect(0,0,W,H);")
    edit("function drawRiverStrip(y,h,parent,strength){","function drawRiverStrip(y,h,parent,strength,span){")
    edit("""  let x=0,phase=offset,sx=Math.max(0,Math.min(W,-amp*(.77*Math.sin(phase)+.23*Math.sin(phase*2+.7))));
  for(let j=1;j<=count;j++){""","""  riverTileWork.total+=count;
  let first=0,last=count;
  if(!riverFullReference&&span){
   if(span[0]>=span[1])return;
   while(first<count&&riverColumns[first+1]<=span[0])first++;
   while(last>first&&riverColumns[last-1]>=span[1])last--;
  }
  let x=riverColumns[first],phase=x*f+offset,sx=Math.max(0,Math.min(W,x-amp*(.77*Math.sin(phase)+.23*Math.sin(phase*2+.7))));
  for(let j=first+1;j<=last;j++){""")
    edit("if(next>x&&sn>sx)ctx.drawImage(base,sx,y,sn-sx,h,x,y,next-x,h);","if(next>x&&sn>sx){ctx.drawImage(base,sx,y,sn-sx,h,x,y,next-x,h);riverTileWork.drawn++}")
    edit("for(const [y,h] of rows)drawRiverStrip(y,h,parent,intensity);",
         "const spans=riverVisibleSpans(key,rows);riverTileWork={drawn:0,total:0};for(let j=0;j<rows.length;j++){const [y,h]=rows[j];drawRiverStrip(y,h,parent,intensity,spans[j])}")
    # Reuse the existing water mask readback in both weather layouts.
    edit("const wet=mc.getImageData(0,0,W,H).data;","const wet=weatherMaskPixels();")
    edit("water=mc.getImageData(0,0,W,H).data;\n const result=wetSurfaceCtx.createImageData", "water=weatherMaskPixels();\n const result=wetSurfaceCtx.createImageData")
    edit("const key=[maskKey,sourceKey,W,H].join(':');","const key=[maskRevision,maskKey,sourceKey,W,H].join(':');")
    # Avoid resetting a 1px canvas on every dry frame.
    edit("else if(wetSurfaceKey!==natureKey){wetSurface.width=wetSurface.height=1;wetSurfaceKey='';wetSurfaceCount=0;}",
         "else if(wetSurfaceKey!==natureKey){if(wetSurface.width!==1)wetSurface.width=1;if(wetSurface.height!==1)wetSurface.height=1;wetSurfaceKey='';wetSurfaceCount=0;wetSurfaceKind=[0,0,0];}")
    # Hoist repeated per-pixel calculations, preserving operation order.
    edit("const protect=new Uint8Array(a*b);","const protect=new Uint8Array(a*b),wetX=Array.from({length:a},(_,x)=>x/a),stripeX=Array.from({length:a},(_,x)=>Math.pow(.5+.5*Math.sin(x*.83+Math.sin(x*.12+s.loc)*3),9)),waveY=Array.from({length:b},(_,y)=>Math.sin(y/b*18+s.loc));")
    edit("const u=x/a,yy=y/b;\n  const patch=clamp01(.50+.25*Math.sin(u*37+Math.sin(yy*18+s.loc))+.20*Math.sin(yy*31+u*13));\n  const stripe=solid?Math.pow(.5+.5*Math.sin(x*.83+Math.sin(x*.12+s.loc)*3),9)*(.3+.7*Math.sin(y*.045+x*.08)**2):0;",
         "const u=wetX[x],yy=y/b;\n  const patch=clamp01(.50+.25*Math.sin(u*37+waveY[y])+.20*Math.sin(yy*31+u*13));\n  const stripe=solid?stripeX[x]*(.3+.7*Math.sin(y*.045+x*.08)**2):0;")
    # A shared rotation matrix replaces save/translate/rotate/restore for
    # every single drop. Keep the same order, sprite, alpha and trajectory.
    edit("const wind=rainWindMotion(t,s.loc);","const wind=rainWindMotion(t,s.loc),rainCos=Math.cos(wind.angle),rainSin=Math.sin(wind.angle);")
    edit("""   rc.save();rc.translate(x,y);rc.rotate(wind.angle);
   rc.drawImage(rainSprites[j],-ww/2,-length,ww,length);rc.restore();
   counts[j]++;""","""   const pad=length+ww;
   if(x+pad>=0&&x-pad<=W&&y+pad>=0&&y-pad<=H){
    rc.setTransform(rainCos,rainSin,-rainSin,rainCos,x,y);
    rc.drawImage(rainSprites[j],-ww/2,-length,ww,length);
   }
   counts[j]++;""")
    # Cache scene layout dimensions within the same render, rather than
    # force layout separately for the vegetation mask and each layer.
    edit("function foliageSize(){\n const rect=","let foliageSizeFrame=null;\nfunction foliageSize(){\n if(foliageSizeFrame)return foliageSizeFrame;\n const rect=")
    edit("return [Math.max(W,Math.round(rect.width*scale)),Math.max(H,Math.round(rect.height*scale))];","return foliageSizeFrame=[Math.max(W,Math.round(rect.width*scale)),Math.max(H,Math.round(rect.height*scale))];")
    edit("function draw(dt=.04){if(document.hidden)return;resize();","function draw(dt=.04){if(document.hidden)return;foliageSizeFrame=null;resize();")
    # The same renderer can be called outside the regular frame path.
    edit("function resize(){const mode=graphicsMode();","function resize(){const mode=graphicsMode();")
    # Avoid catch-up bursts after a late frame; preserve the selected FPS.
    edit("else nextFrame+=interval;const dt=wasPaused?","else nextFrame+=interval*Math.max(1,Math.floor((now-nextFrame)/interval)+1);const dt=wasPaused?")
    # Test against the uncropped reference at identical simulated time.
    edit("wetSurfaceAudit:wetSurfaceAudit,","""waterTileAudit:()=>{
  let a,b,work;
  try{
   riverFullReference=false;draw(0);work={...riverTileWork};a=ctx.getImageData(0,0,W,H).data;
   riverFullReference=true;draw(0);b=ctx.getImageData(0,0,W,H).data;
   let diff=0;for(let i=0;i<a.length;i++)if(a[i]!==b[i])diff++;
   return {...work,diff};
  }finally{riverFullReference=false}
 },wetSurfaceAudit:wetSurfaceAudit,""")
    # Independently pace the expensive rain overlay. Keep full particle
    # density, sprites, trajectory, water impacts and the main game FPS.
    # High quality retains the selected FPS; auto/eco cap only this layer.
    edit("function rainDraw(dt,w){", """let rainRasterTime=-Infinity,rainRasterKey='',rainRasterDraws=0,rainRasterSkips=0;
function rainRasterInterval(mode,fps){return 1/Math.max(1,Math.min(fps,mode==='eco'?24:mode==='auto'?30:fps))}
function rainDraw(dt,w){""")
    edit("if(rainLevel<.008){rainLevel=0;if(previous>0)rc.clearRect(0,0,W,H);",
         "if(rainLevel<.008){rainLevel=0;rainRasterTime=-Infinity;rainRasterKey='';if(previous>0)rc.clearRect(0,0,W,H);")
    edit(" rc.clearRect(0,0,W,H);prepareRainSprites();",
         """ const rasterMode=graphicsMode(),rasterKey=[s.loc,W,H,ratio,rasterMode].join(':');
 const interval=rainRasterInterval(rasterMode,targetFPS());
 if(dt>0&&rainRasterKey===rasterKey&&t>=rainRasterTime&&t-rainRasterTime<interval-.001){rainRasterSkips++;return}
 rainRasterTime=t;rainRasterKey=rasterKey;rainRasterDraws++;
 rc.clearRect(0,0,W,H);prepareRainSprites();""")
    edit("rainSnapshot:()=>", "rainRasterDebug:()=>({draws:rainRasterDraws,skips:rainRasterSkips,interval:rainRasterInterval(graphicsMode(),targetFPS())}),rainRasterInterval:rainRasterInterval,rainSnapshot:()=>")
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('DEEP_WEATHER_PERFORMANCE_ASSETS_UNCHANGED',before)
    from trophy_order_guard import patch as trophy_patch
    return trophy_patch(s)
