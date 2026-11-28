"""Keep still-water photos sharp while rendering masked moving highlights."""
def patch(source):
    def edit(old,new):
        nonlocal source
        assert source.count(old)==1, 'Unexpected animation anchor: '+old[:100]
        source=source.replace(old,new,1)
    edit("let maskKey='',maskBounds=null,maskPolyRef=null;",
         "let maskKey='',maskBounds=null,maskPolyRef=null,surfaceSeeds=null;")
    edit("maskKey=key;maskPolyRef=activePoly;mc.clearRect(0,0,W,H);",
         "maskKey=key;maskPolyRef=activePoly;surfaceSeeds=null;mc.clearRect(0,0,W,H);")
    edit(" // horizontal amplitude, travel speed, secondary wave, dominant swell, by location",
         """// Transparent highlights: keep the original photo visible instead of
// covering calm water with a low-resolution copy. Use the existing mask,
// clock and adaptive resolution; never move land or the underlying image.
function calmSurface(weather,mode,parent){
  if(!surfaceSeeds){
    const pixels=mc.getImageData(0,0,W,H).data, seeds=[];
    const at=(x,y)=>pixels[(Math.floor(y)*W+Math.floor(x))*4+3];
    const nx=12,ny=16;
    for(let gy=0;gy<ny;gy++)for(let gx=0;gx<nx;gx++){
      const id=gy*nx+gx;
      for(let attempt=0;attempt<4;attempt++){
        const x=(gx+.20+.60*weatherHash(id*313+attempt*23+9))*W/nx;
        const y=(gy+.20+.60*weatherHash(id*197+attempt*41+17))*H/ny;
        if(at(x,y)<220)continue;
        const z=weatherHash(id*97+61);
        seeds.push({x,y,id,z,phase:weatherHash(id*137+27)*Math.PI*2,order:weatherHash(id*151+91)});
        break;
      }
    }
    surfaceSeeds=seeds.sort((a,b)=>a.order-b.order);
  }
  const day=lightState(s.minutes).w.day, flow=parent===0;
  const count=Math.min(surfaceSeeds.length,mode==='eco'?36:mode==='high'?72:54);
  const strength=(.12+.045*(1-day))*(1+weather.rain*.20+weather.cloud*.08);
  ctx.save();ctx.lineCap='round';
  for(let i=0;i<count;i++){
    const {x,y,id,z,phase}=surfaceSeeds[i];
    const len=(12+z*22)*ratio*(.68+.48*y/H);
    const span=(26+z*20)*ratio,vel=(5+z*7)*ratio;
    const cycle=((t*vel/span+phase/(Math.PI*2))%1+1)%1;
    const dx=flow?(cycle-.5)*span:Math.sin(t*.82+phase)*span*.17;
    const dy=Math.sin(t*(.72+z*.3)+phase)*ratio*.8;
    const fade=flow?Math.min(1,cycle*5,(1-cycle)*5):1;
    const shimmer=.55+.45*Math.sin(t*(1.05+z*.5)+phase)**2;
    const alpha=strength*fade*shimmer;
    const px=x+dx-len*.5,py=y+dy;
    // Broad, faint base and a shorter brighter core; no opaque photo layer.
    ctx.globalAlpha=alpha*.55;ctx.strokeStyle='#c3d9d9';
    ctx.lineWidth=Math.max(.8,ratio*1.5);
    ctx.beginPath();ctx.moveTo(px,py);ctx.quadraticCurveTo(px+len*.50,py+ratio*.45,px+len,py);ctx.stroke();
    ctx.globalAlpha=alpha;ctx.strokeStyle=day>.3?'#eef1d9':'#c8dae6';
    ctx.lineWidth=Math.max(.65,ratio*.8);
    ctx.beginPath();ctx.moveTo(px+len*.18,py);ctx.quadraticCurveTo(px+len*.50,py+ratio*.35,px+len*.82,py);ctx.stroke();
  }
  ctx.restore();
}
 // horizontal amplitude, travel speed, secondary wave, dominant swell, by location""")
    edit("if(endY>startY)ctx.drawImage(base,0,startY,W,endY-startY,0,startY,W,endY-startY);",
         "if(parent>1&&endY>startY)ctx.drawImage(base,0,startY,W,endY-startY,0,startY,W,endY-startY);")
    edit("if(parent!==0)for(const [y,h,a,k1,k2,k3,k4] of rows)",
         "if(parent>1)for(const [y,h,a,k1,k2,k3,k4] of rows)")
    edit("rosCurrent(weather,mode);ctx.globalCompositeOperation='destination-in';",
         "if(parent===0||parent===1)calmSurface(weather,mode,parent);rosCurrent(weather,mode);ctx.globalCompositeOperation='destination-in';")
    edit("animationTime:t}),currentSample:",
         "animationTime:t,surfaceStyle:parentWater(s.loc)<2?'transparent-highlights':'photo-waves',surfaceSeeds:surfaceSeeds?.length||0}),currentSample:")
    return source
