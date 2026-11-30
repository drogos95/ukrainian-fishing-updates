"""Bake photo-specific sky mattes once at build time; do not infer sky at runtime."""
import base64,io,json
from PIL import Image,ImageDraw,ImageFilter
from statistics import median
from ros_night_masks import source_value

# Reviewed coordinates on a 360x640 reference, evaluated at 720x1280.
CAPS=[
[132,127,124,113,111,107,96,103,99,66,24],
[180,201,216,224,229,230,231,231,231,230,230],
[255,255,250,251,249,245,242,238,233,229,225],
[73,73,73,71,69,68,76,85,89,95,103],
[194,201,207,213,214,214,214,214,214,214,214],
[155]*11,[127]*11,[135]*11,[239]*11,[169]*11,[174]*11,
[240,243,243,248,249,242,229,216,193,181,178],
[228,238,246,253,255,255,253,249,245,241,238],
[212]*11,[36,54,73,84,98,110,120,125,119,98,75],
[143,142,141,140,125,115,105,98,95,90,81],[0]*11,
[214,217,219,222,222,222,222,222,222,222,222],
[80,126,155,163,170,177,177,177,177,177,177],[217]*11]
# Trace the rooflines of the three Dnipro building groups and Ros spires.
EX={0:[[(104,77),(108,77),(108,85),(112,89),(115,94),(115,109),(96,109),(96,95),(100,90),(105,85)],[(120,97),(122,97),(122,101),(125,105),(126,113),(115,113),(116,105),(120,101)],[(211,72),(214,72),(214,79),(217,84),(218,90),(218,107),(207,107),(207,89),(209,83),(211,78)]],2:[[(46,243),(54,242),(63,241),(66,242),(79,241),(86,240),(94,242),(95,254),(46,254)],[(103,245),(112,244),(121,243),(130,244),(141,245),(147,245),(148,254),(103,254)],[(172,239),(177,237),(180,238),(181,250),(172,250)]],17:[[(78,186),(82,186),(82,192),(84,195),(85,219),(77,219),(77,194),(78,192)]]}
OPEN={9:167,19:216}
# Independently inspected reference points immediately above/below rooflines.
EDGE_PROBES={0:([(106,95),(212,90)],[(101,75),(118,91),(205,85),(222,83)]),2:([(65,246),(125,248),(176,242)],[(65,237),(125,239),(176,232)]),3:([(300,101)],[(300,90)]),17:([(80,200)],[(75,200)])}
# Independently reviewed foreground/land/water probes on each source image.
LAND=[(.30,.16),(.10,.12),(.26,.10),(.55,.20),(.5,.55),(.1,.1),(.14,.1),(.2,.1),(.1,.28),(.5,.5),(.5,.29),(.1,.55),(.1,.38),(.15,.15),(.45,.22),(.55,.23),(.5,.1),(.222,.321),(.08,.23),(.5,.5)]
SKY=[(.1,.05),(.8,.1),(.85,.1),(.85,.05),(.5,.1),(.63,.12),(.52,.035),None,(.8,.1),(.5,.12),(.5,.12),(.8,.1),(.5,.1),None,(.8,.04),(.65,.04),None,(.7,.1),(.8,.1),(.5,.1)]

def refine_sky_edge(im,mask,i):
    # Match source sky colours in a narrow band around the matte, including
    # the formerly over-protected strip around church towers and buildings.
    # No erosion (which would leave even more of the old sky visible).
    if i in (9,16,19):return mask
    im=im.convert('RGB').resize(mask.size,Image.Resampling.LANCZOS)
    w,h=mask.size;rgb=im.load();out=mask.copy();dst=out.load()
    core_image=mask.filter(ImageFilter.MinFilter(3))
    expanded_image=mask.filter(ImageFilter.MaxFilter(19))
    core=core_image.load();expanded=expanded_image.load()
    original=mask.load()
    offsets=sorted(((dx*dx+dy*dy,dx,dy) for dy in range(-10,11) for dx in range(-10,11) if 0<dx*dx+dy*dy<=100),key=lambda a:a[0])
    box=mask.getbbox()
    if not box:return mask
    for y in range(max(0,box[1]-1),min(h,box[3]+4)):
        for x in range(w):
            if original[x,y] or not expanded[x,y]:continue
            r,g,b=rgb[x,y]
            # Reject dark structure, green foliage, ochre and saturated water.
            if min(r,g,b)<78 or g>max(r,b)+3 or g>b+26 or (i!=0 and b<r-3):continue
            limit=19 if i==0 else 17
            best=100;near=None
            for d,dx,dy in offsets:
                xx=x+dx;yy=y+dy
                if xx<0 or yy<0 or xx>=w or yy>=h or not core[xx,yy]:continue
                if near is None:near=d
                if d>near+20:break
                dist=max(abs(a-c) for a,c in zip((r,g,b),rgb[xx,yy]))
                best=min(best,dist)
                if best<=limit:break
            if best<=limit:dst[x,y]=255
    return out

def sky_mask(im,i):
    im=im.convert('RGB').resize((720,1280),Image.Resampling.LANCZOS)
    w,h=im.size;out=Image.new('L',(w,h));src=im.load();dst=out.load();profile=CAPS[i]
    mountain=i in (3,14,15)
    for x in range(w):
        u=(x+.5)/w;xx=u*10;j=min(9,int(xx));q=xx-j
        cap=(profile[j]*(1-q)+profile[j+1]*q)*2
        if i in OPEN:cap=OPEN[i]*2
        for y in range(min(h,int(cap))):
            r,g,b=src[x,y];mn=min(r,g,b);mx=max(r,g,b)
            blue=b>=r+(17 if mountain else 10) and b>=g+3 and b>=(150 if mountain else 105) and g>=(119 if mountain else 70)
            white=mn>=(170 if mountain else 142) and mx-mn<=55 and g<=max(r,b)+2 and b>=g-4
            warm=i==0 and r>=153 and g>=116 and b>=96 and g>=r*.72 and b>=g*.77 and r-g<=65 and g-b<=50
            if i in OPEN or blue or white or warm:dst[x,y]=255
            if i in (10,12,17,19) and y<cap-24 and (i!=17 or y<350):dst[x,y]=255
    # Local colour matching: never fill arbitrary dark holes in vegetation.
    for _ in range(2):
        prev=out.copy();old=prev.load()
        for y in range(1,min(h-1,max(profile)*2)):
            for x in range(1,w-1):
                if old[x,y]:continue
                n=[(x+dx,y+dy) for dx,dy in ((-1,-1),(0,-1),(1,-1),(-1,0),(1,0),(-1,1),(0,1),(1,1)) if old[x+dx,y+dy]]
                if len(n)<6:continue
                r,g,b=src[x,y]
                if sum(max(abs(c-v) for c,v in zip((r,g,b),src[a,z]))<=25 for a,z in n)>=4:dst[x,y]=255
    d=ImageDraw.Draw(out)
    for poly in EX.get(i,[]):d.polygon([(round(x*2),round(y*2)) for x,y in poly],fill=0)
    out=refine_sky_edge(im,out,i)
    # Native-resolution regression points on previously visible sky halos.
    for x,y in {0:[(219,177),(431,167)],2:[(260,488),(294,490)]}.get(i,[]):
        assert out.getpixel((x,y))==255,('old sky halo',i,x,y)
    for x,y in {0:[(210,185),(425,150)],2:[(176,482)],17:[(165,387)]}.get(i,[]):
        assert out.getpixel((x,y))==0,('protected silhouette edge',i,x,y)
    def probe(pt):return out.getpixel((int(pt[0]*w),int(pt[1]*h)))
    assert probe(LAND[i])==0,('protected land',i,LAND[i])
    if SKY[i]:assert probe(SKY[i])==255,('sky probe',i,SKY[i])
    for expected,points in zip((0,255),EDGE_PROBES.get(i,([],[]))):
        for x,y in points:assert out.getpixel((x*2,y*2))==expected,('reviewed edge',i,x,y)
    assert out.histogram()[255]==0 if i==16 else out.histogram()[255]>0
    return out

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks')}
    pack=source_value(s,'embeddedPhotoPack')[0]
    encoded=[]
    for i in range(20):
        im=Image.open(io.BytesIO(base64.b64decode(pack['l'+str(i)]['src'].split(',',1)[1])))
        mask=sky_mask(im,i)
        # A bounded one-bit matte; 115.2 kB per scene before base64,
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
  const x=Math.floor(u*720),y=Math.floor(v*1280);
  if(x<0||x>=720||y<0||y>=1280)return 0;
  return (matte.charCodeAt(y*90+(x>>3))>>(7-(x&7)))&1;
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
