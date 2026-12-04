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
   keepnets,keepnetLevels:keepnets.map((_,i)=>requiredLevel('keepnet',i)),
   feeds,
   achievements:achievementCatalog.map(a=>a.slice(0,5)),
   achievementMeta,
   themedMedals:themedMedals.map(m=>[m[0],m[1],m[2]]),
   achievementFishIds:availableFish.map(f=>f.id),
   orders:orderCatalog.map(o=>({...o,waters:orderWaters(o)}))
  }));
  assert.equal(catalog.locations.length,20);
  assert.equal(catalog.fish.length,103);
  assert.equal(catalog.themedMedals.length,21,'Original medal series count');
  // The original School of Fishing medal uses a percent-encoded SVG URI.
  // Normalize its transport encoding only, retaining the exact SVG and reward IDs.
  catalog.themedMedals=catalog.themedMedals.map(([name,ids,art])=>{
   const prefix='data:image/svg+xml;charset=utf-8,';
   if(art.startsWith(prefix))art='data:image/svg+xml;base64,'+Buffer.from(decodeURIComponent(art.slice(prefix.length)),'utf8').toString('base64');
   return [name,ids,art];
  });
  for(const [name,ids,art] of catalog.themedMedals){
   assert.ok(typeof name==='string'&&name.length>0,'Missing medal name');
   assert.ok(Array.isArray(ids)&&ids.length>0,'Missing medal requirements: '+name);
   assert.ok(ids.every(id=>Number.isInteger(Number(id))&&Number(id)>=0&&Number(id)<catalog.achievements.length),'Invalid medal reward ID: '+name);
   assert.equal(new Set(ids.map(Number)).size,ids.length,'Duplicate reward within medal: '+name);
   assert.equal(ids.length,5,'Original five achievements per medal: '+name);
   assert.ok(typeof art==='string'&&art.startsWith('data:image/svg+xml'),'Missing original medal art: '+name);
  }
  // Keep the exact SVG bytes from r247. Its school medal is URI-encoded,
  // while the other twenty are already base64-encoded.
  catalog.themedMedals=catalog.themedMedals.map(([name,ids,art])=>{
   const base64Prefix='data:image/svg+xml;base64,';
   const uriPrefix='data:image/svg+xml;charset=utf-8,';
   if(art.startsWith(base64Prefix)){
    assert.ok(Buffer.from(art.slice(base64Prefix.length),'base64').toString('utf8').includes('<svg'),'Invalid original SVG: '+name);
    return [name,ids,art];
   }
   assert.ok(art.startsWith(uriPrefix),'Unknown original medal SVG encoding: '+name);
   const svg=decodeURIComponent(art.slice(uriPrefix.length));
   assert.ok(svg.includes('<svg'),'Invalid original SVG: '+name);
   return [name,ids,base64Prefix+Buffer.from(svg,'utf8').toString('base64')];
  });
  console.log('ORIGINAL_MEDALS_PASS',JSON.stringify(catalog.themedMedals.map(([name,ids])=>({name,ids}))));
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
  // Preserve the original feed catalogue and identify consumption/attraction rules.
  assert.ok(Array.isArray(catalog.feeds)&&catalog.feeds.length>0);
  const feedNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/feed|groundbait|bite|attract|cast|catchPool/i.test(n)))].slice(0,200);
  const feedAudit=await page.evaluate(names=>{
   const functions={},tables={};
   for(const name of [...new Set([...names,...Object.keys(window).filter(n=>/feed|groundbait|bite|attract|cast|catchPool/i.test(n))])]){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function'){
      const source=String(value);
      if(/groundbait|feedMix|feeds\[|basketFits/i.test(source)||/feed|groundbait/i.test(name))functions[name]=source.slice(0,12000);
     }else if(Array.isArray(value)&&/feed|groundbait/i.test(name)&&value.length<=100&&JSON.stringify(value).length<=12000)tables[name]=value;
    }catch{}
   }
   return {feeds,functions,tables,stateKeys:Object.keys(s).filter(n=>/feed|groundbait|basket/i.test(n))};
  },feedNames);
  fs.writeFileSync('godot-prototype/assets/groundbait-source-audit.json',JSON.stringify(feedAudit,null,2));
  console.log('GROUNDBAIT_CATALOG',JSON.stringify(feedAudit.feeds));
  for(const [name,source] of Object.entries(feedAudit.functions)) console.log('GROUNDBAIT_RULE',name,JSON.stringify(source));
  console.log('GROUNDBAIT_AUDIT_PASS',Object.keys(feedAudit.functions).length);
  // Extract original permit declarations and rules, excluding player save contents.
  const permitNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/permit|licen[cs]e|canKeep|release|clock|dayLength/i.test(n)))].slice(0,160);
  const permitAudit=await page.evaluate(names=>{
   const rules={},tables={};
   for(const name of [...new Set([...names,...Object.keys(window).filter(n=>/permit|licen[cs]e|canKeep|release|clock|dayLength/i.test(n))])]){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function')rules[name]=String(value).slice(0,8000);
     else if(value!==null&&typeof value==='object'&&/permit|licen[cs]e/i.test(name)){
      const raw=JSON.stringify(value);
      if(raw&&raw.length<=10000)tables[name]=value;
     }else if(typeof value==='number'&&Number.isFinite(value)&&/^[A-Z_]+$/.test(name))tables[name]=value;
    }catch{}
   }
   const species=fish.filter(f=>f.permit!=null&&f.permit!=='').map(f=>({id:f.id,n:f.n,permit:f.permit,price:f.price}));
   return {tables,rules,species,stateKeys:Object.keys(s).filter(n=>/permit|licen[cs]e/i.test(n))};
  },permitNames);
  assert.ok(permitAudit.species.length>0,'Restricted species missing');
  assert.ok(Object.keys(permitAudit.rules).length>0,'Permit rules missing');
  fs.writeFileSync('godot-prototype/assets/permit-source-audit.json',JSON.stringify(permitAudit,null,2));
  console.log('PERMIT_TABLES',JSON.stringify(permitAudit.tables));
  console.log('PERMIT_SPECIES',JSON.stringify(permitAudit.species));
  for(const [name,source] of Object.entries(permitAudit.rules))console.log('PERMIT_RULE',name,JSON.stringify(source));
  console.log('PERMIT_STATE_KEYS',JSON.stringify(permitAudit.stateKeys));
  console.log('PERMIT_AUDIT_PASS',Object.keys(permitAudit.rules).length);
  // Read achievement definitions and counters without touching the original save.
  const achNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/^(ach|achievement)|record|statistic|trophy/i.test(n)))].slice(0,150);
  const achAudit=await page.evaluate(names=>{
   const tables={},rules={};
   for(const name of [...new Set([...names,...Object.keys(window).filter(n=>/^(ach|achievement)|record|statistic|trophy/i.test(n))])]){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function')rules[name]=String(value).slice(0,12000);
     else if(value&&typeof value==='object'){
      const raw=JSON.stringify(value);
      if(raw&&raw.length<=30000)tables[name]=value;
     }
    }catch{}
   }
   return {tables,rules,stateKeys:Object.keys(s).filter(n=>/ach|record|stat|trophy|caught|earned|released/i.test(n))};
  },achNames);
  assert.ok(Object.keys(achAudit.rules).length>0,'Achievement rules missing');
  fs.writeFileSync('godot-prototype/assets/achievement-source-audit.json',JSON.stringify(achAudit,null,2));
  for(const [name,value] of Object.entries(achAudit.tables))console.log('ACHIEVEMENT_TABLE',name,JSON.stringify(value));
  for(const [name,source] of Object.entries(achAudit.rules))console.log('ACHIEVEMENT_RULE',name,JSON.stringify(source));
  console.log('ACHIEVEMENT_STATE_KEYS',JSON.stringify(achAudit.stateKeys));
  console.log('ACHIEVEMENT_AUDIT_PASS',Object.keys(achAudit.rules).length);
  // Inspect original trade order definitions, eligibility, delivery and cooldown.
  // Only export definitions and function source, never mutable player progress.
  const orderNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/order|contract|delivery|supplier/i.test(n)))].slice(0,180);
  const orderAudit=await page.evaluate(names=>{
   const tables={},rules={};
   for(const name of [...new Set([...names,...Object.keys(window).filter(n=>/order|contract|delivery|supplier/i.test(n))])]){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function')rules[name]=String(value).slice(0,16000);
     else if(value&&typeof value==='object'&&/catalog|plan|definition|template|^orders$|^tradeOrders$|^fishOrders$|^orderTypes$/i.test(name)){
      const raw=JSON.stringify(value);
      if(raw&&raw.length<=45000)tables[name]=value;
     }else if(typeof value==='number'&&Number.isFinite(value)&&/cooldown|duration|limit|interval/i.test(name))tables[name]=value;
    }catch{}
   }
   const relevantFunctions=[...new Set([...Object.keys(rules), ...names])];
   return {tables,rules,stateKeys:Object.keys(s).filter(n=>/order|contract|deliver/i.test(n)),names:relevantFunctions};
  },orderNames);
  assert.ok(Object.keys(orderAudit.rules).length>0,'Trade order rules missing');
  assert.ok(Object.keys(orderAudit.tables).length>0,'Trade order definitions missing');
  fs.writeFileSync('godot-prototype/assets/order-source-audit.json',JSON.stringify(orderAudit,null,2));
  for(const [name,value] of Object.entries(orderAudit.tables))console.log('ORDER_TABLE',name,JSON.stringify(value));
  for(const [name,source] of Object.entries(orderAudit.rules))console.log('ORDER_RULE',name,JSON.stringify(source));
  console.log('ORDER_STATE_KEYS',JSON.stringify(orderAudit.stateKeys));
  console.log('ORDER_AUDIT_PASS',Object.keys(orderAudit.rules).length);
  // Read the original progression and economy without mutating legacy state.
  const economyNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/xp|level|marketValue|appraisal|shopPrice|repairCost|resale|sellPrice|catchReward|catchValue/i.test(n)))].slice(0,200);
  const economyAudit=await page.evaluate(names=>{
   const rules={},tables={};
   for(const name of [...new Set([...names,...Object.keys(window).filter(n=>/xp|level|marketValue|appraisal|shopPrice|repairCost|resale|sellPrice|catchReward|catchValue/i.test(n))])]){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function')rules[name]=String(value).slice(0,16000);
     else if(value!==null&&typeof value==='object'&&/threshold|level|unlock|price|economy/i.test(name)){
      const raw=JSON.stringify(value);
      if(raw&&raw.length<=30000)tables[name]=value;
     }else if(typeof value==='number'&&Number.isFinite(value)&&/^[A-Z_]+$/.test(name))tables[name]=value;
    }catch{}
   }
   const thresholds=Array.from({length:100},(_,i)=>xpThreshold(i+1));
   const groups={...gear,spin:spinRods,lure:spinLures,feeder:feederRods,basket:baskets,keepnet:keepnets};
   const unlocks=Object.fromEntries(Object.entries(groups).map(([k,v])=>[k,v.map((_,i)=>requiredLevel(k,i))]));
   const weights=[0.01,0.1,0.25,1,2,5,10,50];
   const marketSamples=fish.map(f=>({id:f.id,values:weights.map(w=>marketValue(f,w)),appraisals:weights.map(w=>appraisal(f,w))}));
   const priceSamples=[0,1,2,18,35,100,700,1000,45000].map(v=>[v,shopPrice(v)]);
   return {rules,tables,thresholds,unlocks,weights,marketSamples,priceSamples};
  },economyNames);
  assert.equal(economyAudit.thresholds.length,100);
  assert.ok(economyAudit.thresholds.every((v,i,a)=>Number.isFinite(v)&&v>=0&&(i===0||v>a[i-1])),'Invalid original XP thresholds');
  assert.ok(economyAudit.marketSamples.length===103);
  fs.writeFileSync('godot-prototype/assets/economy-source-audit.json',JSON.stringify(economyAudit,null,2));
  console.log('ECONOMY_XP_THRESHOLDS',JSON.stringify(economyAudit.thresholds));
  console.log('ECONOMY_UNLOCKS',JSON.stringify(economyAudit.unlocks));
  console.log('ECONOMY_SHOP_SAMPLES',JSON.stringify(economyAudit.priceSamples));
  console.log('ECONOMY_MARKET_WEIGHTS',JSON.stringify(economyAudit.weights));
  console.log('ECONOMY_MARKET_SAMPLES',JSON.stringify(economyAudit.marketSamples));
  for(const [name,value] of Object.entries(economyAudit.tables))console.log('ECONOMY_TABLE',name,JSON.stringify(value));
  for(const [name,source] of Object.entries(economyAudit.rules))console.log('ECONOMY_RULE',name,JSON.stringify(source));
  console.log('ECONOMY_AUDIT_PASS',Object.keys(economyAudit.rules).length);
  // Audit the disposable browser's clean save schema and conversion rules.
  // No player files are used or modified. Preserve unknown fields in the archive.
  const migrationNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/normalize|parseImportedSave|defaultState|initialState|newState|ownedWear|activeItem|activeWear|^A$|^spinning$|^feeder$|^bagCapacity$|^feedMix/i.test(n)))].slice(0,150);
  const migrationAudit=await page.evaluate(names=>{
   const rules={};
   for(const name of names){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{const value=eval(name);if(typeof value==='function')rules[name]=String(value).slice(0,20000);}catch{}
   }
   const fields=Object.fromEntries(Object.entries(s).map(([key,value])=>[key,value===null?'null':Array.isArray(value)?'array':typeof value]));
   const clean={};
   for(const key of Object.keys(fields)){
    if(/money|^xp$|^loc$|items|wear|owned|condition|bait|bag|keepnet|records|caught|^total$|earned|trophy|permit|orderState|achievement|spin|feeder|basket|feed|depth|selected|method|mode|released/i.test(key)){
     const raw=JSON.stringify(s[key]);
     if(raw&&raw.length<24000)clean[key]=s[key];
    }
   }
   const counters=typeof A==='function'?JSON.parse(JSON.stringify(A())):null;
   return {fields,clean,counters,rules};
  },migrationNames);
  for(const key of ['money','loc','items','wear','owned','bait','bag','records','permits','xp','achievementClaims','orderState'])assert.ok(key in migrationAudit.fields,'Missing source save field: '+key);
  fs.writeFileSync('godot-prototype/assets/migration-source-audit.json',JSON.stringify(migrationAudit,null,2));
  console.log('MIGRATION_FIELDS',JSON.stringify(migrationAudit.fields));
  for(const [key,value] of Object.entries(migrationAudit.clean))console.log('MIGRATION_DEFAULT',key,JSON.stringify(value));
  console.log('MIGRATION_COUNTERS',JSON.stringify(migrationAudit.counters));
  for(const [name,source] of Object.entries(migrationAudit.rules))console.log('MIGRATION_RULE',name,JSON.stringify(source));
  console.log('MIGRATION_SCHEMA_PASS',Object.keys(migrationAudit.fields).length);
  // Preserve original artifact IDs, equipment, collections, story and reward rules.
  // Audit only definitions and functions from the exact legacy release.
  const artifactNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/artifact|magnet|museum|carpath|chapter|collection|survey|treasure|searchGear/i.test(n)))].slice(0,220);
  const artifactAudit=await page.evaluate(names=>{
   const tables={},rules={};
   for(const name of [...new Set([...names,...Object.keys(window).filter(n=>/artifact|magnet|museum|carpath|chapter|collection|survey|treasure|searchGear/i.test(n))])]){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function')rules[name]=String(value).slice(0,16000);
     else if(value!==null&&typeof value==='object'&&/catalog|magnets|chapters|collections|plans|rewards|prices|^museum|^artifactRar/i.test(name)){
      const raw=JSON.stringify(value);
      if(raw&&raw.length<=40000)tables[name]=value;
     }else if(typeof value==='number'&&Number.isFinite(value)&&/price|cost|level|limit|chance|duration/i.test(name))tables[name]=value;
    }catch{}
   }
   return {tables,rules,artifacts:artifactCatalog,magnets:artifactMagnets,chapters:carpathianChapters,initialState:JSON.parse(JSON.stringify(s.artifacts)),museum:{first:museumFirstPay,repeat:museumRepeatPay,reduced:museumRepeatReduced,limit:museumRepeatLimit},collectionPay:artifactCollectionPay,dayRule:String(researchDay)};
  },artifactNames);
  assert.equal(artifactAudit.artifacts.length,30,'Original artifact count');
  assert.equal(artifactAudit.chapters.length,5,'Original story chapters');
  assert.ok(artifactAudit.magnets.length>=4,'Missing search equipment');
  assert.equal(new Set(artifactAudit.artifacts.map(a=>a.id)).size,30,'Artifact IDs must be unique');
  fs.writeFileSync('godot-prototype/assets/artifact-source-audit.json',JSON.stringify(artifactAudit,null,2));
  console.log('ARTIFACT_CATALOG',JSON.stringify(artifactAudit.artifacts));
  console.log('ARTIFACT_MAGNETS',JSON.stringify(artifactAudit.magnets));
  console.log('ARTIFACT_CHAPTERS',JSON.stringify(artifactAudit.chapters));
  console.log('ARTIFACT_INITIAL_STATE',JSON.stringify(artifactAudit.initialState));
  console.log('ARTIFACT_MUSEUM',JSON.stringify(artifactAudit.museum));
  console.log('ARTIFACT_COLLECTION_PAY',JSON.stringify(artifactAudit.collectionPay));
  console.log('ARTIFACT_DAY_RULE',artifactAudit.dayRule);
  for(const [name,value] of Object.entries(artifactAudit.tables))if(!['artifactCatalog','artifactMagnets','carpathianChapters'].includes(name))console.log('ARTIFACT_TABLE',name,JSON.stringify(value));
  for(const [name,source] of Object.entries(artifactAudit.rules))console.log('ARTIFACT_RULE',name,JSON.stringify(source));
  console.log('ARTIFACT_AUDIT_PASS',Object.keys(artifactAudit.rules).length);
  // Research rewards and Prut release restrictions must match the source.
  const researchNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/research|prut|questWater|parentWater|canKeep|release|advanceGameTime|questXP/i.test(n)))].slice(0,180);
  const researchAudit=await page.evaluate(names=>{
   const rules={},tables={};
   for(const name of [...new Set([...names,...Object.keys(window).filter(n=>/research|prut|questWater|parentWater|canKeep|release|advanceGameTime|questXP/i.test(n))])]){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function')rules[name]=String(value).slice(0,20000);
     else if(value!==null&&typeof value==='object'&&/research|prut/i.test(name)){
      const raw=JSON.stringify(value);
      if(raw&&raw.length<30000)tables[name]=value;
     }else if(typeof value==='number'&&Number.isFinite(value)&&/research|prut/i.test(name))tables[name]=value;
    }catch{}
   }
   return {rules,tables,plans:researchPlans,spots:locs.map((l,i)=>({id:i,name:l.n,water:parentWater(i),releaseOnly:questWater(i)})),initial:{researchDays:s.researchDays,prutQuest:s.prutQuest}};
  },researchNames);
  assert.equal(researchAudit.spots.length,20);
  assert.ok(researchAudit.spots.some(x=>x.releaseOnly),'Prut release-only spots missing');
  assert.ok(Object.keys(researchAudit.plans).length>0,'Research plans missing');
  assert.ok(researchAudit.rules.prutRelease&&researchAudit.rules.researchRelease,'Research reward rules missing');
  fs.writeFileSync('godot-prototype/assets/research-source-audit.json',JSON.stringify(researchAudit,null,2));
  console.log('RESEARCH_PLANS',JSON.stringify(researchAudit.plans));
  console.log('RESEARCH_SPOTS',JSON.stringify(researchAudit.spots));
  console.log('RESEARCH_INITIAL',JSON.stringify(researchAudit.initial));
  for(const [name,value] of Object.entries(researchAudit.tables))console.log('RESEARCH_TABLE',name,JSON.stringify(value));
  for(const [name,source] of Object.entries(researchAudit.rules))console.log('RESEARCH_RULE',name,JSON.stringify(source));
  console.log('RESEARCH_AUDIT_PASS',Object.keys(researchAudit.rules).length);
  // Audit real fish schools and sonar from r247; do not invent a separate
  // visual-only population. Future 3D coordinates use a scene adapter.
  const sonarNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/sonar|population|school|fishInSpot|bottomAt|depthAt|habitat|spawnFish|fishAt|fishPool|biteChance|chooseFish|pickFish|fishWeight/i.test(n)))].slice(0,200);
  const sonarAudit=await page.evaluate(names=>{
   const rules={},tables={};
   for(const name of [...new Set([...names,...Object.keys(window).filter(n=>/sonar|population|school|fishInSpot|bottomAt|depthAt|habitat|spawnFish|fishAt|fishPool|biteChance|chooseFish|pickFish|fishWeight/i.test(n))])]){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function')rules[name]=String(value).slice(0,24000);
     else if(value!==null&&typeof value==='object'&&/sonar|population|school|habitat/i.test(name)){
      const raw=JSON.stringify(value);
      if(raw&&raw.length<30000)tables[name]=value;
     }else if(typeof value==='number'&&Number.isFinite(value)&&/sonar|population|school/i.test(name))tables[name]=value;
    }catch{}
   }
   return {rules,tables,sonars,levels:sonars.map((_,i)=>requiredLevel('sonar',i)),initial:{sonarOwned:s.sonarOwned,sonarActive:s.sonarActive,population:s.population},spots:locs.map((l,i)=>({id:i,water:parentWater(i),meta:spotMeta[i]||null}))};
  },sonarNames);
  assert.equal(sonarAudit.sonars.length,3,'Original sonar equipment count');
  assert.deepEqual(sonarAudit.levels,[15,35,55],'Original sonar unlock levels');
  assert.equal(sonarAudit.spots.length,20);
  assert.ok(sonarAudit.rules.normalizePopulation&&sonarAudit.rules.normalizeSonar,'Original save normalization missing');
  assert.ok(Object.keys(sonarAudit.rules).length>5,'Original school rules missing');
  fs.writeFileSync('godot-prototype/assets/sonar-population-source-audit.json',JSON.stringify(sonarAudit,null,2));
  console.log('SONAR_CATALOG',JSON.stringify(sonarAudit.sonars));
  console.log('SONAR_LEVELS',JSON.stringify(sonarAudit.levels));
  console.log('SONAR_INITIAL',JSON.stringify(sonarAudit.initial));
  console.log('SONAR_SPOTS',JSON.stringify(sonarAudit.spots));
  for(const [name,value] of Object.entries(sonarAudit.tables))console.log('SONAR_TABLE',name,JSON.stringify(value));
  for(const [name,source] of Object.entries(sonarAudit.rules))console.log('SONAR_RULE',name,JSON.stringify(source));
  console.log('SONAR_POPULATION_AUDIT_PASS',Object.keys(sonarAudit.rules).length);
  // Exact discounts and travel tariffs, sampled on the disposable source page.
  // Mutations to this temporary browser state are restored before returning.
  const pricingNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/discount|travel|shopPrice|buyPermit|permitBuy|purchasePermit|buyKeepnet|buyBait|buyFeed|buySpin|buyFeeder|buyBasket|buyGear|buySonar|artifactBuy|earned|achievementClaims|achievementUnlock/i.test(n)))].slice(0,180);
  const pricingAudit=await page.evaluate(names=>{
   const rules={},tables={};
   for(const name of [...new Set([...names,...Object.keys(window).filter(n=>/discount|travel|shopPrice|buyPermit|permitBuy|buyKeepnet|buyBait|buyFeed|buySpin|buyFeeder|buyBasket|buyGear|buySonar|artifactBuy/i.test(n))])]){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function')rules[name]=String(value).slice(0,18000);
     else if(value!==null&&typeof value==='object'&&/discount|travel/i.test(name)){
      const raw=JSON.stringify(value);
      if(raw&&raw.length<30000)tables[name]=value;
     }else if(typeof value==='number'&&Number.isFinite(value)&&/discount|travel/i.test(name))tables[name]=value;
    }catch{}
   }
   const originalLoc=s.loc,originalXP=s.xp;
   try{
    const tariffs=locs.map((_,from)=>{
     s.loc=from;
     return locs.map((_,to)=>travelCost(to));
    });
    const discounts=Array.from({length:100},(_,i)=>{
     s.xp=xpThreshold(i+1);
     return {level:i+1,percent:discountPercent(),prices:[2,18,65,700,8000].map(n=>shopPrice(n))};
    });
    return {rules,tables,tariffs,discounts};
   }finally{s.loc=originalLoc;s.xp=originalXP;}
  },pricingNames);
  assert.equal(pricingAudit.tariffs.length,20);
  assert.ok(pricingAudit.tariffs.every(row=>row.length===20&&row.every(n=>Number.isFinite(n)&&n>=0)),'Invalid original travel tariffs');
  assert.equal(pricingAudit.discounts.length,100);
  assert.ok(pricingAudit.discounts.every(x=>Number.isFinite(x.percent)&&x.percent>=0&&x.percent<=100),'Invalid original discount percentage');
  assert.ok(pricingAudit.rules.discountPercent&&pricingAudit.rules.travelCost,'Original pricing rules missing');
  fs.writeFileSync('godot-prototype/assets/pricing-source-audit.json',JSON.stringify(pricingAudit,null,2));
  console.log('PRICING_TARIFFS',JSON.stringify(pricingAudit.tariffs));
  console.log('PRICING_DISCOUNTS',JSON.stringify(pricingAudit.discounts));
  for(const [name,value] of Object.entries(pricingAudit.tables))console.log('PRICING_TABLE',name,JSON.stringify(value));
  for(const [name,source] of Object.entries(pricingAudit.rules))console.log('PRICING_RULE',name,JSON.stringify(source));
  console.log('PRICING_AUDIT_PASS',Object.keys(pricingAudit.rules).length);
  // Export only clean source preferences and their rules, no player data.
  const settingNames=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/settings|frameRate|fps|volume|vibrat|controlHints|audio|tutorial|weatherState|lightState/i.test(n)))].slice(0,180);
  const settingAudit=await page.evaluate(names=>{
   const defaults={},rules={};
   for(const key of ['frameRate','controlHints','vibrate','online','ambientVolume','effectsVolume','musicVolume'])defaults[key]=s[key];
   for(const name of names){if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;try{const value=eval(name);if(typeof value==='function')rules[name]=String(value).slice(0,16000)}catch{}}
   return {defaults,rules};
  },settingNames);
  for(const key of ['frameRate','ambientVolume','effectsVolume','musicVolume'])assert.ok(Number.isFinite(settingAudit.defaults[key]),'Invalid preference '+key);
  for(const key of ['controlHints','vibrate','online'])assert.equal(typeof settingAudit.defaults[key],'boolean','Invalid preference '+key);
  fs.writeFileSync('godot-prototype/assets/settings-source-audit.json',JSON.stringify(settingAudit,null,2));
  console.log('SETTINGS_DEFAULTS',JSON.stringify(settingAudit.defaults));
  for(const [name,source] of Object.entries(settingAudit.rules))console.log('SETTINGS_RULE',name,JSON.stringify(source));
  console.log('SETTINGS_AUDIT_PASS',Object.keys(settingAudit.rules).length);
  // Extract original in-scene rig art, not the shop thumbnails.
  const rig=await page.evaluate(async()=>{
   async function raster(uri){
    const image=new Image();
    image.src=uri;
    await image.decode();
    const canvas=document.createElement('canvas');
    canvas.width=image.naturalWidth;canvas.height=image.naturalHeight;
    canvas.getContext('2d').drawImage(image,0,0);
    return canvas.toDataURL('image/png').split(',')[1];
   }
   const rods=await Promise.all(rigRodTextures.map(raster));
   const feeder={};
   for(const [key,uri] of Object.entries(feederRodTextures))feeder[key]=await raster(uri);
   const reels=await Promise.all(rigReelTextures.map(async (r,i)=>({body:await raster(r.body),handle:await raster(r.handle),anchor:r.anchor,pivot:r.pivot,trim:reelTrim[i]})));
   return {rods,feeder,reels};
  });
  assert.equal(rig.rods.length,6);
  assert.equal(Object.keys(rig.feeder).length,4);
  assert.equal(rig.reels.length,6);
  function saveRig(name,bytes){
   const filename='rig-'+name+'.png';
   const raw=Buffer.from(bytes,'base64');
   assert.equal(raw.subarray(0,8).toString('hex'),'89504e470d0a1a0a');
   fs.writeFileSync('godot-prototype/assets/'+filename,raw);
   return 'res://assets/'+filename;
  }
  const rigManifest={rods:rig.rods.map((x,i)=>saveRig('rod-'+i,x)),feeder:Object.fromEntries(Object.entries(rig.feeder).map(([k,x])=>[k,saveRig('feeder-'+k,x)])),reels:rig.reels.map((r,i)=>({...r,body:saveRig('reel-'+i,r.body),handle:saveRig('handle-'+i,r.handle)}))};
  fs.writeFileSync('godot-prototype/assets/rig-assets.json',JSON.stringify(rigManifest));
  console.log('ORIGINAL_RIG_EXPORT_PASS',rigManifest.rods.length,Object.keys(rigManifest.feeder).length,rigManifest.reels.length);
  // Original catalogue photographs. Resize only for mobile menu memory.
  // Preserve attribution metadata and exact source IDs.
  const thumbnails=await page.evaluate(async()=>{
   const result=[];
   for(const [key,entry] of Object.entries(embeddedPhotoPack)){
    if(!/^(f\d+|b\d+|k\d+|g(?:rod|reel|line|hook|float)-\d+)$/.test(key))continue;
    const im=new Image();
    im.src=entry.src;await im.decode();
    const scale=Math.min(1,192/Math.max(im.naturalWidth,im.naturalHeight));
    const canvas=document.createElement('canvas');
    canvas.width=Math.max(1,Math.round(im.naturalWidth*scale));
    canvas.height=Math.max(1,Math.round(im.naturalHeight*scale));
    const ctx=canvas.getContext('2d');
    ctx.imageSmoothingEnabled=true;ctx.imageSmoothingQuality='high';
    ctx.drawImage(im,0,0,canvas.width,canvas.height);
    result.push({key,w:canvas.width,h:canvas.height,credit:entry.credit??null,png:canvas.toDataURL('image/png').split(',')[1]});
   }
   return result;
  });
  assert.equal(thumbnails.length,148);
  // Special gear and artifact art are procedural source images rather than
  // entries in embeddedPhotoPack. Resolve through the original menu helpers.
  const specialArt=await page.evaluate(async()=>{
   const items=[];
   for(const [key,count,art] of [
    ['spinRod',spinRods.length,spinArt],
    ['spinLure',spinLures.length,lureArt],
    ['feederRod',feederRods.length,feederArt],
    ['basket',baskets.length,basketArt],
    ['feed',feeds.length,feedArt],
    ['sonar',sonars.length,sonarArt],
    ['search',7,i=>artifactGearRow(i,'','','')]
   ]){
    for(let i=0;i<count;i++)items.push([key+'-'+i,art(i)]);
   }
   for(const item of artifactCatalog)items.push(['artifact-'+item.id,artifactModels[item.id]]);
   async function resolveArt(raw){
    if(typeof raw!=='string')throw Error('Original artwork is not a string');
    if(raw.startsWith('data:')||raw.startsWith('blob:'))return raw;
    const doc=new DOMParser().parseFromString(raw,'text/html');
    const img=doc.querySelector('img');
    if(img)return img.getAttribute('src');
    const svg=doc.querySelector('svg');
    if(svg){
     svg.setAttribute('xmlns','http://www.w3.org/2000/svg');
     return 'data:image/svg+xml;charset=utf-8,'+encodeURIComponent(svg.outerHTML);
    }
    throw Error('Original artwork has no image: '+raw.slice(0,150));
   }
   const result=[];
   for(const [key,art] of items){
    try{
     const im=new Image();im.src=await resolveArt(art);await im.decode();
     const scale=Math.min(1,192/Math.max(im.naturalWidth,im.naturalHeight));
     const canvas=document.createElement('canvas');
     canvas.width=Math.max(1,Math.round(im.naturalWidth*scale));
     canvas.height=Math.max(1,Math.round(im.naturalHeight*scale));
     const ctx=canvas.getContext('2d');ctx.imageSmoothingEnabled=true;ctx.imageSmoothingQuality='high';
     ctx.drawImage(im,0,0,canvas.width,canvas.height);
     result.push({key,w:canvas.width,h:canvas.height,credit:'Original r247 artwork',png:canvas.toDataURL('image/png').split(',')[1]});
    }catch(err){throw Error('Artwork '+key+': '+err.message)}
   }
   return result;
  });
  assert.equal(specialArt.length,69);
  thumbnails.push(...specialArt);
  assert.equal(new Set(thumbnails.map(t=>t.key)).size,217);

  const menuArt={};
  for(const t of thumbnails){
   const filename='menu-'+t.key+'.png';
   const raw=Buffer.from(t.png,'base64');
   assert.equal(raw.subarray(0,8).toString('hex'),'89504e470d0a1a0a');
   assert.ok(t.w>0&&t.w<=192&&t.h>0&&t.h<=192);
   fs.writeFileSync('godot-prototype/assets/'+filename,raw);
   menuArt[t.key]={path:'res://assets/'+filename,width:t.w,height:t.h,credit:t.credit};
  }
  fs.writeFileSync('godot-prototype/assets/menu-art.json',JSON.stringify(menuArt,null,2));
  console.log('ORIGINAL_MENU_ART_EXPORT_PASS',thumbnails.length);













 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
