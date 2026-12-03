/* r224 stage 2: reuse the existing LakeAudio context, never duplicate old beds.
   Prototype voices; recorded nature assets will replace procedural buffers later. */
(function(root){
 let sound=null,context=null,nextAt=0,lastVolume=-1,lastLoc=-1,seen=new WeakMap(),played=0,last=null;
 const types={songbird:'bird',bird:'bird',gull:'bird',frog:'frog',dragonfly:'insect',duck:'bird'};
 const levels={songbird:.48,bird:.24,gull:.34,frog:.46,dragonfly:.09,duck:.25};
 function bind(ac){if(context===ac)return;context=ac;sound=root.createR224Soundscape({contextFactory:()=>ac});sound.unlock().catch(()=>{});}
 function observe(entity,pose,env){
  if(!sound||context?.state!=='running'||!env.active||env.hidden||env.volume<=0)return false;
  const kind=pose?.kind,name=types[kind],now=env.now;if(!name||!Number.isFinite(now)||!Number.isFinite(pose.u)||!Number.isFinite(pose.depth)||!Number.isFinite(pose.distance))return false;
  if(env.loc!==lastLoc){lastLoc=env.loc;seen=new WeakMap();nextAt=now+300;return false;}
  if(now<nextAt||(seen.get(entity)||0)>now)return false;
  if(env.volume!==lastVolume){lastVolume=env.volume;sound.setVolume('nature',env.volume);}
  const pan=Math.max(-1,Math.min(1,(pose.u-.5)*1.6)),depth=1/(1+.075*Math.max(0,pose.distance-2)),level=levels[kind]*(env.menu?.5:1);
  if(!sound.emit(name,{group:'nature',pan,depth,level}))return false;
  seen.set(entity,now+5500+Math.random()*5500);nextAt=now+1800+Math.random()*1800;played++;last={kind,name,pan,depth,level,loc:env.loc};return true;
 }
 function mute(){sound?.silence();}
 function volume(v){if(sound){lastVolume=v;sound.setVolume('nature',v);if(v===0)mute();}}
 root.R224WildlifeAudio={bind,observe,mute,volume,debug:()=>({played,last,engine:sound?.debug()||null})};
})(globalThis);
