"""Restore motion on smooth photographic water without moving the shoreline."""
from ros_night_masks import source_value

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps')}
    anchor='function drawRiverStrip(y,h,parent,strength){'
    assert s.count(anchor)==1
    code="""// Calm water micro-ripples v1. Two seamless low-contrast reflection fields.
// No per-frame pixel read, new RAF, photo replacement or casting geometry change.
let calmRipplePatterns=null;
function calmRippleField(seed){
 const c=document.createElement('canvas');c.width=192;c.height=96;
 const g=c.getContext('2d'),im=g.createImageData(c.width,c.height);
 for(let y=0;y<c.height;y++)for(let x=0;x<c.width;x++){
  const u=x/c.width*Math.PI*2,v=y/c.height*Math.PI*2;
  const phase=v*7+.65*Math.sin(u*2+v+seed)+.45*Math.sin(u*3-v*2);
  const z=.58*Math.sin(phase+u)+.27*Math.sin(v*11-u*2+seed)+.15*Math.sin(v*5+u*4);
  const envelope=.65+.35*Math.sin(u*3-v*2+seed)*Math.sin(u*2+v);
  const a=Math.pow(Math.abs(z),1.15)*envelope;
  const p=(y*c.width+x)*4;
  const color=z>0?[220,237,240]:[18,40,49];
  im.data[p]=color[0];im.data[p+1]=color[1];im.data[p+2]=color[2];im.data[p+3]=Math.round(52*a);
 }
 g.putImageData(im,0,0);
 return ctx.createPattern(c,'repeat');
}
function drawCalmRippleField(weather,parent){
 if(parent!==0&&parent!==1)return;
 if(!calmRipplePatterns)calmRipplePatterns=[calmRippleField(.7),calmRippleField(2.6)];
 const river=parent===0,boost=s.loc===8||s.loc===10?1: s.loc===1?.90:.77;
 const weatherStrength=Math.min(1.16,1+.10*weather.cloud+.13*weather.rain);
 ctx.save();ctx.globalCompositeOperation='source-over';ctx.imageSmoothingEnabled=true;
 for(let j=0;j<2;j++){
  const pattern=calmRipplePatterns[j];if(!pattern)continue;
  const sx=ratio*(j===0?.93:1.37),sy=ratio*(j===0?.70:1.13);
  const vx=ratio*(river?(j===0?18:11):(j===0?9:-5)),vy=ratio*(j===0?4.4:-2.6);
  // Repeating, periodic texture; both river fields advance downstream.
  const wrap=(v,m)=>((v%m)+m)%m;
  pattern.setTransform(new DOMMatrix([sx,0,0,sy,wrap(t*vx,192*sx),wrap(t*vy,96*sy)]));
  ctx.globalAlpha=boost*weatherStrength*(j===0?.72:.43);
  ctx.fillStyle=pattern;ctx.fillRect(0,0,W,H);
 }
 ctx.restore();
}
"""
    s=s.replace(anchor,code+anchor,1)
    end='ctx.restore();drawLeaf(weather,mode);drawGrass(weather,mode)}'
    assert s.count(end)==1
    a=s.index(anchor);b=s.index(end,a)
    mask="ctx.globalCompositeOperation='destination-in';"
    k=s.rfind(mask,a,b)
    assert k>=a
    s=s[:k]+'drawCalmRippleField(weather,parent);'+s[k:]
    s=shoreline(s)
    from water_visual_revision import patch as visual_patch
    s=visual_patch(s)
    from one_way_water import patch as direction_patch
    s=direction_patch(s)
    from local_water_feedback import patch as feedback_patch
    s=feedback_patch(s)
    assert all(source_value(s,k)[1]==v for k,v in before.items()),'Original visual assets or masks changed'
    print('CALM_WATER_ORIGINALS_UNCHANGED',before)
    return s

def shoreline(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('shoreline anchor',a)
        s=s.replace(a,b,1)
    edit('function visualMask(){',"""// Odessa shallow shoreline v1: animation-only contour traced from l18 (466x832).
 const shallowSeaAnimationMask={"include":[[[0.27468,0.27644],[1,0.27644],[1,1],[0.26824,1],[0.24034,0.94832],[0.21459,0.89784],[0.17811,0.85817],[0.12876,0.82692],[0.04936,0.79327],[0,0.77284],[0,0.7476],[0.04721,0.73197],[0.10086,0.70433],[0.13734,0.66827],[0.17811,0.63702],[0.15665,0.61659],[0.09657,0.59495],[0,0.57091],[0,0.47716],[0.04292,0.47476],[0.11803,0.46394],[0.20386,0.45433],[0.27897,0.44471],[0.36695,0.43149],[0.34764,0.40865],[0.30043,0.38822],[0.22532,0.37861],[0.13305,0.37861],[0.07296,0.3726],[0.03863,0.38702],[0,0.39663],[0,0.37981],[0.04292,0.37861],[0.03863,0.35817],[0,0.34856],[0,0.34495],[0.07511,0.34856],[0.13734,0.35337],[0.21888,0.35096],[0.29399,0.34495],[0.34335,0.33534],[0.32618,0.31971],[0.29828,0.30769],[0.25966,0.30288],[0.17597,0.30649],[0.13305,0.30048],[0.22532,0.29688],[0.28541,0.29447],[0.31116,0.28846]]],"exclude":[[[0.32618,0.79087],[0.35408,0.76563],[0.40773,0.75481],[0.45494,0.75721],[0.50215,0.76082],[0.53219,0.77885],[0.54077,0.80649],[0.53648,0.82933],[0.51288,0.84856],[0.46352,0.85457],[0.41416,0.84135],[0.36695,0.82332],[0.33262,0.8125]]]};
 function softenShallowMask(){
  // Cached per layout, never per frame. Conservative interior feather; the
  // raw contour and exposed central rock never receive moving photo pixels.
  const im=mc.getImageData(0,0,W,H),n=W*H,d=new Float32Array(n);
  for(let p=0;p<n;p++)d[p]=im.data[p*4+3]>=250?1e6:0;
  const diag=Math.SQRT2;
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){
   const p=y*W+x;let v=d[p];
   if(x>0)v=Math.min(v,d[p-1]+1);
   if(y>0){v=Math.min(v,d[p-W]+1);if(x>0)v=Math.min(v,d[p-W-1]+diag);if(x+1<W)v=Math.min(v,d[p-W+1]+diag)}
   d[p]=v;
  }
  for(let y=H-1;y>=0;y--)for(let x=W-1;x>=0;x--){
   const p=y*W+x;let v=d[p];
   if(x+1<W)v=Math.min(v,d[p+1]+1);
   if(y+1<H){v=Math.min(v,d[p+W]+1);if(x>0)v=Math.min(v,d[p+W-1]+diag);if(x+1<W)v=Math.min(v,d[p+W+1]+diag)}
   d[p]=v;
  }
  const retreat=Math.max(2,10*ratio),feather=Math.max(3,9*ratio);
  for(let p=0;p<n;p++){const q=Math.max(0,Math.min(1,(d[p]-retreat)/feather));im.data[p*4+3]=Math.round(255*q*q*(3-2*q))}
  mc.putImageData(im,0,0);
 }
 function visualMask(){""")
    edit('const spec=native&&waterVisualMasks[s.loc]||{include:[activePoly],exclude:[]};',
         'const shallow=native&&s.loc===18;const spec=shallow?shallowSeaAnimationMask:(native&&waterVisualMasks[s.loc]||{include:[activePoly],exclude:[]});')
    edit("for(const poly of includes)if(path(mc,poly))mc.fill();",
         """for(const poly of includes)if(path(mc,poly))mc.fill();
  if(shallow){mc.globalCompositeOperation='destination-out';for(const poly of excludes)if(path(mc,poly))mc.fill();mc.globalCompositeOperation='source-over';softenShallowMask();return maskBounds;}""")
    edit('function drawGrass(weather,mode){','function drawGrass(weather,mode){\n  if(s.loc===18&&photoLocation(18)?.src===embeddedPhotoPack.l18?.src){grassKey="";grassPixels=0;grassBands=[];grassLayer=null;grassFailed=false;return;}')
    return s
