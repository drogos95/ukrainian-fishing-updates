"""r242 stage A: increase actual raster resolution, preserve photographs and motion."""
import hashlib,sys,re
from pathlib import Path
p=Path(sys.argv[1]);raw=p.read_bytes();s=raw.decode()
assert hashlib.sha256(raw).hexdigest()=='56270452cfa5509bdf1446abf33168550e0809a0906252d9a02414b46fc3cd0c'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:130],s.count(a))
 s=s.replace(a,b,1)
# Match native high-DPI screens, without modifying eco/auto.
edit("(mode==='high'?2.5:(mode==='eco'?.85:1.35)*qualityFactor)","(mode==='high'?3.25:(mode==='eco'?.85:1.35)*qualityFactor)")
edit("(mode==='high'?1800000:mode==='eco'?280000:580000)","(mode==='high'?3600000:mode==='eco'?280000:580000)")
edit("budget=high?1450000:dense?300000:420000","budget=high?3600000:dense?300000:420000")
edit("high?2.35:1.25","high?3.25:1.25")
edit("const dpr=Math.min(Math.max(1,devicePixelRatio||1),1.5,Math.sqrt(850000/Math.max(1,cw*ch)));","const high=graphicsMode()==='high',dpr=Math.min(Math.max(1,devicePixelRatio||1),high?3.25:1.5,Math.sqrt((high?3600000:850000)/Math.max(1,cw*ch)));")
edit("quality==='high'?1.65:quality==='eco'?.85:1.0","quality==='high'?3.25:quality==='eco'?.85:1.0")
edit("function cover(im){const k=","function cover(im){bc.imageSmoothingEnabled=true;bc.imageSmoothingQuality=graphicsMode()==='high'?'high':'medium';const k=")
# Preserve all embedded photos, sprite data, movement and gameplay.
assert re.findall(r'"l\d+":\{"key":"l\d+","src":"[^"]+"',s)==re.findall(r'"l\d+":\{"key":"l\d+","src":"[^"]+"',raw.decode())
p.write_text(s)
