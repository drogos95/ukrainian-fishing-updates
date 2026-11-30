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
    assert all(source_value(s,k)[1]==v for k,v in before.items()),'Original visual assets or masks changed'
    print('CALM_WATER_ORIGINALS_UNCHANGED',before)
    return s
