"""Build standalone all-location 2.5D laboratory from approved v15 and game HTML.
Usage: python build_all_locations_lab.py game.html Ros-3D-rods-v15.html output.html
No writes to the live game. Existing photographs and original v15 rig retained.
"""
import sys,json,re,hashlib
from pathlib import Path

def build(game,html):
    def value(key):
        return json.JSONDecoder().raw_decode(game[game.index(key+'=')+len(key)+1:])[0]
    photos=value('embeddedPhotoPack'); masks=value('reviewedWaterAnimationMasks'); visual=value('waterVisualMasks'); meta=value('spotMeta'); groups=value('waterNames')
    names=re.findall(r"\{n:'([^']+)'",game[game.index('const locs='):game.index('const rosIds=')]); assert len(names)==8
    names += [groups[meta[str(i)]['parent']]+' · '+meta[str(i)]['name'] for i in range(8,20)]
    scenes=[]
    for i,name in enumerate(names):
        p=photos['l'+str(i)]; m=masks.get(str(i)) or visual.get(str(i)); assert m and m['include'],i
        far=min(y for poly in m['include'] for x,y in poly)
        near=max(y for poly in m['include'] for x,y in poly)
        lo=max(.36,min(.69,far+.22));hi=max(lo+.23,min(.98,near+.04))
        scenes.append(dict(name=name,original=p['src'] if i else None,width=p['w'],height=p['h'],mask=m,far=far,lo=lo,hi=hi,sourceHash=hashlib.sha256(p['src'].encode()).hexdigest()))
    def rep(a,b):
        nonlocal html
        assert html.count(a)==1,(a[:90],html.count(a));html=html.replace(a,b,1)
    rep('const data=', 'const rosData=')
    rep('const $=id=>', 'let data=rosData,locationIndex=0,depthLo=.52,depthHi=.95;\nconst scenePack='+json.dumps(scenes,ensure_ascii=False,separators=(',',':'))+';\nconst $=id=>')
    rep('<title>Рось · 2.5D лабораторія</title>','<title>Українська риболовля · 2.5D лабораторія</title>')
    rep('<main><canvas id="view">','<main><select id="locationSelect" aria-label="Локація" style="position:absolute;top:12px;left:12px;max-width:65%;z-index:10;padding:8px;color:white;background:#203c32;border:1px solid #78978a;border-radius:8px;font:14px system-ui"></select><canvas id="view">')
    rep('<b>Рось · 3D-снасті · фізика v9</b>','<b id="locationTitle">Лабораторія · 3D-снасті v15</b>')
    rep('header{max-width:calc(100% - 24px)}','header{max-width:calc(100% - 24px);top:54px}')
    rep('smoothstep(0.52,0.95,p.y)','smoothstep('+"'+depthLo.toFixed(5)+'"+','+"'+depthHi.toFixed(5)+'"+',p.y)')
    rep('(v-.52)/.43','(v-depthLo)/(depthHi-depthLo)')
    rep('return {surface,render(w,h,cropX,cropY,px,py){','return {surface,dispose(){gl.deleteTexture(tex);gl.deleteBuffer(buf);gl.deleteProgram(program);gl.deleteShader(vs);gl.deleteShader(fs)},render(w,h,cropX,cropY,px,py){')
    rep('warp=null;warpMode=\'canvas-bands\'});','if(warp?.surface===surface){warp=null;warpMode=\'canvas-bands\'}});')
    rep('y<.44||y>.86','y<Math.max(.34,PHY.horizon+.065)||y>.90')
    rep('function startAction(name){if(action', 'function startAction(name){if(!ready)return;if(action')
    start=html.index('Promise.all([...data.planes,data.original].map(load))'); end=html.index('window.rosDepthDebug=',start)
    html=html[:start]+r'''
const selector=$('locationSelect');scenePack.forEach((p,i)=>selector.add(new Option(p.name,i)));
let sceneRequest=0,maskSource='ros-original';
function makeMask(p){const m=document.createElement('canvas');m.width=p.width;m.height=p.height;const g=m.getContext('2d');const polygon=(poly)=>{g.beginPath();poly.forEach(([x,y],i)=>i?g.lineTo(x*m.width,y*m.height):g.moveTo(x*m.width,y*m.height));g.closePath();g.fill()};g.fillStyle='white';p.mask.include.forEach(polygon);g.globalCompositeOperation='destination-out';p.mask.exclude.forEach(polygon);return g.getImageData(0,0,m.width,m.height).data}
function setDefaultTarget(){const w=c.width,h=c.height,f=Math.max(w/data.width,h/data.height)*1.09,cx0=w/(data.width*f),cy0=h/(data.height*f);let best=null,score=Infinity;for(let y=.36;y<.88;y+=.025)for(let x=.12;x<.89;x+=.025){const px=.5+(x-.5)*cx0,py=.5+(y-.5)*cy0;if(y<PHY.horizon+.075)continue;if(waterMaskPixels[(Math.floor(py*data.height)*data.width+Math.floor(px*data.width))*4+3]<128)continue;const d=(x-.46)**2+(y-(PHY.horizon+.25))**2;if(d<score){score=d;best={x,y}}}if(best)castTarget=best;return !!best}
async function selectLocation(i){const ticket=++sceneRequest;ready=false;action='idle';$('cast').disabled=true;$('hook').disabled=true;$('wind').disabled=true;$('status').textContent='Завантаження локації…';const p=scenePack[i];try{const loaded=await Promise.all((i===0?[...rosData.planes,rosData.original]:[p.original]).map(load));if(ticket!==sceneRequest)return;warp?.dispose?.();warp=null;locationIndex=i;data=i===0?rosData:{...p,counts:[],planes:[]};orig=loaded.at(-1);imgs=i===0?loaded.slice(0,4):[];depthLo=i===0?.52:p.lo;depthHi=i===0?.95:p.hi;maskSource=i===0?'ros-original':'game-polygon';if(i===0){const m=document.createElement('canvas');m.width=data.width;m.height=data.height;const g=m.getContext('2d');g.drawImage(imgs[2],0,0);waterMaskPixels=g.getImageData(0,0,data.width,data.height).data}else waterMaskPixels=makeMask(p);tx=ty=cx=cy=0;warpSample=null;const f=Math.max(c.width/data.width,c.height/data.height)*1.09,cy0=c.height/(data.height*f);PHY.horizon=i===0?.30:Math.max(.10,Math.min(.58,.5+(p.far-.5)/cy0));castTarget={x:.43,y:.57};if(i!==0&&!setDefaultTarget())throw Error('No visible water target');try{warp=createWarp(orig)}catch(e){console.warn('Canvas fallback',e.message)}$('explode').hidden=i!==0;$('locationTitle').textContent=p.name+' · v15';choose('depth');restartTrial();ready=true;lastTime=0;}catch(e){$('status').textContent='Не вдалося відкрити локацію';console.error(e)}}
selector.onchange=()=>selectLocation(+selector.value);$('hideUI').click();selectLocation(0);raf=requestAnimationFrame(draw);
window.allLocationDebug=()=>({location:locationIndex,name:scenePack[locationIndex].name,ready,maskSource,profile:[depthLo,depthHi],target:castTarget,horizon:PHY.horizon,photo:orig?.naturalWidth,waterTargetValid:!!waterMaskPixels,renderer:warpMode});
''' +html[end:]
    return html
if __name__=='__main__':
    game,prototype,output=map(Path,sys.argv[1:]);output.write_text(build(game.read_text(),prototype.read_text()),encoding='utf-8')
