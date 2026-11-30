const {chromium,webkit}=require('/tmp/lab-test/node_modules/playwright');
const assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
(async()=>{for(const [name,type] of [['Chromium',chromium],['WebKit',webkit]]){
 const browser=await type.launch(name==='Chromium'?{executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox','--disable-dev-shm-usage']}:{});
 try{
  const context=await browser.newContext({viewport:{width:390,height:844},hasTouch:true,isMobile:true,offline:true});
  const page=await context.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.goto('file:///tmp/weather-lab/ukrainian-fishing-lab-0.42.1.html',{waitUntil:'domcontentloaded',timeout:90000});
  const frame=page.frameLocator('#game');await frame.locator('#weatherLabLoc').waitFor({timeout:60000});
  assert.equal(await frame.locator('#weatherLabLoc option').count(),20);
  await frame.locator('#weatherLabLoc').selectOption('6');
  await frame.locator('[data-minute="120"]').click();
  await frame.locator('#weatherLabWeather').selectOption('rain');
  const f=page.frames().find(f=>f!==page.mainFrame());
  await f.waitForFunction(()=>__fishingLabReady&&s.loc===6&&s.minutes===120&&weatherState().w.rain===1);
  assert.ok(await f.evaluate(()=>__fishingLabIsolated&&typeof indexedDB==='undefined'));
  await f.waitForFunction(()=>WaterFX.debug().rainDepth.level>.75);
  await frame.locator('#weatherLabWeather').selectOption('fog');
  assert.equal(await f.evaluate(()=>weatherState().w.fog),1);
  await frame.locator('[data-minute="720"]').click();assert.equal(await f.evaluate(()=>s.minutes),720);
  await frame.locator('#weatherLabHide').click();assert.ok(await frame.locator('#weatherLabPanel').isHidden());
  assert.deepEqual(errors,[]);
  console.log('PASS',name,'offline exact game, 20 locations, time and rain/fog controls, isolated storage');
 }finally{await browser.close()}
}})().catch(e=>{console.error(e);process.exit(1)});
