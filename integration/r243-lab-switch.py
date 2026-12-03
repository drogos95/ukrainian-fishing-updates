from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
anchor='</body>'
assert s.count(anchor)==1
script=r"""
<script>
(()=> {
 window.__fishingDirectGPU=false;
 const b=document.createElement('button');
 b.type='button';b.id='r243RendererSwitch';b.setAttribute('aria-label','Перемкнути рендеринг води');
 b.style.cssText='position:fixed;right:8px;top: max(8px,env(safe-area-inset-top));z-index:2147483000;background:#172b22e8;color:white;border:1px solid #729b82;border-radius:8px;padding:6px 9px;font:12px system-ui;touch-action:manipulation';
 let fps=0,n=0,start=0;
 function label(){const state=typeof WaterFX!=='undefined'?WaterFX.r243GPUStatus?.():null;b.textContent=(window.__fishingDirectGPU?(state?.active?'WebGL':state?.failed?'Canvas (збій GPU)':'WebGL (очікування)'):'Canvas 2D')+' · '+fps+' FPS'}
 b.addEventListener('click',e=>{e.stopPropagation();window.__fishingDirectGPU=!window.__fishingDirectGPU;try{WaterFX.invalidate()}catch{}label()});
 document.body.appendChild(b);label();
 function tick(now){if(!start)start=now;n++;if(now-start>=1000){fps=Math.round((n-1)*1000/(now-start));n=1;start=now;label()}requestAnimationFrame(tick)}
 requestAnimationFrame(tick);
})();
</script>
"""
p.write_text(s.replace(anchor,script+anchor))
