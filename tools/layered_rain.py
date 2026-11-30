"""Depth-aware rain sprites and water-only impact rings, reusing the existing RAF."""
from ros_night_masks import source_value

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps')}
    a=s.index('function rainDraw(')
    b=s.index("let rowsKey='',rows=[],weatherKey='',cachedWeather=null;",a)
    s=s[:a]+"""// Layered rain v1: soft, tapered drops in three depth planes.
const rainPlanes=[
 {count:44,speed:145,length:12,width:1.0,alpha:.23},
 {count:36,speed:250,length:22,width:1.65,alpha:.38},
 {count:16,speed:385,length:36,width:2.4,alpha:.32}
];
let rainSprites=null,rainParticles=null,rainImpacts=[],rainImpactKey='',rainStats={level:0,counts:[0,0,0],rings:[]};
function prepareRainSprites(){
 if(rainSprites)return;
 rainSprites=rainPlanes.map((p,j)=>{
  const c=document.createElement('canvas');c.width=24;c.height=64;
  const g=c.getContext('2d');
  const x=12,y=3,ex=12,ey=60;
  const fade=g.createLinearGradient(x,y,ex,ey);
  for(const [at,alpha] of [[0,0],[.23,.13],[.64,.42],[.91,.96],[1,0]])fade.addColorStop(at,'rgba(208,226,240,'+alpha+')');
  g.strokeStyle=fade;g.lineCap='round';
  // Soft optical fringe, tapered bright core and no uniform hard line.
  g.globalAlpha=.20;g.lineWidth=10+j*2;g.beginPath();g.moveTo(x,y);g.lineTo(ex,ey);g.stroke();
  g.globalAlpha=.52;g.lineWidth=5+j;g.beginPath();g.moveTo(x,y);g.lineTo(ex,ey);g.stroke();
  g.globalAlpha=1;g.fillStyle=fade;g.beginPath();g.moveTo(x,y);g.quadraticCurveTo(x+2,34,x+3,54);g.quadraticCurveTo(x,63,x-3,54);g.quadraticCurveTo(x-2,34,x,y);g.fill();
  return c;
 });
 rainParticles=rainPlanes.map((p,j)=>Array.from({length:p.count},(_,i)=>{
  const id=i+j*131;return {x:weatherHash(id*173+19),y:weatherHash(id*317+41),v:.70+.65*weatherHash(id*71+91),size:.65+.68*weatherHash(id*197+11),alpha:.55+.45*weatherHash(id*47+7)};
 }));
}
function rainImpactSites(){
 const key=[s.loc,W,H,sceneDim[0],sceneDim[1],photoLocation(s.loc)?.src===embeddedPhotoPack['l'+s.loc]?.src].join(':');
 if(key===rainImpactKey)return rainImpacts;
 rainImpactKey=key;rainImpacts=[];
 // Test the whole maximum footprint against the actual wet area. Do not
 // use the fishing geometry to shade the scene or paint a visible polygon.
 for(let i=0;i<180&&rainImpacts.length<32;i++){
  const x=.025+.95*weatherHash(i*197+s.loc*17+13),y=.12+.84*weatherHash(i*271+s.loc*43+19);
  const depth=Math.max(.12,Math.min(1,(y-.20)/.80));
  const r=(3.4+depth*8)*ratio,ry=r*(.20+.17*depth);
  if(![[0,0],[-1,0],[1,0],[0,-1],[0,1],[-.72,-.72],[-.72,.72],[.72,-.72],[.72,.72]].every(([dx,dy])=>waterAt(x+dx*(r+2)/W,y+dy*(ry+2)/H)))continue;
  rainImpacts.push({x,y,r,ry,phase:weatherHash(i*61+3),period:.65+.65*weatherHash(i*29+9)});
 }
 return rainImpacts;
}
function rainDraw(dt,w){
 const previous=rainLevel;
 rainLevel+=(Math.max(0,Math.min(1,w.rain||0))-rainLevel)*(1-Math.exp(-Math.max(0,dt)*3.5));
 if(rainLevel<.008){rainLevel=0;if(previous>0)rc.clearRect(0,0,W,H);rainStats={level:0,counts:[0,0,0],rings:[]};return}
 rc.clearRect(0,0,W,H);prepareRainSprites();
 const dark=lightState(s.minutes).w.night,mode=graphicsMode(),budget=mode==='eco'?.48:mode==='high'?1:.75;
 const wind=.07+.12*weatherHash(s.loc*19+11)+.035*Math.sin(t*.55);
 const counts=[0,0,0],rings=[];
 rc.save();rc.imageSmoothingEnabled=true;
 // Water impacts are drawn first, so foreground drops can pass in front.
 const sites=rainImpactSites(),limit=Math.ceil(sites.length*budget*rainLevel);
 for(let i=0;i<limit;i++){
  const p=sites[i],age=(t/p.period+p.phase)%1;
  if(age>.80)continue;
  const q=age/.80,scale=.14+.86*q,x=p.x*W,y=p.y*H;
  const alpha=rainLevel*(1-q)**1.55*(.32-dark*.10);
  rc.strokeStyle='rgba(195,219,234,'+alpha+')';rc.lineWidth=Math.max(.65,ratio*.85);
  rc.beginPath();rc.ellipse(x,y,p.r*scale,p.ry*scale,0,0,Math.PI*2);rc.stroke();
  if(q>.20&&q<.72){
   rc.strokeStyle='rgba(225,237,245,'+(alpha*.40)+')';
   rc.beginPath();rc.ellipse(x,y,p.r*scale*.61,p.ry*scale*.61,0,0,Math.PI*2);rc.stroke();
  }
  if(q<.17){
   rc.fillStyle='rgba(229,240,249,'+(alpha*.90)+')';
   rc.beginPath();rc.ellipse(x,y-ratio*(1-q/.17),Math.max(.55,ratio*.85),Math.max(.5,ratio*.5),0,0,Math.PI*2);rc.fill();
  }
  rings.push([p.x,p.y,p.r*scale/W,p.ry*scale/H]);
 }
 for(let j=0;j<3;j++){
  const p=rainPlanes[j],particles=rainParticles[j],count=Math.max(1,Math.round(p.count*budget*rainLevel));
  const margin=48*ratio,spanX=W+2*margin,spanY=H+2*margin;
  for(let i=0;i<count;i++){
   const d=particles[i],speed=p.speed*d.v*ratio;
   const x=((d.x*spanX+t*speed*wind)%spanX+spanX)%spanX-margin;
   const y=((d.y*spanY+t*speed)%spanY+spanY)%spanY-margin;
   const length=p.length*d.size*ratio,ww=Math.max(1.5,p.width*d.size*ratio*3.8);
   rc.globalAlpha=p.alpha*d.alpha*rainLevel*(1-dark*.26);
   rc.save();rc.translate(x,y);rc.rotate(-wind);
   rc.drawImage(rainSprites[j],-ww/2,-length,ww,length);rc.restore();
   counts[j]++;
  }
 }
 rc.restore();
 rainStats={level:rainLevel,counts,rings};
}
 """+s[b:]
    anchor='naturalMotion:true,lightingSourceWeights:lightQuant,lightingBaseKey:baseKey,leafLayout'
    assert s.count(anchor)==1
    s=s.replace(anchor,'naturalMotion:true,rainDepth:rainStats,lightingSourceWeights:lightQuant,lightingBaseKey:baseKey,leafLayout',1)
    # Expose read-only rendered pixels for regression; no pixel read in normal rendering.
    anchor='lightingBaseKey:baseKey,leafLayout'
    assert s.count(anchor)==1
    # Attach a diagnostic function to WaterFX's return object without relying on other fields.
    anchor='return {'
    # Existing leafSnapshot is a uniquely named exported diagnostic.
    key='leafSnapshot:'
    assert s.count(key)==1
    s=s.replace(key,"rainSnapshot:()=>({width:W,height:H,pixels:rc.getImageData(0,0,W,H).data}),"+key,1)
    assert all(source_value(s,k)[1]==v for k,v in before.items()),'Photo or lighting assets changed'
    print('LAYERED_RAIN_ORIGINALS_UNCHANGED',before)
    return s
