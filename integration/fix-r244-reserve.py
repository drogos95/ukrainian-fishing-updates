from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
a="high?2.6:1.5,Math.sqrt((high?2304000:850000)/Math.max(1,cw*ch))"
b="high?2.35:1.5,Math.sqrt((high?1866240:850000)/Math.max(1,cw*ch))"
assert s.count(a)==1
s=s.replace(a,b,1)
p.write_text(s)
