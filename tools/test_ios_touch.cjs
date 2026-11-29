const {chromium,webkit}=require('/tmp/fish-tests/node_modules/playwright');
const assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
const {pathToFileURL}=require('node:url');
(async()=>{
 for(const [name,type] of [['Chromium',chromium],['WebKit',webkit]]){
  const browser=await type.launch(name==='Chromium'?{executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox','--disable-dev-shm-usage']}:{});
  try{
   const page=await browser.newPage({viewport:{width:390,height:844},hasTouch:true,isMobile:true});
   const errors=[];page.on('pageerror',e=>errors.push(e.message));
   await page.goto(pathToFileURL('/tmp/fish-candidate/game.html').href,{waitUntil:'load',timeout:90000});
   await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:60000});
   await page.evaluate(()=>{$('intro').style.display='none';if(modal)closePanel();s.spinMode=s.feederMode=false;travel(0);render()});
   const css=await page.evaluate(()=>{const e=$('msg'),c=getComputedStyle(e),r=getComputedStyle($('reel'));const f=document.createElement('textarea');$('app').append(f);const editable=getComputedStyle(f).userSelect;f.remove();return [c.userSelect,c.webkitUserSelect,r.touchAction,editable]});
   assert.ok(css[0]==='none'||css[1]==='none',name+' selection style '+css);
   assert.equal(css[2],'none');assert.equal(css[3],'text');
   for(const type of ['selectstart','contextmenu','dragstart'])assert.equal(await page.evaluate(type=>$('msg').dispatchEvent(new Event(type,{bubbles:true,cancelable:true})),type),false);
   for(const mode of ['float','spin','feeder']){
    for(let repeat=0;repeat<2;repeat++){
     await page.evaluate(mode=>{
      if(modal)closePanel();if(phase!=='idle')idle('');s.spinMode=mode==='spin';s.feederMode=mode==='feeder';render();
      target=fish.find(f=>f.permit!=='trash'&&Number.isFinite(f.avg)&&f.avg>0);weight=Math.min(.15,target.avg);x=.5;y=.60;castHabitat=bottomAt(x,y);phase='bite';biteAt=performance.now();syncBiteHUD();deferFishingRig();
     },mode);
     await page.locator('#reel').waitFor({state:'visible'});
     const before=await page.evaluate(()=>{const el=$('reel');el.dispatchEvent(new PointerEvent('pointerdown',{pointerType:'touch',pointerId:7,isPrimary:true,button:0,bubbles:true,cancelable:true}));return {phase,hold,remaining:fightMotion?.remaining}});
     assert.equal(before.phase,'fight');assert.equal(before.hold,true);assert.ok(Number.isFinite(before.remaining));
     // Verify the live game advances while held, rather than just the button animation.
     await page.waitForFunction(initial=>phase==='fight'&&Number.isFinite(fightMotion?.remaining)&&Math.abs(fightMotion.remaining-initial)>0.00001,before.remaining,{timeout:5000});
     await page.evaluate(repeat=>{const el=repeat?$('reel'):window;el.dispatchEvent(new PointerEvent(repeat?'lostpointercapture':'pointercancel',{pointerType:'touch',pointerId:7,isPrimary:true,bubbles:true}))},repeat);
     assert.equal(await page.evaluate(()=>hold),false);
     await page.evaluate(()=>{$('reel').dispatchEvent(new PointerEvent('pointerdown',{pointerType:'touch',pointerId:8,isPrimary:true,button:0,bubbles:true,cancelable:true}))});
     assert.equal(await page.evaluate(()=>hold),true);
     await page.evaluate(()=>window.dispatchEvent(new PointerEvent('pointerup',{pointerType:'touch',pointerId:8,isPrimary:true,bubbles:true})));
     assert.equal(await page.evaluate(()=>hold),false);
     await page.evaluate(()=>idle(''));
    }
   }
   assert.deepEqual(errors,[]);console.log('PASS',name,'selection, editable fields, repeat reel touch, live fight movement, cancellation, capture loss and release');
  }finally{await browser.close()}
 }
})().catch(e=>{console.error(e);process.exit(1)});
