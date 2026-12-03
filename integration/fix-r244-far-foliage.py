from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
edit("function renderSeamlessFoliage(c,weather,time=t,kind='grass',fullReference=false){", """// Far-only geometry LOD. Retain native photo sampling and full raster.
let r244FarKey='',r244FarTiles=null;
function r244FarLayout(w,h,rows,cols,xs,ys){
 const key=[s.loc,W,H,w,h,rows,cols,serial].join(':');
 if(key===r244FarKey)return r244FarTiles;
 r244FarKey=key;
 const out=r244FarTiles=new Uint8Array(rows*cols),regions=plantRegions[s.loc]||[];
 if(!nativePlants())return out;
 for(let i=0;i<rows;i++)for(let j=0;j<cols-1;j++){
  const [l,t]=plantUV(xs[j]/w,ys[i]/h),[r,b]=plantUV(xs[j+2]/w,ys[i+1]/h);
  // Exclude even partially overlapping near/mid motion zones.
  if(regions.some(z=>z[1]!=='far'&&r>=z[2]-.045&&l<=z[4]+.045&&b>=z[3]-.045&&t<=z[5]+.045))continue;
  if(regions.some(z=>z[1]==='far'&&l>=z[2]+.018&&r<=z[4]-.018&&t>=z[3]+.018&&b<=z[5]-.018))out[i*cols+j]=1;
 }
 return out;
}
let r244FarMerged=0;
function renderSeamlessFoliage(c,weather,time=t,kind='grass',fullReference=false){""")
edit("let drawn=0;const {xs,ys,vs}=r243Layout(w,h,rows,cols);","""let drawn=0;const {xs,ys,vs}=r243Layout(w,h,rows,cols);
 const farLOD=high&&!isLeaf&&!fullReference&&tiles?r244FarLayout(w,h,rows,cols,xs,ys):null;
 if(!isLeaf)r244FarMerged=0;""")
edit("if(xn>x&&pn>px){c.drawImage(r243SharedPhoto?base:windPhoto,px,y,pn-px,yn-y,x,y,xn-x,yn-y);drawn++}", """if(farLOD&&j<cols&&farLOD[i*cols+j-1]&&tiles[i*cols+j]&&xn>x&&pn>px){
     const xe=xs[j+1],pe=Math.max(0,Math.min(w,xe-field(xe/w,v,time,weather)*sx));
     // Only merge if interpolation differs by at most 0.15 backing pixels.
     if(xe>xn&&pe>pn&&Math.abs(pn-(px+(pe-px)*(xn-x)/(xe-x)))<=.15){
      c.drawImage(r243SharedPhoto?base:windPhoto,px,y,pe-px,yn-y,x,y,xe-x,yn-y);
      drawn++;r244FarMerged++;j++;x=xe;px=pe;continue;
     }
    }
    if(xn>x&&pn>px){c.drawImage(r243SharedPhoto?base:windPhoto,px,y,pn-px,yn-y,x,y,xn-x,yn-y);drawn++}""")
edit("return {r243GPUStatus:","return {r244FarAudit:()=>({merged:r244FarMerged,eligible:r244FarTiles?.reduce((a,b)=>a+b,0)||0}),r243GPUStatus:")
p.write_text(s)
