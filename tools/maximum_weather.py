"""Stronger maximum weather with photograph-reviewed sky boundaries."""
from ros_night_masks import source_value

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('weather maximum anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    # Keep the three proven rain planes and individual trajectories. Extra
    # particles are deterministic and unique; retain the first original set.
    edit('length:p.count},(_,i)=>','length:p.count*2},(_,i)=>')
    edit('const id=i+j*131;return {x:','const id=i<p.count?i+j*131:1000+i+j*131;return {x:')
    edit('count=Math.max(1,Math.round(p.count*budget*rainLevel));',
         'count=Math.max(1,Math.round(p.count*budget*rainLevel*(1+weatherHeavy(rainLevel))));')
    # At full strength, double the rounded baseline count exactly.
    edit('count=Math.max(1,Math.round(p.count*budget*rainLevel*(1+weatherHeavy(rainLevel))));',
         'count=Math.max(1,Math.round(p.count*budget*rainLevel)+Math.round(Math.round(p.count*budget*rainLevel)*weatherHeavy(rainLevel)));')
    # Shared helper must live outside the WaterFX closure: applyWeather is
    # global, while rainDraw and natureDraw are inside that closure.
    edit('function applyWeather(){',r"""function weatherHeavy(level){
 const q=Math.max(0,Math.min(1,(level-.55)/.44));return q*q*(3-2*q);
}
function applyWeather(){""")
    # Wider depth fog at high intensity, preserve existing low-intensity CSS.
    edit("setChangedStyle($('weatherFog'),'opacity',w.fog*(.84-night*.53));",
         "const dense=weatherHeavy(w.fog||0);const fog=$('weatherFog');setChangedStyle(fog,'opacity',w.fog*(.84-night*.53+dense*(.16+night*.25)));if(fog.style.getPropertyValue('--dense-fog')!==String(dense))fog.style.setProperty('--dense-fog',String(dense));")
    edit('#weatherFog{background:radial-gradient(ellipse at 38% 47%,#c8d5d435,transparent 59%),linear-gradient(180deg,transparent 13%,#c8d5d468 36%,#cedcda46 52%,transparent 88%);background-size:175% 100%,130% 100%;',
         '#weatherFog{--dense-fog:0;background:linear-gradient(180deg,rgba(211,222,224,calc(var(--dense-fog)*.33)) 0%,rgba(209,222,224,calc(var(--dense-fog)*.80)) 30%,rgba(205,219,221,calc(var(--dense-fog)*.64)) 49%,rgba(199,215,217,calc(var(--dense-fog)*.22)) 72%,transparent 94%),radial-gradient(ellipse at 38% 47%,#c8d5d435,transparent 59%),linear-gradient(180deg,transparent 13%,#c8d5d468 36%,#cedcda46 52%,transparent 88%);background-size:100% 100%,175% 100%,130% 100%;')
    edit('#app.blueNightWeather #weatherFog{background:linear-gradient(180deg,transparent 14%,rgba(77,107,139,.20) 39%,rgba(40,71,103,.25) 67%,rgba(13,35,58,.06))!important}',
         '#app.blueNightWeather #weatherFog{background:linear-gradient(180deg,rgba(113,143,170,calc(var(--dense-fog)*.30)),rgba(111,141,168,calc(var(--dense-fog)*.67)) 35%,rgba(95,125,155,calc(var(--dense-fog)*.48)) 56%,transparent 92%),linear-gradient(180deg,transparent 14%,rgba(77,107,139,.20) 39%,rgba(40,71,103,.25) 67%,rgba(13,35,58,.06))!important}')
    # Conservative sky horizon traced from the 20 original portrait photos.
    # Interpolation is in ORIGINAL image coordinates before cover cropping.
    edit('function natureLayout(){',r"""const skyHorizon=[
 [.19,.145,.16,.15,.11,0], [.26,.32,.35,.355,.355,.355],
 [.30,.36,.38,.37,.35,.35], [.04,.12,.105,.13,.15,.17],
 [.30,.318,.33,.333,.333,.333], [.10,.15,.20,.18,.17,.14],
 [0,.05,.15,.13,.04,0], [0,.04,.045,.05,.02,0],
 [.25,.26,.29,.34,.36,.36], [.256,.256,.256,.256,.256,.256],
 [.255,.255,.255,.255,.255,.255], [.20,.35,.35,.34,.29,.28],
 [.345,.37,.39,.39,.37,.36], [.04,.08,.12,.12,.08,0],
 [.06,.10,.14,.17,.19,.13], [.035,.12,.15,.145,.13,.12],
 [0,0,0,0,0,0], [.33,.34,.344,.344,.344,.344],
 [.11,.22,.26,.27,.27,.27], [.335,.335,.335,.335,.335,.335]
];
function natureLayout(){""")
    a=s.index(' // Only top-connected pale or blue sky')
    b=s.index(' skyCtx.putImageData(out,0,0);',a)
    s=s[:a]+r""" // The horizon and colour gate together prevent ocean, pale rock,
 // foliage and buildings below the skyline entering the cloud texture.
 const profile=skyHorizon[s.loc]||[];
 const limit=b;
 for(let y=0;y<b;y++)for(let x=0;x<a;x++){
  const u=(x+(dw-a)/2)/dw,v=(y+(dh-b)/2)/dh;
  const xx=Math.max(0,Math.min(4.999,u*5)),i=Math.floor(xx),q=xx-i;
  if(v>=(profile[i]||0)*(1-q)+(profile[i+1]||0)*q)continue;
  const p=y*a+x,j=p*4,r=rgb[j],g=rgb[j+1],bl=rgb[j+2],mx=Math.max(r,g,bl),mn=Math.min(r,g,bl);
  if(wetAt((x+.5)*W/a,(y+.5)*H/b))continue;
  // Blue sky, neutral clouds and the pale warm sky of Ros. No green leaves.
  if((bl>r+10&&bl>=g*.97&&g>57)||(mn>117&&mx-mn<38)||(s.loc===0&&r>155&&g>134&&bl>108&&r-g<48&&g-bl<38))eligible[p]=1;
 }
 let head=0,tail=0;
 const push=p=>{if(p>=0&&p<n&&eligible[p]&&!seen[p]){seen[p]=1;queue[tail++]=p}};
 for(let x=0;x<a;x++)push(x);
 // Cropped branches can disconnect genuine sky from the top edge.
 for(let y=0;y<b;y++){push(y*a);push(y*a+a-1)}
 while(head<tail){const p=queue[head++],x=p%a;if(x>0)push(p-1);if(x<a-1)push(p+1);push(p-a);push(p+a)}
 const out=skyCtx.createImageData(a,b);
 for(let y=0;y<b;y++)for(let x=0;x<a;x++){
  const p=y*a+x;if(!seen[p])continue;
  const core=(x===0||seen[p-1])&&(x===a-1||seen[p+1])&&(y===0||seen[p-a])&&(y===b-1||seen[p+a]);
  out.data[p*4]=out.data[p*4+1]=out.data[p*4+2]=255;
  out.data[p*4+3]=core?255:150;natureSky++;
 }
"""+s[b:]
    edit('natureCloudLevel+=((weather.cloud||0)*.80+(weather.rain||0)*.96-natureCloudLevel)*blend;',
         'natureCloudLevel+=(Math.min(1,(weather.cloud||0)*(.80+.20*weatherHeavy(weather.cloud||0))+(weather.rain||0)*.96)-natureCloudLevel)*blend;')
    edit('  const span=a*1.8,drift=time*a*.008*(natureReduced?.25:1);',
         r"""  const heavy=weatherHeavy(cloud);
  // At maximum, a continuous overcast base covers all eligible sky.
  // The moving banks above it supply texture without uncovered blue gaps.
  if(heavy>0){
   const over=nc.createLinearGradient(0,0,0,b*.47);
   over.addColorStop(0,'rgba('+Math.round(128-dark*89)+','+Math.round(143-dark*95)+','+Math.round(157-dark*99)+','+heavy+')');
   over.addColorStop(1,'rgba('+Math.round(185-dark*134)+','+Math.round(194-dark*135)+','+Math.round(201-dark*134)+','+heavy+')');
   nc.fillStyle=over;nc.fillRect(0,0,a,b);
  }
  const span=a*1.8,drift=time*a*.008*(natureReduced?.25:1);""")
    edit('for(let i=0;i<5;i++){\n   const x=((weatherHash(i*97', 'for(let i=0;i<5+Math.round(heavy*4);i++){\n   const x=((weatherHash(i*97')
    edit('rx=a*(.26+.16*weatherHash(i*83+11)),ry=b*(.045+.035*weatherHash(i*31+7));',
         'rx=a*(.26+.16*weatherHash(i*83+11))*(1+.48*heavy),ry=b*(.045+.035*weatherHash(i*31+7))*(1+.9*heavy);')
    edit("cloud*.19*(1-dark*.76)","cloud*(.19+.30*heavy)*(1-dark*.76)")
    edit("cloud*.12*(1-dark*.65)","cloud*(.12+.18*heavy)*(1-dark*.65)")
    edit("fog.style.backgroundPosition=p.toFixed(1)+'% 50%, '+(100-p).toFixed(1)+'% 50%';",
         "fog.style.backgroundPosition='50% 50%, '+p.toFixed(1)+'% 50%, '+(100-p).toFixed(1)+'% 50%';")
    edit("else fog.style.backgroundPosition='50% 50%,50% 50%';","else fog.style.backgroundPosition='50% 50%,50% 50%,50% 50%';")
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('MAX_WEATHER_ORIGINALS_UNCHANGED',before)
    return s
