"""r241 final: restore old surface/reflection motion with continuous downstream phase, no overlay strokes."""
import hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
assert hashlib.sha256(p.read_bytes()).hexdigest()=='afebbdca8996408ad1dc7225f7179bb7fd55ebc059dde3345dddeea9bd30e1c3'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
# A traveling deformation is retained, with phase velocity positive on every map.
# Reduce row-boundary discontinuities by using thin, overlapping source strips
# with the same continuous spatial field; never reset time or translate the photo.
# The old two-harmonic field gives steep alternating compression. Use a smooth
# single traveling harmonic and a much smaller second harmonic.
edit("const dx=amp*(.77*Math.sin(phase)+.23*Math.sin(phase*2+.7));","const dx=amp*(.92*Math.sin(phase)+.08*Math.sin(phase*2+.7));")
edit("x-amp*(.77*Math.sin(phase)+.23*Math.sin(phase*2+.7))","x-amp*(.92*Math.sin(phase)+.08*Math.sin(phase*2+.7))")
edit("next-amp*(.77*Math.sin(phase)+.23*Math.sin(phase*2+.7))","next-amp*(.92*Math.sin(phase)+.08*Math.sin(phase*2+.7))")
# Old pattern movement is already periodic and downstream; keep it unchanged.
# Remove the additional animated line strokes from the restored field. The
# actual moving photographic reflections and original subtle texture remain.
a=s.index('function drawCalmRippleField(weather,parent){')
b=s.index('function drawRiverStrip(',a)
f=s[a:b]
# Keep exactly the first loop, which draws the original repeating texture.
end=f.index("ctx.fillStyle=pattern;ctx.fillRect(0,0,W,H);")+len("ctx.fillStyle=pattern;ctx.fillRect(0,0,W,H);")
# Restore state that the original routine resets after its pattern loop.
prefix=f[:end]
s=s[:a]+prefix+"\n }\n ctx.globalAlpha=1;\n}\n"+s[b:]
# Use finer sampling vertically to avoid conspicuous horizontal transitions.
edit("const step=Math.max(3,Math.round((mode==='high'?4:mode==='eco'?13:9)*ratio/(mode==='high'?1:Math.max(.65,qualityFactor))))","const step=Math.max(2,Math.round((mode==='high'?2:mode==='eco'?5:3)*ratio/(mode==='high'?1:Math.max(.65,qualityFactor))))")
p.write_text(s)
