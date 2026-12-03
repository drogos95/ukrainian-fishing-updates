const {chromium}=require('playwright'),fs=require('fs'),assert=require('node:assert/strict'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox'],headless:true});
 try{
  const page=await browser.newPage();
  await page.goto('file:///tmp/r247.html',{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
  const catalog=await page.evaluate(()=>({
   locations:locs.map((loc,id)=>({...loc,id,spot:spotTitle(id),water:parentWater(id),meta:spotMeta[id]||null})),
   fish,gear,baits,spinRods,spinLures,feederRods,baskets,waterGroups,waterNames,
   keepnets,keepnetLevels:keepnets.map((_,i)=>requiredLevel('keepnet',i))
  }));
  assert.equal(catalog.locations.length,20);
  assert.equal(catalog.fish.length,103);
  assert.deepEqual(catalog.keepnets.map(x=>x[1]),[30,60,120,250,500]);
  assert.deepEqual(catalog.keepnets.map(x=>x[2]),[0,1200,4500,15000,45000]);
  assert.ok(catalog.keepnetLevels.every(x=>Number.isInteger(x)&&x>=0));
  console.log('KEEPNET_LEVELS',JSON.stringify(catalog.keepnetLevels));
  catalog.fish.forEach((f,id)=>{assert.equal(f.id,id);assert.ok(f.n)});
  for(const [k,count] of Object.entries({rod:6,reel:6,line:6,hook:6,float:7}))assert.equal(catalog.gear[k].length,count);
  fs.writeFileSync('godot-prototype/assets/catalog.json',JSON.stringify(catalog));
  console.log('CATALOG_EXPORT_PASS',catalog.locations.length,catalog.fish.length);
  // Inspect original keepnet rules separately: baskets is the feeder cage catalog.
  // Only collect relevant source declarations, never the player save values.
  const html=fs.readFileSync('/tmp/r247.html','utf8');
  const names=[...new Set([...html.matchAll(/\b(?:const|let|var)\s+([A-Za-z_$][\w$]*)\s*=/g)]
   .map(m=>m[1]).filter(n=>/bag|keepnet|sadok/i.test(n)))].slice(0,80);
  const keepnet=await page.evaluate(names=>{
   const tables={}, functions={};
   const relevant=[...new Set([...names,...Object.keys(window).filter(n=>/bag|keepnet|sadok/i.test(n)), 'bagCapacity','fitsBag'])];
   for(const name of relevant){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function')functions[name]=String(value).slice(0,3000);
     else if(Array.isArray(value)&&value.length<=100){
      const raw=JSON.stringify(value);
      if(raw&&raw.length<=12000)tables[name]=value;
     }
    }catch{}
   }
   return {tables,functions,stateKeys:Object.keys(s).filter(n=>/bag|keepnet|sadok/i.test(n)),starterCapacity:bagCapacity()};
  },names);
  assert.ok(Number.isFinite(keepnet.starterCapacity)&&keepnet.starterCapacity>0);
  assert.ok(keepnet.functions.bagCapacity);
  fs.writeFileSync('godot-prototype/assets/keepnet-source-audit.json',JSON.stringify(keepnet,null,2));
  console.log('KEEPNET_SOURCE_AUDIT',JSON.stringify(keepnet).slice(0,16000));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
