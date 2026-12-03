from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
# The photo is already composed at full backing resolution with high-quality
# interpolation. Test medium interpolation only on subsequent mesh samples.
# Preserve the original high-quality photo composition and all masks.
a="ctx.save();const parent=parentWater(s.loc)"
b="ctx.save();if(graphicsMode()==='high'){ctx.imageSmoothingEnabled=true;ctx.imageSmoothingQuality='medium'}const parent=parentWater(s.loc)"
assert s.count(a)==1,(a,s.count(a))
s=s.replace(a,b,1)
p.write_text(s)
