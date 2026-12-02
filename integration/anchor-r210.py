from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
a=''' const [pw,ph]=sceneDim,k=Math.max(sr.width/pw,sr.height/ph),dw=pw*k,dh=ph*k;
 const toUV=(u,v)=>[(sr.left+(sr.width-dw)/2+u*dw-r.left)/r.width,(sr.top+(sr.height-dh)/2+v*dh-r.top)/r.height];'''
b=''' // Anchor to the transformed photograph, not the untransformed scene viewport.
 const pr=$('lightDay').getBoundingClientRect(),[pw,ph]=sceneDim,k=Math.max(pr.width/pw,pr.height/ph),dw=pw*k,dh=ph*k;
 const toUV=(u,v)=>[(pr.left+(pr.width-dw)/2+u*dw-r.left)/r.width,(pr.top+(pr.height-dh)/2+v*dh-r.top)/r.height];'''
assert s.count(a)==1;s=s.replace(a,b)
# Model metadata must match actual foot anchors and the flight renderer.
s=s.replace("frog:{bit:8,anchor:[.5,.76]","frog:{bit:8,anchor:[.5,.765]").replace("songbird:{bit:16,anchor:[.5,.8]","songbird:{bit:16,anchor:[.5,50.5/64]")
Path(sys.argv[2]).write_text(s)
