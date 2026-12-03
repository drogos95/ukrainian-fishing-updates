"""Cache invariant tile geometry; preserve the original mesh and drawing order."""
import sys
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:100],s.count(a))
 s=s.replace(a,b,1)
edit("const plantTileCache=new WeakMap();","""const plantTileCache=new WeakMap();
let r243TileLayout=null;
function r243Layout(w,h,rows,cols){
 const key=[w,h,rows,cols].join(':');
 if(r243TileLayout?.key===key)return r243TileLayout;
 const xs=Array.from({length:cols+1},(_,j)=>Math.round(j*w/cols));
 const ys=Array.from({length:rows+1},(_,i)=>Math.round(i*h/rows));
 const vs=Array.from({length:rows},(_,i)=>(ys[i]+ys[i+1])*.5/h);
 return r243TileLayout={key,xs,ys,vs};
}""")
# Retain separate layouts for leaf and grass without unbounded cache growth.
edit("let r243TileLayout=null;","const r243Layouts=new Map();")
edit("if(r243TileLayout?.key===key)return r243TileLayout;","if(r243Layouts.has(key))return r243Layouts.get(key);")
edit("return r243TileLayout={key,xs,ys,vs};","if(r243Layouts.size>=4)r243Layouts.clear();const layout={key,xs,ys,vs};r243Layouts.set(key,layout);return layout;")
edit("windPhoto.width=w;windPhoto.height=h;","if(windPhoto.width!==w)windPhoto.width=w;if(windPhoto.height!==h)windPhoto.height=h;")
edit("pc.globalAlpha=1;cover(images[0]);","pc.globalAlpha=1;pc.clearRect(0,0,w,h);cover(images[0]);")
edit("let drawn=0;\n for(let i=0;i<rows;i++){\n  const y=Math.round(i*h/rows),yn=Math.round((i+1)*h/rows),v=(y+yn)*.5/h;","let drawn=0;const {xs,ys,vs}=r243Layout(w,h,rows,cols);\n for(let i=0;i<rows;i++){\n  const y=ys[i],yn=ys[i+1],v=vs[i];")
edit("const xn=Math.round(j*w/cols);\n   // The same mapping","const xn=xs[j];\n   // The same mapping")
p.write_text(s)
