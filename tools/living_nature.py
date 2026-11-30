"""Decorative living nature on top of the approved 0.42.3 renderer."""
from ros_night_masks import source_value

NATURE_JS=r'''// Living nature v1: a bounded decorative layer, independent of fishing and saves.
const natureCanvas=$('natureFx'),nc=natureCanvas.getContext('2d'),skyMask=document.createElement('canvas'),skyCtx=skyMask.getContext('2d');
let natureKey='',natureSites=[],natureSky=0,natureLast=-Infinity,natureStats={sites:0,skyPixels:0,events:[],storm:0},natureFogLevel=0,natureCloudLevel=0,naturePrev=-1,natureSkyWidth=0,natureSkyHeight=0;
const natureReduced=window.matchMedia?.('(prefers-reduced-motion: reduce)').matches===true;
function natureWind(weather,time=t){
 const gust=.5+.5*Math.sin(time*.36+s.loc*.71);
 return Math.min(1.25,.66+.21*gust+.20*(weather.cloud||0)+.25*(weather.rain||0));
}
function natureLayout(){
 const key=[maskKey,sourceKey,W,H].join(':');
 if(natureKey===key)return;
 natureKey=key;natureLast=-Infinity;natureSites=[];natureSky=0;naturePrev=s.loc;
 const a=Math.max(1,Math.round(W*.5)),b=Math.max(1,Math.round(H*.5));
 natureCanvas.width=skyMask.width=a;natureCanvas.height=skyMask.height=b;
 natureSkyWidth=a;natureSkyHeight=b;
 if(!images[0]?.naturalWidth)return;
 const photo=photoLocation(s.loc),native=photo?.src===embeddedPhotoPack['l'+s.loc]?.src;
 // Unknown custom photographs do not get inferred plant or sky geometry.
 const wet=mc.getImageData(0,0,W,H).data;
 const wetAt=(x,y)=>x>=0&&x<W&&y>=0&&y<H&&wet[(Math.floor(y)*W+Math.floor(x))*4+3]>=245;
 for(let i=0;i<360&&natureSites.length<20;i++){
  const x=(.12+.76*weatherHash(i*197+s.loc*613+17))*W,y=(.24+.54*weatherHash(i*271+s.loc*997+29))*H;
  const depth=Math.max(.18,Math.min(1,y/H)),r=(6+depth*10)*ratio,ry=r*.32;
  if(![[0,0],[-1,0],[1,0],[0,-1],[0,1],[-.7,-.7],[-.7,.7],[.7,-.7],[.7,.7]].every(([dx,dy])=>wetAt(x+dx*(r+3*ratio),y+dy*(ry+5*ratio))))continue;
  natureSites.push({x:x/W,y:y/H,r:r/W,ry:ry/H});
 }
 if(!native)return;
 const im=images[0],k=Math.max(a/im.naturalWidth,b/im.naturalHeight),dw=im.naturalWidth*k,dh=im.naturalHeight*k;
 skyCtx.drawImage(im,(a-dw)/2,(b-dh)/2,dw,dh);
 const pixels=skyCtx.getImageData(0,0,a,b),rgb=pixels.data,n=a*b,eligible=new Uint8Array(n),seen=new Uint8Array(n),queue=new Int32Array(n);
 // Only top-connected pale or blue sky, never green trees, stone, or water.
 const limit=Math.max(1,Math.min(Math.floor(b*.43),Math.floor((maskBounds?.[0]??H*.30)*b/H)-2));
 for(let y=0;y<limit;y++)for(let x=0;x<a;x++){
  const p=y*a+x,j=p*4,r=rgb[j],g=rgb[j+1],bl=rgb[j+2],mx=Math.max(r,g,bl),mn=Math.min(r,g,bl);
  if((bl>r+12&&bl>=g*.96&&g>67)||(mn>118&&mx-mn<34))eligible[p]=1;
 }
 let head=0,tail=0;
 const push=p=>{if(p>=0&&p<n&&eligible[p]&&!seen[p]){seen[p]=1;queue[tail++]=p}};
 for(let x=0;x<a;x++)push(x);
 while(head<tail){const p=queue[head++],x=p%a; if(x>0)push(p-1);if(x<a-1)push(p+1);push(p-a);push(p+a)}
 const out=skyCtx.createImageData(a,b);
 for(let y=1;y<limit-1;y++)for(let x=1;x<a-1;x++){const p=y*a+x;if(!seen[p])continue;
  const core=seen[p-1]&&seen[p+1]&&seen[p-a]&&seen[p+a];if(!core)continue;
  out.data[p*4]=out.data[p*4+1]=out.data[p*4+2]=255;out.data[p*4+3]=210;natureSky++;
 }
 skyCtx.putImageData(out,0,0);
}
function naturePlan(time,weather){
 const parent=parentWater(s.loc),light=lightState(s.minutes).w,night=light.night,twilight=light.dawn+light.dusk;
 const period=([10,13,9,12,14][parent]||12)/(1+twilight*.35);
 const clock=time+(weatherHash(s.loc*71+11)*period),slot=Math.floor(clock/period),age=clock-slot*period;
 const site=natureSites.length?natureSites[Math.floor(weatherHash(slot*131+s.loc*193+61)*natureSites.length)]:null;
 const kind=weatherHash(slot*37+s.loc*53+8)<.28?'bubble':'splash';
 const duration=kind==='bubble'?3.6:2.8;
 const event=site&&age<duration&&(weather.rain||0)<.70?{...site,kind,q:age/duration}:null;
 // A storm is a rare rainy period, never a new fish-activity or economy state.
 // Full rain in the isolated laboratory previews storms more often.
 const lab=window.__fishingLabIsolated===true;
 const stormAllowed=!natureReduced&&(weather.rain||0)>.72&&(lab||weatherHash(Math.floor(s.permitClock/120)*761+(s.weatherSeed||0)+s.loc*19)<.23);
 const stormPeriod=lab?20:46+weatherHash(s.loc*41+7)*18;
 const stormAge=((time+(lab?0:weatherHash(s.loc*89+23)*stormPeriod))%stormPeriod+stormPeriod)%stormPeriod;
 const storm=stormAllowed&&stormAge>=5&&stormAge<5.58?Math.sin(Math.PI*(stormAge-5)/.58)*.33:0;
 return {event,storm,night,twilight,stormAllowed};
}
function natureDraw(weather,mode,time=t,force=false){
 natureLayout();
 const a=natureCanvas.width,b=natureCanvas.height;
 const step=mode==='eco'?1/10:1/16,dt=Math.min(.3,Math.max(0,time-natureLast));
 if(!force&&time-natureLast<step)return;
 natureLast=time;
 const blend=1-Math.exp(-Math.max(.06,dt)*1.2);
 natureCloudLevel+=((weather.cloud||0)*.80+(weather.rain||0)*.96-natureCloudLevel)*blend;
 natureFogLevel+=((weather.fog||0)-natureFogLevel)*blend;
 nc.clearRect(0,0,a,b);
 const plan=naturePlan(time,weather),dark=plan.night;
 // Soft moving cloud banks, restricted to the cached sky mask.
 const cloud=natureCloudLevel;
 if(natureSky&&cloud>.015){
  const span=a*1.8,drift=time*a*.008*(natureReduced?.25:1);
  for(let i=0;i<5;i++){
   const x=((weatherHash(i*97+s.loc*17)*span+drift)%span+span)%span-a*.4;
   const y=b*(.035+.16*weatherHash(i*57+3)),rx=a*(.26+.16*weatherHash(i*83+11)),ry=b*(.045+.035*weatherHash(i*31+7));
   nc.save();nc.translate(x,y);nc.scale(rx,ry);
   const g=nc.createRadialGradient(0,0,.03,0,0,1);
   g.addColorStop(0,'rgba(224,232,237,'+(cloud*.19*(1-dark*.76))+')');
   g.addColorStop(.54,'rgba(177,190,202,'+(cloud*.12*(1-dark*.65))+')');g.addColorStop(1,'rgba(170,181,194,0)');
   nc.fillStyle=g;nc.fillRect(-1,-1,2,2);nc.restore();
  }
 }
 // A single distant lightning channel with a soft envelope, no full-screen flash.
 if(natureSky&&plan.storm>0){
  const x=a*(.22+.56*weatherHash(Math.floor(time/20)*137+s.loc)),y=b*.018;
  nc.strokeStyle='rgba(223,235,255,'+plan.storm+')';nc.lineWidth=Math.max(.45,a/420);nc.lineJoin='round';
  nc.beginPath();nc.moveTo(x,y);nc.lineTo(x-a*.045,y+b*.035);nc.lineTo(x+a*.018,y+b*.052);nc.lineTo(x-a*.035,y+b*.103);nc.lineTo(x-a*.025,y+b*.14);nc.stroke();
 }
 nc.globalCompositeOperation='destination-in';nc.drawImage(skyMask,0,0);nc.globalCompositeOperation='source-over';
 // Fog drifts slowly across the existing fog layer. The weather opacity
 // and night grade still come from the established game weather system.
 const fog=$('weatherFog');
 if(natureFogLevel>.005||weather.fog>0){
  const p=(Math.sin(time*.045)*.5+.5)*100;
  fog.style.backgroundPosition=p.toFixed(1)+'% 50%, '+(100-p).toFixed(1)+'% 50%';
 }else fog.style.backgroundPosition='50% 50%,50% 50%';
 // Do not compete with the rig or the bite indicator.
 let e=plan.event,events=[];
 if(e&&(phase==='bite'||phase==='fight'||phase==='magnet'||phase==='spin'||$('intro').style.display!=='none'))e=null;
 if(e&&phase!=='idle'){
  const rig=$('floatRig'),rr=rig.getBoundingClientRect(),sr=$('scene').getBoundingClientRect();
  if(rr.width>0&&rr.height>0&&Math.hypot((rr.left+rr.width/2-sr.left)/sr.width-e.x,(rr.top+rr.height/2-sr.top)/sr.height-e.y)<.18)e=null;
 }
 if(e){
  const x=e.x*a,y=e.y*b,q=e.q,r=e.r*a,ry=e.ry*b,fade=Math.sin(Math.PI*Math.min(1,q*1.2))*(1-q)*(.70-dark*.25);
  nc.lineWidth=Math.max(.45,a/440);
  if(e.kind==='splash'){
   for(let j=0;j<2;j++){const p=q-j*.18;if(p<=0||p>=1)continue;
    nc.strokeStyle='rgba(222,235,229,'+(fade*(1-p)*.54)+')';
    nc.beginPath();nc.ellipse(x,y,r*(.20+.80*p),ry*(.20+.80*p),0,0,Math.PI*2);nc.stroke();
   }
   if(q<.25)for(let j=0;j<4;j++){const p=q/.25,dx=(j-1.5)*r*.19;
    nc.fillStyle='rgba(235,244,238,'+(Math.sin(p*Math.PI)*.48*(1-dark*.4))+')';
    nc.beginPath();nc.arc(x+dx*p,y-ry*(.8+Math.abs(dx)/r)*Math.sin(p*Math.PI),Math.max(.45,a/400),0,Math.PI*2);nc.fill();
   }
  }else{
   for(let j=0;j<3;j++){const p=q-j*.16;if(p<=0||p>=.62)continue;const br=Math.max(.5,r*.16*(.5+p));
    nc.strokeStyle='rgba(218,235,231,'+(fade*(1-p)*.62)+')';nc.beginPath();nc.ellipse(x+(j-1)*r*.22,y-j*ry*.22,br,br*.58,0,0,Math.PI*2);nc.stroke();
   }
  }
  events.push({kind:e.kind,x:e.x,y:e.y,r:e.r,ry:e.ry,q});
 }
 natureStats={sites:natureSites.length,skyPixels:natureSky,events,storm:plan.storm,stormAllowed:plan.stormAllowed,cloudLevel:natureCloudLevel,fogLevel:natureFogLevel,wind:natureWind(weather,time),width:a,height:b};
}
'''

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks')}
    def edit(a,b,n=1):
        nonlocal s
        assert s.count(a)==n,('living nature anchor',a[:100],s.count(a))
        s=s.replace(a,b)
    # Preserve the contiguous water / shade / light stack required on iOS.
    edit('<div id="rosNightLight" class="rosLightMask" aria-hidden="true"></div>','<div id="rosNightLight" class="rosLightMask" aria-hidden="true"></div><canvas id="natureFx" aria-hidden="true" style="position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:0"></canvas>')
    edit('let rowsKey=',NATURE_JS+'\n let rowsKey=')
    edit('ctx.restore();drawLeaf(weather,mode);drawGrass(weather,mode)}','ctx.restore();drawLeaf(weather,mode);drawGrass(weather,mode);natureDraw(weather,mode)}')
    edit('leafSnapshot:','natureSnapshot:()=>({stats:natureStats,pixels:nc.getImageData(0,0,natureCanvas.width,natureCanvas.height).data}),naturePlanAt:(time,w)=>naturePlan(time,w),natureSites:()=>natureSites.map(p=>({...p})),leafSnapshot:')
    edit('const strength=Math.min(1.65,.85+weather.cloud*.30+weather.rain*.55);','const strength=Math.min(1.45,natureWind(weather)*1.18);')
    edit('const strength=Math.min(1.25,.85+weather.cloud*.16+weather.rain*.25);','const strength=Math.min(1.25,natureWind(weather)*1.12);')
    # Extend native-photo grass segmentation to green upper foliage; no moving trunks,
    # pale stone, sky, or the reviewed water geometry. Keep the proven grass region.
    edit('for(let y=Math.floor(H*.63);y<H;y++)for(let x=0;x<W;x++){','const native=photoLocation(s.loc)?.src===embeddedPhotoPack["l"+s.loc]?.src;\n  const upperStart=native?Math.floor(H*.12):Math.floor(H*.63);\n  const rawSpec=native?(s.loc===18?shallowSeaAnimationMask:reviewedWaterAnimationMasks[s.loc]):null;\n  for(let y=upperStart;y<H;y++)for(let x=0;x<W;x++){')
    edit('if(xx>.28&&xx<.72)continue;','if(yy>=.63&&xx>.28&&xx<.72)continue;')
    edit('if(!green&&!straw)continue;\n    const edge=Math.max(0,Math.min(1,Math.max(.28-xx,xx-.72)*22,(yy-.63)*12));','''const upper=yy<.63;
    if(upper){
      if(!green||gr<r*1.08||gr<bl*1.28||gr-bl<12)continue;
      const pt=[(x+(dw-W)/2)/dw,(y+(dh-H)/2)/dh];
      if(rawSpec?.include.some(poly=>inside(pt,poly)))continue;
    }else if(!green&&!straw)continue;
    const edge=upper?Math.max(0,Math.min(.54,(yy-.12)*5,(.63-yy)*8)):Math.max(0,Math.min(1,Math.max(.28-xx,xx-.72)*22,(yy-.63)*12));''')
    edit('for(let y=Math.floor(H*.63);y<H;y+=step)for(let x=0;x<W;x+=wide){','for(let y=upperStart;y<H;y+=step)for(let x=0;x<W;x+=wide){')
    edit('const bend=Math.max(.12,Math.min(1,(1-py)*3.8));','const bend=py<.63?.52:Math.max(.12,Math.min(1,(1-py)*3.8));')
    # Existing CSS fog grade is preserved with a slow, horizontally layered haze.
    edit('#weatherFog{background:linear-gradient(180deg,transparent 13%,#c8d5d480 36%,#cedcda50 52%,transparent 88%);opacity:0;transition:opacity 1.4s linear}',
         '#weatherFog{background:radial-gradient(ellipse at 38% 47%,#c8d5d435,transparent 59%),linear-gradient(180deg,transparent 13%,#c8d5d468 36%,#cedcda46 52%,transparent 88%);background-size:175% 100%,130% 100%;opacity:0;transition:opacity 2.4s linear}')
    assert all(source_value(s,k)[1]==v for k,v in before.items()),'Original photo or water geometry changed'
    print('LIVING_NATURE_ORIGINALS_UNCHANGED',before)
    from seamless_foliage import patch as seamless_patch
    return seamless_patch(s)
