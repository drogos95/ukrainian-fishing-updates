"""Use the actual roller radial vector, not an independently initialized guide angle."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,(old[:120],s.count(old))
        s=s.replace(old,new,1)
    edit("const angle=drawnTheta*PI/180;", """// Ring phase alignment v7: derive the shared phase from the rendered roller itself.
 const mr=motionRig,rotorCenter=rodWorld(add(mr.anchor,rot(mul([mr.rollerLocal[0],mr.cy,0],mr.sc),mr.angles)));
 const radial=inverseRot(sub(p0,rotorCenter),[rodRot.x,rodRot.y,rodRot.z]);
 const rotorReference=norm([0,radial[1],radial[2]]);""")
    edit("const a=radius*Math.cos(angle),b=radius*Math.sin(angle);", """// Resolve the SAME vector in each guide's own plane, then scale to its inner radius.
  const phaseVector=[dot(radial,g.down),dot(radial,g.side)],phaseLen=Math.hypot(...phaseVector);
  const u=phaseLen>1e-9?phaseVector.map(v=>v/phaseLen):[1,0];
  const a=radius*u[0],b=radius*u[1];
  const contactDirection=add(mul(g.down,u[0]),mul(g.side,u[1]));""")
    edit("allowedMm:g.contact*1000,angle:drawnTheta}", "allowedMm:g.contact*1000,angle:drawnTheta,phaseVector:u,phaseAlignment:dot(contactDirection,rotorReference)}")
    edit("points,interiorPoints,orbitPoints,apertureContacts};routeCache=", "points,interiorPoints,orbitPoints,apertureContacts,rollerPhase:{center:projectLine(rotorCenter),point:points[0],vector:rotorReference}};routeCache=")
    edit("apertureContacts:lastRoute.apertureContacts}}}", "apertureContacts:lastRoute.apertureContacts,rollerPhase:lastRoute.rollerPhase}}}")
    return s
