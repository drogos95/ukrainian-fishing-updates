from pathlib import Path
import hashlib,sys
p=Path(sys.argv[1]);raw=p.read_bytes();s=raw.decode()
assert hashlib.sha256(raw).hexdigest()=='b5d7235bc8f5105328a31f135effe91bad9ea1bf290703676dc0f22a9ff4ec21'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:100],s.count(a))
 s=s.replace(a,b,1)
# Same polygon test, same coordinates: allocate once, update the two values.
edit("for(let y=upperStart;y<H;y++)for(let x=0;x<W;x++){","const pt=[0,0],ux=Array.from({length:W},(_,x)=>(x+(dw-W)/2)/dw),vy=Array.from({length:H},(_,y)=>(y+(dh-H)/2)/dh);\n  for(let y=upperStart;y<H;y++)for(let x=0;x<W;x++){")
edit("const pt=[(x+(dw-W)/2)/dw,(y+(dh-H)/2)/dh];","pt[0]=ux[x];pt[1]=vy[y];")
edit("if(rawSpec?.include.some(poly=>inside(pt,poly)))continue;","let excluded=false;if(rawSpec)for(const poly of rawSpec.include){if(inside(pt,poly)){excluded=true;break}}if(excluded)continue;")
# Identical trigonometric expressions; calculate each type at most once per vertex.
edit("let sum=0;\n for(const [type,weight,height] of entries){let d;if(type==='reed')d=height*height*(.32+2.75*gust+.47*Math.sin(time*1.12-u*13.2+v*4));else if(type==='grass')d=height*(.25+1.45*gust+.38*Math.sin(time*2.25-u*20+v*12));else d=1.22*Math.sin(time*.83-u*8.5+v*5)+.65*Math.sin(time*2.9-u*19.8+v*14.2);","let sum=0,reed,grass,leaf;\n for(const [type,weight,height] of entries){let d;if(type==='reed')d=height*height*(reed??=(.32+2.75*gust+.47*Math.sin(time*1.12-u*13.2+v*4)));else if(type==='grass')d=height*(grass??=(.25+1.45*gust+.38*Math.sin(time*2.25-u*20+v*12)));else d=(leaf??=(1.22*Math.sin(time*.83-u*8.5+v*5)+.65*Math.sin(time*2.9-u*19.8+v*14.2)));")
assert s.split('const WaterFX=')[0]==raw.decode().split('const WaterFX=')[0]
p.write_bytes(s.encode())
