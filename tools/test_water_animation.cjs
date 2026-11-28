const {chromium}=require('/tmp/fish-tests/node_modules/playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {execFileSync}=require('node:child_process');
(async()=>{
 const source=fs.readFileSync('/tmp/fish-candidate/game.html','utf8');
 if(!source.includes('function calmSurface(')&&!source.includes('naturalMotion:true')){console.log('Water clarity regression not applicable');return}
 const build=JSON.parse(fs.readFileSync('/tmp/fish-candidate/report.json'));
 const full=['0.40.46','0.40.47','0.40.48'].includes(build.target);
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const rows=[],errors=[];
 const output='/tmp/water-clarity';fs.mkdirSync(output,{recursive:true});
 try{
  const page=await browser.newPage({viewport:{width:393,height:852},hasTouch:true,isMobile:true,deviceScaleFactor:1});
  page.on('pageerror',e=>errors.push(e.message));
  page.on('console',m=>{if(m.type()==='warning'&&/Water rendering recovery|Ros leaves disabled/.test(m.text()))errors.push(m.text())});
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
      function snap(){return {debug:WaterFX.debug(),w:canvas.width,h:canvas.height,p:ctx.getImageData(0,0,canvas.width,canvas.height).data,leaf:WaterFX.leafSnapshot?.()}}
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
      return {leafChanged,naturalMotion:b.debug.naturalMotion===true,leafFrames:b.debug.leafFrames-a.debug.leafFrames,i,name:locs[i].name||locs[i].n||String(locs[i][0]||i),parent:parentWater(i),minutes,w:b.w,h:b.h,visible,opaque,changed,alphaOnly,dt:b.debug.animationTime-a.debug.animationTime,style:b.debug.surfaceStyle,seeds:b.debug.surfaceSeeds,leafFailed:b.debug.leafFailed,leafPixels:b.debug.leafPixels,quality:b.debug.qualityFactor,visibleWaves:b.debug.visibleWaves===true};
     },{i,minutes});
     row.viewport=viewport;rows.push(row);console.log('WATER_CLARITY',JSON.stringify(row));
     assert.ok(row.dt>.1,'Clock stopped '+row.name);
     assert.ok(row.visible>0&&row.changed>25,'Water motion not visible '+JSON.stringify(row));
     assert.equal(row.leafFailed,false);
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
  assert.deepEqual(errors,[]);
  assert.equal(rows.length,full?(source.includes('naturalMotion:true')?120:80):40);
  fs.writeFileSync(path.join(output,'report.json'),JSON.stringify({version:build.target,rows,errors},null,2));
  console.log('PASS water clarity',JSON.stringify({version:build.target,scenarios:rows.length,errors,minimumChanged:Math.min(...rows.map(r=>r.changed)),twilightLeaves:rows.filter(r=>r.parent===0&&r.minutes===1137).map(r=>({i:r.i,pixels:r.leafPixels,changed:r.leafChanged,frames:r.leafFrames})),nightRos:rows.filter(r=>r.parent===0&&r.minutes===120).map(r=>({i:r.i,changed:r.changed,opaque:r.opaque,seeds:r.seeds}))}));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
