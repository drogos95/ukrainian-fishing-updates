"""Ros 2.5D prototype using original photo, reviewed sky and water geometry.

Use a single continuous depth warp; cutouts are diagnostic only.
No game saves, gameplay or approved scene images are modified.
"""
import base64,io,json,hashlib
from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np
from ros_night_masks import source_value

def uri(arr):
    buf=io.BytesIO()
    Image.fromarray(arr).save(buf,'WEBP',lossless=True,method=4)
    return 'data:image/webp;base64,'+base64.b64encode(buf.getvalue()).decode()

def bake(s):
    pack,_=source_value(s,'embeddedPhotoPack')
    raw=base64.b64decode(pack['l0']['src'].split(',',1)[1])
    im=Image.open(io.BytesIO(raw)).convert('RGB')
    assert im.size==(720,1280)
    rgb=np.asarray(im)
    h,w=rgb.shape[:2]
    matte,_=source_value(s,'photoSkyMattes')
    sky=np.unpackbits(np.frombuffer(base64.b64decode(matte[0]),dtype=np.uint8)).reshape(h,w)>0
    spec,_=source_value(s,'reviewedWaterAnimationMasks')
    spec=spec[0] if isinstance(spec,list) else spec['0']
    wm=Image.new('L',(w,h));dr=ImageDraw.Draw(wm)
    for k,v in [('include',255),('exclude',0)]:
        for p in spec[k]:dr.polygon([(round(x*(w-1)),round(y*(h-1))) for x,y in p],fill=v)
    water=(np.asarray(wm)>0)&~sky
    y,x=np.mgrid[0:h,0:w];u=x/(w-1);v=y/(h-1)
    # Existing Ros plant regions mark the lower left reed bed and lower shore.
    # Preserve all non-water pixels in these foreground regions, including
    # stems, stones and their silhouettes; no invented plants.
    near=(~sky)&(~water)&((v>.70)|((u<.24)&(v>.60)))
    middle=~(sky|water|near)
    masks=[sky,middle,water,near]
    assert np.all(np.sum(masks,axis=0)==1)
    counts=[int(m.sum()) for m in masks]
    assert min(counts)>1000,counts
    # Diagnostic masks only. Never composite these approximate silhouettes
    # during camera motion: the original contains fine reeds beyond the polygons.
    planes=[uri(np.dstack((rgb,np.where(m,255,0).astype(np.uint8)))) for m in masks]
    return {'planes':planes,'original':pack['l0']['src'],'counts':counts,
        'sourceHash':hashlib.sha256(raw).hexdigest(),'width':w,'height':h}

def make(s):
    payload=json.dumps(bake(s),separators=(',',':'))
    return TEMPLATE.replace('__DATA__',payload,1)

def patch(s):
    html=make(s)
    out=Path('/tmp/ros-depth');out.mkdir(exist_ok=True)
    (out/'Ros-2.5D.html').write_text(html,encoding='utf-8')
    # Embed the exact same preview in the actual game; the laboratory UI
    # opens it on demand. Escape markup so it cannot terminate this script.
    value=json.dumps(html,ensure_ascii=True).replace('<','\\u003c')
    anchor='</body>'
    assert s.count(anchor)==1
    return s.replace(anchor,'<script>window.__rosDepthPreviewHTML='+value+';</script>'+anchor,1)

TEMPLATE=r"""<!doctype html>
<html lang="uk"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>Рось · 2.5D лабораторія</title>
<style>
*{box-sizing:border-box}html,body{margin:0;height:100%;background:#101d18;color:#f2f5ef;font:14px system-ui;overflow:hidden}
main{position:relative;height:100%;max-width:850px;margin:auto;overflow:hidden;background:#172820}
canvas{width:100%;height:100%;display:block;touch-action:none}
header,footer{position:absolute;left:12px;right:12px;padding:10px 12px;background:#11251fe0;border:1px solid #98b8a766;border-radius:12px;backdrop-filter:blur(8px)}
header{top:max(10px,env(safe-area-inset-top));pointer-events:none}header b{font-size:18px}header small{display:block;color:#c4d7ca;margin-top:4px}
footer{bottom:max(10px,env(safe-area-inset-bottom))}
.controls{display:flex;flex-wrap:wrap;gap:6px;margin-bottom:8px}button{border:1px solid #73978a;color:#fff;background:#28483c;padding:8px 10px;border-radius:8px;font:inherit;flex:1;white-space:nowrap}button[aria-pressed=true]{background:#c7e0ab;color:#162b20;border-color:#c7e0ab}label{display:flex;gap:8px;align-items:center}input{flex:1;accent-color:#b3d794}#note{font-size:11px;color:#c2d4ca;margin-top:7px}
</style>
<main><canvas id="view"></canvas><header><b>Рось · 2.5D без швів</b><small id="status">Завантаження чотирьох планів…</small></header><footer>
<div class="controls"><button id="original">Фото</button><button id="depth" aria-pressed="true">2.5D</button><button id="explode">Шари</button><button id="auto" aria-pressed="true">Рух</button><button id="reset">Центр</button><button id="rodToggle" aria-pressed="true">Вудка</button><button id="hideUI">Сховати</button></div>
<label>Глибина <input id="strength" type="range" min="0" max="100" value="75"></label>
<div id="note">Проведи пальцем по сцені. Одна суцільна текстура з плавною перспективою. Берег і відображення синхронізовані. Вудка реагує на камеру. Це окремий графічний тест, не режим риболовлі.</div>
</footer><button id="showUI" style="display:none;position:absolute;top:12px;right:12px">⚙ Панель</button></main>
<script>
'use strict';
const data=__DATA__,c=document.getElementById('view'),ctx=c.getContext('2d',{alpha:false});
const $=id=>document.getElementById(id),load=src=>new Promise((ok,no)=>{const i=new Image();i.onload=()=>ok(i);i.onerror=no;i.src=src});
const reduced=matchMedia('(prefers-reduced-motion: reduce)').matches;
let mode='depth',auto=!reduced,drag=false,tx=0,ty=0,cx=0,cy=0,dx=0,dy=0,strength=.75,ready=false,frames=0,raf=0;
const factors=[.28,.28,.28,1],names=['Небо','Дальній берег','Водойма','Передній план'];
let imgs=[],orig,warp=null,warpMode='fallback',warpSample=null,rodVisible=true,rodPose={x:0,y:0,tipX:0,tipY:0},lastTime=0,rodSample=null;
function resize(){const r=c.getBoundingClientRect(),d=Math.min(devicePixelRatio||1,1.75);c.width=Math.max(1,Math.round(r.width*d));c.height=Math.max(1,Math.round(r.height*d))}
new ResizeObserver(resize).observe(c);resize();
function choose(m){mode=m;for(const id of ['original','depth','explode'])$(id).setAttribute('aria-pressed',String(id===m));$('status').textContent=m==='original'?'Вихідна фотографія':m==='explode'?'Чотири діагностичні маски (не накладаються під час руху)':'Суцільна карта глибини · перетягни камеру'}
for(const id of ['original','depth','explode'])$(id).onclick=()=>choose(id);
$('auto').setAttribute('aria-pressed',String(auto));$('auto').onclick=()=>{auto=!auto;$('auto').setAttribute('aria-pressed',String(auto));if(!auto){tx=ty=0}};
$('reset').onclick=()=>{tx=ty=cx=cy=0;auto=false;$('auto').setAttribute('aria-pressed','false')};
$('strength').oninput=e=>strength=Number(e.target.value)/100;
c.addEventListener('pointerdown',e=>{drag=true;c.setPointerCapture(e.pointerId);dx=e.clientX;dy=e.clientY;auto=false;$('auto').setAttribute('aria-pressed','false')});
c.addEventListener('pointermove',e=>{if(!drag)return;tx=Math.max(-1,Math.min(1,tx+(e.clientX-dx)/Math.max(120,c.clientWidth*.45)));ty=Math.max(-1,Math.min(1,ty+(e.clientY-dy)/Math.max(120,c.clientHeight*.4)));dx=e.clientX;dy=e.clientY});
for(const event of ['pointerup','pointercancel','lostpointercapture'])c.addEventListener(event,()=>drag=false);
$('rodToggle').onclick=()=>{rodVisible=!rodVisible;$('rodToggle').setAttribute('aria-pressed',String(rodVisible))};
$('hideUI').onclick=()=>{document.querySelector('header').style.display='none';document.querySelector('footer').style.display='none';$('showUI').style.display='block'};
$('showUI').onclick=()=>{document.querySelector('header').style.display='';document.querySelector('footer').style.display='';$('showUI').style.display='none'};
function drawRod(t,dt,w,h){
 const unit=Math.min(w,h),smooth=1-Math.exp(-dt*8),tipSmooth=1-Math.exp(-dt*4.2);
 const idle=reduced?0:Math.sin(t*.00125),idle2=reduced?0:Math.sin(t*.0017+.7);
 const fx=-cx*.045+idle*.005,fy=-cy*.026+idle2*.004;
 rodPose.x+=(fx-rodPose.x)*smooth;rodPose.y+=(fy-rodPose.y)*smooth;
 rodPose.tipX+=(fx*1.9+idle2*.010-rodPose.tipX)*tipSmooth;
 rodPose.tipY+=(fy*1.7+idle*.007-rodPose.tipY)*tipSmooth;
 const base={x:w*(.80+rodPose.x),y:h*1.06};
 const tip={x:w*(.53+rodPose.tipX),y:h*(.39+rodPose.tipY)};
 const mid={x:w*(.71+rodPose.x*.8),y:h*.70};
 const upper={x:w*(.61+rodPose.tipX*.72),y:h*.49};
 const point=q=>{const a=1-q;return {x:a*a*a*base.x+3*a*a*q*mid.x+3*a*q*q*upper.x+q*q*q*tip.x,y:a*a*a*base.y+3*a*a*q*mid.y+3*a*q*q*upper.y+q*q*q*tip.y}};
 const tangent=q=>{const a=point(Math.max(0,q-.004)),b=point(Math.min(1,q+.004)),d=Math.hypot(b.x-a.x,b.y-a.y)||1;return{x:(b.x-a.x)/d,y:(b.y-a.y)/d}};
 const normal=q=>{const a=tangent(q);return{x:-a.y,y:a.x}};
 const radius=q=>unit*(.0105*Math.pow(1-q,1.35)+.0009);
 const segment=(q0,q1,fill,scale=1)=>{
  ctx.beginPath();const n=24;
  for(let j=0;j<=n;j++){const q=q0+(q1-q0)*j/n,p=point(q),v=normal(q),r=radius(q)*scale;const x=p.x+v.x*r,y=p.y+v.y*r;j?ctx.lineTo(x,y):ctx.moveTo(x,y)}
  for(let j=n;j>=0;j--){const q=q0+(q1-q0)*j/n,p=point(q),v=normal(q),r=radius(q)*scale;ctx.lineTo(p.x-v.x*r,p.y-v.y*r)}
  ctx.closePath();ctx.fillStyle=fill;ctx.fill();
 };
 const grad=ctx.createLinearGradient(base.x-unit*.018,base.y,base.x+unit*.018,base.y-unit*.04);
 grad.addColorStop(0,'#14191b');grad.addColorStop(.43,'#626b6b');grad.addColorStop(.62,'#252c2c');grad.addColorStop(1,'#080d0e');
 ctx.save();ctx.lineJoin='round';
 segment(0,1,'#111a1b',1.12);segment(0,1,grad);
 segment(0,.20,'#34302a',1.48);segment(.025,.17,'#786348',1.43);
 // Cork grip grain, ferrules and tapered graphite highlight.
 for(let i=0;i<18;i++){const q=.025+i*.008,p=point(q),v=normal(q),r=radius(q)*1.3;ctx.strokeStyle=i%3?'#4c3c29':'#a68a61';ctx.globalAlpha=.50;ctx.lineWidth=Math.max(.6,unit*.0011);ctx.beginPath();ctx.moveTo(p.x-v.x*r*.75,p.y-v.y*r*.75);ctx.lineTo(p.x+v.x*r*.65,p.y+v.y*r*.65);ctx.stroke()}
 ctx.globalAlpha=1;
 for(const q of [.20,.215,.43,.66,.84])segment(q,Math.min(1,q+.012),'#8d9a98',1.08);
 // Rings with feet attached to the blank; line passes through each ring.
 const rings=[.27,.45,.61,.75,.86,.94,.995].map(q=>{const p=point(q),n=normal(q),r=unit*(.010*(1-q)+.0021);return{x:p.x+n.x*(radius(q)+r*.85),y:p.y+n.y*(radius(q)+r*.85),r,p,q}});
 const reel=point(.19),rn=normal(.19),rx=reel.x+rn.x*unit*.026,ry=reel.y+rn.y*unit*.026;
 ctx.strokeStyle='#151f21';ctx.lineWidth=unit*.012;ctx.beginPath();ctx.moveTo(reel.x,reel.y);ctx.lineTo(rx,ry);ctx.stroke();
 ctx.fillStyle='#293537';ctx.beginPath();ctx.ellipse(rx,ry,unit*.026,unit*.019,-.52,0,Math.PI*2);ctx.fill();
 ctx.strokeStyle='#a1aaa9';ctx.lineWidth=unit*.003;ctx.beginPath();ctx.ellipse(rx,ry,unit*.024,unit*.016,-.52,0,Math.PI*2);ctx.stroke();
 ctx.fillStyle='#8b9a92';ctx.beginPath();ctx.ellipse(rx-unit*.012,ry-unit*.009,unit*.014,unit*.010,-.52,0,Math.PI*2);ctx.fill();
 const last=rings.at(-1),float={x:w*(.45+cx*.009),y:h*(.67+cy*.007+(reduced?0:Math.sin(t*.002)*.0017))};
 ctx.strokeStyle='rgba(221,235,220,.76)';ctx.lineWidth=Math.max(.7,unit*.0015);ctx.beginPath();ctx.moveTo(rx-unit*.012,ry-unit*.009);for(const r of rings)ctx.lineTo(r.x,r.y);
 ctx.quadraticCurveTo(last.x-unit*.030,(last.y+float.y)*.51,float.x,float.y);ctx.stroke();
 for(const r of rings){ctx.strokeStyle='#152125';ctx.lineWidth=Math.max(.8,unit*.0028*(1-r.q)+.6);ctx.beginPath();ctx.moveTo(r.p.x,r.p.y);ctx.lineTo(r.x,r.y);ctx.stroke();ctx.beginPath();ctx.ellipse(r.x,r.y,r.r,r.r*.66,-.45,0,Math.PI*2);ctx.stroke();ctx.strokeStyle='#a9b3b1';ctx.lineWidth=Math.max(.55,unit*.0012);ctx.stroke()}
 // Small red float at the end of the line, seated on the water.
 ctx.fillStyle='#dad5ae';ctx.fillRect(float.x-unit*.0015,float.y-unit*.015,unit*.003,unit*.017);
 ctx.fillStyle='#d55536';ctx.beginPath();ctx.ellipse(float.x,float.y-unit*.010,unit*.0031,unit*.008,0,0,Math.PI*2);ctx.fill();
 ctx.fillStyle='#ece3b0';ctx.fillRect(float.x-unit*.002,float.y-unit*.004,unit*.004,unit*.004);
 ctx.restore();
 rodSample={baseX:base.x,baseY:base.y,tipX:tip.x,tipY:tip.y,ringCount:rings.length,lineEnd:float};
}

// Inverse mapping: every output pixel samples exactly one original photo
// coordinate. No duplicated foreground, alpha joins, inpainting or gaps.
// The shore and its reflection share a rigid far field; only the lower
// half gets a smooth foreground acceleration. UV bounds are guaranteed
// by overscan. The Jacobian stays positive at the allowed pan amplitude.
function createWarp(image){
 const surface=document.createElement('canvas');
 const gl=surface.getContext('webgl',{alpha:false,antialias:false,depth:false,stencil:false,preserveDrawingBuffer:true,powerPreference:'low-power'});
 if(!gl)return null;
 const compile=(type,source)=>{const sh=gl.createShader(type);gl.shaderSource(sh,source);gl.compileShader(sh);if(!gl.getShaderParameter(sh,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(sh));return sh};
 const vs=compile(gl.VERTEX_SHADER,'attribute vec2 pos; varying vec2 uv; void main(){uv=vec2((pos.x+1.0)*0.5,(1.0-pos.y)*0.5);gl_Position=vec4(pos,0.0,1.0);}');
 const fs=compile(gl.FRAGMENT_SHADER,'precision mediump float; varying vec2 uv; uniform sampler2D photo; uniform vec2 crop; uniform vec2 pan; float depth(vec2 p){return 0.28+0.72*smoothstep(0.52,0.95,p.y);} void main(){vec2 p=0.5+(uv-0.5)*crop;vec2 q=p-pan*depth(p);gl_FragColor=texture2D(photo,q);}');
 const program=gl.createProgram();gl.attachShader(program,vs);gl.attachShader(program,fs);gl.linkProgram(program);
 if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program));
 gl.useProgram(program);
 const buf=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,buf);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),gl.STATIC_DRAW);
 const pos=gl.getAttribLocation(program,'pos');gl.enableVertexAttribArray(pos);gl.vertexAttribPointer(pos,2,gl.FLOAT,false,0,0);
 const tex=gl.createTexture();gl.activeTexture(gl.TEXTURE0);gl.bindTexture(gl.TEXTURE_2D,tex);
 gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
 gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
 gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false);gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,image);
 gl.uniform1i(gl.getUniformLocation(program,'photo'),0);
 const cropLoc=gl.getUniformLocation(program,'crop'),panLoc=gl.getUniformLocation(program,'pan');
 surface.addEventListener('webglcontextlost',e=>{e.preventDefault();warp=null;warpMode='canvas-bands'});
 return {surface,render(w,h,cropX,cropY,px,py){
  if(gl.isContextLost())return false;
  if(surface.width!==w||surface.height!==h){surface.width=w;surface.height=h}
  gl.viewport(0,0,w,h);gl.useProgram(program);gl.uniform2f(cropLoc,cropX,cropY);gl.uniform2f(panLoc,px,py);gl.drawArrays(gl.TRIANGLE_STRIP,0,4);return true;
 }};
}
function depthWeight(v){const a=Math.max(0,Math.min(1,(v-.52)/.43));return .28+.72*a*a*(3-2*a)}
function drawContinuous(w,h,bw,bh,px,py){
 const cropX=w/bw,cropY=h/bh,panX=px/bw,panY=py/bh;
 warpSample={cropX,cropY,panX,panY,minX:.5-cropX*.5-Math.abs(panX),maxX:.5+cropX*.5+Math.abs(panX),minY:.5-cropY*.5-Math.abs(panY),maxY:.5+cropY*.5+Math.abs(panY),far:depthWeight(.4),near:depthWeight(.96)};
 if(warp&&warp.render(w,h,cropX,cropY,panX,panY)){ctx.drawImage(warp.surface,0,0);warpMode='webgl-continuous';return}
 // Same monotone mapping on browsers without WebGL. Disjoint destination
 // scan bands cover every pixel once. Use a shared boundary for source Y.
 warpMode='canvas-bands';
 const mapY=y=>{const v=.5+(y/h-.5)*cropY;return v-panY*depthWeight(v)};
 const n=Math.min(h,Math.max(48,Math.ceil(h/8)));
 for(let i=0;i<n;i++){
  const y0=Math.round(i*h/n),y1=Math.round((i+1)*h/n);if(y1<=y0)continue;
  const v=.5+((y0+y1)*.5/h-.5)*cropY;
  const sx=(.5-cropX*.5-panX*depthWeight(v))*data.width;
  const sy=mapY(y0)*data.height,sh=(mapY(y1)-mapY(y0))*data.height;
  ctx.drawImage(orig,sx,sy,cropX*data.width,sh,0,y0,w,y1-y0);
 }
}

function draw(t){
 raf=requestAnimationFrame(draw);if(!ready||document.hidden)return;
 const w=c.width,h=c.height,fit=Math.max(w/data.width,h/data.height),zoom=1.09,bw=data.width*fit*zoom,bh=data.height*fit*zoom;
 if(auto){tx=Math.sin(t*.00058)*.84;ty=Math.sin(t*.00037)*.22}
 const dt=lastTime?Math.max(.001,Math.min(.05,(t-lastTime)/1000)):.016;lastTime=t;
 const ease=1-Math.exp(-dt*9);cx+=(tx-cx)*ease;cy+=(ty-cy)*ease;
 // Pan is bounded by both image overscan and reconstructed seam width.
 const span=Math.max(0,Math.min(w*.027,bw*(18/720),(bw-w)/2-2)),vertical=Math.max(0,Math.min(h*.012,bh*(12/1280),(bh-h)/2-2));
 ctx.fillStyle='#172820';ctx.fillRect(0,0,w,h);
 const bounds=(i)=>[(w-bw)/2+cx*span*factors[i]*strength,(h-bh)/2+cy*vertical*factors[i]*strength,bw,bh];
 if(mode==='original'){ctx.drawImage(orig,(w-bw)/2,(h-bh)/2,bw,bh)}
 else if(mode==='explode'){
  const tw=w*.44,th=Math.min(h*.29,tw*1280/720),left=w*.035,top=h*.16;
  for(let i=0;i<4;i++){
   const x=left+(i%2)*w*.49,y=top+Math.floor(i/2)*(th+30);
   ctx.fillStyle='#30483e';ctx.fillRect(x,y,tw,th);const scale=Math.min(tw/720,th/1280),iw=720*scale,ih=1280*scale;
   ctx.drawImage(imgs[i],x+(tw-iw)/2,y+(th-ih)/2,iw,ih);
   ctx.fillStyle='#fff';ctx.font=Math.max(12,w*.034)+'px system-ui';ctx.fillText(names[i],x,y+th+18);
  }
 }else{
  drawContinuous(w,h,bw,bh,cx*span*strength,cy*vertical*strength);
  if(rodVisible)drawRod(t,dt,w,h);
 }
 frames++;
}
Promise.all([...data.planes,data.original].map(load)).then(a=>{imgs=a.slice(0,4);orig=a[4];try{warp=createWarp(orig)}catch(e){console.warn('WebGL unavailable; using continuous canvas bands',e.message)}ready=true;choose('depth');raf=requestAnimationFrame(draw)}).catch(e=>{$('status').textContent='Не вдалося завантажити текстури';console.error(e)});
window.rosDepthDebug=()=>({ready,mode,auto,frames,planes:imgs.length,counts:data.counts,offsets:factors.map(f=>cx*f*strength),sourceHash:data.sourceHash,rodVisible,rod:rodSample,registeredWater:true,composite:'single-source-continuous-depth',renderer:warpMode,warp:warpSample});
</script></html>"""
