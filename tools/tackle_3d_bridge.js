
const Tackle3D=(()=>{
 let engine=null,failed=false,lastRoute=null,lastPosition='',softwareRequested=false;
 function disable(err){if(err)console.warn('3D tackle fallback',err);try{engine?.dispose()}catch(_){}engine=null;failed=true;lastRoute=null;$('app').classList.remove('tackle3dActive')}
 function route(g){
  if(failed||magnetMode||!g.W||!g.H)return null;
  try{
   if(!engine){engine=createTackleRenderer(softwareRequested);$('scene').insertBefore(engine.V,$('line'));$('app').classList.add('tackle3dActive')}
   if(engine.debug().lost){disable();return null}
   const m=feeder()?'feeder':spinning()?'spin':'float',r=m==='feeder'?s.feederRod:m==='spin'?s.spinRod:s.items.rod,e=activeItem('reel');
   engine.setGear(m,r,e);
   const aim=g.active?clamp(((phase==='spin'&&spinMotion?spinMotion.from[0]:phase==='fight'&&fightMotion?fightMotion.from[0]:x)-.5)*10,-5,5):0;
   const next=engine.sample(g,performance.now(),graphicsMode(),targetFPS(),feeder()&&phase!=='fight'?.54:.34,aim);
   if(!next||!next.points.every(p=>p.every(Number.isFinite))){disable();return null}
   engine.show();lastRoute=next;
   if(phase==='fight'||phase==='spin'||phase==='bite'){
     const pos=[clamp(next.button[0],41,g.W-41),clamp(next.button[1],41,g.H-41)],k=pos.map(n=>n.toFixed(1)).join('|');
     if(k!==lastPosition){lastPosition=k;$('reel').style.left=pos[0]+'px';$('reel').style.top=pos[1]+'px'}
   }
   return {d:next.d,tip:next.tip};
  }catch(err){disable(err);return null}
 }
 function wind(dt,rate){if(engine&&!failed)engine.advance(dt,rate)}
 function debug(){return {...(engine?.debug()||{backend:'legacy'}),failed,route:lastRoute&&{points:lastRoute.points,tip:lastRoute.tip,button:lastRoute.button}}}
 // Only used in regression tests. Both paths share the exact same mesh.
 function testBackend(useSoftware){engine?.dispose();engine=null;failed=false;softwareRequested=!!useSoftware;lastPosition='';lastRoute=null;$('app').classList.remove('tackle3dActive');lastRigLayoutKey='';drawRig()}
 return {route,wind,debug,testBackend};
})();
