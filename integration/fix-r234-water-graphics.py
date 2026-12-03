"""r234 first graphics stage: replace baked high-contrast water detail with animated surface lighting on four flagged backgrounds. Preserve shoreline masks and gameplay."""
import hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='58dd1514d713efdc0ce331bc1cd40715640dae396494927f99da0a550d407922'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:150],s.count(a))
 s=s.replace(a,b,1)
# Keep the original water renderer and masks. Replace frozen high-contrast
# wave texture only on reviewed built-in backgrounds with a softened photo
# color field and moving, perspective-compressed wave crests.
edit(" function draw(dt=.04,withPlants=true){", """ 
 const r234WaterMaps=new Set([4,10,12,19]);
 const r234SurfaceCanvas=document.createElement('canvas'),r234SurfaceCtx=r234SurfaceCanvas.getContext('2d');
 const r234WaveCanvas=document.createElement('canvas'),r234WaveCtx=r234WaveCanvas.getContext('2d');
 let r234Frames=0,r234LastMap=-1,r234Cost=0;
 function r234SurfaceWeather(weather){
  if(!r234WaterMaps.has(s.loc)||!ready||photoLocation(s.loc)?.src!==embeddedPhotoPack['l'+s.loc]?.src)return;
  const start=performance.now(),a=W,b=H,sea=parentWater(s.loc)===4,beach=s.loc===4;
  if(r234SurfaceCanvas.width!==a||r234SurfaceCanvas.height!==b){r234SurfaceCanvas.width=a;r234SurfaceCanvas.height=b;r234WaveCanvas.width=a;r234WaveCanvas.height=b;}
  const g=r234SurfaceCtx,h=r234WaveCtx,scale=b/900;
  g.setTransform(1,0,0,1,0,0);g.clearRect(0,0,a,b);g.globalCompositeOperation='source-over';g.globalAlpha=1;
  // Source image retains original water colors, reflection and shore geometry.
  // Stronger low-pass on the photographed sea foam, less on the inland beds.
  g.filter='blur('+Math.max(1,(beach?5.5:sea?4.2:3.2)*scale)+'px)';
  g.drawImage(canvas,0,0);g.filter='none';
  g.globalCompositeOperation='destination-in';g.drawImage(mask,0,0);g.globalCompositeOperation='source-over';
  h.setTransform(1,0,0,1,0,0);h.clearRect(0,0,a,b);h.globalCompositeOperation='source-over';
  const bounds=visualMask();if(!bounds)return;
  const top=bounds[0],bottom=bounds[1],span=Math.max(1,bottom-top),weatherStrength=1+Math.min(1,weather.rain||0)*.35;
  const night=lightState(s.minutes).w.night||0,wind=Math.min(1,Math.max(0,weather.wind||0));
  // Multiple spatial frequencies travel in a consistent direction. Rows
  // compress toward the horizon and broaden toward the observer.
  const count=sea?48:39,velocity=sea?.105:.055;
  for(let i=0;i<count;i++){
   const phase=(i/count+t*velocity*(1+.16*wind))%1,z=phase*phase;
   const y=top+z*span,spacing=span*(.009+.027*z),width=Math.max(1,a*(.025+.14*z));
   const alpha=(sea?.12:.08)*(.32+.68*z)*(1-night*.76)*weatherStrength;
   for(let j=0;j<7;j++){
    const offset=(j+.5)/7+(Math.sin(i*2.17+j*3.1)*.05),x=(offset*a+t*scale*(sea?9:4))%(a+width)-width*.5;
    const dy=Math.sin(j*1.87+i*.79+t*.55)*spacing*.42;
    const ramp=h.createLinearGradient(x-width*.5,0,x+width*.5,0);
    ramp.addColorStop(0,'rgba(216,235,242,0)');ramp.addColorStop(.45,'rgba(216,235,242,'+alpha+')');ramp.addColorStop(1,'rgba(216,235,242,0)');
    h.strokeStyle=ramp;h.lineWidth=Math.max(.45,scale*(.45+z*1.35));h.beginPath();h.moveTo(x-width*.5,y+dy);
    h.bezierCurveTo(x-width*.2,y+dy-spacing*.25,x+width*.2,y+dy+spacing*.2,x+width*.5,y+dy-spacing*.12);h.stroke();
   }
  }
  h.globalCompositeOperation='destination-in';h.drawImage(mask,0,0);h.globalCompositeOperation='source-over';
  ctx.save();ctx.globalCompositeOperation='source-over';ctx.globalAlpha=beach?.84:.72;ctx.drawImage(r234SurfaceCanvas,0,0);ctx.globalAlpha=1;ctx.drawImage(r234WaveCanvas,0,0);ctx.restore();
  r234Frames++;r234LastMap=s.loc;r234Cost=performance.now()-start;
 }
 function draw(dt=.04,withPlants=true){
  r234OriginalDraw(dt,withPlants);
  if(!document.hidden)r234SurfaceWeather(weatherState().w);
 }
 function r234OriginalDraw(dt=.04,withPlants=true){""")
edit("return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,","return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,r234SurfaceAudit:()=>wildlifeLab()?{map:r234LastMap,frames:r234Frames,cost:r234Cost,maps:[...r234WaterMaps],width:r234WaveCanvas.width,height:r234WaveCanvas.height,pixels:r234WaveCtx.getImageData(0,0,r234WaveCanvas.width,r234WaveCanvas.height).data}:null,")
# Highest quality should have full sampling cadence at idle (not during bites).
edit("mode==='high'?48:40","mode==='high'?60:40")
assert s.split('const WaterFX=')[0]==p.read_text().split('const WaterFX=')[0]
p.write_text(s)
