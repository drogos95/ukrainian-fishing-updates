from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a,s.count(a));s=s.replace(a,b)
# Restrict angular travel and use a longer forward swing; less screen displacement per frame.
edit('const swing=elapsed<.34?-22*smooth(elapsed/.34):elapsed<.58?-22+39*smooth((elapsed-.34)/.24):17*(1-smooth((elapsed-.58)/.89));','const swing=elapsed<.32?-9*smooth(elapsed/.32):elapsed<.67?-9+16*smooth((elapsed-.32)/.35):7*(1-smooth((elapsed-.67)/.80));')
edit('const overhead=elapsed<.34?19*smooth(elapsed/.34):elapsed<.58?19-32*smooth((elapsed-.34)/.24):-13*(1-smooth((elapsed-.58)/.89));','const overhead=elapsed<.32?8*smooth(elapsed/.32):elapsed<.67?8-14*smooth((elapsed-.32)/.35):-6*(1-smooth((elapsed-.67)/.80));')
# Continuous tangent with a distance-dependent orientation close to the tip and stable direction in flight.
edit('const angle=Math.atan2(cx,Math.max(.30,Math.abs(cy)))*(.85*(1-wet)),ux=Math.sin(angle),uy=Math.cos(angle);','const heading=flight?frame.leaderDX/(Math.hypot(frame.leaderDX,frame.leaderDY)||1):cx, blend=flight?.48*smooth(q/.25)*(1-wet):0,side=cx*(1-blend)+heading*blend;const angle=Math.atan2(side,Math.max(.48,Math.abs(cy)))*(.78*(1-wet))*smooth(D/32),ux=Math.sin(angle),uy=Math.cos(angle);')
# Main span is a sagging quadratic converted to cubic; blend only the final short tangent toward the leader.
edit('const handle=Math.min(D*.23,Math.max(1,D*.11+6)),p1=[tx+dx*.34,ty+dy*.34+sag],p2=[ax-ux*handle,ay-uy*handle];','const handle=Math.min(D*.24,Math.max(1,D*.13+5)),p1=[tx+dx/3,ty+dy/3+sag],p2=[ax-ux*handle,ay-uy*handle];')
Path(sys.argv[2]).write_text(s)
