const {chromium}=require('/tmp/ros-tests/node_modules/playwright');
const assert=require('node:assert/strict'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox']});
 try{
  for(const viewport of [{width:390,height:844},{width:844,height:390}]){
   const page=await browser.newPage({viewport,deviceScaleFactor:2});const errors=[];page.on('pageerror',e=>errors.push(e.message));
   await page.goto('file:///tmp/ros-depth/Ros-2.5D.html');
   await page.waitForFunction(()=>window.rosDepthDebug?.().ready&&window.rosDepthDebug().rod);
   await page.click('#reset');await page.waitForTimeout(300);
   const a=await page.evaluate(()=>rosDepthDebug());
   assert.equal(a.rod.ringCount,7);assert.equal(a.registeredWater,true);
   await page.locator('#strength').fill('100');
   await page.mouse.move(viewport.width*.5,viewport.height*.45);await page.mouse.down();await page.mouse.move(viewport.width*.99,viewport.height*.12,{steps:10});await page.mouse.up();
   await page.waitForTimeout(700);
   const b=await page.evaluate(()=>rosDepthDebug());
   assert.ok(Math.abs(b.offsets[3]-b.offsets[1])>.1);
   assert.ok(Math.abs(a.rod.tipX-b.rod.tipX)>2,'rod tip follows camera');
   assert.equal(b.offsets[1],b.offsets[2],'reflection must stay registered');
   await page.click('#rodToggle');assert.equal(await page.evaluate(()=>rosDepthDebug().rodVisible),false);
   await page.click('#rodToggle');await page.click('#hideUI');await page.waitForTimeout(150);
   await page.screenshot({path:'/tmp/ros-depth/ros-'+viewport.width+'.png'});
   await page.click('#showUI');await page.click('#explode');
   assert.equal(await page.evaluate(()=>rosDepthDebug().mode),'explode');
   assert.deepEqual(errors,[]);await page.close();
  }
 }finally{await browser.close()}
 console.log('ROS DEPTH + ROD PASS');
})().catch(e=>{console.error(e);process.exit(1)});
