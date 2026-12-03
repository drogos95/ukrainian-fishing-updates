"""r239: coherent photos, audible Svitiaz, continuous sparse water motion.
No translated photo strips, temporal crossfade, repeating line textures or new shader.
"""
import base64,hashlib,io,json,math,re,sys
from pathlib import Path
from PIL import Image
p=Path(sys.argv[1]);raw=p.read_bytes();s=raw.decode()
assert hashlib.sha256(raw).hexdigest()=='dd4eed8d8531c7acd214ad9b79c64c9dacafae73d299840a6cc12e16f09fc867'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:160],s.count(a))
 s=s.replace(a,b,1)
# Replace complete photos, not selected horizontal pieces. Exact original
# casting polygons are retained; the new horizon is above their upper edge.
atlas=Image.open('assets/r239/whole-scenes.jpg').convert('RGB')
assert atlas.size==(1629,965)
out=Path('/tmp/r239');out.mkdir(exist_ok=True)
photos=[]
for j,i in enumerate([1,10,12]):
 # Remove the 2 outer pixels of each panel, avoiding any divider contamination.
 im=atlas.crop((j*543+2,0,(j+1)*543-2,965))
 im.save(out/f'l{i}.jpg',quality=95,subsampling=0,optimize=True)
 new='data:image/jpeg;base64,'+base64.b64encode((out/f'l{i}.jpg').read_bytes()).decode()
 pattern=re.compile(r'("l'+str(i)+r'":\{"key":"l'+str(i)+r'","src":")([^"]+)(","w":)(\d+)(,"h":)(\d+)')
 m=pattern.search(s);assert m and len(m[2])>10000
 s=s[:m.start()]+m[1]+new+m[3]+str(im.width)+m[5]+str(im.height)+s[m.end():]
 photos.append({'id':i,'width':im.width,'height':im.height,'sha256':hashlib.sha256((out/f'l{i}.jpg').read_bytes()).hexdigest()})
# Preserve all recordings, including the previously softened lake transients.
# Increase ONLY the base gain of the four lake locations. Wave peak gain
# remains exactly unchanged; no new splash samples or effects.
m=re.search(r'const r229Profiles=(\[.*?\]);',s);assert m
profiles=json.loads(m[1]);old=[dict(x) for x in profiles]
for i in [1,8,9,10]:
 assert profiles[i]['bed']=='lake'
 profiles[i]['base']=round(profiles[i]['base']*2.2,6)
assert all(profiles[i]==old[i] for i in range(20) if i not in [1,8,9,10])
assert all(a['wave']==b['wave'] for a,b in zip(profiles,old))
s=s[:m.start(1)]+json.dumps(profiles,ensure_ascii=False,separators=(',',':'))+s[m.end(1):]
Path('/tmp/r229-profiles.json').write_text(json.dumps(profiles,ensure_ascii=False))
print('R239_LAKE_GAIN',json.dumps([{'i':i,'before':old[i]['base'],'after':profiles[i]['base'],'wave':profiles[i]['wave']} for i in [1,8,9,10]]))
# One coherent background, no resampling in horizontal strips. Reuse the
# existing canvas, mask, frame scheduler, rain, plants and wildlife.
a=s.index('function drawCalmRippleField(weather,parent){')
b=s.index('function drawRiverStrip(',a)
s=s[:a]+"""// r239: sparse, local, perspective-scaled traveling ripples. The photo
// is stationary and sharp. Only individual highlight crests move.
let r239MotionBounds=null,r239MotionCount=0,r239MotionParent=0;
function r239RippleAt(i,time,parent,bounds){
 const seed=(s.loc+1)*10139+i*137;
 const rand=k=>weatherHash(seed+k*173);
 const top=bounds[0],bottom=bounds[1],spanY=Math.max(1,bottom-top);
 const z0=rand(1),sea=parent===4,river=parent===0||parent===2||parent===3;
 const vx=ratio*(sea?2.8:river?6.8:3.4)*(0.65+rand(2)*.9)*localWaterSpeed();
 const vy=ratio*(sea?3.4:river?.35:.65)*(.6+rand(3)*.8);
 const margin=34*ratio,spanX=W+2*margin,cycleY=spanY+2*margin;
 const ux=rand(4)*spanX+time*vx,uy=z0*cycleY+time*vy;
 const wrap=(v,m)=>((v%m)+m)%m;
 const x=wrap(ux,spanX)-margin,y=top+wrap(uy,cycleY)-margin;
 const z=Math.max(0,Math.min(1,(y-top)/spanY));
 const len=Math.min(W*.049,ratio*(3.0+11*z*z)*(0.65+rand(5)*.7));
 const slope=(rand(6)-.5)*.43,curve=(rand(7)-.5)*len*.18;
 const strength=(.042+.068*z)*(.65+rand(8)*.55)*(sea?1.16:1);
 return {x,y,ux,uy,vx,vy,len,slope,curve,strength,z,spanX,cycleY,margin,top,bottom};
}
function drawCalmRippleField(weather,parent){
 const bounds=r239MotionBounds||visualMask();if(!bounds)return;
 const count=graphicsMode()==='high'?108:graphicsMode()==='eco'?40:76;
 r239MotionCount=count;r239MotionParent=parent;
 const weatherStrength=Math.min(1.55,1+.22*(weather.cloud||0)+.32*(weather.rain||0));
 const night=lightState(s.minutes).w.night||0;
 ctx.save();ctx.globalCompositeOperation='source-over';
 for(let i=0;i<count;i++){
  const p=r239RippleAt(i,t,parent,bounds),{x,y,len,z,slope,curve}=p;
  if(x+len<0||x-len>W||y+len<bounds[0]||y-len>bounds[1])continue;
  const a=p.strength*weatherStrength*(1-.72*night);
  // Feathered ends, random short curved shapes, never full-width bands.
  const g=ctx.createLinearGradient(x-len,y-len*slope,x+len,y+len*slope);
  g.addColorStop(0,'rgba(221,239,241,0)');g.addColorStop(.34,'rgba(221,239,241,'+a*.72+')');
  g.addColorStop(.56,'rgba(221,239,241,'+a+')');g.addColorStop(1,'rgba(221,239,241,0)');
  ctx.strokeStyle=g;ctx.lineWidth=Math.max(.55,ratio*(.42+.48*z));
  ctx.beginPath();ctx.moveTo(x-len,y-len*slope);
  ctx.quadraticCurveTo(x,y+curve,x+len,y+len*slope);ctx.stroke();
 }
 ctx.restore();
}
"""+s[b:]
old="const spans=riverVisibleSpans(key,rows);riverTileWork={drawn:0,total:0};for(let j=0;j<rows.length;j++){const [y,h]=rows[j];drawRiverStrip(y,h,parent,intensity,spans[j])}"
edit(old,"r239MotionBounds=bounds;riverTileWork={drawn:0,total:0};")
# Do not invent strip-render work in legacy diagnostics. Real motion audit
# samples the same positions drawn by drawCalmRippleField and actual pixels.
edit("surfaceStyle:'natural-photo-waves'","surfaceStyle:'sharp-photo-directional-local-ripples'")
edit("return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,",
"return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,r239MotionAudit:(time=t,readPixels=false)=>{if(!wildlifeLab()||!r239MotionBounds)return null;return {map:s.loc,time,width:W,height:H,bounds:r239MotionBounds.slice(),count:r239MotionCount,stripDraws:riverTileWork.drawn,points:Array.from({length:r239MotionCount},(_,i)=>r239RippleAt(i,time,r239MotionParent,r239MotionBounds)),pixels:readPixels?ctx.getImageData(0,0,W,H).data:null}},")
# The non-photo modifications do not change the embedded audio payload.
record=lambda text:re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',text)[1]
assert record(s)==record(raw.decode())
# Prove all other location photo URIs are unchanged, including open sea.
for i in range(20):
 if i in [1,10,12]:continue
 pat=r'"l'+str(i)+r'":\{"key":"l'+str(i)+r'","src":"([^"]+)"'
 assert re.search(pat,s)[1]==re.search(pat,raw.decode())[1],i
p.write_text(s)
(out/'report.json').write_text(json.dumps({'photos':photos,'lakeGainFactor':2.2,'audioUnchanged':True,'openSeaPhotoUnchanged':True,'profiles':profiles},ensure_ascii=False,indent=2))
print('R239_PHOTOS',json.dumps(photos))
