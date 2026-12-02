const {chromium}=require('playwright');
const fs=require('node:fs'),assert=require('node:assert/strict'),{execFileSync}=require('node:child_process');
const out='/tmp/r223-plant-audit';fs.mkdirSync(out,{recursive:true});
async function verifyRain(page,locations,label,out){
 const rows=[];
 const saved=await page.evaluate(()=>{
  window.rainTestWeather=weatherState;
  return {loc:s.loc,minutes:s.minutes,clock:s.permitClock,graphics:s.graphics};
 });
 try{
  const windAudit=await page.evaluate(()=>{
   if(typeof WaterFX.rainWindSample!=='function')return null;
   const rows=[];
   for(let loc=0;loc<20;loc++)for(const time of [0,1,15,60,180,600,1800,3600,14400]){
    const dt=.001,a=WaterFX.rainWindSample(time,loc),b=WaterFX.rainWindSample(time+dt,loc);
    rows.push({loc,time,slope:a.slope,actual:(b.drift-a.drift)/dt,angle:a.angle});
   }
   return rows;
  });
  if(windAudit){
   assert.equal(windAudit.length,180);
   for(const v of windAudit){
    assert.ok(v.slope>=.03&&v.slope<=.083&&Math.abs(v.actual-v.slope)<.00002,JSON.stringify(v));
    assert.ok(Math.abs(Math.tan(-v.angle)-v.actual)<.00002,JSON.stringify(v));
   }
   console.log('PASS',label,'bounded wind and velocity-aligned rain over four simulated hours',windAudit.length);
  }
  for(const loc of locations){
   const row=await page.evaluate(async loc=>{
    if(modal)closePanel();s.loc=loc;s.minutes=120;s.graphics='auto';
    weatherState=()=>({kind:'rain',w:{clear:0,cloud:0,rain:1,fog:0},label:'Дощ'});
    s.permitClock+=1;refreshScene();applyWeather();WaterFX.invalidate();await WaterFX.whenReady();
    const sleep=ms=>new Promise(r=>setTimeout(r,ms));
    for(let i=0;i<30&&WaterFX.debug().rainDepth.level<.80;i++)await sleep(120);
    const a=WaterFX.rainSnapshot(),raster=WaterFX.rainRasterDebug?.();
    // On a loaded mobile runner a fixed 150ms sleep can end before
    // any new raster frame. Require real forward progress instead.
    // No forced renders: production animation must advance on its own.
    if(raster){
     const deadline=performance.now()+4000;
     while(WaterFX.rainRasterDebug().draws<raster.draws+3){
      if(performance.now()>deadline)throw Error('Rain raster stalled '+JSON.stringify({loc,before:raster,after:WaterFX.rainRasterDebug()}));
      await sleep(50);
     }
    }else await sleep(150);
    const b=WaterFX.rainSnapshot(),d=WaterFX.debug().rainDepth;
    let changed=0,visible=0,wet=true;
    if(a.width===b.width&&a.height===b.height)for(let p=3;p<b.pixels.length;p+=4){
     if(b.pixels[p]>4)visible++;
     if(Math.abs(a.pixels[p]-b.pixels[p])>5)changed++;
    }
    for(const [x,y,rx,ry] of d.rings)for(const [dx,dy] of [[0,0],[-1,0],[1,0],[0,-1],[0,1]])if(!waterAt(x+dx*rx,y+dy*ry))wet=false;
    return {loc,level:d.level,counts:d.counts,rings:d.rings.length,wet,visible,changed,profile:WaterFX.debug().rainProfile,windSlope:d.windSlope,dropAngle:d.dropAngle};
   },loc);
   assert.ok(row.level>.75&&row.counts.every(n=>n>0)&&row.visible>40&&row.changed>20&&row.wet,JSON.stringify(row));
   if(row.profile)assert.deepEqual(row.profile,[{length:8,width:.70},{length:14,width:1.05},{length:23,width:1.50}]);
   if(windAudit)assert.ok(row.windSlope>=.03&&row.windSlope<=.083&&Math.abs(Math.tan(-row.dropAngle)-row.windSlope)<.00001,JSON.stringify(row));
   rows.push(row);
  }
  assert.ok(rows.some(r=>r.rings>0),'No water impacts rendered');
  fs.mkdirSync(out,{recursive:true});
  await page.screenshot({path:out+'/'+label+'-rain-night.png'});
  await page.evaluate(()=>{s.minutes=720;s.permitClock+=1;applyLighting();applyWeather()});
  await page.waitForTimeout(400);
  await page.screenshot({path:out+'/'+label+'-rain-day.png'});
  await page.evaluate(()=>{weatherState=()=>({kind:'clear',w:{clear:1,cloud:0,rain:0,fog:0},label:'Ясно'});s.permitClock+=1;applyWeather()});
  await page.waitForFunction(()=>WaterFX.debug().rainDepth.level===0,undefined,{timeout:12000});
  assert.ok(await page.evaluate(()=>WaterFX.rainSnapshot().pixels.every((v,i)=>i%4!==3||v===0)),'Rain remains after clear weather');
  console.log('PASS',label,'three rain depth planes, moving pixels, wet-only impact rings and clear-weather fade',JSON.stringify(rows));
 }finally{
  await page.evaluate(saved=>{weatherState=window.rainTestWeather;delete window.rainTestWeather;s.loc=saved.loc;s.minutes=saved.minutes;s.permitClock=saved.clock;s.graphics=saved.graphics;refreshScene();applyWeather();render();WaterFX.invalidate()},saved);
 }
}


(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const report={plants:[],errors:[]};
 try{
 const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 page.on('pageerror',e=>report.errors.push(e.message));
 page.on('console',m=>{if(m.type()==='warning'&&/rendering recovery|vegetation.*failed/i.test(m.text()))report.errors.push(m.text())});
 await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
 await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='auto';s.frameRate=60;render()});
 for(const i of [2,9,18])for(const minutes of [720,120]){
 const row=await page.evaluate(async({i,minutes})=>{
 if(modal)closePanel();travel(i);s.minutes=minutes;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
 const sleep=ms=>new Promise(r=>setTimeout(r,ms));await sleep(700);
 let a=WaterFX.foliageSharpness(),b=a;let maxMoving=0;for(let n=0;n<5;n++){await sleep(570);b=WaterFX.foliageSharpness();let changed=0;if(a.pixels.length===b.pixels.length)for(let k=3;k<b.pixels.length;k+=4)if(a.pixels[k]>5&&b.pixels[k]>5&&Math.abs(a.pixels[k-3]-b.pixels[k-3])+Math.abs(a.pixels[k-2]-b.pixels[k-2])+Math.abs(a.pixels[k-1]-b.pixels[k-1])>2)changed++;maxMoving=Math.max(maxMoving,changed);}
 let visible=0,moving=0;
 for(let k=3;k<b.pixels.length;k+=4){if(b.pixels[k]>5)visible++;if(a.pixels.length===b.pixels.length&&a.pixels[k]>5&&b.pixels[k]>5&&Math.abs(a.pixels[k-3]-b.pixels[k-3])+Math.abs(a.pixels[k-2]-b.pixels[k-2])+Math.abs(a.pixels[k-1]-b.pixels[k-1])>6)moving++;}
 const d=WaterFX.debug();return {i,minutes,visible,moving,maxMoving,regions:WaterFX.plantMotionR223Audit(),leafPixels:d.leafPixels,grassPixels:d.grassPixels,leafFailed:d.leafFailed,grassFailed:d.grassFailed};
 },{i,minutes});
 report.plants.push(row);console.log('CANOPY',JSON.stringify(row));
 assert.ok(!row.leafFailed&&!row.grassFailed&&row.grassPixels>0&&row.maxMoving>0,JSON.stringify(row));
 for(const z of row.regions.filter(z=>z.points>0&&z.before>1e-5)){
 const gain=i===2?(z.type==='grass'?1.28:z.type==='reed'?1.12:1):z.type==='leaf'?1.25:1;
 assert.ok(Math.abs(z.after/z.before-gain)<.00001,JSON.stringify(z));
 }
 if(i===2)assert.ok(row.regions.some(z=>z.type==='grass'&&z.points>0&&z.after>z.before),'Dnipro foreground grass not tested');
 await page.screenshot({path:out+'/canopy-'+i+'-'+minutes+'.png'});
 }
 // Rain tests passed stage 3; no weather changes in this patch.
 assert.deepEqual(report.errors,[]);
 }finally{fs.writeFileSync(out+'/report.json',JSON.stringify(report,null,2));await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
