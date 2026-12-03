from pathlib import Path
import hashlib,sys
p=Path(sys.argv[1]);raw=p.read_bytes()
assert hashlib.sha256(raw).hexdigest()=='a963749af97b24c6f10c7a5d091ec10636663ba26d8245916bd3923b964b3c1b'
s=raw.decode()
a="""    if(next>x&&sn>sx){r243Tile(sx,y,sn-sx,h,x,next-x);riverTileWork.drawn++}
    x=next;sx=sn;"""
b="""    // Merge only when the original piecewise-linear mapping is preserved
    // to within 0.25 backing pixels at every removed mesh boundary.
    if(!riverFullReference&&window.__r245ExactWater!==true&&j<last&&next>x&&sn>sx){
      const xe=riverColumns[j+1],ph=xe*f+offset;
      const se=Math.max(0,Math.min(W,xe-amp*(.92*Math.sin(ph)+.08*Math.sin(ph*2+.7))));
      if(xe>next&&se>sn&&Math.abs(sn-(sx+(se-sx)*(next-x)/(xe-x)))<=.25){
        r243Tile(sx,y,se-sx,h,x,xe-x);riverTileWork.drawn++;j++;x=xe;sx=se;continue;
      }
    }
    if(next>x&&sn>sx){r243Tile(sx,y,sn-sx,h,x,next-x);riverTileWork.drawn++}
    x=next;sx=sn;"""
assert s.count(a)==1,(s.count(a),a)
s=s.replace(a,b,1)
p.write_bytes(s.encode())
