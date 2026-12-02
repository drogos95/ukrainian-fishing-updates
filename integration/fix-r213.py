from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
def r(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a));s=s.replace(a,b)
r('function birdDrawOne(weather,mode,time,a,b,dark,f,only){','''// r213: smooth varied flyover, with analytical tangent and reserved altitude envelope.
function birdPassPath(p,t){
 const w=p.wave,k=2*Math.PI*w.cycles,j=2*Math.PI*w.cycles2,A=k*t+w.phase,B=j*t+w.phase2;
 return {v:w.center+w.amp*Math.sin(A)+w.amp2*Math.sin(B)+w.drift*(t-.5),slope:w.amp*k*Math.cos(A)+w.amp2*j*Math.cos(B)+w.drift};
}
function birdDrawOne(weather,mode,time,a,b,dark,f,only){''')
r('let land=null,route=null,v=0;','let land=null,route=null,v=0,wave=null;')
r('}else{for(let i=0;i<6;i++){const q=top+.045+Math.random()*.075,lane=wildlifeBand(q,q+.018,.067);if(wildlifeFree(lane)){v=q;route=lane;break;}}}', '''}else{for(let i=0;i<6;i++){
  if(kind==='bird'){
   const w={center:top+.087+Math.random()*.026,amp:.025+Math.random()*.015,amp2:.006+Math.random()*.008,cycles:.65+Math.random()*.43,cycles2:1.3+Math.random()*.55,phase:Math.random()*2*Math.PI,phase2:Math.random()*2*Math.PI,drift:(Math.random()-.5)*.025};
   const extent=w.amp+w.amp2+Math.abs(w.drift)*.5,lane=wildlifeBand(w.center-extent,w.center+extent,.067);
   if(wildlifeFree(lane)){wave=w;v=birdPassPath({wave},dir>0?0:1).v;route=lane;break;}
  }else{const q=top+.045+Math.random()*.075,lane=wildlifeBand(q,q+.018,.067);if(wildlifeFree(lane)){v=q;route=lane;break;}}
 }}''')
r('f.item={kind,route,dir,u:edge-dir*.12*aspect,v,land,','f.item={kind,route,dir,u:edge-dir*.12*aspect,v,land,wave,')
r("if(p.stage==='pass'){p.u+=p.dir*aspect*p.speed*(1+.12*Math.sin(p.age*.85+p.seed))*dt;const t=Math.max(0,Math.min(1,(p.u-left)/(right-left))),arc=Math.sin(Math.PI*t);p.v=p.from[1]+.018*arc;}","""if(p.stage==='pass'){
  p.u+=p.dir*aspect*p.speed*(1+.12*Math.sin(p.age*.85+p.seed))*dt;
  const t=Math.max(0,Math.min(1,(p.u-left)/(right-left)));
  if(p.wave){const path=birdPassPath(p,t);p.v=path.v;p.passSlope=path.slope*aspect/Math.max(.001,span);}
  else p.v=p.from[1]+.018*Math.sin(Math.PI*t);
 }""")
r("perched?0:Math.max(.03,depth-p.v),p.dir>0?0:Math.PI,d,size,frame);","perched?0:Math.max(.03,depth-p.v),p.wave?Math.atan2(p.dir*p.passSlope,p.dir):(p.dir>0?0:Math.PI),d,size,frame);")
r("if(p.stage==='pass'){const t=Math.max(0,Math.min(1,(p.u-left)/(right-left)));nc.rotate(Math.atan2(.018*Math.PI*Math.cos(Math.PI*t)*p.dir*aspect*p.speed/(right-left),p.dir*p.speed));if(p.dir<0)nc.rotate(-Math.PI);}","if(p.stage==='pass'){if(p.wave)nc.rotate(Math.atan(p.passSlope));else{const t=Math.max(0,Math.min(1,(p.u-left)/(right-left)));nc.rotate(Math.atan2(.018*Math.PI*Math.cos(Math.PI*t)*p.dir*aspect*p.speed/(right-left),p.dir*p.speed));if(p.dir<0)nc.rotate(-Math.PI);}}")
Path(sys.argv[2]).write_text(s)
