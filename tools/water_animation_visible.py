"""Strengthen moving highlights without replacing the underlying photographs."""
def patch(source):
    def edit(old,new):
        nonlocal source
        assert source.count(old)==1, 'Unexpected water visibility anchor: '+old[:100]
        source=source.replace(old,new,1)
    start=source.index('function calmSurface(weather,mode,parent){')
    end=source.index(' // horizontal amplitude, travel speed, secondary wave, dominant swell, by location',start)
    source=source[:start]+"""function calmSurface(weather,mode,parent){
  if(!surfaceSeeds){
    const pixels=mc.getImageData(0,0,W,H).data,seeds=[];
    const at=(x,y)=>pixels[(Math.floor(y)*W+Math.floor(x))*4+3];
    const nx=15,ny=18;
    for(let gy=0;gy<ny;gy++)for(let gx=0;gx<nx;gx++){
      const id=gy*nx+gx;
      for(let attempt=0;attempt<4;attempt++){
        const x=(gx+.15+.70*weatherHash(id*313+attempt*23+9))*W/nx;
        const y=(gy+.15+.70*weatherHash(id*197+attempt*41+17))*H/ny;
        if(at(x,y)<220)continue;
        seeds.push({x,y,id,z:weatherHash(id*97+61),phase:weatherHash(id*137+27)*Math.PI*2,order:weatherHash(id*151+91)});
        break;
      }
    }
    surfaceSeeds=seeds.sort((a,b)=>a.order-b.order);
  }
  const day=lightState(s.minutes).w.day,flow=parent===0||parent===2||parent===3,sea=parent===4,calm=parent<2;
  const count=Math.min(surfaceSeeds.length,calm?(mode==='eco'?55:mode==='high'?115:88):(mode==='eco'?30:mode==='high'?66:48));
  const strength=(calm?.32:.20)*(1+.18*(1-day))*(1+weather.rain*.16+weather.cloud*.08);
  ctx.save();ctx.lineCap='round';
  for(let i=0;i<count;i++){
    const {x,y,z,phase}=surfaceSeeds[i];
    const depth=.68+.48*y/H;
    const len=(24+z*46)*ratio*depth*(sea?1.18:1);
    const span=(48+z*37)*ratio,vel=(flow?15+z*12:10+z*9)*ratio;
    const cycle=((t*vel/span+phase/(Math.PI*2))%1+1)%1;
    const dx=flow?(cycle-.5)*span:Math.sin(t*(sea?1.25:1.05)+phase)*span*.26;
    const dy=Math.sin(t*(sea?1.55:1.12+z*.4)+phase)*ratio*(sea?3.2:1.9);
    const fade=flow?Math.min(1,cycle*4,(1-cycle)*4):1;
    const shimmer=.56+.44*Math.sin(t*(1.4+z*.7)+phase)**2;
    const alpha=strength*fade*shimmer;
    const px=x+dx-len*.5,py=y+dy,bend=ratio*(.9+z*1.5);
    // Long soft-ended wavelets have a shadow trough and a light crest.
    // The underlying full-resolution photograph remains visible throughout.
    const shade=ctx.createLinearGradient(px,0,px+len,0);
    shade.addColorStop(0,'rgba(12,31,42,0)');shade.addColorStop(.22,'rgba(12,31,42,.85)');shade.addColorStop(.72,'rgba(12,31,42,.85)');shade.addColorStop(1,'rgba(12,31,42,0)');
    ctx.globalAlpha=alpha*.72;ctx.strokeStyle=shade;ctx.lineWidth=Math.max(1.4,ratio*3.5);
    ctx.beginPath();ctx.moveTo(px,py+ratio*2);ctx.quadraticCurveTo(px+len*.5,py+bend+ratio*2,px+len,py+ratio*2);ctx.stroke();
    const crest=ctx.createLinearGradient(px,0,px+len,0),color=day>.3?'231,242,231':'191,220,239';
    crest.addColorStop(0,'rgba('+color+',0)');crest.addColorStop(.24,'rgba('+color+',.85)');crest.addColorStop(.55,'rgba('+color+',1)');crest.addColorStop(.78,'rgba('+color+',.7)');crest.addColorStop(1,'rgba('+color+',0)');
    ctx.globalAlpha=alpha*.48;ctx.strokeStyle=crest;ctx.lineWidth=Math.max(1.5,ratio*4.6);
    ctx.beginPath();ctx.moveTo(px,py);ctx.quadraticCurveTo(px+len*.5,py+bend,px+len,py);ctx.stroke();
    ctx.globalAlpha=alpha;ctx.lineWidth=Math.max(.95,ratio*1.85);
    ctx.stroke();
  }
  ctx.restore();
}
"""+source[end:]
    edit("if(parent===0||parent===1)calmSurface(weather,mode,parent);rosCurrent(weather,mode);",
         "calmSurface(weather,mode,parent);rosCurrent(weather,mode);")
    edit("ratio*strength*(1.85*Math.sin(t*2.2+px*41+py*23)+.65*Math.sin(t*3.9-py*45+px*19))",
         "ratio*strength*(2.45*Math.sin(t*2.2+px*41+py*23)+.85*Math.sin(t*3.9-py*45+px*19))")
    edit("ratio*strength*.95*Math.sin(t*2.8+px*25-py*39)",
         "ratio*strength*1.25*Math.sin(t*2.8+px*25-py*39)")
    edit("surfaceSeeds:surfaceSeeds?.length||0}),currentSample:",
         "surfaceSeeds:surfaceSeeds?.length||0,visibleWaves:true}),currentSample:")
    return source
