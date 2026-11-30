"""Seeded weather evolution and conservative runtime housekeeping."""
from ros_night_masks import source_value

WEATHER=r"""let weatherMemo=null;
function weatherEase(q){q=Math.max(0,Math.min(1,q));return q*q*(3-2*q)}
function weatherProfile(seed,loc,slot,kind,age){
 if(kind==='clear')return 0;
 const key=seed+Math.imul(loc+1,104729)+Math.imul(slot,7919);
 const rnd=n=>weatherHash(key+Math.imul(n,19349663));
 const duration=kind==='rain'?45+Math.floor(rnd(1)*76):kind==='fog'?65+Math.floor(rnd(1)*56):85+Math.floor(rnd(1)*36);
 const peak=rnd(2)>.88?1:.25+.73*rnd(3);
 const knots=[peak*(.30+.35*rnd(4)),peak*(.60+.40*rnd(5)),peak,peak*(.30+.60*rnd(6)),peak*(.25+.60*rnd(7))];
 const q=Math.max(0,Math.min(4,age/duration*4)),i=Math.min(3,Math.floor(q)),v=weatherEase(q-i);
 const fade=duration===120?1:1-weatherEase((age-duration+15)/15);
 return (knots[i]*(1-v)+knots[i+1]*v)*fade;
}
function weatherWindAt(seed,loc,clock){
 const k=Math.floor(clock/30),v=weatherEase((clock-k*30)/30);
 const node=n=>.15+.85*weatherHash(seed+Math.imul(loc+1,130363)+Math.imul(n,65537)+733);
 return node(k)*(1-v)+node(k+1)*v;
}
function weatherState(){
 const loc=s.loc,minute=s.minutes,clock=s.permitClock,seedRaw=s.weatherSeed;if(weatherMemo&&weatherMemo.loc===loc&&weatherMemo.minute===minute&&weatherMemo.clock===clock&&weatherMemo.seed===seedRaw)return weatherMemo.value;
 const elapsed=Math.max(0,Number(clock)||0),period=120,slot=Math.floor(elapsed/period),within=elapsed%period,seed=Number.isFinite(seedRaw)?seedRaw:271828;
 const chooseWeather=k=>{if(k<=0)return 'clear';const startHour=(((minute-within+(k-slot)*period)%1440+1440)%1440)/60;const u=weatherHash(seed+Math.imul(k,7919)+Math.imul(loc+1,104729));if(startHour>=3&&startHour<8&&u<.31)return 'fog';if(u<.16)return 'rain';if(u<.49)return 'cloud';return 'clear'};
 const previous=chooseWeather(slot-1),next=chooseWeather(slot),v=slot===0?1:weatherEase(within/15);
 const w={clear:0,cloud:0,rain:0,fog:0,wind:weatherWindAt(seed,loc,elapsed)};
 if(previous!=='clear')w[previous]+=(1-v)*weatherProfile(seed,loc,slot-1,previous,120);
 if(next!=='clear')w[next]+=v*weatherProfile(seed,loc,slot,next,within);
 w.clear=Math.max(0,1-w.cloud-w.rain-w.fog);
 const dominant=v<.5?previous:next,kind=dominant!=='clear'&&w[dominant]>.02?dominant:w.rain>.02?'rain':w.fog>.02?'fog':w.cloud>.02?'cloud':'clear';
 const value={w,kind,label:({clear:'Ясно',cloud:'Хмарно',rain:'Дощ',fog:'Туман'})[kind]};weatherMemo={loc,minute,clock,seed:seedRaw,value};return value;
}
function weatherWindScale(w){return Number.isFinite(w.wind)?.65+.35*Math.max(0,Math.min(1,w.wind)):1}
"""

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks','photoSkyMattes')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('revision anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    a=s.index('let weatherMemo=null;function weatherState(){')
    b=s.index('function advanceGameTime(',a)
    s=s[:a]+WEATHER+s[b:]
    for expr in ('.62+.23*(weather.cloud||0)+.26*(weather.rain||0)', '.84+.20*(weather.cloud||0)+.28*(weather.rain||0)', '.72+.22*(weather.cloud||0)+.30*(weather.rain||0)'):
        edit('const strength='+expr+';', 'const strength=('+expr+')*weatherWindScale(weather);')
    # Bounded, seeded, integrated wind; changing slope never teleports drops.
    edit('const mean=.045+.025*weatherHash(loc*19+11),amp=.012,omega=.55;\n const slope=mean+amp*Math.sin(time*omega);\n const drift=mean*time+amp*(1-Math.cos(time*omega))/omega;',
         """const seed=Number.isFinite(s.weatherSeed)?s.weatherSeed:271828;
 const mean=.051+.012*weatherHash(seed+loc*19+11),amp=.012,omega=.55,amp2=.006,omega2=.137;
 const phase=weatherHash(seed+loc*173+29)*Math.PI*2,phase2=weatherHash(seed+loc*317+7)*Math.PI*2;
 const slope=mean+amp*Math.sin(time*omega+phase)+amp2*Math.sin(time*omega2+phase2);
 const drift=mean*time+amp*(Math.cos(phase)-Math.cos(time*omega+phase))/omega+amp2*(Math.cos(phase2)-Math.cos(time*omega2+phase2))/omega2;""")
    edit('return Math.min(1.25,.66+.21*gust+.20*(weather.cloud||0)+.25*(weather.rain||0));','return Math.min(1.25,.66+.21*gust+.20*(weather.cloud||0)+.25*(weather.rain||0))*weatherWindScale(weather);')
    # A second memo in the water renderer was redundant and could hold stale
    # test weather after the underlying provider changed. The global provider
    # already caches by clock, seed, location and time.
    edit("let rowsKey='',rows=[],weatherKey='',cachedWeather=null;","let rowsKey='',rows=[];")
    edit("const wk=[s.loc,s.permitClock,s.minutes,s.weatherSeed].join(':');if(wk!==weatherKey){weatherKey=wk;cachedWeather=weatherState().w}const weather=cachedWeather;","const weather=weatherState().w;")
    # The original river renderer no longer consumes the five extra harmonics.
    edit("rows.push([y,Math.min(step,H-y),(.65+2.4*Math.max(0,(y/H-.28)/.72))*ratio,y*.033,y*.079,y*.11,y*.018])","rows.push([y,Math.min(step,H-y)])")
    edit("[amp,speed,secondary,swell]=profiles[s.loc]||profiles[parent]||profiles[0]","[amp]=profiles[s.loc]||profiles[parent]||profiles[0]")
    # renderSeamlessFoliage already clears the actual full-sized buffer.
    for layer in ('leafLayer','grassLayer'):
        edit("const c="+layer+".getContext('2d');c.clearRect(0,0,W,H);","const c="+layer+".getContext('2d');")
    edit("  const lighting=lightState(s.minutes).w,day=lighting.day;\n  try{","  try{")
    # Reuse the immutable water alpha readback during vegetation rebuild.
    edit("const rgb=sc.getImageData(0,0,W,H).data,water=mc.getImageData(0,0,W,H).data;","const rgb=sc.getImageData(0,0,W,H).data,water=weatherMaskPixels();")
    # No empty rain arrays on every clear frame.
    edit("if(previous>0)rc.clearRect(0,0,W,H);rainStats={level:0,counts:[0,0,0],rings:[]};return","if(previous>0)rc.clearRect(0,0,W,H);if(rainStats.level!==0)rainStats={level:0,counts:[0,0,0],rings:[]};return")
    # Hoist sky-coordinate projections out of the per-pixel loop.
    edit(""" const sample=(u,v)=>{
  const x=Math.floor(u*720),y=Math.floor(v*1280);
  if(x<0||x>=720||y<0||y>=1280)return 0;
  return (matte.charCodeAt(y*90+(x>>3))>>(7-(x&7)))&1;
 };
 for(let y=0;y<b;y++)for(let x=0;x<a;x++){
  if(wetAt((x+.5)*W/a,(y+.5)*H/b))continue;
  let hit=0;
  for(const dy of [.25,.75])for(const dx of [.25,.75]){
   hit+=sample((x+dx+(dw-a)/2)/dw,(y+dy+(dh-b)/2)/dh);
  }""",""" const xs=Array.from({length:a},(_,x)=>[.25,.75].map(dx=>Math.floor((x+dx+(dw-a)/2)/dw*720)));
 const ys=Array.from({length:b},(_,y)=>[.25,.75].map(dy=>Math.floor((y+dy+(dh-b)/2)/dh*1280)));
 const sample=(x,y)=>x<0||x>=720||y<0||y>=1280?0:(matte.charCodeAt(y*90+(x>>3))>>(7-(x&7)))&1;
 for(let y=0;y<b;y++)for(let x=0;x<a;x++){
  if(wetAt((x+.5)*W/a,(y+.5)*H/b))continue;
  const [x0,x1]=xs[x],[y0,y1]=ys[y];
  const hit=sample(x0,y0)+sample(x1,y0)+sample(x0,y1)+sample(x1,y1);""")
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('WEATHER_REVISION_ASSETS_UNCHANGED',before)
    from fog_float_visibility import patch as fog_float_patch
    return fog_float_patch(s)
