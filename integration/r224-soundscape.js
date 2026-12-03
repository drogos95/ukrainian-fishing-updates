/* r224 audio core: isolated Web Audio buses, bounded voices and smooth positional gain.
   Procedural sources are placeholders for reviewed natural recordings. */
(function(root){
'use strict';
const clamp=(n,a=0,b=1)=>Math.min(b,Math.max(a,Number.isFinite(n)?n:a));
function createSoundscape({contextFactory,random=Math.random}={}){
 let ctx=null,master=null,buses={},loops=new Map(),voices=new Set(),buffers=new Map(),disposed=false;
 const volume={nature:.55,tackle:.75,master:1};
 const factory=contextFactory||(()=>new (root.AudioContext||root.webkitAudioContext)());
 const profiles={
  river:[470,.8],lake:[210,.4],sea:[310,.8],wind:[680,.65],rain:[1800,.8],
  reeds:[2300,.7],bird:[2100,.24],frog:[220,.38],insect:[3700,.32],
  splash:[950,.42],cast:[1250,.32],reel:[840,.15],drag:[1500,.18],thunder:[95,1.9]
 };
 function smooth(param,v,secs=.08){const t=ctx.currentTime;param.cancelScheduledValues(t);param.setTargetAtTime(v,t,secs);}
 function bus(name){const n=ctx.createGain();n.gain.value=volume[name];n.connect(master);return n}
 async function unlock(){
  if(disposed)return false;
  if(!ctx){try{ctx=factory();master=ctx.createGain();master.gain.value=volume.master;master.connect(ctx.destination);buses={nature:bus('nature'),tackle:bus('tackle')}}catch(e){return false}}
  try{if(ctx.state==='suspended'||ctx.state==='interrupted')await ctx.resume();return ctx.state==='running'}catch(e){return false}
 }
 function setVolume(name,v){if(!(name in volume))return;volume[name]=clamp(v);if(ctx&&master)smooth(name==='master'?master.gain:buses[name].gain,volume[name]);}
 function buffer(name,loop){
  const key=name+':'+loop;if(buffers.has(key))return buffers.get(key);
  const [freq,dur]=profiles[name],rate=ctx.sampleRate,frames=Math.ceil(rate*(loop?4:dur)),b=ctx.createBuffer(1,frames,rate),d=b.getChannelData(0);
  let low=0,slow=0,phase=0;const a=Math.exp(-2*Math.PI*freq/rate);
  for(let i=0;i<frames;i++){
   const t=i/rate,w=random()*2-1;low=a*low+(1-a)*w;slow=.998*slow+.002*w;
   let x=low,env=loop?1:Math.min(1,t/.012)*Math.pow(Math.max(0,1-i/frames),1.7);
   if(name==='sea')x=(low*.9+slow*3)*(.6+.35*Math.sin(t*1.6));
   if(name==='lake')x=(low*.6+slow*2)*(.65+.25*Math.sin(t*3.1));
   if(name==='river')x=low*.7+slow*2;
   if(name==='wind'||name==='thunder')x=low*.6+slow*4;
   if(name==='rain'||name==='reeds')x=(w-low)*(.45+.4*Math.abs(slow)*10);
   if(name==='bird'||name==='frog'||name==='insect'){
     phase+=2*Math.PI*freq*(1+.13*Math.sin(t*18))/rate;
     const pulse=.55+.45*Math.sin(t*(name==='insect'?110:24))**2;
     x=(Math.sin(phase)+.19*Math.sin(phase*2))*pulse*.45;
   }
   if(name==='reel'||name==='drag')x=(w-low)*Math.pow(Math.max(0,Math.sin(t*(name==='drag'?170:95))),7);
   if(name==='splash')x=low*.8+(w-low)*Math.exp(-t*18)*.4;
   // Loop boundaries fade only a few milliseconds, avoiding clicks.
   if(loop)env=Math.min(1,i/(rate*.012),(frames-1-i)/(rate*.012));
   d[i]=clamp(x*env,-1,1)*.55;
  }
  buffers.set(key,b);return b;
 }
 function make(name,group,loop,level,pan,depth){
  if(!ctx||ctx.state!=='running'||!profiles[name]||!buses[group])return null;
  const source=ctx.createBufferSource(),gain=ctx.createGain(),p=ctx.createStereoPanner?ctx.createStereoPanner():null;
  source.buffer=buffer(name,loop);source.loop=loop;gain.gain.value=0;source.connect(gain);
  if(p){gain.connect(p);p.connect(buses[group]);p.pan.value=clamp(pan,-1,1)}else gain.connect(buses[group]);
  const voice={source,gain,p,group,name,loop};voice.level=level;voice.depth=depth;
  source.onended=()=>{voices.delete(voice);source.disconnect();gain.disconnect();p?.disconnect();};
  source.start();position(voice,level,pan,depth);return voice;
 }
 function position(v,level,pan,depth){v.level=clamp(level);v.depth=clamp(depth);smooth(v.gain.gain,v.level*(.22+.78*v.depth*v.depth));if(v.p)smooth(v.p.pan,clamp(pan,-1,1));}
 function stop(v){if(!v)return;try{smooth(v.gain.gain,0,.035);v.source.stop(ctx.currentTime+.16)}catch(e){}}
 function ambient({water='lake',wind=0,rain=0,reeds=0,active=true}={}){
  if(!ctx||ctx.state!=='running')return;
  const wanted=active?{[water]:.48,wind:clamp(wind)*.42,rain:clamp(rain)*.65,reeds:clamp(reeds)*.16}:{};
  for(const [name,v] of loops)if(!(name in wanted)||wanted[name]<=.005){stop(v);loops.delete(name)}
  for(const [name,level] of Object.entries(wanted)){if(!profiles[name]||level<=.005)continue;let v=loops.get(name);if(v)position(v,level,0,1);else{v=make(name,'nature',true,level,0,1);if(v)loops.set(name,v)}}
 }
 function emit(name,{group=['bird','frog','insect','thunder'].includes(name)?'nature':'tackle',level=.65,pan=0,depth=1}={}){
  if(voices.size>=12||disposed)return false;
  const v=make(name,group,false,level,pan,depth);if(!v)return false;voices.add(v);return true;
 }
 function silence(){if(!ctx)return;for(const v of loops.values())stop(v);loops.clear();for(const v of voices)stop(v);voices.clear();}
 async function dispose(){if(disposed)return;silence();disposed=true;if(ctx&&ctx.state!=='closed')await ctx.close();buffers.clear();}
 return {unlock,setVolume,ambient,emit,silence,dispose,debug:()=>({state:ctx?.state||'locked',loops:[...loops.keys()],voices:voices.size,bufferCount:buffers.size,volume:{...volume}})};
}
root.createR224Soundscape=createSoundscape;
})(globalThis);
