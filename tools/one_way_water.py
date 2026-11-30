"""Continuous one-way traveling water waves on all five water profiles."""
def patch(s):
    def edit(a,b,n=1):
        nonlocal s
        assert s.count(a)==n,('one-way water anchor',a[:120],s.count(a))
        s=s.replace(a,b)
    # Keep existing river constants; gentler long lake waves and wider sea swell.
    edit('const speed=(parent===3?23:parent===2?18:15)*ratio*depth;',
         'const speed=(parent===3?23:parent===2?18:parent===1?10:parent===4?19:15)*ratio*depth;',2)
    edit('const length=(parent===3?58:parent===2?77:86)*ratio*depth;',
         'const length=(parent===3?58:parent===2?77:parent===1?104:parent===4?112:86)*ratio*depth;',2)
    edit('const amp=(parent===3?2.5:parent===2?2.9:2.25)*ratio*depth*Math.min(1.35,Math.max(.8,strength));',
         'const amp=(parent===3?2.5:parent===2?2.9:parent===1?1.85:parent===4?5.2:2.25)*ratio*depth*Math.min(1.35,Math.max(.8,strength));',2)
    # All waters use the same continuous phase equation, no oscillatory whole-row translations.
    edit("const river=parent===0||parent===2||parent===3;const step=Math.max(4,Math.round((river?(mode==='high'?7:mode==='eco'?13:9):(mode==='high'?5:mode==='eco'?9:6.5))*ratio/Math.max(.65,qualityFactor)))",
         "const step=Math.max(4,Math.round((mode==='high'?7:mode==='eco'?13:9)*ratio/Math.max(.65,qualityFactor)))")
    edit("""const a1=t*speed*2.1,a2=t*speed*1.4,a3=t*1.7,a4=t*1.3;for(const [y,h,a,k1,k2,k3,k4] of rows){if(river){
          drawRiverStrip(y,h,parent,intensity);
        }else{
          let wave=Math.sin(k1+a1)+secondary*Math.sin(k2-a2);if(parent===4)wave+=swell*Math.sin(k4-a4);const shift=Math.max(-10*ratio,Math.min(10*ratio,a*intensity*wave));
          ctx.drawImage(base,0,y,W,h,shift,y,W,h);
        }}""",
         """// One-way water motion v1: the traveling phase advances continuously to the right.
 for(const [y,h] of rows)drawRiverStrip(y,h,parent,intensity);""")
    # Use the same positive horizontal direction in both periodic ripple layers.
    edit("const vx=ratio*(river?(j===0?18:11):(j===0?9:-5)),vy=ratio*(j===0?4.4:-2.6);",
         "const motion=calmRippleMotion(t,parent,j),vx=motion.vx,vy=motion.vy;")
    edit("function drawCalmRippleField(weather,parent){",
         """function calmRippleMotion(time,parent,j){
 const vx=ratio*(parent===0?(j===0?18:11):(j===0?9:5)),vy=0;
 return {vx,vy,x:time*vx,y:time*vy};
}
function drawCalmRippleField(weather,parent){""")
    edit("wrap(t*vx,192*sx),wrap(t*vy,96*sy)","wrap(motion.x,192*sx),wrap(motion.y,96*sy)")
    edit("flowSample:(x,y,time,parent,strength)=>riverFlow(x,y,time,parent,strength),",
         "flowSample:(x,y,time,parent,strength)=>riverFlow(x,y,time,parent,strength),oneWayRippleSample:(time,parent,j)=>calmRippleMotion(time,parent,j),")
    return s
