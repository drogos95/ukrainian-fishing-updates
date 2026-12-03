from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
a="const expensive=s.graphics==='auto'&&targetFPS()>=50&&plantCost>5.5;"
assert s.count(a)==1
s=s.replace(a,a+"""
   // Only skip an already painted composite when both layer clocks say
   // neither is due, and neither base nor layout has changed.
   const r248Time=t+(last?Math.min(.25,Math.max(0,(now-last)/1000)):0),r248Step=1/targetFPS()-.002;
   if(!plantFault&&!leafFailed&&!grassFailed&&key===plantPaintKey&&leafBase===baseKey&&grassBase===baseKey&&r248Time>=leafLast&&r248Time>=grassLast&&r248Time-leafLast<r248Step&&r248Time-grassLast<r248Step)return;""",1)
p.write_text(s)
