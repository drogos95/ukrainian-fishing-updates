from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
import re
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:100],s.count(a))
 s=s.replace(a,b,1)
# Cache only the discrete visible column bounds. All original tile sampling
# coordinates, harmonics, masks, blend operations and draw calls remain exact.
edit("function drawRiverStrip(y,h,parent,strength,span){","let r248SpanCache=new Map(),r248SpanKey='';\nfunction drawRiverStrip(y,h,parent,strength,span){")
a="while(first<count&&riverColumns[first+1]<=span[0])first++;";b="while(last>first&&riverColumns[last-1]>=span[1])last--;";matches=list(re.finditer(re.escape(a)+r"\s+"+re.escape(b),s));assert len(matches)==1,len(matches)
edit(matches[0].group(),"""if(r248SpanKey!==key){r248SpanCache.clear();r248SpanKey=key}
    const spanKey=span[0]+':'+span[1];const cached=r248SpanCache.get(spanKey);
    if(cached){first=cached[0];last=cached[1]}else{
      while(first<count&&riverColumns[first+1]<=span[0])first++;
      while(last>first&&riverColumns[last-1]>=span[1])last--;
      if(r248SpanCache.size>=4096)r248SpanCache.clear();
      r248SpanCache.set(spanKey,[first,last]);
    }""")
p.write_text(s)
