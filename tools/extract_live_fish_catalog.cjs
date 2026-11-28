const {chromium}=require('playwright');
const fs=require('node:fs');
const {execFileSync}=require('node:child_process');
const {pathToFileURL}=require('node:url');
const path=require('node:path');
(async()=>{
 const m=JSON.parse(Buffer.from(JSON.parse(fs.readFileSync('update.json')).payload,'base64').toString());
 if(!/^\d+\.\d+\.\d+$/.test(m.version)) throw Error('Invalid version');
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 try{
  const page=await browser.newPage();
  await page.goto(pathToFileURL(path.resolve('game-'+m.version+'.html')).href,{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof fish!=='undefined'&&Array.isArray(fish));
  fs.writeFileSync('/tmp/live-fish-catalog.json',JSON.stringify(await page.evaluate(()=>fish.map(f=>({id:f.id,name:f.n})))));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
