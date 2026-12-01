"""First 2.5D scene stage: shared relative depth map, Ros-only visual pilot.

No replacement of photos, water masks, weather layers, save data or controls.
Depth is artistic/relative, not a metric reconstruction of the photographs.
"""
from ros_night_masks import source_value

JS=r'''
// Scene depth v1. A bounded, cached 2.5D surface for future wildlife and sound.
// z=0 foreground, z=1 far plane; all inputs use normalized scene coordinates.
const sceneDepthCanvas=$('sceneDepthFx'),sceneDepthCtx=sceneDepthCanvas.getContext('2d');
const sceneDepthScratch=document.createElement('canvas'),sceneDepthSC=sceneDepthScratch.getContext('2d',{willReadFrequently:true});
const sceneDepthHorizonProfiles=__DEPTH_PROFILES__;
const sceneDepthKinds=['ground','water','sky','plant'];
let sceneDepthCache=null;
const sceneDepthClamp=(v,a=0,b=1)=>Math.max(a,Math.min(b,v));
function sceneDepthHorizon(u){
 const h=sceneDepthHorizonProfiles[s.loc]||sceneDepthHorizonProfiles[0],p=sceneDepthClamp(u)*10,i=Math.min(9,Math.floor(p));
 const v=h[i]+(h[i+1]-h[i])*(p-i);
 // No visible sky does not mean that the vanishing point is on the top edge.
 return v>0?sceneDepthClamp(v,.10,.60):.30;
}
function sceneDepthSway(time,depth,weather){
 // Ros pilot: a gentle depth-relative offset within the existing, pinned
 // vegetation deformation. Never translate the photo, water or HUD.
 if(s.loc!==0||natureReduced||!nativePlants())return 0;
 const near=sceneDepthClamp(depth);
 return ratio*near*.72*Math.sin(time*.38)*(1-(weather.fog||0)*.5);
}
function sceneDepthLayout(){
 const photo=images[0],native=nativePlants();
 const key=[natureKey,W,H,s.loc,native].join(':');
 if(sceneDepthCache?.key===key)return sceneDepthCache;
 if(!W||!H||!photo?.naturalWidth||!native){
  sceneDepthCache=null;sceneDepthCtx.clearRect(0,0,sceneDepthCanvas.width,sceneDepthCanvas.height);
  return null;
 }
 // At most 24,576 cells; three readbacks only when the scene/viewport changes.
 const a=Math.max(12,Math.min(128,Math.round(W/4))),b=Math.max(12,Math.min(192,Math.round(H/4)));
 sceneDepthScratch.width=sceneDepthCanvas.width=a;
 sceneDepthScratch.height=sceneDepthCanvas.height=b;
 const read=canvas=>{
  sceneDepthSC.clearRect(0,0,a,b);sceneDepthSC.imageSmoothingEnabled=true;
  sceneDepthSC.drawImage(canvas,0,0,a,b);return sceneDepthSC.getImageData(0,0,a,b).data;
 };
 const wet=read(mc.canvas),sky=read(skyMask);
 sceneDepthSC.clearRect(0,0,a,b);
 const k=Math.max(W/photo.naturalWidth,H/photo.naturalHeight),
 dw=photo.naturalWidth*k*a/W,dh=photo.naturalHeight*k*b/H;
 sceneDepthSC.drawImage(photo,(a-dw)/2,(b-dh)/2,dw,dh);
 const rgb=sceneDepthSC.getImageData(0,0,a,b).data;
 const z=new Uint8Array(a*b),kind=new Uint8Array(a*b),counts=[0,0,0,0];
 const grade=sceneDepthCtx.createImageData(a,b);
 for(let y=0;y<b;y++)for(let x=0;x<a;x++){
  const n=y*a+x,j=n*4,u=(x+.5)/a,v=(y+.5)/b,[pu,pv]=plantUV(u,v);
  const horizon=sceneDepthHorizon(pu);
  const plane=sceneDepthClamp(1-(pv-horizon)/Math.max(.15,1-horizon));
  const vegetation=plantPixel(pu,pv,rgb[j],rgb[j+1],rgb[j+2]);
  let type=0,d=sceneDepthClamp(.10+.86*plane);
  // Water first: do not reinterpret reflected vegetation as shore geometry.
  if(wet[j+3]>=96){type=1;d=sceneDepthClamp(.06+.88*plane)}
  else if(sky[j+3]>=96){type=2;d=1}
  else if(vegetation){type=3;d={near:.13,mid:.51,far:.87}[vegetation.depth]}
  kind[n]=type;z[n]=Math.round(255*d);counts[type]++;
  // First visual pilot: only soft aerial perspective on distant land/trees.
  // Sky/water stay under the already approved weather/lighting renderers.
  if(s.loc===0&&(type===0||type===3)&&d>.50){
   const alpha=Math.round(15*Math.pow(sceneDepthClamp((d-.50)/.50),1.6));
   grade.data[j]=177;grade.data[j+1]=196;grade.data[j+2]=200;grade.data[j+3]=alpha;
  }
 }
 sceneDepthCtx.putImageData(grade,0,0);
 sceneDepthCache={key,location:s.loc,a,b,z,kind,counts};
 return sceneDepthCache;
}
function sceneDepthAt(x,y){
 if(!Number.isFinite(x)||!Number.isFinite(y))return null;
 const m=sceneDepthCache;
 if(!m||m.location!==s.loc)return null;
 const u=sceneDepthClamp(x),v=sceneDepthClamp(y);
 const i=Math.min(m.b-1,Math.floor(v*m.b))*m.a+Math.min(m.a-1,Math.floor(u*m.a));
 const z=m.z[i]/255;
 return {x:u,y:v,z,kind:sceneDepthKinds[m.kind[i]],scale:1/(1+3.5*z)};
}
function sceneDepthProject(x,y,size=1){
 const p=sceneDepthAt(x,y);
 if(!p||!Number.isFinite(size)||size<0)return null;
 return {...p,screenX:p.x*W,screenY:p.y*H,screenSize:size*p.scale*ratio,
  sortY:p.y,sortDepth:p.z};
}
function sceneDepthFrame(weather){
 const m=sceneDepthLayout();
 const night=lightState(s.minutes).w.night;
 const opacity=m&&s.loc===0?Math.max(0,(1-night*.95)*(1-sceneDepthClamp(weather.fog||0))*(1-.50*sceneDepthClamp(weather.rain||0))):0;
 const next=opacity.toFixed(3);
 if(sceneDepthCanvas.style.opacity!==next)sceneDepthCanvas.style.opacity=next;
}
function sceneDepthAudit(){
 natureLayout();const m=sceneDepthLayout();
 if(!m)return null;
 return {location:m.location,width:m.a,height:m.b,counts:m.counts.slice(),
  cells:m.z.length,valid:m.z.length===m.kind.length&&m.counts.reduce((a,b)=>a+b,0)===m.z.length,
  pilot:m.location===0,relative:true};
}
'''
def patch(s):
    keys=('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks')
    before={k:source_value(s,k)[1] for k in keys}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('scene depth anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    edit('<canvas id="natureFx"', '<canvas id="sceneDepthFx" aria-hidden="true" style="position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:0;opacity:0"></canvas><canvas id="natureFx"')
    from photo_sky_mattes import CAPS
    import json
    profiles=json.dumps([[v/640 for v in row] for row in CAPS],separators=(',',':'))
    edit('function natureLayout(){',JS.replace('__DEPTH_PROFILES__',profiles)+'\nfunction natureLayout(){')
    import re
    s,n=re.subn(r'(function natureDraw\([^)]*\)\s*\{\s*natureLayout\(\);)',r'\1sceneDepthFrame(weather);',s,count=1)
    assert n==1,'scene depth draw anchor'
    edit('natureSnapshot:', 'sceneDepthAudit:sceneDepthAudit,sceneDepthAt:sceneDepthAt,sceneDepthProject:sceneDepthProject,sceneDepthSwayAt:sceneDepthSway,natureSnapshot:')
    edit('sum+=q*amp*d*strength;weights+=q;', 'sum+=q*amp*d*strength+q*sceneDepthSway(time,amp,weather)/Math.max(1,ratio);weights+=q;')
    assert all(source_value(s,k)[1]==v for k,v in before.items()),'Original scene assets changed'
    print('SCENE_DEPTH_V1_ORIGINAL_ASSETS_UNCHANGED',before)
    return s
