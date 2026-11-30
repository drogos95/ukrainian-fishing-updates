"""Remove independent rectangular foliage shifts and hard split in plant masks."""
from ros_night_masks import source_value

HELPER=r"""
// Seamless foliage v2: a single continuous affine deformation per layer.
// All pixels share the same wind field; no independent rectangular offsets.
// The root stays anchored and the padded source covers the complete canvas.
function foliageTransform(time,weather){
 const gust=natureWind(weather,time),sway=ratio*gust*(2.20*Math.sin(time*1.45+s.loc*.31)+.62*Math.sin(time*2.55+.7));
 const pad=Math.abs(sway);
 return [1+2*pad/Math.max(1,W),0,-sway/Math.max(1,H),1,-pad+sway,0];
}
function renderSeamlessFoliage(c,weather,time=t){
 c.setTransform(1,0,0,1,0,0);c.clearRect(0,0,W,H);
 c.save();c.imageSmoothingEnabled=true;c.setTransform(...foliageTransform(time,weather));c.drawImage(base,0,0);c.restore();
}
// Inward feather only: never add a pixel outside the eligible plant mask.
// Cached at layout time, no new per-frame pixel reads or filtering.
function featherPlantMask(im){
 const src=new Uint8Array(W*H),d=im.data;
 for(let p=0;p<src.length;p++)src[p]=d[p*4+3];
 for(let y=0;y<H;y++)for(let x=0;x<W;x++){
  const p=y*W+x,a=src[p];if(!a)continue;
  let sum=0,n=0;
  for(let dy=-1;dy<=1;dy++)for(let dx=-1;dx<=1;dx++){
   const xx=x+dx,yy=y+dy;if(xx<0||xx>=W||yy<0||yy>=H)continue;
   sum+=src[yy*W+xx];n++;
  }
  d[p*4+3]=Math.round(Math.min(a,a*.50+sum/Math.max(1,n)*.50));
 }
 return im;
}
"""

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks')}
    water_start=s.index('function drawRiverStrip(')
    water_end=s.index('// A separate, conservative foreground vegetation layer.',water_start)
    water=s[water_start:water_end]
    def edit(a,b,n=1):
        nonlocal s
        assert s.count(a)==n,('seamless foliage anchor',a[:100],s.count(a))
        s=s.replace(a,b)
    edit('function drawLeaf(weather,mode){',HELPER+'\nfunction drawLeaf(weather,mode){')
    # Both existing vegetation renderers use the same continuous source
    # deformation. Preserve mask compositing, frame caps and diagnostics.
    for name,mask in [('leaf','leafMaskCanvas'),('grass','grassMask')]:
        a=s.index('      const strength=',s.index('function draw'+name.capitalize()+'(weather,mode){'))
        b=s.index("      c.globalCompositeOperation='destination-in';c.drawImage("+mask, a)
        assert 'for(const [x,y,w,h]' in s[a:b]
        s=s[:a]+'      renderSeamlessFoliage(c,weather);\n'+s[b:]
    edit("  const data=c.getImageData(0,0,W,H).data;\n  const step=", "  const softened=featherPlantMask(c.getImageData(0,0,W,H));c.putImageData(softened,0,0);\n  const data=softened.data;\n  const step=")
    # Blend upper and lower eligibility across a broad shared transition,
    # instead of cutting a photo into two halves at y=.63.
    edit('if(yy>=.63&&xx>.28&&xx<.72)continue;','if(yy>=.76&&xx>.28&&xx<.72)continue;')
    edit("""const upper=yy<.63;
    if(upper){
      if(!green||gr<r*1.08||gr<bl*1.28||gr-bl<12)continue;
      const pt=[(x+(dw-W)/2)/dw,(y+(dh-H)/2)/dh];
      if(rawSpec?.include.some(poly=>inside(pt,poly)))continue;
    }else if(!green&&!straw)continue;
    const edge=upper?Math.max(0,Math.min(.54,(yy-.12)*5,(.63-yy)*8)):Math.max(0,Math.min(1,Math.max(.28-xx,xx-.72)*22,(yy-.63)*12));""",
         """const smooth=q=>{q=Math.max(0,Math.min(1,q));return q*q*(3-2*q)};
    let upper=0,lower=0;
    if(native&&yy<.76&&green&&gr>=r*1.08&&gr>=bl*1.28&&gr-bl>=12){
      const pt=[(x+(dw-W)/2)/dw,(y+(dh-H)/2)/dh];
      if(!rawSpec?.include.some(poly=>inside(pt,poly)))upper=.54*smooth((yy-.12)/.15)*smooth((.76-yy)/.24);
    }
    if(yy>.53&&(green||straw)){
      const side=smooth(Math.max(.28-xx,xx-.72)/.10);
      lower=side*smooth((yy-.53)/.26);
      // Prevent the additional transition area from spilling into water.
      if(native&&yy<.76){
        const pt=[(x+(dw-W)/2)/dw,(y+(dh-H)/2)/dh];
        if(rawSpec?.include.some(poly=>inside(pt,poly)))lower=0;
      }
    }
    const edge=1-(1-upper)*(1-lower);""")
    edit('g.putImageData(maskData,0,0);','g.putImageData(featherPlantMask(maskData),0,0);')
    # Feather the lower edge of the sky selection, preventing a hard line
    # in cloud compositing near the conservative horizon cutoff.
    edit('out.data[p*4+3]=210;natureSky++;','out.data[p*4+3]=Math.round(210*Math.min(1,(limit-y)/Math.max(3,b*.035)));natureSky++;')
    edit('natureSnapshot:','foliageTransformAt:(time,w)=>foliageTransform(time,w),natureSnapshot:')
    assert water in s and all(source_value(s,k)[1]==v for k,v in before.items())
    print('SEAMLESS_FOLIAGE_V2_ORIGINALS_UNCHANGED',before)
    from sharp_foliage import patch as sharp_patch
    return sharp_patch(s)
