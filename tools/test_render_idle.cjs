const {chromium}=require('/tmp/fish-tests/node_modules/playwright');
const assert=require('node:assert/strict'), fs=require('node:fs'),path=require('node:path');
const {execFileSync}=require('node:child_process'),{pathToFileURL}=require('node:url');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const result={};
 // Measure the original renderer with the same counter, without changing its scheduling.
 const baseline=path.resolve('game-0.42.8.html');
 const instrumented=path.resolve('game-0.42.8-instrumented.html');
 let source=fs.readFileSync(baseline,'utf8');
 const draw=/\bfunction\s+draw\s*\(\s*dt(?:\s*=\s*[^)\n]+)?\s*\)\s*\{/g;
 const debug=/\banimationTime\s*:\s*t\b/g;
 assert.equal([...source.matchAll(draw)].length,1);
 assert.equal([...source.matchAll(debug)].length,1);
 source=source.replace(draw,m=>'let menuRasterDrawn=0,menuRasterSkipped=0;\n'+m+'\nmenuRasterDrawn++;\n');
 source=source.replace(debug,'menuRasterDrawn,menuRasterSkipped,animationTime:t');
 fs.writeFileSync(instrumented,source);
 source=null;
 try{
  for(const [label,file] of [['before',instrumented],['after','/tmp/fish-candidate/game.html']]){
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
   assert.equal(typeof b.water.menuRasterDrawn,'number');
   assert.equal(typeof b.water.menuRasterSkipped,'number');
   result[label]={menuAnimationSeconds:b.water.animationTime-a.water.animationTime,skipped:b.water.menuRasterSkipped-a.water.menuRasterSkipped,drawsDuringMenu:b.water.menuRasterDrawn-a.water.menuRasterDrawn,drawsAfterClose:c.menuRasterDrawn-b.water.menuRasterDrawn,pausedAtStart:a.water.paused,pausedAtEnd:b.water.paused,errors};
   console.log('MENU_RASTER_SAMPLE',label,JSON.stringify(result[label]));
   assert.ok(result[label].drawsAfterClose>0,'Scene raster did not resume');
   assert.deepEqual(errors,[]);
   await page.close();
  }
  fs.mkdirSync('/tmp/keepnet-performance',{recursive:true});
  fs.writeFileSync('/tmp/keepnet-performance/render-idle.json',JSON.stringify(result,null,2));
  console.log('MENU_RASTER_BEFORE_AFTER',JSON.stringify(result));
  assert.ok(result.after.drawsDuringMenu<=2,'Scene raster still running behind an idle menu');
  if(result.before.drawsDuringMenu<=2)console.log('Baseline already pauses scene raster in menus; no incremental saving demonstrated.');
  else assert.ok(result.after.drawsDuringMenu<result.before.drawsDuringMenu,'No reduction in menu raster work');
 }finally{await browser.close();fs.rmSync(instrumented,{force:true})}
})().catch(e=>{console.error(e);process.exit(1)});
