from pathlib import Path
import sys,hashlib
p,out=map(Path,sys.argv[1:3])
raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='975cf1ffe191d735ef290ecd493eb81f20c76d18b952d7b303e1b8f49291ee78'
s=raw.decode()
def replace(a,b,n=1):
 global s
 assert s.count(a)==n,(a[:140],s.count(a),n)
 s=s.replace(a,b)
# Separate vegetation from water scheduling. Retain exact masks and plant geometry.
replace("function drawLeaf(weather,mode){","function drawLeaf(weather,mode,time=t){")
replace("function drawGrass(weather,mode){","function drawGrass(weather,mode,time=t){")
replace("const hz=mode==='eco'?12:mode==='high'?24:18;","const hz=targetFPS();",2)
replace("if(t-leafLast>=1/hz||leafBase!==baseKey){","if(time-leafLast>=1/hz-.002||leafBase!==baseKey){")
replace("if(t-grassLast>=1/hz||grassBase!==baseKey){","if(time-grassLast>=1/hz-.002||grassBase!==baseKey){")
replace("renderSeamlessFoliage(c,weather,t,'leaf');","renderSeamlessFoliage(c,weather,time,'leaf');")
replace("renderSeamlessFoliage(c,weather);","renderSeamlessFoliage(c,weather,time);")
replace("leafLast=t;leafBase=baseKey;leafFrames++;","leafLast=time;leafBase=baseKey;leafFrames++;")
replace("grassLast=t;grassBase=baseKey;grassFrames++;","grassLast=time;grassBase=baseKey;grassFrames++;")
replace("ctx.restore();drawLeaf(weather,mode);drawGrass(weather,mode)}","ctx.restore()}")
replace("rainDraw(dt,weather);ctx.clearRect(0,0,W,H);clearFoliage();if(!ready)return;","rainDraw(dt,weather);ctx.clearRect(0,0,W,H);if(!ready){clearFoliage();return;}")
replace("let natureFrameCount=0,natureCost=0,natureFault=false;","""let natureFrameCount=0,natureCost=0,natureFault=false;
 let plantLastFrame=-Infinity,plantCost=0;
 function renderPlants(time,weather,mode){
  const step=1/targetFPS();
  if(time-plantLastFrame<step-.002&&leafBase===baseKey&&grassBase===baseKey)return;
  plantLastFrame=time;const start=performance.now();
  foliageSizeFrame=null;clearFoliage();drawLeaf(weather,mode,time);drawGrass(weather,mode,time);
  plantCost=plantCost*.9+(performance.now()-start)*.1;
 }""")
replace("try{natureDraw(weatherState().w,mode,time)}","const weather=weatherState().w;renderPlants(time,weather,mode);try{natureDraw(weather,mode,time)}")
# Avoid permanent motion of non-vegetation. Recover muted distant canopy
# only in the pre-reviewed narrow leaf regions; do not widen water masks.
replace("if(!green&&!far&&!straw)continue;","""const muted=(s.loc===9||s.loc===18)&&type==='leaf'&&g>12&&g>=r*.96&&g>=b*.85&&Math.max(r,g,b)-Math.min(r,g,b)>=3;
  if(!green&&!far&&!straw&&!muted)continue;""")
# The distant movement must remain subtle but measurable at phone resolution.
replace("const plantDepth={near:1,mid:.43,far:.13};","const plantDepth={near:1,mid:.43,far:.22};")
# Keep tiny valid mask fragments instead of requiring a five-pixel cluster.
replace("if(n>=5&&maxX>minX&&maxY>minY)grassBands.push","if(n>=1&&maxX>minX&&maxY>minY)grassBands.push")
replace("naturePerformance:()=>({frames:natureFrameCount,cost:natureCost,","naturePerformance:()=>({frames:natureFrameCount,cost:natureCost,plantCost,")
assert s[:s.index('const WaterFX=')]==raw.decode()[:raw.decode().index('const WaterFX=')]
out.write_bytes(s.encode())
