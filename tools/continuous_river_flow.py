"""Replace finite photo translation with continuous downstream traveling refraction."""
def patch(source):
    def edit(old,new):
        nonlocal source
        assert source.count(old)==1, 'Unexpected continuous flow anchor: '+old[:100]
        source=source.replace(old,new,1)
    a=source.index('function riverFlow(y,time,parent,strength){')
    z=source.index('// A separate, conservative foreground vegetation layer.',a)
    source=source[:a]+"""// Continuous traveling waves, not a translated image with a reset.
// Both harmonics move right at the same constant speed; stationary
// landmarks remain fixed and only the masked water texture refracts.
function riverFlow(x,y,time,parent,strength){
  const depth=.45+.55*Math.max(0,Math.min(1,y/Math.max(1,H)));
  const speed=(parent===3?23:parent===2?18:15)*ratio*depth;
  const length=(parent===3?58:parent===2?77:86)*ratio*depth;
  const amp=(parent===3?2.5:parent===2?2.9:2.25)*ratio*depth*Math.min(1.35,Math.max(.8,strength));
  const phase=(x-time*speed)*Math.PI*2/Math.max(1,length)+y/Math.max(1,ratio)*.055;
  const dx=amp*(.77*Math.sin(phase)+.23*Math.sin(phase*2+.7));
  return {dx,speed,length,amp};
}
function drawRiverStrip(y,h,parent,strength){
  const count=Math.max(8,Math.ceil(W/Math.max(8,13*ratio)));
  const edge=x=>Math.max(0,Math.min(W,x-riverFlow(x,y+h*.5,t,parent,strength).dx));
  let x=0,sx=edge(0);
  // Shared source and destination boundaries: no gaps or tile resets.
  for(let j=1;j<=count;j++){
    const next=j===count?W:Math.round(W*j/count),sn=edge(next);
    if(next>x&&sn>sx)ctx.drawImage(base,sx,y,sn-sx,h,x,y,next-x,h);
    x=next;sx=sn;
  }
}
"""+source[z:]
    edit("""const f=riverFlow(y,t,parent,intensity);
          ctx.drawImage(base,0,y,W,h,f.x,y,W,h);
          if(f.blend>0){ctx.globalAlpha=f.blend;ctx.drawImage(base,0,y,W,h,f.next,y,W,h);ctx.globalAlpha=1}""",
         "drawRiverStrip(y,h,parent,intensity);")
    # Keep the same canvas budget. Slightly coarser row sampling for rivers
    # offsets the extra horizontal samples; other waters are unchanged.
    edit("const step=Math.max(4,Math.round((mode==='high'?5:mode==='eco'?9:6.5)*ratio/Math.max(.65,qualityFactor)))",
         "const river=parent===0||parent===2||parent===3;const step=Math.max(4,Math.round((river?(mode==='high'?7:mode==='eco'?13:9):(mode==='high'?5:mode==='eco'?9:6.5))*ratio/Math.max(.65,qualityFactor)))")
    edit("directionalFlow:true,grassPixels","directionalFlow:true,continuousFlow:true,grassPixels")
    edit("flowSample:(y,time,parent,strength)=>riverFlow(y,time,parent,strength),",
         "flowSample:(x,y,time,parent,strength)=>riverFlow(x,y,time,parent,strength),")
    return source
