const {chromium}=require('/tmp/fish-tests/node_modules/playwright');
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {execFileSync}=require('node:child_process'),{pathToFileURL}=require('node:url');
(async()=>{
 const meta=JSON.parse(fs.readFileSync('/tmp/fish-candidate/report.json'));
 if(!['0.40.60','0.40.66','0.40.73','0.40.74','0.40.75','0.40.76','0.40.77','0.40.78','0.40.79','0.40.80','0.40.81','0.40.82','0.40.83','0.40.84'].includes(meta.target))return;
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const errors=[];
 async function run(file,verify){
  const page=await browser.newPage({viewport:{width:393,height:852},deviceScaleFactor:2,hasTouch:true,isMobile:true});
  page.on('pageerror',e=>errors.push(e.message));
  await page.goto(pathToFileURL(file).href,{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
  const session=await page.context().newCDPSession(page);
  await session.send('Emulation.setCPUThrottlingRate',{rate:4});
  await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=1000000;s.graphics='auto';s.frameRate=60;s.spinMode=s.feederMode=false;travel(0);render()});
  const out={};
  out.locations=await page.evaluate(()=>{showPanel('loc');const p=$('panel'),before=p.querySelectorAll('.locPhoto').length;for(let i=0;i<12;i++)drawPanel();const after=p.querySelectorAll('.locPhoto').length;closePanel();return {before,after}});
  if(verify){assert.ok(out.locations.before>0);assert.equal(out.locations.before,out.locations.after,'Location thumbnails must not multiply')}
  for(const loc of [0,1,2,4]){
    await page.evaluate(i=>{travel(i);WaterFX.invalidate()},loc);
    await page.evaluate(()=>WaterFX.whenReady());
    await page.waitForTimeout(400);
    const sample=await page.evaluate(async()=>{
      const ds=[],start=performance.now();let last;
      return await new Promise(resolve=>{
        function step(now){
          if(last!==undefined)ds.push(now-last);last=now;
          if(now-start<2200){requestAnimationFrame(step);return}
          const sorted=ds.slice().sort((a,b)=>a-b),p=q=>sorted[Math.floor((sorted.length-1)*q)]||0;
          resolve({frames:ds.length,p50:p(.5),p95:p(.95),p99:p(.99),max:sorted.at(-1)||0,over50:ds.filter(x=>x>50).length,water:WaterFX.debug()});
        }
        requestAnimationFrame(step);
      });
    });
    assert.ok(sample.frames>0&&Number.isFinite(sample.p95));
    out['location'+loc]=sample;
  }
  await page.evaluate(()=>{showPanel('menu');save()});
  const saved=await page.evaluate(()=>JSON.parse(localStorage.getItem(SAVE_KEY)).money);
  assert.equal(saved,await page.evaluate(()=>s.money));
  await page.close();
  return out;
 }
 try{
   const before=await run(path.resolve('game-'+meta.base+'.html'),false);
   const after=await run('/tmp/fish-candidate/game.html',true);
   assert.deepEqual(errors,[]);
   const report={version:meta.target,cpuThrottle:4,viewport:'393x852 DPR 2',before,after,errors,notes:'Frame timing is hardware-dependent; comparative metrics are reported, not treated as a device FPS guarantee.'};
   fs.mkdirSync('/tmp/keepnet-performance',{recursive:true});
   fs.writeFileSync('/tmp/keepnet-performance/frame-pacing.json',JSON.stringify(report,null,2));
   console.log('FRAME_PACING_BEFORE_AFTER',JSON.stringify(report));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
