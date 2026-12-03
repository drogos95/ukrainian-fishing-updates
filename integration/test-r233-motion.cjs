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
 await page.evaluate(async()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='auto';s.frameRate=60;render();await LakeAudio.unlock();setAudioVolume('ambientVolume',.65);LakeAudio.update()});
 await page.waitForFunction(()=>R224WildlifeAudio.debug().engine?.state==='running');
 await page.evaluate(()=>{
  globalThis.wildEvents=[];globalThis.wildCounts={};globalThis.motionSamples={};
  const observe=R224WildlifeAudio.observe;
  R224WildlifeAudio.observe=function(entity,pose,env){
   const kind=pose?.kind;const row=wildCounts[kind]||={calls:0,visible:0,played:0};row.calls++;
   if(pose.u>=.02&&pose.u<=.98&&pose.v>=.02&&pose.v<=.98){row.visible++;const samples=motionSamples[kind]||=[];if(samples.length<1500)samples.push({t:env.now,u:pose.u,v:pose.v,age:entity.age,stage:entity.stage||null,q:entity.q,rest:entity.rest,jump:entity.jump});}
   const ok=observe(entity,pose,env);
   if(ok){row.played++;wildEvents.push({kind,loc:env.loc,u:pose.u,v:pose.v,distance:pose.distance,audio:R224WildlifeAudio.debug().last});}
   return ok;
  };
 });
 // Verify the real menu state and mute-on-return, including the case where
 // a previously opened home screen leaves a stale origin marker.
 const music=await page.evaluate(async()=>{
  const result={};const read=()=>{MenuMusic.sync();return window.__r232MusicState()};
  if(typeof MenuMusic.unlock==='function')await MenuMusic.unlock();
  if(modal)closePanel();$('intro').style.display='none';result.fishing=read();
  showPanel('menu');result.menu=read();
  closePanel();showPanel('shop');result.shop=read();
  closePanel();showPanel('gear');result.gear=read();
  closePanel();showPanel('settings');result.settings=read();
  closePanel();result.returned=read();
  $('intro').style.display='flex';result.home=read();
  showPanel('settings');result.homeSettings=read();
  closePanel();$('intro').style.display='flex';result.homeAgain=read();
  $('intro').style.display='none';result.returnFromHome=read();
  return result;
 });
 assert.equal(music.fishing.allowed,false);assert.equal(music.menu.allowed,false);assert.equal(music.returned.allowed,false);assert.equal(music.home.allowed,true);assert.equal(music.returnFromHome.allowed,false);
 assert.equal(music.homeAgain.allowed,true);
 for(const k of ['fishing','menu','shop','gear','settings','homeSettings','returned','returnFromHome']){assert.equal(music[k].allowed,false,k);if(music[k].ready)assert.equal(music[k].target,0,k);}
 for(const k of ['home','homeAgain'])if(music[k].ready)assert.ok(music[k].target>0,k);
 console.log('R233_TITLE_ONLY_MUSIC',JSON.stringify(music));
 const kinds=['duck','frog','songbird','bird','dragonfly','butterfly','gull'];
 for(const kind of kinds){
  // Each species must be tested independently. The production mixer now
  // deliberately rejects overlapping calls, so finish the previous recording
  // before spawning a short-lived flyover. Concurrent calls have a separate
  // regression in test-r230-pairs.cjs.
  await page.evaluate(kinds=>{for(const k of kinds)WaterFX.r226Mode(k,'off')},kinds);
  await page.waitForFunction(()=>R224WildlifeAudio.debug().engine?.natureVoices===0,undefined,{timeout:15000});
  await page.waitForTimeout(800);
  const loc=kind==='gull'?4:0;
  const setup=await page.evaluate(async({kind,loc,kinds})=>{
   if(modal)closePanel();if(phase!=='idle')idle('');travel(loc);s.minutes=720;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
   for(const k of kinds)WaterFX.r226Mode(k,'off');
   WaterFX.r230PairMode(kind,1);wildCounts={};wildEvents=[];motionSamples={};const spawned=WaterFX.r226Spawn(kind);return {spawned,loc:s.loc};
  },{kind,loc,kinds});
  assert.ok(setup.spawned,kind+' not allowed in test habitat');
  let timeout=false;
  try{await page.waitForFunction(k=>k==='butterfly'?(wildCounts[k]?.visible||0)>10:wildEvents.some(e=>e.kind===k),kind,{timeout:35000});}catch(e){timeout=true;}
  await page.waitForTimeout(1800);
  const row=await page.evaluate(kind=>({kind,counts:wildCounts,events:wildEvents,motion:motionSamples[kind]||[],audio:R224WildlifeAudio.debug(),render:WaterFX.naturePerformance()}),kind);
  if(kind==='duck'||kind==='butterfly'||kind==='dragonfly'||kind==='gull'||kind==='bird'){
   const frames=row.motion.filter(p=>p.u>.025&&p.u<.975);
   assert.ok(frames.length>3,kind+' insufficient motion frames');
   assert.ok(frames.every(p=>Number.isFinite(p.u)&&Number.isFinite(p.v)&&Number.isFinite(p.age)),kind+' invalid motion');
   assert.ok(frames.some((p,i)=>i>0&&Math.hypot(p.u-frames[0].u,p.v-frames[0].v)>.002),kind+' frozen motion');
   if(kind==='duck'){
    const gaps=frames.slice(1).map((p,i)=>p.q-frames[i].q);
    assert.ok(gaps.every(q=>q>=-1e-7),'duck reversed path');
    assert.ok(frames[frames.length-1].q-frames[0].q>.005,'duck failed to progress');
   }
  }
  console.log('R232_MOTION',JSON.stringify({kind,frames:row.motion.length,first:row.motion[0],last:row.motion.at(-1),fps:row.render.target,cost:row.render.cost}));
  console.log('R226_VISIBLE_EVENT',JSON.stringify({timeout,...row,motion:undefined}));rows.push({timeout,...row});
  assert.ok(!timeout,kind+' never reached audible/visible frame: '+JSON.stringify(row.counts));
  if(kind==='butterfly')assert.equal(row.events.length,0);
  else{
   assert.ok(row.events.some(e=>e.kind===kind&&e.audio.kind===kind&&e.audio.level>0));
   assert.ok(row.events.every(e=>e.u>=.02&&e.u<=.98&&e.v>=.02&&e.v<=.98));
   if(kind==='duck'||kind==='gull')assert.ok(row.events.every(e=>e.audio.name===kind));
  }
 }
 // Actual renderer plus deterministic repeated-frame guard for the same entity.
 const guard=await page.evaluate(()=>{
  for(const k of ['duck','frog','songbird','bird','dragonfly','butterfly','gull'])WaterFX.r226Mode(k,'off');
  const e={},before=R224WildlifeAudio.debug().played;
  for(let i=0;i<60;i++)WaterFX.r224AudioProbe(e,'frog',.5,.9);
  const after=R224WildlifeAudio.debug().played;
  setAudioVolume('ambientVolume',0);const muted=R224WildlifeAudio.debug().played;
  for(let i=0;i<60;i++)WaterFX.r224AudioProbe({},'frog',.5,.9);
  const still=R224WildlifeAudio.debug().played;
  setAudioVolume('ambientVolume',.65);
  return {before,after,muted,still};
 });
 assert.ok(guard.after-guard.before<=1);assert.equal(guard.muted,guard.still);
 assert.deepEqual(errors,[]);
 fs.mkdirSync('/tmp/r226-audit',{recursive:true});fs.writeFileSync('/tmp/r226-audit/report.json',JSON.stringify({rows,guard,errors},null,2));
 console.log('R226_REAL_RENDER_PASS',JSON.stringify(guard));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
