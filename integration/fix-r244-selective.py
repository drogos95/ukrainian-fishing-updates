from pathlib import Path
import hashlib,sys
p=Path(sys.argv[1]);raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='a74c2287360b530faea6ab88911ab487053701505dc3a44548720eed870b3b24'
s=raw.decode()
def edit(a,b):
 global s
 assert s.count(a)==1,(a,s.count(a))
 s=s.replace(a,b,1)
# Restore a modest backing resolution for soft atmospheric effects only.
# Keep water, foliage, rig and photo source resolution unchanged.
edit("const high=graphicsMode()==='high',dpr=Math.min(Math.max(1,devicePixelRatio||1),high?3.25:1.5,Math.sqrt((high?3600000:850000)/Math.max(1,cw*ch)));","const high=graphicsMode()==='high',dpr=Math.min(Math.max(1,devicePixelRatio||1),high?2.6:1.5,Math.sqrt((high?2304000:850000)/Math.max(1,cw*ch)));")
# Move the diagnostic switch away from weather controls.
edit("right:8px;top: max(8px,env(safe-area-inset-top))","left:8px;top: max(8px,env(safe-area-inset-top))")
p.write_bytes(s.encode())
