from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
a="if(next>x&&sn>sx){ctx.drawImage(base,sx,y,sn-sx,h,x,y,next-x,h);riverTileWork.drawn++}"
assert s.count(a)==1
# Merge only contiguous rectangles with exactly equal affine mapping.
# No tolerance, no approximation, no new WebGL contexts.
b="""if(next>x&&sn>sx){
      if(run&&run.x1===x&&run.s1===sx&&(run.s1-run.s0)*(next-x)===(sn-sx)*(run.x1-run.x0)){run.x1=next;run.s1=sn}
      else{flush();run={x0:x,x1:next,s0:sx,s1:sn}}
    }else flush();"""
start=s.index("function drawRiverStrip(");end=s.index("// A separate, conservative foreground",start)
part=s[start:end];assert part.count(a)==1
part=part.replace(a,b)
anchor="let x=riverColumns[first],phase="
assert part.count(anchor)==1
part=part.replace(anchor,"let run=null;const flush=()=>{if(run){ctx.drawImage(base,run.s0,y,run.s1-run.s0,h,run.x0,y,run.x1-run.x0,h);riverTileWork.drawn++;run=null}};\n  "+anchor)
idx=part.rfind("}");part=part[:idx]+"  flush();\n"+part[idx:]
s=s[:start]+part+s[end:]
p.write_text(s)
