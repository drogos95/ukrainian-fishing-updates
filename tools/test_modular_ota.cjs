const {chromium}=require('/tmp/fish-tests/node_modules/playwright');
const fs=require('node:fs'),assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
(async()=>{
 const meta=JSON.parse(fs.readFileSync('/tmp/modular-ota/manifest-test-only.json'));
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox','--disable-dev-shm-usage']});
 try{
 const context=await browser.newContext({viewport:{width:390,height:844},hasTouch:true,isMobile:true});
 const page=await context.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));
 const url='https://appassets.androidplatform.net/game.html';
 let old=true,fail=true,offline=false,requests=[];
 await context.route(url,route=>route.fulfill({path:old?'game-0.42.7.html':'/tmp/modular-ota/game.html',contentType:'text/html; charset=utf-8'}));
 await context.route('https://raw.githubusercontent.com/drogos95/ukrainian-fishing-updates/lab-modular-ota/packs/**',async route=>{
  const key=route.request().url().split('/').pop();requests.push(key);
  if(offline)return route.abort();
  const data=fs.readFileSync('/tmp/modular-ota/packs/'+key);
  if(fail&&key===meta.parts[1].sha+'.bin'){const corrupted=Buffer.from(data);corrupted[0]^=1;return route.fulfill({body:corrupted,headers:{'access-control-allow-origin':'*'},contentType:'application/octet-stream'});}
  return route.fulfill({body:data,headers:{'access-control-allow-origin':'*'},contentType:'application/octet-stream'});
 });
 await page.goto(url,{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:60000});
 const before=await page.evaluate(async()=>{s.money=12345;s.xp=1234;save();await autoSaveWrite;return {money:s.money,xp:s.xp,raw:localStorage.getItem('uaFish036Main')};});
 assert(before.raw);
 old=false;await page.reload({waitUntil:'domcontentloaded'});
 await page.locator('#otaRetry').waitFor({state:'visible',timeout:120000});
 assert.match(await page.locator('#otaError').innerText(),/Контрольна сума/);
 // The outgoing game performs a normal final save on pagehide, refreshing _savedAt.
 const afterFailure=await page.evaluate(()=>localStorage.getItem('uaFish036Main'));
 const normalize=raw=>{const v=JSON.parse(raw);delete v._savedAt;return v;};
 assert.deepEqual(normalize(afterFailure),normalize(before.raw),'failed resource must not modify gameplay progress');
 console.log('CORRUPT_PART_REJECTED_SAVE_UNCHANGED');
 fail=false;requests=[];await page.locator('#otaRetry').click();
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:180000});
 assert(!requests.includes(meta.parts[0].sha+'.bin'),'already verified chunk was not reused');
 assert.deepEqual(await page.evaluate(()=>({money:s.money,xp:s.xp})),{money:before.money,xp:before.xp});
 await page.waitForFunction(()=>!!document.getElementById('androidShellMenu')&&!!window.fishUpdateUI,undefined,{timeout:15000});
 assert.equal(await page.evaluate(()=>location.href),url);
 await page.evaluate(async()=>{s.money=23456;save();await autoSaveWrite;});
 offline=true;requests=[];await page.reload({waitUntil:'domcontentloaded'});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:120000});
 assert.equal(requests.length,0,'offline boot requested network packs');
 assert.equal(await page.evaluate(()=>s.money),23456);
 assert.deepEqual(errors,[],'uncaught game errors');
 console.log('MODULAR_OTA_PASS: corrupt chunk rejected, old progress unchanged, retry resumes verified parts, full game restored, native menu recovered, offline reload preserved progress');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exit(1)});
