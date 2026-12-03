const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage','--autoplay-policy=no-user-gesture-required']});
 const errors=[],rows=[];
 try{
 const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 page.on('pageerror',e=>errors.push(e.message));await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
 await page.evaluate(async()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='auto';s.frameRate=60;render();await LakeAudio.unlock();setAudioVolume('ambientVolume',.65);LakeAudio.update()});
 await page.waitForFunction(()=>R224WildlifeAudio.debug().ambient?.active===true);
 for(let i=0;i<20;i++){
 const row=await page.evaluate(async i=>{
 if(modal)closePanel();if(phase!=='idle')idle('');travel(i);LakeAudio.update();
 await new Promise(r=>setTimeout(r,140));
 const d=R224WildlifeAudio.debug(),parent=parentWater(i);
 return {i,parent,actual:s.loc,water:parent===4?'sea':parent===1?'lake':'river',debug:d,weather:weatherState().w};
 },i);
 rows.push(row);console.log('AMBIENT_LOCATION',JSON.stringify(row));
 }
 for(const r of rows){
 assert.equal(r.actual,r.i);
 assert.equal(r.debug.ambient.water,r.water);
 assert.ok(r.debug.engine.loops.includes(r.water));
 assert.ok(r.debug.engine.recorded.includes(r.water+':true'));
 assert.ok(r.debug.engine.loops.length<=4);
 }
 const mix=await page.evaluate(()=>{
 const base={parent:1,active:true,hidden:false,volume:.65,menu:false};
 R224WildlifeAudio.sync({...base,wind:.8,rain:.85});const storm=R224WildlifeAudio.debug();
 R224WildlifeAudio.sync({...base,wind:0,rain:0});const clear=R224WildlifeAudio.debug();
 R224WildlifeAudio.sync({...base,wind:.7,rain:.8,menu:true});const menu=R224WildlifeAudio.debug();
 setAudioVolume('ambientVolume',0);const muted=R224WildlifeAudio.debug();
 R224WildlifeAudio.sync({...base,hidden:true});const hidden=R224WildlifeAudio.debug();
 setAudioVolume('ambientVolume',.65);LakeAudio.update();
 return {storm,clear,menu,muted,hidden};
 });
 assert.ok(mix.storm.engine.loops.includes('rain')&&mix.storm.engine.loops.includes('wind'));
 for(const name of ['river','lake','sea','rain','wind','reeds'])assert.ok(mix.storm.engine.recorded.includes(name+':true'),name+' not recorded');
 assert.ok(mix.storm.engine.loopLevels.lake>mix.clear.engine.loopLevels.lake,'Wind must raise water level');
 assert.ok(mix.menu.engine.loopLevels.lake<mix.storm.engine.loopLevels.lake,'Menu must reduce ambience');
 assert.ok(mix.storm.engine.loopLevels.rain>0&&mix.storm.engine.loopLevels.wind>0&&mix.storm.engine.loopLevels.reeds>0);
 assert.ok(rows.every(r=>r.debug.engine.bufferCount<=12));
 assert.deepEqual(mix.clear.engine.loops,['lake']);
 assert.equal(mix.menu.ambient.menu,true);
 assert.equal(mix.muted.engine.volume.nature,0);
 assert.equal(mix.muted.engine.loops.length,0);
 assert.equal(mix.hidden.engine.loops.length,0);
 assert.deepEqual(errors,[]);
 fs.writeFileSync('/tmp/r228-water-audit/report.json',JSON.stringify({rows,mix,errors},null,2));console.log('AMBIENT_PASS',JSON.stringify(mix));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
