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
 if(r243GPUFailed||graphicsMode()!=='high'||window.__fishingDirectGPU!==true||window.__fishingCanvasOnly===true||riverFullReference){if(r243GPU)r243GPU.c.style.display='none';return;}
 try{
  if(!r243GPU){
   const c=document.createElement('canvas'),g=c.getContext('webgl',{alpha:true,premultipliedAlpha:true,antialias:false,preserveDrawingBuffer:false});
   if(!g){r243GPUFailed=true;return}
   const compile=(kind,src)=>{const sh=g.createShader(kind);g.shaderSource(sh,src);g.compileShader(sh);if(!g.getShaderParameter(sh,g.COMPILE_STATUS))throw Error(g.getShaderInfoLog(sh));return sh};
   const pr=g.createProgram();
   g.attachShader(pr,compile(g.VERTEX_SHADER,'attribute vec2 pos;attribute vec2 uv;varying vec2 v;void main(){gl_Position=vec4(pos,0.,1.);v=uv;}'));
   g.attachShader(pr,compile(g.FRAGMENT_SHADER,'precision highp float;uniform sampler2D img;uniform sampler2D m;uniform vec2 viewport;varying vec2 v;void main(){vec2 p=gl_FragCoord.xy;vec2 q=vec2(p.x,viewport.y-p.y)/viewport;gl_FragColor=texture2D(img,v)*texture2D(m,q).a;}'));
   g.linkProgram(pr);if(!g.getProgramParameter(pr,g.LINK_STATUS))throw Error(g.getProgramInfoLog(pr));
   const buf=g.createBuffer(),tex=g.createTexture(),maskTex=g.createTexture();
   g.useProgram(pr);g.bindBuffer(g.ARRAY_BUFFER,buf);
   for(const [name,offset] of [['pos',0],['uv',8]]){const a=g.getAttribLocation(pr,name);g.enableVertexAttribArray(a);g.vertexAttribPointer(a,2,g.FLOAT,false,16,offset)}
   g.bindTexture(g.TEXTURE_2D,tex);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,g.LINEAR);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MAG_FILTER,g.LINEAR);
   g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE);
   g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,true);
   g.uniform1i(g.getUniformLocation(pr,'img'),0);
   g.activeTexture(g.TEXTURE1);g.bindTexture(g.TEXTURE_2D,maskTex);
   g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,g.NEAREST);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MAG_FILTER,g.NEAREST);
   g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE);
   g.uniform1i(g.getUniformLocation(pr,'m'),1);g.activeTexture(g.TEXTURE0);
   c.style.cssText='position:absolute;pointer-events:none;inset:0;width:100%;height:100%;display:none';
   c.setAttribute('aria-hidden','true');canvas.parentNode.insertBefore(c,canvas);
   const st=getComputedStyle(canvas);c.style.zIndex=st.zIndex;c.style.position=st.position;c.style.left=st.left;c.style.top=st.top;c.style.width=st.width;c.style.height=st.height;
   c.addEventListener('webglcontextlost',e=>{e.preventDefault();r243GPUFailed=true;r243Batch=null;c.style.display='none';waterDirty=true});
   r243GPU={c,g,buf,tex,maskTex,pr,maskRev:-1};
  }
  const {c,g}=r243GPU;if(g.isContextLost())throw Error('context lost');
  if(c.width!==W||c.height!==H){c.width=W;c.height=H;r243GPUKey=''}
  const key=[sourceKey,baseKey,W,H,serial].join(':');
  if(key!==r243GPUKey){g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,base);if(g.getError()!==g.NO_ERROR)throw Error('texture upload');r243GPUKey=key}
  if(r243GPU.maskRev!==maskRevision){g.activeTexture(g.TEXTURE1);g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,mask);g.activeTexture(g.TEXTURE0);if(g.getError()!==g.NO_ERROR)throw Error('mask upload');r243GPU.maskRev=maskRevision}
  g.uniform2f(g.getUniformLocation(r243GPU.pr,'viewport'),W,H);
  r243Batch=[];
 }catch(e){r243GPUFailed=true;r243Batch=null;if(r243GPU)r243GPU.c.style.display='none';console.warn('r243 WebGL fallback',e)}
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
  const needed=tiles.length*4;let vertices=r243GPU.vertices;if(!vertices||vertices.length<needed)vertices=r243GPU.vertices=new Float32Array(Math.max(needed,vertices?vertices.length*2:4096));let n=0;
  for(let i=0;i<tiles.length;i+=6){
   const [sx,y,sw,h,x,w]=tiles.slice(i,i+6),l=x/W*2-1,r=(x+w)/W*2-1,a=1-y/H*2,b=1-(y+h)/H*2,u=sx/W,v=(sx+sw)/W,q=y/H,z=(y+h)/H;
   for(const value of [l,a,u,q,r,a,v,q,l,b,u,z,l,b,u,z,r,a,v,q,r,b,v,z])vertices[n++]=value;
  }
  g.viewport(0,0,W,H);g.clearColor(0,0,0,0);g.clear(g.COLOR_BUFFER_BIT);
  g.bufferData(g.ARRAY_BUFFER,vertices.subarray(0,n),g.STREAM_DRAW);g.drawArrays(g.TRIANGLES,0,n/4);
  if(g.getError()!==g.NO_ERROR||g.isContextLost())throw Error('draw failed');
  c.style.display='block';
 }catch(e){
  r243GPUFailed=true;if(r243GPU)r243GPU.c.style.display='none';console.warn('r243 WebGL draw fallback',e);
  for(let i=0;i<tiles.length;i+=6){const [sx,y,sw,h,x,w]=tiles.slice(i,i+6);ctx.drawImage(base,sx,y,sw,h,x,y,w,h)}
 }
}
function drawRiverStrip(y,h,parent,strength,span){""")
edit("ctx.drawImage(base,sx,y,sn-sx,h,x,y,next-x,h);riverTileWork.drawn++","r243Tile(sx,y,sn-sx,h,x,next-x);riverTileWork.drawn++")
edit("riverTileWork={drawn:0,total:0};for(let j=0;j<rows.length;j++){const [y,h]=rows[j];drawRiverStrip(y,h,parent,intensity,spans[j])}","riverTileWork={drawn:0,total:0};r243Begin();if(r243Batch!==null&&endY>startY)r243Batch.push(0,startY,W,endY-startY,0,W);for(let j=0;j<rows.length;j++){const [y,h]=rows[j];drawRiverStrip(y,h,parent,intensity,spans[j])}r243End();if(r243GPU?.c.style.display===\'block\')ctx.clearRect(0,0,W,H);")
edit("return {init,onSceneChanged,draw,wildlifeCastBlocked","return {r243GPUStatus:()=>({active:!!r243GPU&&!r243GPUFailed&&r243GPU.c.style.display==='block',failed:r243GPUFailed}),init,onSceneChanged,draw,wildlifeCastBlocked")
p.write_text(s)
