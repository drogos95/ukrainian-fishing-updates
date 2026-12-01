
// Use the actual game renderer, including its meshes and projected guide route.
const roster={float:['Бамбукова 3 м','Flagman Start','Salmo Classic','Mikado River','Shimano Carp','Daiwa Sea'],spin:['Ultralight','Light','Medium','Medium Heavy','Heavy','Морський'],feeder:['Picker 2,7 м','Medium Feeder 3,6 м','Heavy Feeder 3,9 м','Extra Heavy 4,2 м']};
const reelNames=['Стартова 1000','Flagman 2000','Salmo 3000','Shimano 4000','Daiwa 6000','Морська 10000'];
const gearMode=$('gearMode'),gearRod=$('gearRod'),gearReel=$('gearReel');
function options(el,names){el.replaceChildren(...names.map((n,i)=>new Option(n,String(i))))}
options(gearRod,roster.float);options(gearReel,reelNames);
gearMode.onchange=()=>{options(gearRod,roster[gearMode.value]);invalidateRod()};
gearRod.onchange=gearReel.onchange=()=>invalidateRod();
let rig=null,route=null,sampleAt=-Infinity,rigKey='',action='idle',elapsed=0,landed=false,lastFloat={x:.46,y:.72},actionFrom={x:.46,y:.72};
function invalidateRod(){sampleAt=-Infinity;route=null;rigKey=''}
const mix=(a,b,t)=>a+(b-a)*t,clamp01=x=>Math.max(0,Math.min(1,x)),smooth=x=>{x=clamp01(x);return x*x*(3-2*x)};
function pose(name,time){
 // A rigid hand pivot rotates the entire real rod and reel, rather than
 // translating the tip in a straight thrust. The engine supplies tip flex.
 if(name==='cast'){
  if(time<.40)return {angle:mix(0,48,smooth(time/.40)),bend:mix(0,-.025,smooth(time/.40)),progress:0,phase:'backswing'};
  if(time<.67){const q=smooth((time-.40)/.27);return {angle:mix(48,-34,q),bend:mix(-.025,.045,q),progress:clamp01((time-.54)/.13)*.22,phase:'forward'};}
  if(time<1.44){const q=clamp01((time-.67)/.77);return {angle:-34*(1-smooth(q))+Math.sin(q*17)*4*(1-q),bend:.045*Math.exp(-5*q)*Math.cos(q*18),progress:.22+.78*smooth(q),phase:'flight'};}
  return {angle:0,bend:0,progress:1,phase:'settled'};
 }
 if(name==='hook'){
  if(time<.15){const q=1-Math.pow(1-clamp01(time/.15),3);return {angle:mix(0,36,q),bend:mix(0,.041,q),progress:q,phase:'lift'};}
  if(time<.31)return {angle:36,bend:.041,progress:1,phase:'hold'};
  const q=smooth((time-.31)/.50);return {angle:36*(1-q),bend:.041*(1-q),progress:1-q,phase:'recover'};
 }
 return {angle:0,bend:0,progress:1,phase:'idle'};
}
function startAction(name){
 action=name;elapsed=0;actionFrom={...lastFloat};$('status').textContent=name==='cast'?'Закидання':'Підсікання';
}
$('cast').onclick=()=>startAction('cast');$('hook').onclick=()=>startAction('hook');
$('reset').addEventListener('click',()=>{action='idle';elapsed=0;lastFloat={x:.46,y:.72};landed=false});
function drawRod(t,dt,w,h){
 if(!rig){try{rig=createTackleRenderer(false)}catch(e){rig=createTackleRenderer(true)}}
 if(rig.debug().lost){rig.dispose();rig=createTackleRenderer(true);invalidateRod()}
 const cw=Math.max(1,c.clientWidth),ch=Math.max(1,c.clientHeight),sx=w/cw,sy=h/ch;
 if(action!=='idle')elapsed+=dt;
 const p=pose(action,elapsed);
 // Reduce idle sway dramatically. Use the same transform for the meshes and
 // all line guide points. Sample the genuine renderer at a capped frame rate.
 const angle=p.angle+(reduced?0:Math.sin(t*.0011)*.48)+cx*.85;
 const bend=cw*p.bend+(reduced?0:Math.sin(t*.0015)*cw*.0006);
 const mode=gearMode.value,r=+gearRod.value,e=+gearReel.value,key=[cw,ch,mode,r,e].join(':');
 if(!route||key!==rigKey||t-sampleAt>=34){
  rig.setGear(mode,r,e);
  route=rig.sample({W:cw,H:ch,bend},t,'auto',30,.34,0);
  rigKey=key;sampleAt=t;
 }
 if(!route)return;
 const [vw,vh,oy]=rig.debug().view;
 const pivot=route.grip,rad=angle*Math.PI/180,co=Math.cos(rad),si=Math.sin(rad);
 const map=([x,y])=>[pivot[0]+co*(x-pivot[0])-si*(y-pivot[1]),pivot[1]+si*(x-pivot[0])+co*(y-pivot[1])];
 const points=route.points.map(map),tip=points.at(-1);
 // Release launches the tackle away from the player, then settles at the
 // water target. A hook lifts and tightens the line instead of stabbing.
 let fx=lastFloat.x,fy=lastFloat.y;
 if(action==='cast'){
  const q=p.progress;
  fx=mix(actionFrom.x,.43,q);fy=mix(actionFrom.y,.57,q)-.09*Math.sin(Math.PI*q);
 }else if(action==='hook'){fx=actionFrom.x;fy=actionFrom.y-.025*p.progress}
 else fy+=(reduced?0:Math.sin(t*.002)*.0009);
 const float={x:fx*cw,y:fy*ch};
 if(action==='cast'&&elapsed>=1.44){lastFloat={x:.43,y:.57};landed=true;action='idle';$('status').textContent='Снасть у воді'}
 else if(action==='hook'&&elapsed>=.81){action='idle';$('status').textContent='Спокій'}
 ctx.save();ctx.scale(sx,sy);
 // Guide segment behind the model; the free segment starts at its true tip.
 ctx.strokeStyle='rgba(225,235,218,.77)';ctx.lineWidth=.75;ctx.lineJoin='round';ctx.beginPath();
 points.forEach(([x,y],i)=>i?ctx.lineTo(x,y):ctx.moveTo(x,y));ctx.stroke();
 ctx.save();ctx.translate(...pivot);ctx.rotate(rad);ctx.translate(-pivot[0],-pivot[1]);ctx.drawImage(rig.V,0,oy,vw,vh);ctx.restore();
 ctx.beginPath();ctx.moveTo(...tip);
 const slack=action==='hook'?0:Math.min(12,Math.abs(float.y-tip[1])*.035);
 ctx.quadraticCurveTo((tip[0]+float.x)/2+slack,(tip[1]+float.y)/2+slack,float.x,float.y);ctx.stroke();
 ctx.fillStyle='#e7ddaa';ctx.fillRect(float.x-.75,float.y-7,1.5,7);ctx.fillStyle='#df5837';ctx.beginPath();ctx.ellipse(float.x,float.y-5,1.55,3.6,0,0,Math.PI*2);ctx.fill();
 ctx.restore();
 rodSample={tipX:tip[0]*sx,tipY:tip[1]*sy,grip:pivot,ringCount:route.points.length-1,angle,phase:p.phase,action,progress:p.progress,landed,mode,rod:r,reel:e,triangles:rig.debug().triangles,backend:rig.debug().backend,lineEnd:float};
}
window.rosRodPose=pose;
