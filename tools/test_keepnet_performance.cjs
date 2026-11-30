const {chromium}=require('/tmp/fish-tests/node_modules/playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const {execFileSync}=require('node:child_process');
const {pathToFileURL}=require('node:url');
const path=require('node:path');
(async()=>{
 const meta=JSON.parse(fs.readFileSync('/tmp/fish-candidate/report.json'));
 if(!fs.readFileSync('/tmp/fish-candidate/game.html','utf8').includes('function comparisonEntry(')){console.log('Keepnet performance tests not applicable');return}
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const out='/tmp/keepnet-performance';fs.mkdirSync(out,{recursive:true});
 const errors=[];
 async function open(file){
  const page=await browser.newPage({viewport:{width:393,height:852},hasTouch:true,isMobile:true,deviceScaleFactor:1});
  page.on('pageerror',e=>errors.push(e.message));
  await page.goto(pathToFileURL(file).href,{waitUntil:'load',timeout:90000});await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
  await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=1000000;s.keepnet=0;s.bag=[];s.spinMode=s.feederMode=false;render()});
  return page;
 }
 async function measure(page){
  const session=await page.context().newCDPSession(page);
  await session.send('Emulation.setCPUThrottlingRate',{rate:4});
  const data=await page.evaluate(async()=>{
   showPanel('shop');shopSetGroup('common');tab('keepnet');
   let allocations=0;const original=comparisonCatalog;
   comparisonCatalog=function(k){allocations++;return original(k)};
   const keys=['keepnet','sonar','rod','reel','line','hook'];
   const times=[];
   try{
    // Deterministic comparison lookups, no DOM or frame timing.
    let checksum=0;
    for(let run=0;run<7;run++){
     const start=performance.now();
     for(let i=0;i<1500;i++)for(const k of keys){const x=groupCurrent(k==='keepnet'||k==='sonar'?'common':'float',k);checksum+=x===null?0:x+1}
     times.push(performance.now()-start);
    }
    const lookupCalls=allocations;allocations=0;
    const samples=[];
    for(let i=0;i<36;i++){
     const start=performance.now();if(i%6===0)shopSetGroup(i%12===0?'common':'float');
     tab(shopGroup==='common'?['keepnet','sonar','permits'][i%3]:['rod','reel','line','hook'][i%4]);
     samples.push(performance.now()-start);
     await new Promise(requestAnimationFrame);
    }
    const percentile=(a,p)=>a.slice().sort((x,y)=>x-y)[Math.floor((a.length-1)*p)];
    return {lookupMedianMs:percentile(times,.5),lookupCatalogCalls:lookupCalls,menuCatalogCalls:allocations,menuMedianMs:percentile(samples,.5),menuP95Ms:percentile(samples,.95),checksum,imageCache:menuImageCache.size,heap:performance.memory?.usedJSHeapSize||null};
   }finally{comparisonCatalog=original;closePanel()}
  });
  await session.send('Emulation.setCPUThrottlingRate',{rate:1});await session.detach();return data;
 }
 try{
  const base=await open(path.resolve('game-'+meta.base+'.html'));
  const before=await measure(base);
  await base.close();
  const page=await open('/tmp/fish-candidate/game.html');
  const after=await measure(page);
  assert.equal(after.checksum,before.checksum,'Current comparison results changed');
  if(meta.target==='0.40.54'){assert.ok(before.lookupCatalogCalls>0);assert.equal(after.lookupCatalogCalls,0,'Still builds comparison arrays for single lookups');assert.ok(after.menuCatalogCalls<before.menuCatalogCalls,'Menu catalog calls not reduced')}
  console.log('PERFORMANCE_BEFORE_AFTER',JSON.stringify({before,after}));
  const setup=await page.evaluate(()=>{
   s.keepnet=0;s.xp=xpThreshold(1);s.money=1000000;s.bag=[{id:0,w:1.25},{id:1,w:.75}];
   showPanel('shop');shopSetGroup('common');tab('keepnet');
   return {capacity:bagCapacity(),bag:JSON.stringify(s.bag),money:s.money,tiers:keepnets.map((v,i)=>({i,cap:v[1],level:requiredLevel('keepnet',i),price:v[2]}))};
  });
  assert.equal(setup.capacity,30);
  async function checkUpgradeOnly(current){
   const tiers=await page.evaluate(()=>[...$('panel').querySelectorAll('[data-keepnet-tier]')].map(e=>Number(e.dataset.keepnetTier)));
   assert.deepEqual(tiers,setup.tiers.map(t=>t.i).filter(i=>i>current),'Shop contains only larger keepnets');
   assert.equal(await page.locator('#panel .netSummary,#panel .keepnetShopCurrent,#panel [data-keepnet-current]').count(),0,'No duplicate catch summary in shop');
   const body=await page.locator('#panel').innerText();
   assert.ok(!body.includes('Вільно:')&&!body.includes('Заповнення'),'No catch occupancy information in shop');
   const title=await page.evaluate(()=>keepnets[s.keepnet][0]);
   assert.ok(!body.split('\n').some(line=>line.trim()===title),'No current keepnet row');
  }
  await checkUpgradeOnly(0);
  assert.ok(await page.locator('[data-action="buyKeepnet(1)"]').isDisabled());
  await page.evaluate(()=>buyKeepnet(1));
  assert.equal(await page.evaluate(()=>s.keepnet),0);
  await page.evaluate(()=>{s.xp=xpThreshold(5);s.money=0;drawPanel()});
  assert.ok(await page.locator('[data-action="buyKeepnet(1)"]').isDisabled());
  await page.evaluate(()=>buyKeepnet(1));assert.equal(await page.evaluate(()=>s.keepnet),0);
  const cash=await page.evaluate(()=>{s.money=1000000;drawPanel();return {money:s.money,price:shopPrice(keepnets[1][2])}});
  await page.locator('[data-action="buyKeepnet(1)"]').click();
  assert.equal(await page.evaluate(()=>s.money),cash.money-cash.price);
  assert.equal(await page.evaluate(()=>bagCapacity()),60);
  assert.equal(await page.evaluate(()=>JSON.stringify(s.bag)),setup.bag);
  await checkUpgradeOnly(1);
  assert.equal(await page.locator('[data-action="buyKeepnet(0)"]').count(),0);
  const locked=await page.evaluate(()=>s.money);
  await page.evaluate(()=>{buyKeepnet(0);buyKeepnet(1);buyKeepnet(-1);buyKeepnet(99)});
  assert.equal(await page.evaluate(()=>s.money),locked);
  for(const viewport of [{width:320,height:568},{width:360,height:640},{width:393,height:852},{width:430,height:932}]){
   await page.setViewportSize(viewport);
   assert.ok(await page.locator('[data-keepnet-tier="2"]').isVisible());
   await checkUpgradeOnly(1);
   const overflow=await page.evaluate(()=>{const p=$('panel').getBoundingClientRect();return [...$('panel').querySelectorAll('.keepnetShopCurrent,[data-keepnet-tier]')].some(e=>{const r=e.getBoundingClientRect();return r.left<p.left-1||r.right>p.right+1})});
   assert.equal(overflow,false);
  }
  await page.setViewportSize({width:393,height:852});await page.screenshot({path:path.join(out,'shop-keepnet.jpg'),type:'jpeg',quality:85});
  const max=await page.evaluate(()=>{s.xp=xpThreshold(100);drawPanel();return {money:s.money,price:shopPrice(keepnets.at(-1)[2]),index:keepnets.length-1}});
  await page.locator('[data-action="buyKeepnet('+max.index+')"]').click();
  assert.equal(await page.evaluate(()=>s.money),max.money-max.price);
  assert.equal(await page.evaluate(()=>bagCapacity()),500);
  await checkUpgradeOnly(max.index);
  assert.match(await page.locator('#panel').innerText(),/Максимальну місткість досягнуто/);
  assert.equal(await page.evaluate(()=>JSON.stringify(s.bag)),setup.bag);
  assert.ok(await page.evaluate(()=>fitsBag(498)&&!fitsBag(498.001)));
  await page.evaluate(async()=>{closePanel();save();await autoSaveWrite});
  await page.reload({waitUntil:'load'});await page.waitForFunction(()=>autoSaveReady);
  assert.deepEqual(await page.evaluate(()=>({keepnet:s.keepnet,bag:JSON.stringify(s.bag),money:s.money})),{keepnet:max.index,bag:setup.bag,money:max.money-max.price});
  await page.evaluate(()=>{$('intro').style.display='none';showPanel('quicknet')});
  assert.match(await page.locator('#panel').innerText(),/Вільно:/);
  assert.match(await page.locator('#panel').innerText(),/Вартість улову/);
  assert.ok(await page.locator('#panel .fishCutout').count()>=2,'Fishing keepnet still shows catch');
  if(await page.evaluate(()=>typeof groupedKeepnetRows==='function')){
    const fixture=await page.evaluate(()=>{
     const saved={bag:s.bag.slice(),money:s.money,earned:s.earned,unlocked:s.achievementUnlocked.slice(),claims:s.achievementClaims.slice(),worms:s.bait['Хробак']};
     const a=achievementCatalog.findIndex(v=>v[0]==='Завжди є запас');if(a<0||achievementCatalog[a][2]!==50)throw Error('Wrong achievement goal');
     s.achievementUnlocked=s.achievementUnlocked.filter(i=>i!==a);s.achievementClaims=s.achievementClaims.filter(i=>i!==a);
     s.bait['Хробак']=49;if(achievementProgress(a)!==49)throw Error('Premature unlock');
     s.bait['Хробак']=50;persistAchievementUnlocks();if(!s.achievementUnlocked.includes(a))throw Error('50 worms not unlocked');
     s.bag=[{id:0,w:.35},{id:1,w:.75},{id:0,w:.38},{id:0,w:.50}];drawPanel();
     window.groupedFixture=saved;return {sale:marketValue(fish[0],.38),money:s.money,total:s.bag.reduce((n,c)=>n+marketValue(fish[c.id],c.w),0)};
    });
    const group=page.locator('details.netSpecies[data-species="0"]');
    assert.equal(await page.locator('details.netSpecies').count(),2);
    assert.equal(await page.locator('.netSpecies summary .fishCutout').count(),2);
    assert.match(await group.locator('summary').innerText(),/3 шт\./);
    assert.equal(await group.locator('.netIndividual:visible').count(),0);
    await group.locator('summary').click();
    await page.waitForFunction(()=>document.querySelector('details.netSpecies[data-species="0"] .netIndividual'));
    assert.equal(await group.locator('.netIndividual:visible').count(),3);
    assert.deepEqual(await group.locator('.netIndividual').evaluateAll(rows=>rows.map(e=>+e.dataset.catchIndex)),[0,2,3]);
    await group.locator('[data-action="sellOne(2,false)"]').click();await page.locator('#gameConfirmCancel').click();
    assert.equal(await page.evaluate(()=>s.bag.length),4);
    await group.locator('[data-action="sellOne(2,false)"]').click();await page.locator('#gameConfirmOk').click();
    await page.waitForFunction(()=>s.bag.length===3);
    assert.equal(await page.evaluate(()=>s.money),fixture.money+fixture.sale);
    assert.deepEqual(await page.evaluate(()=>s.bag.map(c=>[c.id,c.w])),[[0,.35],[1,.75],[0,.50]]);
    assert.equal(await group.locator('.netIndividual:visible').count(),2);
    await page.evaluate(()=>{const v=window.groupedFixture;s.bag=v.bag;s.money=v.money;s.earned=v.earned;s.achievementUnlocked=v.unlocked;s.achievementClaims=v.claims;s.bait['Хробак']=v.worms;drawPanel();save()});
    console.log('PASS grouped catch weights, original indices, individual sale and 50 worm achievement');
    if(await page.evaluate(()=>typeof netIndividualMarkup==='function')){
      await page.evaluate(()=>{window.largeBagBackup=s.bag;closePanel();s.bag=Array.from({length:1000},(_,i)=>({id:i%2,w:.01}));showPanel('quicknet')});
      assert.equal(await page.locator('.netSpecies').count(),2);
      assert.equal(await page.locator('.netIndividual').count(),0);
      const openGroup=page.locator('details.netSpecies[data-species="0"]');
      await openGroup.locator('summary').click();
      await page.waitForFunction(()=>document.querySelectorAll('details.netSpecies[data-species="0"] .netIndividual').length===500);
      assert.equal(await page.locator('.netIndividual').count(),500);
      await openGroup.locator('summary').click();
      await page.waitForFunction(()=>document.querySelectorAll('.netIndividual').length===0);
      await page.evaluate(()=>{s.bag=window.largeBagBackup;closePanel();showPanel('quicknet')});
      console.log('PASS lazy keepnet 1000 catches: zero closed individual rows, 500 open, zero after collapse');
    }
  }
  if(await page.evaluate(()=>typeof keepnetQuotes==='function')){
   const setupTrophy=await page.evaluate(()=>{
    window.trophyTestBackup={bag:s.bag,money:s.money,earned:s.earned};
    const f=fish.find(f=>f&&f.price>0&&Number.isFinite(f.trophy)&&f.trophy>0);
    s.bag=[{id:f.id,w:f.trophy},{id:f.id,w:f.trophy/2},{id:f.id,w:f.trophy*1.1}];drawPanel();
    return {q:keepnetQuotes(),id:f.id,ordinary:f.trophy/2,money:s.money,earned:s.earned,bag:JSON.stringify(s.bag)};
   });
   const mass=page.locator('[data-action="appraiseAll()"]');
   assert.equal(setupTrophy.q.count,2);assert.ok(setupTrophy.q.loss>0);
   await page.locator('[data-action="sellAll()"]').click();assert.match(await page.locator('#gameConfirmText').innerText(),/Втратите/);await page.locator('#gameConfirmCancel').click();
   assert.equal(await page.evaluate(()=>JSON.stringify(s.bag)),setupTrophy.bag);
   await page.evaluate(()=>{window.trophySale=sellOne(0,false)});assert.match(await page.locator('#gameConfirmText').innerText(),/на вагу/);await page.locator('#gameConfirmCancel').click();await page.evaluate(()=>window.trophySale);
   await mass.click();await page.locator('#gameConfirmCancel').click();assert.equal(await page.evaluate(()=>JSON.stringify(s.bag)),setupTrophy.bag);
   await mass.click();await page.locator('#gameConfirmOk').click();await page.waitForFunction(()=>s.bag.length===1);
   assert.deepEqual(await page.evaluate(()=>({money:s.money,earned:s.earned,bag:s.bag})),{money:setupTrophy.money+setupTrophy.q.trophyValue,earned:setupTrophy.earned+setupTrophy.q.trophyValue,bag:[{id:setupTrophy.id,w:setupTrophy.ordinary}]});
   assert.equal(await mass.isDisabled(),true);
   await page.evaluate(()=>{const v=window.trophyTestBackup;s.bag=v.bag;s.money=v.money;s.earned=v.earned;drawPanel();save()});
   console.log('PASS trophy warnings, cancellation, bulk appraisal, exact money and ordinary catch preserved');
  }
  if(await page.evaluate(()=>typeof orderTrophies==='function')){
   const fixture=await page.evaluate(()=>{
    window.orderGuardBackup={bag:s.bag,money:s.money,earned:s.earned,xp:s.xp,orderState:JSON.parse(JSON.stringify(s.orderState))};
    const o=orderCatalog[1],f=fish[o.fish],ordinary=f.trophy*.4;
    s.bag=[{id:f.id,w:f.trophy},...Array.from({length:o.count-1},()=>({id:f.id,w:ordinary}))];
    s.orderState.active=[o.id];s.xp=xpThreshold(100);showPanel('orders');
    return {id:o.id,bag:JSON.stringify(s.bag),money:s.money,earned:s.earned,pay:orderSelection(o).value+o.bonus,completed:s.orderState.completed,fish:f.n};
   });
   const button=page.locator('[data-action="deliverOrder('+fixture.id+')"]');
   assert.match(await button.innerText(),/трофеєм/);
   await button.click();assert.match(await page.locator('#gameConfirmText').innerText(),new RegExp(fixture.fish));
   assert.equal(await page.evaluate(()=>JSON.stringify(s.bag)),fixture.bag);
   await page.locator('#gameConfirmCancel').click();
   assert.deepEqual(await page.evaluate(()=>({bag:JSON.stringify(s.bag),money:s.money,completed:s.orderState.completed})),{bag:fixture.bag,money:fixture.money,completed:fixture.completed});
   await button.click();await page.locator('#gameConfirmOk').click();await page.waitForFunction(()=>s.bag.length===0);
   assert.deepEqual(await page.evaluate(()=>({money:s.money,earned:s.earned,completed:s.orderState.completed})),{money:fixture.money+fixture.pay,earned:fixture.earned+fixture.pay,completed:fixture.completed+1});
   await page.evaluate(()=>{const o=orderCatalog[1],f=fish[o.fish];s.bag=[{id:f.id,w:f.trophy},...Array.from({length:o.count},()=>({id:f.id,w:f.trophy*.4}))];s.orderState.active=[o.id];drawPanel()});
   assert.equal(await page.evaluate(()=>orderTrophies(orderSelection(orderCatalog[1])).length),0);
   await button.click();await page.waitForFunction(()=>s.bag.length===1);assert.equal(await page.evaluate(()=>orderTrophies({selected:s.bag}).length),1);
   await page.evaluate(()=>{const v=window.orderGuardBackup;Object.assign(s,v);closePanel();showPanel('quicknet');save()});
   console.log('PASS order trophy confirmation, cancel without side effects, exact payout and ordinary fish priority');
  }
  const expected=await page.evaluate(()=>({money:s.money,total:s.bag.reduce((a,c)=>a+marketValue(fish[c.id],c.w),0)}));
  await page.evaluate(()=>{window.testKeepnetSale=sellAll()});
  await page.locator('#gameConfirmCancel').click();await page.evaluate(()=>window.testKeepnetSale);
  assert.equal(await page.evaluate(()=>JSON.stringify(s.bag)),setup.bag);
  await page.evaluate(()=>{window.testKeepnetSale=sellAll()});
  await page.locator('#gameConfirmOk').click();await page.evaluate(()=>window.testKeepnetSale);
  assert.equal(await page.evaluate(()=>s.bag.length),0);assert.equal(await page.evaluate(()=>s.money),expected.money+expected.total);
  assert.equal(await page.evaluate(()=>bagCapacity()),500);
  assert.deepEqual(errors,[]);
  const report={version:meta.target,tiers:setup.tiers,locked:true,insufficientFunds:true,upgradePreservesCatch:true,skipUpgrade:true,duplicatePurchaseBlocked:true,capacityBoundary:true,saveReload:true,saleCancellation:true,saleValue:true,viewports:4,upgradeOnlyShop:true,fishingKeepnetSummaryPreserved:true,before,after,errors};
  fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));
  console.log('PASS keepnet transactions and performance',JSON.stringify(report));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
