from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
a='</body>'
assert s.count(a)==1
hud="""<script>
(()=>{const el=document.createElement('div');el.id='labFpsCounter';el.setAttribute('aria-hidden','true');el.style.cssText='position:fixed;top:calc(env(safe-area-inset-top,0px) + 5px);right:6px;z-index:2147483647;pointer-events:none;color:#fff;background:rgba(0,0,0,.62);border-radius:5px;padding:3px 6px;font:600 11px/1.3 monospace;font-variant-numeric:tabular-nums';el.textContent='FPS —';document.body.appendChild(el);let start=0,n=0;function sample(now){if(document.hidden){start=0;n=0;requestAnimationFrame(sample);return}if(!start){start=now;n=0}else{n++;const elapsed=now-start;if(elapsed>=1000){el.textContent='FPS '+Math.round(n*1000/elapsed);start=now;n=0}}requestAnimationFrame(sample)}document.addEventListener('visibilitychange',()=>{start=0;n=0;el.textContent='FPS —'});requestAnimationFrame(sample)})();
</script>
"""
s=s.replace(a,hud+a,1);p.write_text(s)
