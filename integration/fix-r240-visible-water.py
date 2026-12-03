"""r240: visible directional local water relief, without moving or blurring photos."""
import hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);raw=p.read_bytes();s=raw.decode()
assert hashlib.sha256(raw).hexdigest()=='b48b321059a0b4111cf37c4049ee6761f254247004376f809584f605f40a288c'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:130],s.count(a))
 s=s.replace(a,b,1)
edit("const vx=ratio*(sea?2.8:river?6.8:3.4)","const vx=ratio*(sea?8.2:river?14.5:7.8)")
edit("const vy=ratio*(sea?3.4:river?.35:.65)","const vy=ratio*(sea?9.4:river?1.6:2.8)")
edit("const len=Math.min(W*.049,ratio*(3.0+11*z*z)*(0.65+rand(5)*.7));","const len=Math.min(W*.049,ratio*(5.5+14*z*z)*(0.65+rand(5)*.7));")
edit("const strength=(.042+.068*z)*(.65+rand(8)*.55)*(sea?1.16:1);","const strength=(.15+.21*z)*(.72+rand(8)*.55)*(sea?1.12:1);")
edit("const count=graphicsMode()==='high'?108:graphicsMode()==='eco'?40:76;","const count=graphicsMode()==='high'?230:graphicsMode()==='eco'?100:168;")
edit("ctx.strokeStyle=g;ctx.lineWidth=Math.max(.55,ratio*(.42+.48*z));","""// A small dark trough next to the moving highlight creates local
  // optical relief, visible against both sky reflections and dark water.
  const d=ctx.createLinearGradient(x-len,y-len*slope,x+len,y+len*slope);
  d.addColorStop(0,'rgba(13,38,48,0)');d.addColorStop(.45,'rgba(13,38,48,'+a*.55+')');d.addColorStop(1,'rgba(13,38,48,0)');
  const offset=ratio*(.75+1.1*z);
  ctx.strokeStyle=d;ctx.lineWidth=Math.max(.9,ratio*(.85+.75*z));
  ctx.beginPath();ctx.moveTo(x-len,y-len*slope+offset);
  ctx.quadraticCurveTo(x,y+curve+offset,x+len,y+len*slope+offset);ctx.stroke();
  ctx.strokeStyle=g;ctx.lineWidth=Math.max(.9,ratio*(.78+.72*z));""")
# Preserve exact source pictures, audio, fishing logic and other effects.
import re
pat=r'"l\d+":\{"key":"l\d+","src":"[^"]+"'
assert re.findall(pat,s)==re.findall(pat,raw.decode())
assert re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',s)[1]==re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',raw.decode())[1]
p.write_text(s)
