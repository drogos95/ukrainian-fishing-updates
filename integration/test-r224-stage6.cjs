const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage','--autoplay-policy=no-user-gesture-required']});
 const errors=[];
 try{
 const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 page.on('pageerror',e=>errors.push(e.message));await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
 await page.evaluate(async()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;render();await LakeAudio.unlock();setAudioVolume('effectsVolume',.75);setAudioVolume('ambientVolume',.65);LakeAudio.update()});
 await page.waitForFunction(()=>R224WildlifeAudio.debug().engine?.state==='running');
 const result=await page.evaluate(()=>{
 const previous={phase,energy,hold};const read=()=>LakeAudio.debug().drag;
 phase='fight';energy=10;hold=true;
 const a=__r224DragProbe(.2);LakeAudio.update();const low=read();
 const b=__r224DragProbe(.92);LakeAudio.update();const high=read();
 __r224DragProbe(.70);LakeAudio.update();const hysteresis=read();
 __r224DragProbe(.4);LakeAudio.update();const released=read();
 __r224DragProbe(.92);LakeAudio.update();const highAgain=read();
 setAudioVolume('effectsVolume',0);LakeAudio.update();const muted=read();
 const natureStill=R224WildlifeAudio.debug().engine.loops.length;
 setAudioVolume('effectsVolume',.75);
 phase='idle';LakeAudio.update();const idleState=read();
 x=.5;y=.75;__r224SplashProbe();const before=R224WildlifeAudio.debug().engine.voices;
 setAudioVolume('ambientVolume',0);const independent=R224WildlifeAudio.debug().engine;
 setAudioVolume('ambientVolume',.65);
 phase=previous.phase;energy=previous.energy;hold=previous.hold;__r224DragProbe(0);LakeAudio.update();
 return {a,b,low,high,hysteresis,released,highAgain,muted,natureStill,idleState,before,independent};
 });
 console.log('DRAG_AUDIO',JSON.stringify({result,errors}));
 assert.equal(result.low.active,false);
 assert.ok(result.high.active&&result.high.target>0&&result.high.buffer===2&&result.high.load>.9);
 assert.ok(result.hysteresis.active);
 assert.equal(result.released.active,false);
 assert.equal(result.muted.active,false);
 assert.ok(result.natureStill>0,'Effects mute must preserve nature');
 assert.equal(result.idleState.active,false);
 assert.ok(result.before>0&&result.independent.voices>0,'Nature mute must preserve tackle');
 assert.equal(result.independent.volume.nature,0);
 assert.deepEqual(errors,[]);
 fs.mkdirSync('/tmp/r224-stage6-audit',{recursive:true});fs.writeFileSync('/tmp/r224-stage6-audit/report.json',JSON.stringify({result,errors},null,2));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
