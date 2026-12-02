const {chromium}=require('playwright');
const fs=require('node:fs');const {execFileSync}=require('node:child_process');
const assert=require('node:assert/strict');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const errors=[],rows=[];
 try{
 const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 page.on('pageerror',e=>errors.push(e.message));
 page.on('console',m=>{if(m.type()==='warning'&&/Water rendering recovery|Nature rendering recovery/.test(m.text()))errors.push(m.text())});
 await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
 await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='auto';render()});
 assert.equal(await page.evaluate(()=>locs.length),20);
 await page.evaluate(()=>{s.frameRate=60;travel(0);s.minutes=720;refreshScene();WaterFX.invalidate()});
 await page.waitForTimeout(1200);
 const first=await page.evaluate(()=>WaterFX.naturePerformance());
 await page.waitForTimeout(1600);
 const second=await page.evaluate(()=>WaterFX.naturePerformance());
 const fps=(second.frames-first.frames)/1.6;
 assert.ok(fps>=32,'Wildlife FPS regression at first location');
 console.log(JSON.stringify({natureFPS:fps,first,second}));
 assert.equal(second.target,60);assert.ok(!second.fault);
 assert.ok(second.width>=second.cssWidth*.95&&second.height>=second.cssHeight*.95);
 assert.ok(second.frames-first.frames>=40,'Nature cadence regressed to legacy 10–16 FPS');
 const perspective=await page.evaluate(()=>WaterFX.perspectiveAudit());
 const increasing=v=>v.every((x,i)=>i===0||x>=v[i-1]-1e-9);
 assert.equal(Object.keys(perspective.scales).length,8);
 for(const [kind,v] of Object.entries(perspective.scales))assert.ok(increasing(v)&&v.at(-1)>v[0],kind+' invalid perspective');
 assert.ok(perspective.distances.every((d,i)=>i===0||d<=perspective.distances[i-1]));
 assert.deepEqual(perspective.flyoverLayers,[3,3,3]);
 assert.ok(increasing(perspective.layers)&&increasing(perspective.floatScales));
 for(let i=0;i<perspective.depths.length;i++){const s=perspective.scales;assert.ok(s.butterfly[i]<s.songbird[i]&&s.dragonfly[i]<s.frog[i]&&s.songbird[i]<s.duck[i]);}
 console.log(JSON.stringify({perspective}));
 const escape=await page.evaluate(()=>WaterFX.duckEscapeAudit());
 assert.equal(escape.length,2);assert.ok(escape.every(d=>d.escape>d.normal&&d.q>0));assert.deepEqual(escape.map(d=>d.dir),[-1,1]);
 console.log(JSON.stringify({duckEscape:escape}));
 const flight=await page.evaluate(()=>WaterFX.birdRealismAudit());
 assert.equal(flight.length,3);
 fs.mkdirSync('/tmp/r223-wildlife-audit',{recursive:true});
 for(const bird of flight){
 assert.equal(bird.frames.length,20);
 assert.ok(bird.frames.every(f=>f.width===480&&f.height===320&&f.pixels>9000),bird.kind+' insufficient sprite coverage');
 assert.ok(new Set(bird.frames.map(f=>f.png)).size>=16,bird.kind+' repeated poses');
 assert.ok(bird.sequence.every(f=>f>=0&&f<20));
 for(const i of [0,5,10,15])fs.writeFileSync('/tmp/r223-wildlife-audit/'+bird.kind+'-'+i+'.png',Buffer.from(bird.frames[i].png.split(',')[1],'base64'));}
 const art=await page.evaluate(()=>WaterFX.wildlifeArtAudit());
 assert.equal(art.length,9);
 fs.mkdirSync('/tmp/r223-wildlife-audit',{recursive:true});
 for(let i=0;i<art.length;i++){assert.ok(art[i].width>=288&&art[i].height>=240);const data=Buffer.from(art[i].png.split(',')[1],'base64');assert.ok(data.length>1500);fs.writeFileSync('/tmp/r223-wildlife-audit/art-'+i+'.png',data)}
 for(const [viewport,minutes] of [[{width:393,height:852},720],[{width:360,height:640},120]]){
 await page.setViewportSize(viewport);
 for(let i=0;i<20;i++){
 const row=await page.evaluate(async({i,minutes})=>{
 if(modal)closePanel();if(phase!=='idle')idle('');travel(i);if(s.loc!==i)throw Error('Travel '+i);
 s.minutes=minutes;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
 const sleep=ms=>new Promise(r=>setTimeout(r,ms));await sleep(350);
 const c=$('waterFx'),ctx=c.getContext('2d');
 function snap(){return {d:WaterFX.debug(),p:ctx.getImageData(0,0,c.width,c.height).data,w:c.width,h:c.height}}
 let a=snap();await sleep(400);let b=snap();
 if(a.w!==b.w||a.h!==b.h){await sleep(200);a=snap();await sleep(400);b=snap()}
 let opaque=0,changed=0;
 if(a.p.length===b.p.length)for(let k=0;k<b.p.length;k+=4){if(b.p[k+3]>8)opaque++;if(a.p[k+3]>8&&b.p[k+3]>8&&Math.abs(a.p[k]-b.p[k])+Math.abs(a.p[k+1]-b.p[k+1])+Math.abs(a.p[k+2]-b.p[k+2])>4)changed++;}
 const audit=WaterFX.perspectiveAudit();if(audit.flyoverLayers.some(l=>l!==3))throw Error('Foreground layer '+i);const proj=WaterFX.projectionR223Audit();if(!proj||proj.samples.some(p=>!Number.isFinite(p.scale)||p.scale<=0||p.z<0||p.z>1))throw Error('Invalid projection '+i);if(proj.cacheSize>proj.cacheLimit)throw Error('Unbounded plant cache '+i);return {i,minutes,opaque,changed,dt:b.d.animationTime-a.d.animationTime,leafFailed:b.d.leafFailed,grassFailed:b.d.grassFailed,leafPixels:b.d.leafPixels,grassPixels:b.d.grassPixels,drawCost:b.d.drawCost,quality:b.d.qualityFactor};
 },{i,minutes});
 rows.push(row);console.log(JSON.stringify(row));
 }
 }
 await page.evaluate(()=>{travel(0);s.minutes=720;refreshScene();WaterFX.invalidate()});
 await page.waitForTimeout(500);await page.screenshot({path:'/tmp/r223-wildlife-audit/scene.png'});
 fs.writeFileSync('/tmp/r223-wildlife-audit/report.json',JSON.stringify({rows,errors},null,2));
 assert.deepEqual(errors,[]);
 assert.equal(rows.length,40);
 assert.ok(rows.every(r=>r.opaque>0&&r.changed>0&&r.dt>.05&&!r.leafFailed&&!r.grassFailed),JSON.stringify(rows.filter(r=>!r.opaque||!r.changed||r.dt<=.05||r.leafFailed||r.grassFailed)));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
