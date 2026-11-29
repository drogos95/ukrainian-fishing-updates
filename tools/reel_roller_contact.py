"""Restore actual roller contact and a visible spool-to-roller lead on every reel."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,(old[:150],s.count(old))
        s=s.replace(old,new,1)
    edit("""// Stabilize the visible exit near the front lip; retain subtle rotor movement.
 const lr=motionRig,frontExit=rodWorld(add(lr.anchor,rot(mul([lr.front+.012,lr.cy,0],lr.sc),lr.angles))),visibleExit=add(mul(frontExit,.82),mul(p0,.18));
 const roller=projectLine(visibleExit),points=[roller,""",
         """// Reel roller contact v11: the rendered line starts at the actual moving roller.
 const lr=motionRig;
 const roller=projectLine(p0),points=[roller,""")
    edit("const startLocal=inverseRot(visibleExit,[rodRot.x,rodRot.y,rodRot.z]);",
         "const startLocal=inverseRot(p0,[rodRot.x,rodRot.y,rodRot.z]);")
    edit("const orbitPoints=[points[0],...apertureContacts.map(g=>g.point)];",
         """const orbitPoints=[points[0],...apertureContacts.map(g=>g.point)];
 // Contact on the cylindrical wound line, tangent toward the rotating roller.
 // Use the rendered rotor angle and the actual spool oscillation matrix.
 const q=drawnTheta*PI/180,rc=lr.rollerLocal;
 const radialAngle=Math.atan2(rc[2],rc[1]-lr.cy)+q;
 const spoolRadius=.046*.84,rollerRadius=Math.hypot(rc[1]-lr.cy,rc[2]);
 const tangentAngle=radialAngle+Math.acos(clamp(spoolRadius/Math.max(spoolRadius,rollerRadius),0,1));
 const spoolLocal=[lr.front-.024,lr.cy+spoolRadius*Math.cos(tangentAngle),spoolRadius*Math.sin(tangentAngle)];
 const spoolWorld=rodWorld(add(lr.anchor,rot(mul(spoolLocal,lr.sc),lr.angles)));
 const spoolContact=projectLine(mv(mats.spool||ID4,spoolWorld));
 const reelLead={spool:spoolContact,roller:roller.slice(),radius:spoolRadius,axial:spoolLocal[0],theta:drawnTheta};""")
    edit("apertureContacts,rollerPhase:{center:projectLine(rotorCenter),point:projectLine(p0),visiblePoint:points[0],vector:rotorReference}",
         "apertureContacts,reelLead,rollerPhase:{center:projectLine(rotorCenter),point:projectLine(p0),visiblePoint:points[0],vector:rotorReference}")
    edit("rollerPhase:lastRoute.rollerPhase","rollerPhase:lastRoute.rollerPhase,reelLead:lastRoute.reelLead")
    edit("guideLayer.append(unifiedPath);","""guideLayer.append(unifiedPath);
    const lead=document.createElementNS(ns,'path');lead.id='tackleReelLead';lead.setAttribute('fill','none');lead.setAttribute('stroke-linecap','round');guideLayer.append(lead);""")
    edit("engine.show();lastRoute=next;","""engine.show();lastRoute=next;
   const lead=$('tackleReelLead');
   if(lead){const l=next.reelLead;const f=p=>p.map(v=>v.toFixed(3)).join(' ');
    setChangedAttr(lead,'d',l&&[...l.spool,...l.roller].every(Number.isFinite)?'M'+f(l.spool)+' L'+f(l.roller):'');
   }""")
    css="""
#tackleReelLead{stroke:rgba(222,235,226,.82);stroke-width:.8;fill:none;pointer-events:none;visibility:hidden}
#app.tackle3dActive:not(.magnetMode):not(.homeLandscape) #tackleReelLead{visibility:visible}
#app.menuOpen #tackleReelLead,#app:has(#intro:not([style*="display: none"])) #tackleReelLead{visibility:hidden!important}
"""
    i=s.rfind('</style>');assert i>=0
    return s[:i]+css+s[i:]
