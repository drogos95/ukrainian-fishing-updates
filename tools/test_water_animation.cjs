const {chromium}=require('/tmp/fish-tests/node_modules/playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {execFileSync}=require('node:child_process');
(async()=>{
 const source=fs.readFileSync('/tmp/fish-candidate/game.html','utf8');
 if(!source.includes('function calmSurface(')&&!source.includes('naturalMotion:true')){console.log('Water clarity regression not applicable');return}
 const build=JSON.parse(fs.readFileSync('/tmp/fish-candidate/report.json'));
 const full=true; // Exercise the complete regression matrix for every release.
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const rows=[],errors=[];
 const output='/tmp/water-clarity';fs.mkdirSync(output,{recursive:true});
 try{
  const page=await browser.newPage({viewport:{width:393,height:852},hasTouch:true,isMobile:true,deviceScaleFactor:1});
  page.on('pageerror',e=>errors.push(e.message));
  page.on('console',m=>{if(m.type()==='warning'&&/Water rendering recovery|Ros leaves disabled|Foreground vegetation rendering recovery/.test(m.text()))errors.push(m.text())});
  await page.goto('file:///tmp/fish-candidate/game.html',{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:20000});
  await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='auto';render()});
  const count=await page.evaluate(()=>locs.length);assert.equal(count,20);
  for(const viewport of full?[{width:393,height:852},{width:360,height:640}]:[{width:393,height:852}]){
   await page.setViewportSize(viewport);
   for(const minutes of full&&source.includes('naturalMotion:true')?[720,1137,120]:[720,120]){
    for(let i=0;i<count;i++){
     const row=await page.evaluate(async({i,minutes})=>{
      if(modal)closePanel();if(phase!=='idle')idle('');travel(i);
      if(s.loc!==i)throw Error('Travel '+i);
      s.minutes=minutes;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
      const sleep=ms=>new Promise(r=>setTimeout(r,ms));await sleep(250);
      const canvas=$('waterFx'),ctx=canvas.getContext('2d');
      function snap(){return {debug:WaterFX.debug(),w:canvas.width,h:canvas.height,p:ctx.getImageData(0,0,canvas.width,canvas.height).data,leaf:WaterFX.leafSnapshot?.(),grass:WaterFX.grassSnapshot?.()}}
      let a=snap();await sleep(450);let b=snap();
      if(a.w!==b.w||a.h!==b.h){await sleep(200);a=snap();await sleep(450);b=snap()}
      if(a.w!==b.w||a.h!==b.h)throw Error('Unstable canvas size');
      let changed=0,opaque=0,visible=0,alphaOnly=0;
      for(let p=0;p<b.p.length;p+=4){
       const aa=a.p[p+3],ba=b.p[p+3];
       if(ba>=245)opaque++;
       if(ba>=8)visible++;
       if(Math.abs(aa-ba)>=5)alphaOnly++;
       let delta=Math.abs(aa-ba);
       for(let q=0;q<3;q++)delta+=Math.abs(a.p[p+q]*aa-b.p[p+q]*ba)/255;
       if(delta>9)changed++;
      }
      let leafChanged=0;
      if(a.leaf&&b.leaf&&a.leaf.length===b.leaf.length){
       for(let p=0;p<b.leaf.length;p+=4)if(a.leaf[p+3]>20&&b.leaf[p+3]>20&&Math.abs(a.leaf[p]-b.leaf[p])+Math.abs(a.leaf[p+1]-b.leaf[p+1])+Math.abs(a.leaf[p+2]-b.leaf[p+2])>6)leafChanged++;
      }
      let grassChanged=0,flowChecks=0;
      if(a.grass&&b.grass&&a.grass.length===b.grass.length){
       for(let p=0;p<b.grass.length;p+=4)if(a.grass[p+3]>20&&b.grass[p+3]>20&&Math.abs(a.grass[p]-b.grass[p])+Math.abs(a.grass[p+1]-b.grass[p+1])+Math.abs(a.grass[p+2]-b.grass[p+2])>3)grassChanged++;
      }
      if(b.debug.continuousFlow&&([0,2,3].includes(parentWater(i))||typeof WaterFX.oneWayRippleSample==='function')){
       for(const yy of [.4,.6,.8].map(q=>q*b.h))for(let tt=0;tt<12;tt+=.125){
        const xx=b.w*.5,delta=.025,p=parentWater(i);
        const f=WaterFX.flowSample(xx,yy,tt,p,1);
        const g=WaterFX.flowSample(xx+f.speed*delta,yy,tt+delta,p,1);
        const n=WaterFX.flowSample(xx,yy,tt+delta,p,1);
        if(!(f.speed>0&&Math.abs(g.dx-f.dx)<1e-6&&Math.abs(n.dx-f.dx)<=f.amp*2*Math.PI*f.speed/f.length*delta*1.25+1e-6))throw Error('Discontinuous or reversing wave '+i);
        flowChecks++;
       }
       if(typeof WaterFX.oneWayRippleSample==='function'&&[0,1].includes(parentWater(i))){
        for(let j=0;j<2;j++)for(const tt of [0,1,60,3600,14400]){const a=WaterFX.oneWayRippleSample(tt,parentWater(i),j),b=WaterFX.oneWayRippleSample(tt+.025,parentWater(i),j);if(!(a.vx>0&&a.vy===0&&b.x>a.x&&Math.abs((b.x-a.x)-a.vx*.025)<1e-7&&b.y===a.y))throw Error('Reverse ripple layer '+i);flowChecks++;}
       }
      }else if(b.debug.directionalFlow&&[0,2,3].includes(parentWater(i))){
       for(const yy of [.4,.6,.8].map(q=>q*b.h))for(let tt=0;tt<8;tt+=.125){
        const f=WaterFX.flowSample(yy,tt,parentWater(i),1),g=WaterFX.flowSample(yy,tt+.025,parentWater(i),1);
        let dx=g.x-f.x;if(dx<0)dx+=f.span;
        if(!(f.speed>0&&Math.abs(dx-f.speed*.025)<1e-5&&f.blend>=0&&f.blend<=1))throw Error('Reverse current '+i);
        flowChecks++;
       }
      }
      return {lightingSourceWeights:b.debug.lightingSourceWeights,lightingBaseKey:b.debug.lightingBaseKey,grassChanged,flowChecks,grassPixels:b.debug.grassPixels||0,grassBands:b.debug.grassBands||0,grassFrames:(b.debug.grassFrames||0)-(a.debug.grassFrames||0),grassFailed:b.debug.grassFailed===true,directionalFlow:b.debug.directionalFlow===true,continuousFlow:b.debug.continuousFlow===true,leafChanged,naturalMotion:b.debug.naturalMotion===true,leafFrames:b.debug.leafFrames-a.debug.leafFrames,i,name:locs[i].name||locs[i].n||String(locs[i][0]||i),parent:parentWater(i),minutes,w:b.w,h:b.h,visible,opaque,changed,alphaOnly,dt:b.debug.animationTime-a.debug.animationTime,style:b.debug.surfaceStyle,seeds:b.debug.surfaceSeeds,leafFailed:b.debug.leafFailed,leafPixels:b.debug.leafPixels,quality:b.debug.qualityFactor,visibleWaves:b.debug.visibleWaves===true};
     },{i,minutes});
     row.viewport=viewport;rows.push(row);console.log('WATER_CLARITY',JSON.stringify(row));
     assert.ok(row.dt>.1,'Clock stopped '+row.name);
     if(source.includes('Seamless night masks v2')&&minutes===120){
      assert.ok(row.lightingBaseKey==='day'||row.lightingBaseKey==='1,0,0,0','Wrong animated texture at night '+JSON.stringify(row));
      if(row.lightingBaseKey!=='day')assert.deepEqual(row.lightingSourceWeights,[1,0,0,0]);
     }
     assert.ok(row.visible>0&&row.changed>25,'Water motion not visible '+JSON.stringify(row));
     assert.equal(row.leafFailed,false);
     if(row.directionalFlow){
      assert.equal(row.grassFailed,false);
      if([0,2,3].includes(row.parent)||source.includes('One-way water motion v1'))assert.ok(row.flowChecks>0,'No direction test '+row.name);
      if(row.grassBands>0)assert.ok(row.grassFrames>0,'Foreground animation stopped '+row.name);
     }
     if(row.naturalMotion){
      assert.equal(row.style,'natural-photo-waves');
      assert.ok(row.opaque>100,'Photo-based water not rendered '+row.name);
      if(row.parent===0&&minutes!==120){
       assert.ok(row.leafPixels>0&&row.leafFrames>0&&row.leafChanged>5,'Foliage did not move '+JSON.stringify(row));
      }
     }else if(row.parent<2){
      assert.equal(row.style,'transparent-highlights');
      assert.ok(row.seeds>0,'No masked highlights '+row.name);
      assert.ok(row.alphaOnly>15,'No moving transparent highlights '+row.name);
      if(row.visibleWaves){
       // 0.40.46 measured only ~900–2200 alpha-changing pixels on calm water.
       // Require a substantially stronger signal, scaled by available seeds.
       const min=Math.min(4000,Math.max(2000,row.seeds*40));
       assert.ok(row.alphaOnly>=min,'Insufficient ripple coverage '+JSON.stringify(row));
      }
      // A calm-water overlay must not contain a full opaque copy of the
      // photo. Daytime Ros may contain the separately masked foliage layer.
      assert.ok(row.opaque<=(row.parent===0&&minutes===720?row.leafPixels+100:100),'Opaque photo overlay '+JSON.stringify(row));
     }else{assert.equal(row.style,'photo-waves');assert.ok(row.opaque>100);if(row.visibleWaves)assert.ok(row.seeds>0,'Missing enhanced waves '+row.name)}
     if(full&&viewport.width===393){
      await page.screenshot({path:path.join(output,'loc-'+String(i).padStart(2,'0')+'-'+minutes+'.jpg'),type:'jpeg',quality:80});
     }
    }
   }
  }
  if(full){
   for(const mode of ['eco','high']){
    for(const i of [0,1,2,3,4]){
     await page.evaluate(async({mode,i})=>{s.graphics=mode;travel(i);WaterFX.invalidate();await WaterFX.whenReady()},{mode,i});
     await page.waitForTimeout(180);
     const a=await page.evaluate(()=>WaterFX.debug().animationTime);await page.waitForTimeout(350);
     assert.ok(await page.evaluate(t=>WaterFX.debug().animationTime>t+.1,a),'Graphics mode stopped '+mode+' '+i);
    }
   }
  }
  if(source.includes('continuousFlow:true')&&full){
   // Compare the actual rendered canvas over a series of frames spanning
   // several of the old finite translation cycles. Detect abrupt jumps.
   for(const i of (source.includes('One-way water motion v1')?[0,1,2,3,4,18]:[0,2,3])){
    await page.evaluate(async i=>{s.graphics='auto';travel(i);s.minutes=1191;refreshScene();WaterFX.invalidate();await WaterFX.whenReady()},i);
    await page.waitForTimeout(300);
    const metrics=await page.evaluate(async()=>{
     const c=$('waterFx'),ctx=c.getContext('2d');
     const sleep=ms=>new Promise(r=>setTimeout(r,ms));
     const diffs=[];let prev=null,oldTime=0,oldSize='';
     for(let k=0;k<90;k++){
      await sleep(65);
      const w=c.width,h=c.height,key=w+':'+h,now=WaterFX.debug().animationTime;
      const img=ctx.getImageData(0,0,w,h).data;
      if(prev&&oldSize===key&&now-oldTime>.015){
       let sum=0,n=0;
       for(let y=Math.floor(h*.34);y<h*.64;y+=2)for(let x=Math.floor(w*.25);x<w*.75;x+=2){
        const p=(y*w+x)*4;
        if(img[p+3]<245||prev[p+3]<245)continue;
        sum+=Math.abs(img[p]-prev[p])+Math.abs(img[p+1]-prev[p+1])+Math.abs(img[p+2]-prev[p+2]);n++;
       }
       if(n>100)diffs.push(sum/(3*n)/Math.max(.025,now-oldTime));
      }
      prev=img;oldSize=key;oldTime=now;
     }
     const sorted=diffs.slice().sort((a,b)=>a-b);
     return {frames:sorted.length,median:sorted[Math.floor(sorted.length*.5)]||0,p95:sorted[Math.floor(sorted.length*.95)]||0,max:sorted.at(-1)||0};
    });
    console.log('CONTINUOUS_RENDER',i,JSON.stringify(metrics));
    assert.ok(metrics.frames>=35,'Insufficient rendered continuity samples '+i);
    assert.ok(metrics.max<=Math.max(60,metrics.p95*3.5+5),'Abrupt actual frame change '+i+' '+JSON.stringify(metrics));
   }
  }
  if(source.includes('directionalFlow:true')){
   const plants=rows.filter(r=>r.grassBands>0&&r.grassChanged>0);
   assert.ok(plants.length>0,'No independently moving foreground plants');
   assert.ok(rows.some(r=>r.i===0&&r.minutes===720&&(r.grassChanged>0||r.leafChanged>0)),'No foreground movement on Ros');
   console.log('PASS directional flow and foreground vegetation',JSON.stringify({flowChecks:rows.reduce((n,r)=>n+r.flowChecks,0),plantScenarios:plants.length,plantLocations:[...new Set(plants.map(r=>r.i))],ros:rows.filter(r=>r.i===0).map(r=>({minutes:r.minutes,grass:r.grassChanged,leaf:r.leafChanged}))}));
  }
  if(source.includes('Layered rain v1'))await require('./test_layered_rain.cjs').verifyRain(page,Array.from({length:20},(_,i)=>i),'Chromium-all',output);
  assert.deepEqual(errors,[]);
  assert.equal(rows.length,full?(source.includes('naturalMotion:true')?120:80):40);
  fs.writeFileSync(path.join(output,'report.json'),JSON.stringify({version:build.target,rows,errors},null,2));
  console.log('PASS water clarity',JSON.stringify({version:build.target,scenarios:rows.length,errors,minimumChanged:Math.min(...rows.map(r=>r.changed)),twilightLeaves:rows.filter(r=>r.parent===0&&r.minutes===1137).map(r=>({i:r.i,pixels:r.leafPixels,changed:r.leafChanged,frames:r.leafFrames})),nightRos:rows.filter(r=>r.parent===0&&r.minutes===120).map(r=>({i:r.i,changed:r.changed,opaque:r.opaque,seeds:r.seeds}))}));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
