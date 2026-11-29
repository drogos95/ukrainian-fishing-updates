"""Starter float optical volume and bounded, visual-only line dynamics."""
import re

def patch(s):
    body='<path d="${p.body}" fill="${b}" stroke="#283a31" stroke-width=".55"/>'
    assert s.count(body)==1
    s=s.replace(body,body+''' ${i===0?`<g class="starterFloatVolume"><path d="M0 -10 Q-2.2 -4 -1.45 3 L0 6 Q-.65 1 -.45 -4Z" fill="#fff" opacity=".34"/><path d="M0 -10 Q2.2 -4 1.45 3 L0 6 Q.75 0 .45 -4Z" fill="#18251e" opacity=".30"/><path d="M-.45 -20 V-13" stroke="#fff" stroke-width=".5" stroke-linecap="round" opacity=".85"/></g>`:''}''',1)
    anchor='function updateFloatRig(now){'
    assert s.count(anchor)==1
    a=s.index(anchor); b=s.index('function gearThumb(',a)
    part=s[a:b]
    part,n=re.subn(r"setChangedAttr\(thread\s*,", "starterLineAttr(now,thread,",part)
    assert n>=1,'Water-line update not found'
    js=r"""
// Visual only: one bounded damped slack value, no extra render loop or mesh.
const starterLineMotion={cast:null,last:null,slack:0};
function starterLineCurve(d,slack,wave){
 const nums=d.match(/[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:e[-+]?\d+)?/ig);
 if(!/^\s*M/i.test(d)||!nums||nums.length<4)return d;
 const v=nums.map(Number),a=v.slice(0,2),b=v.slice(-2);
 if(!v.every(Number.isFinite))return d;
 const dx=b[0]-a[0],dy=b[1]-a[1],length=Math.hypot(dx,dy);
 if(length<2)return d;
 const sag=Math.min(9,length*.035)*Math.max(0,Math.min(1,slack));
 const sway=Math.min(1.2,length*.008)*wave*slack;
 const f=n=>n.toFixed(2);
 return 'M '+a.join(' ')+' C '+[f(a[0]+dx/3+sway),f(a[1]+dy/3+sag),f(a[0]+dx*2/3-sway*.35),f(a[1]+dy*2/3+sag)].join(' ')+' '+b.join(' ');
}
function starterLineAttr(now,el,key,d){
 const m=starterLineMotion;
 if(key!=='d'){setChangedAttr(el,key,d);return}
 const active=!s.spinMode&&!s.feederMode&&s.items.rod===0&&s.items.reel===0&&s.items.float===0&&!$('app').classList.contains('magnetMode')&&['wait','bite','fight'].includes(phase);
 if(!active||typeof d!=='string'||!Number.isFinite(now)){m.cast=null;m.last=null;setChangedAttr(el,key,d);return}
 const target=phase==='fight'?(hold?.07:.20):phase==='bite'?.27:.84;
 if(m.cast!==castAt||m.last===null||now<m.last){m.cast=castAt;m.slack=target;m.last=now}
 const dt=Math.max(0,Math.min(50,now-m.last));m.last=now;
 m.slack+=(target-m.slack)*(1-Math.exp(-dt/145));
 setChangedAttr(el,key,starterLineCurve(d,m.slack,Math.sin(now/460)));
}
"""
    return s[:a]+js+part+s[b:]
