"""Ros 2.5D prototype using original photo, reviewed sky and water geometry.

Bake four separately textured planes, with color extension behind occluders.
No game saves, gameplay or approved scene images are modified.
"""
import base64,io,json,hashlib
from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np
import cv2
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
    planes=[]
    for i,m in enumerate(masks):
        # Nearest known texture behind each cutout. Extend only under closer
        # layers; never smear the exposed texture or paint over farther planes.
        _,labels=cv2.distanceTransformWithLabels((~m).astype(np.uint8),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
        lut=np.zeros((int(labels.max())+1,3),dtype=np.uint8)
        lut[labels[m]]=rgb[m]
        color=lut[labels]
        if i==0:
            # Fully opaque sky backing avoids holes even with camera motion.
            alpha=np.full((h,w),255,np.uint8)
        else:
            dilation=cv2.dilate(m.astype(np.uint8),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(81,81)))>0
            closer=np.logical_or.reduce(masks[i+1:]) if i<3 else np.zeros_like(m)
            extension=dilation&closer
            alpha=np.where(m|extension,255,0).astype(np.uint8)
        color[m]=rgb[m]
        planes.append(uri(np.dstack((color,alpha))))
    # At neutral camera every source pixel must match its foremost plane.
    # Source and all approved geometry stay byte-identical.
    return {'planes':planes,'original':pack['l0']['src'],'counts':counts,
        'sourceHash':hashlib.sha256(raw).hexdigest(),'width':w,'height':h,
        'waterMask':uri(np.dstack((np.full_like(rgb,255),np.where(water,255,0).astype(np.uint8))))}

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
<main><canvas id="view"></canvas><header><b>Рось · просторовий прототип</b><small id="status">Завантаження чотирьох планів…</small></header><footer>
<div class="controls"><button id="original">Фото</button><button id="depth" aria-pressed="true">2.5D</button><button id="explode">Шари</button><button id="auto" aria-pressed="true">Рух</button><button id="reset">Центр</button></div>
<label>Глибина <input id="strength" type="range" min="0" max="100" value="75"></label>
<div id="note">Проведи пальцем по сцені. Небо, дальній берег, вода та передній план рухаються незалежно. Це окремий графічний тест, не режим риболовлі.</div>
</footer></main>
<script>
'use strict';
const data=__DATA__,c=document.getElementById('view'),ctx=c.getContext('2d',{alpha:false});
const $=id=>document.getElementById(id),load=src=>new Promise((ok,no)=>{const i=new Image();i.onload=()=>ok(i);i.onerror=no;i.src=src});
const reduced=matchMedia('(prefers-reduced-motion: reduce)').matches;
let mode='depth',auto=!reduced,drag=false,tx=0,ty=0,cx=0,cy=0,dx=0,dy=0,strength=.75,ready=false,frames=0,raf=0;
const factors=[.04,.25,.52,1],names=['Небо','Дальній берег','Водойма','Передній план'];
let imgs=[],orig,water;
function resize(){const r=c.getBoundingClientRect(),d=Math.min(devicePixelRatio||1,1.75);c.width=Math.max(1,Math.round(r.width*d));c.height=Math.max(1,Math.round(r.height*d))}
new ResizeObserver(resize).observe(c);resize();
function choose(m){mode=m;for(const id of ['original','depth','explode'])$(id).setAttribute('aria-pressed',String(id===m));$('status').textContent=m==='original'?'Вихідна фотографія':m==='explode'?'Чотири незалежні текстуровані площини':'4 просторові плани · перетягни камеру'}
for(const id of ['original','depth','explode'])$(id).onclick=()=>choose(id);
$('auto').setAttribute('aria-pressed',String(auto));$('auto').onclick=()=>{auto=!auto;$('auto').setAttribute('aria-pressed',String(auto));if(!auto){tx=ty=0}};
$('reset').onclick=()=>{tx=ty=cx=cy=0;auto=false;$('auto').setAttribute('aria-pressed','false')};
$('strength').oninput=e=>strength=Number(e.target.value)/100;
c.addEventListener('pointerdown',e=>{drag=true;c.setPointerCapture(e.pointerId);dx=e.clientX;dy=e.clientY;auto=false;$('auto').setAttribute('aria-pressed','false')});
c.addEventListener('pointermove',e=>{if(!drag)return;tx=Math.max(-1,Math.min(1,tx+(e.clientX-dx)/Math.max(120,c.clientWidth*.45)));ty=Math.max(-1,Math.min(1,ty+(e.clientY-dy)/Math.max(120,c.clientHeight*.4)));dx=e.clientX;dy=e.clientY});
for(const event of ['pointerup','pointercancel','lostpointercapture'])c.addEventListener(event,()=>drag=false);
function draw(t){
 raf=requestAnimationFrame(draw);if(!ready||document.hidden)return;
 const w=c.width,h=c.height,fit=Math.max(w/data.width,h/data.height),zoom=1.065,bw=data.width*fit*zoom,bh=data.height*fit*zoom;
 if(auto){tx=Math.sin(t*.00058)*.84;ty=Math.sin(t*.00037)*.22}
 cx+=(tx-cx)*.10;cy+=(ty-cy)*.10;
 const span=Math.min(w*.040,bw*(32/720)),vertical=Math.min(h*.018,bh*(22/1280));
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
  for(let i=0;i<4;i++)ctx.drawImage(imgs[i],...bounds(i));
 }
 frames++;
}
Promise.all([...data.planes,data.original,data.waterMask].map(load)).then(a=>{imgs=a.slice(0,4);orig=a[4];water=a[5];ready=true;choose('depth');raf=requestAnimationFrame(draw)}).catch(e=>{$('status').textContent='Не вдалося завантажити текстури';console.error(e)});
window.rosDepthDebug=()=>({ready,mode,auto,frames,planes:imgs.length,counts:data.counts,offsets:factors.map(f=>cx*f*strength),sourceHash:data.sourceHash});
</script></html>"""
