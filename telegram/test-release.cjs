const assert=require('node:assert/strict');
const {chromium}=require('playwright-core');
const fs=require('node:fs');
const path=require('node:path');
const origin='https://fish.test';
const dist=process.argv[2];
const mock=id=>`
 const events={};
 const back={visible:false,onClick(cb){this.press=cb},show(){this.visible=true},hide(){this.visible=false}};
 window.Telegram={WebApp:{initData:'fake-local-test',initDataUnsafe:{user:{id:${id}}},isVersionAtLeast(){return true},
 viewportHeight:innerHeight,safeAreaInset:{top:10,bottom:8},contentSafeAreaInset:{top:12},BackButton:back,
 expand(){},disableVerticalSwipes(){},ready(){this.started=true},onEvent(k,fn){events[k]=fn},events}};
`;
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME_BIN||'/usr/bin/chromium',args:['--no-sandbox','--disable-dev-shm-usage']});
 try{
  const page=await browser.newPage({viewport:{width:393,height:852},hasTouch:true,isMobile:true});
  const errors=[],requests=[];
  page.on('pageerror',e=>{console.error('JS:',e.message.slice(0,160));errors.push(e.message)});
  let user=101;
  await page.route('**/*',route=>{
   const url=new URL(route.request().url());
   if(url.origin==='https://telegram.org'&&url.pathname==='/js/telegram-web-app.js')
    return route.fulfill({contentType:'text/javascript',body:mock(user)});
   if(url.origin===origin&&/^\/(index\.html|photos-[0-9a-f]+\.js)$/.test(url.pathname))
    return route.fulfill({path:path.join(dist,url.pathname)});
   if(url.pathname.startsWith('/api/'))requests.push(url.pathname);
   return route.abort();
  });
  async function boot(){
   await page.goto(origin+'/index.html',{waitUntil:'domcontentloaded'});
   await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady&&window.Telegram?.WebApp?.started,null,{timeout:15000});
   assert(await page.evaluate(()=>SAVE_KEY===window.fishingProfile+'uaFish036Main'));
  }
  page.setDefaultTimeout(7000);
  await boot();
  const initial=await page.evaluate(()=>s.money);
  const a=await page.locator('#app').boundingBox();
  console.log('Viewport',a,await page.evaluate(()=>[innerWidth,innerHeight,Telegram.WebApp.viewportHeight]));
  assert(a.y>=21&&a.y+a.height<=845,JSON.stringify(a));
  await page.locator('#tgRankingButton').tap();
  await page.locator('#tgPlayerDialog[open]').waitFor();
  assert.match(await page.locator('#tgPlayerDialog').innerText(),/Рекорди за видами/);
  await page.waitForFunction(()=>Telegram.WebApp.BackButton.visible);
  await page.evaluate(()=>Telegram.WebApp.BackButton.press());
  await page.locator('#tgPlayerDialog').waitFor({state:'hidden'});
  await page.locator('#tgImportButton').tap();
  await page.locator('#tgPlayerDialog input').setInputFiles({name:'bad.json',mimeType:'application/json',buffer:Buffer.from('{}')});
  await page.locator('#tgPlayerDialog .tgStack button').first().tap();
  await page.waitForFunction(()=>document.querySelector('#tgPlayerDialog .tgStatus').textContent.length>0);
  assert.equal(await page.evaluate(()=>s.money),initial);
  await page.waitForFunction(()=>Telegram.WebApp.BackButton.visible);
  await page.evaluate(()=>Telegram.WebApp.BackButton.press());
  await page.locator('[data-home="shop"]').tap();
  await page.locator('#overlay.open').waitFor();
  await page.waitForFunction(()=>Telegram.WebApp.BackButton.visible);
  await page.evaluate(()=>Telegram.WebApp.BackButton.press());
  await page.locator('#intro').waitFor({state:'visible'});
  await page.locator('#start').tap();
  await page.locator('#intro').waitFor({state:'hidden'});
  if(await page.locator('#tutorialLater').isVisible())await page.locator('#tutorialLater').tap();
  const point=await page.evaluate(()=>{
    const scene=document.querySelector('#scene'),r=scene.getBoundingClientRect();
    for(let v=.72;v>.25;v-=.04)for(let u=.2;u<.86;u+=.055){
      const x=r.width*u,y=r.height*v;
      if(floatCastAllowed(u,v)&&!Tackle3D.hitTest(x,y,rigGeometry)&&scene.contains(document.elementFromPoint(r.x+x,r.y+y)))return [r.x+x,r.y+y];
    }
  });
  assert(point,'No accessible water found');
  await page.touchscreen.tap(...point);
  const afterCast=await page.evaluate(()=>[phase,notice]);
  assert(['wait','bite'].includes(afterCast[0]),JSON.stringify(afterCast));
  console.log('PASS touch cast',afterCast[0]);
  console.log('PASS phone UI: records, bad import, shop, Back, start');
  await page.evaluate(async()=>{
   s.money+=321;
   TelegramLocalCatch({id:1,n:'Тест'},2,{parts:[]});
   Telegram.WebApp.events.deactivated();
   await autoSaveWrite;
   if(!window.ufInactive||backgroundAt===null)throw Error('did not pause');
   Telegram.WebApp.events.activated();
   if(window.ufInactive||backgroundAt!==null)throw Error('did not resume');
  });
  async function state(){return page.evaluate(async()=>[s.money,JSON.parse(localStorage.getItem(fishingProfile+'landed-v1')||'[]').length,(await openAutoSaveDb()).name])}
  assert.deepEqual(await state(),[initial+321,1,'uf2d:tg-101:uaFishProgress']);
  user=202;
  await page.setViewportSize({width:320,height:568});
  await boot();
  assert.deepEqual(await state(),[initial,0,'uf2d:tg-202:uaFishProgress']);
  await page.locator('#tgRankingButton').tap();
  await page.locator('#tgPlayerDialog .tgHead button').tap();
  await page.evaluate(()=>{const t=Telegram.WebApp;t.viewportHeight=480;t.events.viewportChanged();});
  assert.equal(Math.round((await page.locator('#app').boundingBox()).height),450);
  user=101;
  await boot();
  assert.deepEqual(await state(),[initial+321,1,'uf2d:tg-101:uaFishProgress']);
  assert.deepEqual(requests,[]);assert.deepEqual(errors,[]);
  console.log('PASS 320x568, resize, pause, two Telegram profiles and restored local progress, no backend calls');
 }finally{await browser.close()}
})().catch(e=>{console.error((e.stack||String(e)).slice(0,1100));process.exitCode=1});
