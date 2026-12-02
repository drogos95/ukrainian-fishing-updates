from pathlib import Path
import sys,re,hashlib
base,stable,out=map(Path,sys.argv[1:4])
raw=base.read_bytes(); st=stable.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='1b5716be02251348ed2d364dc6ed7e72a1107ea4081ec714335cd58b06914e68'
assert hashlib.sha256(st).hexdigest()=='79a0aa3de045571104ba9458a6f864f92bcd55629ceb7007e3841deb8c349e2f'
s=raw.decode(); live=st.decode()
def replace(a,b,n=1):
 global s
 assert s.count(a)==n,(a[:100],s.count(a),n)
 s=s.replace(a,b)
def section(x,a,b):
 start=x.index(a);return x[start:x.index(b,start)]
# Restore the actual moving water surface (not just highlights) from the stable renderer.
a=' function draw(dt=.04)';b=' let nextFrame=0,'
replace(section(s,a,b),section(live,a,b))
replace("const isLeaf=kind==='leaf',nativeField=isLeaf?leafBend:depthPlantBend,field=(x,y,t,w)=>(isLeaf?.86:.88)*nativeField(x,y,t,w);","const isLeaf=kind==='leaf',field=isLeaf?leafBend:depthPlantBend;")
replace("const hz=mode==='eco'?8:mode==='high'?16:12;","const hz=mode==='eco'?12:mode==='high'?24:18;",2)
replace("const plantDepth={near:1.22,mid:.52,far:.16};","const plantDepth={near:1,mid:.43,far:.13};")
# Retain expanded ripple coverage, restore stable highlight strength.
replace("ctx.globalAlpha=Math.min(.62,boost*weatherStrength*(j===0?.50:.28));","ctx.globalAlpha=Math.min(1,boost*weatherStrength*(j===0?.72:.43));")
# Restore smooth cadence when performance allows, keep action priority and adaptive raster budget.
replace("const waterFPS=Math.min(targetFPS(),action?20:home?24:mode==='high'?30:mode==='eco'?18:24);","const waterFPS=Math.min(targetFPS(),action?20:home?24:mode==='eco'?24:mode==='high'?60:40);")
# All seven existing species already have monotonic distance scaling: retain exact formulas and anchors.
# Cached high-resolution vector raster sprites: no per-frame filters or additional RAF.
replace("function duckArt(male){","""// r214: cached textured 2.5D artwork; preserve silhouettes and ground anchors.
function wildlifeRelief(c,seed){
 const g=c.getContext('2d');g.save();g.setTransform(1,0,0,1,0,0);g.globalCompositeOperation='source-atop';
 const w=c.width,h=c.height,l=g.createLinearGradient(w*.25,0,w*.72,h);
 l.addColorStop(0,'rgba(255,240,199,.19)');l.addColorStop(.38,'rgba(255,255,239,.05)');l.addColorStop(.67,'rgba(24,37,31,.08)');l.addColorStop(1,'rgba(17,27,25,.30)');g.fillStyle=l;g.fillRect(0,0,w,h);
 // Fine deterministic texture, baked into the atlas once, not into the animation loop.
 const k=w/160;for(let i=0;i<420;i++){const x=weatherHash(seed+i*197)*w,y=weatherHash(seed+37+i*151)*h;
 g.fillStyle=i%3?'rgba(31,39,34,.08)':'rgba(248,239,218,.11)';g.fillRect(x,y,k*(.42+weatherHash(i*53+seed)),Math.max(.65,k*.35));}
 g.restore();return c;
}
function duckArt(male){""")
replace("c.width=640;c.height=400;const g=c.getContext('2d');g.scale(4,4);","c.width=800;c.height=500;const g=c.getContext('2d');g.scale(5,5);")
# Two cached bird/frog canvases have the same coordinate system.
replace("c.width=384;c.height=256;const g=c.getContext('2d');g.scale(4,4);","c.width=480;c.height=320;const g=c.getContext('2d');g.scale(5,5);",2)
replace("c.width=c.height=144;const g=c.getContext('2d');g.translate(72,72);g.scale(1.5,1.5);","c.width=c.height=288;const g=c.getContext('2d');g.translate(144,144);g.scale(3,3);")
replace("texture:[640,400]","texture:[800,500]")
replace("texture:[384,256]","texture:[480,320]",4)
replace("texture:[144,144]","texture:[288,288]",2)
replace(" return c;\n}\n// r204: habitat"," return wildlifeRelief(c,male?121:125);\n}\n// r204: habitat")
replace("const skin=g.createLinearGradient(0,11,0,49);","const skin=g.createRadialGradient(49,23,2,48,32,34);")
replace("oval(x,y,1.1+(i%3)*.35,.9,0,'#435730','#435730');}return c;}","""oval(x,y,1.1+(i%3)*.35,.9,0,'#435730','#435730');}
 g.strokeStyle='rgba(196,212,124,.55)';g.lineWidth=.65;g.beginPath();g.moveTo(27,30);g.quadraticCurveTo(43,21,57,26);g.stroke();
 g.fillStyle='#f1e7b1';g.beginPath();g.arc(66,17.6,1.1,0,Math.PI*2);g.fill();
 return wildlifeRelief(c,219);}""")
# Keep flight geometry; shade the wing surfaces and introduce fine feather edges in each cached pose.
replace("path(wing,[[44,y],[33,yy],[12,yy+sign*4],[24,yy+sign*9],[48,y+sign*5]]);","""const wg=g.createLinearGradient(45,y,16,yy+sign*6);wg.addColorStop(0,body);wg.addColorStop(.45,wing);wg.addColorStop(1,sea?'#d2d4cd':'#363b38');path(wg,[[44,y],[33,yy],[12,yy+sign*4],[24,yy+sign*9],[48,y+sign*5]]);
 g.save();g.beginPath();g.moveTo(44,y);g.lineTo(33,yy);g.lineTo(12,yy+sign*4);g.lineTo(24,yy+sign*9);g.lineTo(48,y+sign*5);g.closePath();g.clip();for(let j=0;j<9;j++){g.strokeStyle=j%2?'rgba(18,23,23,.32)':'rgba(232,227,212,.25)';g.lineWidth=.45;g.beginPath();g.moveTo(45-j*.8,y+sign*2);g.quadraticCurveTo(33-j*.5,yy+sign*2,13+j*1.7,yy+sign*8);g.stroke();}g.restore();""")
replace(" birdLife.art.set(key,c);return c;"," wildlifeRelief(c,small?303:sea?305:304);birdLife.art.set(key,c);return c;")
replace("ellipse(27,-16,4,5,'#523c2b');ellipse(22,16,3,3,'#5d4230');","""ellipse(27,-16,4,5,'#523c2b');ellipse(22,16,3,3,'#5d4230');ellipse(27,-17,1.4,2,'#f5ce8a');ellipse(22,15,1,1.5,'#e5c389');""")
replace("g.beginPath();g.moveTo(3,yy);g.lineTo(43,yy-1);g.stroke();","""g.beginPath();g.moveTo(3,yy);g.lineTo(43,yy-1);g.stroke();g.strokeStyle='rgba(119,161,157,.47)';g.lineWidth=.34;for(let j=0;j<8;j++){const x=9+j*4;g.beginPath();g.moveTo(x,yy-.4);g.lineTo(x+3,yy-3.2);g.moveTo(x,yy);g.lineTo(x+2,yy+2.3);g.stroke();}""")
replace(" return c;\n}\n// r203: butterfly"," return wildlifeRelief(c,butter?401:402);\n}\n// r203: butterfly")
# Existing surface activity remains decorative, on the same water-safe site and schedule.
replace("function natureDraw(weather,mode,time=t,force=false){","""let surfaceFishSprite=null;
function surfaceFishArt(){
 if(surfaceFishSprite)return surfaceFishSprite;
 const c=document.createElement('canvas');c.width=480;c.height=240;const g=c.getContext('2d');g.scale(5,5);
 const z=g.createLinearGradient(0,10,0,38);z.addColorStop(0,'#465a50');z.addColorStop(.4,'#849b91');z.addColorStop(.75,'#a4b8ab');z.addColorStop(1,'#566f63');
 g.fillStyle='#596e63';g.beginPath();g.moveTo(24,24);g.lineTo(4,11);g.lineTo(9,24);g.lineTo(4,37);g.closePath();g.fill();
 g.fillStyle=z;g.beginPath();g.moveTo(18,24);g.bezierCurveTo(36,7,68,8,88,24);g.bezierCurveTo(66,40,36,41,18,24);g.fill();
 g.fillStyle='#647b70';g.beginPath();g.moveTo(37,14);g.lineTo(49,5);g.lineTo(62,14);g.fill();
 g.strokeStyle='rgba(54,76,65,.4)';g.lineWidth=.55;for(let i=0;i<12;i++){const x=30+i*3.5;g.beginPath();g.moveTo(x,17);g.quadraticCurveTo(x+5,24,x,31);g.stroke();}
 g.fillStyle='#1c3029';g.beginPath();g.arc(78,22,1.7,0,Math.PI*2);g.fill();return surfaceFishSprite=wildlifeRelief(c,503);
}
function natureDraw(weather,mode,time=t,force=false){""")
replace("  if(e.kind==='splash'){\n   for(let j=0;j<2;j++){","""  if(e.kind==='splash'){
   // Brief glimpse of a fish back, scaled by depth, never an extra spawn or catch target.
   if(q<.25){const t0=q/.25,depth=Math.max(0,Math.min(1,e.y)),w=Math.min(r*1.5,b*(.012+.032*depth));nc.save();nc.translate(x,y-ry*.20*Math.sin(Math.PI*t0));nc.globalAlpha=Math.sin(Math.PI*t0)*.45*(1-dark*.65);nc.scale(weatherHash(Math.floor(e.x*1000))>.5?1:-1,1);nc.drawImage(surfaceFishArt(),-w/2,-w/4,w,w/2);nc.restore();}
   for(let j=0;j<2;j++){""")
# Lab-only readback for the atlas test; not a gameplay interface.
replace("return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,","return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,wildlifeArtAudit:()=>{if(!wildlifeLab())return null;return [duckArt(false),duckArt(true),frogArt(),birdArt('songbird',0,true,0),birdArt('bird',2,false,0),birdArt('gull',4,false,0),insectArt('butterfly',0),insectArt('dragonfly',0),surfaceFishArt()].map(c=>({width:c.width,height:c.height,png:c.toDataURL()}));},")
# Verify the entire fishing engine preceding the environmental renderer is unchanged.
assert s[:s.index('const WaterFX=')]==raw.decode()[:raw.decode().index('const WaterFX=')]
assert section(s,' function draw(dt=.04)',' let nextFrame=0,')==section(live,' function draw(dt=.04)',' let nextFrame=0,')
for marker in ['function birdPassPath','function wildlifeFree','function frogGroundPoints','function butterflyStep','function wildlifeCastBlocked']:
 assert marker in s
out.write_bytes(s.encode())
