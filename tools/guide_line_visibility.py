"""Pilot: expose line within intermediate guide apertures, keep approved water curve unchanged."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,(old[:120],s.count(old))
        s=s.replace(old,new,1)
    edit('let guidePoints=[],currentVP=', 'let guidePoints=[],guideInteriorPoints=[],currentVP=')
    edit('let centers=[];guideAudit=[];', 'let centers=[],interiors=[];guideAudit=[];')
    edit('centers.push(point);guideAudit.push(', 'centers.push(point);interiors.push(i===N-1?point:add(c,mul(down,contact*.20)));guideAudit.push(')
    edit('guidePoints=centers.map(rodWorld);', 'guidePoints=centers.map(rodWorld);guideInteriorPoints=interiors.map(rodWorld);')
    edit('const points=[p0,...guidePoints].map(p=>{let q=point(p);return [q[0]+shift(q[1],f),q[1]+offsetY]});', 'const projectLine=p=>{let q=point(p);return [q[0]+shift(q[1],f),q[1]+offsetY]};const points=[p0,...guidePoints].map(projectLine),interiorPoints=[p0,...guideInteriorPoints].map(projectLine);')
    edit('button:[reel[0],reel[1]+offsetY],points};routeCache=', 'button:[reel[0],reel[1]+offsetY],points,interiorPoints};routeCache=')
    edit('const next=engine.sample(g,performance.now(),graphicsMode(),targetFPS(),', 'let next=engine.sample(g,performance.now(),graphicsMode(),targetFPS(),')
    edit("engine.show();lastRoute=next;", """// Guide aperture pilot v4. Keep the original projected tip and water segment.
   const pilot=naturalGuideActive()&&next.interiorPoints?.length===next.points.length;
   if(pilot)next={...next,points:next.interiorPoints};
   const scene=$('scene'),water=$('line');
   if(pilot){if(guideLayer.previousElementSibling!==engine.V)scene.insertBefore(guideLayer,water);}
   else if(guideLayer.nextElementSibling!==engine.V)scene.insertBefore(guideLayer,engine.V);
   engine.show();lastRoute=next;""")
    edit("   // Keep the water segment above the scene; the guide segment is below the model.", "   // The water segment retains its original projected tip; pilot guide layer is above the model.")
    edit('const [ox,oy]=naturalLineOffset(dx,dy,slack,wave,true);', """const len=Math.hypot(dx,dy),q=clamp(slack,0,1),nx=len>0?-dy/len:0,ny=len>0?dx/len:0;
  // A bounded normal offset in every span, including small upper guides.
  const localWave=clamp(wave*Math.cos(i*.48)+Math.sin(i*.48)*.25,-1,1);
  const off=q*(ny*Math.min(4.0,len*.095)+nx*Math.min(1.8,len*.065)*localWave);
  const ox=nx*off,oy=ny*off;""")
    edit('if(Math.hypot(dx,dy)<5||Math.hypot(ox,oy)<.04)', 'if(len<2||Math.hypot(ox,oy)<.015)')
    return s
