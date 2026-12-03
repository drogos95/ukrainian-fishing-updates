from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
a="if(o.key===key)return o.masks;o.key=key;o.masks=[];"
b="if(o.key===key)return o.masks;for(const old of o.masks)if(old&&old.getContext)releaseRaster(old);o.key=key;o.masks=[];"
assert s.count(a)==1
s=s.replace(a,b,1)
a="if(!nativePlants()||(!grassBands.length&&!leafBands.length))return o.masks;"
b="if(!nativePlants()||(!grassBands.length&&!leafBands.length)){if(!o.active)releaseRaster(o.scratch);return o.masks;}"
assert s.count(a)==1
s=s.replace(a,b,1)
a="if(!layers.length)return o.masks;"
b="if(!layers.length){if(!o.active)releaseRaster(o.scratch);return o.masks;}"
assert s.count(a)==1
s=s.replace(a,b,1)
p.write_text(s)
