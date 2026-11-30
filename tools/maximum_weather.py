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
    edit('length:p.count},(_,i)=>','length:p.count*9},(_,i)=>')
    edit('const id=i+j*131;return {x:','const id=i<p.count?i+j*131:i<p.count*3?1000+i+j*131:10000+i+j*1000;return {x:')
    edit('count=Math.max(1,Math.round(p.count*budget*rainLevel));',
         'count=Math.max(1,Math.round(p.count*budget*rainLevel*(1+weatherHeavy(rainLevel))));')
    # At full strength, add 50% to the exact integer count of r137.
    # Keep the lower-intensity ramp and the original drop trajectories.
    edit('count=Math.max(1,Math.round(p.count*budget*rainLevel*(1+weatherHeavy(rainLevel))));',
         'baseCount=Math.round(p.count*budget*rainLevel),heavyRain=weatherHeavy(rainLevel),oldFull=Math.round(2.6*baseCount),count=Math.max(1,baseCount+Math.round((Math.round(1.5*Math.round(1.4*Math.round(oldFull*1.5)))-baseCount)*heavyRain));')
    # Shared helper must live outside the WaterFX closure: applyWeather is
    # global, while rainDraw and natureDraw are inside that closure.
    edit('function applyWeather(){',r"""function weatherHeavy(level){
 const q=Math.max(0,Math.min(1,(level-.55)/.44));return q*q*(3-2*q);
}
function overcastShade(level,night){
 const q=Math.max(0,Math.min(1,level||0));
 const eased=q*q*(3-2*q);
 return .43*eased*(1-.68*Math.max(0,Math.min(1,night||0)));
}
function applyWeather(){""")
    # Neutral ambient lighting, separate from the sky texture and masks.
    # Insert before the existing rain/fog and tackle/HUD layers.
    edit('<div id="weatherCloud" aria-hidden="true"></div>',
         '<div id="overcastAmbient" aria-hidden="true"></div><div id="weatherCloud" aria-hidden="true"></div>')
    edit('#weatherCloud,#weatherFog,#weatherRain{',
         '#overcastAmbient{position:absolute;inset:0;pointer-events:none;z-index:0;background:#343d46;opacity:0;transition:opacity 2.4s ease-in-out}#weatherCloud,#weatherFog,#weatherRain{')
    edit("setChangedStyle($('weatherCloud'),'opacity',w.cloud*.66+w.rain*.90);",
         "setChangedStyle($('overcastAmbient'),'opacity',overcastShade(w.cloud,night).toFixed(4));setChangedStyle($('weatherCloud'),'opacity',w.cloud*.66+w.rain*.90);")
    # Wider depth fog at high intensity, preserve existing low-intensity CSS.
    # r131 fog is visually approved; keep these exact expressions and styles.
    edit("setChangedStyle($('weatherFog'),'opacity',w.fog*(.84-night*.53));",
         "const dense=weatherHeavy(w.fog||0);const fog=$('weatherFog');setChangedStyle(fog,'opacity',w.fog*(.84-night*.53+dense*(.16+night*.25)));if(fog.style.getPropertyValue('--dense-fog')!==String(dense))fog.style.setProperty('--dense-fog',String(dense));")
    edit('#weatherFog{background:radial-gradient(ellipse at 38% 47%,#c8d5d435,transparent 59%),linear-gradient(180deg,transparent 13%,#c8d5d468 36%,#cedcda46 52%,transparent 88%);background-size:175% 100%,130% 100%;',
         '#weatherFog{--dense-fog:0;background:linear-gradient(180deg,rgba(211,222,224,calc(var(--dense-fog)*1)) 0%,rgba(209,222,224,calc(var(--dense-fog)*1)) 36%,rgba(205,219,221,calc(var(--dense-fog)*.64)) 49%,rgba(199,215,217,calc(var(--dense-fog)*.22)) 72%,transparent 94%),radial-gradient(ellipse at 38% 47%,#c8d5d435,transparent 59%),linear-gradient(180deg,transparent 13%,#c8d5d468 36%,#cedcda46 52%,transparent 88%);background-size:100% 100%,175% 100%,130% 100%;')
    edit('#app.blueNightWeather #weatherFog{background:linear-gradient(180deg,transparent 14%,rgba(77,107,139,.20) 39%,rgba(40,71,103,.25) 67%,rgba(13,35,58,.06))!important}',
         '#app.blueNightWeather #weatherFog{background:linear-gradient(180deg,rgba(113,143,170,calc(var(--dense-fog)*1)),rgba(111,141,168,calc(var(--dense-fog)*1)) 36%,rgba(95,125,155,calc(var(--dense-fog)*.48)) 56%,transparent 92%),linear-gradient(180deg,transparent 14%,rgba(77,107,139,.20) 39%,rgba(40,71,103,.25) 67%,rgba(13,35,58,.06))!important}')
    # Conservative sky horizon traced from the 20 original portrait photos.
    # Interpolation is in ORIGINAL image coordinates before cover cropping.
    edit('function natureLayout(){',r"""const skyHorizon=[[0.205,0.205,0.19,0.17,0.18,0.19,0.19,0.18,0.16,0.13,0.1],[0.275,0.31,0.33,0.345,0.354,0.358,0.36,0.36,0.36,0.36,0.36],[0.38,0.39,0.39,0.39,0.39,0.39,0.39,0.38,0.37,0.36,0.36],[0.12,0.13,0.14,0.13,0.13,0.15,0.16,0.17,0.17,0.17,0.17],[0.305,0.32,0.33,0.335,0.335,0.335,0.335,0.335,0.335,0.335,0.335],[0.24,0.24,0.24,0.24,0.24,0.24,0.24,0.24,0.24,0.24,0.24],[0.21,0.21,0.21,0.21,0.21,0.21,0.21,0.21,0.21,0.21,0.21],[0.22,0.22,0.22,0.22,0.22,0.22,0.22,0.22,0.22,0.22,0.22],[0.37,0.37,0.37,0.37,0.37,0.37,0.37,0.37,0.37,0.37,0.37],[0.26,0.26,0.26,0.26,0.26,0.26,0.26,0.26,0.26,0.26,0.26],[0.26,0.26,0.26,0.26,0.26,0.26,0.26,0.26,0.26,0.26,0.26],[0.39,0.39,0.39,0.39,0.39,0.39,0.38,0.37,0.34,0.34,0.34],[0.35,0.36,0.38,0.39,0.395,0.395,0.395,0.39,0.38,0.375,0.37],[0.31,0.31,0.31,0.31,0.31,0.31,0.31,0.31,0.31,0.31,0.31],[0.065,0.09,0.125,0.15,0.17,0.185,0.2,0.21,0.21,0.2,0.16],[0.21,0.21,0.21,0.2,0.19,0.18,0.18,0.17,0.16,0.15,0.15],[0,0,0,0,0,0,0,0,0,0,0],[0.334,0.345,0.347,0.347,0.347,0.347,0.347,0.347,0.347,0.347,0.347],[0.135,0.18,0.21,0.25,0.27,0.278,0.278,0.278,0.278,0.278,0.278],[0.338,0.338,0.338,0.338,0.338,0.338,0.338,0.338,0.338,0.338,0.338]];
const skySolid=[[0.185,0.17,0.155,0.118,0.125,0.135,0.14,0.12,0.09,0.04,0],[0,0,0,0,0,0,0.08,0.32,0.35,0.353,0.353],[0,0,0,0,0,0.03,0.15,0.34,0.35,0.35,0.34],[0,0,0,0.07,0.075,0.085,0.1,0.105,0.115,0.12,0.12],[0.295,0.31,0.323,0.331,0.332,0.332,0.332,0.332,0.332,0.332,0.332],[0,0,0,0,0,0,0,0,0,0,0],[0,0,0,0,0.025,0.045,0.07,0.035,0,0,0],[0,0,0,0,0,0,0,0,0,0,0],[0.09,0.105,0.15,0.21,0.255,0.28,0.34,0.36,0.36,0.36,0.36],[0.257,0.257,0.257,0.257,0.257,0.257,0.257,0.257,0.257,0.257,0.257],[0.255,0.255,0.255,0.255,0.255,0.255,0.255,0.255,0.255,0.255,0.255],[0,0,0,0,0.03,0.32,0.31,0.3,0.28,0.28,0.28],[0.345,0.352,0.36,0.38,0.392,0.392,0.392,0.382,0.375,0.37,0.365],[0,0,0,0,0,0,0,0,0,0,0],[0.03,0.04,0.065,0.085,0.11,0.13,0.15,0.16,0.16,0.14,0.115],[0,0,0,0,0.04,0.105,0.115,0.11,0.1,0.09,0.085],[0,0,0,0,0,0,0,0,0,0,0],[0.33,0.34,0.34,0.34,0.344,0.344,0.344,0.344,0.344,0.344,0.344],[0.1,0.13,0.17,0.215,0.245,0.267,0.273,0.273,0.273,0.273,0.273],[0.335,0.335,0.335,0.335,0.335,0.335,0.335,0.335,0.335,0.335,0.335]];
function natureLayout(){""")
    a=s.index(' // Only top-connected pale or blue sky')
    b=s.index(' skyCtx.putImageData(out,0,0);',a)
    s=s[:a]+r""" // The horizon and colour gate together prevent ocean, pale rock,
 // foliage and buildings below the skyline entering the cloud texture.
 const profile=skyHorizon[s.loc]||[],solid=skySolid[s.loc]||[];
 const limit=b;
 for(let y=0;y<b;y++)for(let x=0;x<a;x++){
  const u=(x+(dw-a)/2)/dw,v=(y+(dh-b)/2)/dh;
  const xx=Math.max(0,Math.min(profile.length-1.0001,u*(profile.length-1))),i=Math.floor(xx),q=xx-i;
  if(v>=(profile[i]||0)*(1-q)+(profile[i+1]||0)*q)continue;
  const p=y*a+x,j=p*4,r=rgb[j],g=rgb[j+1],bl=rgb[j+2],mx=Math.max(r,g,bl),mn=Math.min(r,g,bl);
  if(wetAt((x+.5)*W/a,(y+.5)*H/b))continue;
  // The lighthouse on the pier must stay clear of overcast pixels.
  if(s.loc===17&&u>.208&&u<.242&&v>.283)continue;
  // Blue sky, neutral clouds and the pale warm sky of Ros. No green leaves.
  const mountain=s.loc===3||s.loc===14||s.loc===15;
  const guaranteed=v<(solid[i]||0)*(1-q)+(solid[i+1]||0)*q;
  const blue=bl>r+6&&bl>=g*.97&&g>(mountain?115:40);
  const neutral=mn>(mountain?135:100)&&mx-mn<48&&g<=Math.max(r,bl)+4;
  const warm=s.loc===0&&r>135&&g>110&&bl>86&&r-g<62&&g-bl<54&&g<=r;
  // The open-sky core is fully filled regardless of cloud colour. Only
  // uncertain skyline/leaf pixels need colour discrimination.
  if(guaranteed||blue||neutral||warm)eligible[p]=1;
 }
 // Genuine sky can be entirely enclosed by leaves. Use the reviewed
 // horizon + chromatic classification, not connectivity to a frame edge.
 // No dilation into land or water; small holes between branches qualify
 // independently even when disconnected from the larger sky region.
 seen.set(eligible);
 const out=skyCtx.createImageData(a,b);
 for(let y=0;y<b;y++)for(let x=0;x<a;x++){
  const p=y*a+x;if(!seen[p])continue;
  const core=(x===0||seen[p-1])&&(x===a-1||seen[p+1])&&(y===0||seen[p-a])&&(y===b-1||seen[p+a]);
  out.data[p*4]=out.data[p*4+1]=out.data[p*4+2]=255;
  out.data[p*4+3]=core?255:248;natureSky++;
 }
"""+s[b:]
    edit(" nc.globalCompositeOperation='destination-in';nc.drawImage(skyMask,0,0);nc.globalCompositeOperation='source-over';",
         """ // Full fog hides the sky without changing the accepted lower haze.
 const skyFog=weatherHeavy(natureFogLevel);
 if(natureSky&&skyFog>0){
  nc.fillStyle='rgba('+Math.round(211-dark*98)+','+Math.round(222-dark*81)+','+Math.round(224-dark*54)+','+skyFog+')';
  nc.fillRect(0,0,a,b);
 }
 nc.globalCompositeOperation='destination-in';nc.drawImage(skyMask,0,0);nc.globalCompositeOperation='source-over';""")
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
   // A cached seamless multi-scale cloud field adds real tonal structure
   // without an extra per-pixel operation on every animation frame.
   if(!natureDraw.overcastTexture){
    const tex=document.createElement('canvas');tex.width=256;tex.height=128;
    const tc=tex.getContext('2d'),im=tc.createImageData(256,128);
    const smooth=q=>q*q*(3-2*q);
    const hash=(x,y,n)=>weatherHash(x*173+y*397+n*791+61);
    const noise=(u,v,n)=>{
     const xx=u*n,yy=v*n*.62,ix=Math.floor(xx),iy=Math.floor(yy),fx=smooth(xx-ix),fy=smooth(yy-iy);
     const l=(hash(ix%n,iy,n)*(1-fx)+hash((ix+1)%n,iy,n)*fx);
     const r=(hash(ix%n,iy+1,n)*(1-fx)+hash((ix+1)%n,iy+1,n)*fx);
     return l*(1-fy)+r*fy;
    };
    for(let y=0;y<128;y++)for(let x=0;x<256;x++){
     const u=x/256,v=y/128;
     const f=.50*noise(u,v,4)+.28*noise(u,v,9)+.15*noise(u,v,19)+.07*noise(u,v,37);
     const q=Math.max(-1,Math.min(1,(f-.50)*3.7)),p=(y*256+x)*4;
     // Restrained blue-grey shadow tones, not near-black blotches.
     const c=q<0?102:247;
     im.data[p]=c;im.data[p+1]=c+(q<0?10:0);im.data[p+2]=c+(q<0?20:0);
     const strength=q<0?86:118;
     im.data[p+3]=Math.round(Math.min(strength,Math.abs(q)*strength));
    }
    tc.putImageData(im,0,0);natureDraw.overcastTexture=tex;
   }
   const tw=a*1.85,th=b*.56,shift=((time*a*.004*(natureReduced?.25:1))%tw+tw)%tw;
   nc.save();nc.globalAlpha=heavy*(1-dark*.50);
   nc.drawImage(natureDraw.overcastTexture,shift-tw,0,tw,th);
   nc.drawImage(natureDraw.overcastTexture,shift,0,tw,th);
   nc.restore();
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
    from photo_sky_mattes import patch as sky_patch
    from rain_surface import patch as wet_patch
    from deep_weather_performance import patch as perf_patch
    from rain_landscape_grade import patch as rain_grade_patch
    from weather_revision import patch as revision_patch
    return revision_patch(rain_grade_patch(perf_patch(wet_patch(sky_patch(s)))))
