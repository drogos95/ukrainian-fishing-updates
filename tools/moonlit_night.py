"""Moonlit night: photo-aligned, weather-aware sky and reflections, no new raster assets."""
import base64, io, json, math, random
from collections import deque
from PIL import Image, ImageFilter

def inside(x,y,poly):
    odd=False
    for (a,b),(c,d) in zip(poly,poly[-1:]+poly[:-1]):
        if (b>y)!=(d>y) and x<(c-a)*(y-b)/(d-b)+a: odd=not odd
    return odd

def composition(pack,masks):
    scenes=[]
    for i in range(20):
        p=pack['l'+str(i)]
        im=Image.open(io.BytesIO(base64.b64decode(p['src'].split(',',1)[1]))).convert('RGB')
        W=180;H=round(W*im.height/im.width);aspect=im.height/im.width
        im=im.resize((W,H),Image.Resampling.LANCZOS)
        pix=im.load();spec=masks[str(i)];limit=min(y for poly in spec['include'] for x,y in poly)
        top=max(1,int(H*min(.40,limit-.025)))
        def candidate(x,y):
            r,g,b=pix[x,y];return (r+g+b)/3>105 and b>=r*.88 and b>=g*.89 and g<1.24*max(1,b)
        sky=set();q=deque((x,0) for x in range(W) if candidate(x,0));sky.update(q)
        while q:
            x,y=q.popleft()
            for a,b in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
                if 0<=a<W and 0<=b<top and (a,b) not in sky and candidate(a,b):
                    sky.add((a,b));q.append((a,b))
        radius=5
        options=[]
        for x in range(int(W*.29),int(W*.71)):
            for y in range(radius+2,min(top-radius,int(H*.19))):
                if all((x+dx,y+dy) in sky for dx,dy in ((0,0),(-radius,0),(radius,0),(0,-radius),(0,radius),(-4,-4),(4,-4),(-4,4),(4,4))):
                    options.append((abs(x/W-.36)*.8+abs(y/H-.075),x,y))
        moon=None;stars=[];reflection=[]
        rng=random.Random(8741+i)
        if options:
            _,x,y=min(options);mx=x/W;my=y/H
            moon=[round(mx,4),round(my,4)]
            pool=sorted((x,y) for x,y in sky if 1<x<W-2 and 1<y<top-1 and (x-mx*W)**2+(y-my*H)**2>115 and all((x+dx,y+dy) in sky for dx,dy in ((1,0),(-1,0),(0,1),(0,-1))))
            rng.shuffle(pool)
            for x,y in pool[:min(48,max(8,len(pool)//180))]:
                stars.append([round(x/W,4),round(y/H,4),round(rng.uniform(.35,1.1),2),round(rng.uniform(.20,.66),2)])
            def wet(x,y):
                return any(inside(x,y,a) for a in spec['include']) and not any(inside(x,y,a) for a in spec['exclude'])
            ys=[v/500 for v in range(15,495) if wet(mx,v/500)]
            if ys:
                start=min(ys);end=min(max(ys),start+.50)
                for j in range(74):
                    yy=start+.01+(end-start)*rng.random()
                    z=(yy-start)/max(.05,end-start)
                    xx=mx+rng.uniform(-1,1)*(.008+.035*z)
                    half=rng.uniform(.002,.012)*(.55+z)
                    if all(wet(u,yy) for u in (xx-half,xx,xx+half)):
                        reflection.append([round(xx-half,4),round(xx+half,4),round(yy,4),round((.12+.42*rng.random())*(1-z*.83),3),round(.45+z*1.3,2)])
        scenes.append(dict(h=round(aspect*1000),moon=moon,stars=stars,reflection=reflection))
    assert len(scenes)==20
    print('MOONLIGHT_SKY_MAP',json.dumps([{'loc':i,'moon':r['moon'],'stars':len(r['stars']),'water':len(r['reflection'])} for i,r in enumerate(scenes)]))
    return scenes

def patch(s,pack):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1, ('moonlit anchor',a[:120],s.count(a))
        s=s.replace(a,b,1)
    start=s.index('const waterVisualMasks=')+len('const waterVisualMasks=')
    masks,_=json.JSONDecoder().raw_decode(s[start:])
    data=composition(pack,masks)
    a=s.index('function nightAtmosphere(w,custom){')
    b=s.index('function applyLighting(){',a)
    s=s[:a]+'const moonSceneData='+json.dumps(data,separators=(',',':'))+';\n'+"""// Moonlit night v2. SVG is aligned to the original photo's cover crop.
function nightAtmosphere(w,custom){
 const n=w.night,d=w.dawn,e=w.dusk;
 const base=custom?'brightness('+(1-n*.60-d*.13-e*.15)+') contrast('+(1+n*.08)+') saturate('+(1-n*.36+e*.12)+')':'brightness('+(1+n*.13)+') contrast('+(1+n*.04)+') saturate('+(1-n*.25)+')';
 if(!n)return custom?base+' sepia('+(e*.43+d*.10)+') hue-rotate(0deg)':'none';
 return base+' grayscale('+(n*.74)+') sepia('+(n*.28+e*.43+d*.10)+') hue-rotate('+(n*168)+'deg) saturate('+(1+n*.65)+')';
}
function moonlightVisibility(n,w){return Math.max(0,n*(1-w.cloud*.94-w.rain-w.fog*.83))}
let moonSceneKey=null;
function updateMoonlight(n){
 const root=$('moonlightScene'),native=photoLocation(s.loc)?.src===embeddedPhotoPack['l'+s.loc]?.src;
 const scene=native?moonSceneData[s.loc]:null,key=native?s.loc:-1;
 if(moonSceneKey!==key){
  moonSceneKey=key;root.replaceChildren();
  if(scene){
   const H=scene.h,px=x=>x*1000,py=y=>y*H;
   root.setAttribute('viewBox','0 0 1000 '+H);
   const el=(tag,attrs,parent=root)=>{const e=document.createElementNS('http://www.w3.org/2000/svg',tag);for(const [k,v] of Object.entries(attrs))e.setAttribute(k,v);parent.append(e);return e};
   const defs=el('defs',{}),halo=el('radialGradient',{id:'moonHaloGradient'},defs);
   for(const [offset,color,alpha] of [[0,'#b9dcff',.42],[.32,'#91b8ed',.20],[1,'#679bd6',0]])el('stop',{offset,'stop-color':color,'stop-opacity':alpha},halo);
   const disk=el('radialGradient',{id:'moonDiskGradient',cx:'.36',cy:'.30',r:'.72'},defs);
   for(const [offset,color] of [[0,'#f8fcff'],[.7,'#dce9ef'],[1,'#9faebd']])el('stop',{offset,'stop-color':color},disk);
   const lamps=el('radialGradient',{id:'shoreLampGradient'},defs);
   for(const [offset,alpha] of [[0,.62],[.25,.32],[1,0]])el('stop',{offset,'stop-color':'#ffc177','stop-opacity':alpha},lamps);
   const celestial=el('g',{'data-moon-celestial':''});
   for(const [x,y,r,o] of scene.stars)el('circle',{cx:px(x),cy:py(y),r,fill:'#e5efff',opacity:o},celestial);
   if(scene.moon){
    const [x,y]=scene.moon,cx=px(x),cy=py(y),r=23;
    el('circle',{cx,cy,r:95,fill:'url(#moonHaloGradient)'},celestial);
    const moon=el('g',{'data-moon-disk':'','transform':'translate('+cx+' '+cy+')'},celestial);
    el('circle',{cx:0,cy:0,r,fill:'url(#moonDiskGradient)'},moon);
    for(const [a,b,c,o] of [[-7,-9,8,.19],[7,3,9,.18],[-9,8,5,.21],[5,-12,4,.17],[14,-4,3,.20],[-1,15,4,.14]])el('circle',{cx:a,cy:b,r:c,fill:'#708396',opacity:o},moon);
    const glints=el('g',{'data-moon-reflection':'',fill:'none','stroke-linecap':'round'},celestial);
    for(const [a,b,y,o,w] of scene.reflection)el('path',{d:'M'+px(a)+' '+py(y)+' H'+px(b),stroke:'#c6e0ff','stroke-width':w,'stroke-opacity':o},glints);
   }
   // Only the known urban promenade: deliberately no lights in/right of the gazebo.
   if(s.loc===0){
    const shore=el('g',{'data-moon-shore':''});
    for(const [x,y] of [[.16,.295],[.38,.291],[.56,.297]]){
     el('circle',{cx:px(x),cy:py(y),r:13,fill:'url(#shoreLampGradient)'},shore);
     el('circle',{cx:px(x),cy:py(y),r:1.8,fill:'#ffe2ac'},shore);
     for(let k=0;k<9;k++){
      const yy=y+.026+k*.006,dx=Math.sin(k*2.1)*.0025,ww=.002+k*.00022;
      if(yy<.39)el('path',{d:'M'+px(x+dx-ww)+' '+py(yy)+' H'+px(x+dx+ww),stroke:'#efaf65','stroke-width':.85,'stroke-opacity':.39*(1-k/10),'stroke-linecap':'round'},shore);
     }
    }
   }
  }
 }
 const w=weatherState().w,sky=root.querySelector('[data-moon-celestial]'),shore=root.querySelector('[data-moon-shore]');
 if(sky)setChangedStyle(sky,'opacity',moonlightVisibility(n,w).toFixed(4));
 if(shore)setChangedStyle(shore,'opacity',(n*(1-w.fog*.45-w.rain*.2)).toFixed(4));
 setChangedStyle(root,'visibility',n>0&&scene?'visible':'hidden');
}
"""+s[b:]
    edit('<canvas id="waterFx"></canvas></div><div id="weatherCloud"', '<canvas id="waterFx"></canvas></div><svg id="moonlightScene" aria-hidden="true" preserveAspectRatio="xMidYMid slice"></svg><div id="weatherCloud"')
    edit("c.style.opacity=w.night}return label}","c.style.opacity=w.night}updateMoonlight(night);return label}")
    old='#landscapeLight::after{content:"";position:absolute;inset:0;z-index:3;pointer-events:none;background:linear-gradient(180deg,rgba(5,12,30,.57) 0%,rgba(9,20,39,.32) 24%,rgba(13,28,45,.14) 48%,rgba(5,14,27,.06) 74%,rgba(2,10,20,.18) 100%);opacity:var(--night-atmosphere,0);transition:opacity .3s linear}'
    edit(old,'''#landscapeLight::after{content:"";position:absolute;inset:0;z-index:3;pointer-events:none;background:linear-gradient(180deg,rgba(1,12,35,.32),rgba(12,41,78,.13) 40%,rgba(8,30,55,.08) 74%,rgba(2,12,28,.19));opacity:var(--night-atmosphere,0);transition:opacity .3s linear}
#moonlightScene{position:absolute;inset:0;width:100%;height:100%;z-index:0;pointer-events:none;visibility:hidden;overflow:hidden}
#moonlightScene [data-moon-celestial],#moonlightScene [data-moon-shore]{transition:opacity .6s linear}
#moonlightScene [data-moon-reflection]{animation:moonWaterShimmer 4s ease-in-out infinite alternate}
@keyframes moonWaterShimmer{from{opacity:.72}to{opacity:1}}
@media(prefers-reduced-motion:reduce){#moonlightScene [data-moon-reflection]{animation:none}}''')
    return s
