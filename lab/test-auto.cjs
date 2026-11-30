const {chromium,webkit}=require('/tmp/lab-test/node_modules/playwright');
const assert=require('node:assert/strict'),fs=require('node:fs'),http=require('node:http');
const {execFileSync}=require('node:child_process');
const latest=JSON.parse(fs.readFileSync('update.json')),version=JSON.parse(Buffer.from(latest.payload,'base64')).version;
const server=http.createServer((q,r)=>{r.setHeader('Content-Type','text/html; charset=utf-8');fs.createReadStream('/tmp/lab-fixture/old.html').pipe(r)});
(async()=>{
 await new Promise(r=>server.listen(8769,'127.0.0.1',r));
 try{for(const [name,type] of [['Chromium',chromium],['WebKit',webkit]]){
  const browser=await type.launch(name==='Chromium'?{executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox','--disable-dev-shm-usage']}:{});
  try{
   const context=await browser.newContext({viewport:{width:390,height:844},hasTouch:true,isMobile:true});
   let mode='bad',downloads=0;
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
   await f.waitForFunction(()=>WaterFX.debug().rainDepth.level>.75);
   await frame.locator('#weatherLabWeather').selectOption('fog');assert.equal(await f.evaluate(()=>weatherState().w.fog),1);
   assert.deepEqual(errors,[]);
   console.log('PASS',name,'signed update, invalid signature and corrupted file rejection, persistent offline fallback, weather controls and storage isolation');
   await context.close();
   const local=await browser.newContext({offline:true,viewport:{width:390,height:844}});
   const p=await local.newPage();await p.goto('file:///tmp/weather-lab/ukrainian-fishing-lab-auto.html',{waitUntil:'domcontentloaded'});
   await p.frameLocator('#game').locator('#weatherLabVersion').waitFor({timeout:90000});
   assert.equal(await p.frameLocator('#game').locator('#weatherLabVersion').innerText(),version);
   console.log('PASS',name,'standalone HTML opens offline with embedded latest release');
  }finally{await browser.close()}
 }}finally{server.close()}
})().catch(e=>{console.error(e);process.exit(1)});
