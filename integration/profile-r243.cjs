const {chromium}=require('playwright'),fs=require('fs'),assert=require('node:assert/strict'),{execFileSync}=require('node:child_process');
(async()=>{
const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
const rows=[],errors=[];
try{
for(const version of ['r242','r243']){
const page=await browser.newPage({viewport:{width:393,height:852},deviceScaleFactor:3.25,isMobile:true,hasTouch:true});
page.on('pageerror',e=>errors.push(e.message));
await page.addInitScript(()=>{window.__fishingLabIsolated=true});
await page.goto('file:///tmp/'+version+'.html',{waitUntil:'load',timeout:90000});
await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='high';s.frameRate=60;render()});
const session=await page.context().newCDPSession(page);
await session.send('Profiler.enable');
for(const i of [0,5,7,8,11,17,19]){
await page.evaluate(async i=>{if(modal)closePanel();if(phase!=='idle')idle('');travel(i);s.minutes=720;refreshScene();WaterFX.invalidate();await WaterFX.whenReady()},i);
await page.waitForTimeout(1000);
const fps=await page.evaluate(()=>new Promise(resolve=>{let start,last;const ds=[];function frame(t){if(start===undefined)start=t;if(last!==undefined)ds.push(t-last);last=t;if(t-start<4000)return requestAnimationFrame(frame);const a=ds.slice().sort((x,y)=>x-y);resolve({fps:1000*ds.length/(t-start),frames:ds.length,p95:a[Math.floor((a.length-1)*.95)]})}requestAnimationFrame(frame)}));
await session.send('Profiler.start');
await page.waitForTimeout(3000);
const {profile}=await session.send('Profiler.stop');
const byId=new Map(profile.nodes.map(n=>[n.id,n.callFrame]));
const totals={};for(let j=0;j<(profile.samples||[]).length;j++){const f=byId.get(profile.samples[j]);const key=(f?.functionName||'(anonymous)')+':'+(f?.lineNumber??-1);totals[key]=(totals[key]||0)+(profile.timeDeltas?.[j]||0)/1000;}
const hot=Object.entries(totals).sort((a,b)=>b[1]-a[1]).slice(0,20);
const row={version,id:i,...fps,hot};rows.push(row);console.log('PROFILE_ROW',JSON.stringify(row));
}
await page.close();
}
assert.deepEqual(errors,[]);fs.writeFileSync('/tmp/r243-profile.json',JSON.stringify({rows,errors,notes:'Unthrottled headless browser; CPU sampling identifies JS hot spots but not complete GPU time.'},null,2));
}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
