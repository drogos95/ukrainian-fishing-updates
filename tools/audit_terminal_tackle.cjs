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
