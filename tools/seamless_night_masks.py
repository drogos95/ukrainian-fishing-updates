"""Continuous night lighting on the original photographs and their moving textures.

Ambient shading is independent of fishing/animation polygons. The water mask is
used only as a conservative, feathered limit for the specular reflection.
"""
import base64,hashlib,io,json,math
from collections import deque
from PIL import Image,ImageDraw,ImageFilter
from ros_night_masks import source_value, map_uri, clamp

def sky_field(im):
    W,H=im.size;p=im.load()
    sky=Image.new('L',im.size);s=sky.load();q=deque()
    def is_sky(x,y):
        r,g,b=p[x,y]
        return y<.42*H and (r+g+b)/3>132 and max(r,g,b)-min(r,g,b)<105 and g>=r*.68 and b>=g*.76
    for x in range(W):
        if is_sky(x,0):s[x,0]=255;q.append((x,0))
    while q:
        x,y=q.popleft()
        for a,b in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
            if 0<=a<W and 0<=b<H and not s[a,b] and is_sky(a,b):
                s[a,b]=255;q.append((a,b))
    return sky.filter(ImageFilter.GaussianBlur(4))

def shade_map(im,sky):
    # Continuous, photo-derived ambient light. No water/cast polygon parameter.
    W,H=im.size;p=im.filter(ImageFilter.GaussianBlur(5)).load();sp=sky.load()
    out=Image.new('RGBA',im.size);o=out.load()
    for y in range(H):
        ny=y/(H-1);depth=clamp((ny-.29)/.71)
        horizon=math.exp(-((ny-.22)/.20)**2)
        for x in range(W):
            r,g,b=p[x,y];sm=sp[x,y]/255
            green=clamp((g-max(r,b)+5)/32)
            base_a=.80+.08*depth-.025*green
            sky_a=.93-.025*horizon
            a=base_a*(1-sm)+sky_a*sm
            ground=(2,8+5*green,22-9*green)
            sky_rgb=(3+4*horizon,9+9*horizon,25+13*horizon)
            o[x,y]=(*(round(ground[k]*(1-sm)+sky_rgb[k]*sm) for k in range(3)),round(a*255))
    out=out.filter(ImageFilter.GaussianBlur(1))
    o=out.load()
    # Bound adjacent changes in the ambient overlay across the entire image.
    edge=max(max(abs(o[x,y][k]-o[x+dx,y+dy][k]) for k in range(4))
        for y in range(H-1) for x in range(W-1) for dx,dy in ((1,0),(0,1)))
    assert edge<=12,('ambient mask abrupt edge',edge)
    return out,edge

def lighting_maps(entry,spec,moon,index):
    raw=base64.b64decode(entry['src'].split(',',1)[1],validate=True)
    with Image.open(io.BytesIO(raw)) as original:
        original.load()
        assert original.size==(entry['w'],entry['h'])
        W=min(360,original.width//2)
        H=round(W*original.height/original.width)
        im=original.convert('RGB').resize((W,H),Image.Resampling.LANCZOS)
    sky=sky_field(im);shade,edge=shade_map(im,sky);sp=sky.load()
    lum=im.convert('L');l=lum.load();local=lum.filter(ImageFilter.GaussianBlur(3.2)).load()
    water=Image.new('L',im.size);d=ImageDraw.Draw(water)
    for key,fill in [('include',255),('exclude',0)]:
        for polygon in spec[key]:
            d.polygon([(round(x*(W-1)),round(y*(H-1))) for x,y in polygon],fill=fill)
    # Retreat from and feather the boundary, never use it to change ambient shading.
    water=water.filter(ImageFilter.MinFilter(13)).filter(ImageFilter.GaussianBlur(6))
    wp=water.load()
    direct=moon is not None;mx,my=moon or (.48,-.12)
    light=Image.new('RGBA',im.size);li=light.load()
    stats={'sky':0,'water':0,'land':0,'water_light':0,'land_light':0}
    far=min(y for poly in spec['include'] for x,y in poly)
    near=max(y for poly in spec['include'] for x,y in poly)
    for y in range(H):
        ny=y/(H-1);z=clamp((ny-far)/max(.10,near-far))
        for x in range(W):
            nx=x/(W-1);sm=sp[x,y]/255;wm=wp[x,y]/255*(1-sm);lm=1-sm-wm
            zone='sky' if sm>.5 else 'water' if wm>.5 else 'land';stats[zone]+=1
            dx=l[min(W-1,x+1),y]-l[max(0,x-1),y]
            dy=l[x,min(H-1,y+1)]-l[x,max(0,y-1)]
            vx=mx-nx;vy=(my-ny)*H/W;length=math.hypot(vx,vy)+1e-6
            directional=clamp(.40+(dx*vx+dy*vy)/(length*65))
            detail=clamp((l[x,y]-local[x,y]+4)/22);bright=clamp((l[x,y]-32)/170)
            halo=math.exp(-((nx-mx)**2+((ny-my)*H/W)**2)/(.16**2*2))
            sky_light=.08*halo if direct else 0
            land_light=(.012+.14*directional*bright*(.30+.70*detail))*math.exp(-max(0,ny-.29)*1.6)
            centre=mx+.008*math.sin(z*14)+.004*math.sin(z*31)
            column=math.exp(-.5*((nx-centre)/(.024+.045*z))**2)
            fade=clamp((ny-far)/.07)*clamp((near-ny)/.18)
            ripple=clamp((l[x,y]-local[x,y]+2)/19)
            water_light=column*fade*(.025+.55*ripple**1.5)*(.78+.22*bright) if direct else 0
            la=sm*sky_light+wm*water_light+lm*land_light
            if zone=='water' and la>.055:stats['water_light']+=1
            if zone=='land' and la>.025:stats['land_light']+=1
            colors=((70,105,157),(186,219,250),(116,151,172))
            weights=(sm*sky_light,wm*water_light,lm*land_light)
            c=tuple(round(sum(weights[j]*colors[j][k] for j in range(3))/max(la,1e-9)) for k in range(3))
            li[x,y]=(*c,round(255*clamp(la,0,.78)))
    shade_uri,shade_bytes=map_uri(shade);light_uri,light_bytes=map_uri(light)
    assert shade_bytes+light_bytes<350000
    print('SEAMLESS_NIGHT_MAP',json.dumps(dict(loc=index,**stats,ambient_max_step=edge,shade_bytes=shade_bytes,light_bytes=light_bytes,source_sha256=hashlib.sha256(raw).hexdigest())))
    return dict(shade=shade_uri,light=light_uri)

def patch(s,pack):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('seamless night anchor',a[:120],s.count(a))
        s=s.replace(a,b,1)
    before={key:source_value(s,key)[1] for key in ('embeddedPhotoPack','waterVisualMasks','lightFrames')}
    masks,_=source_value(s,'waterVisualMasks');moon,_=source_value(s,'moonSceneData')
    maps=[lighting_maps(pack['l'+str(i)],masks[str(i)],moon[i]['moon'],i) for i in range(20)]
    assert sum(len(v) for m in maps for v in m.values())<2500000
    a=s.index('const rosNightLightingMaps=')+len('const rosNightLightingMaps=')
    _,n=json.JSONDecoder().raw_decode(s[a:])
    s=s[:a]+json.dumps(maps,separators=(',',':'))+s[a+n:]
    edit('function rosNightMaskActive(){return s.loc===0&&!lightingCustom}',"""// Seamless night masks v2: one common light field over original and animation.
function rosNightMaskActive(){return !!rosNightLightingMaps[s.loc]&&photoLocation(s.loc)?.src===embeddedPhotoPack['l'+s.loc]?.src}
function lightingTextureWeights(w){return rosNightMaskActive()?[w.day+w.night,w.dawn,w.dusk,0]:[w.day,w.dawn,w.dusk,w.night]}
let nightMaskLocation=-1;""")
    edit(""" if(visible&&!shade._sceneImage){
  setSceneImage(shade,rosNightLightingMaps.shade);
  setSceneImage(light,rosNightLightingMaps.light);
 }""",""" if(visible&&nightMaskLocation!==s.loc){
  const maps=rosNightLightingMaps[s.loc];
  setSceneImage(shade,maps.shade);setSceneImage(light,maps.light);nightMaskLocation=s.loc;
 }""")
    edit("""if(lightingCustom){a.style.opacity=b.style.opacity=c.style.opacity='0';setChangedStyle($('landscapeLight'),'filter',nightAtmosphere(w,true))}else{setChangedStyle($('landscapeLight'),'filter',rosNightMaskActive()?'none':nightAtmosphere(w,false));a.style.opacity=w.dawn?Math.min(1,w.dawn/Math.max(.00001,1-w.dusk-w.night)):0;b.style.opacity=w.dusk?Math.min(1,w.dusk/Math.max(.00001,1-w.night)):0;c.style.opacity=rosNightMaskActive()?0:w.night;if(rosNightMaskActive())b.style.opacity=w.dusk}""","""if(rosNightMaskActive()){
 const [dayWeight,dawnWeight,duskWeight]=lightingTextureWeights(w);
 c.style.opacity=0;
 if(lightingCustom){
  a.style.opacity=b.style.opacity='0';
  setChangedStyle($('landscapeLight'),'filter',w.dawn||w.dusk?nightAtmosphere({...w,night:0},true):'none');
 }else{
  setChangedStyle($('landscapeLight'),'filter','none');
  a.style.opacity=dawnWeight?Math.min(1,dawnWeight/Math.max(.00001,dayWeight+dawnWeight)):0;
  b.style.opacity=duskWeight;
 }
}else if(lightingCustom){a.style.opacity=b.style.opacity=c.style.opacity='0';setChangedStyle($('landscapeLight'),'filter',nightAtmosphere(w,true))}else{setChangedStyle($('landscapeLight'),'filter',nightAtmosphere(w,false));a.style.opacity=w.dawn?Math.min(1,w.dawn/Math.max(.00001,1-w.dusk-w.night)):0;b.style.opacity=w.dusk?Math.min(1,w.dusk/Math.max(.00001,1-w.night)):0;c.style.opacity=w.night}""")
    edit('<div id="rosNightShade" class="rosLightMask" aria-hidden="true"></div><div id="rosNightLight" class="rosLightMask" aria-hidden="true"></div><canvas id="waterFx"></canvas>','<canvas id="waterFx"></canvas><div id="rosNightShade" class="rosLightMask" aria-hidden="true"></div><div id="rosNightLight" class="rosLightMask" aria-hidden="true"></div>')
    edit('lightQuant=[w.day,w.dawn,w.dusk,w.night]','lightQuant=lightingTextureWeights(w)')
    # A location change at the same game minute must invalidate the source weights.
    edit("smoothed=null;baseKey='';maskKey='';ctx.clearRect(0,0,W,H);","smoothed=null;baseKey='';lightMinute=null;lightQuant=null;maskKey='';ctx.clearRect(0,0,W,H);")
    edit('const light=lightState(s.minutes).w,frame=images.length===1?0:[light.day,light.dawn,light.dusk,light.night].indexOf(Math.max(light.day,light.dawn,light.dusk,light.night));','const light=lightState(s.minutes).w,weights=lightingTextureWeights(light),frame=images.length===1?0:weights.indexOf(Math.max(...weights));')
    edit('const light=lightState(s.minutes).w,weights=[light.day,light.dawn,light.dusk,light.night];','const light=lightState(s.minutes).w,weights=lightingTextureWeights(light);')
    edit('naturalMotion:true,leafLayout','naturalMotion:true,lightingSourceWeights:lightQuant,lightingBaseKey:baseKey,leafLayout')
    assert all(source_value(s,k)[1]==v for k,v in before.items()),'Original photos or fishing masks changed'
    print('SEAMLESS_NIGHT_ORIGINALS_UNCHANGED',json.dumps(before))
    return s
