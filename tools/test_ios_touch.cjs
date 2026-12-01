const {chromium,webkit}=require('/tmp/fish-tests/node_modules/playwright');
const candidateSource=require('node:fs').readFileSync('/tmp/fish-candidate/game.html','utf8');
const noReelOverlay=candidateSource.includes('Reel overlay cleanup v12'),reelOcclusion=candidateSource.includes('Reel line occlusion v13');
const assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
const {pathToFileURL}=require('node:url');
(async()=>{
 for(const [name,type] of [['Chromium',chromium],['WebKit',webkit]]){
  const browser=await type.launch(name==='Chromium'?{executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox','--disable-dev-shm-usage']}:{});
  try{
   const page=await browser.newPage({viewport:{width:390,height:844},hasTouch:true,isMobile:true});
   const errors=[];page.on('pageerror',e=>errors.push(e.message));
   await page.goto(pathToFileURL('/tmp/fish-candidate/game.html').href,{waitUntil:'load',timeout:90000});
   await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:60000});
   if(await page.evaluate(()=>typeof floatCastAllowed==='function')){
    const icon=await page.locator('#lineTensionIcon').evaluate(e=>({tag:e.tagName.toLowerCase(),paths:e.querySelectorAll('path').length,emoji:e.textContent.includes('↗')}));
    const detailed=candidateSource.includes('id="hudRodMetal"');
    assert.deepEqual(icon,{tag:'svg',paths:detailed?8:2,emoji:false});
    if(detailed){
      const icons=await page.locator('#fight .sideMeters .meterIcon').evaluateAll(list=>list.map(e=>({view:e.getAttribute('viewBox'),size:[getComputedStyle(e).width,getComputedStyle(e).height],gradients:e.querySelectorAll('linearGradient').length,track:e.parentElement.querySelector('[role=meter]')?.id,value:e.parentElement.querySelector('b')?.id})));
      assert.equal(icons.length,2);assert.deepEqual(icons.map(e=>e.track),['tensionMeter','energyMeter']);assert.deepEqual(icons.map(e=>e.value),['tval','eval']);
      assert.ok(icons.every(e=>e.view==='0 0 32 32'&&e.size[0]==='16px'&&e.size[1]==='16px'&&e.gradients===2),JSON.stringify(icons));
    }
    const poses=await page.evaluate(()=>Array.from({length:7},(_,i)=>[floatWaterPose(i,.67,.42,0,'wait',false).scale,floatWaterPose(i,.67,.62,0,'wait',false).scale,floatWaterPose(i,.67,.85,0,'wait',false).scale]));assert.ok(poses.every(([a,b,c])=>a<b&&b<c&&c/a>1.2));console.log('PASS',name,'SVG tension icon and all seven float perspective profiles');
   }
   await page.evaluate(()=>{$('intro').style.display='none';if(modal)closePanel();s.spinMode=s.feederMode=false;travel(0);render()});
   if(await page.evaluate(()=>typeof hintsEnabled==='function')){
    await page.evaluate(()=>showPanel('settings'));
    const toggle=page.locator('[data-control-hints]');await toggle.tap();assert.equal(await toggle.getAttribute('aria-pressed'),'false');
    await page.evaluate(async()=>{await autoSaveWrite});
    await page.reload({waitUntil:'load'});await page.waitForFunction(()=>autoSaveReady);
    assert.equal(await page.evaluate(()=>hintsEnabled()),false);
    await page.evaluate(()=>{$('intro').style.display='none';if(modal)closePanel();s.spinMode=s.feederMode=false;travel(0);notice='Утримуй котушку';render()});
    assert.equal(await page.locator('#msg').innerText(),'');
    await page.evaluate(()=>showPanel('settings'));await toggle.tap();assert.equal(await toggle.getAttribute('aria-pressed'),'true');await page.evaluate(()=>closePanel());
    const fatigue=await page.evaluate(()=>{
     const before=s.controlHints,oldPhase=phase,oldEnergy=energy,oldNotice=notice;
     try{phase='fight';energy=0;notice='Риба втомилась. Підтягуй до берега!';
      s.controlHints=false;setGameNotice(notice);syncBiteHUD();const off={hidden:$('bitePrompt').hidden,notice:$('msg').textContent,energy};
      s.controlHints=true;setGameNotice(notice);syncBiteHUD();const on={hidden:$('bitePrompt').hidden,text:$('bitePrompt').textContent,energy};
      return {off,on};
     }finally{s.controlHints=before;phase=oldPhase;energy=oldEnergy;notice=oldNotice;render()}
    });
    assert.deepEqual(fatigue.off,{hidden:true,notice:'',energy:0});assert.equal(fatigue.on.hidden,false);assert.match(fatigue.on.text,/Риба втомилась/);assert.equal(fatigue.on.energy,0);
    console.log('PASS',name,'global hints touch toggle, reload persistence and fatigue visibility');
    if(await page.evaluate(()=>typeof vibrationSettings==='function')){
     await page.evaluate(()=>showPanel('settings'));
     const vibration=page.locator('[data-vibration-toggle]'),test=page.locator('[data-action="testVibration()"]');
     const real=await page.evaluate(()=>vibrationSupported());
     assert.equal(await vibration.isDisabled(),!real);
     if(!real){assert.equal(await test.isDisabled(),true);assert.match(await page.locator('#vibStatus').innerText(),/Недоступно/);}
     await page.evaluate(()=>{window.originalVibrationDescriptor=Object.getOwnPropertyDescriptor(navigator,'vibrate');window.vibCalls=[];Object.defineProperty(navigator,'vibrate',{configurable:true,value:p=>{window.vibCalls.push(p);return true}});s.vibrate=true;drawPanel()});
     assert.equal(await vibration.getAttribute('aria-pressed'),'true');
     assert.equal(await vibration.isDisabled(),false);
     assert.equal(await test.isDisabled(),false);
     assert.equal(await vibration.getAttribute('class'),await toggle.getAttribute('class'));
     await test.tap();assert.deepEqual(await page.evaluate(()=>window.vibCalls.at(-1)),[180,100,180,100,220]);
     await vibration.tap();assert.equal(await vibration.getAttribute('aria-pressed'),'false');assert.equal(await test.isDisabled(),true);
     const off=await page.evaluate(async()=>{await autoSaveWrite;const n=window.vibCalls.length;biteVibration();return {saved:JSON.parse(localStorage.getItem(SAVE_KEY)).vibrate,silent:window.vibCalls.length===n}});
     assert.deepEqual(off,{saved:false,silent:true});
     await vibration.tap();assert.equal(await vibration.getAttribute('aria-pressed'),'true');
     assert.deepEqual(await page.evaluate(()=>{biteVibration();return window.vibCalls.at(-1)}),[180,100,180,100,220]);
     await page.evaluate(()=>{const d=window.originalVibrationDescriptor;if(d)Object.defineProperty(navigator,'vibrate',d);else delete navigator.vibrate;drawPanel();closePanel()});
     console.log('PASS',name,'matching settings switches, unsupported vibration state, saved preference and simulated three pulses');
    }
   }
   if(candidateSource.includes('Float cast range v2')){
    const reports=[];
    for(const viewport of [{width:360,height:640},{width:390,height:844}]){
     await page.setViewportSize(viewport);
     const rows=await page.evaluate(()=>{
      const saved=s.loc,results=[];
      for(let loc=0;loc<locs.length;loc++){
       s.loc=loc;refreshScene();let before=0,after=0,newly=0,blocked=0,water=0,outside=0;
       for(let ix=1;ix<20;ix++)for(let iy=4;iy<=76;iy++){
        const nx=ix/20,ny=iy/80,wet=waterAt(nx,ny),allowed=floatCastAllowed(nx,ny);
        if(!wet){if(allowed)throw Error('Dry cast accepted '+loc);outside++;continue}
        water++;let far=ny,near=ny;
        while(far-.0125>=.05&&waterAt(nx,far-.0125))far-=.0125;
        while(near+.0125<=.95&&waterAt(nx,near+.0125))near+=.0125;
        const old=ny+1e-6>=far+Math.min(.14,(near-far)*.24);
        const expected=ny+1e-6>=far+Math.min(.07,(near-far)*.12);
        if(allowed!==expected||old&&!allowed)throw Error('Range regression '+loc);
        before+=+old;after+=+allowed;newly+=+(allowed&&!old);blocked+=+(!allowed);
       }
       results.push({loc,water,outside,before,after,newly,blocked});
      }
      s.loc=saved;refreshScene();render();return results;
     });
     assert.equal(rows.length,20);assert.ok(rows.every(r=>r.water>0&&r.after>=r.before&&r.after>0));assert.ok(rows[0].newly>0&&rows[0].blocked>0,'Ros urban bank must expand and keep a buffer');
     assert.ok(rows.reduce((n,r)=>n+r.newly,0)>0&&rows.filter(r=>r.blocked>0).length>=15);
     reports.push({viewport,rows});
    }
    await page.setViewportSize({width:390,height:844});
    console.log('PASS',name,'expanded float casting with retained shoreline reserve',JSON.stringify(reports));
   }
   if(await page.evaluate(()=>typeof nightAtmosphere==='function')){
    const light=await page.evaluate(()=>{
     const old={loc:s.loc,minutes:s.minutes},rows=[];
     for(let loc=0;loc<locs.length;loc++){
      s.loc=loc;s.minutes=720;refreshScene();const day=$('landscapeLight').style.filter,dayWeight=$('app').style.getPropertyValue('--night-atmosphere');
      s.minutes=120;applyLighting();rows.push({loc,day,dayWeight,night:$('landscapeLight').style.filter,nightWeight:$('app').style.getPropertyValue('--night-atmosphere'),custom:lightingCustom,mask:typeof rosNightMaskActive==='function'&&rosNightMaskActive()?{shade:$('rosNightShade').style.opacity,lightNight:$('lightNight').style.opacity,original:$('lightDay')._sceneImage===embeddedPhotoPack['l'+loc].src}:null});
     }
     s.loc=old.loc;s.minutes=old.minutes;refreshScene();render();return rows;
    });
    assert.equal(light.length,20);
    if(candidateSource.includes('Ros spatial night masks v1'))assert.deepEqual(light.filter(x=>x.mask).map(x=>x.loc),candidateSource.includes('Seamless night masks v2')?Array.from({length:20},(_,i)=>i):[0]);
    for(const x of light){
     const info='Lighting at location '+x.loc+': '+JSON.stringify(x);
     assert.equal(Number(x.dayWeight),0,info);assert.equal(Number(x.nightWeight),1,info);
     if(x.mask){
      assert.equal(Number(x.mask.shade),1,info);assert.equal(Number(x.mask.lightNight),0,info);
      assert.equal(x.mask.original,true,info);assert.equal(x.night,'none',info);assert.equal(x.day,'none',info);
     }else{
      const expected=candidateSource.includes('Blue night grade v4')?'nightColorGrade':candidateSource.includes('Moonlit night v2')?'hue-rotate(168deg)':'hue-rotate(170deg)';
      assert.ok(x.night.includes(expected),info);assert.notEqual(x.day,x.night,info);
     }
    }
    console.log('PASS',name,'night grading across 20 locations and daytime restoration');
    if(candidateSource.includes('Blue night grade v4')){
     const fs=require('node:fs');
     fs.mkdirSync('/tmp/night-visual',{recursive:true});
     const original=await page.evaluate(()=>{
      const saved={loc:s.loc,minutes:s.minutes,clock:s.permitClock};
      window.nightOriginalWeather=weatherState;
      s.loc=0;s.minutes=720;s.permitClock=0;refreshScene();render();
      return saved;
     });
     const hide=await page.addStyleTag({content:'#top,#bottom,#intro,#overlay,#rod,#line,#floatRig,#bitePrompt,#tutorialStrip{visibility:hidden!important}'});
     const samples=[];
     const maskedRos=candidateSource.includes('Ros spatial night masks v1');
     const modes=maskedRos?[['day',720],['clear',120],['cloud',120],['rain',120]]:[['day',720],['clear',120],['rain',120]];
     let initialWater=null;
     for(const [kind,minutes] of modes){
      await page.evaluate(({kind,minutes})=>{
       weatherState=()=>({kind,w:{clear:kind==='clear'||kind==='day'?1:0,cloud:kind==='cloud'?1:0,rain:kind==='rain'?1:0,fog:0},label:kind==='rain'?'Дощ':kind==='cloud'?'Хмарно':'Ясно'});
       s.minutes=minutes;applyLighting();applyWeather();render();
      },{kind,minutes});
      if(maskedRos){
       const mask=await page.evaluate(()=>{
        const water=[];for(let x=1;x<20;x++)for(let y=1;y<20;y++)water.push(waterAt(x/20,y/20));
        return {water,original:$('lightDay')._sceneImage===embeddedPhotoPack.l0.src,filter:$('landscapeLight').style.filter,shade:Number($('rosNightShade').style.opacity),moon:Number($('rosNightLight').style.opacity),night:Number($('lightNight').style.opacity),click:getComputedStyle($('rosNightShade')).pointerEvents};
       });
       if(initialWater===null)initialWater=mask.water;
       assert.deepEqual(mask.water,initialWater);assert.ok(mask.original);assert.equal(mask.filter,'none');assert.equal(mask.night,0);assert.equal(mask.click,'none');
       assert.equal(mask.shade,kind==='day'?0:1);
       assert.ok(kind==='clear'?mask.moon===1:kind==='cloud'?mask.moon<.1:mask.moon===0);
       if(kind==='clear'){
        const sizes=await page.evaluate(async()=>Promise.all(Object.values(Array.isArray(rosNightLightingMaps)?rosNightLightingMaps[0]:rosNightLightingMaps).map(async src=>{const im=new Image();im.src=src;await im.decode();return [im.naturalWidth,im.naturalHeight]})));
        assert.deepEqual(sizes,[[360,640],[360,640]]);
       }
      }
      await page.waitForTimeout(1550);
      const buf=await page.screenshot({path:'/tmp/night-visual/'+name+'-'+kind+'.png'});
      // Decode the actual screenshot using the browser's native PNG decoder.
      // No external image library or additional CI package is required.
      const rgb=await page.evaluate(async encoded=>{
       const image=new Image();image.src='data:image/png;base64,'+encoded;await image.decode();
       const canvas=document.createElement('canvas');canvas.width=image.naturalWidth;canvas.height=image.naturalHeight;
       const ctx=canvas.getContext('2d',{willReadFrequently:true});ctx.drawImage(image,0,0);
       const {width,height}=canvas,pixels=ctx.getImageData(0,0,width,height).data;
       let r=0,g=0,b=0,n=0;
       for(let y=Math.floor(height*.43);y<Math.floor(height*.73);y+=3)for(let x=Math.floor(width*.14);x<Math.floor(width*.84);x+=3){
        const p=(y*width+x)*4;r+=pixels[p];g+=pixels[p+1];b+=pixels[p+2];n++;
       }
       if(!n)throw Error('Empty screenshot sampling area');
       return {r:r/n,g:g/n,b:b/n};
      },buf.toString('base64'));
      samples.push({kind,...rgb});
     }
     await hide.evaluate(e=>e.remove());
     await page.evaluate(saved=>{weatherState=window.nightOriginalWeather;delete window.nightOriginalWeather;s.loc=saved.loc;s.minutes=saved.minutes;s.permitClock=saved.clock;refreshScene();render()},original);
     for(const q of samples.slice(1)){
      assert.ok(q.b>q.r*1.25&&q.b>q.g*1.08,'Night water must be blue in rendered pixels '+JSON.stringify(q));
      assert.ok(q.b>13&&q.r<100,'Night must remain visible but not daylight '+JSON.stringify(q));
     }
     console.log('PASS',name,'rendered night water RGB in clear and rain',JSON.stringify(samples));
     if(maskedRos)console.log('PASS',name,'original Ros photo, unchanged water geometry, two lighting masks and weather transitions');
     if(candidateSource.includes('Seamless night masks v2')){
      const check=await page.evaluate(async()=>{
       const saved={loc:s.loc,minutes:s.minutes,clock:s.permitClock},rows=[];
       try{
        for(let loc=0;loc<locs.length;loc++){
         s.loc=loc;s.minutes=720;refreshScene();const original=$('lightDay')._sceneImage,water=[];
         for(let x=1;x<20;x++)for(let y=1;y<20;y++)water.push(waterAt(x/20,y/20));
         s.minutes=120;applyLighting();WaterFX.invalidate();await WaterFX.whenReady();
         const shade=$('rosNightShade'),light=$('rosNightLight'),canvas=$('waterFx');
         const maps=rosNightLightingMaps[loc];
         const dimensions=await Promise.all(Object.values(maps).map(async src=>{const im=new Image();im.src=src;await im.decode();return [im.naturalWidth,im.naturalHeight]}));
         const after=[];for(let x=1;x<20;x++)for(let y=1;y<20;y++)after.push(waterAt(x/20,y/20));
         rows.push({loc,original:original===embeddedPhotoPack['l'+loc].src&&$('lightDay')._sceneImage===original,water:JSON.stringify(water)===JSON.stringify(after),layer:canvas.nextElementSibling===shade&&shade.nextElementSibling===light,correctMaps:shade._sceneImage===maps.shade&&light._sceneImage===maps.light,filter:$('landscapeLight').style.filter,weights:lightingTextureWeights(lightState(120).w),dimensions,aspect:sceneDim[0]/sceneDim[1]});
        }
       }finally{s.loc=saved.loc;s.minutes=saved.minutes;s.permitClock=saved.clock;refreshScene();render();WaterFX.invalidate()}
       return rows;
      });
      assert.equal(check.length,20);
      for(const x of check){
       assert.ok(x.original&&x.water&&x.layer&&x.correctMaps&&x.filter==='none',JSON.stringify(x));
       assert.deepEqual(x.weights,[1,0,0,0]);assert.deepEqual(x.dimensions[0],x.dimensions[1]);
       assert.ok(Math.abs(x.dimensions[0][0]/x.dimensions[0][1]-x.aspect)<.003,JSON.stringify(x));
      }
      console.log('PASS',name,'20 aligned night mask pairs above animation, original photo and fishing geometry unchanged');
     }
    }
    if(candidateSource.includes('Moonlit night v2')){
     const scene=await page.evaluate(()=>{
      const saved={loc:s.loc,minutes:s.minutes,clock:s.permitClock},report=[];
      s.permitClock=0;
      for(let loc=0;loc<locs.length;loc++){
       s.loc=loc;s.minutes=720;refreshScene();
       const el=$('moonlightScene'),day=getComputedStyle(el).visibility;
       s.minutes=120;applyLighting();
       const data=moonSceneData[loc],sky=el.querySelector('[data-moon-celestial]'),shore=el.querySelector('[data-moon-shore]');
       report.push({loc,day,night:getComputedStyle(el).visibility,moon:!!el.querySelector('[data-moon-disk]'),expected:!!data.moon,glints:el.querySelectorAll('[data-moon-reflection] path').length,expectedGlints:data.reflection?.length||0,soft:!!el.querySelector('[data-moon-reflection] image'),expectedSoft:!!data.softReflection,shore:!!shore,shoreX:shore?[...shore.querySelectorAll('circle')].map(e=>+e.getAttribute('cx')):[],opacity:parseFloat(sky.style.opacity),pointer:getComputedStyle(el).pointerEvents});
      }
      s.loc=saved.loc;s.minutes=saved.minutes;s.permitClock=saved.clock;refreshScene();render();
      return {report,visibility:[moonlightVisibility(1,{cloud:0,rain:0,fog:0}),moonlightVisibility(1,{cloud:1,rain:0,fog:0}),moonlightVisibility(1,{cloud:0,rain:1,fog:0}),moonlightVisibility(0,{cloud:0,rain:0,fog:0})]};
     });
     assert.equal(scene.report.length,20);assert.ok(scene.report.every(r=>r.day==='hidden'&&r.night==='visible'&&r.moon===r.expected&&r.glints===r.expectedGlints&&r.pointer==='none'&&r.opacity===1&&r.shore===(r.loc===0&&!candidateSource.includes('Soft moonlight v3'))&&r.soft===r.expectedSoft));assert.ok(scene.report[0].shoreX.every(x=>x<600));
     assert.equal(scene.visibility[0],1);assert.ok(scene.visibility[1]<.1);assert.equal(scene.visibility[2],0);assert.equal(scene.visibility[3],0);
     if(candidateSource.includes('Soft moonlight v3')){
      assert.ok(scene.report[0].soft&&scene.report[6].soft);assert.ok(scene.report.every(r=>!r.shore&&!r.glints));
      const decoded=await page.evaluate(async()=>{const textures=moonSceneData.filter(d=>d.softReflection);await Promise.all(textures.map(async d=>{const im=new Image();im.src=d.softReflection.src;await im.decode();if(!im.naturalWidth||!im.naturalHeight)throw Error('Moon texture failed')}));return textures.length});
      assert.ok(decoded>=10);
      const badge=await page.evaluate(()=>{
       if(modal)closePanel();travel(0);openWater(0);
       const found=[];
       for(const e of $('panel').querySelectorAll('*')){
        if(e.childElementCount===0&&e.textContent.trim()==='Ви тут'){const c=getComputedStyle(e);found.push({shadow:c.textShadow,stroke:c.webkitTextStrokeWidth,weight:+c.fontWeight})}
        for(const p of ['::before','::after']){const c=getComputedStyle(e,p);if(c.content.includes('Ви тут'))found.push({shadow:c.textShadow,stroke:c.webkitTextStrokeWidth,weight:+c.fontWeight})}
       }
       closePanel();return found;
      });
      assert.ok(badge.length>0,'Current location badge exists');assert.ok(badge.every(b=>b.shadow==='none'&&b.stroke==='0px'&&b.weight<=600),JSON.stringify(badge));
      console.log('PASS',name,'soft photographic moon reflection, no artificial lamps and clean current-location badge',JSON.stringify({decoded,badge}));
     }
     console.log('PASS',name,'moonlit photo overlays, weather, daytime and dark gazebo',JSON.stringify(scene));
    }
   }
   if(await page.evaluate(()=>!!getComputedStyle($('panel')).getPropertyValue('--clear-menu-surface').trim())){
    const report=await page.evaluate(()=>{
     const read=el=>{const c=getComputedStyle(el);return {image:c.backgroundImage,color:c.backgroundColor,filter:c.backdropFilter||c.webkitBackdropFilter||'none'}};
     const home=read(document.querySelector('#intro .homeCard')),intro=read($('intro')),confirm=read($('gameConfirm')),panels=[];
     for(const section of ['menu','loc','shop','gear','settings','records','orders','achievements','medals','avatars','ency','faq','saves','quicknet','feedQuick','waterTools']){
      showPanel(section);panels.push({section,...read($('panel'))});closePanel();
     }
     openGameConfirm('Тест');const card=$('gameConfirm').querySelector('.confirmCard,.confirmBox,.confirmPanel')||$('gameConfirm').querySelector('div:has(.confirmActions)');const dialog=card?read(card):null;closeGameConfirm();
     return {home,intro,confirm,dialog,panels};
    });
    const contrast=candidateSource.includes('Shore feedback v1'),clearInk=candidateSource.includes('Clear glass otter v1');assert.match(report.home.image,contrast&&!clearInk?/rgba\(20, 55, 42, 0\.74\)/:/rgba\(20, 55, 42, 0\.18\)/);
    for(const surface of [...report.panels,report.dialog]){assert.ok(surface);assert.equal(surface.image,report.home.image,JSON.stringify(surface));assert.equal(surface.color,report.home.color);assert.equal(surface.filter,'none')}
    for(const wrapper of [report.intro,report.confirm]){assert.equal(wrapper.image,'none');assert.equal(wrapper.color,'rgba(0, 0, 0, 0)')}
    if(contrast&&!clearInk){const lum=rgb=>rgb.map(v=>{v/=255;return v<=.04045?v/12.92:((v+.055)/1.055)**2.4}).reduce((sum,v,k)=>sum+v*[.2126,.7152,.0722][k],0);const worst=[20,55,42].map(v=>v*.74+255*.26);assert.ok((lum([236,242,230])+.05)/(lum(worst)+.05)>=4.5,'Worst-case menu text contrast');}
    if(clearInk){
      const result=await page.evaluate(async()=>{
       showPanel('avatars');const old=s.profileAvatar;chooseAvatar(8);
       const im=$('panel').querySelector('[data-action="chooseAvatar(8)"] img');await im.decode();
       const ordinary=$('panel').querySelector('.avatarTile:not(.primary) small'),selected=$('panel').querySelector('.avatarTile.primary small');
       const ink=getComputedStyle(ordinary).textShadow,selectedInk=getComputedStyle(selected).textShadow;
       const result={count:profileAvatars.length,width:im.naturalWidth,selected:s.profileAvatar,ink,selectedInk,grid:getComputedStyle($('panel')).getPropertyValue('--unified-ornament').trim()};
       chooseAvatar(old);closePanel();return result;
      });
      assert.equal(result.count,9);assert.equal(result.width,160);assert.equal(result.selected,8);assert.ok(result.ink.includes('rgb(3, 21, 14)')&&result.ink.split('rgb(').length>=7);assert.equal(result.selectedInk,'none');assert.equal(result.grid,'');
      console.log('PASS',name,'approved photo avatar and glyph-only contrast on 18% glass');
    }
    console.log('PASS',name,'uniform glass on home, all 16 panels and confirmation',JSON.stringify(report));
   }
   // Shell injects update-ui.js and its legacy CSS after the signed game loads.
   if(await page.evaluate(()=>document.documentElement.innerHTML.includes('Penguin Games: clear shell updater'))){
    const result=await page.evaluate(()=>{
     const style=document.createElement('style');
     style.textContent='#fishUpdateOverlay{background:#07110dbd}#fishUpdateCard{background:linear-gradient(145deg,#294c38ee,#102c20ee)}#fishUpdateCard:before{content:"";background-image:repeating-linear-gradient(45deg,#888 0px,transparent 2px)}#fishUpdateCard button{background:linear-gradient(145deg,#254632c9,#173325c4)}#fishUpdateCard button.primary{background:linear-gradient(160deg,#c2d59a,#8bad67)}#fishUpdateCard button.secondary{background:#102b2066}';
     const overlay=document.createElement('div');overlay.id='fishUpdateOverlay';overlay.className='open';
     const card=document.createElement('section');card.id='fishUpdateCard';card.innerHTML='<button>Додатково</button><button class="secondary">Назад</button><button class="primary">Оновити</button><input style="background:#102b20b0">';
     overlay.append(card);document.head.append(style);document.body.append(overlay);
     try{
      const read=e=>{const c=getComputedStyle(e);return {image:c.backgroundImage,color:c.backgroundColor,filter:c.backdropFilter||c.webkitBackdropFilter||'none'}};
      return {overlay:read(overlay),card:read(card),home:read(document.querySelector('#intro .homeCard')),ordinary:read(card.children[0]),secondary:read(card.children[1]),primary:read(card.children[2]),input:read(card.children[3]),pseudo:getComputedStyle(card,'::before').content};
     }finally{overlay.remove();style.remove()}
    });
    assert.equal(result.overlay.color,'rgba(0, 0, 0, 0)');assert.equal(result.overlay.image,'none');
    assert.deepEqual(result.card,result.home);assert.equal(result.pseudo,'none');
    for(const el of [result.ordinary,result.secondary,result.input]){assert.equal(el.image,'none');assert.equal(el.color,'rgba(20, 55, 42, 0.18)')}
    assert.notEqual(result.primary.image,'none');assert.notEqual(result.primary.image,result.card.image);
    console.log('PASS',name,'late-injected Android update dialog matches shared glass, no ornament or scrim');
   }
   if(await page.evaluate(()=>typeof Tackle3D.hitTest==='function')){
    const surfaces=await page.evaluate(()=>[document.querySelector('#intro .homeCard'),$('panel')].map(el=>{const c=getComputedStyle(el);return [c.backgroundImage,c.backgroundAttachment,c.getPropertyValue('--unified-ornament').trim()]}));
    for(const [image,attachment,grid] of surfaces){assert.ok(!image.includes('url(')&&image.includes('linear-gradient'),image);assert.ok(!attachment.includes('local'));assert.equal(grid,'')}
    for(const mode of ['float','spin','feeder']){
     const outcome=await page.evaluate(mode=>{
      if(modal)closePanel();if(phase!=='idle')idle('');s.spinMode=mode==='spin';s.feederMode=mode==='feeder';render();lastRigLayoutKey='';drawRig();
      const route=Tackle3D.debug().route,r=$('scene').getBoundingClientRect();if(!route)return {missing:true};
      const [px,py]=route.button;const hit=Tackle3D.hitTest(px,py,rigGeometry),before=[x,y,phase];
      $('scene').dispatchEvent(new PointerEvent('pointerdown',{clientX:r.left+px,clientY:r.top+py,pointerType:'touch',pointerId:19,isPrimary:true,button:0,bubbles:true,cancelable:true}));
      let free=false;for(let j=1;j<9;j++)for(let i=1;i<9;i++)if(waterAt(i/10,j/10)&&!Tackle3D.hitTest(i*r.width/10,j*r.height/10,rigGeometry))free=true;
      return {hit,unchanged:x===before[0]&&y===before[1]&&phase===before[2],free};
     },mode);
     assert.deepEqual(outcome,{hit:true,unchanged:true,free:true},name+' '+mode);
    }
    console.log('PASS',name,'grid-free menu and projected tackle hit rejection');
   }
   if(await page.evaluate(()=>typeof groupedKeepnetRows==='function')){
    await page.evaluate(()=>{window.keepnetTouchOriginal=s.bag;s.bag=[{id:0,w:.35},{id:0,w:.38},{id:0,w:.5},{id:1,w:.75}];showPanel('quicknet')});
    const group=page.locator('details.netSpecies[data-species="0"]');
    assert.equal(await page.locator('details.netSpecies').count(),2);
    assert.equal(await group.locator('.netIndividual:visible').count(),0);
    await group.locator('summary').tap();await page.waitForFunction(()=>document.querySelector('details.netSpecies[data-species="0"] .netIndividual'));assert.equal(await group.locator('.netIndividual:visible').count(),3);
    await group.locator('summary').tap();assert.equal(await group.locator('.netIndividual:visible').count(),0);
    if(await page.evaluate(()=>typeof netIndividualMarkup==='function'))await page.waitForFunction(()=>document.querySelectorAll('.netIndividual').length===0);
    await page.evaluate(()=>{s.bag=window.keepnetTouchOriginal;closePanel()});
    console.log('PASS',name,'grouped keepnet native touch disclosure');
   }
   const css=await page.evaluate(()=>{const e=$('msg'),c=getComputedStyle(e),r=getComputedStyle($('reel'));const f=document.createElement('textarea');$('app').append(f);const editable=getComputedStyle(f).userSelect;f.remove();return [c.userSelect,c.webkitUserSelect,r.touchAction,editable]});
   assert.ok(css[0]==='none'||css[1]==='none',name+' selection style '+css);
   assert.equal(css[2],'none');assert.equal(css[3],'text');
   for(const type of ['selectstart','contextmenu','dragstart'])assert.equal(await page.evaluate(type=>$('msg').dispatchEvent(new Event(type,{bubbles:true,cancelable:true})),type),false);
   for(const mode of ['float','spin','feeder']){
    for(let repeat=0;repeat<2;repeat++){
     await page.evaluate(mode=>{
      if(modal)closePanel();if(phase!=='idle')idle('');s.spinMode=mode==='spin';s.feederMode=mode==='feeder';render();
      target=fish.find(f=>f.permit!=='trash'&&Number.isFinite(f.avg)&&f.avg>0);weight=Math.min(.15,target.avg);x=.5;y=.60;castHabitat=bottomAt(x,y);phase='bite';biteAt=performance.now();syncBiteHUD();deferFishingRig();
     },mode);
     await page.locator('#reel').waitFor({state:'visible'});
     const before=await page.evaluate(()=>{const el=$('reel');el.dispatchEvent(new PointerEvent('pointerdown',{pointerType:'touch',pointerId:7,isPrimary:true,button:0,bubbles:true,cancelable:true}));return {phase,hold,remaining:fightMotion?.remaining}});
     assert.equal(before.phase,'fight');assert.equal(before.hold,true);assert.ok(Number.isFinite(before.remaining));
     // Verify the live game advances while held, rather than just the button animation.
     await page.waitForFunction(initial=>phase==='fight'&&Number.isFinite(fightMotion?.remaining)&&Math.abs(fightMotion.remaining-initial)>0.00001,before.remaining,{timeout:5000});
     if(noReelOverlay){const line=await page.evaluate(()=>{updateFloatRig(performance.now());return {absent:!$('tackleReelLead'),active:$('app').classList.contains('tackleUnifiedActive'),path:$('tackleUnifiedPath')?.getAttribute('d')||'',water:$('thread').getAttribute('d')||''}});assert.ok(line.absent&&line.active&&line.path.length>0&&line.water.includes('C')&&line.path.endsWith(line.water.slice(line.water.indexOf('C'))),name+' '+mode+' line overlay regression');}
     if(reelOcclusion){const occlusion=await page.evaluate(()=>{const a=$('tackleRearLayer'),b=$('tackle3dCanvas'),c=$('tackleUnifiedPath'),r=$('tackleRearSpan'),style=getComputedStyle(c);return {behind:a.nextElementSibling===b&&b.nextElementSibling===$('tackleGuideLayer'),visible:getComputedStyle(r).visibility==='visible',offset:parseFloat(style.strokeDashoffset),dash:style.strokeDasharray.split(/[, ]+/).map(parseFloat)}});assert.ok(occlusion.behind&&occlusion.visible&&occlusion.offset<0&&Math.abs(occlusion.dash[1]+occlusion.offset)<.003,name+' '+mode+' reel occlusion '+JSON.stringify(occlusion));}
     await page.evaluate(repeat=>{const el=repeat?$('reel'):window;el.dispatchEvent(new PointerEvent(repeat?'lostpointercapture':'pointercancel',{pointerType:'touch',pointerId:7,isPrimary:true,bubbles:true}))},repeat);
     assert.equal(await page.evaluate(()=>hold),false);
     await page.evaluate(()=>{$('reel').dispatchEvent(new PointerEvent('pointerdown',{pointerType:'touch',pointerId:8,isPrimary:true,button:0,bubbles:true,cancelable:true}))});
     assert.equal(await page.evaluate(()=>hold),true);
     await page.evaluate(()=>window.dispatchEvent(new PointerEvent('pointerup',{pointerType:'touch',pointerId:8,isPrimary:true,bubbles:true})));
     assert.equal(await page.evaluate(()=>hold),false);
     await page.evaluate(()=>idle(''));
    }
   }
   if(candidateSource.includes('Layered rain v1'))await require('./test_layered_rain.cjs').verifyRain(page,[0,2,19],name,'/tmp/night-visual');
   if(candidateSource.includes('Fine rain and night tackle v1')){
    const audit=await page.evaluate(()=>{
     const saved={loc:s.loc,minutes:s.minutes},rows=[];
     const ids=['rod','tackle3dCanvas','tackleGuidePath','tackleUnifiedPath','tackleRearSpan','thread','floatRig'];
     try{
      if(modal)closePanel();s.loc=0;refreshScene();
      for(const minutes of [720,120]){
       s.minutes=minutes;applyLighting();
       const styles=Object.fromEntries(ids.map(id=>{const c=getComputedStyle($(id));return [id,{filter:c.filter,opacity:c.opacity,strokeWidth:c.strokeWidth,visibility:c.visibility}]}));
       rows.push({minutes,styles,profile:WaterFX.debug().rainProfile});
      }
     }finally{s.loc=saved.loc;s.minutes=saved.minutes;refreshScene();render()}
     return rows;
    });
    const [day,night]=audit.map(x=>x.styles);
    const brightness=x=>Number(/brightness\(([^)]+)\)/.exec(x.filter)?.[1]);
    for(const id of ['rod','tackle3dCanvas']){
     assert.ok(Math.abs(brightness(day[id])-1)<.001,JSON.stringify(day[id]));
     assert.ok(Math.abs(brightness(night[id])-.49)<.001,JSON.stringify(night[id]));
    }
    for(const id of ['tackleGuidePath','tackleUnifiedPath','tackleRearSpan','thread']){
     assert.ok(Math.abs(brightness(day[id])-1)<.001,JSON.stringify(day[id]));
     assert.ok(Math.abs(brightness(night[id])-.85)<.001,JSON.stringify(night[id]));
     assert.equal(day[id].opacity,night[id].opacity);assert.equal(day[id].strokeWidth,night[id].strokeWidth);
    }
    assert.equal(day.floatRig.filter,night.floatRig.filter);
    assert.deepEqual(audit[0].profile,[{length:8,width:.70},{length:14,width:1.05},{length:23,width:1.50}]);
    console.log('PASS',name,'fine rain, subtle night tackle and unified line shading, daylight and float unaffected');
   }
   assert.deepEqual(errors,[]);console.log('PASS',name,'selection, editable fields, repeat reel touch, live fight movement, cancellation, capture loss and release');
  }finally{await browser.close()}
 }
})().catch(e=>{console.error(e);process.exit(1)});
