"""Mobile feedback: bounded free bait, perspective, cast margin and line geometry."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1, ('Mobile feedback anchor',old[:120],s.count(old))
        s=s.replace(old,new,1)
    edit("s.bait['Хробак']=(s.bait['Хробак']||0)+5;achAdd('worms',5);notice='Накопано хробаків: +5 шт. · у запасі '+s.bait['Хробак'];save();render()",
         "const stock=s.bait['Хробак']||0,dug=Math.max(0,Math.min(5,50-stock));if(!dug){notice='Запас хробаків: '+stock+' шт. · ліміт накопування 50';render();return}s.bait['Хробак']=stock+dug;achAdd('worms',dug);notice='Накопано хробаків: +'+dug+' шт. · у запасі '+s.bait['Хробак']+' / 50';save();render()")
    edit('Накопати хробаків: 5 штук', 'Накопати до 5 хробаків, ліміт запасу 50')
    edit('<span class="meterIcon" aria-hidden="true">↗</span>',
         '<svg class="meterIcon" id="lineTensionIcon" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 20 20 4M4 14v6h6M14 4h6v6"/><path d="m9 12 3 3m0-6 3 3"/></svg>')
    edit('scale=clamp(.91-(distance-2)*.0065,.65,.91)',
         'scale=clamp(1.16/(1+Math.max(0,distance-2)*.023),.65,1.12)')
    # A margin within the same water band, not a fixed screen coordinate.
    edit('function drawCal(){', """// Mobile feedback v1: reserve the far portion of each water band in float mode.
function floatCastAllowed(nx,ny){
 if(!waterAt(nx,ny))return false;
 const step=.0125;let far=ny,near=ny;
 while(far-step>=.05&&waterAt(nx,far-step))far-=step;
 while(near+step<=.95&&waterAt(nx,near+step))near+=step;
 return ny+1e-6>=far+Math.min(.14,(near-far)*.24);
}
function drawCal(){""")
    edit('if(!waterAt(nx,ny))return;x=nx;y=ny;if(pending)',
         "if(!waterAt(nx,ny))return;if(!pending&&!magnetMode&&waterMode===null&&!spinning()&&!feeder()&&!floatCastAllowed(nx,ny)){notice='Закинь трохи ближче до берега.';render();return}x=nx;y=ny;if(pending)")
    # The spool-to-roller segment is already explicit. Keep the roller-to-first-guide
    # span on its direct chord instead of a curved tangent that may sweep away from it.
    edit('const a=p[i],b=p[i+1],v=delta(a,b),l=len(v),u=dirs[i],n=[-u[1],u[0]];',
         """const a=p[i],b=p[i+1],v=delta(a,b),l=len(v),u=dirs[i],n=[-u[1],u[0]];
   if(i===0){
    const at=t=>fmt(add2(a,mul2(v,t)));
    d+=' C'+at(1/6)+' '+at(1/3)+' '+at(.5)+' C'+at(2/3)+' '+at(5/6)+' '+fmt(b);
    continue;
   }""")
    return s
