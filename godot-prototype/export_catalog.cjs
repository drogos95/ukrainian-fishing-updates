const {chromium}=require('playwright'),fs=require('fs'),assert=require('node:assert/strict'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox'],headless:true});
 try{
  const page=await browser.newPage();
  await page.goto('file:///tmp/r247.html',{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
  const catalog=await page.evaluate(()=>({
   locations:locs.map((loc,id)=>({...loc,id,spot:spotTitle(id),water:parentWater(id),meta:spotMeta[id]||null})),
   fish,gear,baits,spinRods,spinLures,feederRods,baskets,waterGroups,waterNames
  }));
  assert.equal(catalog.locations.length,20);
  assert.equal(catalog.fish.length,103);
  catalog.fish.forEach((f,id)=>{assert.equal(f.id,id);assert.ok(f.n)});
  for(const [k,count] of Object.entries({rod:6,reel:6,line:6,hook:6,float:7}))assert.equal(catalog.gear[k].length,count);
  fs.writeFileSync('godot-prototype/assets/catalog.json',JSON.stringify(catalog));
  console.log('CATALOG_EXPORT_PASS',catalog.locations.length,catalog.fish.length);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
