"""Return to photographic water motion; animate foliage during twilight."""
def patch(source):
    def edit(old,new):
        nonlocal source
        assert source.count(old)==1, 'Unexpected animation anchor: '+old[:100]
        source=source.replace(old,new,1)
    # Drop the synthetic wavelet renderer from 0.40.46/47 entirely.
    a=source.index('function calmSurface(weather,mode,parent){')
    z=source.index(' // horizontal amplitude, travel speed, secondary wave, dominant swell, by location',a)
    source=source[:a]+source[z:]
    edit("maskPolyRef=null,surfaceSeeds=null;","maskPolyRef=null;")
    edit("maskPolyRef=activePoly;surfaceSeeds=null;","maskPolyRef=activePoly;")
    edit("calmSurface(weather,mode,parent);rosCurrent(weather,mode);ctx.globalCompositeOperation='destination-in';",
         "ctx.globalCompositeOperation='destination-in';")
    # Restore the actual photo strips, with small displacement on lakes and
    # continuous slow movement on Ros. Keep the eroded shoreline mask.
    edit("if(parent>1&&endY>startY)ctx.drawImage(base,0,startY,W,endY-startY,0,startY,W,endY-startY);",
         "if(endY>startY)ctx.drawImage(base,0,startY,W,endY-startY,0,startY,W,endY-startY);")
    edit("if(parent>1)for(const [y,h,a,k1,k2,k3,k4] of rows)",
         "for(const [y,h,a,k1,k2,k3,k4] of rows)")
    edit("intensity=amp*(1+weather.rain*.24+weather.cloud*.10);",
         "intensity=amp*(parent===0?1.18:parent===1?.86:1)*(1+weather.rain*.24+weather.cloud*.10);")
    edit("ctx.drawImage(base,0,y,W,h,a*intensity*wave,y,W,h)",
         "const shift=Math.max(-10*ratio,Math.min(10*ratio,a*intensity*wave));ctx.drawImage(base,0,y,W,h,shift,y,W,h)")
    # Increase resolution only on high-density screens, within an adaptive
    # pixel budget. Canvas CSS and photo crop remain unchanged.
    edit("(mode==='high'?1.05:mode==='eco'?.62:.85)*qualityFactor,Math.sqrt((mode==='high'?620000:mode==='eco'?200000:380000)",
         "(mode==='high'?1.65:mode==='eco'?.85:1.35)*qualityFactor,Math.sqrt((mode==='high'?850000:mode==='eco'?280000:580000)")
    # Keep the original small independent foliage movements. The prior
    # day-only gate suppressed them at dusk. Use only a conservatively
    # matched foliage mask for twilight/night; preserve the day mask.
    edit("const day=lightState(s.minutes).w.day;\n  if(day<.08)return;",
         "const lighting=lightState(s.minutes).w,day=lighting.day;")
    edit("const key=[s.loc,W,H,maskKey].join(':');",
         "const light=lightState(s.minutes).w,frame=images.length===1?0:[light.day,light.dawn,light.dusk,light.night].indexOf(Math.max(light.day,light.dawn,light.dusk,light.night));\n  const key=[s.loc,W,H,maskKey,frame].join(':');")
    edit("const data=c.getImageData(0,0,W,H).data;\n  const step=",
         """// The alternate photos are independently authored. Exclude areas
  // whose dominant frame no longer looks like vegetation, rather than
  // blindly moving the day mask across a building or a bright sky.
  if(frame>0&&images[frame]?.naturalWidth){
    const sample=document.createElement('canvas');sample.width=W;sample.height=H;
    const sc=sample.getContext('2d',{willReadFrequently:true}),im=images[frame];
    const scale=Math.max(W/im.naturalWidth,H/im.naturalHeight),dw=im.naturalWidth*scale,dh=im.naturalHeight*scale;
    sc.drawImage(im,(W-dw)/2,(H-dh)/2,dw,dh);
    const rgb=sc.getImageData(0,0,W,H).data,cut=c.getImageData(0,0,W,H);
    for(let p=0;p<rgb.length;p+=4){
      if(!cut.data[p+3])continue;
      const r=rgb[p],g=rgb[p+1],b=rgb[p+2];
      const green=g>=r*.88&&g>=b*1.04&&g>9;
      const yellow=r>=b*1.18&&g>=r*.68&&g>=b*1.12&&g>12;
      if(!green&&!yellow)cut.data[p+3]=0;
    }
    c.putImageData(cut,0,0);
  }
  const data=c.getImageData(0,0,W,H).data;
  const step=""")
    edit("ratio*strength*(2.45*Math.sin(t*2.2+px*41+py*23)+.85*Math.sin(t*3.9-py*45+px*19))",
         "ratio*strength*(1.85*Math.sin(t*2.2+px*41+py*23)+.65*Math.sin(t*3.9-py*45+px*19))")
    edit("ratio*strength*1.25*Math.sin(t*2.8+px*25-py*39)",
         "ratio*strength*.95*Math.sin(t*2.8+px*25-py*39)")
    edit("ctx.globalAlpha=Math.min(1,day*1.15);ctx.drawImage(leafLayer,0,0);",
         "ctx.globalAlpha=Math.min(1,.78+day*.22);ctx.drawImage(leafLayer,0,0);")
    edit("surfaceStyle:parentWater(s.loc)<2?'transparent-highlights':'photo-waves',surfaceSeeds:surfaceSeeds?.length||0,visibleWaves:true",
         "surfaceStyle:'natural-photo-waves',naturalMotion:true,leafLayout")
    edit("currentSample:(time)=>Array.from({length:26},(_,i)=>rosRipple(i,time,W,H,ratio))",
         "leafSnapshot:()=>leafLayer?.getContext('2d').getImageData(0,0,W,H).data||null,currentSample:(time)=>Array.from({length:26},(_,i)=>rosRipple(i,time,W,H,ratio))")
    return source
