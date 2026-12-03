from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
def edit(a,b):
 global s
 assert s.count(a)==1,(a[:120],s.count(a))
 s=s.replace(a,b,1)
edit("function renderSeamlessFoliage(c,weather,time=t,kind='grass',fullReference=false){",r"""
const r245PlantGPU={leaf:null,grass:null},r245PlantFault={leaf:'',grass:''};
function r245PlantHide(kind){const q=r245PlantGPU[kind];if(q)q.c.style.display='none'}
function r245PlantBegin(kind,w,h,photo,photoKey,mask,maskKey){
 if(window.__fishingDirectGPU!==true||window.__fishingCanvasOnly===true||r245PlantFault[kind]){r245PlantHide(kind);return null}
 try{
 let q=r245PlantGPU[kind];
 if(!q){
  const c=document.createElement('canvas'),g=c.getContext('webgl',{alpha:true,premultipliedAlpha:true,antialias:false,preserveDrawingBuffer:true});
  if(!g)throw Error('context unavailable');
  const shader=(type,src)=>{const sh=g.createShader(type);g.shaderSource(sh,src);g.compileShader(sh);if(!g.getShaderParameter(sh,g.COMPILE_STATUS))throw Error(g.getShaderInfoLog(sh));return sh};
  const pr=g.createProgram();
  g.attachShader(pr,shader(g.VERTEX_SHADER,'attribute vec2 pos;attribute vec2 uv;varying vec2 v;void main(){gl_Position=vec4(pos,0.,1.);v=uv;}'));
  g.attachShader(pr,shader(g.FRAGMENT_SHADER,'precision highp float;uniform sampler2D img;uniform sampler2D mask;uniform vec2 size;varying vec2 v;void main(){vec2 p=vec2(gl_FragCoord.x,size.y-gl_FragCoord.y)/size;gl_FragColor=texture2D(img,v)*texture2D(mask,p).a;}'));
  g.linkProgram(pr);if(!g.getProgramParameter(pr,g.LINK_STATUS))throw Error(g.getProgramInfoLog(pr));
  g.useProgram(pr);const buf=g.createBuffer();g.bindBuffer(g.ARRAY_BUFFER,buf);
  for(const [name,offset] of [['pos',0],['uv',8]]){const a=g.getAttribLocation(pr,name);g.enableVertexAttribArray(a);g.vertexAttribPointer(a,2,g.FLOAT,false,16,offset)}
  const tex=[];for(let i=0;i<2;i++){g.activeTexture(g.TEXTURE0+i);const t=g.createTexture();tex.push(t);g.bindTexture(g.TEXTURE_2D,t);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,i?g.NEAREST:g.LINEAR);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MAG_FILTER,i?g.NEAREST:g.LINEAR);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_S,g.CLAMP_TO_EDGE);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_WRAP_T,g.CLAMP_TO_EDGE)}
  g.uniform1i(g.getUniformLocation(pr,'img'),0);g.uniform1i(g.getUniformLocation(pr,'mask'),1);g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,true);
  c.style.cssText='position:absolute;pointer-events:none;display:none';
  c.setAttribute('aria-hidden','true');foliageCanvas.parentNode.insertBefore(c,foliageCanvas);
  if(kind==='leaf'&&r245PlantGPU.grass)foliageCanvas.parentNode.insertBefore(c,r245PlantGPU.grass.c);
  q=r245PlantGPU[kind]={c,g,pr,buf,tex,pk:'',mk:'',vertices:new Float32Array(4096),n:0};
  c.addEventListener('webglcontextlost',e=>{e.preventDefault();r245PlantFault[kind]='context lost';r245PlantHide(kind);leafBase='';grassBase='';waterDirty=true});
 }
 const {c,g,pr}=q;if(g.isContextLost())throw Error('context lost');
 if(c.width!==w||c.height!==h){c.width=w;c.height=h;q.pk='';q.mk=''}
 const st=getComputedStyle(foliageCanvas);
 for(const k of ['position','left','top','width','height','zIndex','transform','transformOrigin','opacity','filter'])if(c.style[k]!==st[k])c.style[k]=st[k];
 g.useProgram(pr);g.bindBuffer(g.ARRAY_BUFFER,q.buf);
 for(const [i,src,k,prop] of [[0,photo,photoKey,'pk'],[1,mask,maskKey,'mk']]){
  g.activeTexture(g.TEXTURE0+i);g.bindTexture(g.TEXTURE_2D,q.tex[i]);
  if(q[prop]!==k){g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,src);if(g.getError()!==g.NO_ERROR)throw Error('texture upload');q[prop]=k}
 }
 g.uniform2f(g.getUniformLocation(pr,'size'),w,h);q.n=0;return q;
 }catch(e){r245PlantFault[kind]=String(e?.message||e);r245PlantHide(kind);return null}
}
function r245PlantTile(q,w,h,sx,y,sw,sh,x,dw){
 const l=x/w*2-1,r=(x+dw)/w*2-1,a=1-y/h*2,b=1-(y+sh)/h*2,u=sx/w,v=(sx+sw)/w,j=y/h,k=(y+sh)/h;
 if(q.n+24>q.vertices.length){const n=new Float32Array(q.vertices.length*2);n.set(q.vertices);q.vertices=n}
 q.vertices.set([l,a,u,j,r,a,v,j,l,b,u,k,l,b,u,k,r,a,v,j,r,b,v,k],q.n);q.n+=24;
}
function r245PlantEnd(q,kind,w,h){
 try{const {g,c}=q;g.viewport(0,0,w,h);g.clearColor(0,0,0,0);g.clear(g.COLOR_BUFFER_BIT);g.bufferData(g.ARRAY_BUFFER,q.vertices.subarray(0,q.n),g.STREAM_DRAW);g.drawArrays(g.TRIANGLES,0,q.n/4);if(g.getError()!==g.NO_ERROR||g.isContextLost())throw Error('draw failed');c.style.display='block';return true}
 catch(e){r245PlantFault[kind]=String(e?.message||e);r245PlantHide(kind);return false}
}
function renderSeamlessFoliage(c,weather,time=t,kind='grass',fullReference=false){""")
edit("let drawn=0;const {xs,ys,vs}=r243Layout(w,h,rows,cols);","""const gpu=!fullReference?r245PlantBegin(kind,w,h,r243SharedPhoto?base:windPhoto,[key,serial,r243SharedPhoto].join(':'),isLeaf?leafMaskCanvas:grassMask,[isLeaf?leafLayout:grassKey,w,h,serial].join(':')):null;
 let drawn=0;const {xs,ys,vs}=r243Layout(w,h,rows,cols);""")
for a in ["c.drawImage(r243SharedPhoto?base:windPhoto,px,y,pe-px,yn-y,x,y,xe-x,yn-y);","c.drawImage(r243SharedPhoto?base:windPhoto,px,y,pn-px,yn-y,x,y,xn-x,yn-y);"]:
 args=a.split("windPhoto,")[1].split(");")[0].split(",")
 edit(a,"if(gpu)r245PlantTile(gpu,w,h,"+",".join([args[0],args[1],args[2],args[3],args[4],args[6]])+");else "+a)
# On GPU failure, rerun the same mesh through the established CPU renderer.
a="plantWork[kind]="
# Insert at end of mesh, before function closes, without changing accounting.
start=s.index("function renderSeamlessFoliage(");end=s.index("function drawFoliageLayer(",start)
part=s[start:end]
idx=part.rfind("\n}")
assert idx>=0
part=part[:idx]+"\n if(gpu&&!r245PlantEnd(gpu,kind,w,h))return renderSeamlessFoliage(c,weather,time,kind,fullReference);\n"+part[idx:]
s=s[:start]+part+s[end:]
# In direct mode the visible layer already contains the alpha mask.
edit("if(!layer)return;\n fc.drawImage(layer", "if(!layer)return;\n if((layer===leafLayer&&r245PlantGPU.leaf?.c.style.display==='block')||(layer===grassLayer&&r245PlantGPU.grass?.c.style.display==='block'))return;\n fc.drawImage(layer")
edit("if(leafFailed||!leafImage?.naturalWidth)return;","if(leafFailed||!leafImage?.naturalWidth){r245PlantHide('leaf');return;}")
edit("if(!leafBands.length)return;","if(!leafBands.length){r245PlantHide('leaf');return;}")
edit("if(!grassPixels)return;","if(!grassPixels){r245PlantHide('grass');return;}")
# Mode/scene changes must force repaint and hide stale visible layers.
edit("function onSceneChanged(){","function onSceneChanged(){r245PlantHide('leaf');r245PlantHide('grass');leafBase='';grassBase='';")
edit("window.__fishingDirectGPU=!window.__fishingDirectGPU;try{WaterFX.invalidate()}","window.__fishingDirectGPU=!window.__fishingDirectGPU;try{WaterFX.r245PlantInvalidate();WaterFX.invalidate()}")
edit("return {r244FarAudit:","return {r245PlantInvalidate:()=>{r245PlantHide('leaf');r245PlantHide('grass');leafBase='';grassBase='';plantPaintKey='';waterDirty=true},r245PlantStatus:()=>Object.fromEntries(['leaf','grass'].map(k=>[k,{active:r245PlantGPU[k]?.c.style.display==='block',fault:r245PlantFault[k]}])),r244FarAudit:")
p.write_text(s)
