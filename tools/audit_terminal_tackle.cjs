const {chromium}=require('/tmp/fish-tests/node_modules/playwright');
const fs=require('node:fs'),assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process'),{pathToFileURL}=require('node:url');
(async()=>{
 const live=JSON.parse(Buffer.from(JSON.parse(fs.readFileSync('update.json','utf8')).payload,'base64'));
 const out='/tmp/terminal-tackle-audit';fs.mkdirSync(out,{recursive:true});
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage','--enable-webgl','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 const page=await browser.newPage({viewport:{width:393,height:852},deviceScaleFactor:1,hasTouch:true,isMobile:true});
 const errors=[];page.on('pageerror',e=>errors.push(e.message));
 try{
  await page.goto(pathToFileURL(require('node:path').resolve('game-'+live.version+'.html')).href,{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
  const catalog=await page.evaluate(()=>{
   s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;
   for(const k of Object.keys(gear)){s.owned[k]=gear[k].map((_,i)=>i);s.items[k]=0;s.wear[k]=100;s.condition[k]={}}
   s.spinOwned=spinRods.map((_,i)=>i);s.spinWear=spinRods.map(()=>100);s.feederOwned=feederRods.map((_,i)=>i);s.feederWear=feederRods.map(()=>100);s.basketOwned=baskets.map((_,i)=>i);s.spinKit={reel:0,line:0};s.feederKit={reel:0,line:0,hook:0};s.bait=Object.fromEntries(baits.map(([n])=>[n,1000]));s.groundbait=feeds.map(()=>1000);s.lureStock=spinLures.map(()=>100);s.feederMode=s.spinMode=false;render();
   return {hooks:gear.hook,baskets,lures:spinLures,spinRods,feederRods,feeds,baits,source:{drawRig:drawRig.toString(),updateFloatRig:updateFloatRig.toString(),gearThumb:gearThumb.toString(),lureFits:lureFits.toString(),basketFits:basketFits.toString()}};
  });
  console.log('TERMINAL_CATALOG',JSON.stringify({...catalog,source:undefined}));
  for(const [k,v] of Object.entries(catalog.source))console.log('TERMINAL_SOURCE '+k+'\n'+v);
  for(const [group,key] of [['float','hook'],['spin','lures'],['feeder','baskets'],['feeder','hook']]){
   const report=await page.evaluate(({group,key})=>{
    if(modal)closePanel();showPanel('shop');shopSetGroup(group);tab(key);
    const p=$('panel');return {group,key,text:p.innerText,images:[...p.querySelectorAll('img')].map(i=>({alt:i.alt,width:i.naturalWidth,height:i.naturalHeight,loaded:i.complete})),svg:[...p.querySelectorAll('.gearThumb svg,svg.gearThumb')].map(e=>e.outerHTML.slice(0,1600))};
   },{group,key});
   await page.screenshot({path:out+'/shop-'+group+'-'+key+'.png'});
   fs.writeFileSync(out+'/shop-'+group+'-'+key+'.json',JSON.stringify(report,null,2));
   console.log('TERMINAL_SHOP',JSON.stringify(report).slice(0,10000));
  }
  // Full equipment inventory, actual shop artwork and actual rig geometry.
  // This audit never publishes or edits the signed HTML.
  const visualDir=out+'/equipment';fs.mkdirSync(visualDir,{recursive:true});
  const inventory=await page.evaluate(async()=>{
   if(modal)closePanel();const rows=[],wrap=document.createElement('div');
   wrap.id='equipmentAuditSheet';wrap.style.cssText='position:fixed;inset:0;z-index:99999;background:#223c32;color:white;padding:10px;overflow:auto;font:12px sans-serif;';
   document.body.append(wrap);
   const add=(category,i,name,art,liveArt='')=>rows.push({category,i,name,art,liveArt});
   const image=src=>thumb(src);
   for(const [k,list] of Object.entries(gear))for(let i=0;i<list.length;i++)add(k,i,list[i][0],itemPhoto('g'+k+'-'+i)?image(itemPhoto('g'+k+'-'+i)):gearThumb(k,i),k==='float'?'<svg width="90" height="68" viewBox="-25 -42 50 72">'+floatArt(i)+'</svg>':'');
   for(let i=0;i<spinRods.length;i++)add('spin',i,spinRods[i][0],image(spinArt(i)));
   for(let i=0;i<feederRods.length;i++)add('feeder',i,feederRods[i][0],image(feederArt(i)));
   for(let i=0;i<spinLures.length;i++)add('lure',i,spinLures[i][0],image(lureArt(i)),'<svg width="90" height="68" viewBox="-18 -14 36 28">'+lureShape(i)+'</svg>');
   for(let i=0;i<baskets.length;i++)add('basket',i,baskets[i][0],image(basketArt(i)),'<svg width="90" height="68" viewBox="-22 -4 44 42">'+feederFlightArt(i)+'</svg>');
   for(let i=0;i<artifactMagnets.length;i++){const model=i===4?5:i;add('magnet',i,artifactMagnets[i].n,image(artifactGearModels[model]),image(artifactGearModels[model]))}
   add('rope',0,'Пошуковий трос',image(artifactGearModels[4]));
   add('survey',0,'Пошуковий гак',image(artifactGearModels[6]),image(artifactGearModels[6]));
   window.equipmentAuditRows=rows;
   window.equipmentAuditPage=async start=>{
    wrap.innerHTML='<p>Магазин (ліворуч) · модель (праворуч, якщо доступна)</p>'+rows.slice(start,start+8).map(r=>'<div style="height:88px;display:flex;align-items:center;gap:6px;border-bottom:1px solid #547367"><div style="width:84px">'+r.art+'</div><div style="width:90px">'+r.liveArt+'</div><span>'+r.category+' '+r.i+' · '+r.name+'</span></div>').join('');
    for(const im of wrap.querySelectorAll('img')){im.loading='eager';await im.decode()}
    return [...wrap.querySelectorAll('img')].map(im=>({w:im.naturalWidth,h:im.naturalHeight}));
   };
   return rows.map(({category,i,name,art,liveArt})=>({category,i,name,hasArt:!!art,hasLivePreview:!!liveArt}));
  });
  for(let i=0;i<inventory.length;i+=8){
   const decoded=await page.evaluate(i=>window.equipmentAuditPage(i),i);
   assert.ok(decoded.every(im=>im.w>0&&im.h>0),'Invalid equipment artwork');
   await page.locator('#equipmentAuditSheet').screenshot({path:visualDir+'/inventory-'+String(i/8).padStart(2,'0')+'.png'});
  }
  await page.evaluate(()=>{$('equipmentAuditSheet').remove();delete window.equipmentAuditRows;delete window.equipmentAuditPage});
  const rigs=[];
  for(const [mode,count] of [['float',6],['spin',6],['feeder',4]])for(let i=0;i<count;i++){
   for(let reel=0;reel<6;reel++){
    const rig=await page.evaluate(({mode,i,reel})=>{
     s.feederMode=mode==='feeder';s.spinMode=mode==='spin';s.items.rod=mode==='float'?i:0;s.spinRod=mode==='spin'?i:0;s.feederRod=mode==='feeder'?i:0;s.items.reel=reel;s.spinKit.reel=reel;s.feederKit.reel=reel;lastRigLayoutKey='';drawRig();const d=Tackle3D.debug();
     return {mode:d.mode,rod:d.rod,reel:d.reel,backend:d.backend,failed:d.failed,clearance:d.clearanceMm,route:d.route?.points,proportion:d.proportionAudit};
    },{mode,i,reel});
    rigs.push(rig);
    assert.equal(rig.mode,mode);assert.equal(rig.rod,i);assert.equal(rig.reel,reel);assert.ok(!rig.failed&&rig.route?.every(p=>p.every(Number.isFinite)));
    if(reel===i%6||mode==='float'&&i===0)await page.screenshot({path:visualDir+'/rig-'+mode+'-'+i+'-reel-'+reel+'.png'});
   }
  }
  const search=[];
  for(let index=0;index<6;index++){
   const flight=await page.evaluate(async index=>{
    if(modal)closePanel();if(phase!=='idle')idle('');
    s.feederMode=s.spinMode=false;s.artifacts.chapter=4;s.artifacts.magnets=[0,1,2,3,4];s.artifacts.rope=true;s.artifacts.survey=true;s.artifacts.wear=100;s.artifacts.equip=Math.min(index,4);
    travel(3);await WaterFX.whenReady();magnetMode=true;artifactSector=0;magnetMethod=index===5?1:0;magnetHUD();
    let point=null;for(let yy=.75;yy>.2&&!point;yy-=.025)for(let xx=.2;xx<.8;xx+=.035)if(waterAt(xx,yy)){point=[xx,yy];break}
    if(!point||!startMagnetCast(...point))return {index,reason:'No valid cast'};
    const m=magnetMotion,model=index===5?6:index===4?5:index;
    m.flight=.5;magnetDraw();
    const pic=$('magnetHeadImage'),rope=$('magnetRope'),stage={index,model,correctTexture:pic.getAttribute('href')===artifactGearModels[model],visible:$('magnetHead').getAttribute('visibility'),rope:rope.getAttribute('d'),duration:m.duration,shore:m.shore,point};
    // Freeze only this fixture's motion during screenshot, not production.
    magnetHeld=false;m.last=performance.now()+60000;
    return stage;
   },index);
   search.push(flight);if(flight.reason)continue;
   await page.screenshot({path:visualDir+'/search-flight-'+index+'.png'});
   const pull=await page.evaluate(()=>{
    const m=magnetMotion;m.stage='pull';m.progress=.5;magnetDraw();
    const p=[m.x+(m.shore[0]-m.x)*.5,m.y+(m.shore[1]-m.y)*.5];
    return {head:$('magnetHead').getAttribute('visibility'),rope:$('magnetRope').getAttribute('d'),inWater:waterAt(...p),ripple:$('magnetRipple').getAttribute('opacity')};
   });
   flight.pull=pull;
   await page.screenshot({path:visualDir+'/search-pull-'+index+'.png'});
   await page.evaluate(()=>{magnetLeave();render()});
  }
  const compatibility=await page.evaluate(()=>baskets.map((v,i)=>({i,name:v[0],fullWeight:basketWeight(i),rods:feederRods.map((r,j)=>({j,name:r[0],fits:basketFits(i,j)}))})));
  fs.writeFileSync(visualDir+'/equipment-report.json',JSON.stringify({version:live.version,inventory,rigs,search,compatibility},null,2));
  console.log('FULL_EQUIPMENT_AUDIT',JSON.stringify({version:live.version,inventory:inventory.length,rigs:rigs.length,search,compatibility}));
  assert.equal(rigs.length,96);assert.ok(inventory.every(r=>r.hasArt));
  assert.equal(search.filter(r=>r.correctTexture&&r.pull?.head==='hidden').length,6,'Search tool model/phase mismatch');
  await page.evaluate(()=>{magnetLeave();if(phase!=='idle')idle('');s.feederMode=s.spinMode=false;render()});
  const cases=[];
  for(const mode of ['float','spin','feeder']){
   const count=mode==='float'?catalog.hooks.length:mode==='spin'?catalog.lures.length:catalog.baskets.length;
   for(let index=0;index<count;index++){
    const info=await page.evaluate(async({mode,index})=>{
     if(modal)closePanel();if(phase!=='idle')idle('');
     s.feederMode=mode==='feeder';s.spinMode=mode==='spin';s.items.hook=mode==='float'?index:0;
     if(mode==='spin'){s.lureIndex=index;const r=spinRods.findIndex((_,j)=>{s.spinRod=j;return lureFits(index)});if(r<0)return {mode,index,reason:'no compatible rod'};s.spinRod=r}
     if(mode==='feeder'){s.basket=index;const r=feederRods.findIndex((_,j)=>basketFits(index,j));if(r<0)return {mode,index,reason:'no compatible rod'};s.feederRod=r;s.feedMix=0}
     let spot=null,location=-1;
     for(let i=0;i<locs.length&&!spot;i++){
      travel(i);
      if(mode==='spin'&&!lurePools[parentWater(s.loc)][index]?.length)continue;
      const bait=baits.find(([n])=>{s.selected=n;return currentBaitPool().length>0});if(bait)s.selected=bait[0];
      const max=mode==='feeder'?14+feederRods[s.feederRod][2]*.38:Infinity;
      for(let yy=.86;yy>.10&&!spot;yy-=.03)for(let xx=.15;xx<.86;xx+=.045)if(waterAt(xx,yy)&&castDistance(xx,yy)<=max){spot=[xx,yy];location=i;break}
     }
     if(!spot)return {mode,index,reason:'no matching cast point'};
     render();const rect=$('scene').getBoundingClientRect();
     $('scene').dispatchEvent(new PointerEvent('pointerdown',{clientX:rect.left+spot[0]*rect.width,clientY:rect.top+spot[1]*rect.height,isPrimary:true,pointerId:1,bubbles:true,cancelable:true}));
     await new Promise(requestAnimationFrame);updateFloatRig(performance.now());
     const line=$('thread'),p=$('tackleUnifiedPath'),r=Tackle3D.debug().route;
     const svg=[...$('scene').querySelectorAll('svg')].filter(e=>/float|rig|line|lure|basket|feeder|hook/i.test(e.id||'')).map(e=>({id:e.id,markup:e.outerHTML.slice(0,6000)}));
     return {mode,index,location,phase,notice:String(notice),terminal:line?.getAttribute('d'),unified:p?.getAttribute('d'),active:$('app').classList.contains('tackleUnifiedActive'),tip:r?.tip,svg};
    },{mode,index});
    cases.push(info);if(!info.reason)await page.screenshot({path:out+'/'+mode+'-'+index+'.png'});
    console.log('TERMINAL_CASE',JSON.stringify({...info,svg:undefined}));
   }
  }
  await page.evaluate(()=>{if(phase!=='idle')idle('')});
  const summary={version:live.version,counts:{hooks:catalog.hooks.length,lures:catalog.lures.length,baskets:catalog.baskets.length},cases:cases.map(({svg,...v})=>v),errors};
  fs.writeFileSync(out+'/catalog.json',JSON.stringify(catalog,null,2));fs.writeFileSync(out+'/cases.json',JSON.stringify(cases,null,2));fs.writeFileSync(out+'/summary.json',JSON.stringify(summary,null,2));
  console.log('TERMINAL_AUDIT_SUMMARY',JSON.stringify({version:live.version,counts:summary.counts,cases:cases.length,uncast:cases.filter(v=>v.reason||!['wait','spin','bite','fight'].includes(v.phase)).map(v=>({mode:v.mode,index:v.index,reason:v.reason||v.notice})),errors}));
  assert.deepEqual(errors,[]);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
