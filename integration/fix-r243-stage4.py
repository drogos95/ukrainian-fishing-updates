"""Experimental GPU water tile batching. Original 2D path remains available."""
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:100],s.count(a))
 s=s.replace(a,b,1)
edit("function drawRiverStrip(y,h,parent,strength,span){",r"""
// r243: batch the existing water mesh as textured triangles, without
// changing displacement, tile positions, lighting, or shoreline masks.
let r243GPU=null,r243Batch=null,r243GPUFailed=false,r243GPUKey='';
function r243Begin(){
 if(r243GPUFailed||graphicsMode()!=='high'||window.__fishingCanvasOnly===true||riverFullReference)return;
 try{
  if(!r243GPU){
   const c=document.createElement('canvas'),g=c.getContext('webgl',{alpha:true,premultipliedAlpha:true,antialias:false,preserveDrawingBuffer:true});
   if(!g){r243GPUFailed=true;return}
   const compile=(kind,src)=>{const sh=g.createShader(kind);g.shaderSource(sh,src);g.compileShader(sh);if(!g.getShaderParameter(sh,g.COMPILE_STATUS))throw Error(g.getShaderInfoLog(sh));return sh};
   const pr=g.createProgram();
   g.attachShader(pr,compile(g.VERTEX_SHADER,'attribute vec2 pos;attribute vec2 uv;varying vec2 v;void main(){gl_Position=vec4(pos,0.,1.);v=uv;}'));
   g.attachShader(pr,compile(g.FRAGMENT_SHADER,'precision highp float;uniform sampler2D img;varying vec2 v;void main(){gl_FragColor=texture2D(img,v);}'));
   g.linkProgram(pr);if(!g.getProgramParameter(pr,g.LINK_STATUS))throw Error(g.getProgramInfoLog(pr));
   const buf=g.createBuffer(),tex=g.createTexture();
   g.useProgram(pr);g.bindBuffer(g.ARRAY_BUFFER,buf);
   for(const [name,offset] of [['pos',0],['uv',8]]){const a=g.getAttribLocation(pr,name);g.enableVertexAttribArray(a);g.vertexAttribPointer(a,2,g.FLOAT,false,16,offset)}
   g.bindTexture(g.TEXTURE_2D,tex);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,g.LINEAR);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MAG_FILTER,g.LINEAR);
   g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE);
   g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,true);
   g.uniform1i(g.getUniformLocation(pr,'img'),0);
   c.addEventListener('webglcontextlost',e=>{e.preventDefault();r243GPUFailed=true;r243Batch=null});
   r243GPU={c,g,buf,tex};
  }
  const {c,g}=r243GPU;if(g.isContextLost())throw Error('context lost');
  if(c.width!==W||c.height!==H){c.width=W;c.height=H;r243GPUKey=''}
  const key=[sourceKey,baseKey,W,H,serial].join(':');
  if(key!==r243GPUKey){g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,base);if(g.getError()!==g.NO_ERROR)throw Error('texture upload');r243GPUKey=key}
  r243Batch=[];
 }catch(e){r243GPUFailed=true;r243Batch=null;console.warn('r243 WebGL fallback',e)}
}
function r243Tile(sx,y,sw,h,x,w){
 if(r243Batch===null){ctx.drawImage(base,sx,y,sw,h,x,y,w,h);return}
 r243Batch.push(sx,y,sw,h,x,w);
}
function r243End(){
 if(r243Batch===null)return;
 const tiles=r243Batch;r243Batch=null;
 try{
  const {c,g}=r243GPU;if(g.isContextLost())throw Error('context lost');
  const vertices=new Float32Array(tiles.length*4);let n=0;
  for(let i=0;i<tiles.length;i+=6){
   const [sx,y,sw,h,x,w]=tiles.slice(i,i+6),l=x/W*2-1,r=(x+w)/W*2-1,a=1-y/H*2,b=1-(y+h)/H*2,u=sx/W,v=(sx+sw)/W,q=y/H,z=(y+h)/H;
   for(const value of [l,a,u,q,r,a,v,q,l,b,u,z,l,b,u,z,r,a,v,q,r,b,v,z])vertices[n++]=value;
  }
  g.viewport(0,0,W,H);g.clearColor(0,0,0,0);g.clear(g.COLOR_BUFFER_BIT);
  g.bufferData(g.ARRAY_BUFFER,vertices,g.STREAM_DRAW);g.drawArrays(g.TRIANGLES,0,n/4);
  if(g.getError()!==g.NO_ERROR||g.isContextLost())throw Error('draw failed');
  ctx.drawImage(c,0,0);
 }catch(e){
  r243GPUFailed=true;console.warn('r243 WebGL draw fallback',e);
  for(let i=0;i<tiles.length;i+=6){const [sx,y,sw,h,x,w]=tiles.slice(i,i+6);ctx.drawImage(base,sx,y,sw,h,x,y,w,h)}
 }
}
function drawRiverStrip(y,h,parent,strength,span){""")
edit("ctx.drawImage(base,sx,y,sn-sx,h,x,y,next-x,h);riverTileWork.drawn++","r243Tile(sx,y,sn-sx,h,x,next-x);riverTileWork.drawn++")
edit("riverTileWork={drawn:0,total:0};for(let j=0;j<rows.length;j++){const [y,h]=rows[j];drawRiverStrip(y,h,parent,intensity,spans[j])}","riverTileWork={drawn:0,total:0};r243Begin();for(let j=0;j<rows.length;j++){const [y,h]=rows[j];drawRiverStrip(y,h,parent,intensity,spans[j])}r243End();")
edit("return {init,onSceneChanged,draw,wildlifeCastBlocked","return {r243GPUStatus:()=>({active:!!r243GPU&&!r243GPUFailed&&window.__fishingCanvasOnly!==true,failed:r243GPUFailed}),init,onSceneChanged,draw,wildlifeCastBlocked")
p.write_text(s)
