"""Remove rod-span slack under load, align the first aperture with the neighboring chord."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,(old[:120],s.count(old))
        s=s.replace(old,new,1)
    edit("const orbitPoints=[points[0],...apertureContacts.map(g=>g.point)];", """// Taut guide line v9: shortest feasible first-guide crossing while winding.
 // Preserve the exact v8 contact coordinates at rest (orbitMix === 0).
 if(orbitMix>0&&apertureContacts.length>1){
  const g=guideApertures[0],n=guideApertures[1],c=apertureContacts[0],next=apertureContacts[1];
  const startLocal=inverseRot(p0,[rodRot.x,rodRot.y,rodRot.z]);
  const endLocal=add(n.center,add(mul(n.down,next.actual[0]*n.contact),mul(n.side,next.actual[1]*n.contact)));
  const chord=sub(endLocal,startLocal),axis=norm(cross(g.down,g.side)),den=dot(chord,axis);
  if(Math.abs(den)>1e-8){
   const t=dot(sub(g.center,startLocal),axis)/den;
   if(t>0&&t<1){
    const hit=sub(add(startLocal,mul(chord,t)),g.center);
    let a=dot(hit,g.down)/g.contact,b=dot(hit,g.side)/g.contact;
    const radius=Math.hypot(a,b);
    if(radius>.97){a*=.97/radius;b*=.97/radius}
    a=Math.max(-.30,a);
    const mix=orbitMix;
    a=c.actual[0]*(1-mix)+a*mix;b=c.actual[1]*(1-mix)+b*mix;
    const q=Math.hypot(a,b);
    if(q>.99){a*=.99/q;b*=.99/q}
    c.originalPoint=c.point;c.originalActual=c.actual.slice();
    c.point=projectLine(rodWorld(add(g.center,add(mul(g.down,a*g.contact),mul(g.side,b*g.contact)))));
    c.actual=[a,b];c.radialMm=Math.hypot(a,b)*g.contact*1000;
   }
  }
 }
 const orbitPoints=[points[0],...apertureContacts.map(g=>g.point)];""")
    edit("let d='M'+fmt(p[0]);", """const orbit=route.apertureContacts?.[0]?.orbitMix||0;
  const load=phase==='fight'&&hold?clamp((.92-slack)/.65,0,1):phase==='bite'?clamp((.92-slack)/.68,0,1):0;
  const taut=clamp(Math.max(orbit,load),0,1);
  const bendWeight=1-taut;
  let d='M'+fmt(p[0]);""")
    edit("const mid=add2(mul2(add2(a,b),.5),mul2(n,off));", "const mid=add2(mul2(add2(a,b),.5),mul2(n,off*bendWeight*bendWeight));")
    edit("const c1=add2(a,mul2(tangent[i],ha)),c2=add2(mid,mul2(u,-h));", """// Short, tangent-matched rounding near guides; straight free spans under load.
   const compact=(v,g)=>v*(1-taut)+Math.min(v,g?.blankPx>0?Math.max(.045,Math.min(.18,g.blankPx*.06)):.12)*taut;
   const c1=add2(a,mul2(tangent[i],i===0?ha:compact(ha,ga))),c2=add2(mid,mul2(u,-h));""")
    edit("const c3=add2(mid,mul2(u,h)),c4=add2(b,mul2(tangent[i+1],-hb));", "const c3=add2(mid,mul2(u,h)),c4=add2(b,mul2(tangent[i+1],-compact(hb,gb)));")
    return s
