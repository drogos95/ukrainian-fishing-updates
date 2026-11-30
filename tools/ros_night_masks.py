"""Spatial night lighting for the original Ros urban photo, not a replacement background.

Bake two transparent lighting maps from the existing photo and its water polygons.
The original image bytes, crop, fishing polygons and water animation remain unchanged.
"""
import base64, hashlib, io, json, math
from collections import deque
from PIL import Image, ImageDraw, ImageFilter

def clamp(v,a=0.,b=1.):return max(a,min(b,v))
def mix(a,b,t):return a+(b-a)*t

def source_value(s,key):
    a=s.index('const '+key+'=')+len('const '+key+'=')
    value,n=json.JSONDecoder().raw_decode(s[a:])
    return value,hashlib.sha256(s[a:a+n].encode()).hexdigest()

def map_uri(im):
    out=io.BytesIO()
    im.save(out,'WEBP',quality=86,method=4,exact=True)
    raw=out.getvalue()
    with Image.open(io.BytesIO(raw)) as check:
        check.load()
        assert check.size==im.size and check.mode=='RGBA'
        lo,hi=check.getchannel('A').getextrema()
        assert lo<hi<255,(lo,hi)
    return 'data:image/webp;base64,'+base64.b64encode(raw).decode(),len(raw)

def lighting_maps(entry,spec,moon):
    raw=base64.b64decode(entry['src'].split(',',1)[1],validate=True)
    with Image.open(io.BytesIO(raw)) as original:
        original.load()
        assert original.size==(720,1280)
        # Half-size light fields. The unscaled original underneath retains fine detail.
        im=original.convert('RGB').resize((360,640),Image.Resampling.LANCZOS)
    W,H=im.size;pix=im.load()
    lum=im.convert('L');l=lum.load();local=lum.filter(ImageFilter.GaussianBlur(3.2)).load()
    water=Image.new('L',im.size);d=ImageDraw.Draw(water)
    for key,fill in [('include',255),('exclude',0)]:
        for polygon in spec[key]:
            d.polygon([(round(x*(W-1)),round(y*(H-1))) for x,y in polygon],fill=fill)
    water=water.filter(ImageFilter.GaussianBlur(.65));wp=water.load()
    # Connected sky pixels; no sky light may be placed on disconnected bright
    # surfaces (church walls, gazebo columns, water or foreground).
    def sky_candidate(x,y):
        r,g,b=pix[x,y]
        return y<.247*H and (r+g+b)/3>132 and max(r,g,b)-min(r,g,b)<101 and g>=r*.68 and b>=g*.76
    sky=Image.new('L',im.size);sp=sky.load()
    q=deque()
    for x in range(W):
        if sky_candidate(x,0):sp[x,0]=255;q.append((x,0))
    while q:
        x,y=q.popleft()
        for a,b in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
            if 0<=a<W and 0<=b<H and sp[a,b]==0 and sky_candidate(a,b):
                sp[a,b]=255;q.append((a,b))
    assert sky.histogram()[255]>.035*W*H,'Sky coverage too small'
    sky=sky.filter(ImageFilter.GaussianBlur(.8));sp=sky.load()
    shade=Image.new('RGBA',im.size);sh=shade.load()
    light=Image.new('RGBA',im.size);li=light.load()
    mx,my=moon
    stats={'sky':0,'water':0,'land':0,'water_light':0,'land_light':0}
    for y in range(H):
        ny=y/(H-1)
        z=clamp((ny-.29)/.65)
        horizon=math.exp(-((ny-.19)/.13)**2)
        water_depth=clamp((ny-.29)/.66)
        for x in range(W):
            nx=x/(W-1);r,g,b=pix[x,y]
            sm=sp[x,y]/255;wm=wp[x,y]/255*(1-sm);lm=1-sm-wm
            zone='sky' if sm>.5 else 'water' if wm>.5 else 'land'
            stats[zone]+=1
            # Ambient shadow density differs for sky, water, foliage and masonry.
            # Preserve natural green foliage rather than converting every pixel blue.
            foliage=clamp((g-max(r,b)+9)/45)
            sky_a=.94-.025*horizon
            water_a=.78+.12*water_depth
            land_a=.79+.085*clamp((ny-.36)/.58)-.035*foliage
            a=sm*sky_a+wm*water_a+lm*land_a
            sky_rgb=(2+5*horizon,8+10*horizon,22+20*horizon)
            water_rgb=(1,7+3*(1-water_depth),22+7*(1-water_depth))
            land_rgb=(2,7+5*foliage,13-5*foliage)
            rgb=tuple(round(sm*sky_rgb[k]+wm*water_rgb[k]+lm*land_rgb[k]) for k in range(3))
            sh[x,y]=(*rgb,round(255*a))
            # A local lighting field: light-facing texture detail, not a global hue.
            # Normal estimate from luminance gradients gives foliage/stone a lit edge.
            dx=l[min(W-1,x+1),y]-l[max(0,x-1),y]
            dy=l[x,min(H-1,y+1)]-l[x,max(0,y-1)]
            vx=mx-nx;vy=(my-ny)*H/W;length=math.hypot(vx,vy)+1e-6
            directional=clamp(.40+(dx*vx+dy*vy)/(length*65))
            detail=clamp((l[x,y]-local[x,y]+4)/22)
            bright=clamp((l[x,y]-32)/170)
            # Soft local halo is limited to the real sky. The existing moon disk
            # and stars remain separate and weather-controlled.
            halo=math.exp(-((nx-mx)**2+((ny-my)*H/W)**2)/(.16**2*2))
            sky_light=.10*halo
            land_light=(.018+.16*directional*bright*(.30+.70*detail))*math.exp(-max(0,ny-.29)*1.6)
            # A soft specular column modulated by the original ripples; no
            # drawn horizontal bars, and no illumination outside the water mask.
            centre=mx+.008*math.sin(z*14)+.004*math.sin(z*31)
            width=.024+.045*z
            column=math.exp(-.5*((nx-centre)/width)**2)
            fade=clamp((ny-.29)/.065)*clamp((.80-ny)/.25)
            ripple=clamp((l[x,y]-local[x,y]+2)/19)
            water_light=column*fade*(.025+.56*ripple**1.5)*(.78+.22*bright)
            la=sm*sky_light+wm*water_light+lm*land_light
            if zone=='water' and la>.055:stats['water_light']+=1
            if zone=='land' and la>.025:stats['land_light']+=1
            colors=((70,105,157),(186,219,250),(116,151,172))
            weights=(sm*sky_light,wm*water_light,lm*land_light)
            c=tuple(round(sum(weights[j]*colors[j][k] for j in range(3))/max(la,1e-9)) for k in range(3))
            li[x,y]=(*c,round(255*clamp(la,0,.78)))
    assert stats['water_light']>200 and stats['land_light']>200,stats
    shade_uri,shade_bytes=map_uri(shade);light_uri,light_bytes=map_uri(light)
    assert shade_bytes+light_bytes<350000
    print('ROS_NIGHT_MASKS',json.dumps(dict(stats,source_sha256=hashlib.sha256(raw).hexdigest(),shade_bytes=shade_bytes,light_bytes=light_bytes)))
    return dict(shade=shade_uri,light=light_uri)

def patch(s,pack):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('ros mask anchor',a[:120],s.count(a))
        s=s.replace(a,b,1)
    before={key:source_value(s,key)[1] for key in ('embeddedPhotoPack','waterVisualMasks','lightFrames')}
    masks,_=source_value(s,'waterVisualMasks')
    moon,_=source_value(s,'moonSceneData')
    assert moon[0]['moon']
    maps=lighting_maps(pack['l0'],masks['0'],moon[0]['moon'])
    anchor='function applyLighting(){'
    edit(anchor,'const rosNightLightingMaps='+json.dumps(maps,separators=(',',':'))+';\n'+"""// Ros spatial night masks v1: original photo stays in lightDay.
function rosNightMaskActive(){return s.loc===0&&!lightingCustom}
function updateRosNightMasks(n){
 const active=rosNightMaskActive(),app=$('app'),shade=$('rosNightShade'),light=$('rosNightLight');
 const visible=active&&n>0;
 app.classList.toggle('rosNightMask',visible);
 if(visible&&!shade._sceneImage){
  setSceneImage(shade,rosNightLightingMaps.shade);
  setSceneImage(light,rosNightLightingMaps.light);
 }
 setChangedStyle(shade,'opacity',visible?n.toFixed(4):'0');
 setChangedStyle(light,'opacity',visible?moonlightVisibility(n,weatherState().w).toFixed(4):'0');
}
function applyLighting(){""")
    edit('<canvas id="waterFx"></canvas></div>', '<div id="rosNightShade" class="rosLightMask" aria-hidden="true"></div><div id="rosNightLight" class="rosLightMask" aria-hidden="true"></div><canvas id="waterFx"></canvas></div>')
    edit("setChangedStyle($('landscapeLight'),'filter',nightAtmosphere(w,false));","setChangedStyle($('landscapeLight'),'filter',rosNightMaskActive()?'none':nightAtmosphere(w,false));")
    edit("c.style.opacity=w.night}updateMoonlight(night);return label}","c.style.opacity=rosNightMaskActive()?0:w.night;if(rosNightMaskActive())b.style.opacity=w.dusk}updateRosNightMasks(night);updateMoonlight(night);return label}")
    css="""
/* Ros spatial night masks v1: photo aligned, independent of the global grade. */
#scene #landscapeLight .rosLightMask{position:absolute;inset:0;background-size:cover;background-position:center;background-repeat:no-repeat;pointer-events:none;opacity:0;z-index:0}
#app.rosNightMask #landscapeLight::after{opacity:0!important}
#app.rosNightMask #moonlightScene [data-moon-reflection]{visibility:hidden}
"""
    idx=s.rfind('</style>');assert idx>=0
    s=s[:idx]+css+s[idx:]
    assert all(source_value(s,k)[1]==v for k,v in before.items()),'Original photos or fishing masks changed'
    print('ROS_NIGHT_ORIGINALS_UNCHANGED',json.dumps(before))
    return s
