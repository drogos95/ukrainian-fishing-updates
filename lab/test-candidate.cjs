const {chromium,webkit}=require('/tmp/lab-test/node_modules/playwright');
const assert=require('node:assert/strict'),fs=require('node:fs');
const {execFileSync}=require('node:child_process');
const report=JSON.parse(fs.readFileSync(process.argv[3]));
(async()=>{for(const [name,type] of [['Chromium',chromium],['WebKit',webkit]]){
 const browser=await type.launch(name==='Chromium'?{executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox','--disable-dev-shm-usage']}:{});
 try{
  const ctx=await browser.newContext({viewport:{width:390,height:844},offline:true,hasTouch:true,isMobile:true});
  const p=await ctx.newPage(),errors=[];p.on('pageerror',e=>errors.push(e.message));
  await p.goto('file://'+process.argv[2],{waitUntil:'domcontentloaded',timeout:90000});
  const frame=p.frameLocator('#game');
  await frame.locator('#weatherLabVersion').waitFor({timeout:90000});
  assert.equal(await frame.locator('#weatherLabVersion').innerText(),'BETA '+report.target);
  assert.equal(await frame.locator('#weatherLabUpdate').count(),0);
  await frame.locator('#weatherLabLoc').selectOption('6');
  await frame.locator('[data-minute="120"]').click();
  await frame.locator('#weatherLabWeather').selectOption('rain');
  const f=p.frames().find(f=>f!==p.mainFrame());
  await f.waitForFunction(()=>__fishingLabReady&&__fishingLabCandidate&&s.loc===6&&s.minutes===120&&weatherState().w.rain===1);
  assert.ok(await f.evaluate(()=>__fishingLabIsolated&&typeof indexedDB==='undefined'));
  assert.ok(await f.evaluate(()=>{const xp=s.xp;
    try{
     s.xp=xpThreshold(1);checkAchievementToasts();
     s.xp=xpThreshold(100);checkAchievementToasts();
     queueAchievementToast(0);achievementToastQueue.push({unlock:true,level:100,detail:'test'});showNextAchievementToast();
     return __fishingLabQuietToasts===true&&anglerLevel()===100&&achievementToastQueue.length===0&&!achievementToastBusy&&!$('achievementToast').classList.contains('visible');
    }finally{s.xp=xp;resetAchievementToasts()}
   }),'Offline BETA laboratory must suppress synthetic level and achievement notifications');
  assert.ok(await f.evaluate(()=>{try{void parent.localStorage;return false}catch(e){return true}}));
  assert.ok(await f.evaluate(async()=>{try{await fetch('https://lab-isolation.invalid/fetch');return false}catch(e){return true}}));
  assert.deepEqual(errors,[]);
  console.log('PASS',name,'exact candidate preview, BETA isolation, offline weather controls',report.sha256);
 }finally{await browser.close()}
}})().catch(e=>{console.error(e);process.exit(1)});
