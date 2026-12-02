from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
def r(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a));s=s.replace(a,b)
# Reviewed solid ground/stone points in the original photographs, not vegetation pixels.
r('function frogArt(){', '''const frogGround={0:[[.34,.876,.36,.79],[.32,.871,.32,.79]],5:[[.18,.909,.22,.79],[.29,.928,.33,.82]],13:[[.36,.966,.40,.86]]};
let frogGroundCache={key:'',points:[]};
function frogGroundPoints(r,sr){
 const key=[s.loc,sourceKey,maskRevision,r.left,r.top,r.width,r.height,sr.left,sr.top,sr.width,sr.height].join(':');
 if(frogGroundCache.key===key)return frogGroundCache.points;
 const points=[];frogGroundCache={key,points};
 if(photoLocation(s.loc)?.src!==embeddedPhotoPack['l'+s.loc]?.src)return points;
 const [pw,ph]=sceneDim,k=Math.max(sr.width/pw,sr.height/ph),dw=pw*k,dh=ph*k;
 const toUV=(u,v)=>[(sr.left+(sr.width-dw)/2+u*dw-r.left)/r.width,(sr.top+(sr.height-dh)/2+v*dh-r.top)/r.height];
 const visible=(u,v)=>{const px=r.left+u*r.width,py=r.top+v*r.height;return px>sr.left+sr.height*.018&&px<sr.right-sr.height*.018&&py>sr.top+sr.height*.45&&py<sr.bottom-sr.height*.07;};
 const shore=frogShore(r,sr);
 for(const [x,y,tx,ty] of frogGround[s.loc]||[]){const [u,v]=toUV(x,y),[tu,tv]=toUV(tx,ty);if(visible(u,v)&&visible(tu,tv)&&shore.water(tu,tv))points.push({u,v,tu,tv});}
 return points;
}
function frogArt(){''')
a=s.index('  const shore=frogShore(r,sr),aspect=r.height/r.width;\n  // Conservative dry footprint');b=s.index('\n }\n const p=f.item',a)
s=s[:a]+'''  const spots=frogGroundPoints(r,sr);if(!spots.length)return;
  const spot=spots[Math.floor(Math.random()*spots.length)];f.item={...spot,age:0,rest:6+Math.random()*6,jump:-1,dir:spot.tu>=spot.u?1:-1,shoreRevision:maskRevision};'''+s[b:]
r("wildlifeDelay('frog',26+Math.random()*50)","wildlifeDelay('frog',18+Math.random()*30)")
s=s.replace("wildlifeDelay('frog',65+Math.random()*95)","wildlifeDelay('frog',45+Math.random()*60)")
r('size=b*Math.max(.014,Math.min(.054,.067/(1+.13*Math.max(0,d))))','size=b*Math.max(.023,Math.min(.064,.091/(1+.085*Math.max(0,d))))')
r('if(!shore.land(p.u,p.v)||!shore.water(p.tu,p.tv))','if(!frogGroundPoints(r,sr).some(t=>Math.hypot(t.u-p.u,t.v-p.v)<.005)||!shore.water(p.tu,p.tv))')
r('wildlifeBegin(v,a,b);nc.save();nc.translate(u*a,(v-h)*b);','wildlifeBegin(v,a,b,u*a,(v-h)*b,size*1.3);nc.save();nc.translate(u*a,(v-h)*b);')
# Wing strokes in side view should move together, with far wing slightly offset.
r('const yy=y+sign*(8+19*flap);','const yy=y+flap*(sign<0?22:17)+(sign<0?-3:4);')
r('const v=land?Math.max(top+.1,land[1]-.23):top+.16+Math.random()*.24;','const v=land?Math.max(top+.1,land[1]-.23):top+.15+Math.random()*.23;')
r('speed:.13+Math.random()*.07,depth:', 'speed:.11+Math.random()*.045,depth:')
r("if(p.stage==='pass'){p.u+=p.dir*aspect*p.speed*dt;p.v=p.from[1]+.017*Math.sin(p.age*1.6+p.seed);}","if(p.stage==='pass'){p.u+=p.dir*aspect*p.speed*dt;const t=Math.max(0,Math.min(1,(p.u-left)/(right-left))),arc=Math.sin(Math.PI*t);p.v=p.from[1]+.045*arc;}")
r("p.kind==='songbird'?.048:p.kind==='gull'?.13:.095)/(1+.045*d),frame=perched?0:Math.floor(p.age*(p.kind==='songbird'?19:11))%8", "p.kind==='songbird'?.115:p.kind==='gull'?.15:.125)/(1+.045*d),frame=perched?0:(p.kind!=='songbird'&&Math.sin(p.age*1.2+p.seed)>.4?6:Math.floor(p.age*(p.kind==='songbird'?48:22))%8)")
r('wildlifeBegin(depth,a,b);nc.save();nc.translate(p.u*a,p.v*b);nc.scale(p.dir,1);','wildlifeBegin(depth,a,b,p.u*a,p.v*b,size);nc.save();nc.translate(p.u*a,p.v*b);if(p.stage===\'pass\'){const t=Math.max(0,Math.min(1,(p.u-left)/(right-left)));nc.rotate(Math.atan2(.045*Math.PI*Math.cos(Math.PI*t)*p.dir*aspect*p.speed/(right-left),p.dir*p.speed));if(p.dir<0)nc.rotate(-Math.PI);}nc.scale(p.dir,1);')
# Limit scratch work to local sprite rectangle rather than full-screen composites.
r('function wildlifeBegin(depth,a,b){','function wildlifeBegin(depth,a,b,cx,cy,radius){')
r("nc.clearRect(0,0,a,b);o.active=mask;", "const x=Number.isFinite(cx)?Math.max(0,Math.floor(cx-radius)):0,y=Number.isFinite(cy)?Math.max(0,Math.floor(cy-radius)):0,w=Number.isFinite(cx)?Math.max(0,Math.min(a,Math.ceil(cx+radius))-x):a,h=Number.isFinite(cy)?Math.max(0,Math.min(b,Math.ceil(cy+radius))-y):b;o.bounds=[x,y,w,h];nc.clearRect(x,y,w,h);o.active=mask;")
r("nc.globalAlpha=1;nc.globalCompositeOperation='destination-out';nc.drawImage(o.active,0,0);nc.globalCompositeOperation='source-over';nc=natureCtx;nc.drawImage(o.scratch,0,0);o.active=false;", "const [x,y,w,h]=o.bounds;nc.globalAlpha=1;nc.globalCompositeOperation='destination-out';if(w&&h)nc.drawImage(o.active,x,y,w,h,x,y,w,h);nc.globalCompositeOperation='source-over';nc=natureCtx;if(w&&h)nc.drawImage(o.scratch,x,y,w,h,x,y,w,h);o.active=false;")
r('wildlifeBegin(depth,a,b);nc.save();nc.translate(u*a,v*b);','wildlifeBegin(depth,a,b,u*a,v*b,size);nc.save();nc.translate(u*a,v*b);')
Path(sys.argv[2]).write_text(s)
