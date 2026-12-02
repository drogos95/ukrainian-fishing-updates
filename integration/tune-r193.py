from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
a='const e=elapsed/3.2*3.15,side=castSide<0?-1:1,gain=(reduced?.70:1)*(.86+.14*Math.abs(castSide));'
b='const e=elapsed/3.2*3.15,side=castSide<0?-1:1,rangeGain=.55+.60*smooth(clamp01((castDistance(...target)-4)/25)),gain=(reduced?.70:1)*(.86+.14*Math.abs(castSide))*rangeGain;'
assert s.count(a)==1
Path(sys.argv[2]).write_text(s.replace(a,b))
