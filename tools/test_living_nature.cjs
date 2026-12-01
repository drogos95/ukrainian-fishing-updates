const {chromium,webkit}=require('/tmp/fish-tests/node_modules/playwright');
const fs=require('node:fs'),assert=require('node:assert/strict'),crypto=require('node:crypto');
const {execFileSync}=require('node:child_process');
(async()=>{
 const original=fs.readFileSync('/tmp/fish-candidate/game.html','utf8');
 if(!original.includes('Living nature v1'))return;
 const report=JSON.parse(fs.readFileSync('/tmp/fish-candidate/report.json'));
 assert.equal(crypto.createHash('sha256').update(original).digest('hex'),report.sha256);
 const anchor='natureSnapshot:';
 assert.equal(original.split(anchor).length,2);
 let source=original.replace(" // Fog drifts slowly across the existing fog layer."," if(window.__cloudAudit)window.__cloudAudit(nc,skyCtx,a,b);\n // Fog drifts slowly across the existing fog layer.").replace(anchor,"maximumWeatherTest:()=>{const old=rainLevel,oldCloud=natureCloudLevel;try{rainLevel=1;rainDraw(0,{rain:1});const budget=graphicsMode()==='eco'?.48:graphicsMode()==='high'?1:.75,expected=rainPlanes.map(p=>Math.round(1.5*Math.round(1.4*Math.round(1.5*Math.round(2.6*Math.round(p.count*budget)))))),counts=rainStats.counts.slice();natureCloudLevel=1;let audit=null;window.__cloudAudit=(c,m,a,b)=>{const x=c.getImageData(0,0,a,b).data,y=m.getImageData(0,0,a,b).data;let core=0,covered=0,outside=0,edge=0,edgeCovered=0;for(let p=3;p<x.length;p+=4){if(y[p]===255){core++;if(x[p]>=250)covered++}if(y[p]>0&&y[p]<255){edge++;if(Math.abs(x[p]-y[p])<=1)edgeCovered++}if(!y[p]&&x[p])outside++}audit={core,covered,outside,edge,edgeCovered}};natureDraw({cloud:1,rain:0,fog:0},graphicsMode(),t,true);const tex=natureDraw.overcastTexture;let texture=null;if(tex){const d=tex.getContext('2d').getImageData(0,0,tex.width,tex.height).data;let darkAlpha=0,shadow=0;for(let p=0;p<d.length;p+=4)if(d[p+3]>=32&&d[p]<180){shadow++;darkAlpha=Math.max(darkAlpha,d[p+3])}texture={darkAlpha,shadow}}return {counts,expected,audit,texture}}finally{delete window.__cloudAudit;rainLevel=old;natureCloudLevel=oldCloud}},plantReferenceTest:(kind,time,w)=>{const mask=kind==='leaf'?leafMaskCanvas:grassMask;if(!mask||!(kind==='leaf'?leafBands:grassBands).length)return null;const make=full=>{const c=document.createElement('canvas').getContext('2d');renderSeamlessFoliage(c,w,time,kind,full);c.globalCompositeOperation='destination-in';c.imageSmoothingEnabled=false;c.drawImage(mask,0,0,c.canvas.width,c.canvas.height);return c.getImageData(0,0,c.canvas.width,c.canvas.height).data};const a=make(false),b=make(true);let diff=0,visible=0;for(let p=0;p<a.length;p+=4){if(b[p+3])visible++;if(a[p]!==b[p]||a[p+1]!==b[p+1]||a[p+2]!==b[p+2]||a[p+3]!==b[p+3])diff++}return {kind,diff,visible,work:plantWork[kind]}},natureTestFrame:(time,w)=>{natureDraw(w,graphicsMode(),time,true);return natureStats},natureTestMask:()=>({w:W,h:H,p:mc.getImageData(0,0,W,H).data}),"+anchor);
 if(original.includes('Mobile graphics cleanup v1')){
  source=source.replace(anchor,"bufferLifecycleTest:()=>{const saved=rainLevel,wet=wetMemory[s.loc],surface=wetSurfaceLevel;try{rainLevel=1;rainDraw(0,{rain:1});wetMemory[s.loc]=1;wetSurfaceDraw({rain:1},0,0);const active={rain:rain.width*rain.height,wet:wetSurface.width*wetSurface.height,frames:images.length,expected:W*H};rainDraw(200,{rain:0});wetSurfaceDraw({rain:0},200,0);const dry={rain:rain.width*rain.height,wet:wetSurface.width*wetSurface.height,opacity:Number(wetSurface.style.opacity)};rainLevel=1;rainDraw(0,{rain:1});wetMemory[s.loc]=1;wetSurfaceDraw({rain:1},0,0);const restored={rain:rain.width*rain.height,wet:wetSurface.width*wetSurface.height};return {active,dry,restored}}finally{rainLevel=saved;wetMemory[s.loc]=wet;wetSurfaceLevel=surface;rainDraw(0,weatherState().w);wetSurfaceDraw(weatherState().w,0,lightState(s.minutes).w.night)}}, "+anchor);
 }
 fs.writeFileSync('/tmp/nature-candidate.html',source);
 const out='/tmp/living-nature';fs.mkdirSync(out,{recursive:true});
 const rows=[];
 for(const [engine,options] of [[chromium,{executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']}],[webkit,{headless:true}]]){
  const browser=await engine.launch(options),errors=[];
  try{
   const page=await browser.newPage({viewport:{width:393,height:852},hasTouch:true,isMobile:true,deviceScaleFactor:1});
   page.on('pageerror',e=>errors.push(e.message));
   await page.goto('file:///tmp/nature-candidate.html',{waitUntil:'load',timeout:90000});
   await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady&&!document.documentElement.classList.contains('booting'),undefined,{timeout:90000});
   await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='auto';render();window.__fishingLabIsolated=true;});
   for(let i=0;i<20;i++){
    const r=await page.evaluate(async i=>{
     if(modal)closePanel();if(phase!=='idle')idle('');travel(i);s.minutes=720;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
     await new Promise(r=>setTimeout(r,300));
     // Image decoding is not the same as a completed render. WebKit may
     // defer the first animation frame during a scene transition.
     if(typeof WaterFX.plantReview==='function'){
      const until=performance.now()+12000;
      while(WaterFX.plantReview().location!==i||WaterFX.debug().grassFailed){
       if(performance.now()>until)throw Error('Plant mask not ready '+JSON.stringify({i,review:WaterFX.plantReview(),debug:WaterFX.debug()}));
       await new Promise(r=>setTimeout(r,50));
      }
     }
     const w={clear:1,cloud:0,rain:0,fog:0},cloud={clear:0,cloud:1,rain:0,fog:0},rain={clear:0,cloud:0,rain:1,fog:0},fog={clear:0,cloud:0,rain:0,fog:1};
     if(WaterFX.bufferLifecycleTest){
      const b=WaterFX.bufferLifecycleTest();
      if(b.active.rain!==b.active.expected||b.active.wet<=1||b.dry.rain!==1||b.dry.wet!==1||b.dry.opacity>.003||b.restored.rain!==b.active.rain||b.restored.wet!==b.active.wet||b.active.frames!==([0,5,6,7].includes(i)?3:1))throw Error('Mobile raster lifecycle '+JSON.stringify({i,b}));
      if(lightFrames.some(f=>f&&Object.hasOwn(f,'night')))throw Error('Unused night source retained');
      console.log('MOBILE_RASTER_LIFECYCLE',JSON.stringify({i,b}));
     }
     if(typeof WaterFX.sceneDepthAudit==='function'){
      const d=WaterFX.sceneDepthAudit();
      if(!d||d.location!==i||!d.valid||d.cells>24576||d.cells<144||d.pilot!==(i===0))throw Error('Scene depth cache '+JSON.stringify({i,d}));
      for(let y=0;y<=10;y++)for(let x=0;x<=10;x++){
       const p=WaterFX.sceneDepthAt(x/10,y/10),q=WaterFX.sceneDepthProject(x/10,y/10,24);
       if(!p||!q||p.z<0||p.z>1||p.scale<1/4.5-1e-8||p.scale>1||!Number.isFinite(q.screenSize))throw Error('Scene depth projection '+i);
      }
      if(WaterFX.sceneDepthAt(NaN,0)!==null||WaterFX.sceneDepthProject(0,0,-1)!==null)throw Error('Invalid scene depth inputs');
      if(getComputedStyle($('sceneDepthFx')).pointerEvents!=='none')throw Error('Scene depth intercepts touch');
      if(i!==0&&WaterFX.sceneDepthSwayAt(3,1,{fog:0})!==0)throw Error('Non-pilot vegetation changed');
      console.log('SCENE_DEPTH_V1',JSON.stringify(d));
     }
     const start=WaterFX.debug().animationTime,mask=WaterFX.natureTestMask(),sites=WaterFX.natureSites();
     // Test the actual spatial wind field, not the superseded affine motion.
     if(typeof WaterFX.foliageBendAt==='function'){
      const bend=(x,y,t,w=rain)=>WaterFX.foliageBendAt(x,y,t,w);
      let variation=0,temporal=0;
      for(let tt=0;tt<=60;tt+=.25){
       if(bend(0,.4,tt)!==0||bend(1,.4,tt)!==0||bend(.5,1,tt)!==0)throw Error('Wind moved the anchored edges '+i);
       variation=Math.max(variation,Math.abs(bend(.25,.35,tt)-bend(.75,.35,tt)));
       temporal=Math.max(temporal,Math.abs(bend(.35,.25,tt)-bend(.35,.25,0)));
       for(let yy=0;yy<=1;yy+=.1){
        let last=-1;
        for(let j=0;j<=40;j++){
         const x=j/40,d=bend(x,yy,tt),p=x*mask.w-d;
         if(!Number.isFinite(d)||d<0||d>12||p<last-1e-6)throw Error('Folded/reversing foliage source '+i);
         if(Math.abs(bend(x,yy,tt+.025)-d)>.40)throw Error('Abrupt gust '+i);
         if(Math.abs(bend(x,Math.min(1,yy+.01),tt)-d)>.35)throw Error('Foliage row discontinuity '+i);
         last=p;
        }
       }
      }
      if(variation<.1||temporal<.1)throw Error('Rigid or motionless foliage '+i);
     }
     if(typeof WaterFX.leafBendAt==='function'){
      const bend=(x,y,t)=>WaterFX.leafBendAt(x,y,t,rain);
      let spatial=0,motion=0;
      for(let tt=0;tt<=10;tt+=.1){
       for(const y of [.15,.4,.65,.85]){
        if(bend(0,y,tt)!==0||bend(1,y,tt)!==0)throw Error('Leaf edge moved '+i);
        let last=-1;
        for(let j=0;j<=40;j++){
         const x=j/40,d=bend(x,y,tt),p=x*mask.w-d;
         if(!Number.isFinite(d)||Math.abs(d)>12||p<last-1e-6)throw Error('Leaf texture fold '+i);
         if(Math.abs(bend(x,y,tt+.025)-d)>.65)throw Error('Abrupt leaf flutter '+i);
         spatial=Math.max(spatial,Math.abs(d-bend(.5,y,tt)));
         motion=Math.max(motion,Math.abs(d-bend(x,y,tt+.45)));
         last=p;
        }
       }
      }
      if(spatial<.5||motion<.5)throw Error('Rigid or invisible leaf field '+i);
     }
     let plantReview=null;
     if(typeof WaterFX.plantReview==='function'){
      plantReview=WaterFX.plantReview();
      if(plantReview.location!==i||plantReview.near+plantReview.mid+plantReview.far!==plantReview.pixels||plantReview.leaf+plantReview.reed+plantReview.grass!==plantReview.pixels)throw Error('Plant audit counters '+JSON.stringify({i,plantReview}));
      if([4,17,19].includes(i)&&plantReview.pixels!==0)throw Error('Plants invented on beach/sea '+i);
      for(let tt=0;tt<8;tt+=.25)for(let yy=.05;yy<1;yy+=.10){
       let last=-1;
       for(let j=0;j<=40;j++){
        const xx=j/40,d=WaterFX.plantDepthBendAt(xx,yy,tt,rain),p=xx*mask.w-d;
        if(!Number.isFinite(d)||Math.abs(d)>10||p<last-1e-6)throw Error('Depth plant field fold '+i);
        if(Math.abs(WaterFX.plantDepthBendAt(xx,yy,tt+.025,rain)-d)>.65)throw Error('Depth plant discontinuity '+i);
        last=p;
       }
      }
     }
     const plantOptimization=[];
     if(typeof WaterFX.plantWork==='function'){
      for(const kind of ['leaf','grass']){
       const result=WaterFX.plantReferenceTest(kind,start+.5,rain);
       if(!result)continue;
       if(result.diff!==0||result.work.drawn>result.work.total||result.visible<=0)throw Error('Sparse foliage changed visible output '+JSON.stringify({i,result}));
       plantOptimization.push(result);
      }
     }
     let maxWeather=null;
     const wet=(x,y)=>mask.p[(Math.floor(y*mask.h)*mask.w+Math.floor(x*mask.w))*4+3]>=245;
     for(const p of sites)for(const [dx,dy] of [[0,0],[-1,0],[1,0],[0,-1],[0,1]])if(!wet(p.x+dx*p.r,p.y+dy*p.ry))throw Error('Wildlife outside water '+i);
     const state=JSON.stringify(s),water=$('waterFx'),c=water.getContext('2d'),before=c.getImageData(0,0,water.width,water.height).data;
     let plantOpaque=0,plantPartial=0;
     if(typeof WaterFX.foliageSharpness==='function'){
      const f=$('foliageFx'),snap=WaterFX.foliageSharpness();
      if(f.nextElementSibling!==water||getComputedStyle(f).opacity!=='1'||getComputedStyle(f).pointerEvents!=='none')throw Error('Foliage must replace photo independently of water '+i);
      if(snap.width<mask.w||snap.height<mask.h)throw Error('Foliage source undersampled '+i);
      for(let p=3;p<snap.pixels.length;p+=4){const a=snap.pixels[p];if(a>=250)plantOpaque++;else if(a>0)plantPartial++}
      if(plantOpaque+plantPartial>200&&plantOpaque===0)throw Error('Foliage is only a translucent ghost '+i);
     }
     let splash=0,bubble=0,storm=0,sky=0,fogLevel=0,cloudLevel=0,rendered=0;
     for(let j=0;j<200;j++){
      const tt=start+j*.4;
      const plan=WaterFX.naturePlanAt(tt,w);if(plan.event?.kind==='splash')splash++;if(plan.event?.kind==='bubble')bubble++;
     }
     for(let j=0;j<12;j++){const stats=WaterFX.natureTestFrame(start+j*.25,cloud);sky=stats.skyPixels;cloudLevel=stats.cloudLevel}
     const pixels=WaterFX.natureSnapshot().pixels;for(let j=3;j<pixels.length;j+=4)if(pixels[j]>0)rendered++;
     for(let j=0;j<15;j++){const stats=WaterFX.natureTestFrame(start+4+j*.3,fog);fogLevel=stats.fogLevel}
     for(let j=0;j<100;j++){const tt=20+j*.1,stats=WaterFX.natureTestFrame(tt,rain);storm=Math.max(storm,stats.storm)}
     if(typeof WaterFX.wetSurfaceAudit==='function'){
      const step=WaterFX.wetSurfaceStep;
      let wet=0,previous=0;
      for(let j=0;j<40;j++){wet=step(wet,1,.25);if(wet<=previous||wet>=1)throw Error('Wetness rise '+i);previous=wet}
      const dry=step(wet,0,1);
      if(!(wet>.95&&dry<wet&&dry>.90*wet&&step(0,0,1)===0&&step(0,.25,1)<step(0,1,1)))throw Error('Wetness drying or intensity '+i);
      const surface=WaterFX.wetSurfaceAudit();
      if(surface.leak||surface.painted!==surface.count||surface.kinds.reduce((a,b)=>a+b,0)!==surface.count||([0,3,5,11,13,14,15,16].includes(i)&&surface.painted<100))throw Error('Rain surface mask '+JSON.stringify({i,surface}));
      if(getComputedStyle($('rainSurfaceFx')).pointerEvents!=='none')throw Error('Wet surface intercepts touch '+i);
     }
     const after=c.getImageData(0,0,water.width,water.height).data;
     if(typeof WaterFX.maximumWeatherTest==='function'&&typeof WaterFX.plantWork==='function'){
      if(typeof weatherProfile==='function'){
       const peaks=new Set(),durations=new Set(),winds=new Set();
       for(let k=1;k<=80;k++){
        let peak=0,last=0;
        // Measure the entire event; its endpoint at 120 minutes is usually
        // zero by design and is not a measure of its actual duration.
        for(let age=0;age<=120;age++){
         const value=weatherProfile(12345,i,k,'rain',age);
         peak=Math.max(peak,value);if(value>.005)last=age;
        }
        peaks.add(peak.toFixed(3));durations.add(last);
        const w=weatherWindAt(12345,i,k*30);winds.add(w.toFixed(3));
        for(const kind of ['rain','cloud','fog'])for(let age=0;age<=120;age+=5){
         const a=weatherProfile(12345,i,k,kind,age),b=weatherProfile(12345,i,k,kind,age+.001);
         if(a<0||a>1||a!==weatherProfile(12345,i,k,kind,age)||Math.abs(a-b)>.001)throw Error('Weather range/determinism/continuity '+i);
        }
        if(w<.15||w>1||Math.abs(w-weatherWindAt(12345,i,k*30-.001))>.00001)throw Error('Wind continuity '+i);
       }
       if(peaks.size<15||durations.size<20||winds.size<20)throw Error('Weather intensity or duration not variable '+JSON.stringify({i,peaks:peaks.size,durations:durations.size,winds:winds.size}));
       console.log('WEATHER_VARIABILITY',JSON.stringify({i,peaks:peaks.size,durations:durations.size,winds:winds.size}));
      }
      if(typeof floatFogTransmission==='function'){
       const f=floatFogTransmission;
       if(f(0,32)!==1||f(1,2)<.5||f(1,2)>.6||f(1,32)<.10||f(1,32)>.14)throw Error('Float fog endpoints '+i);
       // Integer steps avoid a spurious extra comparison at q=0.9999999999999999.
       for(let d=2;d<=32;d++)for(let k=0;k<10;k++){
        const q=k/10,next=(k+1)/10;
        if(f(next,d)>=f(q,d)||(d<32&&f(next,d+1)>=f(next,d))||f(next,32)!==f(next,33))throw Error('Float fog monotonicity '+JSON.stringify({i,d,q,next}));
       }
       const rig=$('floatRig'),app=$('app');
       if(!app.classList.contains('spinMode')&&!app.classList.contains('feederMode')){
        const previous=rig.style.getPropertyValue('--float-fog'),wasLuminous=rig.classList.contains('luminous'),transition=rig.style.transition;
        try{
         rig.style.transition='none';rig.style.setProperty('--float-fog','0.12');
         rig.classList.add('luminous');
         if(Math.abs(Number(getComputedStyle(rig).opacity)-.12)>.005)throw Error('Luminous float fog CSS '+i);
         rig.classList.remove('luminous');
         const darkness=Number(getComputedStyle(app).getPropertyValue('--darkness'))||0;
         if(Math.abs(Number(getComputedStyle(rig).opacity)-.12*(1-darkness*.66))>.005)throw Error('Normal float fog CSS '+i);
        }finally{rig.classList.toggle('luminous',wasLuminous);if(previous)rig.style.setProperty('--float-fog',previous);else rig.style.removeProperty('--float-fog');rig.style.transition=transition}
       }
      }
      maxWeather=WaterFX.maximumWeatherTest();
      if(WaterFX.rainRasterInterval){
       const f=WaterFX.rainRasterInterval;
       if(Math.abs(f('auto',60)-1/30)>1e-9||Math.abs(f('eco',60)-1/24)>1e-9||Math.abs(f('high',60)-1/60)>1e-9||Math.abs(f('auto',20)-1/20)>1e-9)throw Error('Rain raster cadence '+i);
      }
      if(maxWeather.counts.some((n,j)=>n!==maxWeather.expected[j]))throw Error('Maximum rain not increased by 50 percent from r137 '+JSON.stringify({i,maxWeather}));
      const texture=maxWeather.texture;if(texture&&(texture.darkAlpha>86||!texture.shadow))throw Error('Overcast texture shadow contrast '+JSON.stringify({i,texture}));
      const a=maxWeather.audit;
      if(!a||a.outside!==0||a.core!==a.covered||a.edge!==a.edgeCovered||([4,9,10,12,17,18,19].includes(i)&&a.core<1200))throw Error('Maximum cloud mask coverage '+JSON.stringify({i,maxWeather}));
      const real=weatherState;
      try{
       weatherState=()=>({kind:'cloud',w:cloud,label:'Хмарно'});applyWeather();
       if(Number($('weatherCloud').style.opacity)!==0)throw Error('Cloud texture tint affects non-sky scene '+i);
       const night=lightState(s.minutes).w.night,ambient=$('overcastAmbient'),values=[];
       for(const q of [0,.25,.5,.75,1]){
        weatherState=()=>({kind:'cloud',w:{...cloud,cloud:q},label:'Хмарно'});applyWeather();
        const value=Number(ambient.style.opacity);
        const expected=.43*q*q*(3-2*q)*(1-.68*night);
        if(Math.abs(value-expected)>.00011)throw Error('Ambient shade mismatch '+JSON.stringify({i,q,value,expected}));
        values.push(value);
       }
       if(values[0]!==0||values.some((v,j)=>j>0&&v<=values[j-1]))throw Error('Overcast shade must rise smoothly '+i);
       if(WaterFX.rainLandscapeAudit){
        const grade=$('rainLandscapeGrade'),audit=WaterFX.rainLandscapeAudit(),levels=[];
        if(audit.skyLeak||audit.mismatch||audit.land<100)throw Error('Rain landscape grade mask '+JSON.stringify({i,audit}));
        if(!(grade.compareDocumentPosition($('natureFx'))&Node.DOCUMENT_POSITION_FOLLOWING))throw Error('Rain landscape layer covers clouds '+i);
        for(const q of [0,.25,.5,.75,1]){
         weatherState=()=>({kind:'rain',w:{...rain,rain:q},label:'Дощ'});applyWeather();
         const value=Number(grade.style.opacity),expected=.48*q*q*(3-2*q)*(1-.72*night);
         if(Math.abs(value-expected)>.00011)throw Error('Rain landscape shade '+JSON.stringify({i,q,value,expected}));
         levels.push(value);
        }
        if(levels[0]!==0||levels.some((v,j)=>j>0&&v<=levels[j-1]))throw Error('Rain landscape shade not monotonic '+i);
        const gc=getComputedStyle(grade),gd=gc.transitionDuration.split(',')[0].trim(),gs=parseFloat(gd)*(gd.endsWith('ms')?.001:1);
        if(gc.pointerEvents!=='none'||!Number.isFinite(gs)||gs<2||!gc.transitionProperty.includes('opacity'))throw Error('Rain landscape transition '+JSON.stringify({i,gd,pointer:gc.pointerEvents}));
        weatherState=()=>({kind:'cloud',w:cloud,label:'Хмарно'});applyWeather();
        if(Number(grade.style.opacity)!==0)throw Error('Rain landscape shade in dry cloudy weather '+i);
       }
       const css=getComputedStyle(ambient),duration=css.transitionDuration.split(',')[0].trim(),seconds=parseFloat(duration)*(duration.endsWith('ms')?.001:1);
       if(css.pointerEvents!=='none'||!Number.isFinite(seconds)||seconds<2||!css.transitionProperty.includes('opacity'))throw Error('Ambient overlay transition or hit testing '+JSON.stringify({i,duration,seconds,pointer:css.pointerEvents,property:css.transitionProperty,booting:document.documentElement.classList.contains('booting'),menu:$('app').classList.contains('menuOpen')}));
      }finally{weatherState=real;applyWeather()}

      try{
       weatherState=()=>({w:fog,label:'Туман'});applyWeather();
       const f=$('weatherFog');
       if(Number(f.style.getPropertyValue('--dense-fog'))!==1||Number(f.style.opacity)<.99||!getComputedStyle(f).backgroundImage.includes('36%'))throw Error('Maximum daytime fog not obscuring sky '+i);
      }finally{weatherState=real;applyWeather()}
     }
     if(before.length!==after.length||before.some((v,j)=>v!==after[j]))throw Error('Decorative layer modified water pixels '+i);
     if(state!==JSON.stringify(s))throw Error('Decorative layer modified game state '+i);
     if(sites.length===0||splash+bubble===0||cloudLevel<.3||fogLevel<.3||storm<=0||storm>.34)throw Error('Nature coverage '+JSON.stringify({i,sites:sites.length,splash,bubble,cloudLevel,fogLevel,storm}));
     if(getComputedStyle($('natureFx')).pointerEvents!=='none')throw Error('Nature intercepts touch');
     const waterTile=WaterFX.waterTileAudit?.();
     if(waterTile&&(waterTile.diff!==0||waterTile.drawn>waterTile.total||waterTile.total===0))throw Error('Water tile reference mismatch '+JSON.stringify({i,waterTile}));
     return {i,sites:sites.length,splash,bubble,sky,rendered,storm,cloudLevel,fogLevel,plantOpaque,plantPartial,plantReview,plantOptimization,maxWeather,waterTile};
    },i);
    rows.push({engine:engine.name(),...r});console.log('LIVING_NATURE',JSON.stringify(rows.at(-1)));
    await page.screenshot({path:out+'/'+engine.name()+'-'+i+'.jpg',type:'jpeg',quality:80});
   }
   assert.deepEqual(errors,[]);assert.ok(rows.filter(r=>r.engine===engine.name()).some(r=>r.sky>0&&r.rendered>0),'No visible sky effects');
  }finally{await browser.close()}
 }
 assert.equal(rows.length,40);
 const tiles=rows.map(r=>r.waterTile).filter(Boolean);if(tiles.length){assert.ok(tiles.some(r=>r.drawn<r.total*.8),'Water spans did not skip invisible tiles');console.log('WATER_TILE_WORK',JSON.stringify({drawn:tiles.reduce((n,r)=>n+r.drawn,0),full:tiles.reduce((n,r)=>n+r.total,0),comparisons:tiles.length}));}
 if(rows.some(r=>r.plantOptimization?.length)){const work=rows.flatMap(r=>r.plantOptimization||[]);assert.ok(work.some(x=>x.work.drawn<x.work.total*.6),'Sparse rendering did not skip empty tiles');console.log('PLANT_WORK',JSON.stringify({drawn:work.reduce((n,x)=>n+x.work.drawn,0),full:work.reduce((n,x)=>n+x.work.total,0),comparisons:work.length}));}
 fs.writeFileSync(out+'/report.json',JSON.stringify(rows,null,2));
 console.log('PASS living nature 20 locations x 2 browsers');
})().catch(e=>{console.error(e);process.exit(1)});
