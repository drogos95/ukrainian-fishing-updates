from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
a="const q=p.pose||(p.pose={});Object.assign(q,{kind,model:wildlifeModels[kind],u,v,depth,height,heading,distance,size,frame});"
b="const q=p.pose||(p.pose={});q.kind=kind;q.model=wildlifeModels[kind];q.u=u;q.v=v;q.depth=depth;q.height=height;q.heading=heading;q.distance=distance;q.size=size;q.frame=frame;"
assert s.count(a)==1
s=s.replace(a,b,1)
p.write_text(s)
