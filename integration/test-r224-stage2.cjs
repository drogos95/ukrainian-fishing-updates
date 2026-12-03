const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage','--autoplay-policy=no-user-gesture-required']});
 const errors=[];
 try{
 const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 page.on('pageerror',e=>errors.push(e.message));await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
 await page.evaluate(async()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='auto';s.frameRate=60;render();await LakeAudio.unlock();setAudioVolume('ambientVolume',.65)});
 await page.waitForFunction(()=>R224WildlifeAudio.debug().engine?.state==='running');
 const result=await page.evaluate(async()=>{
 const wait=ms=>new Promise(r=>setTimeout(r,ms));
 const before=R224WildlifeAudio.debug();
 // Exercise the same hook as rendered wildlife, using synthetic lab-only poses.
 const entity={};WaterFX.r224AudioProbe(entity,'songbird',.2,.8);
 await wait(420);
 for(let i=0;i<50;i++)WaterFX.r224AudioProbe(entity,'songbird',.2,.8);
 const after=R224WildlifeAudio.debug();
 setAudioVolume('ambientVolume',0);
 const muted=R224WildlifeAudio.debug();
 for(let i=0;i<50;i++)WaterFX.r224AudioProbe({},'frog',.8,.7);
 const mutedAfter=R224WildlifeAudio.debug();
 setAudioVolume('ambientVolume',.65);
 return {before,after,muted,mutedAfter,settings:audioSettings().includes('ambientVolume')&&audioSettings().includes('musicVolume')&&audioSettings().includes('effectsVolume'),music:typeof MenuMusic.setVolume==='function'};
 });
 assert.ok(result.after.played>=result.before.played&&result.after.played-result.before.played<=1,'Repeated frames must not spam sounds');
 assert.equal(result.muted.engine.volume.nature,0);
 assert.equal(result.mutedAfter.played,result.muted.played);
 assert.ok(result.settings&&result.music);
 const explicit=await page.evaluate(async()=>{
 const wait=ms=>new Promise(r=>setTimeout(r,ms));await wait(3800);
 const before=R224WildlifeAudio.debug().played;
 for(let i=0;i<30;i++)WaterFX.r224AudioProbe({},'frog',.8,.7);
 const after=R224WildlifeAudio.debug();return {before,after};
 });
 assert.ok(explicit.after.played>explicit.before||result.after.played>result.before.played,'No positional wildlife event was played');
 assert.ok(explicit.after.played-explicit.before<=1);
 assert.ok(Math.abs(explicit.after.last.pan)<=1&&explicit.after.last.depth>0&&explicit.after.last.depth<=1);
 assert.deepEqual(errors,[]);
 fs.mkdirSync('/tmp/r224-stage2-audit',{recursive:true});fs.writeFileSync('/tmp/r224-stage2-audit/report.json',JSON.stringify({result,explicit,errors},null,2));
 console.log('WILDLIFE_AUDIO_PASS',JSON.stringify({result,explicit,errors}));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
