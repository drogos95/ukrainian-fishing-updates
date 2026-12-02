from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
a="if(inCast&&kind==='float'){const e=elapsed/3.2*3.15,side=castSide<0?-1:1,gain=(reduced?.45:1)*(.8+.2*Math.abs(castSide));const swing=e<.48?12*smooth(e/.48):e<1.03?12-20*smooth((e-.48)/.55):-8*(1-smooth((e-1.03)/.65));angle+=side*gain*swing;shiftX+=side*gain*7*Math.sin(Math.PI*clamp01(e/1.68));shiftY-=gain*3*Math.sin(Math.PI*clamp01(e/1.68));}"
b="if(inCast&&kind==='float'){const e=elapsed/3.2*3.15,side=castSide<0?-1:1,gain=(reduced?.70:1)*(.86+.14*Math.abs(castSide));/* r192: restore r181 swing direction and larger 22/17 degree arc, retain V2 release timing. */const swing=e<.48?-22*smooth(e/.48):e<1.03?-22+39*smooth((e-.48)/.55):17*(1-smooth((e-1.03)/.65));angle+=side*gain*swing;shiftX+=side*gain*6*Math.sin(Math.PI*clamp01(e/1.68));shiftY-=gain*3*Math.sin(Math.PI*clamp01(e/1.68));}"
assert s.count(a)==1
s=s.replace(a,b)
a='target=[x,y];castSide=clamp((x-(rigGeometry?.W?(Tackle3D.debug().route?.tip?.[0]??rigGeometry.tip?.[0]??rigGeometry.W*.66)/rigGeometry.W:.66))/.23,-1,1);'
b='target=[x,y];castSide=kind===\'float\'?clamp((x-.5)/.23,-1,1):clamp((x-(rigGeometry?.W?(Tackle3D.debug().route?.tip?.[0]??rigGeometry.tip?.[0]??rigGeometry.W*.66)/rigGeometry.W:.66))/.23,-1,1);'
assert s.count(a)==1
s=s.replace(a,b)
Path(sys.argv[2]).write_text(s)
