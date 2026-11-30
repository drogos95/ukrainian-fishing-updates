"""Render foliage at a separate opaque, sharp source resolution; keep water unchanged."""
from ros_night_masks import source_value

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks')}
    def edit(a,b,n=1):
        nonlocal s
        assert s.count(a)==n,('sharp foliage anchor',a[:100],s.count(a))
        s=s.replace(a,b)
    edit('<canvas id="waterFx"></canvas>','<canvas id="foliageFx" aria-hidden="true" style="position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:0;opacity:1"></canvas><canvas id="waterFx"></canvas>')
    a=s.index('function renderSeamlessFoliage(')
    b=s.index('function drawLeaf(weather,mode){',a)
    s=s[:a]+r"""// Sharp foliage v3: the plants replace the photo pixels instead of being
// mixed through the translucent water canvas. Keep the source sampling at
// a bounded independent display resolution, even if water quality drops.
const foliageCanvas=$('foliageFx'),fc=foliageCanvas.getContext('2d');
let foliageDrawn=false;
function foliageSize(){
 const rect=$('scene').getBoundingClientRect();
 const scale=Math.min(devicePixelRatio||1,1.5,Math.sqrt(580000/Math.max(1,rect.width*rect.height)));
 return [Math.max(W,Math.round(rect.width*scale)),Math.max(H,Math.round(rect.height*scale))];
}
function clearFoliage(){
 const [w,h]=foliageSize();
 if(foliageCanvas.width!==w)foliageCanvas.width=w;
 if(foliageCanvas.height!==h)foliageCanvas.height=h;
 if(foliageDrawn){fc.clearRect(0,0,w,h);foliageDrawn=false;}
}
function renderSeamlessFoliage(c,weather,time=t){
 const [w,h]=foliageSize(),sx=w/Math.max(1,W),sy=h/Math.max(1,H);
 if(c.canvas.width!==w)c.canvas.width=w;
 if(c.canvas.height!==h)c.canvas.height=h;
 c.setTransform(1,0,0,1,0,0);c.clearRect(0,0,w,h);
 const f=foliageTransform(time,weather);
 c.save();c.imageSmoothingEnabled=true;c.imageSmoothingQuality='high';
 c.setTransform(f[0],f[1]*sy/sx,f[2]*sx/sy,f[3],f[4]*sx,f[5]*sy);
 // Render the original image directly, not the previously resampled
 // water base. This avoids a second low-resolution filtering pass.
 const cover=im=>{
  const k=Math.max(w/im.naturalWidth,h/im.naturalHeight),dw=im.naturalWidth*k,dh=im.naturalHeight*k;
  c.drawImage(im,(w-dw)/2,(h-dh)/2,dw,dh);
 };
 c.globalAlpha=1;cover(images[0]);
 if(images.length>1&&lightQuant){
  let cumulative=Math.max(0,lightQuant[0]);
  for(let j=1;j<images.length;j++){
   cumulative+=lightQuant[j]||0;
   if(lightQuant[j]>0){c.globalAlpha=lightQuant[j]/Math.max(.001,cumulative);cover(images[j]);}
  }
 }
 c.restore();
}
function drawFoliageLayer(layer){
 if(!layer)return;
 fc.drawImage(layer,0,0,foliageCanvas.width,foliageCanvas.height);foliageDrawn=true;
}
// Keep opaque plant cores. Only the low-confidence edge pixels are
// feathered. A broad partial-alpha mask produces two superimposed blades.
function featherPlantMask(im){
 const d=im.data;
 for(let p=3;p<d.length;p+=4){
  const q=Math.max(0,Math.min(1,(d[p]-3)/29));
  d[p]=Math.round(255*q*q*(3-2*q));
 }
 return im;
}
"""+s[b:]
    # Small, coherent sway; no broad screen translation or extra blur.
    edit('2.20*Math.sin(time*1.45+s.loc*.31)+.62*Math.sin(time*2.55+.7)',
         '1.75*Math.sin(time*1.45+s.loc*.31)+.48*Math.sin(time*2.55+.7)')
    edit("c.drawImage(leafMaskCanvas,0,0);c.globalCompositeOperation='source-over';","c.imageSmoothingEnabled=false;c.drawImage(leafMaskCanvas,0,0,c.canvas.width,c.canvas.height);c.imageSmoothingEnabled=true;c.globalCompositeOperation='source-over';")
    edit("c.drawImage(grassMask,0,0);c.globalCompositeOperation='source-over';","c.imageSmoothingEnabled=false;c.drawImage(grassMask,0,0,c.canvas.width,c.canvas.height);c.imageSmoothingEnabled=true;c.globalCompositeOperation='source-over';")
    edit('ctx.save();ctx.globalAlpha=Math.min(1,.78+day*.22);ctx.drawImage(leafLayer,0,0);ctx.restore();','drawFoliageLayer(leafLayer);')
    edit('ctx.drawImage(grassLayer,0,0);','drawFoliageLayer(grassLayer);')
    # Clear the old location even while the next image is decoding.
    edit('rainDraw(dt,weather);ctx.clearRect(0,0,W,H);if(!ready)return;','rainDraw(dt,weather);ctx.clearRect(0,0,W,H);clearFoliage();if(!ready)return;')
    # Full resolution snapshots remain available to the existing movement tests.
    edit("leafLayer?.getContext('2d').getImageData(0,0,W,H).data","leafLayer?.getContext('2d').getImageData(0,0,leafLayer.width,leafLayer.height).data")
    edit("grassLayer?.getContext('2d').getImageData(0,0,W,H).data","grassLayer?.getContext('2d').getImageData(0,0,grassLayer.width,grassLayer.height).data")
    edit('foliageTransformAt:','foliageSharpness:()=>({width:foliageCanvas.width,height:foliageCanvas.height,pixels:fc.getImageData(0,0,foliageCanvas.width,foliageCanvas.height).data}),foliageTransformAt:')
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('SHARP_FOLIAGE_V3_ORIGINALS_UNCHANGED',before)
    from living_wind import patch as wind_patch
    return wind_patch(s)
