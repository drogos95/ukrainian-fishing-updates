from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
a="HANG=rigKind==='spin'?.86:1.02;"
b="HANG=rigKind==='spin'?.86:mix(.48,1.02,S((castDistance(nx,ny)-5)/18));"
assert s.count(a)==1 and s.count('function profile(){')==1 and s.count('profile();const target=castTarget(nx,ny)')==1
s=s.replace(a,b).replace('function profile(){','function profile(nx,ny){').replace('profile();const target=castTarget(nx,ny)','profile(nx,ny);const target=castTarget(nx,ny)')
a='initialL=L,stop=.62;'
assert s.count(a)==1
s=s.replace(a,'initialL=L,stop=Math.min(.62,HANG);')
Path(sys.argv[2]).write_text(s)
