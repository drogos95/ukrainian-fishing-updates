const {chromium}=require('playwright');
const assert=require('node:assert/strict'),fs=require('node:fs');
const {execFileSync}=require('node:child_process'),{pathToFileURL}=require('node:url');
(async()=>{
 const html=fs.readFileSync('/tmp/game.html','utf8');
 assert.ok(html.includes('function createTackleRenderer('),'3D tackle renderer missing');
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage','--enable-webgl','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
 const page=await browser.newPage({viewport:{width:393,height:852},hasTouch:true,isMobile:true,deviceScaleFactor:1});
 const errors=[];page.on('pageerror',e=>errors.push(e.message));
 try{
  await page.addInitScript(()=>{window.__fishingLabIsolated=true});
  await page.goto(pathToFileURL('/tmp/game.html').href,{waitUntil:'load',timeout:90000});await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
  await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();s.xp=xpThreshold(100);s.money=10000000;for(const k of Object.keys(gear)){s.owned[k]=gear[k].map((_,i)=>i);s.items[k]=0;s.wear[k]=100;s.condition[k]={}}s.spinOwned=spinRods.map((_,i)=>i);s.spinWear=spinRods.map(()=>100);s.feederOwned=feederRods.map((_,i)=>i);s.feederWear=feederRods.map(()=>100);s.basketOwned=baskets.map((_,i)=>i);s.spinKit={reel:0,line:0};s.feederKit={reel:0,line:0,hook:0};s.bait=Object.fromEntries(baits.map(([n])=>[n,100]));s.groundbait=feeds.map(()=>1000);s.lureStock=spinLures.map(()=>100);s.feederMode=s.spinMode=false;render()});
  const checks=[],allPairs=[],responsive=[];const unifiedRods=html.includes("['Flagman Start','5c5b48',2.45,.012,1]"),compactStarter=html.includes("['Бамбукова 3 м','b28742',2.05,.012,0]"),reframe=html.includes('starterView=mode'),refined=html.includes('proportionAudit'),reelVisualScale=html.includes('REEL_VISUAL_SCALE=1.20')?1.2:1,starterRatio=html.includes("['Стартова 1000','424b50','718451',.432]");
  for(const m of ['float','spin','feeder']){
    const n=m==='feeder'?4:6;
    for(let i=0;i<n;i++){
      const r=await page.evaluate(({m,i})=>{s.feederMode=m==='feeder';s.spinMode=m==='spin';s.items.rod=m==='float'?i:0;s.spinRod=m==='spin'?i:0;s.feederRod=m==='feeder'?i:0;const e=i%6;s.items.reel=e;s.spinKit.reel=e;s.feederKit.reel=e;lastRigLayoutKey='';drawRig();return Tackle3D.debug()},{m,i});
      assert.ok(r.backend!=='legacy'&&!r.failed,JSON.stringify(r));assert.equal(r.mode,m);assert.equal(r.rod,i);assert.equal(r.reel,i%6);assert.equal(r.route.points.length,m==='float'?8:m==='spin'?9:11);assert.ok(r.route.points.every(p=>p.every(Number.isFinite)));if(html.includes('TACKLE_SCALE=1.30')){
        assert.ok(Math.abs(r.projectionScale-1.30)<.000001,'Uniform scale '+JSON.stringify(r));
        if(html.includes('TACKLE_RIGHT_SHIFT=.05')){assert.ok(Math.abs(r.rightShiftPx-Math.min(24,r.view[0]*.05))<1e-8,'Responsive right shift');assert.ok(r.route.tip[0]>=0&&r.route.tip[0]<=r.view[0],'Visible tip');}
        assert.ok(r.stemExtensionMm>=(refined?8:30),'Stem extension');
        assert.ok(r.clearanceMm>=15,'Full rotor/handle sweep clearance against widest rod '+JSON.stringify(r));
        assert.equal(r.guideAudit.length,r.route.points.length-1);
        if(html.includes('radius:R,inner,contact')){
          const radii=r.guideAudit.map(g=>g.radius);
          const expected=(m==='float'?.015+i*.0012:m==='spin'?(refined?.010+i*.0018:.014+i*.0014):.017+i*.0015)+.0045;
          assert.ok(Math.abs(radii[0]-expected)<1e-9 && Math.abs(radii.at(-1)-.0045)<1e-9 && radii.every((v,j)=>v>0&&(!j||v<radii[j-1])),'Model-specific compact tapered guides '+JSON.stringify({m,i,radii}));
          assert.ok(await page.evaluate(()=>{const a=getComputedStyle($('tackleGuidePath')),b=getComputedStyle($('thread'));return ['stroke','strokeWidth','opacity','strokeLinecap','strokeLinejoin','vectorEffect'].every(k=>a[k]===b[k])&&parseFloat(a.strokeWidth)===.44&&parseFloat(a.opacity)===.61}),'Identical line appearance along the rod and in the water');
        }
        for(const guide of r.guideAudit){
          assert.ok(guide.down<0&&guide.contact>0&&Math.abs(guide.inner-guide.contact-.0004)<1e-8,'Line on bottom inner liner '+JSON.stringify(guide));
        }
        assert.ok(await page.evaluate(()=>{const a=$('tackleGuideLayer'),b=$('tackle3dCanvas'),c=$('line'),p=$('tackleGuidePath');return !!a&&!!b&&((a.nextElementSibling===b&&b.nextElementSibling===c)||(typeof naturalGuideActive==='function'&&naturalGuideActive()&&b.nextElementSibling===a&&a.nextElementSibling===c))&&p.getAttribute('d').includes('L')&&!$('thread').getAttribute('d').includes('L')&&parseFloat(getComputedStyle(p).strokeWidth)<.65&&parseFloat(getComputedStyle(p).opacity)<.85}),'Layer order, thin guide line, separate water line');
      }
      if(html.includes('radius:R,inner,contact')){const dir='/tmp/r223-tackle-audit/guide-models';fs.mkdirSync(dir,{recursive:true});await page.screenshot({path:dir+'/'+m+'-'+i+'.png'});}
      checks.push({m,i,guideRadii:r.guideAudit.map(g=>g.radius),backend:r.backend,triangles:r.triangles,clearanceMm:r.clearanceMm,stemExtensionMm:r.stemExtensionMm,scale:r.projectionScale});
    }
  }
  if(refined){
    const inspect=async(m,i,e)=>page.evaluate(({m,i,e})=>{s.feederMode=m==='feeder';s.spinMode=m==='spin';s.items.rod=m==='float'?i:0;s.spinRod=m==='spin'?i:0;s.feederRod=m==='feeder'?i:0;s.items.reel=e;s.spinKit.reel=e;s.feederKit.reel=e;lastRigLayoutKey='';drawRig();return Tackle3D.debug()},{m,i,e});
    for(const m of ['float','spin','feeder'])for(let i=0;i<(m==='feeder'?4:6);i++)for(let e=0;e<6;e++){
      const r=await inspect(m,i,e),p=r.proportionAudit;
      assert.ok(!r.failed&&r.backend!=='legacy'&&r.rod===i&&r.reel===e&&r.mode===m);
      assert.ok(p.gripDiameterMm>=24&&p.gripDiameterMm<=35,JSON.stringify(p));
      assert.ok(Math.abs(p.spoolDiameterMm-[starterRatio?39.744:39.56,44.16,48.76,53.36,62.56,78.2][e]*reelVisualScale)<.001,JSON.stringify(p));
      assert.ok(r.clearanceMm>=15&&r.route.points.every(v=>v.every(Number.isFinite)),JSON.stringify(r));
      assert.ok(p.tipDiameterMm<=(m==='feeder'?1.6:2.4)+1e-8);
      if(reframe){const a=r.perspectiveAudit;assert.equal(a.active,m==='float'&&i===0);assert.ok(a.anchorError<.00001,JSON.stringify(a));if(a.active){assert.ok(a.reelWidthGain>1.04&&a.reelHeightGain>1.08,JSON.stringify(a));}else assert.ok(Math.abs(a.reelWidthGain-1)<1e-9&&Math.abs(a.reelHeightGain-1)<1e-9);}
      if(compactStarter){const lengths=unifiedRods?{float:[2050,2450,2580,2780,2850,2920],spin:[2050,2200,2400,2550,2700,2900],feeder:[2500,2950,3150,3350]}:{float:[2050,3100,3300,3600,3700,3800],spin:[2050,2200,2400,2550,2700,2900],feeder:[2700,3600,3900,4200]};assert.ok(Math.abs(p.rodLengthMm-lengths[m][i])<1e-6);assert.equal(r.perspectiveAudit.pitch,34.02);if(m==='float'&&i===0)assert.ok(Math.abs(p.gripDiameterMm-28.08)<1e-6);}
      allPairs.push({m,i,e,...p,clearanceMm:r.clearanceMm,perspective:r.perspectiveAudit});
      if(m==='spin'&&i===2){const dir='/tmp/r223-tackle-audit/reel-models';fs.mkdirSync(dir,{recursive:true});await page.screenshot({path:dir+'/reel-'+e+'.png'});}
    }
    assert.equal(allPairs.length,96);
    if(unifiedRods){
      const ref=allPairs.find(v=>v.m==='float'&&v.i===0&&v.e===0);
      for(const r of allPairs){
        for(const k of ['reelWidthPx','reelHeightPx']){
          const relative=r.perspective[k]/ref.perspective[k];
          const expected=(r.spoolDiameterMm/ref.spoolDiameterMm)*(ref.rodLengthMm/r.rodLengthMm);
          assert.ok(Number.isFinite(relative)&&relative/expected>.75&&relative/expected<1.25,JSON.stringify({m:r.m,i:r.i,e:r.e,k,relative,expected}));
        }
      }
      const suggested={float:[0,1,2,3,4,5],spin:[0,1,2,3,4,5],feeder:[1,2,4,5]};
      const standard=allPairs.filter(r=>suggested[r.m][r.i]===r.e).map(r=>({m:r.m,i:r.i,e:r.e,widthRatio:r.perspective.reelWidthPx/ref.perspective.reelWidthPx,heightRatio:r.perspective.reelHeightPx/ref.perspective.reelHeightPx}));
      assert.equal(standard.length,16);assert.ok(standard.every(r=>r.widthRatio>.65&&r.widthRatio<1.7&&r.heightRatio>.65&&r.heightRatio<1.7),JSON.stringify(standard));
      console.log('UNIFIED_ROD_VISUAL_PROPORTIONS',JSON.stringify(standard));
    }
    if(compactStarter){for(let e=0;e<6;e++){const f=allPairs.find(v=>v.m==='float'&&v.i===0&&v.e===e),s=allPairs.find(v=>v.m==='spin'&&v.i===0&&v.e===e);assert.equal(f.rodLengthMm,s.rodLengthMm);assert.equal(f.spoolDiameterMm,s.spoolDiameterMm);for(const k of ['reelWidthPx','reelHeightPx']){const ratio=f.perspective[k]/s.perspective[k];assert.ok(ratio>.85&&ratio<1.15,JSON.stringify({e,k,ratio}));}}}
    if(starterRatio){for(const a of allPairs.filter(v=>v.e===0)){const next=allPairs.find(v=>v.m===a.m&&v.i===a.i&&v.e===1);assert.ok(next&&Math.abs(a.spoolDiameterMm/next.spoolDiameterMm-.9)<1e-9,'Starter is 90% of next reel on same rod');}}
    for(const v of [{width:320,height:568},{width:360,height:640},{width:430,height:932}]){
      await page.setViewportSize(v);
      for(const m of ['float','spin','feeder'])for(const [i,e] of [[0,0],[m==='feeder'?3:5,5]]){
        const r=await inspect(m,i,e);assert.ok(!r.failed&&r.route.tip[0]>=0&&r.route.tip[0]<=v.width&&r.route.tip[1]>=0&&r.route.tip[1]<=v.height,JSON.stringify({v,m,i,e,r}));
        if(reframe)assert.ok(r.perspectiveAudit.anchorError<.00001);responsive.push({v,m,i,e,tip:r.route.tip,perspective:r.perspectiveAudit});
      }
    }
    await page.setViewportSize({width:393,height:852});
  }
  // The starter is selectable in all three modes. Geometry is uploaded once,
  // then rotor, crank and spool are moved by matrices while the line tracks.
  const timing=[];
  for(const software of [false,true]){
    await page.evaluate(software=>{s.feederMode=s.spinMode=false;s.items.rod=0;s.items.reel=3;phase='idle';hold=false;Tackle3D.testBackend(software);render()},software);
    const before=await page.evaluate(()=>Tackle3D.debug());
    assert.ok(!before.failed&&before.backend!=='legacy');
    if(software)assert.equal(before.backend,'software');
    if(html.includes('TACKLE_RIGHT_SHIFT=.05')){const stationary=await page.evaluate(()=>{const g=rigGeometry,clock=performance.now.bind(performance),fixed=clock();Object.defineProperty(performance,'now',{configurable:true,value:()=>fixed});try{rodLinePath(g,fixed);const a=Tackle3D.debug();for(let i=0;i<8;i++)rodLinePath(g,fixed);const b=Tackle3D.debug();return {a,b}}finally{delete performance.now}});assert.equal(stationary.a.drawCount,stationary.b.drawCount,'No idle redraw');assert.deepEqual(stationary.a.route,stationary.b.route,'Cached route stable');}
    if(html.includes('function syncLegacyBend(g)')){
      const hidden=await page.evaluate(()=>{const g=rigGeometry,p=g.segments.at(-1),old=g.bend;syncLegacyBend(g);const initial=p.getAttribute('transform');g.bend=old+12;rodLinePath(g);const during=p.getAttribute('transform');syncLegacyBend(g);const fallback=p.getAttribute('transform');g.bend=old;syncLegacyBend(g);rodLinePath(g);return {initial,during,fallback}});
      assert.equal(hidden.initial,hidden.during,'Hidden legacy mesh is not updated during 3D rendering');assert.notEqual(hidden.during,hidden.fallback,'Fallback can synchronize its bend');
    }
    const result=await page.evaluate(async()=>{
      const frames=[],old=Tackle3D.debug(),g=rigGeometry;let now=performance.now(),prev=now;
      const first=old.route.points[0];
      for(let i=0;i<24;i++){
        await new Promise(requestAnimationFrame);
        now=performance.now();frames.push(now-prev);prev=now;
        Tackle3D.wind(.025,520);g.bend=Math.sin(i/5)*12;rodLinePath(g);
      }
      const after=Tackle3D.debug();g.bend=0;rodLinePath(g);
      const sorted=frames.slice().sort((a,b)=>a-b);
      return {before:old,after,first,final:after.route.points[0],median:sorted[Math.floor(sorted.length/2)],p95:sorted[Math.floor(sorted.length*.95)],max:sorted.at(-1)};
    });
    assert.equal(result.after.buildCount,result.before.buildCount,'No mesh rebuild while flexing and winding');
    assert.equal(result.after.uploadCount,result.before.uploadCount,'No GPU buffer upload during winding');
    assert.notDeepEqual(result.first,result.final,'Line roller moves');
    if(html.includes('Reel roller contact v11')){
      const leadCheck=await page.evaluate(()=>{
        const report=[];
        for(const mode of ['float','spin','feeder'])for(let e=0;e<6;e++){
          if(modal)closePanel();phase='idle';s.spinMode=mode==='spin';s.feederMode=mode==='feeder';
          s.items.reel=e;s.spinKit.reel=e;s.feederKit.reel=e;lastRigLayoutKey='';drawRig();
          const frames=[];
          for(let j=0;j<4;j++){
            if(j)Tackle3D.wind(.05,520);
            lastRigLayoutKey='';drawRig();
            const r=Tackle3D.debug().route,l=r.reelLead,el=$('tackleReelLead');
            if(!l)throw Error('Missing roller geometry '+mode+' '+e);
            const coords=(el?.getAttribute('d')||'').match(/[-+]?(?:\d*\.\d+|\d+)/g)?.map(Number)||[];
            frames.push({theta:l.theta,spool:l.spool,roller:l.roller,contact:Math.hypot(l.roller[0]-r.points[0][0],l.roller[1]-r.points[0][1]),model:Math.hypot(l.roller[0]-r.rollerPhase.point[0],l.roller[1]-r.rollerPhase.point[1]),drawn:coords.length===4&&coords.every((v,i)=>Math.abs(v-[...l.spool,...l.roller][i])<.001),overlayAbsent:!el,guideStart:(($('tackleGuidePath')?.getAttribute('d')||'').match(/[-+]?(?:\d*\.\d+|\d+)/g)||[]).slice(0,2).map(Number),span:Math.hypot(l.spool[0]-l.roller[0],l.spool[1]-l.roller[1])});
          }
          report.push({mode,e,frames});
        }
        s.spinMode=s.feederMode=false;phase='idle';lastRigLayoutKey='';drawRig();return report;
      });
      assert.equal(leadCheck.length,18);
      const noOverlay=html.includes('Reel overlay cleanup v12');
      for(const row of leadCheck)assert.ok(row.frames.every(f=>f.contact<.001&&f.model<.001&&(noOverlay?f.overlayAbsent&&f.guideStart.length===2&&Math.hypot(f.guideStart[0]-f.roller[0],f.guideStart[1]-f.roller[1])<.02:f.drawn)&&Number.isFinite(f.span)&&f.span>.01),JSON.stringify(row));
      if(noOverlay)console.log('PASS reel overlay absent; main guide starts at roller in 72 samples');
      if(html.includes('Reel line occlusion v13')){
        const frames=await page.evaluate(()=>{
          const report=[];
          for(const mode of ['float','spin','feeder'])for(let e=0;e<6;e++){
            if(modal)closePanel();phase='idle';s.spinMode=mode==='spin';s.feederMode=mode==='feeder';
            s.items.reel=e;s.spinKit.reel=e;s.feederKit.reel=e;
            phase=mode==='spin'?'spin':'wait';hold=true;castAt=performance.now();biteAt=castAt+45000;x=.34;y=.64;lastRigLayoutKey='';drawRig();
            for(let j=0;j<12;j++){
              Tackle3D.wind(.05,600);updateFloatRig(performance.now());
              const r=Tackle3D.debug().route,front=$('tackleUnifiedPath'),rear=$('tackleRearSpan'),layer=$('tackleRearLayer'),canvas=$('tackle3dCanvas');
               if(j===0&&e===0&&mode==='float')console.log('REAR_SOURCE',Tackle3D.syncLine.toString(),rodLinePath.toString());
              const a=r.points[0],b=r.points[1],length=Math.hypot(b[0]-a[0],b[1]-a[1]),d=rear.getAttribute('d'),nums=d.match(/[-+]?(?:\d*\.\d+|\d+)/g).map(Number);
               const spool=r.reelLead?.spool;const expected=nums.length===6&&spool?[...spool,...a,...b]:[...a,...b];
              const style=getComputedStyle(front),dash=style.strokeDasharray.split(/[, ]+/).map(parseFloat);
              report.push({mode,e,j,active:$('app').classList.contains('tackleUnifiedActive'),order:layer.nextElementSibling===canvas&&canvas.nextElementSibling===$('tackleGuideLayer'),sameZ:getComputedStyle(layer).zIndex===getComputedStyle(canvas).zIndex,behind:rear.parentNode===layer,visible:getComputedStyle(rear).visibility==='visible',offset:parseFloat(style.strokeDashoffset),dash, length,points:nums.length===6&&!!spool&&nums.every((v,i)=>Math.abs(v-expected[i])<.001),pointError:nums.length===expected.length?Math.max(...nums.map((v,i)=>Math.abs(v-expected[i]))):null,actualPoints:nums,expectedPoints:expected,rearPath:d,end:front.getAttribute('d').endsWith($('thread').getAttribute('d').slice($('thread').getAttribute('d').indexOf('C')))});
            }
          }
          phase='idle';hold=false;s.spinMode=s.feederMode=false;lastRigLayoutKey='';drawRig();
          return {report,idleHidden:getComputedStyle($('tackleRearSpan')).visibility==='hidden'};
        });
        assert.equal(frames.report.length,216);
        console.log('REAR_SPAN_DIAGNOSTIC',JSON.stringify({idleHidden:frames.idleHidden,maxError:Math.max(...frames.report.map(f=>f.pointError??Infinity)),bad:frames.report.filter(f=>!f.points).slice(0,8)}));
        assert.ok(frames.idleHidden&&frames.report.every(f=>f.active&&f.order&&f.sameZ&&f.behind&&f.visible&&f.points&&f.end&&Math.abs(f.offset+f.length)<.003&&f.dash.length===2&&f.dash[0]===100000&&Math.abs(f.dash[1]-f.length)<.003),JSON.stringify(frames.report.filter(f=>!f.active||!f.order||!f.points||!f.end||Math.abs(f.offset+f.length)>=.003).slice(0,3)));
        console.log('PASS reel occlusion in 216 rotating poses; spool, roller and first guide behind canvas, foreground starts at first guide');
      }
      console.log('REEL_ROLLER_CONTACT',JSON.stringify(leadCheck));
    }

    assert.notEqual(result.after.theta,result.before.theta,'Rotor advances');
    if(html.includes('Runtime revision v2')){
      const a=result.before.runtimeRevision,b=result.after.runtimeRevision;
      assert.ok(b.motionHits>a.motionHits,'Rendered rotor matrices reused');
      assert.equal(b.guideProjectionBuilds,a.guideProjectionBuilds,'Static guide projection reused while flexing');
      assert.ok(b.guideProjectionHits>a.guideProjectionHits,'Guide projection cache used');
      console.log('RUNTIME_REVISION_COUNTERS',JSON.stringify({backend:before.backend,before:a,after:b}));
    }
    if(html.includes('TACKLE_SCALE=1.30')){
      assert.ok(result.after.clearanceMm>=15);
      assert.ok(await page.evaluate(()=>{const p=$('tackleGuidePath'),r=Tackle3D.debug().route;return p.getAttribute('d').endsWith(r.tip.map(x=>x.toFixed(2)).join(' '))}),'Guide path tracks animated roller and flex');
    }
    timing.push({backend:before.backend,median:result.median,p95:result.p95,max:result.max,drawCount:result.after.drawCount-result.before.drawCount});
  }
  const sectionFailures=[];
  try{await page.evaluate(()=>{if(modal)closePanel();if(phase!=='idle')idle('');hold=false;s.feederMode=s.spinMode=false;lastRigLayoutKey='';drawRig()});
  if(html.includes('Feeder flight visuals v1')){
    const dir='/tmp/r223-tackle-audit/feeder-models';fs.mkdirSync(dir,{recursive:true});
    const results=[];
    for(let i=0;i<5;i++){
      const v=await page.evaluate(i=>{
        if(modal)closePanel();if(phase!=='idle')idle('');
        s.spinMode=false;s.feederMode=true;s.basket=i;s.feederRod=feederRods.findIndex((_,j)=>basketFits(i,j));s.feedMix=0;
        const pt=(()=>{for(let yy=.86;yy>.10;yy-=.03)for(let xx=.15;xx<.86;xx+=.045)if(waterAt(xx,yy)&&castDistance(xx,yy)<=14+feederRods[s.feederRod][2]*.38)return [xx,yy]})();
        if(!pt)throw Error('No feeder cast point '+i);
        const bait=baits.find(([n])=>{s.selected=n;return currentBaitPool().length>0});s.selected=bait[0];render();
        const rect=$('scene').getBoundingClientRect();$('scene').dispatchEvent(new PointerEvent('pointerdown',{clientX:rect.left+pt[0]*rect.width,clientY:rect.top+pt[1]*rect.height,isPrimary:true,pointerId:1,bubbles:true,cancelable:true}));
        if(phase!=='wait'||!feederCastAnim)throw Error('No feeder flight '+i+' '+notice);
        const end=feederCastAnim.end,mid=(feederCastAnim.start+end)/2;updateFloatRig(mid);
        const f=$('floatRig'),model=f.querySelector('.feederFlightModel'),b=model.getBBox(),matrix=f.transform.baseVal.consolidate().matrix,nums=$('thread').getAttribute('d').match(/[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:e[-+]?\d+)?/ig).map(Number),tip=nums.slice(-2);
        const transform=f.getAttribute('transform'),shape=model.innerHTML,first=model.firstElementChild;
        const href=first.getAttribute('href'),texture=href?.startsWith('#')?document.getElementById(href.slice(1))?.querySelector('image')?.getAttribute('href'):href;
         const rotation=f.querySelector('.v7terminal')?.getAttribute('transform')||transform;
         const error=Math.hypot(matrix.e-tip[0],matrix.f-tip[1]),eye=typeof terminalModel==='function'?model.dataset.anchor==='0 0'&&texture===(typeof terminalTextureURL==='function'?terminalTextureURL('basket',i):basketArt(i))&&Number(first.getAttribute('y'))<0:first.getAttribute('cx')==='0'&&first.getAttribute('cy')==='0';
        updateFloatRig(mid+1);const stable=f.querySelector('.feederFlightModel')===model;
        return {i,shape,transform,rotation,width:b.width,height:b.height,error,eye,stable,end};
      },i);
      assert.ok(v.eye&&v.stable&&v.error<.02&&v.width>8&&v.height>10&&v.rotation.includes('rotate('),JSON.stringify(v));
      results.push(v);await page.screenshot({path:dir+'/feeder-'+i+'.png'});
      // Observe the complete actual cast; the legacy animation timer is not the V7 solver clock.
       const submerged=await page.evaluate(async()=>{
         const start=performance.now(),samples=[];
         const hidden=()=>{
           const rig=$('floatRig'),model=rig.querySelector('.feederFlightModel');
           if(!model)return true;
           for(let e=model;e;e=e.parentElement){
             const cs=getComputedStyle(e);
             if(cs.display==='none'||cs.visibility==='hidden'||Number(cs.opacity)===0)return true;
             if(e===rig)break;
           }
           return false;
         };
         while(performance.now()-start<9000){
           await new Promise(r=>setTimeout(r,100));
           const rig=$('floatRig'),h=hidden();
           samples.push({t:Math.round(performance.now()-start),phase,hidden:h,transform:rig.getAttribute('transform')});
           if(h)return {ok:true,samples:samples.slice(-4)};
         }
         return {ok:false,samples:samples.slice(-8),rig:$('floatRig').outerHTML.slice(0,1200)};
       });
       assert.ok(submerged.ok,'Feeder remains visible after full real-time cast '+JSON.stringify(submerged));
    }
    assert.equal(new Set(results.map(v=>v.shape)).size,5);
    await page.evaluate(()=>{if(phase!=='idle')idle('');s.feederMode=s.spinMode=false;lastRigLayoutKey='';drawRig()});
    console.log('FEEDER_FLIGHT_VISUALS',JSON.stringify(results.map(({shape,...v})=>v)));
  }
 }catch(e){sectionFailures.push({section:"if(html.includes('Feeder flight visuals v1')){",error:String(e)});console.error('SECTION_FAILURE',JSON.stringify(sectionFailures.at(-1)));}
  try{await page.evaluate(()=>{if(modal)closePanel();if(phase!=='idle')idle('');hold=false;s.feederMode=s.spinMode=false;lastRigLayoutKey='';drawRig()});
  if(await page.evaluate(()=>typeof terminalModel==='function')){
   const terminal=await page.evaluate(async()=>{
    const rows=[];
    for(const [k,n] of [['float',7],['basket',5],['lure',8],['line',6],['hook',6]])for(let i=0;i<n;i++){
     const m=terminalModel(k,i),im=new Image();im.src=m.src;await im.decode();
     if(im.naturalWidth!==m.w||im.naturalHeight!==m.h)throw Error('Sprite size mismatch '+k+i);
     const shop=k==='basket'?basketArt(i):k==='lure'?lureArt(i):gearDisplayArt(k,i);
     const model=k==='float'?floatArt(i):k==='basket'?feederFlightArt(i):k==='lure'?lureShape(i):null;
     if((k==='basket'||k==='lure')?shop!==m.src:!shop.includes(menuImage(m.src)))throw Error('Canonical shop mismatch '+k+i);
     if(model){const root=document.createElementNS('http://www.w3.org/2000/svg','svg');root.innerHTML=model;const sprite=root.querySelector('[data-terminal]');const href=sprite?.getAttribute('href');const resolved=href?.startsWith('#')?document.getElementById(href.slice(1))?.querySelector('image')?.getAttribute('href'):href;const canonical=typeof terminalTextureURL==='function'?terminalTextureURL(k,i):m.src;if(resolved!==canonical&&!model.includes(canonical))throw Error('Canonical scene mismatch '+k+i);}
     if(typeof terminalTextureURL==='function'){const a=new Image();a.src=terminalTextureURL(k,i);await a.decode();if(a.naturalWidth!==m.w||a.naturalHeight!==m.h)throw Error('Shared texture decode '+k+i);}
     rows.push({k,i,w:m.w,h:m.h});
    }
    return rows;
   });
   assert.equal(terminal.length,32);console.log('CANONICAL_TERMINAL_MODELS',JSON.stringify(terminal));
  }
 }catch(e){sectionFailures.push({section:"if(await page.evaluate(()=>typeof terminalModel==='function')){",error:String(e)});console.error('SECTION_FAILURE',JSON.stringify(sectionFailures.at(-1)));}
  try{await page.evaluate(()=>{if(modal)closePanel();if(phase!=='idle')idle('');hold=false;s.feederMode=s.spinMode=false;lastRigLayoutKey='';drawRig()});
  if(html.includes('function magnetEyePose(')){
   const rows=await page.evaluate(()=>{
    const out=[];
    for(const model of [0,1,2,3,5,6]){
     for(const [px,py] of [[100,120],[300,200],[390,650],[30,750],[326,784]]){
      const ax=326,ay=784,w=30,h=w/magnetAspect[model],p=magnetEyePose(model,w,h,ax,ay,px,py);
      const a=p.angle*Math.PI/180,tx=px-p.cx,ty=py-p.cy;
      const cross=tx*Math.cos(a)+ty*Math.sin(a),dot=-tx*Math.sin(a)+ty*Math.cos(a);
      if(Math.abs(p.x+p.eye[0]*w)>1e-8||Math.abs(p.y+p.eye[1]*h)>1e-8||Math.abs(cross)>1e-7||dot<0)throw Error('Magnet eye alignment '+JSON.stringify({model,px,py,p,cross,dot}));
      out.push({model,px,py,angle:p.angle});
     }
    }
    return out;
   });
   assert.equal(rows.length,30);
   console.log('MAGNET_EYE_ALIGNMENT',JSON.stringify(rows));
  }
 }catch(e){sectionFailures.push({section:"if(html.includes('function magnetEyePose(')){",error:String(e)});console.error('SECTION_FAILURE',JSON.stringify(sectionFailures.at(-1)));}
  try{await page.evaluate(()=>{if(modal)closePanel();if(phase!=='idle')idle('');hold=false;s.feederMode=s.spinMode=false;lastRigLayoutKey='';drawRig()});
  if(html.includes('function floatWaterPose(')){
    const dir='/tmp/r223-tackle-audit/float-models';fs.mkdirSync(dir,{recursive:true});
    const report=[];
    await page.evaluate(()=>{s.feederMode=s.spinMode=false;phase='idle';hold=false;fightMotion=null;s.items.rod=0;s.items.reel=0;lastRigLayoutKey='';drawRig();});
    for(let i=0;i<7;i++){
      const result=await page.evaluate(async i=>{
        const p=floatProfiles[i],z=floatStyles[i][2],near=floatWaterPose(i,.67,.88,0,'wait',false),far=floatWaterPose(i,.67,.22,0,'wait',false);
        const wait=floatWaterPose(i,.67,.55,Math.PI*115/2,'wait',false),bite=floatWaterPose(i,.67,.55,Math.PI*115/2,'bite',false);
        // Initialize the real cast timers so tick() cannot end this synthetic wait during image decode.
        s.items.float=i;castAt=performance.now();biteAt=castAt+45000;phase='wait';x=.52;y=.52;lastRigLayoutKey='';drawRig();updateFloatRig(0);
        const f=$('floatRig'),moving=f.querySelector('.floatMoving'),clip=f.querySelector('.floatSurfaceClip'),ring=f.querySelector('.floatSurface');
        const bb=moving.getBBox(),expected=[x*rigGeometry.W,y*rigGeometry.H];
        const end=$('thread').getAttribute('d').trim().split(/\s+/).slice(-2).map(Number);
        const src=typeof terminalModel==='function'?terminalModel('float',i).src:itemPhoto('gfloat-'+i),im=new Image();im.src=src;await im.decode();if(typeof terminalModel==='function'){const sprite=moving.querySelector('[data-terminal],image'),href=sprite?.getAttribute('href'),resolved=href?.startsWith('#')?document.getElementById(href.slice(1))?.querySelector('image')?.getAttribute('href'):href;if(resolved!==(typeof terminalTextureURL==='function'?terminalTextureURL('float',i):src)||!gearDisplayArt('float',i).includes(menuImage(src)))throw Error('Float shop/live mismatch '+i);}
        return {i,name:gear.float[i][0],near:near.scale,far:far.scale,waitDip:wait.dip,biteDip:bite.dip,antennaPx:-p.top*z*far.scale,top:p.top,body:p.body,clip:clip.getAttribute('overflow'),clipBottom:+clip.getAttribute('y')+ +clip.getAttribute('height'),ring:!!ring,visible:f.getAttribute('visibility'),bbox:[bb.x,bb.y,bb.width,bb.height],lineError:Math.hypot(end[0]-expected[0],end[1]-expected[1]),photo:[im.naturalWidth,im.naturalHeight],nightGlow:!!moving.querySelector('.floatGlow')};
      },i);
      assert.ok(result.near>result.far&&result.far>=.65&&result.antennaPx>=9,JSON.stringify(result));
      if(html.includes('Mobile feedback v1'))assert.ok(result.near/result.far>1.35,JSON.stringify(result));
      assert.ok(result.biteDip>result.waitDip&&result.lineError<.001&&result.clip==='hidden'&&result.clipBottom===0&&result.ring&&result.visible==='visible',JSON.stringify(result));
      assert.ok(result.photo.every(v=>v>0)&&result.bbox.every(Number.isFinite)&&result.nightGlow===(i===6));
      report.push(result);await page.screenshot({path:dir+'/float-'+i+'.png'});
    }
    assert.equal(new Set(report.map(v=>v.body)).size,7);
    await page.evaluate(()=>{phase='idle';lastRigLayoutKey='';drawRig()});assert.equal(await page.locator('#floatRig').getAttribute('visibility'),'hidden');
    fs.writeFileSync(dir+'/report.json',JSON.stringify(report,null,2));console.log('FLOAT_VISUAL_AUDIT',JSON.stringify(report));
  }
 }catch(e){sectionFailures.push({section:"if(html.includes('function floatWaterPose(')){",error:String(e)});console.error('SECTION_FAILURE',JSON.stringify(sectionFailures.at(-1)));}
  try{await page.evaluate(()=>{if(modal)closePanel();if(phase!=='idle')idle('');hold=false;s.feederMode=s.spinMode=false;lastRigLayoutKey='';drawRig()});
  if(html.includes('function starterLineCurve(')){
    const report=await page.evaluate(()=>{
      s.feederMode=s.spinMode=false;s.items.rod=s.items.reel=s.items.float=0;
      phase='wait';hold=false;castAt=performance.now();biteAt=castAt+45000;x=.52;y=.52;
      lastRigLayoutKey='';drawRig();updateFloatRig(castAt);
      const d=$('thread').getAttribute('d'),end=d.trim().split(/\s+/).slice(-2).map(Number);
      const expected=[x*rigGeometry.W,y*rigGeometry.H];
      const volume=!!$('floatRig').querySelector('.starterFloatVolume');
      const wait=starterLineMotion.slack;
      phase='bite';for(let j=1;j<=12;j++)updateFloatRig(castAt+j*40);
      const bite=starterLineMotion.slack;
      phase='fight';hold=true;for(let j=13;j<=24;j++)updateFloatRig(castAt+j*40);
      const tight=starterLineMotion.slack;
      phase='wait';hold=false;s.items.float=1;lastRigLayoutKey='';drawRig();updateFloatRig(castAt+1000);
      const otherActive=starterLineMotion.last!==null;
      const allModes=typeof starterLineMotion.mode!=='undefined';
      const resetBefore=starterLineMotion.last===null;
      const otherVolume=!!$('floatRig').querySelector('.starterFloatVolume');
      phase='idle';lastRigLayoutKey='';drawRig();
      updateFloatRig(castAt+1040);const reset=allModes?otherActive&&starterLineMotion.last===null:resetBefore;
      return {d,end,expected,volume,wait,bite,tight,reset,otherVolume};
    });
    assert.ok(report.d.includes(' C ')&&report.volume&&!report.otherVolume&&report.reset,JSON.stringify(report));
    assert.ok(Math.hypot(report.end[0]-report.expected[0],report.end[1]-report.expected[1])<.001,JSON.stringify(report));
    assert.ok(report.wait>report.bite&&report.bite>report.tight&&report.tight>=0,JSON.stringify(report));
    console.log('STARTER_LINE_PHYSICS',JSON.stringify(report));
    if(html.includes('Natural line dynamics v3')){
      const result=await page.evaluate(()=>{
        function read(d){return d.match(/[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:e[-+]?\d+)?/ig).map(Number)}
        function midpoint(d){const [ax,ay,cx,cy,ex,ey,bx,by]=read(d);return [(ax+3*cx+3*ex+bx)/8,(ay+3*cy+3*ey+by)/8]}
        const cases=[[100,100,200,100],[200,100,100,170],[100,170,200,100],[100,100,102,200],[100,100,98,200]].map(([ax,ay,bx,by])=>{
          const base='M '+ax+' '+ay+' Q '+((ax+bx)/2)+' '+((ay+by)/2)+' '+bx+' '+by;
          const loose=starterLineCurve(base,.92,0),tight=starterLineCurve(base,.07,0),m=midpoint(loose),t=midpoint(tight),mx=(ax+bx)/2,my=(ay+by)/2;
          return {loose:Math.hypot(m[0]-mx,m[1]-my),tight:Math.hypot(t[0]-mx,t[1]-my),down:m[1]-my,endpoint:read(loose).slice(-2).join(' ')===bx+' '+by,vertical:Math.abs(bx-ax)<5};
        });
        s.feederMode=s.spinMode=false;s.items.rod=s.items.reel=s.items.float=0;
        phase='wait';hold=false;castAt=performance.now();biteAt=castAt+45000;x=.34;y=.64;lastRigLayoutKey='';drawRig();updateFloatRig(castAt);rodLinePath(rigGeometry);
        const r=Tackle3D.debug().route,g=$('tackleGuidePath').getAttribute('d'),w=$('thread').getAttribute('d');
        const anchors=g.match(/[MLQ][^MLQ]+/g).map(v=>read(v).slice(-2));
        const anchored=anchors.length===r.points.length&&anchors.every((p,i)=>Math.hypot(p[0]-r.points[i][0],p[1]-r.points[i][1])<.008);
        const join=read(w).slice(0,2).every((v,i)=>Math.abs(v-r.tip[i])<.02);
        const guideBow=g.includes('Q');
        const direct=naturalGuidePath({points:[[0,0],[50,0],[100,0]],d:'M0 0 L50 0 L100 0'},.92,0);
        phase='idle';lastRigLayoutKey='';drawRig();
        return {cases,anchored,join,guideBow,direct,g};
      });
      assert.ok(result.cases.every(c=>c.endpoint&&c.loose>=c.tight&&c.down>=-.01&&c.loose<=12&&(!c.vertical||c.loose<1)),JSON.stringify(result));
      assert.ok(result.anchored&&result.join&&result.guideBow&&result.direct.includes('Q'),JSON.stringify(result));
      console.log('NATURAL_LINE_DYNAMICS',JSON.stringify(result));
      if(html.includes('Guide aperture pilot v4')){
        const audit=await page.evaluate(()=>{
          const read=d=>d.match(/[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:e[-+]?\d+)?/ig).map(Number);
          s.feederMode=s.spinMode=false;s.items.rod=s.items.reel=s.items.float=0;
          phase='wait';hold=false;castAt=performance.now();biteAt=castAt+45000;x=.34;y=.64;lastRigLayoutKey='';drawRig();updateFloatRig(castAt);rodLinePath(rigGeometry);
          const a=$('tackleGuideLayer'),b=$('tackle3dCanvas'),c=$('line'),r=Tackle3D.debug().route;
          const visible=b.nextElementSibling===a&&a.nextElementSibling===c;
          const path=$('tackleGuidePath').getAttribute('d'),water=$('thread').getAttribute('d');
          const points=path.match(/[MLQ][^MLQ]+/g).map(v=>read(v).slice(-2));
          const same=points.length===r.points.length&&points.every((p,i)=>Math.hypot(p[0]-r.points[i][0],p[1]-r.points[i][1])<.008);
          const loose=naturalGuidePath({...r,d:path},.92,.7),tight=naturalGuidePath({...r,d:path},.07,-.7);
          const segments=d=>d.match(/[LQ][^LQ]+/g)||[];
          const l=segments(loose),t=segments(tight),changed=l.filter((v,i)=>v!==t[i]).length;
          const tip=r.tip.slice();
          s.items.float=1;if(typeof starterLineMotion.mode!=='undefined')phase='idle';lastRigLayoutKey='';drawRig();rodLinePath(rigGeometry);
          const old=Tackle3D.debug().route;
          const restored=a.nextElementSibling===b&&b.nextElementSibling===c;
          // Switching to idle changes the rod pose; compare the active tip with its own aperture.
          const last=r.apertureContacts?.at(-1);
          const tipUnchanged=typeof starterLineMotion.mode!=='undefined'?
            !!last&&Math.hypot(tip[0]-last.point[0],tip[1]-last.point[1])<.002&&last.radialMm<=last.allowedMm+1e-8&&last.radialMm<last.innerMm:
            Math.hypot(tip[0]-old.tip[0],tip[1]-old.tip[1])<(typeof Tackle3D.smoothGuideChain==='function'?2:.02);
          const insideShift=typeof starterLineMotion.mode!=='undefined'?r.apertureContacts.slice(0,-1).map(g=>Math.hypot(g.point[0]-g.center[0],g.point[1]-g.center[1])):r.points.slice(1,-1).map((p,i)=>Math.hypot(p[0]-old.points[i+1][0],p[1]-old.points[i+1][1]));
          phase='idle';s.items.float=0;lastRigLayoutKey='';drawRig();
          return {visible,same,changed,spanCount:l.length,restored,tipUnchanged,insideShift,waterJoin:read(water).slice(0,2).every((v,i)=>Math.abs(v-tip[i])<.02)};
        });
        assert.ok(audit.visible&&audit.same&&audit.restored&&audit.tipUnchanged&&audit.waterJoin,JSON.stringify(audit));
        assert.ok(audit.changed>=Math.max(2,audit.spanCount-2)&&audit.insideShift.some(x=>x>.1),JSON.stringify(audit));
        console.log('GUIDE_APERTURE_PILOT',JSON.stringify(audit));
        if(html.includes('Unified line render v5')){
          const shared=await page.evaluate(()=>{
            const read=d=>d.match(/[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:e[-+]?\d+)?/ig).map(Number);
            s.feederMode=s.spinMode=false;s.items.rod=s.items.reel=s.items.float=0;
            phase='wait';hold=false;castAt=performance.now();biteAt=castAt+45000;x=.34;y=.64;lastRigLayoutKey='';drawRig();
            const samples=[];
            for(let j=0;j<16;j++){
              if(j===4)phase='bite';if(j===10){phase='fight';hold=true}
              const now=castAt+j*40;updateFloatRig(now);
              const path=$('tackleUnifiedPath'),guide=$('tackleGuidePath'),water=$('thread'),r=Tackle3D.debug().route;
              const combined=path.getAttribute('d')||'',gd=guide.getAttribute('d'),wd=water.getAttribute('d');
              samples.push({active:$('app').classList.contains('tackleUnifiedActive'),visible:getComputedStyle(path).visibility==='visible',hidden:getComputedStyle(guide).visibility==='hidden'&&getComputedStyle(water).visibility==='hidden',joined:combined===(typeof Tackle3D.smoothGuideChain==='function'?Tackle3D.smoothGuideChain(r,starterLineMotion.slack,Math.sin(now/460),wd):gd)+' '+wd.slice(wd.indexOf('C')),oneMove:(combined.match(/M/g)||[]).length===1,sameGuide:gd===naturalGuidePath(r,starterLineMotion.slack,Math.sin(now/460)),slack:starterLineMotion.slack,endpoint:combined&&read(combined).slice(-2).join(' ')===read(wd).slice(-2).join(' ')});
            }
            phase='idle';hold=false;lastRigLayoutKey='';drawRig();updateFloatRig(castAt+700);
            const restored=!$('app').classList.contains('tackleUnifiedActive')&&getComputedStyle($('tackleUnifiedPath')).visibility==='hidden';
            return {samples,restored};
          });
          assert.ok(shared.restored&&shared.samples.every(v=>v.active&&v.visible&&v.hidden&&v.joined&&v.oneMove&&v.sameGuide&&v.endpoint),JSON.stringify(shared));
          assert.ok(shared.samples[0].slack>shared.samples.at(-1).slack,JSON.stringify(shared));
          console.log('UNIFIED_LINE_RENDER',JSON.stringify(shared));
          if(html.includes('Ring line kinematics v6')){
            const check=await page.evaluate(()=>{
              const read=d=>d.match(/[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:e[-+]?\d+)?/ig).map(Number);
              s.feederMode=s.spinMode=false;s.items.rod=s.items.reel=s.items.float=0;
              phase='wait';hold=false;castAt=performance.now();biteAt=castAt+45000;x=.34;y=.64;lastRigLayoutKey='';drawRig();updateFloatRig(castAt);
              Tackle3D.testBackend(false);updateFloatRig(castAt);
              const initial=Tackle3D.debug();
              const records=[];
              for(let i=1;i<=18;i++){
                if(i===5)phase='bite';if(i===10){phase='fight';hold=true}
                Tackle3D.wind(.025,520);updateFloatRig(castAt+i*40);
                const r=Tackle3D.debug(),p=$('tackleUnifiedPath').getAttribute('d')||'',water=$('thread').getAttribute('d');
                const segments=p.match(/C[^C]+/g)||[],start=read(p.split('C')[0]);
                const spans=segments.map(read);
                let minDot=1;for(let k=1;k<spans.length;k++){
                  const prev=spans[k-1],cur=spans[k],a=[prev[4]-prev[2],prev[5]-prev[3]],b=[cur[0]-prev[4],cur[1]-prev[5]],la=Math.hypot(...a),lb=Math.hypot(...b);
                  if(la>.02&&lb>.02)minDot=Math.min(minDot,(a[0]*b[0]+a[1]*b[1])/(la*lb));
                }
                const contacts=r.route.apertureContacts;
                const anchors=contacts.every((g,k)=>{const end=spans[2*k+1]?.slice(-2);return end&&Math.hypot(end[0]-g.point[0],end[1]-g.point[1])<.002});
                records.push({theta:r.theta,contacts,rollerPhase:r.route.rollerPhase,anchors,minDot,oneMove:(p.match(/M/g)||[]).length===1,waterExact:p.endsWith(water.slice(water.indexOf('C'))),active:$('app').classList.contains('tackleUnifiedActive'),startMatches:Math.hypot(start[0]-r.route.points[0][0],start[1]-r.route.points[0][1])<.002});
              }
              phase='idle';hold=false;lastRigLayoutKey='';drawRig();updateFloatRig(castAt+800);
              return {initial:initial.route.apertureContacts,records};
            });
            assert.ok(check.records.every(v=>v.active&&v.anchors&&v.oneMove&&v.waterExact&&v.startMatches&&v.minDot>.90&&v.contacts.every(g=>g.radialMm<=g.allowedMm&&g.radialMm+.4<g.innerMm)),JSON.stringify(check));
            assert.ok(check.records.some(v=>v.theta!==check.records[0].theta),'Rotor did not move');
            for(let k=0;k<check.initial.length;k++)assert.ok(check.records.some(v=>Math.hypot(v.contacts[k].point[0]-check.initial[k].point[0],v.contacts[k].point[1]-check.initial[k].point[1])>.001),'Contact never moved '+k);
            console.log('RING_LINE_KINEMATICS',JSON.stringify(check));
            if(html.includes('Ring phase alignment v7')){
              const frames=check.records;
              assert.ok(frames.every(v=>v.rollerPhase.vector.every(Number.isFinite)&&v.contacts.every(g=>g.phaseAlignment>.98&&Math.abs(Math.hypot(...g.phaseVector)-1)<1e-6)),JSON.stringify(frames));
              const cross2=(a,b)=>a[0]*b[1]-a[1]*b[0],offset=(p,c)=>[p[0]-c[0],p[1]-c[1]];
              let comparisons=0;
              for(let i=1;i<frames.length;i++){
                const a=frames[i-1],b=frames[i];
                if(a.theta===b.theta)continue;
                const ar=a.rollerPhase.vector,br=b.rollerPhase.vector,rotorCross=cross2(ar.slice(1),br.slice(1));
                if(Math.abs(rotorCross)<1e-5)continue;
                for(let k=0;k<b.contacts.length;k++){
                  const ga=a.contacts[k],gb=b.contacts[k],guideCross=cross2(ga.phaseVector,gb.phaseVector);
                  assert.ok(rotorCross*guideCross>0,'Opposite 3D rotation at ring '+k);
                  const rc=cross2(offset(a.rollerPhase.point,a.rollerPhase.center),offset(b.rollerPhase.point,b.rollerPhase.center));
                  const gc=cross2(offset(ga.rawOrbit||ga.point,ga.center),offset(gb.rawOrbit||gb.point,gb.center));
                  if(Math.abs(rc)>.01&&Math.abs(gc)>.0001){assert.ok(rc*gc>0,'Opposite projected rotation at ring '+k);comparisons++}
                }
              }
              assert.ok(comparisons>0,'No projected phase samples');
              console.log('RING_PHASE_ALIGNMENT',JSON.stringify({comparisons,minAlignment:Math.min(...frames.flatMap(v=>v.contacts.map(g=>g.phaseAlignment)))}));
              if(html.includes('Ring gravity clearance v8')){
                assert.ok(check.initial.every(g=>g.orbitMix===0&&g.actual[0]>=.40&&Math.hypot(...g.actual)>.90),JSON.stringify(check.initial));
                assert.ok(frames.every(v=>v.contacts.every(g=>Math.hypot(...g.actual)<=1.000001&&g.resting[0]>=.45&&g.blank.every(Number.isFinite)&&g.blankPx>=0)),JSON.stringify(frames));
                assert.ok(frames.some(v=>v.contacts[0].orbitMix>.5),'Winding envelope did not engage');
                const settled=await page.evaluate(async()=>{
                  s.feederMode=s.spinMode=false;s.items.rod=s.items.reel=s.items.float=0;phase='wait';hold=false;castAt=performance.now();biteAt=castAt+45000;x=.34;y=.64;lastRigLayoutKey='';drawRig();
                  for(let i=0;i<6;i++){Tackle3D.wind(.04,520);updateFloatRig(performance.now())}
                  const moving=Tackle3D.debug().route.apertureContacts;
                  for(let i=0;i<35;i++){await new Promise(r=>setTimeout(r,24));updateFloatRig(performance.now())}
                  const rest=Tackle3D.debug().route.apertureContacts;
                  phase='idle';lastRigLayoutKey='';drawRig();
                  return {moving,rest};
                });
                assert.ok(settled.moving[0].orbitMix>.5&&settled.rest.every(g=>g.orbitMix<.02&&g.actual[0]>=.40&&Math.hypot(...g.actual)>.90),JSON.stringify(settled));
                console.log('RING_GRAVITY_CLEARANCE',JSON.stringify(settled));
                if(html.includes('Taut guide line v9')){
                  const result=await page.evaluate(()=>{
                    const points=[[20,30],[80,40],[140,65],[200,83]],route={points,apertureContacts:[{orbitMix:0,blank:[80,30],center:[80,40],blankPx:2},{orbitMix:0,blank:[140,55],center:[140,65],blankPx:1},{orbitMix:0,blank:[200,73],center:[200,83],blankPx:1}]};
                    const water='M 200 83 C 220 90 250 100 280 110';
                    phase='wait';hold=false;
                    const rest=Tackle3D.smoothGuideChain(route,.92,.4,water);
                    phase='fight';hold=true;
                    const taut=Tackle3D.smoothGuideChain(route,.07,.4,water);
                    function deviation(d){
                      const nums=z=>z.match(/[-+]?(?:\d*\.\d+|\d+\.?\d*)/g).map(Number);
                      const segments=d.match(/C[^C]+/g).map(nums);
                      return points.slice(1).map((b,i)=>{
                        const a=points[i],dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy);
                        return Math.max(...segments.slice(i*2,i*2+2).flatMap(seg=>[0,2,4].map(k=>Math.abs(dx*(seg[k+1]-a[1])-dy*(seg[k]-a[0]))/len)));
                      });
                    }
                    phase='wait';hold=false;const released=Tackle3D.smoothGuideChain(route,.92,.4,water);
                    phase='idle';
                    return {rest:deviation(rest),taut:deviation(taut),restored:released===rest};
                  });
                  assert.ok(result.restored&&result.taut.every((v,i)=>v<=.20&&v<=result.rest[i]+.001)&&result.rest.some((v,i)=>v>result.taut[i]+.1),JSON.stringify(result));
                  if(html.includes('Mobile feedback v1'))assert.ok(result.rest[0]<.002&&result.taut[0]<.002,'Roller to first guide must remain on the direct chord');
                  const adjusted=frames.flatMap(v=>v.contacts.filter(g=>g.originalActual));
                  assert.ok(adjusted.length>0&&adjusted.every(g=>Math.hypot(...g.actual)<=.990001&&g.actual[0]>=-.301),JSON.stringify(adjusted));
                  console.log('TAUT_GUIDE_LINE',JSON.stringify(result));
                  if(html.includes('All tackle line physics v10')){
                    const report=await page.evaluate(async()=>{
                      const results=[];
                      for(let fi=0;fi<7;fi++){
                        phase='idle';s.feederMode=s.spinMode=false;s.items.float=fi;s.items.rod=fi%6;s.items.reel=fi%6;
                        phase='wait';hold=false;castAt=performance.now();biteAt=castAt+45000;x=.34;y=.64;
                        // Build the active cast geometry, not the idle preview.
                        lastRigLayoutKey='';drawRig();await new Promise(requestAnimationFrame);updateFloatRig(performance.now());
                        const path=$('tackleUnifiedPath'),debug=Tackle3D.debug(),r=debug.route,d=path?.getAttribute('d')||'',water=$('thread').getAttribute('d')||'';
                        const active=$('app').classList.contains('tackleUnifiedActive'),oneMove=(d.match(/M/g)||[]).length===1;
                        results.push({fi,active,oneMove,contacts:r?.apertureContacts?.length,finite:!!r&&r.points.every(v=>v.every(Number.isFinite)),waterExact:water.includes('C')&&d.endsWith(water.slice(water.indexOf('C'))),inside:r?.apertureContacts?.every(g=>g.radialMm<=g.allowedMm+1e-8&&g.radialMm<g.innerMm),...(!active?{phase,backend:debug.backend,failed:debug.failed,tip:r?.tip,water,d}: {})});
                      }
                      phase='idle';s.items.float=s.items.rod=s.items.reel=0;lastRigLayoutKey='';drawRig();updateFloatRig(performance.now());
                      return results;
                    });
                    assert.ok(report.length===7&&report.every(v=>v.active&&v.oneMove&&v.contacts===7&&v.finite&&v.waterExact&&v.inside),JSON.stringify(report));
                    console.log('ALL_FLOAT_LINE_PHYSICS',JSON.stringify(report));
                  }
                }
              }
            }
          }
        }
      }
    }
    if(html.includes('Pilot line visibility v2')){
      const v=await page.evaluate(()=>{
        function offset(d){const q=d.match(/[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:e[-+]?\d+)?/ig).map(Number);const [ax,ay,cx,cy,ex,ey,bx,by]=q;const mx=(ax+3*cx+3*ex+bx)/8,my=(ay+3*cy+3*ey+by)/8;return Math.abs((bx-ax)*(my-ay)-(by-ay)*(mx-ax))/Math.hypot(bx-ax,by-ay)}
        const base='M 207.43 392.19 Q 206 418 204.36 443.04';
        const loose=starterLineCurve(base,.92,0),tight=starterLineCurve(base,.07,0),windA=starterLineCurve(base,.92,-1),windB=starterLineCurve(base,.92,1);
        s.feederMode=s.spinMode=false;s.items.float=0;s.items.rod=1;s.items.reel=1;
        phase='wait';hold=false;castAt=performance.now();biteAt=castAt+45000;x=.52;y=.52;lastRigLayoutKey='';drawRig();updateFloatRig(castAt);
        const alternative=starterLineMotion.last!==null;
        phase='idle';lastRigLayoutKey='';drawRig();s.items.rod=s.items.reel=0;
        return {loose:offset(loose),tight:offset(tight),windA:offset(windA),windB:offset(windB),alternative};
      });
      assert.ok(v.loose>=6&&v.tight<1.5&&v.windB>v.windA&&v.alternative,JSON.stringify(v));
      console.log('LINE_VISIBILITY_V2',JSON.stringify(v));
    }
  }
 }catch(e){sectionFailures.push({section:'line physics',error:String(e)});console.error('SECTION_FAILURE',JSON.stringify(sectionFailures.at(-1)));}
  const out='/tmp/r223-tackle-audit';fs.mkdirSync(out,{recursive:true});
  await page.screenshot({path:out+'/tackle3d-pov.png'});
  fs.writeFileSync(out+'/section-failures.json',JSON.stringify(sectionFailures,null,2));
  assert.deepEqual(errors,[]);
  assert.deepEqual(sectionFailures,[],'Independent tackle section failures');
  console.log('TACKLE_3D_AUDIT',JSON.stringify({checks,allPairs,responsive,timing,errors}));
  fs.writeFileSync(out+'/tackle3d-report.json',JSON.stringify({checks,allPairs,responsive,timing,errors},null,2));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
