"""Bake photo-specific sky mattes once at build time; do not infer sky at runtime."""
import base64,io,json
from PIL import Image,ImageDraw
from ros_night_masks import source_value

CAP=[
[.198,.198,.19,.183,.165,.16,.16,.14,.12,.075,.055],
[.29,.31,.33,.345,.353,.36,.36,.36,.36,.36,.36],
[.391,.391,.391,.393,.394,.39,.38,.375,.365,.36,.353],
[.12,.12,.12,.115,.122,.135,.143,.154,.166,.175,.175],
[.296,.31,.32,.329,.332,.332,.332,.332,.332,.332,.332],
[.235]*11,[.19]*11,[.20]*11,[.365]*11,[.262]*11,[.258]*11,
[.37,.38,.38,.38,.38,.37,.355,.34,.32,.30,.29],
[.355,.37,.385,.397,.397,.397,.391,.382,.374,.37,.365],
[.30]*11,[.052,.08,.105,.125,.15,.167,.175,.185,.18,.15,.125],
[.22,.22,.22,.22,.20,.18,.165,.155,.15,.145,.145],[0]*11,
[.329,.334,.344,.344,.344,.344,.344,.344,.344,.344,.344],
[.145,.185,.22,.25,.268,.275,.275,.275,.275,.275,.275],[.335]*11]
OPEN={9,19}
EXCLUDE={0:[[(.292,.12),(.30,.12),(.30,.137),(.322,.147),(.322,.175),(.27,.175),(.27,.147),(.292,.137)],[(.333,.15),(.342,.15),(.35,.166),(.35,.182),(.32,.182),(.32,.166)],[(.586,.115),(.595,.115),(.595,.13),(.609,.14),(.608,.17),(.574,.17),(.575,.14),(.586,.13)]],17:[[(.216,.291),(.229,.291),(.229,.35),(.212,.35)]]}
# Independently reviewed foreground/land/water probes on each source image.
LAND=[(.30,.16),(.10,.12),(.26,.10),(.55,.20),(.5,.55),(.1,.1),(.14,.1),(.2,.1),(.1,.28),(.5,.5),(.5,.29),(.1,.55),(.1,.38),(.15,.15),(.45,.22),(.55,.23),(.5,.1),(.222,.321),(.08,.23),(.5,.5)]
SKY=[(.1,.05),(.8,.1),(.85,.1),(.85,.05),(.5,.1),(.63,.12),(.52,.035),None,(.8,.1),(.5,.12),(.5,.12),(.8,.1),(.5,.1),None,(.8,.04),(.65,.04),None,(.7,.1),(.8,.1),(.5,.1)]

def sky_mask(im,i):
    im=im.convert('RGB').resize((360,640),Image.Resampling.LANCZOS)
    w,h=im.size;out=Image.new('L',(w,h));src=im.load();dst=out.load();profile=CAP[i]
    for x in range(w):
        u=(x+.5)/w;xx=u*10;j=min(9,int(xx));q=xx-j
        limit=(profile[j]*(1-q)+profile[j+1]*q)*h
        for y in range(min(h,int(limit))):
            r,g,b=src[x,y];mn=min(r,g,b);mx=max(r,g,b)
            blue=b>=r+13 and b>=g+5 and b>=(125 if i in (3,14,15) else 95) and g>=65
            white=mn>=(165 if i in (3,14,15) else 145) and mx-mn<=58 and g<=max(r,b)+2 and b>=g-5
            warm=i==0 and r>=165 and g>=130 and b>=105 and r>=g and r-g<=65 and g-b<=55
            if i in OPEN or blue or white or warm:dst[x,y]=255
    d=ImageDraw.Draw(out)
    for poly in EXCLUDE.get(i,[]):d.polygon([(round(x*w),round(y*h)) for x,y in poly],fill=0)
    def probe(pt):return out.getpixel((int(pt[0]*w),int(pt[1]*h)))
    assert probe(LAND[i])==0,('protected land',i,LAND[i])
    if SKY[i]:assert probe(SKY[i])==255,('sky probe',i,SKY[i])
    assert out.histogram()[255]==0 if i==16 else out.histogram()[255]>0
    return out

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks')}
    pack=source_value(s,'embeddedPhotoPack')[0]
    encoded=[]
    for i in range(20):
        im=Image.open(io.BytesIO(base64.b64decode(pack['l'+str(i)]['src'].split(',',1)[1])))
        mask=sky_mask(im,i)
        # A bounded one-bit matte; 28.8 kB per scene before base64,
        # and no extra decode promises or runtime colour classification.
        encoded.append(base64.b64encode(mask.convert('1',dither=Image.Dither.NONE).tobytes()).decode('ascii'))
    a=s.index('const skyHorizon=')
    b=s.index('function natureLayout(){',a)
    s=s[:a]+'const photoSkyMattes='+json.dumps(encoded,separators=(',',':'))+';\n'+s[b:]
    a=s.index(' const im=images[0],k=Math.max(a/im.naturalWidth,b/im.naturalHeight)')
    b=s.index(' skyCtx.putImageData(out,0,0);',a)
    s=s[:a]+r"""
 const im=images[0],k=Math.max(a/im.naturalWidth,b/im.naturalHeight),dw=im.naturalWidth*k,dh=im.naturalHeight*k;
 const matte=atob(photoSkyMattes[s.loc]),out=skyCtx.createImageData(a,b);
 const sample=(u,v)=>{
  const x=Math.floor(u*360),y=Math.floor(v*640);
  if(x<0||x>=360||y<0||y>=640)return 0;
  return (matte.charCodeAt(y*45+(x>>3))>>(7-(x&7)))&1;
 };
 for(let y=0;y<b;y++)for(let x=0;x<a;x++){
  if(wetAt((x+.5)*W/a,(y+.5)*H/b))continue;
  let hit=0;
  for(const dy of [.25,.75])for(const dx of [.25,.75]){
   hit+=sample((x+dx+(dw-a)/2)/dw,(y+dy+(dh-b)/2)/dh);
  }
  if(!hit)continue;
  const p=(y*a+x)*4;
  out.data[p]=out.data[p+1]=out.data[p+2]=255;
  out.data[p+3]=Math.round(hit*255/4);natureSky++;
 }
"""+s[b:]
    # Pure clouds are a sky-only effect. Keep the pre-existing rain tint
    # exactly; separate night lighting remains driven by the game.
    old="setChangedStyle($('weatherCloud'),'opacity',w.cloud*.66+w.rain*.90);"
    assert s.count(old)==1
    s=s.replace(old,"setChangedStyle($('weatherCloud'),'opacity',w.rain*.90);",1)
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('PHOTO_SKY_MATTES_20_PROTECTED_PROBES',len(encoded),before)
    return s
