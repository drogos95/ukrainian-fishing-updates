const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage','--enable-unsafe-swiftshader','--use-angle=swiftshader']});
 const out='/tmp/r234-graphics',rows=[],errors=[];fs.mkdirSync(out,{recursive:true});
 try{
  const page=await browser.newPage({viewport:{width:480,height:900},isMobile:true,hasTouch:true,deviceScaleFactor:1});
  page.on('pageerror',e=>errors.push(e.message));
  await page.addInitScript(()=>{window.__fishingLabIsolated=true});
  await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
  await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='high';s.frameRate=60;render()});
  for(let i=0;i<20;i++){
   const photo=await page.evaluate(async i=>{
    if(modal)closePanel();if(phase!=='idle')idle('');travel(i);s.minutes=720;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
    const src=photoLocation(i)?.src;const img=new Image();img.src=src;await img.decode();
    const c=document.createElement('canvas');c.width=img.naturalWidth;c.height=img.naturalHeight;const g=c.getContext('2d');g.drawImage(img,0,0);
    return {name:locs[i].n,width:c.width,height:c.height,jpg:c.toDataURL('image/jpeg',.92),custom:!!s.photos?.[i]};
   },i);
   fs.writeFileSync(out+'/photo-'+i+'.jpg',Buffer.from(photo.jpg.split(',')[1],'base64'));
   const row=await page.evaluate(async i=>{
    const a=WaterFX.debug(),first=WaterFX.r234SurfaceAudit(),start=performance.now();await new Promise(r=>setTimeout(r,800));const b=WaterFX.debug(),second=WaterFX.r234SurfaceAudit();let changed=0,visible=0;if([4,10,12,19].includes(i)){for(let k=3;k<second.pixels.length;k+=4){if(second.pixels[k]>0)visible++;if(Math.abs(second.pixels[k-3]-first.pixels[k-3])+Math.abs(second.pixels[k-2]-first.pixels[k-2])+Math.abs(second.pixels[k-1]-first.pixels[k-1])>9&&second.pixels[k]>128&&first.pixels[k]>128)changed++;}}const surface={mode:second.mode,map:second.map,frames:second.frames-first.frames,cost:second.cost,visible,changed};
    return {i,name:locs[i].n,graphics:s.graphics,surface,debug:Object.fromEntries(Object.entries(b).filter(([k,v])=>typeof v==='number'||typeof v==='boolean'||typeof v==='string')),nature:WaterFX.naturePerformance(),plant:WaterFX.plantPerformance(),delta:Object.fromEntries(Object.keys(b).filter(k=>typeof a[k]==='number'&&typeof b[k]==='number'&&/frames/i.test(k)).map(k=>[k,(b[k]-a[k])/((performance.now()-start)/1000)]))};
   },i);
   for(let j=0;j<3;j++){await page.screenshot({path:out+'/scene-'+i+'-'+j+'.png'});await page.waitForTimeout(400)}
   rows.push({...row,width:photo.width,height:photo.height});console.log('R234_SCENE',JSON.stringify(rows.at(-1)));
  }
  assert.equal(rows.length,20);assert.deepEqual(errors,[]);
  for(const row of rows){assert.ok(!row.debug.leafFailed&&!row.debug.grassFailed&&!row.nature.fault&&!row.plant.fault,row.name);if([4,10,12,19].includes(row.i)){assert.equal(row.surface.mode,'perspective-water');assert.equal(row.surface.map,row.i);assert.ok(row.surface.frames>=3,row.name+' stalled');assert.ok(row.surface.visible>100&&row.surface.changed>100,row.name+' no animated surface pixels');}else assert.equal(row.surface.frames,0,row.name+' unexpected changed renderer');}
  console.log('R235_SURFACE_PASS',JSON.stringify(rows.map(r=>({i:r.i,surface:r.surface}))));
 }finally{await browser.close();fs.writeFileSync(out+'/report.json',JSON.stringify({rows,errors},null,2))}
})().catch(e=>{console.error(e);process.exitCode=1});
