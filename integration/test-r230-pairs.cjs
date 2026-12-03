const {chromium}=require('playwright'),assert=require('node:assert/strict'),{execFileSync}=require('node:child_process'),fs=require('node:fs');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage','--autoplay-policy=no-user-gesture-required']});
 const errors=[],rows=[];
 try{
 const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 page.on('pageerror',e=>errors.push(e.message));
 await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
 await page.evaluate(async()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='auto';s.frameRate=60;render();await LakeAudio.unlock();setAudioVolume('ambientVolume',.65);LakeAudio.update();
 globalThis.r230Events=[];globalThis.r230AudioOverlap=0;globalThis.r230MaxVoices=0;
 const orig=R224WildlifeAudio.observe;const ids=new WeakMap();let id=0;
 R224WildlifeAudio.observe=function(entity,pose,env){
 const before=R224WildlifeAudio.debug().engine?.natureVoices||0;
 const ok=orig(entity,pose,env);
 if(ok){if(!ids.has(entity))ids.set(entity,++id);if(before)r230AudioOverlap++;const after=R224WildlifeAudio.debug().engine.natureVoices;r230MaxVoices=Math.max(r230MaxVoices,after);r230Events.push({id:ids.get(entity),kind:pose.kind,loc:env.loc,now:env.now,before,after});}
 return ok;};
 });
 await page.waitForFunction(()=>R224WildlifeAudio.debug().engine?.state==='running');
 const all=['duck','butterfly','dragonfly','gull','songbird','bird','frog'];
 const setup=async(kind,loc,n)=>page.evaluate(async({kind,loc,n,all})=>{
  if(modal)closePanel();if(phase!=='idle')idle('');for(const k of all)WaterFX.r226Mode(k,'off');travel(loc);s.minutes=720;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
  for(const k of all)WaterFX.r226Mode(k,'off');WaterFX.r230PairMode(kind,n);return WaterFX.r226Spawn(kind);
 },{kind,loc,n,all});
 const visible=p=>p&&p.u>=.02&&p.u<=.98&&p.v>=.02&&p.v<=.98;
 const separated=(a,b)=>a[0]>=b[2]||a[2]<=b[0]||a[1]>=b[3]||a[3]<=b[1];
 for(const [kind,locs] of Object.entries({duck:[1,0,2],butterfly:[0,1,5],dragonfly:[0,1,5],gull:[4,17,19]})){
  let pair=null;
  for(const loc of locs){
   if(!await setup(kind,loc,2))continue;
   let reached=false;
   try{await page.waitForFunction(k=>{const d=WaterFX.r230PairDebug()[k],visible=p=>p&&p.u>=.02&&p.u<=.98&&p.v>=.02&&p.v<=.98;return d.count===2&&d.primary.some(p=>visible(p.pose))&&d.secondary.some(p=>visible(p.pose));},kind,{timeout:35000});reached=true;}catch(e){}
   const row=await page.evaluate(k=>({state:WaterFX.r230PairDebug(),render:WaterFX.naturePerformance(),audio:R224WildlifeAudio.debug(),events:r230Events.slice(-20),loc:s.loc}),kind);
   console.log('R230_PAIR_ATTEMPT',JSON.stringify({kind,loc,reached,...row}));rows.push({kind,loc,reached,...row});
   assert.ok(Object.entries(row.state).every(([k,d])=>d.count<=(['duck','butterfly','dragonfly','gull'].includes(k)?2:1)));
   if(reached){pair=row;assert.ok(row.state[kind].primary.some(p=>visible(p.pose))&&row.state[kind].secondary.some(p=>visible(p.pose)));if(kind==='duck'){
    // Two ducks intentionally share a safe water route, but must maintain
    // longitudinal separation at each rendered frame while both are visible.
    const a=row.state.duck.primary[0],b=row.state.duck.secondary[0];
    assert.deepEqual(a.route,b.route);
    assert.ok(a.q-b.q>=.16,'Duck follower too close');
    const samples=await page.evaluate(async()=>{const rows=[];for(let i=0;i<20;i++){await new Promise(r=>setTimeout(r,100));const d=WaterFX.r230PairDebug().duck;if(d.primary.length&&d.secondary.length){const a=d.primary[0],b=d.secondary[0];rows.push({gap:a.q-b.q,poseA:a.pose,poseB:b.pose});}}return rows;});
    assert.ok(samples.length>=5,'Insufficient shared-route samples');
    assert.ok(samples.every(s=>s.gap>=.16),'Ducks converged during swimming');
    console.log('R230_DUCK_SPACING',JSON.stringify(samples));
   }else assert.ok(row.state[kind].primary.every(a=>row.state[kind].secondary.every(b=>separated(a.route,b.route))),'Overlapping reserved routes '+kind);break;}
  }
  assert.ok(pair,'No simultaneous visible pair for '+kind);
  assert.ok(await setup(kind,pair.loc,1));
  await page.waitForFunction(k=>WaterFX.r230PairDebug()[k].count===1,kind,{timeout:20000});
  await page.waitForTimeout(1600);
  const single=await page.evaluate(k=>WaterFX.r230PairDebug()[k],kind);
  assert.equal(single.count,1);assert.equal(single.secondary.length,0);console.log('R230_SINGLE_PASS',kind,JSON.stringify(single));
 }
 // Explicitly attempt simultaneous calls from distinct entities. Real audio
 // playback must reject all until the preceding nature voice has ended.
 const audio=await page.evaluate(()=>{
  for(const k of ['duck','butterfly','dragonfly','gull','songbird','bird','frog'])WaterFX.r226Mode(k,'off');
  const before=R224WildlifeAudio.debug().played;
  for(let i=0;i<40;i++)WaterFX.r224AudioProbe({},i%2?'duck':'frog',.5,.9);
  return {before,after:R224WildlifeAudio.debug().played,overlaps:r230AudioOverlap,max:r230MaxVoices,events:r230Events};
 });
 assert.ok(audio.after-audio.before<=1);assert.equal(audio.overlaps,0);assert.ok(audio.max<=1);assert.deepEqual(errors,[]);
 console.log('R230_NO_OVERLAP',JSON.stringify(audio));
 fs.mkdirSync('/tmp/r230-audit',{recursive:true});fs.writeFileSync('/tmp/r230-audit/report.json',JSON.stringify({rows,audio,errors},null,2));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
