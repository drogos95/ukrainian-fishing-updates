const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const out='/tmp/r240-audit',rows=[],errors=[];fs.mkdirSync(out,{recursive:true});
 try{
 const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true,deviceScaleFactor:2});
 page.on('pageerror',e=>errors.push(e.message));await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
 await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='high';s.frameRate=60;render()});
 for(let i=0;i<20;i++){
  await page.evaluate(async i=>{if(modal)closePanel();if(phase!=='idle')idle('');travel(i);s.minutes=720;refreshScene();WaterFX.invalidate();await WaterFX.whenReady()},i);
  await page.waitForTimeout(700);
  const row=await page.evaluate(async i=>{
   const a=WaterFX.r239MotionAudit(undefined,true);
   if(!a||!a.count)throw Error('missing directional renderer '+i);
   await new Promise(r=>setTimeout(r,950));
   const b=WaterFX.r239MotionAudit(undefined,true),q=WaterFX.r238QualityAudit();
   let changed=0,strongChanged=0,opaque=0,reverse=0,wrapFault=0,maxWidth=0,visible=0;
   if(a.width!==b.width||a.height!==b.height)throw Error('unexpected high raster resize');
   for(let k=0;k<b.pixels.length;k+=4){if(a.pixels[k+3]>200&&b.pixels[k+3]>200){opaque++;const delta=Math.abs(a.pixels[k]-b.pixels[k])+Math.abs(a.pixels[k+1]-b.pixels[k+1])+Math.abs(a.pixels[k+2]-b.pixels[k+2]);if(delta>3)changed++;if(delta>36)strongChanged++}}
   for(let j=0;j<b.points.length;j++){
    const x=a.points[j],y=b.points[j];maxWidth=Math.max(maxWidth,y.len*2/b.width);
    if(y.ux<=x.ux||y.uy<=x.uy||y.vx<=0||y.vy<=0)reverse++;
    if(y.x<x.x&&!(x.x>a.width&&y.x<0))wrapFault++;
    if(y.y<x.y&&!(x.y>x.bottom&&y.y<y.top))wrapFault++;
    if(y.x>0&&y.x<b.width&&y.y>y.top&&y.y<y.bottom)visible++;
   }
   // Inspect many offscreen wraps with a small timestep, using the exact
   // position function used by the real rendering path.
   for(let t=0;t<240;t+=.5){
    const p=WaterFX.r239MotionAudit(t),n=WaterFX.r239MotionAudit(t+.5);
    for(let j=0;j<p.points.length;j++){
     const x=p.points[j],y=n.points[j];
     if(y.ux<=x.ux||y.uy<=x.uy)reverse++;
     if(y.x<x.x&&!(x.x>p.width&&y.x<0))wrapFault++;
     if(y.y<x.y&&!(x.y>x.bottom&&y.y<y.top))wrapFault++;
    }
   }
   return {i,name:locs[i].n,changed,strongChanged,opaque,reverse,wrapFault,maxWidth,visible,count:b.count,dt:b.time-a.time,stripDraws:b.stripDraws,quality:q,debug:WaterFX.debug(),nature:WaterFX.naturePerformance(),plant:WaterFX.plantPerformance()};
  },i);
  assert.ok(row.dt>0&&row.changed>9000&&row.strongChanged>1000&&row.opaque>100,row.name+' frozen raster');
  assert.equal(row.reverse,0,row.name+' backward motion');assert.equal(row.wrapFault,0,row.name+' visible reset');
  assert.equal(row.stripDraws,0);assert.ok(row.maxWidth<=.10&&row.visible>0,row.name+' long band or no visible ripples');
  assert.ok(!row.nature.fault&&!row.plant.fault&&!row.debug.leafFailed&&!row.debug.grassFailed);
  if([1,10,12].includes(i))assert.ok(row.quality.photos[0].w===539&&row.quality.photos[0].h===965);
  await page.screenshot({path:out+'/scene-'+i+'.png'});rows.push(row);
  console.log('R240_VISIBLE_SCENE',JSON.stringify({i,changed:row.changed,strongChanged:row.strongChanged,visible:row.visible,dt:row.dt,reverse:row.reverse,wrapFault:row.wrapFault,maxWidth:row.maxWidth,stripDraws:row.stripDraws,quality:row.quality}));
 }
 assert.equal(rows.length,20);assert.deepEqual(errors,[]);console.log('R240_ALL_SCENES_PASS',rows.length);
 }finally{await browser.close();fs.writeFileSync(out+'/report.json',JSON.stringify({rows,errors},null,2))}
})().catch(e=>{console.error(e);process.exitCode=1});
