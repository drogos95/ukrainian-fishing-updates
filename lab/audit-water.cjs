const {chromium}=require('/tmp/water-audit/node_modules/playwright');
const fs=require('node:fs'),assert=require('node:assert/strict'),crypto=require('node:crypto'),path=require('node:path');
const {execFileSync}=require('node:child_process');
(async()=>{
 const candidate=process.env.AUDIT_CANDIDATE==='1';
 const report=candidate?JSON.parse(fs.readFileSync('/tmp/fish-candidate/report.json','utf8')):null;
 const meta=candidate?{version:report.target,sha256:report.sha256}:JSON.parse(Buffer.from(JSON.parse(fs.readFileSync('update.json','utf8')).payload,'base64'));
 assert.match(meta.version,/^\d+\.\d+\.\d+$/);
 const raw=fs.readFileSync(candidate?'/tmp/fish-candidate/game.html':'game-'+meta.version+'.html');
 assert.equal(crypto.createHash('sha256').update(raw).digest('hex'),meta.sha256);
 const source=raw.toString('utf8'),anchor='leafSnapshot:';
 assert.equal(source.split(anchor).length,2,'WaterFX debug export anchor changed');
 const html=source.replace(anchor,"auditLocalTuning:"+(source.includes("Location-specific visual tuning r117")?1:0)+",auditVisualRevision:"+(source.includes("Full visual shoreline revision v1")?1:0)+",auditShallowVersion:"+(source.includes("Odessa shallow shoreline v1")?1:0)+",auditWaterMask:()=>({w:W,h:H,p:mc.getImageData(0,0,W,H).data}),"+anchor);
 const output='/tmp/water-audit-report';fs.mkdirSync(output,{recursive:true});
 fs.writeFileSync('/tmp/water-audit-game.html',html);
 const viewport=process.env.AUDIT_VIEWPORT==='small'?{width:360,height:640}:{width:393,height:852};
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const rows=[],errors=[];
 try{
  const page=await browser.newPage({viewport,hasTouch:true,isMobile:true,deviceScaleFactor:1});
  page.on('pageerror',e=>errors.push(e.message));
  await page.goto('file:///tmp/water-audit-game.html',{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:20000});
  await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;render()});
  assert.equal(await page.evaluate(()=>locs.length),20);
  for(const mode of ['auto','eco','high'])for(const minutes of [720,1137,120])for(let i=0;i<20;i++){
   const r=await page.evaluate(async({i,mode,minutes})=>{
    if(modal)closePanel();if(phase!=='idle')idle('');s.graphics=mode;travel(i);if(s.loc!==i)throw Error('Travel failed '+i);
    s.minutes=minutes;refreshScene();WaterFX.invalidate();await WaterFX.whenReady();
    const sleep=ms=>new Promise(r=>setTimeout(r,ms));await sleep(250);
    const c=$('waterFx'),ctx=c.getContext('2d');
    let mask=WaterFX.auditWaterMask(),w=c.width,h=c.height;
    const capture=()=>({w:c.width,h:c.height,p:ctx.getImageData(0,0,c.width,c.height).data,t:WaterFX.debug().animationTime});
    let frames=[capture()];for(let k=0;k<3;k++){await sleep(330);frames.push(capture())}
    if(mask.w!==w||mask.h!==h||frames.some(f=>f.w!==w||f.h!==h)){
     await sleep(300);mask=WaterFX.auditWaterMask();w=c.width;h=c.height;frames=[capture()];
     for(let k=0;k<3;k++){await sleep(330);frames.push(capture())}
    }
    if(mask.w!==w||mask.h!==h||frames.some(f=>f.w!==w||f.h!==h))throw Error('Unstable canvas '+i);
    if(i===18&&typeof WaterFX.auditWaterMask==='function'){
     const probes=[[.70,.34,true],[.50,.52,true],[.29,.55,true],[.30,.72,true],[.78,.92,true],[.43,.80,false],[.10,.66,false],[.15,.43,false],[.70,.20,false]];
     const isNew=WaterFX.auditShallowVersion===1;
     if(isNew)for(const [x,y,wet] of probes){const [sx,sy]=photoToScreen([x,y]);if(sx<.02||sx>.98||sy<.02||sy>.98)continue;const alpha=mask.p[(Math.floor(sy*h)*w+Math.floor(sx*w))*4+3];if(wet?alpha<200:alpha>0)throw Error('Shallow shoreline probe '+JSON.stringify({x,y,wet,alpha}));}
    }
    let shorelineProbeCount=0;
    if(WaterFX.auditVisualRevision===1){
     const checks={"0":[[0.5,0.52,true],[0.9,0.86,true],[0.55,0.2,false],[0.07,0.88,false]],"1":[[0.5,0.48,true],[0.78,0.77,true],[0.15,0.85,false],[0.8,0.21,false]],"2":[[0.65,0.55,true],[0.85,0.93,true],[0.2,0.85,false],[0.7,0.25,false]],"3":[[0.6,0.48,true],[0.85,0.78,true],[0.15,0.86,false],[0.6,0.23,false]],"4":[[0.65,0.45,true],[0.8,0.91,true],[0.13,0.88,false],[0.65,0.15,false]],"5":[[0.53,0.57,true],[0.69,0.85,true],[0.13,0.84,false],[0.5,0.19,false]],"6":[[0.5,0.39,true],[0.76,0.84,true],[0.08,0.88,false],[0.5,0.12,false]],"7":[[0.53,0.58,true],[0.72,0.9,true],[0.65,0.23,false]],"8":[[0.86,0.48,true],[0.65,0.87,true],[0.1,0.63,false],[0.75,0.21,false]],"9":[[0.52,0.4,true],[0.5,0.94,true],[0.7,0.15,false]],"10":[[0.52,0.45,true],[0.5,0.94,true],[0.7,0.16,false]],"11":[[0.7,0.53,true],[0.76,0.82,true],[0.1,0.83,false],[0.65,0.24,false]],"12":[[0.52,0.52,true],[0.5,0.94,true],[0.7,0.22,false]],"13":[[0.49,0.62,true],[0.8,0.85,true],[0.1,0.84,false],[0.6,0.25,false]],"14":[[0.52,0.58,true],[0.5,0.93,true],[0.7,0.25,false]],"15":[[0.52,0.53,true],[0.75,0.9,true],[0.1,0.85,false],[0.6,0.24,false]],"16":[[0.52,0.52,true],[0.75,0.9,true],[0.12,0.88,false],[0.7,0.22,false]],"17":[[0.53,0.52,true],[0.86,0.85,true],[0.2,0.82,false],[0.6,0.19,false]],"19":[[0.52,0.48,true],[0.5,0.94,true],[0.7,0.15,false]]};
     for(const [x,y,wet] of checks[i]||[]){const [sx,sy]=photoToScreen([x,y]);if(sx<.02||sx>.98||sy<.02||sy>.98)continue;const alpha=mask.p[(Math.floor(sy*h)*w+Math.floor(sx*w))*4+3];if(wet?alpha<200:alpha>0)throw Error('Visual shoreline probe '+JSON.stringify({i,x,y,wet,alpha}));shorelineProbeCount++;}
    }
    if(i===3&&WaterFX.auditVisualRevision===1&&WaterFX.auditLocalTuning===1){for(const pt of [[.50,.675],[.39,.81]]){const [sx,sy]=photoToScreen(pt);if(sx>.02&&sx<.98&&sy>.02&&sy<.98){const alpha=mask.p[(Math.floor(sy*h)*w+Math.floor(sx*w))*4+3];if(alpha!==0)throw Error('Prut rock still animated '+JSON.stringify({pt,alpha}));}}}
    const nx=12,ny=16,tiles=Array.from({length:nx*ny},()=>({wet:0,rendered:0,moved:0,delta:0}));
    let wet=0,rendered=0,moved=0,delta=0;
    const overlay=document.createElement('canvas');overlay.width=w;overlay.height=h;const oc=overlay.getContext('2d'),im=oc.createImageData(w,h);
    for(let y=0;y<h;y++)for(let x=0;x<w;x++){
     const p=(y*w+x)*4;if(mask.p[p+3]<200)continue;
     const tile=tiles[Math.floor(y*ny/h)*nx+Math.floor(x*nx/w)];wet++;tile.wet++;
     const drawn=frames.every(f=>f.p[p+3]>=200);if(drawn){rendered++;tile.rendered++}
     let d=0;for(let j=1;j<frames.length;j++){let v=0;for(let q=0;q<3;q++)v+=Math.abs(frames[j].p[p+q]-frames[j-1].p[p+q]);d=Math.max(d,v/3)}
     if(drawn){delta+=d;tile.delta+=d;if(d>=3){moved++;tile.moved++}}
     im.data[p]=drawn&&d>=3?0:255;im.data[p+1]=drawn&&d>=3?220:45;im.data[p+2]=drawn?30:180;im.data[p+3]=130;
    }
    oc.putImageData(im,0,0);
    const active=tiles.map((v,k)=>({...v,x:k%nx,y:Math.floor(k/nx),share:v.wet?v.moved/v.wet:0})).filter(v=>v.wet>=Math.max(20,w*h/(nx*ny)*.08));
    const debug=WaterFX.debug();
    return {shorelineProbeCount,i,name:locs[i].name||locs[i].n||String(i),mode,minutes,w,h,wet,rendered,moved,share:wet?moved/wet:0,meanDelta:rendered?delta/rendered:0,maskCoverage:wet/(w*h),dt:frames.at(-1).t-frames[0].t,quality:debug.qualityFactor,weakTiles:active.filter(v=>v.share<.02),activeTiles:active.length,overlay:mode==='auto'&&minutes===720?overlay.toDataURL('image/png'):null};
   },{i,mode,minutes});
   const overlay=r.overlay;delete r.overlay;rows.push(r);
   console.log('WATER_ONLY',JSON.stringify({...r,weakTiles:r.weakTiles.length}));
   if(overlay){const stem='loc-'+String(i).padStart(2,'0');fs.writeFileSync(path.join(output,stem+'-mask-motion.png'),Buffer.from(overlay.split(',')[1],'base64'));await page.screenshot({path:path.join(output,stem+'-scene.jpg'),type:'jpeg',quality:85});}
  }
 }finally{await browser.close();fs.writeFileSync(path.join(output,'report.json'),JSON.stringify({version:meta.version,sha256:meta.sha256,viewport,rows,errors},null,2))}
 assert.equal(rows.length,180);assert.deepEqual(errors,[]);
 if(source.includes('Full visual shoreline revision v1')){for(let i=0;i<20;i++){if(i===18)continue;assert.ok(rows.some(r=>r.i===i&&r.shorelineProbeCount>=2),'Missing visible shoreline probes '+i)}console.log('VISUAL_SHORELINE_PROBES',rows.reduce((n,r)=>n+r.shorelineProbeCount,0));}
 if(candidate&&source.includes('Calm water micro-ripples v1')){
  const weak=rows.filter(r=>r.dt<.1||!r.wet||r.rendered<r.wet*.9||([0,1,5,6,7,8,9,10].includes(r.i)?(r.share<.06||r.weakTiles.length>r.activeTiles*.55):r.share<.12));
  console.log('CANDIDATE_WATER_GATE',JSON.stringify({weak:weak.map(r=>({i:r.i,mode:r.mode,minutes:r.minutes,share:r.share,weakTiles:r.weakTiles.length,activeTiles:r.activeTiles}))}));
  assert.equal(weak.length,0,'Water motion coverage regression');
 }
 console.log('WATER_ONLY_SUMMARY',JSON.stringify({scenarios:rows.length,weak:rows.filter(r=>r.share<.02||r.dt<.1||r.rendered<r.wet*.9).map(r=>({i:r.i,name:r.name,mode:r.mode,minutes:r.minutes,share:r.share,dt:r.dt})),minimumShare:Math.min(...rows.map(r=>r.share))}));
})().catch(e=>{console.error(e);process.exit(1)});
