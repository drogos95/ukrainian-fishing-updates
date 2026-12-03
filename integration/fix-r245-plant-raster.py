from pathlib import Path
import hashlib,sys
p=Path(sys.argv[1]);raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='a963749af97b24c6f10c7a5d091ec10636663ba26d8245916bd3923b964b3c1b'
s=raw.decode()
a="return foliageSizeFrame=[Math.max(W,Math.round(rect.width*scale)),Math.max(H,Math.round(rect.height*scale))];"
b="""// r245 experimental: avoid oversampling the photographic vegetation.
 const native=images[0],sourceScale=native?.naturalWidth?Math.max(rect.width/native.naturalWidth,rect.height/native.naturalHeight):1;
 const cap=high&&native?.naturalWidth?Math.min(scale,Math.max(scale*.85,1.25/sourceScale)):scale;
 return foliageSizeFrame=high?[Math.max(1,Math.round(rect.width*cap)),Math.max(1,Math.round(rect.height*cap))]:[Math.max(W,Math.round(rect.width*scale)),Math.max(H,Math.round(rect.height*scale))];"""
assert s.count(a)==1
s=s.replace(a,b,1)
p.write_bytes(s.encode())
