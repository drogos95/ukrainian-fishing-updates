
const Tackle3D=(()=>{
 let engine=null,guideLayer=null,guidePath=null,failed=false,lastRoute=null,lastPosition='',softwareRequested=false;
 function clearGuide(){guideLayer?.remove();guideLayer=guidePath=null}
 function disable(err){clearGuide();if(err)console.warn('3D tackle fallback',err);try{engine?.dispose()}catch(_){}engine=null;failed=true;lastRoute=null;$('app').classList.remove('tackle3dActive')}
 function route(g){
  if(failed||magnetMode||!g.W||!g.H)return null;
  try{
   if(!engine){
    engine=createTackleRenderer(softwareRequested);
    const ns='http://www.w3.org/2000/svg';guideLayer=document.createElementNS(ns,'svg');guideLayer.id='tackleGuideLayer';guideLayer.setAttribute('aria-hidden','true');
    guidePath=document.createElementNS(ns,'path');guidePath.id='tackleGuidePath';guidePath.setAttribute('fill','none');guidePath.setAttribute('stroke-linecap','round');guidePath.setAttribute('stroke-linejoin','round');guideLayer.append(guidePath);
    $('scene').insertBefore(guideLayer,$('line'));$('scene').insertBefore(engine.V,$('line'));$('app').classList.add('tackle3dActive');
   }
   if(engine.debug().lost){disable();return null}
   const m=feeder()?'feeder':spinning()?'spin':'float',r=m==='feeder'?s.feederRod:m==='spin'?s.spinRod:s.items.rod,e=activeItem('reel');
   engine.setGear(m,r,e);
   const aim=g.active?clamp(((phase==='spin'&&spinMotion?spinMotion.from[0]:phase==='fight'&&fightMotion?fightMotion.from[0]:x)-.5)*10,-5,5):0;
   const next=engine.sample(g,performance.now(),graphicsMode(),targetFPS(),feeder()&&phase!=='fight'?.54:.34,aim);
   if(!next||!next.points.every(p=>p.every(Number.isFinite))){disable();return null}
   engine.show();lastRoute=next;
   setChangedAttr(guideLayer,'viewBox',`0 0 ${g.W} ${g.H}`);
   setChangedAttr(guidePath,'d',next.d);
   if(phase==='fight'||phase==='spin'||phase==='bite'){
     const pos=[clamp(next.button[0],41,g.W-41),clamp(next.button[1],41,g.H-41)],k=pos.map(n=>n.toFixed(1)).join('|');
     if(k!==lastPosition||parseFloat($('reel').style.left)!==pos[0]||parseFloat($('reel').style.top)!==pos[1]){lastPosition=k;$('reel').style.left=pos[0]+'px';$('reel').style.top=pos[1]+'px'}
   }
   // Keep the water segment above the scene; the guide segment is below the model.
   return {d:'M'+next.tip[0].toFixed(2)+' '+next.tip[1].toFixed(2),tip:next.tip};
  }catch(err){disable(err);return null}
 }
 function wind(dt,rate){if(engine&&!failed)engine.advance(dt,rate)}
 function debug(){return {...(engine?.debug()||{backend:'legacy'}),failed,route:lastRoute&&{points:lastRoute.points,tip:lastRoute.tip,button:lastRoute.button}}}
 // Only used in regression tests. Both paths share the exact same mesh.
 function testBackend(useSoftware){clearGuide();engine?.dispose();engine=null;failed=false;softwareRequested=!!useSoftware;lastPosition='';lastRoute=null;$('app').classList.remove('tackle3dActive');lastRigLayoutKey='';drawRig()}
 return {route,wind,debug,testBackend};
})();
