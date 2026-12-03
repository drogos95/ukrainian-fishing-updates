"""r238: high-definition scene raster and vegetation mesh; retain the photo assets and original motion."""
import hashlib,sys
from pathlib import Path
p=Path(sys.argv[1]);raw=p.read_bytes();s=raw.decode()
assert hashlib.sha256(raw).hexdigest()=='b5d7235bc8f5105328a31f135effe91bad9ea1bf290703676dc0f22a9ff4ec21'
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:130],s.count(a))
 s=s.replace(a,b,1)
# High mode is an intentional quality-first setting, still bounded by a
# mobile-safe raster ceiling. Auto and eco retain the existing adaptive budgets.
edit("ratio=Math.min(devicePixelRatio||1,(mode==='high'?1.65:mode==='eco'?.85:1.35)*qualityFactor,Math.sqrt((mode==='high'?850000:mode==='eco'?280000:580000)/Math.max(1,r.width*r.height)));",
"ratio=Math.min(devicePixelRatio||1,(mode==='high'?2.5:(mode==='eco'?.85:1.35)*qualityFactor),Math.sqrt((mode==='high'?1800000:mode==='eco'?280000:580000)/Math.max(1,r.width*r.height)));")
edit("const dense=[0,5,6,7].includes(s.loc)&&graphicsMode()!=='high',budget=dense?300000:420000;const scale=Math.min(devicePixelRatio||1,1.25,Math.sqrt(budget/Math.max(1,rect.width*rect.height)))*Math.max(.82,qualityFactor);",
"const high=graphicsMode()==='high',dense=[0,5,6,7].includes(s.loc)&&!high,budget=high?1450000:dense?300000:420000;const scale=Math.min(devicePixelRatio||1,high?2.35:1.25,Math.sqrt(budget/Math.max(1,rect.width*rect.height)))*(high?1:Math.max(.82,qualityFactor));")
edit("const dense=[0,5,6,7].includes(s.loc)&&graphicsMode()!=='high',sparseEdge=s.loc===18&&nativePlants();const rows=Math.max(10,Math.ceil(h/(sparseEdge?18:isLeaf?(dense?33:27):(dense?42:34)))),cols=sparseEdge?24:isLeaf?(dense?8:10):(dense?6:7);",
"const high=graphicsMode()==='high',dense=[0,5,6,7].includes(s.loc)&&!high,sparseEdge=s.loc===18&&nativePlants();const rows=Math.max(10,Math.ceil(h/(sparseEdge?18:high?(isLeaf?22:26):isLeaf?(dense?33:27):(dense?42:34)))),cols=sparseEdge?24:high?(isLeaf?16:12):isLeaf?(dense?8:10):(dense?6:7);")
edit("c.clearRect(0,0,w,h);c.imageSmoothingEnabled=true;c.imageSmoothingQuality='low';",
"c.clearRect(0,0,w,h);c.imageSmoothingEnabled=true;c.imageSmoothingQuality=graphicsMode()==='high'?'high':'low';")
edit("const step=Math.max(4,Math.round((mode==='high'?7:mode==='eco'?13:9)*ratio/Math.max(.65,qualityFactor)))",
"const step=Math.max(3,Math.round((mode==='high'?4:mode==='eco'?13:9)*ratio/(mode==='high'?1:Math.max(.65,qualityFactor))))")
edit("mode==='high'?48:40","mode==='high'?60:40")
# Only diagnostic metadata, no persistent state.
edit("return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,",
"return {init,onSceneChanged,draw,wildlifeCastBlocked,wildlifeDebug,r238QualityAudit:()=>wildlifeLab()?{mode:graphicsMode(),width:W,height:H,ratio,qualityFactor,canvasPixels:W*H,scene:{width:$('scene').getBoundingClientRect().width,height:$('scene').getBoundingClientRect().height},dpr:devicePixelRatio,target:targetFPS(),photos:images.map(i=>({w:i.naturalWidth,h:i.naturalHeight})),light:lightState(s.minutes).w}:null,")
assert s.split('const WaterFX=')[0]==raw.decode().split('const WaterFX=')[0]
p.write_text(s)
