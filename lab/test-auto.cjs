const {chromium,webkit}=require('/tmp/lab-test/node_modules/playwright');
const assert=require('node:assert/strict'),fs=require('node:fs'),http=require('node:http');
const {execFileSync}=require('node:child_process');
const crypto=require('node:crypto');
const latest=JSON.parse(fs.readFileSync('update.json')),version=JSON.parse(Buffer.from(latest.payload,'base64')).version;
const server=http.createServer((q,r)=>{r.setHeader('Content-Type','text/html; charset=utf-8');fs.createReadStream('/tmp/lab-fixture/old.html').pipe(r)});
(async()=>{
 await new Promise(r=>server.listen(8769,'127.0.0.1',r));
 try{for(const [name,type] of [['Chromium',chromium],['WebKit',webkit]]){
  const browser=await type.launch(name==='Chromium'?{executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox','--disable-dev-shm-usage']}:{});
  try{
   const context=await browser.newContext({viewport:{width:390,height:844},hasTouch:true,isMobile:true});
   let mode='bad',downloads=0,betaMode='good',betaRevision=1,betaDownloads=0,escapedRequests=0;
   const game=fs.readFileSync('game-'+version+'.html');const hash=crypto.createHash('sha256').update(game).digest('hex');
   const betaUrl='https://raw.githubusercontent.com/drogos95/ukrainian-fishing-updates/lab-beta/';
   await context.route('https://lab-isolation.invalid/**',r=>{escapedRequests++;return r.abort()});
   await context.route(betaUrl+'**',async r=>{
    if(mode==='offline')return r.abort();const headers={'access-control-allow-origin':'*'};
    if(r.request().url().includes('manifest.json'))return r.fulfill({headers,json:{channel:'beta',version:'99.0.1',base:version,revision:betaRevision,run_id:100+betaRevision,source_commit:'a'.repeat(40),sha256:hash,url:betaMode==='wrong-url'?'https://lab-isolation.invalid/game.html':betaUrl+'game-'+hash+'.html'}});
    betaDownloads++;return r.fulfill({headers,body:betaMode==='corrupt'?'corrupt':game});
   });
   await context.route('https://raw.githubusercontent.com/drogos95/ukrainian-fishing-updates/main/**',async r=>{
    const url=r.request().url(),headers={'access-control-allow-origin':'*'};
    if(mode==='offline')return r.abort();
    if(url.includes('update.json'))return r.fulfill({headers,json:mode==='bad'?{...latest,signature:'AAAA'}:latest});
    downloads++;return r.fulfill({headers,body:mode==='corrupt'?'corrupt':fs.readFileSync('game-'+version+'.html')});
   });
   const page=await context.newPage(),errors=[];page.on('pageerror',e=>errors.push(e.message));
   await page.goto('http://127.0.0.1:8769/',{waitUntil:'domcontentloaded'});
   const frame=page.frameLocator('#game');
   const wait=async v=>{await frame.locator('#weatherLabVersion').waitFor({timeout:90000});await page.waitForFunction(v=>active?.version===v&&!busy,v,{timeout:90000});assert.equal(await frame.locator('#weatherLabVersion').innerText(),v)};
   await wait('0.42.1');assert.equal(downloads,0);
   mode='corrupt';await frame.locator('#weatherLabUpdate').click();await page.waitForFunction(()=>!busy);await wait('0.42.1');assert.equal(downloads,1);
   mode='good';await frame.locator('#weatherLabUpdate').click();await wait(version);assert.equal(downloads,2);
   assert.ok(await page.evaluate(async()=>!!await cached()));
   mode='offline';await page.reload({waitUntil:'domcontentloaded'});await wait(version);
   assert.equal(await frame.locator('#weatherLabLoc option').count(),20);
   await frame.locator('#weatherLabLoc').selectOption('6');await frame.locator('[data-minute="120"]').click();await frame.locator('#weatherLabWeather').selectOption('rain');
   const f=page.frames().find(f=>f!==page.mainFrame());await f.waitForFunction(()=>__fishingLabReady&&s.loc===6&&s.minutes===120&&weatherState().w.rain===1);
   assert.ok(await f.evaluate(()=>__fishingLabIsolated&&typeof indexedDB==='undefined'));
   assert.ok(await f.evaluate(()=>{const xp=s.xp;
    try{
     s.xp=xpThreshold(1);checkAchievementToasts();
     s.xp=xpThreshold(100);checkAchievementToasts();
     queueAchievementToast(0);achievementToastQueue.push({unlock:true,level:100,detail:'test'});showNextAchievementToast();
     return __fishingLabQuietToasts===true&&anglerLevel()===100&&achievementToastQueue.length===0&&!achievementToastBusy&&!$('achievementToast').classList.contains('visible');
    }finally{s.xp=xp;resetAchievementToasts()}
   }),'Stable laboratory toast queue must stay empty');
   await f.waitForFunction(()=>WaterFX.debug().rainDepth.level>.75);
   await frame.locator('#weatherLabWeather').selectOption('fog');assert.equal(await f.evaluate(()=>weatherState().w.fog),1);
   mode='good';await page.evaluate(()=>localStorage.setItem('production-sentinel','outside-lab'));
   assert.equal(await f.evaluate(()=>localStorage.getItem('production-sentinel')),null);
   assert.ok(await f.evaluate(()=>{try{void parent.localStorage;return false}catch(e){return true}}));
   await f.evaluate(async()=>{localStorage.setItem('test-only','stable');try{await fetch('https://lab-isolation.invalid/fetch');throw Error('escaped')}catch(e){if(e.message==='escaped')throw e}});assert.equal(escapedRequests,0);
   await page.locator('#beta').click();await page.waitForFunction(()=>active?.channel==='beta'&&active.revision===1&&!busy);assert.equal(await frame.locator('#weatherLabVersion').innerText(),'BETA 99.0.1 · r1');
   const bf=page.frames().find(f=>f!==page.mainFrame());assert.ok(await bf.evaluate(()=>{const xp=s.xp;
    try{
     s.xp=xpThreshold(1);checkAchievementToasts();
     s.xp=xpThreshold(100);checkAchievementToasts();
     queueAchievementToast(0);achievementToastQueue.push({unlock:true,level:100,detail:'test'});showNextAchievementToast();
     return __fishingLabQuietToasts===true&&anglerLevel()===100&&achievementToastQueue.length===0&&!achievementToastBusy&&!$('achievementToast').classList.contains('visible');
    }finally{s.xp=xp;resetAchievementToasts()}
   }),'BETA laboratory toast queue must stay empty');assert.equal(await bf.evaluate(()=>localStorage.getItem('test-only')),null);await bf.evaluate(()=>localStorage.setItem('test-only','beta'));assert.equal(betaDownloads,1);
   betaRevision=2;betaMode='wrong-url';await page.locator('#refresh').click();await page.waitForFunction(()=>!busy);assert.equal(await page.evaluate(()=>active.revision),1);assert.equal(betaDownloads,1);assert.equal(escapedRequests,0);
   betaMode='corrupt';await page.locator('#refresh').click();await page.waitForFunction(()=>!busy);assert.equal(await page.evaluate(()=>active.revision),1);assert.equal(betaDownloads,2);
   betaMode='good';await page.locator('#refresh').click();await page.waitForFunction(()=>active?.revision===2&&!busy);assert.equal(betaDownloads,3);assert.equal(await frame.locator('#weatherLabVersion').innerText(),'BETA 99.0.1 · r2');
   assert.ok(await page.evaluate(async()=>!!await cached('stable')&&!!await cached('beta')));
   mode='offline';await page.locator('#stable').click();await wait(version);assert.equal(await page.evaluate(()=>active.channel),'stable');
   assert.equal(await page.frames().find(f=>f!==page.mainFrame()).evaluate(()=>localStorage.getItem('test-only')),null);
   await page.locator('#beta').click();await page.waitForFunction(()=>active?.channel==='beta'&&active.revision===2&&!busy);
   assert.equal(await page.evaluate(()=>localStorage.getItem('production-sentinel')),'outside-lab');
   assert.deepEqual(errors,[]);
   console.log('PASS',name,'signed stable, same-version beta revisions, separate offline caches, corrupt/foreign URL rejection, sandbox and network isolation');
   await context.close();
   const local=await browser.newContext({offline:true,viewport:{width:390,height:844}});
   const p=await local.newPage();await p.goto('file:///tmp/weather-lab/ukrainian-fishing-lab-auto.html',{waitUntil:'domcontentloaded'});
   await p.frameLocator('#game').locator('#weatherLabVersion').waitFor({timeout:90000});
   assert.equal(await p.frameLocator('#game').locator('#weatherLabVersion').innerText(),version);
   console.log('PASS',name,'standalone HTML opens offline with embedded latest release');
  }finally{await browser.close()}
 }}finally{server.close()}
})().catch(e=>{console.error(e);process.exit(1)});
