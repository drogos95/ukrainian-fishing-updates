const {chromium}=require('/tmp/ros-tests/node_modules/playwright');
const assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox','--enable-unsafe-swiftshader','--use-angle=swiftshader']});
 try{
  const page=await browser.newPage({viewport:{width:390,height:844},deviceScaleFactor:1});const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.goto('file:///tmp/ros-rod-preview/Ros-3D-rods.html');await page.waitForFunction(()=>rosDepthDebug().rod?.triangles>1000,{},{timeout:60000});
  const a=await page.evaluate(()=>rosDepthDebug());assert.equal(a.rod.ringCount,7);assert.ok(a.engineHash.length===64);
  const poses=await page.evaluate(()=>[rosRodPose('cast',.40),rosRodPose('cast',.67),rosRodPose('hook',.15),rosRodPose('hook',.81)]);
  assert.ok(poses[0].angle>40&&poses[1].angle< -30&&poses[2].angle>30&&Math.abs(poses[3].angle)<.01);
  await page.selectOption('#gearMode','feeder');await page.waitForFunction(()=>rosDepthDebug().rod?.mode==='feeder');assert.equal((await page.evaluate(()=>rosDepthDebug())).rod.ringCount,10);
  await page.selectOption('#gearMode','spin');await page.waitForFunction(()=>rosDepthDebug().rod?.mode==='spin');assert.equal((await page.evaluate(()=>rosDepthDebug())).rod.ringCount,8);
  await page.selectOption('#gearMode','float');await page.selectOption('#gearRod','1');await page.waitForFunction(()=>rosDepthDebug().rod?.rod===1);
  await page.click('#cast');await page.waitForFunction(()=>rosDepthDebug().rod?.landed,{},{timeout:15000});
  await page.click('#hook');await page.waitForFunction(()=>rosDepthDebug().rod?.phase==='lift'||rosDepthDebug().rod?.phase==='hold');
  await page.waitForFunction(()=>rosDepthDebug().rod?.action==='idle');
  await page.click('#hideUI');await page.screenshot({path:'/tmp/ros-rod-preview/ros.png'});assert.deepEqual(errors,[]);
  console.log('ROS ORIGINAL TACKLE AND ACTIONS PASS',a.engineHash);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
