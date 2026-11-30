const {chromium,webkit}=require('/tmp/fish-tests/node_modules/playwright');
const fs=require('node:fs'),assert=require('node:assert/strict'),crypto=require('node:crypto');
const {execFileSync}=require('node:child_process');
(async()=>{
 const original=fs.readFileSync('/tmp/fish-candidate/game.html','utf8');
 if(!original.includes('Living nature v1'))return;
 const report=JSON.parse(fs.readFileSync('/tmp/fish-candidate/report.json'));
 assert.equal(crypto.createHash('sha256').update(original).digest('hex'),report.sha256);
 const anchor='natureSnapshot:';
 assert.equal(original.split(anchor).length,2);
 const source=original.replace(anchor,"natureTestFrame:(time,w)=>{natureDraw(w,graphicsMode(),time,true);return natureStats},natureTestMask:()=>({w:W,h:H,p:mc.getImageData(0,0,W,H).data}),"+anchor);
 fs.writeFileSync('/tmp/nature-candidate.html',source);
 const out='/tmp/living-nature';fs.mkdirSync(out,{recursive:true});
 const rows=[];
 for(const [engine,options] of [[chromium,{executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']}],[webkit,{headless:true}]]){
  const browser=await engine.launch(options),errors=[];
  try{
   const page=await browser.newPage({viewport:{width:393,height:852},hasTouch:true,isMobile:true,deviceScaleFactor:1});
   page.on('pageerror',e=>errors.push(e.message));
   await page.goto('file:///tmp/nature-candidate.html',{waitUntil:'load',timeout:90000});
   await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:20000});
   await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;s.graphics='auto';render();window.__fishingLabIsolated=true;});
   for(let i=0;i<20;i++){
    const r=await page.evaluate(async i=>{
     if(modal)closePanel();if(phase!=='idle')idle('');travel(i);s.minutes=720;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
     await new Promise(r=>setTimeout(r,300));
     const w={clear:1,cloud:0,rain:0,fog:0},cloud={clear:0,cloud:1,rain:0,fog:0},rain={clear:0,cloud:0,rain:1,fog:0},fog={clear:0,cloud:0,rain:0,fog:1};
     const start=WaterFX.debug().animationTime,mask=WaterFX.natureTestMask(),sites=WaterFX.natureSites();
     // Verify the new continuous deformation for both screen widths and all
     // locations; unlike independent tiles, one affine field has no internal seam.
     if(typeof WaterFX.foliageTransformAt==='function'){
      for(let tt=0;tt<=60;tt+=.25){
       const f=WaterFX.foliageTransformAt(tt,rain);
       if(f.length!==6||!f.every(Number.isFinite)||f[0]<1||f[3]!==1||f[1]!==0||f[5]!==0)throw Error('Invalid foliage affine transform '+i);
       for(const yy of [0,mask.h*.25,mask.h*.5,mask.h*.63,mask.h]){
        const left=f[2]*yy+f[4],right=f[0]*mask.w+left;
        if(left>1e-6||right<mask.w-1e-6)throw Error('Foliage texture uncovered an edge '+i);
       }
       const a=mask.h*.63-.01,b=mask.h*.63+.01;
       if(Math.abs(f[2]*(b-a))>.02)throw Error('Foliage split at transition '+i);
      }
     }
     const wet=(x,y)=>mask.p[(Math.floor(y*mask.h)*mask.w+Math.floor(x*mask.w))*4+3]>=245;
     for(const p of sites)for(const [dx,dy] of [[0,0],[-1,0],[1,0],[0,-1],[0,1]])if(!wet(p.x+dx*p.r,p.y+dy*p.ry))throw Error('Wildlife outside water '+i);
     const state=JSON.stringify(s),water=$('waterFx'),c=water.getContext('2d'),before=c.getImageData(0,0,water.width,water.height).data;
     let plantOpaque=0,plantPartial=0;
     if(typeof WaterFX.foliageSharpness==='function'){
      const f=$('foliageFx'),snap=WaterFX.foliageSharpness();
      if(f.nextElementSibling!==water||getComputedStyle(f).opacity!=='1'||getComputedStyle(f).pointerEvents!=='none')throw Error('Foliage must replace photo independently of water '+i);
      if(snap.width<mask.w||snap.height<mask.h)throw Error('Foliage source undersampled '+i);
      for(let p=3;p<snap.pixels.length;p+=4){const a=snap.pixels[p];if(a>=250)plantOpaque++;else if(a>0)plantPartial++}
      if(plantOpaque+plantPartial>200&&plantOpaque===0)throw Error('Foliage is only a translucent ghost '+i);
     }
     let splash=0,bubble=0,storm=0,sky=0,fogLevel=0,cloudLevel=0,rendered=0;
     for(let j=0;j<200;j++){
      const tt=start+j*.4;
      const plan=WaterFX.naturePlanAt(tt,w);if(plan.event?.kind==='splash')splash++;if(plan.event?.kind==='bubble')bubble++;
     }
     for(let j=0;j<12;j++){const stats=WaterFX.natureTestFrame(start+j*.25,cloud);sky=stats.skyPixels;cloudLevel=stats.cloudLevel}
     const pixels=WaterFX.natureSnapshot().pixels;for(let j=3;j<pixels.length;j+=4)if(pixels[j]>0)rendered++;
     for(let j=0;j<15;j++){const stats=WaterFX.natureTestFrame(start+4+j*.3,fog);fogLevel=stats.fogLevel}
     for(let j=0;j<100;j++){const tt=20+j*.1,stats=WaterFX.natureTestFrame(tt,rain);storm=Math.max(storm,stats.storm)}
     const after=c.getImageData(0,0,water.width,water.height).data;
     if(before.length!==after.length||before.some((v,j)=>v!==after[j]))throw Error('Decorative layer modified water pixels '+i);
     if(state!==JSON.stringify(s))throw Error('Decorative layer modified game state '+i);
     if(sites.length===0||splash+bubble===0||cloudLevel<.3||fogLevel<.3||storm<=0||storm>.34)throw Error('Nature coverage '+JSON.stringify({i,sites:sites.length,splash,bubble,cloudLevel,fogLevel,storm}));
     if(getComputedStyle($('natureFx')).pointerEvents!=='none')throw Error('Nature intercepts touch');
     return {i,sites:sites.length,splash,bubble,sky,rendered,storm,cloudLevel,fogLevel,plantOpaque,plantPartial};
    },i);
    rows.push({engine:engine.name(),...r});console.log('LIVING_NATURE',JSON.stringify(rows.at(-1)));
    await page.screenshot({path:out+'/'+engine.name()+'-'+i+'.jpg',type:'jpeg',quality:80});
   }
   assert.deepEqual(errors,[]);assert.ok(rows.filter(r=>r.engine===engine.name()).some(r=>r.sky>0&&r.rendered>0),'No visible sky effects');
  }finally{await browser.close()}
 }
 assert.equal(rows.length,40);
 fs.writeFileSync(out+'/report.json',JSON.stringify(rows,null,2));
 console.log('PASS living nature 20 locations x 2 browsers');
})().catch(e=>{console.error(e);process.exit(1)});
