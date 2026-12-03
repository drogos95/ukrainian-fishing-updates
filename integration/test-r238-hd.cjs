const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const out='/tmp/r238-hd',rows=[],errors=[];fs.mkdirSync(out,{recursive:true});
 try{
  const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:3});
  page.on('pageerror',e=>errors.push(e.message));
  await page.addInitScript(()=>{window.__fishingLabIsolated=true});
  await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
  await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='high';s.frameRate=60;render()});
  for(const i of [0,4,5,12,19]){
   await page.evaluate(async i=>{if(modal)closePanel();if(phase!=='idle')idle('');travel(i);s.minutes=720;refreshScene();WaterFX.invalidate();await WaterFX.whenReady()},i);
   await page.waitForFunction(()=>{const a=WaterFX.r238QualityAudit();return a.mode==='high'&&a.ratio>1.9&&a.canvasPixels>850000},undefined,{timeout:30000});
   for(const minute of [330,720,1140,0]){
    await page.evaluate(m=>{s.minutes=m;refreshScene();WaterFX.invalidate()},minute);
    await page.waitForTimeout(1100);
    const q=await page.evaluate(()=>({quality:WaterFX.r238QualityAudit(),plant:WaterFX.plantPerformance(),nature:WaterFX.naturePerformance(),debug:WaterFX.debug()}));
    assert.ok(q.quality.canvasPixels<=1810000&&q.quality.canvasPixels>850000,'HD raster out of range');
    assert.ok(!q.plant.fault&&!q.nature.fault&&!q.debug.leafFailed&&!q.debug.grassFailed,'render fault');
    await page.screenshot({path:out+'/scene-'+i+'-'+minute+'.png'});
    const row={i,minute,quality:q.quality,plant:q.plant,nature:q.nature};rows.push(row);console.log('R238_HD_SCENE',JSON.stringify(row));
   }
  }
  for(const mode of ['eco','auto']){
   await page.evaluate(mode=>{s.graphics=mode;WaterFX.invalidate();render()},mode);
   await page.waitForFunction(mode=>WaterFX.r238QualityAudit().mode===mode,mode,{timeout:15000});
   await page.waitForTimeout(700);
   const q=await page.evaluate(()=>WaterFX.r238QualityAudit());
   assert.ok(q.canvasPixels<=(mode==='eco'?282000:582000),mode+' raster budget');console.log('R238_RETAINED_MODE',JSON.stringify(q));
  }
  assert.deepEqual(errors,[]);console.log('R238_HD_PASS',rows.length);
 }finally{await browser.close();fs.writeFileSync(out+'/report.json',JSON.stringify({rows,errors},null,2))}
})().catch(e=>{console.error(e);process.exitCode=1});
