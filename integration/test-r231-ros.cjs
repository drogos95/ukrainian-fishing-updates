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
 return {i,name:locs[i].n,parent,actual:s.loc,water:parent===4?'sea':parent===1?'lake':'river',debug:d,weather:weatherState().w};
 },i);
 rows.push(row);console.log('AMBIENT_LOCATION',JSON.stringify(row));
 }
 for(const r of rows){
 assert.equal(r.actual,r.i);
 assert.equal(r.debug.ambient.water,r.water);
 assert.equal(r.debug.ambient.profile,r.name);
 assert.ok(r.debug.engine.loops.includes(r.debug.ambient.bed));
 assert.ok(r.debug.engine.recorded.includes(r.debug.ambient.bed+':true'));
 assert.ok(r.debug.engine.loops.length<=4);
 }
 const profiles=JSON.parse(fs.readFileSync('/tmp/r229-profiles.json','utf8'));
 const controlled=await page.evaluate(profiles=>profiles.map((p,i)=>{const base={loc:i,parent:parentWater(i),active:true,hidden:false,volume:.65,menu:false,rain:0};R224WildlifeAudio.sync({...base,wind:0});const calm=R224WildlifeAudio.debug();R224WildlifeAudio.sync({...base,wind:1});const windy=R224WildlifeAudio.debug();return {i,name:locs[i].n,bed:p.bed,calm:calm.engine.loopLevels,windy:windy.engine.loopLevels};}),profiles);
 for(const row of controlled){const p=profiles[row.i];assert.equal(row.name,p.name);assert.equal(row.calm[row.bed],p.base);assert.ok(Math.abs(row.windy[row.bed]-(p.base+p.wave))<1e-9);assert.equal(!!row.windy.reeds,p.reed>0);assert.ok(!row.calm.wind&&!row.calm.reeds);}
 assert.ok(controlled[0].calm.ros<controlled[3].calm.river/3);
 assert.ok(controlled[5].windy.reeds>controlled[0].windy.reeds);
 assert.ok(controlled[7].calm.ros<controlled[0].calm.ros);
 assert.ok(controlled[17].calm.sea>controlled[18].calm.sea);
 assert.deepEqual(controlled.filter(r=>r.bed==='ros').map(r=>r.i),[0,5,6,7]);
 assert.ok(rows.filter(r=>[0,5,6,7].includes(r.i)).every(r=>r.debug.engine.recorded.includes('ros:true')));
 console.log('R229_INDIVIDUAL_MIX',JSON.stringify(controlled));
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
 fs.writeFileSync('/tmp/r229-water-audit/report.json',JSON.stringify({rows,controlled,mix,errors},null,2));console.log('AMBIENT_PASS',JSON.stringify(mix));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
