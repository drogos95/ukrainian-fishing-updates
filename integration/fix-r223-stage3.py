"""r223 stage 3: improve sparse distant foliage coverage without touching photos or water masks."""
from pathlib import Path
import sys
base,out=map(Path,sys.argv[1:3])
raw=base.read_bytes()
s=raw.decode()
def edit(a,b):
    global s
    assert s.count(a)==1,(a,s.count(a))
    s=s.replace(a,b,1)
# These two regions are already photo-reviewed. Only relax the colour gate
# locally for distant/mid leaves (blue-green haze), never for water or rocks
# outside the existing regions. The original water exclusion is unchanged.
edit("if(!green&&!far&&!straw)continue;",
     """const sparseCanopy=(s.loc===9||s.loc===18)&&type==='leaf'&&depth!=='near'&&g>16&&g>=r*1.01&&g>=b*.87&&g-r>=1;
  if(!green&&!far&&!straw&&!sparseCanopy)continue;""")
# Avoid changing protected scene imagery and the fishing engine.
assert s.split('const WaterFX=')[0]==raw.decode().split('const WaterFX=')[0]
out.write_bytes(s.encode())
