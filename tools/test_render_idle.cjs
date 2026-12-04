const {chromium}=require('/tmp/fish-tests/node_modules/playwright');
const assert=require('node:assert/strict'), fs=require('node:fs'),path=require('node:path');
const {execFileSync}=require('node:child_process'),{pathToFileURL}=require('node:url');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const result={};
 try{
  for(const [label,file] of [['before',path.resolve('game-0.42.8.html')],['after','/tmp/fish-candidate/game.html']]){
   const page=await browser.newPage({viewport:{width:393,height:852},deviceScaleFactor:2,hasTouch:true,isMobile:true});
   const errors=[];page.on('pageerror',e=>errors.push(e.message));
   await page.goto(pathToFileURL(file).href,{waitUntil:'load',timeout:90000});
   await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
   await page.evaluate(async()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();if(phase!=='idle')idle('');s.xp=xpThreshold(100);s.money=1000000;s.graphics='auto';travel(0);render();await WaterFX.whenReady()});
   await page.waitForTimeout(500);
   await page.evaluate(()=>showPanel('loc'));
   await page.waitForTimeout(500);
   const a=await page.evaluate(()=>({water:WaterFX.debug(),money:s.money,xp:s.xp,bag:JSON.stringify(s.bag),modal,phase}));
   assert.equal(a.modal,'loc');assert.equal(a.phase,'idle');
   await page.waitForTimeout(1500);
   const b=await page.evaluate(()=>({water:WaterFX.debug(),money:s.money,xp:s.xp,bag:JSON.stringify(s.bag)}));
   assert.equal(a.money,b.money);assert.equal(a.xp,b.xp);assert.equal(a.bag,b.bag);
   await page.evaluate(()=>closePanel());
   await page.waitForFunction(t=>WaterFX.debug().animationTime>t+.15,b.water.animationTime,{timeout:10000});
   const c=await page.evaluate(()=>WaterFX.debug());
   if(label==='after'){
    assert.equal(typeof b.water.menuRasterSkipped,'number');
    assert.ok(b.water.menuRasterSkipped>a.water.menuRasterSkipped,'Idle menu did not skip scheduled raster work');
    assert.ok(b.water.menuRasterDrawn-a.water.menuRasterDrawn<=2,'Scene raster still running behind an idle menu');
    assert.ok(c.menuRasterDrawn>b.water.menuRasterDrawn,'Scene raster did not resume');
    assert.equal(c.menuRasterSkipped,b.water.menuRasterSkipped,'Renderer should resume after closing menu');
   }
   assert.deepEqual(errors,[]);
   result[label]={menuAnimationSeconds:b.water.animationTime-a.water.animationTime,skipped:b.water.menuRasterSkipped??null,drawsDuringMenu:label==='after'?b.water.menuRasterDrawn-a.water.menuRasterDrawn:null,animationResumed:true,errors};
   await page.close();
  }
  fs.mkdirSync('/tmp/keepnet-performance',{recursive:true});
  fs.writeFileSync('/tmp/keepnet-performance/render-idle.json',JSON.stringify(result,null,2));
  console.log('MENU_RASTER_BEFORE_AFTER',JSON.stringify(result));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
