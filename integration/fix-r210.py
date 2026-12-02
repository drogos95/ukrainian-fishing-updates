from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
def r(a,b):
 global s
 assert s.count(a)==1,(a[:100],s.count(a));s=s.replace(a,b)
# Solid surface anchors in original photographs: top of stone, not side or vegetation.
r('const frogGround={0:[[.34,.876,.36,.79],[.32,.871,.32,.79]],5:[[.18,.909,.22,.79],[.29,.928,.33,.82]],13:[[.36,.966,.40,.86]]};','''const frogGround={0:[[.32,.854,.40,.81],[.34,.855,.42,.82]],5:[[.125,.908,.34,.86]],6:[[.30,.942,.39,.89],[.18,.925,.29,.90]]};
// r210: grounded wildlife share reviewed, solid surface anchors. No grass or submerged log perches.
const birdGround={...frogGround,1:[],2:[],3:[]};''')
# Enable frogs at reviewed rocky location 6; remove from location 13 with no reliable solid ground.
r('const wildlifeHabitat=[15,7,3,2,0,15,7,15,15,15,7,15,3,15,2,2,2,0,0,0]', 'const wildlifeHabitat=[15,7,3,2,0,15,15,15,15,15,7,15,3,7,2,2,2,0,0,0]')
r('function frogGroundPoints(r,sr){','function frogGroundPoints(r,sr,forBird=false){')
r("const key=[s.loc,sourceKey,maskRevision,r.left,r.top,r.width,r.height,sr.left,sr.top,sr.width,sr.height].join(':');","const key=[s.loc,sourceKey,maskRevision,r.left,r.top,r.width,r.height,sr.left,sr.top,sr.width,sr.height,forBird].join(':');")
r('let frogGroundCache={key:\'\',points:[]};','const frogGroundCaches=[{key:\'\',points:[]},{key:\'\',points:[]}];')
r('if(frogGroundCache.key===key)return frogGroundCache.points;\n const points=[];frogGroundCache={key,points};','const idx=forBird?1:0,cache=frogGroundCaches[idx];if(cache.key===key)return cache.points;\n const points=[];frogGroundCaches[idx]={key,points};')
r('py<sr.bottom-sr.height*.07','py<sr.bottom-sr.height*.035')
r('for(const [x,y,tx,ty] of frogGround[s.loc]||[]){const [u,v]=toUV(x,y),[tu,tv]=toUV(tx,ty);if(visible(u,v)&&visible(tu,tv)&&shore.water(tu,tv))points.push({u,v,tu,tv});}', 'for(const [x,y,tx,ty] of (forBird?birdGround:frogGround)[s.loc]||[]){const [u,v]=toUV(x,y),[tu,tv]=toUV(tx,ty);if(visible(u,v)&&(forBird||(visible(tu,tv)&&shore.water(tu,tv))))points.push({u,v,tu,tv});}')
# Never drop an existing animal simply because animation masks were rebuilt.
r('const p=f.item;if(!p)return;if(p.shoreRevision!==maskRevision&&p.jump<0){f.item=null;return;}p.age+=dt;', 'const p=f.item;if(!p)return;p.age+=dt;')
r('size=b*Math.max(.023,Math.min(.064,.091/(1+.085*Math.max(0,d))))','size=.75*b*Math.max(.023,Math.min(.064,.091/(1+.085*Math.max(0,d))))')
r('const shore=frogShore(r,sr);if(!frogGroundPoints(r,sr).some(t=>Math.hypot(t.u-p.u,t.v-p.v)<.005)||!shore.water(p.tu,p.tv)){f.item=null;return;}p.jump=0;', 'p.jump=0;')
r('if(p.jump>=0)p.jump+=dt;const q=p.jump<0?0:Math.min(1,p.jump/.55),u=p.u+(p.tu-p.u)*q,v=p.v+(p.tv-p.v)*q,h=Math.sin(q*Math.PI)*.038;', '''if(p.jump>=0)p.jump+=dt;const flight=.95,q=p.jump<0?0:Math.min(1,p.jump/flight),u=p.u+(p.tu-p.u)*q,v=p.v+(p.tv-p.v)*q,h=4*q*(1-q)*.065,sink=p.jump<flight?0:Math.min(1,(p.jump-flight)/.25);''')
r('wildlifeBegin(v,a,b,u*a,(v-h)*b,size*1.3);nc.save();nc.translate(u*a,(v-h)*b);','''// Solid exposed launch pad and open water flight: avoid foliage masks swallowing the leap.
 nc.save();nc.translate(u*a,(v-h)*b);''')
r('if(p.jump<.55){if(!f.art)f.art=frogArt();nc.scale(p.dir,1);nc.globalAlpha=(1-dark*.65)*(1-(weather.fog||0)*.65);nc.drawImage(f.art,-size*.5,-size*.51,size,size*.667);f.drawn={u,v:v-h,w:size/a,h:size*.667/b};}', '''if(p.jump<flight+.25){if(!f.art)f.art=frogArt();nc.scale(p.dir,1);nc.globalAlpha=(1-dark*.65)*(1-(weather.fog||0)*.65)*(1-sink);const stretch=1+.18*Math.sin(Math.PI*q);nc.scale(stretch,1/stretch);if(q>0&&q<1)nc.rotate(Math.atan2((p.tv-p.v)-.26*(1-2*q),Math.max(.035,Math.abs(p.tu-p.u)*a/b))*.30);nc.drawImage(f.art,-size*.5,-size*.51+sink*size*.35,size,size*.667);f.drawn={u,v:v-h,w:size/a,h:size*.667/b};}''')
r('else{const z=(p.jump-.55)/.85;','if(p.jump>=flight){nc.restore();nc.save();nc.translate(p.tu*a,p.tv*b);const z=(p.jump-flight)/.85;')
r('nc.stroke();}nc.restore();wildlifeEnd();\n if(p.jump>1.4)', 'nc.stroke();}nc.restore();\n if(p.jump>flight+.85)')
# Only select perches on confirmed stone/earth. Use feet as anchor, no mask reset during landing.
a=s.index("if(wildlifeAllowed('songbird')&&(only==='songbird'||(!only&&Math.random()<.55)))");b=s.index('\n if(!wildlifeAllowed(kind)',a)
s=s[:a]+"if(wildlifeAllowed('songbird')&&(only==='songbird'||(!only&&Math.random()<.55))){const points=frogGroundPoints(r,sr,true);if(points.length){const spot=points[Math.floor(Math.random()*points.length)];land=[spot.u,spot.v];kind='songbird';}}"+s[b:]
r('const v=land?Math.max(top+.1,land[1]-.23):top+.15+Math.random()*.23;','const v=land?Math.max(top+.1,land[1]-.23):top+.045+Math.random()*.075;')
r("if(q>=1){if(p.revision!==maskRevision||!frogShore(r,sr).land(...p.land)){p.stage='exit';p.stageAge=0;p.from=[p.u,p.v];}else{p.stage='perch';p.stageAge=0;}}", "if(q>=1){p.stage='perch';p.stageAge=0;}")
r('p.stageAge>=p.rest||p.alarm||alarm||p.revision!==maskRevision','p.stageAge>=p.rest||p.alarm||alarm')
r('p.v=p.from[1]+.045*arc;','p.v=p.from[1]+.018*arc;')
r("p.kind==='songbird'?.115:p.kind==='gull'?.15:.125", "p.kind==='songbird'?.08625:p.kind==='gull'?.15:.125")
r('Math.atan2(.045*Math.PI*Math.cos(Math.PI*t)', 'Math.atan2(.018*Math.PI*Math.cos(Math.PI*t)')
r('wildlifeBegin(depth,a,b,p.u*a,p.v*b,size);nc.save();','if(!perched)wildlifeBegin(depth,a,b,p.u*a,p.v*b,size);nc.save();')
r('size*(perched?.52:.33)','size*(perched?50.5/96:.33)')
Path(sys.argv[2]).write_text(s)
