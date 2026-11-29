"""Settle to the lower liner after winding; constrain the projected rod-side curves."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,(old[:120],s.count(old))
        s=s.replace(old,new,1)
    edit("let guidePoints=[],guideInteriorPoints=[],guideApertures=[],currentVP=", "let lineOrbit=0,lastLineWind=-Infinity,lastLineSample=null;let guidePoints=[],guideInteriorPoints=[],guideApertures=[],currentVP=")
    edit("apertures.push({center:c,down,side:norm(cross(axis,down)),inner,contact});", "apertures.push({center:c,blank:p,blankRadius:taper(t),down,side:norm(cross(axis,down)),inner,contact});")
    edit("function advance(dt,rate){theta=(theta+dt*rate)%1800}", "function advance(dt,rate){theta=(theta+dt*rate)%1800;if(dt>0&&rate!==0){lastLineWind=performance.now();lineOrbit=Math.min(1,lineOrbit+dt*9)}}")
    edit(" // Reuse the projected route when the rendered rotor and flex are unchanged.", """ // Ring gravity clearance v8: a stopped rotor does not freeze the line on the liner.
 const lineDt=lastLineSample===null?0:clamp(now-lastLineSample,0,80);lastLineSample=now;
 if(now-lastLineWind>55)lineOrbit*=Math.exp(-lineDt/115);
 if(lineOrbit<.008)lineOrbit=0;
 const orbitMix=Math.round(lineOrbit*1000)/1000;
 // Reuse the projected route when the rendered rotor and flex are unchanged.""")
    edit("routeCache.start===f.start)return routeCache.value;", "routeCache.start===f.start&&routeCache.orbitMix===orbitMix)return routeCache.value;")
    edit("const a=radius*u[0],b=radius*u[1];", """const center2=projectLine(rodWorld(g.center)),blank2=projectLine(rodWorld(g.blank));
  const probe=Math.max(.001,g.contact),pd=projectLine(rodWorld(add(g.center,mul(g.down,probe)))),ps=projectLine(rodWorld(add(g.center,mul(g.side,probe))));
  const gd=pd[1]-center2[1],gs=ps[1]-center2[1],gl=Math.hypot(gd,gs);
  // Prefer screen-down but never the part of the aperture facing the blank.
  const lowerDown=Math.max(.45,gl>1e-8?gd/gl:1);
  const lowerSide=Math.sign(gs)*Math.sqrt(Math.max(0,1-lowerDown*lowerDown));
  const resting=[lowerDown,lowerSide];
  const restScale=.92*(1-orbitMix)+.36*orbitMix,turnScale=orbitMix*radius;
  const a=g.contact*restScale*resting[0]+turnScale*u[0],b=g.contact*restScale*resting[1]+turnScale*u[1];
  const rawOrbit=projectLine(rodWorld(add(g.center,add(mul(g.down,radius*u[0]),mul(g.side,radius*u[1])))));
  const blankD=projectLine(rodWorld(add(g.blank,mul(g.down,g.blankRadius)))),blankS=projectLine(rodWorld(add(g.blank,mul(g.side,g.blankRadius))));
  const blankPx=Math.max(Math.hypot(blankD[0]-blank2[0],blankD[1]-blank2[1]),Math.hypot(blankS[0]-blank2[0],blankS[1]-blank2[1]));""")
    # Keep the sum of the two radii below the liner radius even at maximum winding.
    edit("const restScale=.92*(1-orbitMix)+.36*orbitMix,turnScale=orbitMix*radius;", "const restScale=.92*(1-orbitMix)+.32*orbitMix,turnScale=orbitMix*radius*.90;")
    edit("phaseAlignment:dot(contactDirection,rotorReference)}", "phaseAlignment:dot(contactDirection,rotorReference),rawOrbit,resting,actual:[a/g.contact,b/g.contact],orbitMix,blank:blank2,blankPx}")
    edit("routeCache={theta:drawnTheta,bend:f.amount,start:f.start,value};", "routeCache={theta:drawnTheta,bend:f.amount,start:f.start,orbitMix,value};")
    edit("const off=clamp(slack,0,1)*(n[1]*Math.min(1.6,l*.055)+n[0]*Math.min(.7,l*.025)*clamp(wave,-1,1));", """let off=clamp(slack,0,1)*(n[1]*Math.min(1.4,l*.05)+n[0]*Math.min(.55,l*.020)*clamp(wave,-1,1));
   const guides=route.apertureContacts,ga=guides?.[i-1],gb=guides?.[i];
   if(gb){
    const outward=ga?delta(mul2(add2(ga.blank,gb.blank),.5),mul2(add2(ga.center,gb.center),.5)):delta(gb.blank,gb.center);
    const side=outward[0]*n[0]+outward[1]*n[1];
    if(Math.abs(side)>.001&&off*side<0)off=0;
   }""")
    edit("const h=l/6,ha=Math.min(h,i===0?h:len(delta(p[i-1],a))/6);", """const h=l/6;
   const safeHandle=(anchor,t,requested,g)=>{
    if(!g)return requested;
    const out=unit(delta(g.blank,g.center)),margin=delta(g.blank,anchor).reduce((v,x,k)=>v+x*out[k],0)-g.blankPx-.25;
    const approach=-(t[0]*out[0]+t[1]*out[1]);
    return approach>.0001?Math.min(requested,Math.max(.025,margin/approach)):requested;
   };
   const ha=safeHandle(a,tangent[i],Math.min(h,i===0?h:len(delta(p[i-1],a))/6),ga);""")
    edit("const hb=i===p.length-2?Math.min(h,.24,Math.max(.03,len(delta(b,read.slice(2,4)))*.12)):Math.min(h,len(delta(b,p[i+2]))/6);", "const hb=safeHandle(b,mul2(tangent[i+1],-1),i===p.length-2?Math.min(h,.24,Math.max(.03,len(delta(b,read.slice(2,4)))*.12)):Math.min(h,len(delta(b,p[i+2]))/6),gb);")
    return s
