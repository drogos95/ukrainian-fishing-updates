from pathlib import Path
import sys,hashlib,re
p,out=map(Path,sys.argv[1:3])
raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()==sys.argv[3]
s=raw.decode()
# Replace the entire airborne bird renderer, independent of the r217 candidate outcome.
a=s.index('const flyoverArt=new Map()') if 'const flyoverArt=new Map()' in s else s.index('function birdArt(kind,frame,perched,look){')
b=s.index('function birdDraw(weather,mode,time,a,b,dark)',a)
art="""// r218: species-specific anatomy, projected jointed wings and layered feather surfaces.
const birdFrames=20;
function realisticBirdFrame(kind,age,seed){
 if(kind==='songbird')return Math.floor((age*7.0+seed)*birdFrames)%birdFrames;
 const period=kind==='gull'?5.1:3.9,active=kind==='gull'?2.7:2.8,beats=kind==='gull'?5:8;
 const q=((age+seed*.37)%period+period)%period;
 return q>=active?0:Math.floor((q/active*beats%1)*birdFrames);
}
function birdArt(kind,frame,perched,look){
 const key=[kind,perched?0:frame,perched,perched?look:0].join(':');
 if(birdLife.art.has(key))return birdLife.art.get(key);
 const c=document.createElement('canvas');c.width=480;c.height=320;
 const g=c.getContext('2d');g.scale(5,5);
 const gull=kind==='gull',small=kind==='songbird';
 const col=gull?{back:'#919c9e',cover:'#aeb7b7',flight:'#879393',tip:'#303b40',belly:'#e2e4df',head:'#e4e4de',tail:'#d9ded9',bill:'#b3a16b',leg:'#a18d77'}:small?{back:'#72695c',cover:'#887a65',flight:'#5b554c',tip:'#433f38',belly:'#b5aa94',head:'#817664',tail:'#62574b',bill:'#6a6459',leg:'#877867'}:{back:'#4a5154',cover:'#63696a',flight:'#4c5558',tip:'#30393c',belly:'#777d7a',head:'#51595a',tail:'#41494c',bill:'#555952',leg:'#656761'};
 const path=(paint,fn)=>{g.fillStyle=paint;g.beginPath();fn();g.closePath();g.fill();};
 const gradient=(x,y,X,Y,stops)=>{const d=g.createLinearGradient(x,y,X,Y);for(const [p,v] of stops)d.addColorStop(p,v);return d;};
 const phase=(frame%birdFrames)*2*Math.PI/birdFrames,flap=Math.sin(phase),twist=Math.cos(phase);
 function wing(side){
  // 3-D planform: leading edge, elbow, wrist, primary tip, broad trailing edge.
  // Each point projects lateral distance and vertical flapping into the scene.
  const reach=small?.78:gull?1:.94,near=side>0;
  const proj=(x,span,chord=0)=>{
   const u=span*reach;
   const lift=flap*u*(.49+.09*Math.abs(flap));
   return [x+side*u*.31+twist*u*.055,29+side*u*.26-lift+chord];
  };
  const root=proj(56,0,-2),elbow=proj(55,13,-4),wrist=proj(gull?47:45,25,-3);
  const tip=proj(gull?30:28,38,0),tipBack=proj(gull?25:20,35,5);
  const prim=proj(gull?24:22,27,10),sec=proj(32,17,13),inner=proj(39,6,10),base=proj(45,0,4);
  const p=(v)=>g.lineTo(...v);
  const shape=()=>{
   g.moveTo(...root);g.quadraticCurveTo(elbow[0]+4,elbow[1]-2,...elbow);
   g.quadraticCurveTo(wrist[0]+4,wrist[1]-2,...wrist);
   g.quadraticCurveTo(tip[0]+5,tip[1]-1,...tip);
   if(gull){g.quadraticCurveTo(tip[0]-1,tip[1]+3,...tipBack);}
   else{p(tipBack);p([tipBack[0]+2,tipBack[1]+1.8]);p([tipBack[0]+5,tipBack[1]+.5]);p([tipBack[0]+6,tipBack[1]+2.1]);}
   g.quadraticCurveTo(prim[0]-3,prim[1]+1,...prim);
   g.quadraticCurveTo(sec[0]-2,sec[1]+2,...sec);
   g.quadraticCurveTo(inner[0]-2,inner[1]+1,...inner);p(base);
  };
  const paint=gradient(root[0],root[1],prim[0],prim[1],[[0,near?col.cover:col.back],[.38,col.back],[.75,col.flight],[1,col.tip]]);
  path(paint,shape);
  g.save();g.beginPath();shape();g.closePath();g.clip();
  // Overlapping primary and secondary feathers; low contrast, no outlined cartoon edges.
  for(let i=0;i<9;i++){
   const k=i/8,start=proj(53-9*k,7+20*k,-.7),end=proj(34-13*k,13+22*k,11-5*k);
   g.strokeStyle=i%2?'rgba(23,30,30,.25)':'rgba(238,236,217,.16)';
   g.lineWidth=small?.48:.65;g.beginPath();g.moveTo(...start);g.quadraticCurveTo((start[0]+end[0])/2+2,(start[1]+end[1])/2,...end);g.stroke();
  }
  if(gull){
   const q=proj(37,29,-10),r=proj(17,29,16);
   path(col.tip,()=>{g.moveTo(...q);g.lineTo(...proj(45,45,-9));g.lineTo(...proj(12,45,18));g.lineTo(...r);});
   const dot=proj(30,35,3);g.fillStyle='rgba(237,239,233,.78)';g.beginPath();g.ellipse(dot[0],dot[1],1.1,.7,0,0,Math.PI*2);g.fill();
  }
  g.restore();
 }
 const cy=perched?37:32,headX=small?64:68,headY=perched?cy-9:cy-4;
 if(!perched)wing(-1);
 // Narrow layered tail, species-specific breast and neck, no oversized head.
 path(col.tail,()=>{g.moveTo(40,cy-1);g.quadraticCurveTo(28,cy,13,cy+4);g.lineTo(10,cy+7);g.quadraticCurveTo(24,cy+8,42,cy+4);});
 const torso=gradient(40,cy-9,44,cy+9,[[0,col.back],[.48,col.cover],[.78,col.belly],[1,col.belly]]);
 path(torso,()=>{g.moveTo(27,cy+3);g.bezierCurveTo(37,cy-7,51,cy-9,61,cy-5);g.quadraticCurveTo(65,cy-4,headX-2,headY+1);g.quadraticCurveTo(headX+1,headY+5,65,cy+2);g.bezierCurveTo(59,cy+10,39,cy+9,27,cy+3);});
 if(perched){
  path(gradient(48,cy-7,36,cy+5,[[0,col.cover],[1,col.flight]]),()=>{g.moveTo(56,cy-5);g.quadraticCurveTo(44,cy-9,31,cy+4);g.quadraticCurveTo(43,cy+9,56,cy-5);});
  g.strokeStyle=col.leg;g.lineWidth=.85;g.lineCap='round';
  for(const x of [43,50]){g.beginPath();g.moveTo(x,cy+6);g.lineTo(x-1,cy+11);g.lineTo(x+1,50.5);g.lineTo(x+5,50.5);g.stroke();}
 }else wing(1);
 const hx=headX+(perched&&look?-3:0),hy=headY;
 path(gradient(hx,hy-5,hx,hy+5,[[0,col.head],[1,col.belly]]),()=>{g.moveTo(hx-6,hy+1);g.bezierCurveTo(hx-7,hy-6,hx+1,hy-7,hx+4,hy-3);g.quadraticCurveTo(hx+8,hy+2,hx+2,hy+5);g.quadraticCurveTo(hx-4,hy+5,hx-6,hy+1);});
 path(col.bill,()=>{g.moveTo(hx+4,hy-1);g.quadraticCurveTo(hx+8,hy-1,hx+(gull?13:9),hy+1);g.lineTo(hx+4,hy+2);});
 if(gull){g.fillStyle='#8e6e58';g.fillRect(hx+9,hy+.9,1.2,.65);}
 g.fillStyle='#30352f';g.beginPath();g.ellipse(hx+2,hy-.9,.8,.65,0,0,Math.PI*2);g.fill();
 wildlifeRelief(c,gull?305:small?303:304);
 // Bounded cache; renders occur only for new poses, not on every RAF.
 if(birdLife.art.size>=64)birdLife.art.delete(birdLife.art.keys().next().value);
 birdLife.art.set(key,c);return c;
}
"""
s=s[:a]+art+s[b:]
s,n=re.subn(r'frame=perched\?0:.*?,look=', 'frame=perched?0:realisticBirdFrame(p.kind,p.age,p.seed),look=',s,count=1)
assert n==1
s=s.replace('if(p.wave)nc.rotate(Math.atan(p.passSlope));','if(p.wave)nc.rotate(Math.max(-.24,Math.min(.24,Math.atan(p.passSlope))));')
if 'flyoverArtAudit:' in s:
 s,n=re.subn(r'flyoverArtAudit:.*?(?=duckEscapeAudit:)', '',s,count=1,flags=re.S)
 assert n==1
needle='return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,'
assert s.count(needle)==1
s=s.replace(needle,needle+"""birdRealismAudit:()=>{if(!wildlifeLab())return null;return ['songbird','bird','gull'].map(kind=>({kind,frames:Array.from({length:birdFrames},(_,i)=>{const c=birdArt(kind,i,false,0),data=c.getContext('2d').getImageData(0,0,c.width,c.height).data;let pixels=0;for(let j=3;j<data.length;j+=4)if(data[j]>32)pixels++;return {width:c.width,height:c.height,pixels,png:c.toDataURL()};}),sequence:Array.from({length:360},(_,i)=>realisticBirdFrame(kind,i/60,0))}));},""")
assert s[:s.index('const WaterFX=')]==raw.decode()[:raw.decode().index('const WaterFX=')]
out.write_bytes(s.encode())
