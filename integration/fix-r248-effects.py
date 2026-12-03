from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a,s.count(a))
 s=s.replace(a,b,1)
edit("function drawCalmRippleField(weather,parent){","let r248RippleSeeds=null;\nfunction drawCalmRippleField(weather,parent){")
edit("const river=parent===0,boost=({1:1.65,9:1.55,10:1.48,11:.78,15:.90})[s.loc]??(s.loc===8?1:.77);","const river=parent===0,boost=s.loc===1?1.65:s.loc===9?1.55:s.loc===10?1.48:s.loc===11?.78:s.loc===15?.90:s.loc===8?1:.77;\n if(!r248RippleSeeds)r248RippleSeeds=Array.from({length:28},(_,i)=>weatherHash(934+i*71));")
edit("weatherHash(934+i*71)*span+t*(5+18*z*z)*ratio","r248RippleSeeds[i]*span+t*(5+18*z*z)*ratio")
p.write_text(s)
