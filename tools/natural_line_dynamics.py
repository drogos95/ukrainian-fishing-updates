"""Natural, bounded line curves; keep the projected guides as fixed anchors."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,old[:120]
        s=s.replace(old,new,1)
    edit('Pilot line visibility v2: noticeable lateral bow on near-vertical casts.','Natural line dynamics v3: projected gravity, small signed wind, fixed guide anchors.')
    a=s.index('function starterLineCurve(')
    b=s.index('function starterLineAttr(',a)
    s=s[:a]+r"""function naturalLineOffset(dx,dy,slack,wave,guide=false){
 const len=Math.hypot(dx,dy);
 if(len<2)return [0,0];
 const nx=-dy/len,ny=dx/len,q=clamp(slack,0,1);
 // Project screen-space gravity and a small, alternating wind onto the normal.
 // The offset cannot create loops or reverse the line along its chord.
 const gravity=Math.min(guide?1.5:16,len*(guide?.035:.105));
 const wind=Math.min(guide?.35:3.2,len*(guide?.008:.025))*clamp(wave,-1,1);
 const off=q*(ny*gravity+nx*wind);
 return [nx*off,ny*off];
}
function starterLineCurve(d,slack,wave){
 const nums=d.match(/[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:e[-+]?\d+)?/ig);
 if(!/^\s*M/i.test(d)||!nums||nums.length<4)return d;
 const v=nums.map(Number),a=v.slice(0,2),b=v.slice(-2);
 if(!v.every(Number.isFinite))return d;
 const dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy);
 if(len<2)return d;
 const [ox,oy]=naturalLineOffset(dx,dy,slack,wave);
 const f=n=>n.toFixed(2);
 return 'M '+a.join(' ')+' C '+[f(a[0]+dx/3+ox*.68),f(a[1]+dy/3+oy*.68),f(a[0]+dx*2/3+ox),f(a[1]+dy*2/3+oy)].join(' ')+' '+b.join(' ');
}
function naturalGuidePath(next,slack,wave){
 const p=next.points,f=n=>n.toFixed(2);
 if(!p||p.length<2||!Number.isFinite(slack))return next.d;
 let d='M'+p[0].map(f).join(' ');
 for(let i=1;i<p.length;i++){
  const a=p[i-1],b=p[i],dx=b[0]-a[0],dy=b[1]-a[1];
  const [ox,oy]=naturalLineOffset(dx,dy,slack,wave,true);
  // Tiny spans stay straight. Every other segment has its own fixed ring anchors.
  if(Math.hypot(dx,dy)<5||Math.hypot(ox,oy)<.04)d+=' L'+b.map(f).join(' ');
  else d+=' Q'+[f((a[0]+b[0])/2+ox),f((a[1]+b[1])/2+oy)].join(' ')+' '+b.map(f).join(' ');
 }
 return d;
}
function naturalGuideActive(){
 return !s.spinMode&&!s.feederMode&&s.items.float===0&&!$('app').classList.contains('magnetMode')&&['wait','bite','fight'].includes(phase);
}
""" +s[b:]
    edit("setChangedAttr(guidePath,'d',next.d);","setChangedAttr(guidePath,'d',naturalGuideActive()?naturalGuidePath(next,starterLineMotion.cast===castAt&&starterLineMotion.last!==null?starterLineMotion.slack:(phase==='wait'?.92:phase==='bite'?.22:.12),Math.sin(performance.now()/460)):next.d);")
    return s
