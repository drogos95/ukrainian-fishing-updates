const {chromium}=require('/tmp/fish-tests/node_modules/playwright');
const {execFileSync}=require('node:child_process');
const {pathToFileURL}=require('node:url');
const fs=require('node:fs'),assert=require('node:assert/strict');
const express=process.env.SOAK_EXPRESS==='1';
const out=express?'/tmp/session-soak-express':'/tmp/session-soak';fs.mkdirSync(out,{recursive:true});
const duration=Number(process.env.SOAK_SECONDS||7200)*1000;
const cycleMs=express?2500:60000;
const expressCycles=60;
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const errors=[],samples=[],visited=new Set(),modes=new Set(),searchMethods=new Set();
 let cycles=0,casts=0,catches=0,menus=0;
 const start=Date.now();let page,cdp;
 const record=()=>fs.writeFileSync(out+'/report.json',JSON.stringify({durationMs:Date.now()-start,requestedMs:express?null:duration,express,cycles,casts,catches,menus,locations:[...visited],modes:[...modes],searchMethods:[...searchMethods],errors,samples},null,2));
 try{
  page=await browser.newPage({viewport:{width:393,height:852},hasTouch:true,isMobile:true,deviceScaleFactor:1});
  page.on('pageerror',e=>errors.push(e.message));page.on('crash',()=>errors.push('Renderer crashed'));
  page.on('console',m=>{if(/Fishing recovery|Water rendering recovery/.test(m.text()))errors.push(m.text().slice(0,400))});
  await page.goto(pathToFileURL('/tmp/fish-candidate/game.html').href,{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady&&!document.documentElement.classList.contains('booting'),undefined,{timeout:90000});
  cdp=await page.context().newCDPSession(page);await cdp.send('Performance.enable');
  await page.evaluate(()=>{
   s.started=true;$('intro').style.display='none';s.xp=xpThreshold(100);s.money=10000000;
   for(const k of Object.keys(gear)){s.owned[k]=gear[k].map((_,i)=>i);s.items[k]=0;s.wear[k]=100;s.condition[k]={}}
   s.spinOwned=spinRods.map((_,i)=>i);s.spinWear=spinRods.map(()=>100);s.spinKit={reel:1,line:1};s.lureStock=spinLures.map(()=>100);
   s.feederOwned=feederRods.map((_,i)=>i);s.feederWear=feederRods.map(()=>100);s.basketOwned=baskets.map((_,i)=>i);s.feederKit={reel:1,line:1,hook:1};s.groundbait=feeds.map(()=>1000);
   // This is an isolated level-100 stress fixture, not a change to player progression.
   s.artifacts.magnets=[0,1,2,3];s.artifacts.equip=0;s.artifacts.rope=true;s.artifacts.survey=true;s.artifacts.wear=100;
   s.artifacts.found={};s.artifacts.chapter=0;
   for(let i=0;i<carpathianChapters.length-1;i++){
    const pool=artifactCatalog.filter(f=>f.c===i);
    for(const f of [...pool.filter(f=>f.story),...pool.slice(0,3)])s.artifacts.found[f.id]=1;
    if(!chapterReady(i))throw Error('Invalid expedition prerequisite fixture '+i);
    s.artifacts.chapter=i+1;
   }
   normalizeArtifacts();
   if(s.artifacts.chapter!==carpathianChapters.length-1)throw Error('Expedition fixture failed normalization');
   s.keepnet=keepnets.length-1;s.bait=Object.fromEntries(baits.map(([n])=>[n,n==='Хробак'?50:1000]));s.spinMode=s.feederMode=false;render();
  });
  // Fail quickly if the fixture, sector gates, or either search tool is broken.
  const preflight=await page.evaluate(async()=>{
   const checked=[],oldChapter=s.artifacts.chapter;
   const findWater=()=>{for(let y=.80;y>.10;y-=.04)for(let x=.2;x<.85;x+=.05)if(waterAt(x,y))return [x,y];throw Error('No search water '+s.loc)};
   try{
    travel(carpathianChapters.at(-1).spot);await WaterFX.whenReady();
    s.artifacts.chapter=0;selectMagnetMode();
    if(magnetCanCast()||startMagnetCast(...findWater()))throw Error('Locked search sector incorrectly allowed');
    magnetLeave();s.artifacts.chapter=oldChapter;
    for(let i=0;i<carpathianChapters.length;i++){
     travel(carpathianChapters[i].spot);await WaterFX.whenReady();
     selectMagnetMode();artifactSector=i;
     for(const method of [0,1]){
      magnetMethod=method;
      if(!magnetCanCast()||!startMagnetCast(...findWater())||phase!=='magnet')throw Error('Preflight search cast '+i+' method '+method+' '+JSON.stringify({loc:s.loc,sectors:magnetSectors(),chapter:s.artifacts.chapter,method:magnetMethod,mode:magnetMode,phase,modal}));
      checked.push({sector:i,loc:s.loc,method});idle('');
     }
     magnetLeave();
    }
   }finally{s.artifacts.chapter=oldChapter;magnetLeave();travel(0);await WaterFX.whenReady();render()}
   return checked;
  });
  assert.equal(preflight.length,10);console.log('SOAK_PREFLIGHT',JSON.stringify(preflight));
  const sample=async()=>{
   const raw=await cdp.send('Runtime.getHeapUsage');
   // Test-only collection for measuring retained memory; never part of the app.
   await cdp.send('HeapProfiler.collectGarbage');
   const retained=await cdp.send('Runtime.getHeapUsage'),dom=await cdp.send('Memory.getDOMCounters');
   const app=await page.evaluate(()=>({resources:sessionResourceStats(),phase,loc:s.loc,minutes:s.minutes,bag:s.bag.length,canvas:[...document.querySelectorAll('canvas')].reduce((a,c)=>a+c.width*c.height,0),saveSize:localStorage.getItem(SAVE_KEY)?.length||0}));
   assert.ok(app.resources.images<=400&&app.resources.encodedCacheChars<=20000000&&app.resources.encodedCacheChars>=0,'Image cache bounds');
   assert.ok(app.resources.pinned<=40,'Pinned immutable art is bounded');
   samples.push({elapsedMs:Date.now()-start,raw,retained,dom,...app});
   console.log('SOAK_SAMPLE',JSON.stringify(samples.at(-1)));record();
  };
  await sample();
  const end=Date.now()+duration;let nextSample=Date.now()+300000;
  while(express?cycles<expressCycles:Date.now()<end){
   const cycleStart=Date.now();
   const result=await page.evaluate(async n=>{
    if(gameConfirmResolver)closeGameConfirm(false);
    if(modal==='catch'&&pending)finishCatch(n%2===0&&canKeep(fish[pending.id],catchLocation())&&fitsBag(pending.w));
    if(modal)closePanel();if(phase!=='idle')idle('');magnetLeave();s.spinMode=s.feederMode=false;
    const loc=n%locs.length;travel(loc);s.minutes=(n*137)%1440;s.graphics=['auto','eco','high'][n%3];s.frameRate=n%2?30:60;
    for(const k of Object.keys(s.wear))s.wear[k]=100;s.spinWear.fill(100);s.feederWear.fill(100);s.artifacts.wear=100;
    s.bait=Object.fromEntries(baits.map(([name])=>[name,name==='Хробак'?50:1000]));s.groundbait.fill(1000);s.lureStock.fill(100);
    WaterFX.invalidate();render();await WaterFX.whenReady();
    const names=['menu','loc','shop','gear','settings','records','orders','achievements','medals','avatars','ency','faq','saves','quicknet','feedQuick','waterTools'];
    const section=names[n%names.length];showPanel(section);
    if(section==='shop'){shopSetGroup(['float','spin','feeder','common'][Math.floor(n/16)%4]);for(const [k] of shopGroups[shopGroup])tab(k)}
    if(section==='orders'){for(const o of orderCatalog){if(s.orderState.active.length>=3)break;if(validOrder(o))acceptOrder(o.id)}}
    closePanel();
    if(n%7===0){pauseMobile();resumeMobile()}
    const modeIndex=Math.floor(n/locs.length)%3;let mode=['float','spin','feeder'][modeIndex],max=Infinity;
    if(questWater()&&(n%6===0||(loc===3&&modeIndex===0)||modeIndex===3)){
     selectMagnetMode();
     const sectors=magnetSectors();if(!sectors.length)throw Error('Missing unlocked test sector '+loc+' chapter '+s.artifacts.chapter);
     artifactSector=sectors[Math.floor(n/locs.length)%sectors.length];
     magnetMethod=(Math.floor(n/locs.length)+loc)%2;
     if(!magnetCanCast())throw Error('Search prerequisites failed '+JSON.stringify({loc,sector:artifactSector,chapter:s.artifacts.chapter,method:magnetMethod,mode:magnetMode,phase,modal,wear:s.artifacts.wear}));
     mode='magnet';
    }
    else if(mode==='spin'){s.spinMode=true;s.spinRod=5;const l=spinLures.findIndex((_,j)=>lureFits(j)&&lurePools[parentWater(s.loc)][j].length);if(l<0){s.spinMode=false;mode='float'}else s.lureIndex=l}
    else if(mode==='feeder'){s.feederMode=true;s.feederRod=0;s.basket=baskets.findIndex((_,j)=>basketFits(j,0));s.feedMix=0;max=14+feederRods[s.feederRod][2]*.38}
    if(mode==='float'||mode==='feeder'){const bait=baits.find(([name])=>{s.selected=name;return currentBaitPool().length>0});if(!bait)throw Error('No bait '+loc);s.selected=bait[0]}
    render();lastRigLayoutKey='';drawRig();
    const rect=$('scene').getBoundingClientRect();let pt=null;
    for(let yy=.86;yy>.10&&!pt;yy-=.03)for(let xx=.15;xx<.86;xx+=.045)if(waterAt(xx,yy)&&(mode==='magnet'||spinning()||feeder()||floatCastAllowed(xx,yy))&&castDistance(xx,yy)<=max&&!Tackle3D.hitTest(xx*rect.width,yy*rect.height,rigGeometry)){pt=[xx,yy];break}
    if(!pt)throw Error('No cast point '+loc+' '+mode);
    if(mode==='magnet'){if(!startMagnetCast(...pt))throw Error('Magnet cast rejected '+JSON.stringify({loc,point:pt,sector:artifactSector,sectors:magnetSectors(),chapter:s.artifacts.chapter,method:magnetMethod,phase,modal,water:waterAt(...pt)}))}
    else $('scene').dispatchEvent(new PointerEvent('pointerdown',{clientX:rect.left+pt[0]*rect.width,clientY:rect.top+pt[1]*rect.height,isPrimary:true,pointerId:1,bubbles:true,cancelable:true}));
    if(!['wait','spin','magnet'].includes(phase))throw Error('Cast rejected '+loc+' '+mode+' '+notice);
    return {loc,mode,section,method:mode==='magnet'?magnetMethod:null};
   },cycles);
   visited.add(result.loc);modes.add(result.mode);if(result.method!==null)searchMethods.add(result.method);casts++;menus++;
   // Actual wall-clock fishing: no artificial fast-forward of animation or timers.
   const until=express?Date.now()+cycleMs:Math.min(end,cycleStart+cycleMs);
   while(Date.now()<until){
    const step=await page.evaluate(n=>{
     if(gameConfirmResolver)return 0;
     if(phase==='bite')hook();
     if(phase==='spin')hold=true;
     if(phase==='fight')hold=tension<65||(hold&&tension<80);
     if(phase==='magnet')magnetHeld=true;
     if(modal==='catch'&&pending){finishCatch(n%2===0&&canKeep(fish[pending.id],catchLocation())&&fitsBag(pending.w));return 1}
     if(modal==='artifactResult')closePanel();
     return 0;
    },cycles);
    catches+=step;assert.deepEqual(errors,[]);await page.waitForTimeout(350);
   }
   await page.evaluate(async()=>{if(phase!=='idle'&&!pending)idle('');if(modal==='catch'&&pending)finishCatch(false);if(modal)closePanel();hold=false;magnetHeld=false;save();await autoSaveWrite;const p=parseImportedSave(JSON.stringify(s),false);if(p.money!==s.money||p.xp!==s.xp||p.bag.length!==s.bag.length)throw Error('Save roundtrip mismatch')});
   cycles++;
   if(express?cycles%10===0:Date.now()>=nextSample){await sample();nextSample=Date.now()+300000}
   if(cycles%5===0){console.log('SOAK_PROGRESS',JSON.stringify({cycles,casts,catches,menus,visited:visited.size,modes:[...modes]}));record()}
  }
  await sample();assert.deepEqual(errors,[]);
  if(express||duration>=7200000){
   assert.equal(visited.size,20,'All locations visited');for(const m of ['float','spin','feeder','magnet'])assert.ok(modes.has(m),'Mode '+m);
   assert.ok(cycles>=60,'Sufficient repeated interactions');assert.deepEqual([...searchMethods].sort(),[0,1],'Both search tools exercised in long run');
  }
  if(!express&&duration>=7200000){
   const warmed=samples.filter(x=>x.elapsedMs>=600000);
   const reference=warmed.slice(0,3).map(x=>x.retained.usedSize).sort((a,b)=>a-b)[1]||warmed[0].retained.usedSize;
   const tail=warmed.slice(-3).map(x=>x.retained.usedSize).sort((a,b)=>a-b)[1];
   // Conservative regression threshold; does not represent native GPU/RAM.
   assert.ok(tail<=reference+Math.max(64*1024*1024,reference*.35),'Retained JS heap grows beyond warm baseline');
   const early=warmed.slice(0,3).map(x=>x.dom.nodes),late=warmed.slice(-3).map(x=>x.dom.nodes);
   assert.ok(Math.min(...late)<=Math.max(...early)+3000,'Persistent DOM growth');
  }
  console.log(express?'PASS express scenario sweep':'PASS uninterrupted session',JSON.stringify({cycles,casts,catches,menus,locations:visited.size,modes:[...modes]}));
 }catch(e){errors.push(String(e.stack||e));throw e}finally{record();await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
