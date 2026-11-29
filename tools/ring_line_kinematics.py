"""Rotor-driven, aperture-bounded 3D guide contacts and tangent-continuous visible line."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,(old[:120],s.count(old))
        s=s.replace(old,new,1)
    edit("let guidePoints=[],guideInteriorPoints=[],currentVP=", "let guidePoints=[],guideInteriorPoints=[],guideApertures=[],currentVP=")
    edit("let centers=[],interiors=[];guideAudit=[];", "let centers=[],interiors=[],apertures=[];guideAudit=[];")
    edit("centers.push(point);interiors.push(i===N-1?point:add(c,mul(down,contact*.20)));guideAudit.push(", "centers.push(point);interiors.push(i===N-1?point:add(c,mul(down,contact*.20)));apertures.push({center:c,down,side:norm(cross(axis,down)),inner,contact});guideAudit.push(")
    edit("guideInteriorPoints=interiors.map(rodWorld);", "guideInteriorPoints=interiors.map(rodWorld);guideApertures=apertures;")
    edit("interiorPoints=[p0,...guideInteriorPoints].map(projectLine);", """interiorPoints=[p0,...guideInteriorPoints].map(projectLine);
 const angle=drawnTheta*PI/180;
 // Each contact is in its own 3D guide plane, strictly inside its ceramic liner.
 const apertureContacts=guideApertures.map((g,i)=>{
  const ratio=.68-.30*i/Math.max(1,guideApertures.length-1),radius=g.contact*ratio;
  const a=radius*Math.cos(angle),b=radius*Math.sin(angle);
  const world=rodWorld(add(g.center,add(mul(g.down,a),mul(g.side,b))));
  return {point:projectLine(world),center:projectLine(rodWorld(g.center)),radialMm:Math.hypot(a,b)*1000,innerMm:g.inner*1000,allowedMm:g.contact*1000,angle:drawnTheta};
 });
 const orbitPoints=[points[0],...apertureContacts.map(g=>g.point)];""")
    edit("points,interiorPoints};routeCache=", "points,interiorPoints,orbitPoints,apertureContacts};routeCache=")
    edit("if(pilot)next={...next,points:next.interiorPoints};", "if(pilot&&next.orbitPoints?.length===next.points.length)next={...next,points:next.orbitPoints,tip:next.orbitPoints.at(-1)};")
    edit("button:lastRoute.button}}}", "button:lastRoute.button,apertureContacts:lastRoute.apertureContacts}}}")
    edit(" // Unified line render v5: draw once from one frame snapshot and one tension.", """ // Unified line render v5: draw once from one frame snapshot and one tension.
 // Ring line kinematics v6: continuous tangents, rotor-driven aperture contacts.
 function smoothGuideChain(route,slack,wave,waterD){
  const p=route.points,fmt=v=>v.map(n=>n.toFixed(3)).join(' ');
  if(!p||p.length<2)return route.d;
  const read=waterD.match(/[-+]?(?:\\d*\\.\\d+|\\d+\\.?\\d*)(?:e[-+]?\\d+)?/ig)?.map(Number);
  if(!read||read.length!==8||!read.every(Number.isFinite))return null;
  const delta=(a,b)=>[b[0]-a[0],b[1]-a[1]],len=v=>Math.hypot(...v),unit=v=>{const n=len(v);return n>.00001?v.map(x=>x/n):[0,0]};
  const add2=(a,b)=>[a[0]+b[0],a[1]+b[1]],mul2=(v,k)=>[v[0]*k,v[1]*k];
  const dirs=p.slice(1).map((b,i)=>unit(delta(p[i],b)));
  const tangent=p.map((v,i)=>{
   if(i===0)return dirs[0];
   if(i===p.length-1){const out=unit(delta(v,read.slice(2,4)));return len(out)>.5?out:dirs[i-1]}
   const t=unit(add2(dirs[i-1],dirs[i]));return len(t)>.5?t:dirs[i];
  });
  let d='M'+fmt(p[0]);
  for(let i=0;i<p.length-1;i++){
   const a=p[i],b=p[i+1],v=delta(a,b),l=len(v),u=dirs[i],n=[-u[1],u[0]];
   // Split each span around a softly sagging midpoint. Tangents match at both ends.
   const off=clamp(slack,0,1)*(n[1]*Math.min(1.6,l*.055)+n[0]*Math.min(.7,l*.025)*clamp(wave,-1,1));
   const mid=add2(mul2(add2(a,b),.5),mul2(n,off));
   const h=l/6,ha=Math.min(h,i===0?h:len(delta(p[i-1],a))/6);
   // At the tip, keep the turnaround local to the guide instead of a broad loop.
   const hb=i===p.length-2?Math.min(h,.24,Math.max(.03,len(delta(b,read.slice(2,4)))*.12)):Math.min(h,len(delta(b,p[i+2]))/6);
   const c1=add2(a,mul2(tangent[i],ha)),c2=add2(mid,mul2(u,-h));
   const c3=add2(mid,mul2(u,h)),c4=add2(b,mul2(tangent[i+1],-hb));
   d+=' C'+fmt(c1)+' '+fmt(c2)+' '+fmt(mid)+' C'+fmt(c3)+' '+fmt(c4)+' '+fmt(b);
  }
  return d;
 }""".replace("\\\\","\\"))
    edit("setChangedAttr(unifiedPath,'d',guideD+' '+head[3]);", """const smooth=smoothGuideChain(lastRoute,starterLineMotion.slack,Math.sin(now/460),waterD);
  if(!smooth){clearUnified();return false}
  setChangedAttr(unifiedPath,'d',smooth+' '+head[3]);""")
    edit("return {route,wind,debug,testBackend,syncLine,clearUnified};", "return {route,wind,debug,testBackend,syncLine,clearUnified,smoothGuideChain};")
    return s
