from pathlib import Path
import sys,hashlib

def patch(s):
 def edit(a,b,n=1):
  nonlocal s
  assert s.count(a)==n,(a[:100],s.count(a),n)
  s=s.replace(a,b)
 # Use only the approved native rig, gear art and line pipeline from r172.
 # Periodic pre-rendered water lighting, never resample photograph pixels.
 edit(' if(parent!==0&&parent!==1&&s.loc!==11&&s.loc!==15)return;\n if(!calmRipplePatterns)', ' if(!calmRipplePatterns)')
 edit('const sx=ratio*(j===0?.93:1.37),sy=ratio*(j===0?.70:1.13);','const sx=ratio*(j===0?.93:1.37)*(parent===4?1.45:1),sy=ratio*(j===0?.70:1.13)*(parent===4?1.35:1);')
 edit('ctx.globalAlpha=Math.min(1,boost*weatherStrength*(j===0?.72:.43));','ctx.globalAlpha=Math.min(.62,boost*weatherStrength*(j===0?.50:.28));')
 a=s.index('if(endY>startY)ctx.drawImage(base,0,startY,W,endY-startY,0,startY,W,endY-startY);');b=s.index('// Small rain rings stay',a)
 s=s[:a]+'// BETA r174: lighting only. Never displace the original scene.\n riverTileWork={drawn:0,total:0};\n '+s[b:]
 # Restore native cached sparse plant tiles, with reduced local displacement and capped updates.
 edit("const isLeaf=kind==='leaf',field=isLeaf?leafBend:depthPlantBend;", "const isLeaf=kind==='leaf',nativeField=isLeaf?leafBend:depthPlantBend,field=(x,y,t,w)=>.55*nativeField(x,y,t,w);")
 edit("const hz=mode==='eco'?12:mode==='high'?24:18;", "const hz=mode==='eco'?8:mode==='high'?16:12;",2)
 # Default visual budget remains adjustable, but do not launch an extra scene RAF or force layout.
 return s
if __name__=='__main__':
 base,out=map(Path,sys.argv[1:3]);out.write_text(patch(base.read_text()));print(hashlib.sha256(out.read_bytes()).hexdigest())
