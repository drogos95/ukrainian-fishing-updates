from pathlib import Path
import sys,hashlib
p,out=map(Path,sys.argv[1:3])
raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='44dbeec70033209556a6c7e94886cccbd4eb8efd1acb131a5f8c34b0c95f4ce1'
s=raw.decode()
def replace(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b)
# r217: distant birds have separate anatomy, not the rounded songbird model.
# 20 cached wing poses per species; no new per-frame path generation after warmup.
replace("function birdArt(kind,frame,perched,look){", """const flyoverArt=new Map(),flyoverFrames=20;
function flyoverFrame(kind,age,seed){
 const period=kind==='gull'?4.6:3.7,active=kind==='gull'?2.1:2.5,beats=kind==='gull'?4:7;
 const q=((age+seed*.37)%period+period)%period;
 if(q>=active)return 0;
 // Complete whole wing beats before a glide; ease the beginning/end of the burst.
 const u=q/active,cycles=beats*(u-.14*Math.sin(2*Math.PI*u)/(2*Math.PI));
 return Math.floor((cycles%1)*flyoverFrames)%flyoverFrames;
}
function flyoverBirdArt(kind,frame){
 const key=kind+':'+frame;if(flyoverArt.has(key))return flyoverArt.get(key);
 const c=document.createElement('canvas');c.width=480;c.height=320;
 const g=c.getContext('2d');g.scale(5,5);
 const sea=kind==='gull',phase=frame*2*Math.PI/flyoverFrames,flap=Math.sin(phase);
 const colors=sea?{back:'#a1a9a8',mid:'#d1d4cd',belly:'#eeeae0',tip:'#343d42',dark:'#727d80',head:'#e6e5db',bill:'#9e8957'}:{back:'#3e4548',mid:'#555d60',belly:'#6b7170',tip:'#242c30',dark:'#313a3e',head:'#41494b',bill:'#383b39'};
 const fill=(color,fn)=>{g.fillStyle=color;g.beginPath();fn();g.closePath();g.fill();};
 const ellipse=(color,x,y,rx,ry,rot=0)=>{g.fillStyle=color;g.beginPath();g.ellipse(x,y,rx,ry,rot,0,Math.PI*2);g.fill();};
 function wing(near){
  // Shoulder, elbow and wrist move together; feathers follow the wrist.
  // The distant wing is foreshortened and slightly offset.
  const reach=near?1:.75,f=flap*reach,base=near?2:-3;
  const sy=31+base,ey=sy+f*(sea?12:14),wy=sy+f*(sea?20:23),ty=sy+f*(sea?24:25)+(near?5:-5);
  const sx=53,ex=44,wx=29+(1-Math.abs(f))*2,tx=(sea?7:11)+(near?0:8)+Math.abs(f)*4;
  const grad=g.createLinearGradient(sx,sy,tx,ty===sy?ty+1:ty);
  grad.addColorStop(0,near?colors.mid:colors.dark);grad.addColorStop(.48,near?colors.back:colors.mid);grad.addColorStop(.82,colors.dark);grad.addColorStop(1,colors.tip);
  fill(grad,()=>{
   g.moveTo(sx,sy);g.bezierCurveTo(51,sy-5,ex+5,ey-5,ex,ey-3);
   g.quadraticCurveTo(wx+4,wy-5,wx,wy-4);
   g.quadraticCurveTo(tx+9,ty-5,tx,ty);
   if(sea){g.quadraticCurveTo(tx+7,ty+4,wx-2,wy+6);}
   else{g.lineTo(tx+5,ty+4);g.lineTo(tx+9,ty+3);g.lineTo(tx+8,ty+7);g.lineTo(tx+14,ty+5);g.lineTo(tx+13,ty+9);g.lineTo(tx+20,ty+7);}
   g.quadraticCurveTo(ex-5,ey+8,ex+2,ey+6);g.quadraticCurveTo(57,sy+6,sx,sy);
  });
  g.save();g.globalAlpha=near?.38:.20;g.strokeStyle=colors.tip;g.lineWidth=.5;g.lineCap='round';
  for(let i=0;i<6;i++){const k=i/5;g.beginPath();g.moveTo(wx+3+k*12,wy+(ey-wy)*k);g.quadraticCurveTo(wx-4+k*14,wy+3+(ey-wy)*k,tx+7+k*(wx-tx),ty+3+(wy-ty)*k);g.stroke();}
  g.restore();
  if(sea){fill(colors.tip,()=>{g.moveTo(tx,ty);g.quadraticCurveTo(tx+6,ty-3,tx+13,ty-3+(wy-ty)*.4);g.lineTo(tx+12,ty+4+(wy-ty)*.4);g.quadraticCurveTo(tx+5,ty+2,tx,ty);});}
 }
 wing(false);
 // Narrow tail, tapered fusiform torso, short neck and modest head/beak.
 fill(colors.dark,()=>{g.moveTo(40,30);g.quadraticCurveTo(28,29,17,31);g.lineTo(9,35);g.lineTo(21,36);g.lineTo(12,40);g.quadraticCurveTo(29,37,43,35);});
 const body=g.createLinearGradient(0,25,0,40);body.addColorStop(0,colors.back);body.addColorStop(.53,colors.mid);body.addColorStop(1,colors.belly);
 fill(body,()=>{g.moveTo(27,34);g.bezierCurveTo(36,25,52,25,64,29);g.quadraticCurveTo(70,31,72,34);g.bezierCurveTo(61,41,40,39,27,34);});
 wing(true);
 ellipse(colors.head,68,29,sea?6.2:5.4,4.5,-.13);
 fill(colors.bill,()=>{g.moveTo(72,28);g.lineTo(sea?82:78,30);g.lineTo(72,31.5);});
 ellipse('#242a2a',70,27.8,.75,.65);
 // Very restrained contrast for birds seen against a distant sky.
 wildlifeRelief(c,sea?305:304);flyoverArt.set(key,c);return c;
}
function birdArt(kind,frame,perched,look){
 if(kind!=='songbird'&&!perched)return flyoverBirdArt(kind,frame);""")
replace("frame=perched?0:(p.kind!=='songbird'&&Math.sin(p.age*1.2+p.seed)>.4?6:Math.floor(p.age*(p.kind==='songbird'?48:22))%8)", "frame=perched?0:(p.kind==='songbird'?Math.floor(p.age*48)%8:flyoverFrame(p.kind,p.age,p.seed))")
# Clamp visual tilt only, preserving the approved varied travel path.
replace("if(p.wave)nc.rotate(Math.atan(p.passSlope));","if(p.wave)nc.rotate(Math.max(-.24,Math.min(.24,Math.atan(p.passSlope))));")
replace("return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,", """return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,flyoverArtAudit:()=>{if(!wildlifeLab())return null;return ['bird','gull'].map(kind=>({kind,frames:Array.from({length:flyoverFrames},(_,i)=>{const c=flyoverBirdArt(kind,i);return {width:c.width,height:c.height,png:c.toDataURL()};}),sequence:Array.from({length:240},(_,i)=>flyoverFrame(kind,i/60,0))}));},""")
assert s[:s.index('const WaterFX=')]==raw.decode()[:raw.decode().index('const WaterFX=')]
out.write_bytes(s.encode())
