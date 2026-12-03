const {chromium}=require('playwright'),assert=require('node:assert/strict'),fs=require('node:fs'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const dir=process.argv[2];fs.mkdirSync(dir,{recursive:true});const rows=[];
 try{
 const page=await browser.newPage({viewport:{width:480,height:900},isMobile:true,hasTouch:true,deviceScaleFactor:1});
 await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
 await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;render()});
 for(let i=0;i<20;i++){
  const row=await page.evaluate(async i=>{
   if(modal)closePanel();if(phase!=='idle')idle('');travel(i);s.minutes=720;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
   const src=photoLocation(i)?.src;const img=new Image();img.src=src;await img.decode();
   const c=document.createElement('canvas');c.width=img.naturalWidth;c.height=img.naturalHeight;const g=c.getContext('2d');g.drawImage(img,0,0);
   return {i,name:locs[i].n,width:c.width,height:c.height,src,jpg:c.toDataURL('image/jpeg',.96),geometry:WaterFX.r237PhotoGeometry()};
  },i);
  fs.writeFileSync(dir+'/l'+i+'.jpg',Buffer.from(row.jpg.split(',')[1],'base64'));
  const {src,jpg,...info}=row;if(process.env.R237_EXPORT_URIS==='1')fs.writeFileSync(dir+'/l'+i+'.uri',src);rows.push(info);console.log('R237_SOURCE',JSON.stringify(info));
 }
 assert.equal(rows.length,20);fs.writeFileSync(dir+'/geometry.json',JSON.stringify(rows,null,2));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
