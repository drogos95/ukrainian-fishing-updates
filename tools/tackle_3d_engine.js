/* Approved tackle_smooth.html 3D model and materials; game integration. */
function createTackleRenderer(forceSoftware){
'use strict';
const C=document.createElement('canvas');
const gl=forceSoftware?null:C.getContext('webgl',{alpha:true,antialias:true,preserveDrawingBuffer:true});
const ctx=gl?null:C.getContext('2d',{alpha:true});if(!gl&&!ctx)throw Error('No rendering context');
const V=gl?C:document.createElement('canvas'),composite=gl?null:V.getContext('2d',{alpha:true});
V.id='tackle3dCanvas';V.setAttribute('aria-hidden','true');let buffer,vpLoc,eyeLoc,finishLoc,modelLoc,normalLoc,flexLoc,flexStartLoc;let enhanced=true;

if(gl){
const vs=`attribute vec3 aPos,aNormal,aColor,aLocal;attribute vec2 aMat;attribute float aKind;uniform mat4 uVP,uModel,uNormal;uniform vec4 uFlex;uniform float uFlexStart;varying vec3 vPos,vNormal,vColor,vLocal;varying vec2 vMat;varying float vKind;void main(){vPos=(uModel*vec4(aPos,1.)).xyz;vNormal=(uNormal*vec4(aNormal,0.)).xyz;vColor=aColor;vMat=aMat;vLocal=aLocal;vKind=aKind;gl_Position=uVP*vec4(vPos,1.);float y=gl_Position.y/gl_Position.w;float t=clamp((y-uFlex.y)/max(.001,uFlex.x-uFlex.y),0.,1.);float f=clamp((t-uFlexStart)/(1.-uFlexStart),0.,1.);gl_Position.x+=uFlex.z*f*f*gl_Position.w;}`;
const fs=`precision mediump float;varying vec3 vPos,vNormal,vColor,vLocal;varying vec2 vMat;varying float vKind;uniform vec3 uEye;uniform float uFinish;
float hash(vec3 p){return fract(sin(dot(mod(p,127.),vec3(12.9898,78.233,39.425)))*4375.8545);}
float grain(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);}
void main(){vec3 N=normalize(vNormal),V=normalize(uEye-vPos),L=normalize(vec3(-.25,.95,-.6)),F=normalize(vec3(.4,.2,1.));float d=max(dot(N,L),0.),fill=max(dot(N,F),0.),spec=pow(max(dot(N,normalize(L+V)),0.),vMat.x)*vMat.y;float rim=pow(1.-max(dot(N,V),0.),3.);vec3 old=vColor*(.43+.72*d+.20*fill)+vec3(1.,.96,.88)*spec+vec3(.35,.5,.65)*rim*vMat.y*.20;
vec3 p=vLocal,c=vColor;float k=vKind,m=vMat.y,rough=0.5;float n=grain(p*600.);
if(k>0.5&&k<1.5){float fleck=grain(p*vec3(520.,1200.,1200.));float pit=smoothstep(.67,.87,fleck);c*=.83+.30*grain(p*vec3(46.,170.,170.))-.35*pit+.11*n;rough=.86;}
else if(k>1.5&&k<2.5){float th=atan(p.z,p.y);float weave=sin(p.x*1600.+th*22.)*sin(p.x*1600.-th*22.);c*=.94+.08*weave+.10*n;rough=.27;}
else if(k>2.5&&k<3.5){c*=.84+.24*grain(p*vec3(55.,900.,900.));rough=.52;}
else if(k>3.5&&k<4.5){c*=.93+.12*grain(p*900.);rough=.84;}
else if(k>4.5&&k<5.5){c*=.95+.09*grain(p*vec3(850.,180.,180.));rough=.32;}
else if(k>5.5&&k<6.5){c*=.92+.15*n;rough=.58;}
vec3 R=reflect(-V,N);float sky=smoothstep(-.25,.35,R.y);float horizon=exp(-pow((R.y-.025)*9.,2.));float softbox=pow(max(0.,dot(R,normalize(vec3(-.65,.75,-.18)))),12.);float stripe=exp(-pow((dot(R,normalize(vec3(.83,.22,.51)))-.38)*8.,2.));float darkStrip=exp(-pow((R.x+.16)*10.,2.));float edge=pow(1.-max(dot(N,V),0.),5.);
if(k>6.5&&k<7.5){rough=.20;c*=.94+.12*grain(p*vec3(270.,580.,580.));}else if(k>7.5){rough=.16;c*=.92+.09*sin(p.x*7700.+n*1.6)+.07*n;}
vec3 env=mix(vec3(.035,.056,.061),vec3(.63,.79,.91),sky)+vec3(.18,.20,.13)*horizon+vec3(1.,.92,.78)*softbox*.85+vec3(.82,.88,.93)*stripe*.52;env*=1.-.38*darkStrip;
float occlusion=.72+.28*smoothstep(-.20,.04,p.y);if(k<6.5)occlusion=1.;vec3 f0=mix(vec3(.035),c,m);vec3 fres=f0+(1.-f0)*edge;float gloss=pow(max(dot(N,normalize(L+V)),0.),mix(150.,10.,rough));vec3 diffuse=c*(.35+.72*d+.18*fill)*(1.-.72*m);vec3 outc=(diffuse+env*fres*(1.0+.14*m)+vec3(1.,.96,.88)*gloss*(.10+.48*m))*occlusion;outc=pow(max(outc,vec3(0.)),vec3(.87));gl_FragColor=vec4(clamp(mix(old,outc,uFinish),0.,1.),1.);}`;
function shader(type,src){let sh=gl.createShader(type);gl.shaderSource(sh,src);gl.compileShader(sh);if(!gl.getShaderParameter(sh,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(sh));return sh}const pr=gl.createProgram();gl.attachShader(pr,shader(gl.VERTEX_SHADER,vs));gl.attachShader(pr,shader(gl.FRAGMENT_SHADER,fs));gl.linkProgram(pr);if(!gl.getProgramParameter(pr,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(pr));gl.useProgram(pr);buffer=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,buffer);for(const [k,n,o] of [['aPos',3,0],['aNormal',3,12],['aColor',3,24],['aMat',2,36],['aLocal',3,44],['aKind',1,56]]){let a=gl.getAttribLocation(pr,k);gl.enableVertexAttribArray(a);gl.vertexAttribPointer(a,n,gl.FLOAT,false,60,o)}modelLoc=gl.getUniformLocation(pr,'uModel');normalLoc=gl.getUniformLocation(pr,'uNormal');vpLoc=gl.getUniformLocation(pr,'uVP');eyeLoc=gl.getUniformLocation(pr,'uEye');finishLoc=gl.getUniformLocation(pr,'uFinish');flexLoc=gl.getUniformLocation(pr,'uFlex');flexStartLoc=gl.getUniformLocation(pr,'uFlexStart');gl.enable(gl.DEPTH_TEST);gl.clearColor(0,0,0,0);}
const PI=Math.PI,TAU=PI*2,clamp=(x,a,b)=>Math.min(b,Math.max(a,x)),rad=d=>d*PI/180,add=(a,b)=>a.map((v,i)=>v+b[i]),sub=(a,b)=>a.map((v,i)=>v-b[i]),mul=(a,s)=>a.map(v=>v*s),dot=(a,b)=>a.reduce((v,x,i)=>v+x*b[i],0),cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]],norm=a=>mul(a,1/(Math.hypot(...a)||1)),mix=(a,b,t)=>add(mul(a,1-t),mul(b,t));const X=[1,0,0],Y=[0,1,0],Z=[0,0,1];function rot(a,d){let [x,y,z]=a;let c=Math.cos(rad(d[0])),s=Math.sin(rad(d[0]));[y,z]=[c*y-s*z,s*y+c*z];c=Math.cos(rad(d[1]));s=Math.sin(rad(d[1]));[x,z]=[c*x+s*z,-s*x+c*z];c=Math.cos(rad(d[2]));s=Math.sin(rad(d[2]));return [c*x-s*y,s*x+c*y,z]}
function basis(axis){const t=norm(axis),u=norm(cross(t,Math.abs(dot(t,Y))>.9?Z:Y)),v=norm(cross(t,u));return [t,u,v]}
function material(hex,shine=30,metal=.25,kind=0){let m=[parseInt(hex.slice(0,2),16)/255,parseInt(hex.slice(2,4),16)/255,parseInt(hex.slice(4,6),16)/255,shine,metal];m.kind=kind;return m}
const steel=material('969fa5',78,.88,8),polishedMetal=material('c9d0d3',110,.94,8),dark=material('252a2d',55,.22,4),black=material('101417',28,.12,4),gold=material('c19a4c',94,.90,8),lineMat=material('c6d9a8',15,.12,6),rubber=material('303436',12,.07,4),cork=material('bd9866',10,.08,1);
let meshes=[],motion='static',motionRig=null,meshKey='',batches=[],softwareCache=null,buildCount=0,uploadCount=0,drawCount=0,part='rod',transform=p=>p,transformNormal=n=>n;function tri(a,b,c,na,nb,nc,mat){meshes.push({part,motion,mat,local:[a,b,c],kind:mat.kind|| (mat[4]>=.5?5:mat===black||mat===dark?4:0),p:[transform(a),transform(b),transform(c)],n:[transformNormal(na),transformNormal(nb),transformNormal(nc)]})}function quad(a,b,c,d,na,nb,nc,nd,m){tri(a,b,c,na,nb,nc,m);tri(a,c,d,na,nc,nd,m)}
function tube(a,b,ra,rb,m,n=18,cap=true){let [t,u,v]=basis(sub(b,a));for(let i=0;i<n;i++){let h=i*TAU/n,k=(i+1)*TAU/n,N=add(mul(u,Math.cos(h)),mul(v,Math.sin(h))),M=add(mul(u,Math.cos(k)),mul(v,Math.sin(k)));let p=add(a,mul(N,ra)),q=add(a,mul(M,ra)),r=add(b,mul(M,rb)),s=add(b,mul(N,rb));quad(p,q,r,s,N,M,M,N,m);if(cap){tri(a,q,p,mul(t,-1),mul(t,-1),mul(t,-1),m);tri(b,s,r,t,t,t,m)}}}
function sphere(c,r,m,n=24,k=12){function P(i,j){let a=PI*i/k,b=TAU*j/n,N=[Math.cos(a),Math.sin(a)*Math.cos(b),Math.sin(a)*Math.sin(b)];return [add(c,N.map((v,l)=>v*r[l])),norm(N.map((v,l)=>v/r[l]))]}for(let i=0;i<k;i++)for(let j=0;j<n;j++){let [a,na]=P(i,j),[b,nb]=P(i+1,j),[c,nc]=P(i+1,j+1),[d,nd]=P(i,j+1);quad(a,b,c,d,na,nb,nc,nd,m)}}
function ring(c,axis,R,r,m,n=32,k=8,start=0,end=TAU){let [t,u,v]=basis(axis);function P(i,j){let a=start+(end-start)*i/n,b=j*TAU/k,dir=add(mul(u,Math.cos(a)),mul(v,Math.sin(a))),N=add(mul(dir,Math.cos(b)),mul(t,Math.sin(b)));return [add(add(c,mul(dir,R)),mul(N,r)),N]}for(let i=0;i<n;i++)for(let j=0;j<k;j++){let [a,na]=P(i,j),[b,nb]=P(i+1,j),[c,nc]=P(i+1,j+1),[d,nd]=P(i,j+1);quad(a,b,c,d,na,nb,nc,nd,m)}}
function path(points,r,m,n=10){for(let i=1;i<points.length;i++)tube(points[i-1],points[i],r,r,m,n,false)}function segment(a,b,r,m){tube(a,b,r,r,m,12)}
const rods={float:[['Бамбукова 3 м','b28742',3,.012,0],['Flagman Start','5c5b48',3.1,.012,1],['Salmo Classic','2c7354',3.3,.013,1],['Mikado River','8c282d',3.6,.014,1],['Shimano Carp','78602e',3.7,.015,1],['Daiwa Sea','164d86',3.8,.018,2]],spin:[['Ultralight','2c3a3f',2.05,.009,1],['Light','346478',2.2,.010,1],['Medium','245987',2.4,.012,1],['Medium Heavy','69463e',2.55,.014,2],['Heavy','293c38',2.7,.016,2],['Морський','123c6d',2.9,.020,2]],feeder:[['Picker 2,7 м','455442',2.7,.012,1],['Medium Feeder 3,6 м','2c424f',3.6,.014,1],['Heavy Feeder 3,9 м','47484c',3.9,.016,2],['Extra Heavy 4,2 м','344557',4.2,.019,2]]};
const reels=[['Стартова 1000','424b50','718451',.432],['Flagman 2000','a7afb1','9bab48',.48],['Salmo 3000','3d6250','7aa55c',.53],['Shimano 4000','a8a8a3','c0a13c',.58],['Daiwa 6000','3d4149','bba04d',.68],['Морська 10000','354c66','4ca0c5',.85]];
const defaultFit=()=>({rx:0,ry:0,rz:0,tilt:0,along:0,side:0,depth:0,scale:100,exitX:0,exitY:0,exitZ:0,rotor:0,bail:0,handle:0,spool:0});const fits=reels.map(()=>defaultFit());let mode='float',ri=0,ei=0,fit=fits[ei],rodRot={x:0,y:0,z:0,bend:0},cam={yaw:-7.04,pitch:34.02,zoom:100,panX:-40,panY:11},cameraTarget='all',winding=false,showLine=false,theta=0;const TACKLE_SCALE=1.30,STEM_EXTENSION=.020,TACKLE_RIGHT_SHIFT=.05,REEL_VISUAL_SCALE=1.20;let rightShiftPx=0,routeCache=null;let clearanceMm=0,proportionAudit=null,perspectiveAudit=null,guideAudit=[],projectionScale=1;let guidePoints=[],currentVP=null,currentEye=null,viewKey='',renderKey='',drawnTheta=0,lastRaster=0,lastCost=0,renderMs=0,renderCount=0,cpuRatio=.85,viewW=0,viewH=0,offsetY=0,lastComposite='',lost=false;
let rodLength=2.4, mountPoint=[.42,0,0],rollerPoint=[0,0,0];function rodP(t){return [rodLength*t,-rodRot.bend/100*rodLength*.28*Math.pow(t,2.4),0]}function tangent(t){return norm(sub(rodP(Math.min(1,t+.001)),rodP(Math.max(0,t-.001))))}function rodWorld(p){return rot(p,[rodRot.x,rodRot.y,rodRot.z])}function build(){buildCount++;meshes=[];motion='static';softwareCache=null;let info=rods[mode][ri];rodLength=info[2];let thick=info[3],wood=mode==='float'&&ri===0;let blank=material(info[1],wood?20:70,wood?.15:.40,wood?3:2),grip=info[4]===2?rubber:cork;part='rod';transform=rodWorld;transformNormal=rodWorld;const handleLen=mode==='feeder'?.46:mode==='spin'?.32:.36,seat=handleLen+.105;const tipRadius=mode==='feeder'?.0008:mode==='spin'&&ri<2?.0009:.0012;const taper=t=>thick*(1-t)*.8+tipRadius;for(let j=0;j<65;j++){let a=j/65,b=(j+1)/65;let m=blank;if(wood&&j%10===0)m=material('765331',24,.2,3);tube(rodP(a),rodP(b),taper(a),taper(b),m,14,false)}
// handle, screw reel seat, butt cap, cork banding
let gr=.009+thick*.42;tube([0,0,0],[.025,0,0],gr*.96,gr,dark);tube([.025,0,0],[handleLen,0,0],gr,gr*.86,grip,24);for(let i=1;i<17;i++){let x=.025+(handleLen-.025)*i/17;tube([x,0,0],[x+.0007,0,0],gr*(1-.14*i/17)*1.018,gr*(1-.14*i/17)*1.018,info[4]===2?black:material('9e7c54',10,.04,1),20,false)}tube([handleLen,0,0],[handleLen+.17,0,0],gr*.79,gr*.74,dark,24);for(let i=0;i<12;i++){let x=handleLen+.014+i*.009;tube([x,0,0],[x+.0022,0,0],gr*.83,gr*.83,steel,20,false)}for(let x of [handleLen+.008,handleLen+.142])tube([x,0,0],[x+.016,0,0],gr*.92,gr*.86,polishedMetal,24);tube([handleLen+.17,0,0],[handleLen+.24,0,0],gr*.80,gr*.48,grip,24);mountPoint=[seat,-gr*.81,0];
// guides: ring planes perpendicular to local rod tangent, hanging below blank.
let centers=[];guideAudit=[];let start=Math.min(.53,(seat+.40)/rodLength),N=mode==='feeder'?10:mode==='spin'?8:7;for(let i=0;i<N;i++){let t=start+(1-start)*i/(N-1),p=rodP(t),axis=tangent(t),down=norm(cross(axis,Z)),R=(mode==='float'?.015+ri*.0012:mode==='spin'?.010+ri*.0018:.017+ri*.0015)*(1-i/(N-1))**1.7+.0045,offset=taper(t)+R+.004,c=add(p,mul(down,offset));let frame=steel;ring(c,axis,R,.0011+.0002*(1-i/(N-1)),frame,30,7);ring(c,axis,R-.002,.0012,black,28,6);let foot1=add(p,mul(axis,-.021*(1-i/N))),foot2=add(p,mul(axis,.013*(1-i/N)));let rim=add(c,mul(down,-R));segment(foot1,rim,.0018,steel);segment(foot2,add(c,mul(down,-R*.65)),.0015,steel);for(let f of [foot1,foot2])tube(add(f,mul(axis,-.007)),add(f,mul(axis,.007)),taper(t)*1.18,taper(t)*1.18,dark,14,false);// The ceramic liner is at R-.002 with tube radius .0012.
 // Leave .0004 m for the line radius so it rests on the lower inner lip.
 const inner=R-.0032,contact=Math.max(0,inner-.0004),point=add(c,mul(down,contact));
 centers.push(point);guideAudit.push({radius:R,inner,contact,down:sub(point,c)[1]});
}
// Reel: origin at foot on rod. Shared transform for every component.
part='reel';let sc=reels[ei][3]*fit.scale/100*REEL_VISUAL_SCALE;let anchor=add(mountPoint,[fit.along/1000,-fit.side/1000,fit.depth/1000]);let angles=[fit.rx,fit.ry,fit.rz+fit.tilt];function local(p){return add(anchor,rot(mul(p,sc),angles))}transform=p=>rodWorld(local(p));transformNormal=n=>rodWorld(rot(n,angles));let color=material(reels[ei][1],88,.83,7),fill=material(reels[ei][2],19,.19,6),a=rad(fit.rotor),h=rad(fit.handle);
// reel foot and stem: foot stays at origin; entire body rotates around foot.
tube([-.055,-.004,0],[.050,-.004,0],.010,.010,dark,16);tube([-.040,-.008,0],[.036,-.008,0],.013,.012,steel,18);path([[.0,-.009,0],[-.012,-.031,0],[-.033,-.079-STEM_EXTENSION*.55,0],[-.036,-.11-STEM_EXTENSION,0]],.012,color,16);
 // Keep the foot fixed; move the entire body AND animation pivots down
 // along the local stem direction. No component is scaled independently.
 anchor=add(anchor,rot([0,-STEM_EXTENSION*sc,0],angles));

{ // Spinning reel: gear body, rotor, spool, bail wire and transverse crank.
let body=[-.055,-.139,0];sphere(body,[.047,.058,.036],color,40,24);
const finishDark=material(ei===0?'30383d':ei===2?'263e35':ei===5?'23354a':'353b40',90,.72,7),edgeMetal=ei===3||ei===4?gold:steel;
// Thin machined side covers, separate bearing housings and visible screw heads.
for(const side of [-1,1]){
 const z=side*.0355;
 sphere([-.064,-.145,z],[.034,.044,.0048],finishDark,32,18);
 const rim=[];for(let j=0;j<=40;j++){let q=j*TAU/40;rim.push([-.064+.031*Math.cos(q),-.145+.041*Math.sin(q),side*(.037+.001*Math.cos(q))])}path(rim,.00115,edgeMetal,7);
 for(const [x,y] of [[-.086,-.126],[-.042,-.137],[-.071,-.174]]){let a=[x,y,side*.039],b=[x,y,side*.041];tube(a,b,.0032,.0028,steel,14);segment([x-.0019,y,side*.0411],[x+.0019,y,side*.0411],.00055,black);segment([x,y-.0019,side*.0411],[x,y+.0019,side*.0411],.00055,black)}
 for(let j=0;j<4;j++){let x=-.086+j*.006,y=-.156-j*.002;segment([x,y,side*.040],[x+.008,y+.009,side*.040],.0012,black)}
}
sphere([-.066,-.150,-.026],[.027,.035,.013],dark,22,12);sphere([-.066,-.150,.026],[.027,.035,.013],color,22,12);for(let j=0;j<3;j++){let x=-.078+j*.014;sphere([x,-.169,-.034],[.003,.003,.0017],polishedMetal,10,5)}
let cy=-.142,dx=fit.spool/1000,front=.092+dx,R=.046;
// rear cone / rotor cup, stationary main shaft, alternating lip and drag knob.
tube([-.025,cy,0],[.018,cy,0],.029,.041,dark,36);tube([.012,cy,0],[.034,cy,0],.043,.047,color,40);motion='shaft';tube([.029,cy,0],[front+.018,cy,0],.014,.014,polishedMetal,22);motion='static';
// Rotor seam and thin turned-aluminium accent rings.
for(const [x,r] of [[.013,.043],[.025,.045],[.033,.046]])ring([x,cy,0],X,r,.00085,edgeMetal,48,6);
motion='spool';tube([.044+dx,cy,0],[front,cy,0],R*.84,R*.84,fill,42);for(let j=0;j<38;j++){let x=.0448+dx+j*(.046/37),m=j%4===0?fill:lineMat;ring([x,cy,0],X,R*.84,.00036,m,40,5)}for(let [x,r] of [[.037+dx,R*.92],[front,R],[front+.008,R*.94]]){tube([x,cy,0],[x+.006,cy,0],r,r*.97,ei===3||ei===4?gold:polishedMetal,42);ring([x+.003,cy,0],X,r,.0018,dark,38,7)}tube([front+.012,cy,0],[front+.023,cy,0],.022,.016,dark,24);ring([front+.021,cy,0],X,.016,.002,steel,24,6);
for(let j=0;j<14;j++){let q=j*TAU/14,dir=[0,Math.cos(q),Math.sin(q)];segment(add([front+.014,cy,0],mul(dir,.018)),add([front+.021,cy,0],mul(dir,.0165)),.0011,black)}
for(let j=0;j<18;j++){let q=j*TAU/18,dir=[0,Math.cos(q),Math.sin(q)];let p=add([front+.004,cy,0],mul(dir,R*.975));segment(p,add(p,[.0025,0,0]),.00045,steel)}

motion='rotor';let rotateRad=(p,q)=>[p[0],cy+(p[1]-cy)*Math.cos(q)-p[2]*Math.sin(q),(p[1]-cy)*Math.sin(q)+p[2]*Math.cos(q)];let ends=[];for(let j=0;j<2;j++){let q=a+j*PI,dir=[0,Math.cos(q),Math.sin(q)],base=add([.018,cy,0],mul(dir,.039)),mid=add([.044,cy,0],mul(dir,.050)),end=add([.073,cy,0],mul(dir,.050));path([base,mid,end],.008,color,14);sphere(end,[.009,.009,.009],steel,14,9);ends.push(end)}rollerPoint=ends[0];tube(add(rollerPoint,[-.004,0,0]),add(rollerPoint,[.007,0,0]),.006,.006,polishedMetal,16);
// Bail forms a real semi-circular wire between its two pivots; opened by rotation about hinge.
let bailPoints=[],open=rad(fit.bail*.95);for(let j=0;j<=30;j++){let q=j*PI/30,local=[.073+.032*Math.sin(q)*Math.cos(open),cy+.050*Math.cos(q),.057*Math.sin(q)+.032*Math.sin(q)*Math.sin(open)];bailPoints.push(rotateRad(local,a))}path(bailPoints,.0021,polishedMetal,9);
// Handle projects out of left side, crank arm rotates around its transverse axle.
motion='static';let hub=[-.059,-.151,-.036],hubEnd=[-.059,-.151,-.057];tube(hub,hubEnd,.013,.010,steel,24);motion='handle';let A=add(hubEnd,[.032*Math.cos(h),.032*Math.sin(h),-.008]),B=add(hubEnd,[.062*Math.cos(h),.062*Math.sin(h),-.020]);path([hubEnd,A,B],.0065,polishedMetal,14);tube(B,add(B,[0,0,-.026]),.011,.013,rubber,20);sphere(add(B,[0,0,-.026]),[.012,.012,.008],black,24,14);
for(let j=0;j<9;j++){let z=-.003-j*.0027;ring(add(B,[0,0,z]),Z,.0113+j*.00017,.00055,black,20,5)}
motion='static';ring(hubEnd,Z,.010,.0016,polishedMetal,24,7);motionRig={anchor,angles,sc,cy,front,hubEnd,rollerLocal:rollerPoint.slice()};
}
// All game fits have zero rotation. Bound each moving vertex over its
 // complete revolution, including the full axial stroke of the spool.
 // Use the largest grip radius of ANY rod in the catalogue, not just this rod.
 const maxRodRadius=Math.max(...Object.values(rods).flat().map(r=>(.009+r[3]*.42)*1.03));
 let nearest=-Infinity;
 for(const mesh of meshes){
   if(mesh.part!=='reel'||!['rotor','handle','spool','shaft'].includes(mesh.motion))continue;
   for(const p of mesh.local){
     const high=mesh.motion==='rotor'?motionRig.cy+Math.hypot(p[1]-motionRig.cy,p[2]):mesh.motion==='handle'?motionRig.hubEnd[1]+Math.hypot(p[0]-motionRig.hubEnd[0],p[1]-motionRig.hubEnd[1]):p[1];
     nearest=Math.max(nearest,anchor[1]+sc*high);
   }
 }
 clearanceMm=(-nearest-maxRodRadius)*1000;proportionAudit={rodLengthMm:rodLength*1000,gripDiameterMm:gr*2000,tipDiameterMm:tipRadius*2000,spoolDiameterMm:92*sc,reelScale:sc,firstGuideDiameterMm:guideAudit[0].radius*2000};
 rollerPoint=local(add(rollerPoint,[fit.exitX/1000,fit.exitY/1000,fit.exitZ/1000]));motionRig.lineStart=rodWorld(rollerPoint);motionRig.lineEnd=rodWorld(centers[0]);guidePoints=centers.map(rodWorld);part='line';transform=rodWorld;transformNormal=rodWorld;if(showLine){motion='line';path([rollerPoint,centers[0]],.00085,lineMat,7);motion='static';path([...centers,add(centers.at(-1),[.05,-.23,0])],.00085,lineMat,7)}transform=p=>p;transformNormal=n=>n;motion='static';prepareBatches();
}
const ID4=[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1];
function affine(fn){const o=fn([0,0,0]),x=sub(fn(X),o),y=sub(fn(Y),o),z=sub(fn(Z),o);return [...x,0,...y,0,...z,0,...o,1]}
function mv(m,p,w=1){return [m[0]*p[0]+m[4]*p[1]+m[8]*p[2]+m[12]*w,m[1]*p[0]+m[5]*p[1]+m[9]*p[2]+m[13]*w,m[2]*p[0]+m[6]*p[1]+m[10]*p[2]+m[14]*w]}
function inverseRot(p,d){let a=rot(p,[0,0,-d[2]]);a=rot(a,[0,-d[1],0]);return rot(a,[-d[0],0,0])}
function motionMatrices(){let r=motionRig,d=[rodRot.x,rodRot.y,rodRot.z],q=theta*PI/180,dx=.004*Math.sin(q/2.5),c=Math.cos(q),si=Math.sin(q),h=q/5,cs=Math.cos(h),sn=Math.sin(h);if(!r)return {static:ID4};
 const world=p=>rodWorld(add(r.anchor,rot(mul(p,r.sc),r.angles))),unworld=p=>mul(inverseRot(sub(inverseRot(p,d),r.anchor),r.angles),1/r.sc),
 rotor=p=>[p[0],r.cy+(p[1]-r.cy)*c-p[2]*si,(p[1]-r.cy)*si+p[2]*c],
 handle=p=>{let x=p[0]-r.hubEnd[0],y=p[1]-r.hubEnd[1];return [r.hubEnd[0]+x*cs-y*sn,r.hubEnd[1]+x*sn+y*cs,p[2]]},
 model=f=>affine(p=>world(f(unworld(p))));
 const lineStart=world(add(rotor(r.rollerLocal),[fit.exitX/1000,fit.exitY/1000,fit.exitZ/1000])),end=r.lineEnd,old=r.lineStart,oa=sub(end,old),na=sub(end,lineStart),ob=basis(oa),nb=basis(na),ratio=Math.hypot(...na)/Math.max(1e-9,Math.hypot(...oa));
 return {static:ID4,rotor:model(rotor),handle:model(handle),spool:model(p=>[p[0]+dx,p[1],p[2]]),shaft:model(p=>[.029+(p[0]-.029)*(1+dx/(r.front+.018-.029)),p[1],p[2]]),line:affine(p=>{let v=sub(p,old);return add(lineStart,add(add(mul(nb[0],dot(v,ob[0])*ratio),mul(nb[1],dot(v,ob[1]))),mul(nb[2],dot(v,ob[2]))))})};}
function prepareBatches(){let map=new Map();for(let t of meshes){let k=t.part+':'+t.motion;if(!map.has(k))map.set(k,{part:t.part,motion:t.motion,triangles:[]});map.get(k).triangles.push(t)}batches=[...map.values()];if(gl){let data=new Float32Array(meshes.length*45),o=0;for(let b of batches){b.start=o/15;for(let t of b.triangles)for(let i=0;i<3;i++){data.set(t.p[i],o);data.set(t.n[i],o+3);data.set(t.mat,o+6);data.set(t.local[i],o+11);data[o+14]=t.kind;o+=15}b.count=o/15-b.start}gl.bindBuffer(gl.ARRAY_BUFFER,buffer);gl.bufferData(gl.ARRAY_BUFFER,data,gl.STATIC_DRAW);uploadCount++}}
function meshSignature(){return JSON.stringify([mode,ri,ei,rodRot,fit,showLine])}function ensureGeometry(){let k=meshSignature();if(meshKey!==k){build();meshKey=k}}
function posed(t,m){if(t.motion==='static')return t;return {...t,p:t.p.map(p=>mv(m,p)),n:t.n.map(n=>mv(m,n,0))}}
function matmul(a,b){let o=[];for(let c=0;c<4;c++)for(let r=0;r<4;r++)o[c*4+r]=a[r]*b[c*4]+a[4+r]*b[c*4+1]+a[8+r]*b[c*4+2]+a[12+r]*b[c*4+3];return o}function look(eye,target){let z=norm(sub(eye,target)),x=norm(cross(Y,z)),y=cross(z,x);return [x[0],y[0],z[0],0,x[1],y[1],z[1],0,x[2],y[2],z[2],0,-dot(x,eye),-dot(y,eye),-dot(z,eye),1]}function projection(aspect){let f=1/Math.tan(rad(38)/2),n=.02,F=30;return [f/aspect,0,0,0,0,f,0,0,0,0,(F+n)/(n-F),-1,0,0,2*F*n/(n-F),0]}

// Preserve the approved camera and portrait framing, anchored at the bottom.
function view(W,H){
 const baseH=Math.min(H,Math.round(W/.85));
 viewW=W;viewH=Math.min(H,Math.ceil(baseH*TACKLE_SCALE));offsetY=H-viewH;
 V.style.height=viewH+'px';V.style.width=W+'px';
 // Reframe the starter float rod with a slightly lower viewing angle.
 // The same camera applies to every reel on this rod, so swapping reels
 // preserves their relative physical scale. Other rods keep their camera.
 const cameraAt=degrees=>{
  let focus=rodWorld([rodLength*.40,0,0]),yaw=rad(cam.yaw),pitch=rad(degrees),d=rodLength*1.06*100/cam.zoom;
  let eye=add(focus,[-Math.cos(yaw)*Math.cos(pitch)*d,Math.sin(pitch)*d,Math.sin(yaw)*Math.cos(pitch)*d]);
  let direction=norm(sub(focus,eye)),right=norm(cross(direction,Y)),up=cross(right,direction),pan=add(mul(right,cam.panX/100*d*.38),mul(up,cam.panY/100*d*.38));
  eye=add(eye,pan);focus=add(focus,pan);
  return {eye,vp:matmul(projection(W/baseH),look(eye,focus))};
 };
 const original=cameraAt(cam.pitch),starterView=mode==='float'&&ri===0;
 let baseVP=original.vp;currentEye=original.eye;
 const px=(m,p)=>{const [x,y,z]=p,c=m[3]*x+m[7]*y+m[11]*z+m[15];return [(m[0]*x+m[4]*y+m[8]*z+m[12])/c*W,(m[1]*x+m[5]*y+m[9]*z+m[13])/c*baseH]};
 const butt=rodWorld([0,0,0]),tip=rodWorld([rodLength,0,0]),a0=px(original.vp,butt),b0=px(original.vp,tip);
 if(starterView){
  const next=cameraAt(cam.pitch-4),a1=px(next.vp,butt),b1=px(next.vp,tip),u=[b1[0]-a1[0],b1[1]-a1[1]],v=[b0[0]-a0[0],b0[1]-a0[1]],den=u[0]*u[0]+u[1]*u[1];
  const ca=(u[0]*v[0]+u[1]*v[1])/den,cb=(u[0]*v[1]-u[1]*v[0])/den;
  const tx=a0[0]-ca*a1[0]+cb*a1[1],ty=a0[1]-cb*a1[0]-ca*a1[1];
  baseVP=matmul([ca,cb*W/baseH,0,0,-cb*baseH/W,ca,0,0,0,0,1,0,tx/W,ty/baseH,0,1],next.vp);currentEye=next.eye;
 }
 const rp=(p)=>rodWorld(add(motionRig.anchor,rot(mul(p,motionRig.sc),motionRig.angles)));
 const center=rp([motionRig.front,motionRig.cy,0]),side=rp([motionRig.front,motionRig.cy,.046]),low=rp([motionRig.front,motionRig.cy-.046,0]);
 const span=(m,p,q)=>{const a=px(m,p),b=px(m,q);return Math.hypot(a[0]-b[0],a[1]-b[1])};
 perspectiveAudit={active:starterView,pitch:cam.pitch-(starterView?4:0),anchorError:Math.max(Math.hypot(px(baseVP,butt)[0]-a0[0],px(baseVP,butt)[1]-a0[1]),Math.hypot(px(baseVP,tip)[0]-b0[0],px(baseVP,tip)[1]-b0[1]))/2,reelWidthGain:span(baseVP,center,side)/span(original.vp,center,side),reelHeightGain:span(baseVP,center,low)/span(original.vp,center,low)};
 // Uniform pixel-space enlargement around the original bottom-right
 // grip anchor, without changing the approved camera perspective.
 const sx=TACKLE_SCALE,sy=TACKLE_SCALE*baseH/viewH;
 rightShiftPx=Math.min(24,W*TACKLE_RIGHT_SHIFT);currentVP=matmul([sx,0,0,0,0,sy,0,0,0,0,1,0,1-sx+2*rightShiftPx/W,sy-1,0,1],baseVP);routeCache=null;
 const basePoint=p=>{let [x,y,z]=p,m=baseVP,a=m[0]*x+m[4]*y+m[8]*z+m[12],b=m[1]*x+m[5]*y+m[9]*z+m[13],c=m[3]*x+m[7]*y+m[11]*z+m[15];return [(a/c+1)*W/2,(1-b/c)*baseH/2]};
 const a=rodWorld([0,0,0]),b=rodWorld([rodLength,0,0]),oldA=basePoint(a),oldB=basePoint(b),newA=point(a),newB=point(b);
 projectionScale=Math.hypot(newA[0]-newB[0],newA[1]-newB[1])/Math.hypot(oldA[0]-oldB[0],oldA[1]-oldB[1]);
}
function point(p){let m=currentVP,[x,y,z]=p,a=m[0]*x+m[4]*y+m[8]*z+m[12],b=m[1]*x+m[5]*y+m[9]*z+m[13],c=m[3]*x+m[7]*y+m[11]*z+m[15];return [(a/c+1)*viewW/2,(1-b/c)*viewH/2]}
function flexParams(bend,start){const bottom=point(rodWorld([0,0,0]))[1],top=point(guidePoints.at(-1))[1];return {bottom,top,amount:bend,start}}
function shift(y,f){let t=clamp((f.bottom-y)/Math.max(1,f.bottom-f.top),0,1),u=clamp((t-f.start)/(1-f.start),0,1);return f.amount*u*u}
function raster(f,now,quality,fps){
 const costStart=performance.now();
 let ratio=gl?Math.min(devicePixelRatio||1,quality==='high'?1.65:quality==='eco'?.85:1.2):Math.min(devicePixelRatio||1,quality==='eco'?.65:cpuRatio);
 let w=Math.max(1,Math.round(viewW*ratio)),h=Math.max(1,Math.round(viewH*ratio)),resized=C.width!==w||C.height!==h;
 if(resized){C.width=w;C.height=h;softwareCache=null;lastComposite='';}
 let mats=motionMatrices(),vp=currentVP,eye=currentEye;
 if(gl){
  gl.viewport(0,0,w,h);gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);
  gl.uniformMatrix4fv(vpLoc,false,new Float32Array(vp));gl.uniform3fv(eyeLoc,new Float32Array(eye));gl.uniform1f(finishLoc,1);
  gl.uniform4fv(flexLoc,new Float32Array([1-2*f.top/viewH,1-2*f.bottom/viewH,2*f.amount/viewW,0]));gl.uniform1f(flexStartLoc,f.start);
  gl.bindBuffer(gl.ARRAY_BUFFER,buffer);
  for(let b of batches){let m=new Float32Array(mats[b.motion]||ID4);gl.uniformMatrix4fv(modelLoc,false,m);gl.uniformMatrix4fv(normalLoc,false,m);gl.drawArrays(gl.TRIANGLES,b.start,b.count)}
 }else softwareRender(vp,eye,w,h,'all',mats);
 drawnTheta=theta;lastRaster=now;drawCount++;renderCount++;lastCost=performance.now()-costStart;renderMs=renderMs?renderMs*.88+lastCost*.12:lastCost;
}
function compose(f){
 if(gl)return;
 const w=C.width,h=C.height,sy=h/viewH,sx=w/viewW,key=[renderCount,f.amount.toFixed(3),f.start,w,h].join('|');if(lastComposite===key)return;lastComposite=key;
 if(V.width!==w||V.height!==h){V.width=w;V.height=h}
 composite.clearRect(0,0,w,h);
 if(Math.abs(f.amount)<.005){composite.drawImage(C,0,0);return}
 // Warp the cached 3D render in short horizontal bands; the butt and reel
 // are below the flex region and remain rigid. The guide projection uses
 // the exact same displacement.
 const step=Math.max(2,Math.round(3*sy));
 for(let y=0;y<h;y+=step){let n=Math.min(step,h-y),dx=shift((y+n/2)/sy,f)*sx;composite.drawImage(C,0,y,w,n,dx,y,w,n)}
}
function sample(g,now,quality,fps,start,aim){
 if(lost)return null;
 let size=[g.W,g.H,mode,ri,ei,aim].join('|');
 let modelChanged=meshKey!==meshSignature();
 if(modelChanged){ensureGeometry();viewKey='';}
 if(viewKey!==size){cam.yaw=-7.04+aim;view(g.W,g.H);viewKey=size;renderKey='';lastComposite='';}
 let f=flexParams(g.bend,start),force=renderKey!==[viewKey,quality,fps].join('|'),changed=theta!==drawnTheta;
 // On the software path, cache the stationary triangles and limit work
 // to a safe budget; keep the visible line locked to the last drawn rotor.
 const interval=gl?1000/fps:Math.max(1000/fps,Math.min(80,renderMs*1.25));
 if(force||(gl&&(changed||lastFlex!==f.amount||lastStart!==f.start))||(!gl&&changed&&now-lastRaster>=interval-2)){
  raster(f,now,quality,fps);renderKey=[viewKey,quality,fps].join('|');lastFlex=f.amount;lastStart=f.start;
 }
 compose(f);
 // Reuse the projected route when the rendered rotor and flex are unchanged.
 if(routeCache&&routeCache.theta===drawnTheta&&routeCache.bend===f.amount&&routeCache.start===f.start)return routeCache.value;
 const mats=(()=>{let a=theta;theta=drawnTheta;try{return motionMatrices()}finally{theta=a}})();
 const p0=mv(mats.line||ID4,motionRig.lineStart);
 const points=[p0,...guidePoints].map(p=>{let q=point(p);return [q[0]+shift(q[1],f),q[1]+offsetY]});
 const reel=point(rodWorld(add(motionRig.anchor,rot(mul([-.02,-.142,0],motionRig.sc),motionRig.angles))));
 const value={d:points.map(([x,y],i)=>`${i?'L':'M'}${x.toFixed(2)} ${y.toFixed(2)}`).join(' '),tip:points.at(-1),button:[reel[0],reel[1]+offsetY],points};routeCache={theta:drawnTheta,bend:f.amount,start:f.start,value};return value;
}
let lastFlex=NaN,lastStart=NaN;
function softwareRender(vp,eye,w,h,selection,mats){
 const L=norm([-.25,.95,-.6]),F=norm([.4,.2,1]),soft=norm([-.65,.75,-.18]),strip=norm([.83,.22,.51]);
 const key=JSON.stringify([vp,w,h,selection,enhanced]);let cached=softwareCache&&softwareCache.key===key;if(!cached)softwareCache={key,image:ctx.createImageData(w,h),depth:new Float32Array(w*h)};const cache=softwareCache;
 const image=cache.work|| (cache.work=ctx.createImageData(w,h)),out=image.data,depth=cache.workDepth||(cache.workDepth=new Float32Array(w*h));if(cached){out.set(cache.image.data);depth.set(cache.depth)}else{out.fill(0);depth.fill(Infinity)}
 const clamp01=x=>Math.max(0,Math.min(1,x));const hash=(x,y,z)=>{let q=Math.sin(x*12.9898+y*78.233+z*39.425)*4375.8545;return q-Math.floor(q)};
 function project(p){let [x,y,z]=p,a=vp[0]*x+vp[4]*y+vp[8]*z+vp[12],b=vp[1]*x+vp[5]*y+vp[9]*z+vp[13],c=vp[3]*x+vp[7]*y+vp[11]*z+vp[15];return c>.025?[(a/c+1)*w/2,(1-b/c)*h/2,1/c]:null}
 const lightCache=new Map();
 function shade(t,i){let p=t.p[i],N=norm(t.n[i]),q=t.local[i],m=t.mat,k=t.kind,key=[...p,...N,...m,k].map(x=>Math.round(x*100000)).join(',');let old=lightCache.get(key);if(old)return old;
  let V=norm(sub(eye,p)),nv=clamp01(dot(N,V)),nd=Math.max(0,dot(N,L)),fill=Math.max(0,dot(N,F)),H=norm(add(L,V)),[r,g,b,shin,metal]=m;
  let d=.43+.72*nd+.20*fill,sp=Math.pow(Math.max(0,dot(N,H)),shin)*metal,rm=Math.pow(1-nv,3)*metal*.2,c=[r*d+sp+.35*rm,g*d+.96*sp+.5*rm,b*d+.88*sp+.65*rm];
  if(enhanced){let factor=1,rough=.5,n=hash(Math.floor(q[0]*530),Math.floor(q[1]*530),Math.floor(q[2]*530));
   if(k===1){factor=.95+.09*hash(Math.floor(q[0]*85),Math.floor(q[1]*500),Math.floor(q[2]*500));rough=.86}else if(k===2){factor=.96+.05*Math.sin(q[0]*1600+Math.atan2(q[2],q[1])*22)*Math.sin(q[0]*1600-Math.atan2(q[2],q[1])*22);rough=.27}else if(k===3){factor=.92+.12*n;rough=.52}else if(k===4){factor=.97+.06*n;rough=.84}else if(k===6){factor=.96+.07*n;rough=.58}else if(k===7){factor=.98+.04*n;rough=.20}else if(k===8){factor=.97+.035*n;rough=.16}
   let R=sub(mul(N,2*nv),V),sky=clamp01((R[1]+.25)/.60);sky=sky*sky*(3-2*sky);let horizon=Math.exp(-(((R[1]+.025)*9)**2)),softbox=Math.pow(Math.max(0,dot(R,soft)),12),stripe=Math.exp(-(((dot(R,strip)-.38)*8)**2)),darkStrip=Math.exp(-(((R[0]+.16)*10)**2)),edge=Math.pow(1-nv,5),env=mix([.035,.056,.061],[.63,.79,.91],sky).map((v,j)=>(v+[.18,.20,.13][j]*horizon+[1,.92,.78][j]*softbox*.85+[.82,.88,.93][j]*stripe*.52)*(1-.38*darkStrip)),light=.35+.72*nd+.18*fill,gloss=Math.pow(Math.max(0,dot(N,H)),150-140*rough);
   c=[r,g,b].map((v,j)=>{v*=factor;let f0=.035*(1-metal)+v*metal,fres=f0+(1-f0)*edge;return Math.pow(Math.max(0,v*light*(1-.72*metal)+env[j]*fres*(1+.14*metal)+[1,.96,.88][j]*gloss*(.10+.48*metal)),.87)})
  }c=c.map(v=>255*clamp01(v));lightCache.set(key,c);return c;
 }
 for(let pass of (cached?['moving']:['static','moving'])){for(let batch of batches){if((batch.motion==='static')!==(pass==='static')||(selection!=='all'&&batch.part!==selection))continue;for(let raw of batch.triangles){let t=posed(raw,mats[raw.motion]);let p=t.p.map(project);if(p.some(v=>!v))continue;let [a,b,c]=p;let x0=Math.max(0,Math.floor(Math.min(a[0],b[0],c[0]))),x1=Math.min(w-1,Math.ceil(Math.max(a[0],b[0],c[0]))),y0=Math.max(0,Math.floor(Math.min(a[1],b[1],c[1]))),y1=Math.min(h-1,Math.ceil(Math.max(a[1],b[1],c[1])));if(x0>x1||y0>y1)continue;
  let den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1]);if(Math.abs(den)<.00001)continue;
  // Depth test all triangle surfaces; per-vertex lighting is interpolated across the projected face.
  let A=null,B=null,D=null;let k=t.kind;for(let y=y0;y<=y1;y++)for(let x=x0;x<=x1;x++){
   let u=((b[1]-c[1])*(x+.5-c[0])+(c[0]-b[0])*(y+.5-c[1]))/den,v=((c[1]-a[1])*(x+.5-c[0])+(a[0]-c[0])*(y+.5-c[1]))/den,z=1-u-v;if(u<-.0001||v<-.0001||z<-.0001)continue;let inv=u*a[2]+v*b[2]+z*c[2],d=1/inv,j=y*w+x;if(d>=depth[j])continue;depth[j]=d;if(!A){A=shade(t,0);B=shade(t,1);D=shade(t,2)}
   let noise=enhanced&&k===1?(((x*73856093^y*19349663)>>>0)%19-9)*.48:enhanced&&(k===7||k===8)?(((x*19349663^y*83492791)>>>0)%13-6)*.28:0;let o=j*4;out[o]=u*A[0]+v*B[0]+z*D[0]+noise;out[o+1]=u*A[1]+v*B[1]+z*D[1]+noise;out[o+2]=u*A[2]+v*B[2]+z*D[2]+noise;out[o+3]=255;
  }
 } }if(pass==='static'){cache.image.data.set(out);cache.depth.set(depth)}}ctx.putImageData(image,0,0);
}

function setGear(m,r,e){mode=m;ri=r;ei=e;fit=fits[e]}
function advance(dt,rate){theta=(theta+dt*rate)%1800}
function hide(){V.style.visibility='hidden'}
function show(){if(V.style.visibility!=='visible')V.style.visibility='visible'}
function dispose(){V.remove();if(gl){gl.deleteBuffer(buffer);gl.getExtension('WEBGL_lose_context')?.loseContext()}meshes=[];batches=[];softwareCache=null;C.width=C.height=1}
function debug(){return {backend:gl?'webgl':'software',mode,rod:ri,reel:ei,theta:drawnTheta,requestedTheta:theta,buildCount,uploadCount,drawCount,renderMs,triangles:meshes.length,view:[viewW,viewH,offsetY],projectionScale,rightShiftPx,clearanceMm,proportionAudit,perspectiveAudit,stemExtensionMm:STEM_EXTENSION*reels[ei][3]*fit.scale*10*REEL_VISUAL_SCALE,guideAudit,lost}}
V.addEventListener('webglcontextlost',e=>{e.preventDefault();lost=true;V.style.visibility='hidden'});
return {V,setGear,advance,sample,hide,show,dispose,debug};

}
