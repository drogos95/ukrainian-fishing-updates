const {chromium}=require('playwright');
const fs=require('node:fs'),{execFileSync}=require('node:child_process');
const out='/tmp/r224-final-audit';fs.mkdirSync(out,{recursive:true});
const report={scenes:[],menus:[],assets:null,issues:[],errors:[]};
(async()=>{
const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
try{
const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:1});
page.on('pageerror',e=>report.errors.push(e.message));
page.on('console',m=>{if(m.type()==='error'||m.type()==='warning'&&/recovery|disabled|vegetation/i.test(m.text()))report.errors.push(m.text().slice(0,500))});
await page.addInitScript(()=>{window.__fishingLabIsolated=true});
await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='auto';s.frameRate=60;render()});
await page.evaluate(async()=>{await LakeAudio.unlock();setAudioVolume('ambientVolume',.65);setAudioVolume('effectsVolume',.75);LakeAudio.update()});
await page.waitForFunction(()=>R224WildlifeAudio.debug().engine?.state==='running');
for(const [viewport,minutes] of [[{width:393,height:852},720],[{width:360,height:640},120]]){
 await page.setViewportSize(viewport);
 for(let i=0;i<20;i++){
  try{
  const row=await page.evaluate(async({i,minutes})=>{
   if(modal)closePanel();if(phase!=='idle')idle('');travel(i);s.minutes=minutes;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
   const wait=ms=>new Promise(r=>setTimeout(r,ms));await wait(1000);
   const snap=()=>{const d=WaterFX.debug(),f=WaterFX.foliageSharpness(),n=WaterFX.naturePerformance(),p=WaterFX.plantReview();return {d,f,n,p}};
   let a=snap();const start=performance.now();await wait(2200);let b=snap();const seconds=(performance.now()-start)/1000;
   let visible=0,moving=0;for(let j=3;j<b.f.pixels.length;j+=4){if(b.f.pixels[j]>5)visible++;if(a.f.pixels.length===b.f.pixels.length&&b.f.pixels[j]>5&&a.f.pixels[j]>5&&(Math.abs(b.f.pixels[j-3]-a.f.pixels[j-3])+Math.abs(b.f.pixels[j-2]-a.f.pixels[j-2])+Math.abs(b.f.pixels[j-1]-a.f.pixels[j-1])>6))moving++}
   return {i,name:locs[i].n,minutes,plant:b.p,visible,moving,leafPixels:b.d.leafPixels,grassPixels:b.d.grassPixels,leafFPS:(b.d.leafFrames-a.d.leafFrames)/seconds,plantFPS:(b.d.grassFrames-a.d.grassFrames)/seconds,natureFPS:(b.n.frames-a.n.frames)/seconds,drawCost:b.d.drawCost,quality:b.d.qualityFactor,leafFailed:b.d.leafFailed,grassFailed:b.d.grassFailed,natureFault:b.n.fault,plantFault:WaterFX.plantPerformance().fault,plantCost:WaterFX.plantPerformance().cost,travelOK:s.loc===i,audio:R224WildlifeAudio.debug()};
  },{i,minutes});const projection=await page.evaluate(()=>({perspective:WaterFX.perspectiveAudit(),projection:WaterFX.projectionR223Audit()}));
row.projection=projection;
report.scenes.push(row);console.log(JSON.stringify(row));
const check=require('node:assert/strict');
check.equal(Object.keys(projection.perspective.scales).length,8);
for(const [kind,values] of Object.entries(projection.perspective.scales)){
 check.ok(values.every(Number.isFinite)&&values.every((x,i)=>i===0||x>=values[i-1]-1e-9),kind+' scale');
}
check.deepEqual(projection.perspective.flyoverLayers,[3,3,3]);
const samples=projection.projection.samples;
check.ok(samples.every(p=>Number.isFinite(p.distance)&&Number.isFinite(p.scale)&&p.scale>0&&p.z>=0&&p.z<=1));
check.deepEqual(samples.map(p=>p.layer),[0,0,0,1,2,3,3,3,0,0]);
check.ok(projection.projection.cacheSize<=projection.projection.cacheLimit);
check.ok(projection.perspective.floatScales.every((x,i,a)=>Number.isFinite(x)&&(i===0||x>=a[i-1]-1e-9)),'Float depth regression');
  if(row.plant.regions.length&&(!row.visible||!row.moving))report.issues.push({type:'plant movement missing',i,minutes});
  if(row.plant.regions.length&&row.visible<500)report.issues.push({type:'plant coverage very low; inspect photo',i,minutes});
  if(row.leafFailed||row.grassFailed||row.natureFault||row.plantFault||!row.travelOK)report.issues.push({type:'scene failure',i,minutes});
  await page.screenshot({path:out+'/scene-'+i+'-'+minutes+'.png'});
  }catch(e){report.issues.push({type:'scene exception',i,minutes,error:e.message})}
 }
}
await page.evaluate(()=>{travel(0);if(modal)closePanel();s.minutes=720;refreshScene()});
for(const section of ['menu','loc','shop','gear','gearResale','quicknet','records','orders','achievements','medals','avatars','ency','faq','settings','saves','photos','fishphotos','artifacts']){
 try{
 const x=await page.evaluate(async(section)=>{if(modal)closePanel();showPanel(section);const panel=$('panel');await new Promise(r=>setTimeout(r,120));const imgs=[...panel.querySelectorAll('img')];return {section,actual:modal,heading:panel.querySelector('h2')?.textContent,buttons:panel.querySelectorAll('button').length,brokenVisible:imgs.filter(i=>i.complete&&!i.naturalWidth&&i.getBoundingClientRect().height>0).length,overflow:panel.scrollWidth>panel.clientWidth+3,empty:!panel.textContent.trim()};},section);
 report.menus.push(x);console.log(JSON.stringify(x));if(x.empty||x.brokenVisible||x.overflow)report.issues.push({type:'menu inspect',...x});
 await page.screenshot({path:out+'/menu-'+section+'.png'});
 }catch(e){report.issues.push({type:'menu exception',section,error:e.message})}
}
const tabs=await page.evaluate(()=>Object.entries(shopGroups).flatMap(([g,v])=>v.map(([k])=>[g,k])));
for(const [g,k] of tabs){try{const x=await page.evaluate(({g,k})=>{if(modal)closePanel();showPanel('shop');shopSetGroup(g);tab(k);const p=$('panel');return {group:g,tab:k,actual:shopTab,empty:!p.textContent.trim(),overflow:p.scrollWidth>p.clientWidth+3,buttons:p.querySelectorAll('button').length}}, {g,k});report.menus.push(x);if(x.empty||x.overflow||x.actual!==k)report.issues.push({type:'shop inspect',...x});}catch(e){report.issues.push({type:'shop exception',g,k,error:e.message})}}
report.assets=await page.evaluate(()=>({fishCount:fish.length,duplicateFishIds:fish.filter((f,i)=>fish.findIndex(v=>v.id===f.id)!==i).map(f=>f.id),invalidFish:fish.filter(f=>!f.n||!Number.isFinite(f.max)||!f.loc.length).map(f=>f.id),missingLocationPhotos:locs.flatMap((l,i)=>photoLocation(i)?.src?[]:[i]),missingCatalogPhotoKeys:allPhotoKeys().filter(k=>!hasPhoto(k)),invalidBag: s.bag.filter(c=>!fish[c.id]||!Number.isFinite(c.w)),saveStatus:saveStatus()}));
report.functional=await page.evaluate(()=>{if(modal)closePanel();showPanel('shop');shopSetGroup('float');tab('rod');const i=gear.rod.findIndex((v,i)=>!s.owned.rod.includes(i)&&levelAllows('rod',i));let purchase=null;if(i>=0){const money=s.money,price=shopPrice(gear.rod[i][1]);buyGear(i);purchase={i,owned:s.owned.rod.includes(i),correctPrice:money-s.money===price}}if(modal)closePanel();showPanel('gearResale');const eligible=resaleEligible();return {purchase,resaleEligible:eligible.length,resalePrices:eligible.every(x=>resaleValue(x.e)===Math.floor(x.e.price/2)),bagWeight:bagWeight(),bagCapacity:bagCapacity(),fps:targetFPS()};});
const sale=await page.evaluate(async()=>{
 if(modal)closePanel();showPanel('shop');shopSetGroup('float');tab('rod');
 const ids=gear.rod.map((v,i)=>i).filter(i=>gear.rod[i][1]>0&&levelAllows('rod',i)&&!s.owned.rod.includes(i)).slice(0,2);
 if(ids.length!==2)throw Error('Need two test rods');
 for(const i of ids)buyGear(i);
 if(modal)closePanel();showPanel('gearResale');
 const row=resaleEligible().find(r=>r.k==='rod'&&r.i===ids[0]);
 if(!row)throw Error('Inactive purchased rod not eligible');
 const money=s.money,value=resaleValue(row.e);
 const done=sellEquipment('rod',row.i);$('gameConfirmOk').click();await done;
 const sold=!s.owned.rod.includes(row.i)&&s.money===money+value;
 if(!sold)throw Error('Sale or payment mismatch');
 if(modal)closePanel();
 const f=fish.find(f=>f.permit!=='trash'&&canKeep(f,0)&&f.loc.includes(0));
 if(!f)throw Error('No keepable fish');
 const w=Math.min(.5,f.max),before=bagWeight(),cap=bagCapacity();
 if(!fitsBag(w)||fitsBag(cap+1))throw Error('Keepnet limits');
 s.bag.push({id:f.id,w});const bagOK=Math.abs(bagWeight()-before-w)<.002;
 save();await autoSaveWrite;
 return {sold,bagOK,money:s.money,rod:row.i,bag:s.bag.map(c=>({id:c.id,w:c.w})),loc:s.loc};
});
await page.reload({waitUntil:'load',timeout:90000});
await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
const restored=await page.evaluate(()=>({money:s.money,owned:s.owned.rod,bag:s.bag.map(c=>({id:c.id,w:c.w})),loc:s.loc}));
report.roundtrip={sale,restored};
if(!sale.bagOK||restored.money!==sale.money||restored.owned.includes(sale.rod)||JSON.stringify(restored.bag)!==JSON.stringify(sale.bag)||restored.loc!==sale.loc)throw Error('Save reload mismatch');
report.catalogDiagnostics=await page.evaluate(()=>fish.filter(f=>!f.n||!Number.isFinite(f.max)||!f.loc?.length).map(f=>({id:f.id,name:f.n,max:f.max,locations:f.loc,permit:f.permit})));
console.log('CATALOG_DIAGNOSTICS '+JSON.stringify(report.catalogDiagnostics));
const assert=require('node:assert/strict');
assert.equal(report.scenes.length,40);
assert.ok(report.scenes.every(r=>r.audio?.engine?.state==='running'&&r.audio.ambient?.active&&r.audio.engine.loops.length<=4&&r.audio.engine.voices<=12),'Active audio invariant');
assert.ok(report.scenes.every(r=>r.projection?.projection),'Missing depth test');
assert.ok(!report.issues.some(x=>x.type==='scene exception'||x.type==='menu exception'||x.type==='shop exception'),JSON.stringify(report.issues));
assert.equal(report.assets.invalidBag.length,0);
assert.deepEqual(report.errors,[]);
assert.ok(report.scenes.every(r=>!r.leafFailed&&!r.grassFailed&&!r.natureFault&&!r.plantFault&&r.travelOK));
assert.ok(report.menus.every(r=>!r.empty&&!r.overflow&&!r.brokenVisible));
assert.ok(!report.assets.duplicateFishIds.length&&!report.assets.missingLocationPhotos.length&&!report.assets.missingCatalogPhotoKeys.length);
assert.ok(report.functional.purchase?.owned&&report.functional.purchase.correctPrice);
const populated=report.scenes.filter(r=>r.visible>=500);
assert.ok(populated.every(r=>r.moving>0),'Vegetation motion absent: '+JSON.stringify(populated.filter(r=>!r.moving).map(r=>[r.i,r.minutes])));
const perspective=await page.evaluate(()=>WaterFX.perspectiveAudit());
assert.equal(Object.keys(perspective.scales).length,8);
for(const v of Object.values(perspective.scales))assert.ok(v.every((x,i)=>i===0||x>=v[i-1]-1e-9)&&v.at(-1)>v[0]);
assert.deepEqual(perspective.flyoverLayers,[3,3,3]);
const daytime=report.scenes.filter(r=>r.minutes===720);
assert.ok(Math.min(...daytime.map(r=>r.natureFPS))>=32,'Daytime regression: '+JSON.stringify(daytime.filter(r=>r.natureFPS<32).map(r=>[r.i,r.natureFPS])));
const cadence=populated.map(r=>r.plantFPS||r.leafFPS).sort((a,b)=>a-b);
assert.ok(cadence[Math.floor(cadence.length/2)]>=40,'Plant median cadence below 40 FPS: '+cadence.join(','));
const groups=[720,120].map(minutes=>{
 const rows=report.scenes.filter(r=>r.minutes===minutes),median=a=>{a=a.slice().sort((x,y)=>x-y);return (a[9]+a[10])/2};
 return {minutes,count:rows.length,medianNatureFPS:median(rows.map(r=>r.natureFPS)),minNatureFPS:Math.min(...rows.map(r=>r.natureFPS)),medianPlantFPS:median(rows.map(r=>r.plantFPS)),near60:rows.filter(r=>r.natureFPS>=55).length,below50:rows.filter(r=>r.natureFPS<50).map(r=>({i:r.i,name:r.name,fps:r.natureFPS,plantCost:r.plantCost,drawCost:r.drawCost})),below32:rows.filter(r=>r.natureFPS<32).map(r=>({i:r.i,fps:r.natureFPS}))};
});
report.finalPerformance=groups;
console.log('R224_AUDIO_BOUNDS',JSON.stringify({maxLoops:Math.max(...report.scenes.map(r=>r.audio.engine.loops.length)),maxVoices:Math.max(...report.scenes.map(r=>r.audio.engine.voices)),maxCachedBuffers:Math.max(...report.scenes.map(r=>r.audio.engine.bufferCount))}));
console.log('FINAL_PERFORMANCE',JSON.stringify(groups));
console.log('FINAL_MENU_SAVE',JSON.stringify({menus:report.menus.length,assets:report.assets,functional:report.functional,roundtrip:report.roundtrip,issues:report.issues}));
assert.ok(groups.every(g=>g.medianNatureFPS>=55),'Median wildlife performance under 55 FPS with audio enabled: '+JSON.stringify(groups));
assert.equal(report.assets.fishCount,103);
assert.deepEqual(report.catalogDiagnostics.map(f=>f.id).sort((a,b)=>a-b),[52,57,59,67,82,91,92,93]);
assert.ok(report.functional.resalePrices,'Resale must remain half price');
console.log(JSON.stringify({roundtrip:report.roundtrip,medianPlantFPS:cadence[Math.floor(cadence.length/2)],remainingIssues:report.issues}));
console.log(JSON.stringify({assets:report.assets,functional:report.functional,issues:report.issues,errors:report.errors}));
}finally{await browser.close();fs.writeFileSync(out+'/report.json',JSON.stringify(report,null,2))}
})().catch(e=>{report.errors.push(e.message);fs.writeFileSync(out+'/report.json',JSON.stringify(report,null,2));console.error(e);process.exitCode=1});
