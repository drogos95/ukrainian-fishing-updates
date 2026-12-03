const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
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
    const a=WaterFX.debug(),start=performance.now();await new Promise(r=>setTimeout(r,800));const b=WaterFX.debug();
    return {i,name:locs[i].n,graphics:s.graphics,debug:Object.fromEntries(Object.entries(b).filter(([k,v])=>typeof v==='number'||typeof v==='boolean'||typeof v==='string')),nature:WaterFX.naturePerformance(),plant:WaterFX.plantPerformance(),delta:Object.fromEntries(Object.keys(b).filter(k=>typeof a[k]==='number'&&typeof b[k]==='number'&&/frames/i.test(k)).map(k=>[k,(b[k]-a[k])/((performance.now()-start)/1000)]))};
   },i);
   for(let j=0;j<3;j++){await page.screenshot({path:out+'/scene-'+i+'-'+j+'.png'});await page.waitForTimeout(400)}
   rows.push({...row,width:photo.width,height:photo.height});console.log('R234_SCENE',JSON.stringify(rows.at(-1)));
  }
  assert.equal(rows.length,20);assert.deepEqual(errors,[]);
 }finally{await browser.close();fs.writeFileSync(out+'/report.json',JSON.stringify({rows,errors},null,2))}
})().catch(e=>{console.error(e);process.exitCode=1});
