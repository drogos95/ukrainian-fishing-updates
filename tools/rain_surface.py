"""Cached photographic surface wetness; independent of gameplay and sky artwork."""
from ros_night_masks import source_value

JS=r"""
const wetSurface=$('rainSurfaceFx'),wetSurfaceCtx=wetSurface.getContext('2d');
let wetSurfaceKey='',wetSurfaceCount=0,wetSurfaceKind=[0,0,0],wetSurfaceLevel=0;
const wetMemory=new Float32Array(20);
function wetSurfaceStep(value,rain,dt){
 const q=Math.max(0,Math.min(1,rain||0)),target=q>0?Math.sqrt(q):0;
 return target+(value-target)*Math.exp(-Math.max(0,dt)*(target>value?.20+.42*q:.035));
}
function wetSurfaceLayout(){
 const key=natureKey;
 if(wetSurfaceKey===key)return;
 wetSurfaceKey=key;wetSurfaceCount=0;wetSurfaceKind=[0,0,0];
 const a=skyMask.width,b=skyMask.height;
 wetSurface.width=a;wetSurface.height=b;
 const native=photoLocation(s.loc)?.src===embeddedPhotoPack['l'+s.loc]?.src;
 if(!native||!images[0]?.naturalWidth||!a||!b)return;
 const im=images[0],k=Math.max(a/im.naturalWidth,b/im.naturalHeight),dw=im.naturalWidth*k,dh=im.naturalHeight*k;
 const source=document.createElement('canvas');source.width=a;source.height=b;
 const sc=source.getContext('2d');sc.drawImage(im,(a-dw)/2,(b-dh)/2,dw,dh);
 const rgb=sc.getImageData(0,0,a,b).data,sky=skyCtx.getImageData(0,0,a,b).data,water=mc.getImageData(0,0,W,H).data;
 const result=wetSurfaceCtx.createImageData(a,b),dst=result.data;
 const blocked=(x,y)=>{
  if(x<0||y<0||x>=a||y>=b)return false;
  const sx=Math.min(W-1,Math.floor((x+.5)*W/a)),sy=Math.min(H-1,Math.floor((y+.5)*H/b));
  if(sky[(y*a+x)*4+3]>0)return true;
  // Reject any water mask coverage within the projected pixel footprint.
  const rx=Math.max(1,Math.ceil(W/a*.5)),ry=Math.max(1,Math.ceil(H/b*.5));
  for(let yy=Math.max(0,sy-ry);yy<=Math.min(H-1,sy+ry);yy++)
   for(let xx=Math.max(0,sx-rx);xx<=Math.min(W-1,sx+rx);xx++)
    if(water[(yy*W+xx)*4+3]>0)return true;
  return false;
 };
 const protect=new Uint8Array(a*b);
 for(let y=0;y<b;y++)for(let x=0;x<a;x++)protect[y*a+x]=blocked(x,y)?1:0;
 const at=(x,y)=>x>=0&&x<a&&y>=0&&y<b&&protect[y*a+x];
 const clamp01=v=>Math.max(0,Math.min(1,v));
 for(let y=0;y<b;y++)for(let x=0;x<a;x++){
  if(at(x,y)||at(x-1,y)||at(x+1,y)||at(x,y-1)||at(x,y+1))continue;
  const p=(y*a+x)*4,r=rgb[p],g=rgb[p+1],bl=rgb[p+2],lum=.25*r+.55*g+.20*bl;
  // Avoid ambiguous bright or blue skyline pixels outside the sky matte.
  const v=(y+.5+(dh-b)/2)/dh;
  if(v<.42&&((bl>r+6&&bl>=g)||(Math.min(r,g,bl)>145&&Math.max(r,g,bl)-Math.min(r,g,bl)<44)||(s.loc===0&&r>150&&g>115&&bl>95&&g>=r*.72)))continue;
  const vegetation=g>=r*.96&&g>bl+8,earth=r>bl+14&&g>bl+8;
  const solid=!vegetation&&!earth;
  const u=x/a,yy=y/b;
  const patch=clamp01(.50+.25*Math.sin(u*37+Math.sin(yy*18+s.loc))+.20*Math.sin(yy*31+u*13));
  const stripe=solid?Math.pow(.5+.5*Math.sin(x*.83+Math.sin(x*.12+s.loc)*3),9)*(.3+.7*Math.sin(y*.045+x*.08)**2):0;
  const shine=clamp01((lum-95)/130)*(vegetation?.25:earth?.38:.78)*patch;
  const highlight=shine*.95;
  const shade=(vegetation?13:earth?25:29)+patch*13+stripe*25;
  if(highlight>.46){
   dst[p]=174;dst[p+1]=195;dst[p+2]=202;dst[p+3]=Math.round(20+highlight*42);
  }else{
   dst[p]=13;dst[p+1]=22;dst[p+2]=25;dst[p+3]=Math.round(shade*(.74+lum/510));
  }
  wetSurfaceCount++;wetSurfaceKind[vegetation?0:earth?1:2]++;
 }
 wetSurfaceCtx.putImageData(result,0,0);
}
function wetSurfaceDraw(weather,dt,dark){
 const loc=s.loc;
 wetSurfaceLevel=wetMemory[loc]=wetSurfaceStep(wetMemory[loc],weather.rain,dt);
 if(wetSurfaceLevel>.003)wetSurfaceLayout();
 else if(wetSurfaceKey!==natureKey){wetSurface.width=wetSurface.height=1;wetSurfaceKey='';wetSurfaceCount=0;}
 setChangedStyle(wetSurface,'opacity',(wetSurfaceLevel*(1-.40*dark)).toFixed(3));
}
function wetSurfaceAudit(){
 wetSurfaceLayout();
 const a=wetSurface.width,b=wetSurface.height,rgba=wetSurfaceCtx.getImageData(0,0,a,b).data;
 const sky=skyCtx.getImageData(0,0,a,b).data,water=mc.getImageData(0,0,W,H).data;
 let painted=0,leak=0;
 for(let y=0;y<b;y++)for(let x=0;x<a;x++){
  const p=(y*a+x)*4;if(!rgba[p+3])continue;painted++;
  const sx=Math.min(W-1,Math.floor((x+.5)*W/a)),sy=Math.min(H-1,Math.floor((y+.5)*H/b));
  if(sky[p+3]||water[(sy*W+sx)*4+3])leak++;
 }
 return {painted,leak,count:wetSurfaceCount,kinds:wetSurfaceKind.slice(),level:wetSurfaceLevel,alpha:Number(wetSurface.style.opacity)};
}
"""
def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks','photoSkyMattes')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('rain surface anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    edit('<canvas id="natureFx"', '<canvas id="rainSurfaceFx" aria-hidden="true" style="position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:0;opacity:0"></canvas><canvas id="natureFx"')
    edit('function natureDraw(weather,mode,time=t,force=false){',JS+'\nfunction natureDraw(weather,mode,time=t,force=false){')
    edit(' const plan=naturePlan(time,weather),dark=plan.night;', ' const plan=naturePlan(time,weather),dark=plan.night;\n wetSurfaceDraw(weather,dt,dark);')
    edit('natureSnapshot:', 'wetSurfaceAudit:wetSurfaceAudit,wetSurfaceStep:wetSurfaceStep,natureSnapshot:')
    # The original impact positions, trajectories and safe footprint checks
    # remain unchanged. More candidate sites provide denser surface rings.
    edit('i<180&&rainImpacts.length<32','i<270&&rainImpacts.length<48')
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('RAIN_SURFACE_ASSETS_UNCHANGED',before)
    return s
