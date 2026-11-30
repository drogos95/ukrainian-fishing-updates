"""Remove misplaced artificial lamps, use photographic soft moon reflections, correct location badge."""
import base64, io, json, math, re
from PIL import Image, ImageFilter, ImageDraw, ImageChops

def reflection_texture(entry, scene, mask):
    old=scene['reflection']
    if not old or not scene['moon']: return None
    mx=scene['moon'][0]
    x0=max(0,mx-.13);x1=min(1,mx+.13)
    y0=max(0,min(v[2] for v in old)-.025)
    y1=min(1,max(v[2] for v in old)+.03)
    with Image.open(io.BytesIO(base64.b64decode(entry['src'].split(',',1)[1]))) as im:
        iw,ih=im.size
        W=144;H=max(32,round(W*(y1-y0)*ih/((x1-x0)*iw)))
        gray=im.convert('L').crop((round(x0*iw),round(y0*ih),round(x1*iw),round(y1*ih))).resize((W,H),Image.Resampling.LANCZOS)
    # Use the actual water's light and shadow texture; not evenly spaced drawn lines.
    soft=gray.filter(ImageFilter.GaussianBlur(.65))
    ambient=gray.filter(ImageFilter.GaussianBlur(5))
    tex=soft.load();avg=ambient.load()
    alpha=Image.new('L',(W,H));a=alpha.load()
    for y in range(H):
        z=y/max(1,H-1);ny=y0+z*(y1-y0)
        fade=(math.sin(math.pi*z)**.65)*(1-.52*z)
        center=mx+.008*math.sin(z*14)+.004*math.sin(z*31)
        spread=.010+.035*z
        for x in range(W):
            nx=x0+x/max(1,W-1)*(x1-x0)
            envelope=math.exp(-.5*((nx-center)/spread)**2)*fade
            detail=max(.10,min(1.35,.58+(tex[x,y]-avg[x,y])/22))
            a[x,y]=round(min(108,108*envelope*detail))
    alpha=alpha.filter(ImageFilter.GaussianBlur(.55))
    wet=Image.new('L',(W,H));d=ImageDraw.Draw(wet)
    def poly(points): return [((x-x0)/(x1-x0)*(W-1),(y-y0)/(y1-y0)*(H-1)) for x,y in points]
    for p in mask['include']:d.polygon(poly(p),fill=255)
    for p in mask['exclude']:d.polygon(poly(p),fill=0)
    wet=wet.filter(ImageFilter.MinFilter(3))
    alpha=ImageChops.multiply(alpha,wet)
    if not alpha.getbbox():return None
    im=Image.new('RGBA',(W,H),(186,218,255,0));im.putalpha(alpha)
    out=io.BytesIO();im.save(out,'WEBP',lossless=True,method=4)
    raw=out.getvalue()
    with Image.open(io.BytesIO(raw)) as check:
        check.load();assert check.mode=='RGBA' and check.getchannel('A').getextrema()[0]==0
    return dict(x=x0,y=y0,w=x1-x0,h=y1-y0,src='data:image/webp;base64,'+base64.b64encode(raw).decode())

def patch(s,pack):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1, ('soft moonlight anchor',a[:120],s.count(a))
        s=s.replace(a,b,1)
    a=s.index('const waterVisualMasks=')+len('const waterVisualMasks=')
    masks,_=json.JSONDecoder().raw_decode(s[a:])
    a=s.index('const moonSceneData=')+len('const moonSceneData=')
    data,n=json.JSONDecoder().raw_decode(s[a:])
    for i,scene in enumerate(data):
        scene['softReflection']=reflection_texture(pack['l'+str(i)],scene,masks[str(i)])
        scene.pop('reflection')
    assert data[0]['softReflection'] and data[6]['softReflection']
    s=s[:a]+json.dumps(data,separators=(',',':'))+s[a+n:]
    start=s.index("   const lamps=el('radialGradient'")
    end=s.index("   const celestial=",start)
    s=s[:start]+s[end:]
    edit("    const glints=el('g',{'data-moon-reflection':'',fill:'none','stroke-linecap':'round'},celestial);\n    for(const [a,b,y,o,w] of scene.reflection)el('path',{d:'M'+px(a)+' '+py(y)+' H'+px(b),stroke:'#c6e0ff','stroke-width':w,'stroke-opacity':o},glints);",
         """    const texture=scene.softReflection;
    if(texture){
     const glints=el('g',{'data-moon-reflection':''},celestial);
     el('image',{x:px(texture.x),y:py(texture.y),width:px(texture.w),height:py(texture.h),href:texture.src,preserveAspectRatio:'none'},glints);
    }""")
    start=s.index('   // Only the known urban promenade:')
    end=s.index("\n  }\n }\n const w=weatherState()",start)
    s=s[:start]+s[end:]
    edit("const w=weatherState().w,sky=root.querySelector('[data-moon-celestial]'),shore=root.querySelector('[data-moon-shore]');","const w=weatherState().w,sky=root.querySelector('[data-moon-celestial]');")
    edit(" if(shore)setChangedStyle(shore,'opacity',(n*(1-w.fog*.45-w.rain*.2)).toFixed(4));\n","")
    # Remove inherited dark stroke/shadow on the pale current-location badge only.
    # Identify any text-generated badge in styles, not the similarly worded location subtitle.
    selectors=[]
    for style in re.findall(r'<style\b[^>]*>([\s\S]*?)</style\s*>',s,re.I):
        for sel,body in re.findall(r'([^{}]+)\{([^{}]*)\}',style):
            if re.search(r'content\s*:\s*["\']Ви тут["\']',body,re.I):
                selectors.extend(v.strip() for v in sel.split(',') if v.strip() and '::' in v)
    css="""
/* Soft moonlight v3: photographic texture, no floating lamps, clean pale badge. */
#panel#panel :is(.loc,[data-location])::after,#panel#panel :is(.loc,[data-location])::before,
#panel#panel :is(.loc,[data-location]) :is([class*="badge" i],[class*="current" i],[class*="here" i],[data-current-badge]){
 text-shadow:none!important;-webkit-text-stroke:0!important;font-weight:600!important;
}
#moonlightScene [data-moon-reflection]{animation:moonWaterShimmer 5s ease-in-out infinite alternate;mix-blend-mode:screen}
@keyframes moonWaterShimmer{from{opacity:.84}to{opacity:1}}
@media(prefers-reduced-motion:reduce){#moonlightScene [data-moon-reflection]{animation:none}}
"""
    if selectors:css+='\n'+','.join(selectors)+'{text-shadow:none!important;-webkit-text-stroke:0!important;font-weight:600!important;}\n'
    # Mark explicit inline badge labels if the game uses markup rather than a pseudo-element.
    s=re.sub(r'(<(?:span|b|em|i|strong)[^<>]*class="[^"]*(?:badge|current|here)[^"]*"[^<>]*)(>Ви тут</(?:span|b|em|i|strong)>)',r'\1 data-current-badge=""\2',s,flags=re.I)
    idx=s.rfind('</style>');assert idx>=0
    print('SOFT_MOONLIGHT',json.dumps({'textures':sum(bool(v['softReflection']) for v in data),'texture_bytes':sum(len(v['softReflection']['src']) for v in data if v['softReflection']),'badge_selectors':selectors}))
    return s[:idx]+css+s[idx:]
