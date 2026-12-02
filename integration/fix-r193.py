from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a));s=s.replace(a,b)
# Keep integration iterations and arithmetic; avoid temporary vectors in the inner loop.
edit('for(let it=0;it<32;it++){for(let k=0;k<K;k++){const i=it%2?K-1-k:k,j=i+1,d=sub(nodes[j],nodes[i]),r=len(d),l=i<F?L/N:LEADER/M,wi=weights[i],wj=weights[j];if(r<1e-8||wi+wj===0)continue;const corr=mul(d,(r-l)/r/(wi+wj));nodes[i]=add(nodes[i],mul(corr,wi));nodes[j]=sub(nodes[j],mul(corr,wj));}if(water&&!fixed)nodes[F].z=Math.max(-.035,nodes[F].z);}}', '''// r193: same constraint solver, scalar scratch storage rather than transient vectors.
 const xx=new Float64Array(K+1),yy=new Float64Array(K+1),zz=new Float64Array(K+1);
 for(let i=0;i<=K;i++){xx[i]=nodes[i].x;yy[i]=nodes[i].y;zz[i]=nodes[i].z;}
 const mainL=L/N,leaderL=LEADER/M;
 for(let it=0;it<32;it++){for(let k=0;k<K;k++){const i=it%2?K-1-k:k,j=i+1,dx=xx[j]-xx[i],dy=yy[j]-yy[i],dz=zz[j]-zz[i],r=Math.hypot(dx,dy,dz),l=i<F?mainL:leaderL,wi=weights[i],wj=weights[j];if(r<1e-8||wi+wj===0)continue;const h=(r-l)/r/(wi+wj),cx=dx*h,cy=dy*h,cz=dz*h;xx[i]+=cx*wi;yy[i]+=cy*wi;zz[i]+=cz*wi;xx[j]-=cx*wj;yy[j]-=cy*wj;zz[j]-=cz*wj;}if(water&&!fixed)zz[F]=Math.max(-.035,zz[F]);}
 for(let i=0;i<=K;i++)nodes[i]=V(xx[i],yy[i],zz[i]);}''')
# Right-hand backswing mirrors the virtual rod about its resting yaw; keep actual aim and resting pose.
edit('const rodAt=(t,aim,ret=0)=>{','const rodAt=(t,aim,ret=0,mirror=false)=>{if(mirror)aim=-.44-aim;')
edit('const d=V(Math.sin(yaw)*Math.cos(pitch),Math.cos(yaw)*Math.cos(pitch),Math.sin(pitch)),side=V(Math.cos(yaw),-Math.sin(yaw),0),tip=add(add(GRIP,mul(d,ROD)),mul(side,bend));return {tip,yaw,pitch,bend,d,side}};','if(mirror){yaw=-.44-yaw;bend=-bend;}const d=V(Math.sin(yaw)*Math.cos(pitch),Math.cos(yaw)*Math.cos(pitch),Math.sin(pitch)),side=V(Math.cos(yaw),-Math.sin(yaw),0),tip=add(add(GRIP,mul(d,ROD)),mul(side,bend));return {tip,yaw,pitch,bend,d,side}};')
edit('function build(target){let rod=rodAt(0,0),','function build(target,mirror=false,castOnly=false){let rod=rodAt(0,0,0,mirror),')
# Only calls in the casting phase; old retrieval remains untouched.
assert s.count('rod=rodAt(at,aim);')==3
s=s.replace('rod=rodAt(at,aim);','rod=rodAt(at,aim,0,mirror);')
edit('const cast=frames.slice(),startRetrieve=at,initialL=L,stop=.62;','const cast=frames.slice();if(castOnly)return {cast,land,T,releaseSpeed:len(ball.v),target};const startRetrieve=at,initialL=L,stop=.62;')
# Retain exact original left cast and original retrieval on both sides. Blend right water settling to old endpoint.
edit('const run=build(target);cache={key,run};return run;}','''const run=build(target);if(nx>=.5){const right=build(target,true,true),original=run.cast,end=right.cast[right.cast.length-1].t,oldEnd=original[original.length-1].t;
  run.cast=right.cast.map(fr=>{if(fr.t<right.land)return fr;const u=clamp((fr.t-right.land)/(end-right.land)),w=S(u),ref=sample(original,run.land+(oldEnd-run.land)*u);return {...fr,p:fr.p.map((p,i)=>lerp(p,ref.p[i],w)),rod:{...fr.rod,tip:lerp(fr.rod.tip,ref.rod.tip,w)},L:mix(fr.L,ref.L,w)};});run.land=right.land;run.T=right.T;run.releaseSpeed=right.releaseSpeed;}
 cache={key,run};return run;}''')
# Start visible animation after synchronous preparation, not before. Prevent starting mid-swing.
edit('castDone=false;previous=null;release=null;castKey++;}','castDone=false;previous=null;release=null;castKey++;if(kind===\'float\'){FloatPhysicsV2.test(...target);started=performance.now();}}')
Path(sys.argv[2]).write_text(s)
