const {chromium}=require('playwright'),fs=require('fs'),assert=require('node:assert/strict'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const errors=[],rows=[];
 try{
 for(let pass=0;pass<2;pass++){
 const order=pass===0?['r242','r243']:['r243','r242'];
 for(const version of order){
 const page=await browser.newPage({viewport:{width:393,height:852},deviceScaleFactor:3.25,isMobile:true,hasTouch:true});
 page.on('pageerror',e=>errors.push(e.message));
 await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/'+version+'.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
 const session=await page.context().newCDPSession(page);
 await session.send('Emulation.setCPUThrottlingRate',{rate:4});
 await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='high';s.frameRate=60;render()});
 for(let i=0;i<20;i++){
 await page.evaluate(async i=>{if(modal)closePanel();if(phase!=='idle')idle('');travel(i);s.minutes=720;refreshScene();WaterFX.invalidate();await WaterFX.whenReady()},i);
 await page.waitForTimeout(900);
 const sample=await page.evaluate(()=>new Promise(resolve=>{
 const ds=[];let start,last;
 function step(now){if(start===undefined)start=now;if(last!==undefined)ds.push(now-last);last=now;if(now-start<2500){requestAnimationFrame(step);return}const a=ds.slice().sort((x,y)=>x-y),p=q=>a[Math.floor((a.length-1)*q)]||0;resolve({id:s.loc,name:locs[s.loc].n,fps:1000*ds.length/(now-start),p50:p(.5),p95:p(.95),p99:p(.99),worst:Math.max(...ds),onePercentLow:1000/p(.99),over50:ds.filter(x=>x>50).length,jsHeap:performance.memory?.usedJSHeapSize??null})}requestAnimationFrame(step);
 }));
 assert.equal(sample.id,i);assert.ok(Number.isFinite(sample.fps)&&sample.fps>0);
 rows.push({version,pass,...sample});console.log('FPS_SAMPLE',JSON.stringify(rows.at(-1)));
 }
 await page.close();
 }
 }
 assert.deepEqual(errors,[]);assert.equal(rows.length,80);
 const mean=a=>a.reduce((s,x)=>s+x,0)/a.length;
 const comparison=Array.from({length:20},(_,id)=>{const before=rows.filter(r=>r.id===id&&r.version==='r242'),after=rows.filter(r=>r.id===id&&r.version==='r243');const fpsBefore=mean(before.map(r=>r.fps)),fpsAfter=mean(after.map(r=>r.fps));return {id,name:before[0].name,fpsBefore,fpsAfter,delta:fpsAfter-fpsBefore,percent:100*(fpsAfter/fpsBefore-1),p95Before:mean(before.map(r=>r.p95)),p95After:mean(after.map(r=>r.p95)),lowBefore:mean(before.map(r=>r.onePercentLow)),lowAfter:mean(after.map(r=>r.onePercentLow)),heapBefore:mean(before.map(r=>r.jsHeap??0)),heapAfter:mean(after.map(r=>r.jsHeap??0))}});
 const report={conditions:'Headless Chrome, 393x852 DPR 3.25, CPU throttle 4x, high graphics, 60 FPS target, two reversed-order passes; JS heap only, not total RAM or GPU memory',rows,comparison,errors};
 fs.writeFileSync('/tmp/r243-fps.json',JSON.stringify(report,null,2));console.log('FPS_COMPARISON',JSON.stringify(comparison));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
