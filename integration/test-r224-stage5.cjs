const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage','--autoplay-policy=no-user-gesture-required']});
 const errors=[];
 try{
 const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 page.on('pageerror',e=>errors.push(e.message));await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
 await page.evaluate(async()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;for(const k of Object.keys(gear)){s.owned[k]=gear[k].map((_,i)=>i);s.items[k]=0;s.wear[k]=100;s.condition[k]={}}s.spinOwned=spinRods.map((_,i)=>i);s.spinWear=spinRods.map(()=>100);s.feederOwned=feederRods.map((_,i)=>i);s.feederWear=feederRods.map(()=>100);s.basketOwned=baskets.map((_,i)=>i);s.spinKit={reel:0,line:0};s.feederKit={reel:0,line:0,hook:0};s.bait=Object.fromEntries(baits.map(([n])=>[n,100]));s.groundbait=feeds.map(()=>1000);s.lureStock=spinLures.map(()=>100);s.feederMode=s.spinMode=false;render();await LakeAudio.unlock();setAudioVolume('effectsVolume',.75);LakeAudio.update()});
 await page.waitForFunction(()=>R224WildlifeAudio.debug().engine?.state==='running');
 const splash=await page.evaluate(async()=>{
 const before=R224WildlifeAudio.debug().tackleCount.splash;
 x=.15;y=.75;__r224SplashProbe();const left=R224WildlifeAudio.debug().lastTackle;
 await new Promise(r=>setTimeout(r,500));
 x=.85;y=.45;__r224SplashProbe();const right=R224WildlifeAudio.debug().lastTackle;
 const after=R224WildlifeAudio.debug().tackleCount.splash;
 const reel=__r224ReelAudioProbe();
 setAudioVolume('effectsVolume',0);__r224SplashProbe();const muted=R224WildlifeAudio.debug();
 setAudioVolume('effectsVolume',.75);
 return {before,after,left,right,reel,muted};
 });
 assert.equal(splash.after-splash.before,2);
 assert.equal(splash.left.name,'splash');assert.equal(splash.right.name,'splash');
 assert.ok(splash.left.pan<0&&splash.right.pan>0&&splash.left.depth>splash.right.depth);
 assert.equal(splash.muted.tackleCount.splash,splash.after);
 assert.equal(splash.muted.engine.volume.tackle,0);
 assert.equal(splash.reel.duration,2);assert.equal(splash.reel.rate,24000);assert.equal(splash.reel.loop,true);
 const cast=await page.evaluate(async()=>{
 if(modal)closePanel();if(phase!=='idle')idle('');
 s.spinMode=false;s.feederMode=true;s.basket=0;s.feederRod=feederRods.findIndex((_,j)=>basketFits(0,j));s.feedMix=0;
 const pt=(()=>{for(let yy=.86;yy>.10;yy-=.03)for(let xx=.15;xx<.86;xx+=.045)if(waterAt(xx,yy)&&castDistance(xx,yy)<=14+feederRods[s.feederRod][2]*.38)return [xx,yy]})();
 if(!pt)throw Error('No feeder cast point');
 const bait=baits.find(([n])=>{s.selected=n;return currentBaitPool().length>0});s.selected=bait[0];render();
 const before=R224WildlifeAudio.debug().tackleCount.cast;
 const rect=$('scene').getBoundingClientRect();$('scene').dispatchEvent(new PointerEvent('pointerdown',{clientX:rect.left+pt[0]*rect.width,clientY:rect.top+pt[1]*rect.height,isPrimary:true,pointerId:1,bubbles:true,cancelable:true}));
 if(phase!=='wait'||!feederCastAnim)throw Error('No feeder flight '+notice);
 await new Promise(r=>setTimeout(r,2400));
 const after=R224WildlifeAudio.debug().tackleCount.cast;
 return {before,after,phase};
 });
 console.log('TACKLE_AUDIO',JSON.stringify({splash,cast,errors}));
 assert.equal(cast.after-cast.before,1,'Each real cast must make exactly one cast sound');
 assert.deepEqual(errors,[]);
 fs.mkdirSync('/tmp/r224-stage5-audit',{recursive:true});fs.writeFileSync('/tmp/r224-stage5-audit/report.json',JSON.stringify({splash,cast,errors},null,2));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
