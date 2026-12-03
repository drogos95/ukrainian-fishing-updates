"""r241: restore pre-r239 photographic surface animation only, retaining current photos/audio/HD."""
import hashlib,re,sys
from pathlib import Path
p,old=map(Path,sys.argv[1:3]);raw=p.read_bytes();s=raw.decode();ref=old.read_text()
assert hashlib.sha256(raw).hexdigest()=='24318ba28909c8c6335d4dc5d618f3271176972acc4ae06dcbeef41d3d708829'
assert hashlib.sha256(old.read_bytes()).hexdigest()=='58dd1514d713efdc0ce331bc1cd40715640dae396494927f99da0a550d407922'
def section(t,a,b):
 i=t.index(a);return t[i:t.index(b,i)]
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:100],s.count(a))
 s=s.replace(a,b,1)
# Restore original surface motion and natural highlights, not the new strokes.
a='// r239: sparse, local, perspective-scaled traveling ripples.'
b='function drawRiverStrip('
edit(section(s,a,b),section(ref,'function drawCalmRippleField(weather,parent){',b))
edit("r239MotionBounds=bounds;riverTileWork={drawn:0,total:0};","const spans=riverVisibleSpans(key,rows);riverTileWork={drawn:0,total:0};for(let j=0;j<rows.length;j++){const [y,h]=rows[j];drawRiverStrip(y,h,parent,intensity,spans[j])}")
a=s.index('r239MotionAudit:');b=s.index('r238QualityAudit:',a)
s=s[:a]+s[b:]
edit("surfaceStyle:'sharp-photo-directional-local-ripples'","surfaceStyle:'natural-photo-waves'")
# Inspect the original flow implementation in the audit logs before changing
# its direction: do not claim a reversal fix based merely on restored pixels.
for name in ['riverFlow','calmRippleMotion','drawRiverStrip','drawCalmRippleField','rosRipple']:
 m=re.search(r'function '+name+r'\(',s)
 if m: print('R241_FLOW_SOURCE',name,s[m.start():m.start()+2600].split('\nfunction ')[0])
assert re.findall(r'"l\d+":\{"key":"l\d+","src":"[^"]+"',s)==re.findall(r'"l\d+":\{"key":"l\d+","src":"[^"]+"',raw.decode())
assert re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',s)[1]==re.search(r'const recordedSamples=(\{.*?\});\n const profiles=',raw.decode())[1]
p.write_text(s)
