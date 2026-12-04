const {chromium}=require('/tmp/fish-tests/node_modules/playwright');
const assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
const {pathToFileURL}=require('node:url');
const path=require('node:path');
(async()=>{
  const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
  try {
    const page=await browser.newPage({viewport:{width:393,height:852},hasTouch:true,isMobile:true,deviceScaleFactor:1});
    const errors=[];page.on('pageerror',e=>errors.push(e.message));
    await page.goto(pathToFileURL('/tmp/fish-candidate/game.html').href,{waitUntil:'load',timeout:90000});
    await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:20000});
    const report=await page.evaluate(async()=>{
      const ok=(v,msg)=>{if(!v)throw Error(msg)};
      const result={locations:0,floatCasts:0,spinCasts:0,feederCasts:0,menus:0,weightChecks:0,fishSpecies:fish.length,cacheMs:null};
      s.started=true;$('intro').style.display='none';if(modal)closePanel();
      s.xp=xpThreshold(100);s.money=10000000;s.bait=Object.fromEntries(baits.map(([n])=>[n,1000]));
      for(const k of Object.keys(gear)){s.owned[k]=gear[k].map((_,i)=>i);s.items[k]=0;s.wear[k]=100;s.condition[k]={}}
      s.spinOwned=spinRods.map((_,i)=>i);s.spinWear=spinRods.map(()=>100);s.spinKit={reel:1,line:1};s.lureStock=spinLures.map(()=>100);
      s.feederOwned=feederRods.map((_,i)=>i);s.feederWear=feederRods.map(()=>100);s.basketOwned=baskets.map((_,i)=>i);s.feederKit={reel:1,line:1,hook:1};s.groundbait=feeds.map(()=>1000);
      s.feederMode=false;s.spinMode=false;render();
      if(typeof clockPeriod==='function'){
        const previous=s.minutes;
        try{
          const fixtures=[[0,'Ніч'],[239,'Ніч'],[240,'Світанок'],[359,'Світанок'],[360,'Ранок'],[460,'Ранок'],[719,'Ранок'],[720,'День'],[1079,'День'],[1080,'Вечір'],[1275,'Вечір'],[1439,'Вечір']];
          for(const [min,label] of fixtures){
            ok(clockPeriod(min)===label,'Clock period '+min);
            s.minutes=min;render();
            ok($('clock').textContent.split(' · ')[1]===label,'Visible clock label '+min+' '+$('clock').textContent);
          }
          ok(clockPeriod(1440)==='Ніч'&&clockPeriod(-1)==='Вечір','Clock wraparound');
          ok(lightState(460).label==='День'&&lightState(460).w.day===1,'Original morning lighting phase preserved');
          ok(lightState(1275).label==='Ніч'&&lightState(1275).w.night===1,'Original night lighting phase preserved');
          console.log('PASS civil clock labels at 12 boundaries, visible HUD and unchanged physical lighting');
        }finally{s.minutes=previous;render()}
      }
      if(typeof orderProgressMarkup==='function'){
        const oldBag=s.bag,oldOrder=s.orderState,oldXP=s.xp,oldLoc=s.loc,oldFilter=orderFilter;
        const oldPending=pending,oldPendingSave=s.pendingCatch,oldModal=modal;
        const notices=[],originalQueue=queueOrderToast;
        try{
          s.xp=xpThreshold(100);s.loc=0;s.bag=[];s.orderState={catalogVersion:2,active:[],completed:0,counts:{}};
          const zero=orderCatalog[0],mix=orderCatalog[24],per=orderCatalog[8];
          ok(validOrder(zero)&&validOrder(mix)&&validOrder(per),'Fixture order validity');
          queueOrderToast=(...args)=>notices.push(args);
          s.bag=[{id:0,w:1.9}];
          let q=orderSelection(zero);
          ok(!q.ready&&q.goal-q.progress===100,'Weight remaining uses exact grams');
          ok(orderCard(zero).includes('Не вистачає: 0,100 кг'),'Visible deficit for unaccepted weight order');
          let before=readyOrderIds(0);s.bag.push({id:0,w:.1});
          const newly=orderReadyToasts(before,0);
          ok(newly.includes(0)&&notices.length===1&&notices[0][3].includes(0),'Unaccepted ready toast on threshold');
          before=readyOrderIds(0);s.bag.push({id:0,w:.2});
          ok(!orderReadyToasts(before,0).length&&notices.length===1,'No repeat for already ready');
          ok(orderCard(zero).includes('Достатньо риби в садку'),'Unaccepted ready card');
          s.bag=[{id:0,w:.2},{id:0,w:.3},{id:1,w:.2}];
          q=orderSelection(mix);
          ok(!q.ready&&q.parts.map(p=>p.have).join(',')==='2,1,0','Mixed species progress');
          const mixed=orderProgressMarkup(mix,q);
          ok(mixed.includes(fish[1].n+': 1/2 шт.')&&mixed.includes(fish[2].n+': 0/2 шт.'),'Mixed progress visible');
          s.bag.push({id:1,w:.3},{id:2,w:.2});
          before=readyOrderIds(2);s.bag.push({id:2,w:.3});
          ok(orderReadyToasts(before,2).includes(24),'Mixed order ready after last species');
          s.bag=[{id:3,w:7.999}];
          ok(!readyOrderIds().has(8)&&orderProgressMarkup(per,orderSelection(per)).includes('Не вистачає: 1 шт.'),'Minimum fish weight enforced');
          s.bag.push({id:3,w:8});ok(readyOrderIds().has(8),'Minimum weight exact boundary');
          s.xp=xpThreshold(1);ok(!readyOrderIds().has(8)&&!orderCard(per).includes('Достатньо риби в садку'),'Locked order never advertised');
          s.xp=xpThreshold(100);s.bag=[{id:0,w:2}];orderFilter=-1;
          ok(ordersPanel().includes('Достатньо риби для замовлень: 1'),'Live ready summary');
          showPanel('orders');const money=s.money;acceptOrder(0);
          ok(s.orderState.active.includes(0)&&s.bag.length===1&&s.money===money,'Accept does not consume fish or reward');
          const n=notices.length;ok(orderReadyToasts(readyOrderIds(0),0).length===0&&notices.length===n,'Accept does not repeat readiness');
          closePanel();s.bag=[];before=readyOrderIds(0);s.bag.push({id:0,w:2});ok(orderReadyToasts(before,0).includes(0),'Readiness re-arms when stock falls');
          console.log('PASS order readiness before accepting, exact weight and mix deficits, minimum weight, locked levels, edge-only notifications');
        }finally{
          queueOrderToast=originalQueue;s.bag=oldBag;s.orderState=oldOrder;s.xp=oldXP;s.loc=oldLoc;orderFilter=oldFilter;pending=oldPending;s.pendingCatch=oldPendingSave;
          if(modal)closePanel();if(oldModal)showPanel(oldModal);resetAchievementToasts();save();render();
        }
      }
      if(typeof syncActiveOrdersHUD==='function'){
        // Exact reference comparison with the original map/filter selector.
        const originalSelector=(function(o){const pool=id=>s.bag.map((c,i)=>({...c,i})).filter(c=>c.id===id&&Number.isFinite(c.w)&&c.w>0&&c.w>=(o.min||0)).sort((a,b)=>(a.w>=fish[id].trophy)-(b.w>=fish[id].trophy)||a.w-b.w||a.i-b.i);let selected=[],grams=0,progress=0,goal=0,parts=[];if(o.mix){for(const [id,count] of o.mix){const picked=pool(id).slice(0,count);selected.push(...picked);progress+=picked.length;goal+=count;parts.push({id,count,have:picked.length})}grams=selected.reduce((a,c)=>a+Math.round(c.w*1000),0)}else{goal=o.kg?Math.round(o.kg*1000):o.count;for(const c of pool(o.fish)){if((o.kg?grams:selected.length)>=goal)break;selected.push(c);grams+=Math.round(c.w*1000)}progress=o.kg?grams:selected.length}return {selected,progress,goal,ready:progress>=goal,grams,parts,value:selected.reduce((a,c)=>a+marketValue(fish[c.id],c.w),0)}});
        const priorBag=s.bag;
        try{
          let comparisons=0;
          const fixtures=[[],[{id:0,w:1.999},{id:0,w:.001},{id:2,w:.2}],Array.from({length:103*6},(_,i)=>({id:i%103,w:Math.round(fish[i%103].trophy*[.1,.5,.999,1,1.1,2][Math.floor(i/103)]*1000)/1000}))];
          for(const bag of fixtures){s.bag=bag;for(const o of orderCatalog.filter(validOrder)){
            ok(JSON.stringify(orderSelection(o))===JSON.stringify(originalSelector(o)),'Optimized selector exact equivalence '+o.id);comparisons++;
          }}
          ok(comparisons>60,'All valid orders compared across fixtures');
        }finally{s.bag=priorBag}

        const old={bag:s.bag,orders:s.orderState,money:s.money,earned:s.earned,xp:s.xp,filter:orderFilter,phase};
        try{
          if(modal)closePanel();phase='idle';s.xp=xpThreshold(100);s.orderState={catalogVersion:2,active:[],completed:0,counts:{}};orderFilter=-1;
          s.bag=[{id:2,w:.1},{id:2,w:.12},{id:0,w:1.9}];save();render();
          const hud=$('activeOrdersHud'),list=$('activeOrdersList'),button=$('activeOrdersToggle');
          ok(hud.hidden&&list.hidden,'No orders means no button');
          showPanel('orders');ok(!$('panel').textContent.includes('Відстежувати завдання'),'Old tracking action removed');
          acceptOrder(1);acceptOrder(0);acceptOrder(24);closePanel();
          ok(!hud.hidden&&list.hidden&&button.getAttribute('aria-expanded')==='false','Accepted orders reveal collapsed button');
          button.click();ok(!list.hidden&&button.getAttribute('aria-expanded')==='true','Expand with actual button');
          const reference=getComputedStyle($('quickKeepnet'));
          for(const node of [button,list]){
            const style=getComputedStyle(node);
            for(const property of ['backgroundColor','borderTopColor','boxShadow','textShadow'])ok(style[property]===reference[property],'Orders HUD shares standard fishing glass '+property);
          }
          const row=i=>list.querySelector('[data-active-order="'+i+'"]');
          ok(list.querySelectorAll('.activeOrderMini').length===3,'All three active orders only');
          ok(row(1).querySelector('.activeOrderProgress').textContent==='2 шт. / 5 шт.','Count progress');
          ok(row(0).querySelector('.activeOrderProgress').textContent==='1,900 кг / 2,000 кг','Weight progress');
          ok(row(24).querySelector('.activeOrderDetails').textContent.includes(fish[2].n+' 2/2'),'Mixed progress');
          ok(!list.querySelector('[data-deliver-order]'),'No deliver buttons for incomplete orders');
          const cache=hud._orderCache,activeCache=hud._activeCache;syncActiveOrdersHUD();ok(cache===hud._orderCache&&activeCache===hud._activeCache,'Unchanged open list skips computation and filtering');
          save();syncActiveOrdersHUD();ok(cache===hud._orderCache&&activeCache===hud._activeCache,'Autosave does not invalidate unchanged HUD');
          const originalBag=s.bag;s.bag=[...originalBag.slice(0,-1),{id:0,w:1.8}];syncActiveOrdersHUD();
          ok(row(0).querySelector('.activeOrderProgress').textContent==='1,800 кг / 2,000 кг','Same-length bag replacement invalidates HUD');
          s.bag=originalBag;syncActiveOrdersHUD();
          ok(row(0).querySelector('.activeOrderProgress').textContent==='1,900 кг / 2,000 кг','Original bag restored');
          s.bag.push({id:2,w:.15},{id:2,w:.16},{id:2,w:.18});save();render();
          ok(row(1).querySelector('.activeOrderProgress').textContent==='✓ 5 / 5 шт.','Catch updates progress');
          phase='fight';syncBiteHUD();ok(hud.hidden,'HUD hides during fight');
          phase='idle';syncBiteHUD();ok(!hud.hidden&&!list.hidden,'Open state restored after fight');
          const readyButton=row(1).querySelector('[data-deliver-order="1"]');
          ok(readyButton&&readyButton.textContent==='Здати','Ready order has compact delivery button');
          const progressRow=row(1).querySelector('.activeOrderProgressRow'),meter=row(1).querySelector('.activeOrderMeter');
          ok(readyButton.parentElement===progressRow&&progressRow.contains(row(1).querySelector('.activeOrderProgress')),'Delivery button shares progress row');
          ok(readyButton.getBoundingClientRect().bottom<=meter.getBoundingClientRect().top&&readyButton.getBoundingClientRect().left>=row(1).querySelector('.activeOrderProgress').getBoundingClientRect().right,'Delivery button right of count above meter');
          const pay=orderSelection(orderCatalog[1]).value+orderCatalog[1].bonus,money=s.money,earned=s.earned,completed=s.orderState.completed;
          const beforePhase=phase;
          readyButton.click();await Promise.resolve();
          ok(!modal&&phase===beforePhase&&s.money===money+pay&&s.earned===earned+pay&&s.orderState.completed===completed+1&&s.orderState.counts[1]===1,'HUD delivers once with full rewards and no navigation');
          ok(s.bag.length===1&&!s.orderState.active.includes(1)&&!row(1)&&!row(24).querySelector('[data-deliver-order]'),'HUD removes delivered fish and refreshes overlapping orders');
          await deliverOrder(1,true);ok(s.money===money+pay,'Duplicate delivery blocked');
          button.click();ok(list.hidden,'Collapse');
          showPanel('orders');ok(getComputedStyle(hud).display==='none','Hidden in menus');
          cancelOrder(0);closePanel();button.click();
          ok(list.querySelectorAll('.activeOrderMini').length===1&&!!row(24),'Delivered and cancelled orders removed');
          showPanel('orders');cancelOrder(24);closePanel();ok(hud.hidden&&list.hidden,'Last order removed hides button and resets expansion');
          // Real HUD trophy transaction: cancel, then confirm, without switching menus.
          s.bag=[{id:3,w:Math.max(8,fish[3].trophy)}];save();render();showPanel('orders');acceptOrder(8);closePanel();button.click();
          const trophy=()=>row(8).querySelector('[data-deliver-order="8"]');
          const trophyMoney=s.money,trophyFish=s.bag[0],trophyPay=orderSelection(orderCatalog[8]).value+orderCatalog[8].bonus;
          ok(trophy()&&trophy().textContent==='Здати з трофеєм','Trophy label');
          trophy().click();ok(!!gameConfirmResolver&&$('gameConfirm').classList.contains('open'),'HUD opens original trophy confirmation');
          closeGameConfirm(false);await Promise.resolve();
          ok(!modal&&s.bag[0]===trophyFish&&s.money===trophyMoney&&s.orderState.active.includes(8),'Cancel preserves trophy and reward');
          trophy().click();closeGameConfirm(true);await Promise.resolve();
          ok(!modal&&s.bag.length===0&&s.money===trophyMoney+trophyPay&&hud.hidden&&list.hidden,'Confirmed HUD trophy delivery and last-order hiding');
          console.log('PASS active orders HUD: accepted-only, expand/collapse, counts/weight/mix, live changes, fight/menu hiding, direct delivery, shared stock, trophy cancel/confirm and duplicate prevention');
        }finally{
          if(gameConfirmResolver)closeGameConfirm(false);if(modal)closePanel();s.bag=old.bag;s.orderState=old.orders;s.money=old.money;s.earned=old.earned;s.xp=old.xp;orderFilter=old.filter;phase=old.phase;resetAchievementToasts();save();render();
        }
      }
      if(typeof sessionMaintenance==='function'){
        const previousBag=s.bag,previousFeed=s.feedSpots,previousClock=s.permitClock,previousMinutes=s.minutes;
        try{
          if(modal)closePanel();phase='idle';
          const source=thumbnail(fishSrc(0)),rig=terminalModel('float',0).src;
          const pin=menuImage(rig,true),url=menuImage(source);
          ok(pin.startsWith('blob:')&&url.startsWith('blob:')&&pin!==url,'Real reconstructible and pinned URLs');
          showPanel('ency');
          const panel=$('panel'),snapshot=panel.innerHTML;
          ok(!sessionMaintenance(true)&&panel.innerHTML===snapshot,'Do not touch open menus');
          closePanel();
          const state=JSON.stringify(s),cache=menuImageCache.size,stats=sessionResourceStats();
          ok(!sessionMaintenance(false,sessionPanelClosedAt+1000),'Delay normal reclamation');
          ok(sessionMaintenance(true),'Forced safe closed-panel reclamation');
          ok(panel.childElementCount===0&&previousPanelMarkup===null,'Closed menu DOM reclaimed');
          ok(JSON.stringify(s)===state,'Cleaner does not modify player state');
          ok(menuImageCache.size<cache&&sessionResourceStats().urls>stats.urls,'Unused blobs revoked');
          ok(!menuImageCache.has(source)&&menuImage(rig,true)===pin,'Pinned rig URL preserved');
          const restored=menuImage(source);
          ok(restored.startsWith('blob:')&&restored!==url,'Evicted thumbnail regenerates');
          const image=new Image();image.src=restored;await image.decode();ok(image.naturalWidth>0,'Regenerated thumbnail decodes');
          showPanel('ency');ok(panel.childElementCount>0,'Closed menu reconstructs');
          const confirmation=openGameConfirm('Test');ok(!sessionMaintenance(true),'Confirmation prevents cleanup');closeGameConfirm(false);await confirmation;closePanel();
          phase='fight';ok(!sessionMaintenance(true),'Never clean during fighting');phase='idle';
          const valid={loc:s.loc,type:0,x:.5,y:.5,at:s.permitClock,until:s.permitClock+20};
          s.feedSpots=[{...valid,until:s.permitClock+1},valid];
          advanceGameTime(1);ok(s.feedSpots.length===1&&s.feedSpots[0]===valid,'Only expired bait zones pruned');
          console.log('PASS session maintenance: safe timing, closed DOM reclamation, pinned rig, rebuilt thumbnails, modal/fight protection, unchanged player state, expired feed zones');
        }finally{s.bag=previousBag;s.feedSpots=previousFeed;s.permitClock=previousClock;s.minutes=previousMinutes;phase='idle';if(modal)closePanel();save();render()}
      }
      const findPoint=(maxDistance=Infinity)=>{
        const rect=$('scene').getBoundingClientRect();
        if(typeof Tackle3D.hitTest==='function'){lastRigLayoutKey='';drawRig();}
        for(let yy=.86;yy>.10;yy-=.03)for(let xx=.15;xx<.86;xx+=.045)if(waterAt(xx,yy)&&(typeof floatCastAllowed!=='function'||spinning()||feeder()||floatCastAllowed(xx,yy))&&castDistance(xx,yy)<=maxDistance&&(typeof Tackle3D.hitTest!=='function'||!Tackle3D.hitTest(xx*rect.width,yy*rect.height,rigGeometry)))return [xx,yy];
        throw Error('No cast point at location '+s.loc);
      };
      const tap=pt=>{const r=$('scene').getBoundingClientRect();$('scene').dispatchEvent(new PointerEvent('pointerdown',{clientX:r.left+pt[0]*r.width,clientY:r.top+pt[1]*r.height,isPrimary:true,pointerId:1,bubbles:true,cancelable:true}))};
      for(let i=0;i<locs.length;i++){
        if(phase!=='idle')idle('');if(modal)closePanel();s.spinMode=s.feederMode=false;travel(i);ok(s.loc===i,'Travel '+i);result.locations++;
        const pt=findPoint(),h=bottomAt(...pt);ok(Number.isFinite(h.depth)&&h.depth>0,'Depth '+i);populationSchools();
        if(typeof floatCastAllowed==='function'){ok(floatCastAllowed(...pt),'Valid cast zone '+i);const r=$('scene').getBoundingClientRect();let far=null;for(let yy=.12;yy<.85&&!far;yy+=.015)for(let xx=.15;xx<.85;xx+=.05)if(waterAt(xx,yy)&&!floatCastAllowed(xx,yy)&&!Tackle3D.hitTest(xx*r.width,yy*r.height,rigGeometry)){far=[xx,yy];break;}if(far){const stock=s.bait[s.selected];tap(far);ok(phase==='idle'&&s.bait[s.selected]===stock,'Far cast must not consume bait '+i);result.farRejected=(result.farRejected||0)+1;}}
        for(const [n] of baits){s.selected=n;const w=floatWeights(h,s.depth);ok(Number.isFinite(w.quality)&&w.pool.every(v=>Number.isFinite(v[1])&&v[1]>=0),'Float weights '+i+' '+n);result.weightChecks++}
        const bait=baits.find(([n])=>{s.selected=n;return currentBaitPool().length>0});ok(bait,'No local bait '+i);s.selected=bait[0];
        let stock=s.bait[s.selected];tap(pt);ok(phase==='wait','Float cast '+i+' '+notice);ok(s.bait[s.selected]===stock-1,'Bait debit '+i);result.floatCasts++;idle('');
        s.spinMode=true;s.spinRod=5;
        const l=spinLures.findIndex((_,j)=>lureFits(j)&&lurePools[parentWater(s.loc)][j].length);
        if(l>=0){s.lureIndex=l;render();tap(findPoint());ok(phase==='spin','Spin cast '+i+' '+notice);if(typeof starterLineMotion!=='undefined'&&'mode' in starterLineMotion){await new Promise(requestAnimationFrame);updateFloatRig(performance.now());const p=$('tackleUnifiedPath'),debug=Tackle3D.debug(),r=debug.route,water=$('thread').getAttribute('d'),d=p?.getAttribute('d')||'',active=$('app').classList.contains('tackleUnifiedActive');ok(active&&p&&(d.match(/M/g)||[]).length===1&&r?.apertureContacts?.length===8&&d.endsWith(water.slice(water.indexOf('C'))),'Unified spin cast '+i+' '+JSON.stringify({active,phase,backend:debug.backend,mode:debug.mode,failed:debug.failed,tip:r?.tip,contacts:r?.apertureContacts?.length,water,d}));}hold=true;spinMotion.remaining=.01;spinTick(performance.now()+100);ok(['idle','bite'].includes(phase),'Spin completion '+i);result.spinCasts++;idle('')}
        s.spinMode=false;s.feederMode=true;s.feederRod=0;s.basket=baskets.findIndex((_,j)=>basketFits(j,0));s.feedMix=0;render();
        const fp=findPoint(14+feederRods[s.feederRod][2]*.38);const g=s.groundbait[s.feedMix],b=s.bait[s.selected];tap(fp);ok(phase==='wait','Feeder cast '+i+' '+notice);if(typeof starterLineMotion!=='undefined'&&'mode' in starterLineMotion){await new Promise(requestAnimationFrame);updateFloatRig(performance.now());const p=$('tackleUnifiedPath'),debug=Tackle3D.debug(),r=debug.route,water=$('thread').getAttribute('d'),d=p?.getAttribute('d')||'',active=$('app').classList.contains('tackleUnifiedActive');ok(active&&p&&(d.match(/M/g)||[]).length===1&&r?.apertureContacts?.length===10&&d.endsWith(water.slice(water.indexOf('C'))),'Unified feeder cast '+i+' '+JSON.stringify({active,phase,backend:debug.backend,mode:debug.mode,failed:debug.failed,tip:r?.tip,contacts:r?.apertureContacts?.length,water,d}));}ok(s.bait[s.selected]===b-1&&s.groundbait[s.feedMix]===g-baskets[s.basket][2],'Feeder debit '+i);result.feederCasts++;idle('');s.feederMode=false;render();
      }
      s.spinMode=s.feederMode=false;travel(0);
      for(const name of ['menu','loc','shop','gear','settings','records','orders','achievements','medals','avatars','ency','faq','saves','quicknet','feedQuick','waterTools']){
        showPanel(name);ok(modal===name&&$('panel').textContent.trim().length>0,'Panel '+name);result.menus++;closePanel();
      }
      if(typeof showClipboardSaveExport==='function'){
        showPanel('saves');
        ok($('panel').textContent.includes('Копіювати збереження'),'Save export button');
        const before=JSON.stringify(s);
        const button=$('panel').querySelector('[data-action="showClipboardSaveExport()"]');
        ok(button&&!button.disabled,'Save export button enabled');
        button.click();
        ok(!!$('clipboardSaveText'),'Actual menu button opens export');
        ok($('clipboardSaveText').value===before,'Clipboard export contains complete current progress');
        $('clipboardSaveClose').click();ok(!$('clipboardSaveExport')&&JSON.stringify(s)===before,'Export does not mutate progress');closePanel();
      }
      for(const group of ['float','spin','feeder','common']){
        showPanel('shop');shopSetGroup(group);
        for(const [k] of shopGroups[group]){tab(k);ok($('panel').textContent.trim().length>0,'Shop '+group+' '+k);result.menus++}
        closePanel();
      }
      showPanel('shop');let n=baits.findIndex(q=>q[0]!=='Хробак');let name=baits[n][0],cash=s.money,stock=s.bait[name],price=shopPrice(baits[n][1]*10);buyBait(n);ok(s.money===cash-price&&s.bait[name]===stock+10,'Bait purchase');closePanel();
      const hasDigCap=typeof floatCastAllowed==='function';if(hasDigCap)s.bait['Хробак']=20;let worms=s.bait['Хробак'];dig();ok(s.bait['Хробак']===worms+5,'Digging');
      if(!$('digWorms').getAttribute('aria-label').includes('15 ігрових хвилин')){
        const initial={minutes:s.minutes,clock:s.permitClock,worms:s.bait['Хробак']};
        const permitName=Object.keys(permitPlans)[0],previous=s.permitUntil[permitName];
        s.permitUntil[permitName]=s.permitClock+180;
        const remaining=permitRemaining(permitName);
        for(let i=0;i<5;i++)dig();
        ok(s.bait['Хробак']===initial.worms+25,'Five digs give 25 worms');
        ok(s.minutes===initial.minutes,'Digging must not skip game time');
        ok(s.permitClock===initial.clock&&permitRemaining(permitName)===remaining,'Digging must not consume permit validity');
        if(previous===undefined)delete s.permitUntil[permitName];else s.permitUntil[permitName]=previous;
        if(hasDigCap){s.bait['Хробак']=48;dig();ok(s.bait['Хробак']===50,'Partial dig capped at 50');dig();ok(s.bait['Хробак']===50,'No dig above 50');s.bait['Хробак']=51;dig();ok(s.bait['Хробак']===(typeof capWormInventory==='function'?50:51),'Existing stock respects inventory policy');s.bait['Хробак']=49;dig();ok(s.bait['Хробак']===50,'Dig again when stock falls');}
        save();
        if(typeof capWormInventory==='function'){
          const previousStock={...s.bait};
          const old={...s,bait:{...s.bait,'Хробак':1000,'Опариш':321}};
          for(const forced of [true,false]){
            const restored=parseImportedSave(JSON.stringify(old),forced);
            ok(restored.bait['Хробак']===50&&restored.bait['Опариш']===321,'Legacy and manual save import: 1000 -> 50, other bait unchanged');
          }
          for(const [value,expected] of [[0,0],[1,1],[49,49],[50,50],[51,50],[1000,50],[-2,0],[49.8,49],['1000',50],['invalid',0]]){
            const q={bait:{'Хробак':value,'Опариш':321}};
            ok(capWormInventory(q)===expected&&q.bait['Опариш']===321,'Worm cap boundary '+value);
          }
          s.bait['Хробак']=1000;s.bait['Опариш']=321;save();
          ok(s.bait['Хробак']===50&&s.bait['Опариш']===321,'Runtime/save cap');
          const stored=JSON.parse(localStorage.getItem(SAVE_KEY));
          ok(stored.bait['Хробак']===50&&stored.bait['Опариш']===321,'Persisted local cap');
          s.bait=previousStock;save();
          console.log('PASS strict worm inventory cap, migration, import, persistence and other bait preservation');
        }
        console.log('PASS digging grants worms without skipping time or consuming permits');
      }
      if(typeof retrieveDistance==='function'){
        ok(retrieveDistance(.5,.70,.5,.74)<2,'Near shore distance');ok(retrieveDistance(.5,.40,.5,.85)>18,'Far shore distance');ok(retrieveDistance(.5,.7,.5,.7)===.5,'Bounded zero length route');
        const old=s.profileAvatar;showPanel('avatars');ok(profileAvatars.length===9&&document.querySelectorAll('.avatarTile').length===9,'Nine portraits');chooseAvatar(8);ok(s.profileAvatar===8&&parseImportedSave(JSON.stringify(s)).profileAvatar===8,'New otter selection persists');const im=$('panel').querySelector('[data-action="chooseAvatar(8)"] img');await im.decode();ok(im.naturalWidth===(getComputedStyle($('panel')).getPropertyValue('--menu-ink-shadow').trim()?160:320),'Otter portrait decoded');s.profileAvatar=old;closePanel();console.log('PASS shore distance and ninth profile portrait');
      }
      const oldMoney=s.money,oldXP=s.xp,oldLoc=s.loc;save();await autoSaveWrite;
      const parsed=parseImportedSave(JSON.stringify(s));ok(parsed.money===oldMoney&&parsed.xp===oldXP&&parsed.loc===oldLoc,'Save roundtrip');
      let malformed=false;try{parseImportedSave('<html>bad</html>')}catch(_){malformed=true}ok(malformed,'Bad import rejection');
      const pt=findPoint();x=pt[0];y=pt[1];fightPathCache=[];const t0=performance.now();prepareFightMotion();const first=JSON.stringify(fightMotion.to),cold=performance.now()-t0;
      const t1=performance.now();for(let i=0;i<100;i++){prepareFightMotion();ok(JSON.stringify(fightMotion.to)===first,'Cached route differs')}const warm=(performance.now()-t1)/100;result.cacheMs={cold,warm};
      fightMotion=null;render();
      for(const g of ['auto','eco','high']){s.graphics=g;WaterFX.invalidate();render()}s.graphics='auto';
      save();await autoSaveWrite;
      s.minutes=720;result.rosMasks=[];
      for(const i of [0,5,6,7]){travel(i);await WaterFX.whenReady();WaterFX.draw(.04);const d=WaterFX.debug();ok(d.leafActive&&!d.leafFailed&&d.leafPixels>0&&d.leafBands>0,'Ros leaves '+i+' '+JSON.stringify(d));result.rosMasks.push({i,pixels:d.leafPixels,bands:d.leafBands});}
      travel(1);await WaterFX.whenReady();WaterFX.draw(.04);ok(!WaterFX.debug().leafActive,'Leaves leaked to another water');travel(0);await WaterFX.whenReady();save();await autoSaveWrite;
      const samples=WaterFX.currentSample(10),later=WaterFX.currentSample(11);for(let i=0;i<samples.length;i++){const a=samples[i],b=later[i],delta=((b.x-a.x)%a.span+a.span)%a.span;ok(a.velocity>0&&Math.abs(delta-a.velocity)<.0001,'Current direction '+i);ok(a.velocity<=12.1*WaterFX.debug().ratio,'Current speed '+i)}result.directionChecks=samples.length;
      return result;
    });
    console.log('FULL_REGRESSION',JSON.stringify(report));
    if(report.farRejected!==undefined)assert.ok(report.farRejected>=15,'Far water rejected across locations');
    assert.equal(report.directionChecks,26);assert.equal(report.rosMasks.length,4);assert.equal(report.locations,20);assert.equal(report.floatCasts,20);assert.equal(report.feederCasts,20);assert.ok(report.spinCasts>=1);assert.ok(report.menus>=16);
    await page.evaluate(()=>{goHome();s.minutes=720;WaterFX.invalidate()});await page.waitForTimeout(250);
    const t0=await page.evaluate(()=>WaterFX.debug().animationTime);
    await page.waitForTimeout(450);assert.ok(await page.evaluate(t=>WaterFX.debug().animationTime>t+.1,t0),'Home animation advances');
    assert.deepEqual(await page.evaluate(()=>[...document.querySelectorAll('#homegrid [data-home]')].map(b=>b.dataset.home)),['loc','shop','gear','records','settings','saves']);
    assert.equal(await page.locator('#homeExit').count(),0);
    if(await page.evaluate(()=>typeof showClipboardSaveExport==='function')){
      await page.evaluate(()=>{if(modal)closePanel();$('intro').style.display='none';showPanel('saves')});
      await page.locator('#panel [data-action="showClipboardSaveExport()"]').tap();
      await page.locator('#clipboardSaveText').waitFor({state:'visible'});
      await page.locator('#clipboardSaveClose').tap();
      await page.evaluate(()=>{closePanel();goHome()});
    }
    await page.evaluate(()=>{window.testConfirm=openGameConfirm('Тест');});
    assert.equal(await page.locator('#gameConfirmCancel').isVisible(),true);await page.locator('#gameConfirmCancel').click();
    await page.evaluate(()=>{$('intro').style.display='none';showPanel('menu')});
    assert.equal(await page.locator('[data-action="requestGameExit()"]').count(),0);
    assert.ok(await page.evaluate(()=>!Object.prototype.hasOwnProperty.call(actions,'requestGameExit')));
    await page.evaluate(()=>{closePanel();goHome();save()});
    console.log('PASS animated home, menu order, exit controls absent, ordinary confirmation and save');
    await page.evaluate(()=>{$('intro').style.display='none';if(modal)closePanel();s.spinMode=s.feederMode=false;travel(0);render()});
    async function forceBite(mode){
      await page.evaluate(mode=>{
        if(phase!=='idle')idle('');s.spinMode=mode==='spin';s.feederMode=mode==='feeder';render();
        const f=fish.find(f=>f.permit!=='trash'&&Number.isFinite(f.avg)&&f.avg>0);
        target=f;weight=Math.min(.15,f.avg);x=.5;y=.60;castHabitat=bottomAt(x,y);phase='bite';biteAt=performance.now();syncBiteHUD();deferFishingRig();
      },mode);
      await page.waitForTimeout(70);
      assert.ok(await page.locator('#reel').isVisible(),'Reel visible while biting '+mode);
      assert.equal(await page.locator('#msg').evaluate(el=>getComputedStyle(el).pointerEvents),'none');
      assert.equal(await page.locator('#bitePrompt').evaluate(el=>getComputedStyle(el).pointerEvents),'none');
    }
    for(const mode of ['float','spin','feeder']){
      await forceBite(mode);
      const r=await page.locator('#reel').boundingBox();assert.ok(r&&r.width>0&&r.height>0);
      assert.ok(await page.evaluate(([x,y])=>!!document.elementFromPoint(x,y)?.closest('#reel'),[r.x+r.width/2,r.y+r.height/2]),'Reel not covered '+mode);
      await page.mouse.move(r.x+r.width/2,r.y+r.height/2);await page.mouse.down();
      assert.ok(await page.evaluate(()=>phase==='fight'&&hold),'First reel press hooks and holds '+mode);
      await page.mouse.up();assert.ok(await page.evaluate(()=>!hold));
      await page.evaluate(()=>idle(''));
    }
    await forceBite('float');
    await page.touchscreen.tap(190,350);assert.ok(await page.evaluate(()=>phase==='fight'),'Real touch on water hooks');
    await page.evaluate(()=>idle(''));console.log('PASS three modes: visible reel, unblocked hit testing, first press hooks and holds, touch on water');
    for(const viewport of [{width:393,height:852},{width:360,height:640},{width:320,height:568},{width:430,height:932}]){
      await page.setViewportSize(viewport);await forceBite('float');
      await page.evaluate(()=>hook());await page.waitForTimeout(100);
      const layout=await page.evaluate(()=>{
        const p=$('bitePrompt'),a=p.getBoundingClientRect(),m=document.querySelector('.sideMeters').getBoundingClientRect(),top=$('top').getBoundingClientRect();
        const overlap=Math.max(0,Math.min(a.right,m.right)-Math.max(a.left,m.left))*Math.max(0,Math.min(a.bottom,m.bottom)-Math.max(a.top,m.top));
        let ref=$('quickKeepnet');while(ref&&ref!==$('app')){const c=getComputedStyle(ref);if(c.backgroundImage!=='none'||!['transparent','rgba(0, 0, 0, 0)'].includes(c.backgroundColor))break;ref=ref.parentElement;}if(!ref||ref===$('app'))ref=$('quickKeepnet');
        return {overlap,top:a.top,bottom:a.bottom,hudBottom:top.bottom,background:getComputedStyle(p).backgroundColor,reference:getComputedStyle(ref).backgroundColor};
      });
      assert.equal(layout.overlap,0,JSON.stringify({viewport,layout}));assert.equal(layout.background,layout.reference);assert.ok(layout.bottom<=viewport.height,JSON.stringify(layout));
      await page.evaluate(()=>idle(''));
    }
    console.log('PASS message placement and matched HUD transparency across four mobile viewports');
    await page.setViewportSize({width:360,height:640});
    await page.evaluate(()=>{if(modal)closePanel();s.xp=xpThreshold(4);showPanel('shop')});
    for(const group of ['float','spin','feeder','common']){
      await page.evaluate(g=>shopSetGroup(g),group);
      const rows=page.locator('#panel .shopCategory');
      const expected=await page.evaluate(g=>shopGroups[g].map(([k])=>k),group);
      assert.equal(await rows.count(),expected.length);
      assert.equal(await page.locator('#panel .shopCategory .thumbBox,#panel .shopCategory .gearThumb,#panel .shopCategory .shopCategoryFallback').count(),expected.length);
      assert.ok(!(await page.locator('#panel').innerText()).includes('Можна використати вже придбане спорядження.'));
      for(let i=0;i<expected.length;i++){
        await rows.nth(i).click();assert.equal(await page.evaluate(()=>shopTab),expected[i]);
        await page.locator('#panel .shopBack').click();assert.equal(await page.evaluate(()=>shopTab),'guide');
      }
    }
    assert.ok((await page.locator('#panel').innerText()).includes('Рівень 50'));
    assert.ok((await page.locator('#panel').innerText()).includes('Рівень 15'));
    await page.evaluate(()=>{closePanel();s.xp=xpThreshold(100);save()});
    console.log('PASS all four compact categories, clickable rows and back navigation, locked common categories');
    for(const mode of ['float','spin','feeder']){
      await page.evaluate(mode=>{
        if(modal)closePanel();s.feederMode=mode==='feeder';s.spinMode=mode==='spin';s.spinRod=0;s.feederRod=0;s.basket=baskets.findIndex((_,i)=>basketFits(i,0));s.feedMix=0;
        s.lureIndex=matchingLures(0)[0]??0;s.spinKit={reel:1,line:1};s.feederKit={reel:1,line:1,hook:1};
        showPanel('gear');modeRequest=null;drawPanel();
      },mode);
      assert.equal(await page.locator('.compactGearSummary').count(),1);
      const expected=await page.evaluate(()=>activeKeys().length+(spinning()||feeder()?1:0));
      assert.equal(await page.locator('.compactGearCard [role="meter"]').count(),expected);
      assert.ok(await page.locator('[data-gear-key="reel"]').isVisible());
      await page.locator('[data-gear-key="reel"]').click();
      assert.equal(await page.evaluate(()=>modal),'equip');
      await page.locator('#panel [data-action="showPanel(\'gear\')"]').last().click();
      assert.equal(await page.evaluate(()=>modal),'gear');
      await page.evaluate(()=>{setActiveWear('line',18);drawPanel()});
      assert.equal(await page.locator('[data-gear-key="line"] [role="meter"]').getAttribute('aria-valuenow'),'18');
      assert.equal(await page.locator('[data-gear-key="line"] .gearCondition.low').count(),1);
      const before=await page.evaluate(()=>({money:s.money,cost:repairCost()}));
      assert.ok(before.cost>0);
      await page.locator('.compactRepair [data-action="repair()"]').click();
      assert.ok(await page.evaluate(before=>s.money===before.money-before.cost&&activeWear('line')===100&&repairCost()===0,before));
      assert.equal(await page.locator('[data-gear-key="line"] [role="meter"]').getAttribute('aria-valuenow'),'100');
      await page.evaluate(()=>{setActiveWear('line',0);drawPanel()});
      assert.equal(await page.locator('[data-gear-key="line"] .gearCondition.broken').count(),1);
      await page.locator('.compactRepair [data-action="repair()"]').click();
      await page.evaluate(()=>closePanel());
    }
    await page.evaluate(()=>{s.feederMode=s.spinMode=false;showPanel('gear');magnetMode=true;drawPanel()});
    assert.equal(await page.locator('.compactGearCard').count(),3);
    assert.equal(await page.locator('.compactGearSummary [role="meter"]').count(),1);
    await page.evaluate(()=>{magnetLeave();closePanel();save()});
    console.log('PASS compact equipment in all three modes, selection navigation, damaged and broken condition bars, exact repair cost, magnet equipment');
    await page.setViewportSize({width:360,height:640});
    await page.evaluate(()=>{if(modal)closePanel();s.feederMode=s.spinMode=false;showPanel('shop');shopSetGroup('float');tab('reel')});
    assert.ok(await page.locator('.compareToggle').count()>1);
    const snapshot=await page.evaluate(()=>JSON.stringify(s));
    const current=await page.evaluate(()=>groupCurrent(shopGroup,shopTab));
    assert.equal(await page.locator('[data-action="toggleShopComparison('+current+')"]').count(),0);
    assert.equal(await page.locator('.rowActions .compareToggle').count(),await page.locator('.compareToggle').count());
    const candidate=current===1?2:1;
    await page.locator('.rowActions [data-action="toggleShopComparison('+candidate+')"]').click();
    assert.equal(await page.locator('.shopComparePanel').count(),1);
    assert.equal(await page.evaluate(()=>JSON.stringify(s)),snapshot);
    assert.ok((await page.locator('.shopComparePanel').innerText()).includes('Міцність комплекту після заміни'));
    assert.ok((await page.locator('.shopComparePanel').innerText()).includes('Обмежує:'));
    const metrics=await page.evaluate(()=>{const a=compareKit('float','reel',null),b=compareKit('float','reel',1);return {a,b,cap:cap()}});
    assert.equal(metrics.a.value,metrics.cap);
    if(await page.locator('.compareInstall').count()){await page.locator('.compareInstall').click();assert.equal(await page.evaluate(()=>s.items.reel),candidate);assert.equal(await page.locator('[data-action="toggleShopComparison('+candidate+')"]').count(),0)}
    await page.evaluate(()=>tab('line'));
    assert.equal(await page.locator('.shopComparePanel').count(),0);
    for(const [g,k] of [['spin','spin'],['spin','lures'],['feeder','feeder'],['feeder','baskets'],['common','keepnet'],['common','sonar']]){
      await page.evaluate(([g,k])=>{shopSetGroup(g);tab(k)},[g,k]);
      assert.ok(await page.locator('.compareToggle').count()>0,k);
      assert.equal(await page.locator('.rowActions .compareToggle').count(),await page.locator('.compareToggle').count(),k);
      const cur=await page.evaluate(()=>groupCurrent(shopGroup,shopTab));
      if(cur!==null)assert.equal(await page.locator('[data-action="toggleShopComparison('+cur+')"]').count(),0,k);
      await page.locator('.compareToggle').first().click();
      assert.equal(await page.locator('.shopComparePanel').count(),1,k);
    }
    await page.evaluate(()=>{closePanel();save()});
    console.log('PASS shop comparison across categories; read-only preview, actual strength, equip and navigation');
    if(require('node:fs').readFileSync('/tmp/fish-candidate/game.html','utf8').includes("gear[shopTab].map(([n,c,p],i)=>c===0?'':gearRow(")){
      const starterAudit=await page.evaluate(()=>{
        const original=JSON.stringify(s),rows=[];
        try{
          const init=fresh();
          for(const k of Object.keys(gear)){
            if(init.items[k]!==0||!init.owned[k].includes(0)||gear[k][0][1]!==0)throw Error('Starting inventory changed '+k);
          }
          for(const group of ['float','spin','feeder']){
            showPanel('shop');shopSetGroup(group);
            for(const [k] of shopGroups[group]){
              if(!gear[k])continue;
              tab(k);
              const names=[...$('panel').querySelectorAll('.gearRow .rowCopy strong')].map(e=>e.textContent.trim());
              const expected=gear[k].filter(v=>v[1]>0).map(v=>v[0]);
              if(JSON.stringify(names)!==JSON.stringify(expected))throw Error('Wrong shop rows '+group+'/'+k+' '+JSON.stringify(names));
              if($('panel').querySelector('[data-action="buyGear(0)"]'))throw Error('Starter purchase visible');
              rows.push({group,k,items:names.length});
            }
          }
          closePanel();s.spinMode=s.feederMode=false;
          for(const k of Object.keys(gear)){s.owned[k]=[0,1];s.items[k]=0;s.wear[k]=100}
          showPanel('gear');modeRequest=null;drawPanel();
          for(const k of Object.keys(gear)){
            const card=$('panel').querySelector('[data-gear-key="'+k+'"]');
            if(!card||!card.textContent.includes(gear[k][0][0]))throw Error('Starter gear missing from equipment '+k);
          }
          if(!$('panel').querySelector('[data-action="rescue()"]'))throw Error('Recovery action missing');
          return {rows,starterGearPreserved:true,recoveryPreserved:true};
        }finally{if(modal)closePanel();s=JSON.parse(original);render()}
      });
      assert.ok(starterAudit.rows.length>=5);
      console.log('PASS starter gear hidden only in shop',JSON.stringify(starterAudit));
    }
    if(require('node:fs').readFileSync('/tmp/fish-candidate/game.html','utf8').includes('const wrapped=new WeakSet();')){
      const recoveryAudit=await page.evaluate(()=>{
        const original=JSON.stringify(s);
        const ok=(v,msg)=>{if(!v)throw Error(msg)};
        try{
          if(modal)closePanel();s.loc=0;s.spinMode=s.feederMode=false;
          for(const k of Object.keys(gear)){s.owned[k]=[0,1];s.items[k]=1;s.wear[k]=43;s.condition[k]={0:27,1:43}}
          s.items.hook=0;s.owned.hook=[];s.wear.hook=0;
          s.wear.line=0;s.condition.line[1]=0;
          s.items.float=0;s.wear.float=0;s.condition.float[0]=0;
          const money=s.money,xp=s.xp,spin=JSON.stringify(s.spinKit),feeder=JSON.stringify(s.feederKit),bag=JSON.stringify(s.bag);
          showPanel('gear');rescue();
          for(const k of ['rod','reel'])ok(s.items[k]===1&&s.wear[k]===43&&s.condition[k][0]===27,'Healthy gear changed '+k);
          for(const k of ['hook','line','float'])ok(s.items[k]===0&&s.wear[k]===100&&s.condition[k][0]===100&&s.owned[k].filter(i=>i===0).length===1,'Missing/broken gear not rescued '+k);
          ok(s.owned.line.includes(1)&&s.condition.line[1]===0,'Broken purchased gear not preserved');
          ok(s.money===money&&s.xp===xp&&JSON.stringify(s.bag)===bag&&JSON.stringify(s.spinKit)===spin&&JSON.stringify(s.feederKit)===feeder,'Unrelated progress changed');
          const snapshot=JSON.stringify(s);rescue();ok(JSON.stringify(s)===snapshot,'Repeated recovery changed state');
          const other=locs.findIndex((_,i)=>!isRos(i));ok(other>=0,'No non-Ros test location');s.loc=other;s.wear.line=0;const away=JSON.stringify(s);rescue();ok(JSON.stringify(s)===away,'Recovery outside Ros');
          return true;
        }finally{if(modal)closePanel();s=JSON.parse(original);render();save()}
      });
      assert.equal(recoveryAudit,true);
      const backAudit=await page.evaluate(()=>{
        if(window.fishUpdateUI)throw Error('Unexpected native UI in browser test');
        let opened=false,closed=0,manual=0;
        const ui={back(){if(!opened)return false;opened=false;closed++;return true},open(){manual++;opened=true}};
        window.fishUpdateUI=ui;
        const nativeBack=()=>window.fishUpdateUI?window.fishUpdateUI.back():false;
        const idle=nativeBack();ui.open();const dialog=nativeBack();const second=nativeBack();
        window.fishUpdateUI=undefined;
        return {idle,dialog,second,closed,manual,opened};
      });
      assert.deepEqual(backAudit,{idle:true,dialog:true,second:true,closed:1,manual:1,opened:false});
      console.log('PASS selective starter recovery, preserved progress, idempotence, Ros restriction, Android Back and manual update menu');
    }
    const noShopLinks=async()=>assert.equal(await page.locator('#panel [data-action^="openFloatShop("],#panel [data-action^="openSpinShop("],#panel [data-action^="openFeederShop("],#panel [data-action^="openBasketShop("],#panel [data-action^="openSonarShop("],#panel [data-action^="openArtifactShop("],#panel [data-action^="openModeShop("]').count(),0);
    for(const g of ['float','spin','feeder','common']){
      await page.evaluate(g=>{showPanel('shop');shopSetGroup(g)},g);
      assert.equal(await page.locator('#panel [data-action="shopEquipMode()"]').count(),0);
      const tabs=await page.evaluate(g=>shopGroups[g].map(v=>v[0]),g);
      for(const k of tabs){await page.evaluate(k=>tab(k),k);assert.equal(await page.locator('#panel [data-action="shopEquipMode()"]').count(),0)}
    }
    await page.evaluate(()=>{s.spinMode=s.feederMode=false;showPanel('gear');modeRequest=null;drawPanel()});
    await noShopLinks();
    await page.locator('[data-gear-key="rod"]').click();await noShopLinks();assert.equal(await page.evaluate(()=>modal),'spinRodGear');
    await page.evaluate(()=>{s.sonarOwned=[0,1];s.sonarActive=0;showPanel('gear')});
    await page.locator('[data-gear-key="sonar"]').click();await noShopLinks();assert.equal(await page.evaluate(()=>modal),'ownedSonars');
    await page.locator('[data-action="equipSonar(1)"]').click();assert.equal(await page.evaluate(()=>s.sonarActive),1);
    await page.evaluate(()=>{s.spinMode=false;s.feederMode=true;showPanel('gear');modeRequest=null;drawPanel()});
    await noShopLinks();
    await page.locator('[data-gear-key="feeder"]').click();await noShopLinks();
    await page.evaluate(()=>{showPanel('gear');modeRequest=null;drawPanel();feederChoose(1)});
    await noShopLinks();assert.equal(await page.locator('#panel [data-action^="buyFeed("]').count(),0);
    await page.evaluate(()=>{closePanel();s.spinMode=s.feederMode=false;save()});
    console.log('PASS independent shop and equipment screens, owned sonar selection and feeder submenus');
    if(await page.evaluate(()=>gear.reel[0][0]==='Стартова безінерційна 1000')){
      const snapshot=await page.evaluate(()=>JSON.stringify(s));
      await page.evaluate(()=>{
        const ok=(v,m)=>{if(!v)throw Error(m)};
        ok(gear.reel.length===6&&gear.reel[0][1]===0&&gear.reel[0][2]===2,'Starter reel price and strength');
        ok(requiredLevel('reel',0)===1&&gearTraits.reel[0]===0,'Starter level and drag unchanged');
        ok(rigReelTextures[0].body!==rigReelTextures[1].body,'Unique starter texture');
        ok(JSON.stringify(rigReelTextures[0].anchor)===JSON.stringify(rigReelTextures[1].anchor),'Spinning reel mounting');
        ok(embeddedPhotoPack['greel-0'].src!==embeddedPhotoPack['greel-1'].src,'Distinct catalog image');
        s.owned.reel=[0,1];s.items.reel=0;s.wear.reel=43;s.condition.reel={1:100};
        s.spinOwned=[0];s.spinRod=0;s.spinWear[0]=100;s.spinKit={reel:0,line:0};
        s.feederOwned=[0];s.feederRod=0;s.feederWear[0]=100;s.basketOwned=[0];s.basket=0;s.feederKit={reel:0,line:0,hook:0};
        s.spinMode=s.feederMode=false;normalizeSpin();normalizeFeeder();
        ok(s.spinKit.reel===0&&s.feederKit.reel===0&&s.wear.reel===43,'Existing save indices and wear preserved');
        ok(usableGear('reel',0,true),'Starter permitted on spinning/feeder');
        ok(!modeNeeds(true).some(x=>x.key==='reel')&&!modeNeeds('f').some(x=>x.key==='reel'),'No redundant reel purchase requirement');
        for(const mode of ['float','spin','feeder']){
          s.spinMode=mode==='spin';s.feederMode=mode==='feeder';
          ok(activeItem('reel')===0&&cap()>0,mode+' starter capacity');
          ok(groupCurrent(mode,'reel')===0,mode+' comparison');
          assignGear('reel',1);assignGear('reel',0);
          ok(activeItem('reel')===0,mode+' can select starter');
          s.wear.reel=43;
          ok(repairCost()>0,mode+' starter repair cost');
          repair();ok(activeWear('reel')===100,mode+' starter repaired');
          render();
          ok(!!$('rod').querySelector('#rodReel .windingPart'),'Starter winding handle '+mode);
          ok(rigGeometry.reelExit.every(Number.isFinite),'Starter line roller '+mode);
        }
        if(modal)closePanel();s.spinMode=s.feederMode=false;
        showPanel('gear');equipMenu('reel');
      });
      assert.ok((await page.locator('#panel').innerText()).includes('Стартова безінерційна 1000'));
      await page.evaluate(raw=>{if(modal)closePanel();Object.assign(s,JSON.parse(raw));modeRequest=null;render();save()},snapshot);
      console.log('PASS replacement starter reel: preserved tier, legacy ownership, wear, all three modes, repair and rig');
    }

    await page.setViewportSize({width:360,height:640});
    await page.evaluate(()=>{if(modal)closePanel();s.feederMode=s.spinMode=false;magnetLeave();travel(0);s.tutorial=null;normalizeTutorial();$('intro').style.display='none';render()});
    assert.equal(await page.locator('#tutorialStrip').isVisible(),false,'Existing player not forced into lessons');
    if(await page.evaluate(()=>typeof hintsEnabled==='function')){
      await page.evaluate(()=>showPanel('settings'));
      const toggle=page.locator('[data-control-hints]');
      assert.equal(await toggle.getAttribute('aria-pressed'),'true');
      await toggle.click();
      assert.equal(await toggle.getAttribute('aria-pressed'),'false');
      const state=await page.evaluate(async()=>{
        const original=JSON.parse(JSON.stringify(s));const legacy={...s};delete legacy.controlHints;
        const defaults=parseImportedSave(JSON.stringify(legacy)).controlHints,imported=parseImportedSave(JSON.stringify(s)).controlHints;
        await autoSaveWrite;const persisted=JSON.parse(localStorage.getItem(SAVE_KEY)).controlHints;
        const messages=['Утримуй котушку для проводки. Відпускай для паузи.','Утримуй котушку','Торкнись води для проміру дна.','Садок повний. Продай улов.','Клювання немає. Спробуй іншу точку або наживку.','Фідер на дні · 3,0 м · стеж за кінчиком','Магніт на дні. Утримуй кнопку, щоб витягнути.','Волосінь провисла — риба зійшла.'].map(hintDisplayText);
        const lesson=JSON.stringify(s.tutorial);const medals=JSON.stringify(s.achievementUnlocked);
        return {defaults,imported,persisted,messages,lessonUnchanged:lesson===JSON.stringify(original.tutorial),medalsUnchanged:medals===JSON.stringify(original.achievementUnlocked)};
      });
      assert.deepEqual(state,{defaults:true,imported:false,persisted:false,messages:['','','','Садок повний.','Клювання немає.','Фідер на дні · 3,0 м','Магніт на дні.','Волосінь провисла — риба зійшла.'],lessonUnchanged:true,medalsUnchanged:true});
      await page.evaluate(()=>{closePanel();s.started=false;tutorialFirstStart();s.started=true;notice='Утримуй котушку для проводки. Відпускай для паузи.';render()});
      assert.equal(await page.locator('#tutorialStrip').isVisible(),false);
      assert.equal(await page.locator('#msg').innerText(),'');
      const events=await page.evaluate(()=>{phase='bite';syncBiteHUD();const bite=$('bitePrompt').textContent;phase='fight';energy=100;syncBiteHUD();const fight=$('bitePrompt').hidden;energy=0;syncBiteHUD();const tired=$('bitePrompt').hidden;phase='idle';syncBiteHUD();notice='';s.tutorial=null;normalizeTutorial();render();return {bite,fight,tired}});
      assert.deepEqual(events,{bite:'КЛЮЄ!',fight:true,tired:true});
      assert.deepEqual(await page.evaluate(()=>['Риба втомилась.','Риба втомилась. Підтягуй до берега!','Риба втомилася.','Риба втомилася. Підтягуй до берега!'].map(hintDisplayText)),['','','','']);
      await page.evaluate(()=>showPanel('settings'));await toggle.click();assert.equal(await toggle.getAttribute('aria-pressed'),'true');await page.evaluate(()=>closePanel());
      const enabledFatigue=await page.evaluate(()=>{phase='fight';energy=0;syncBiteHUD();const result={hidden:$('bitePrompt').hidden,text:$('bitePrompt').textContent};phase='idle';syncBiteHUD();render();return result});
      assert.equal(enabledFatigue.hidden,false);assert.match(enabledFatigue.text,/Риба втомилась/);
      console.log('PASS global hints toggle, legacy saves, persistence, lesson and event HUD; fatigue hidden only when hints off');
    }
    await page.evaluate(()=>{s.started=false;tutorialFirstStart();s.started=true;render()});
    assert.ok(await page.locator('#tutorialStart').isVisible());
    await page.locator('#tutorialLater').click();assert.equal(await page.locator('#tutorialStrip').isVisible(),false);
    await page.evaluate(()=>{showPanel('faq')});
    assert.equal(await page.locator('.tutorialLesson').count(),4);
    await page.locator('[data-action="tutorialAccept(\'float\')"]').click();
    await page.evaluate(()=>closePanel());
    assert.ok(await page.locator('#tutorialStrip').isVisible());
    assert.equal(await page.locator('#tutorialStrip').evaluate(e=>getComputedStyle(e).pointerEvents),'none');
    await page.evaluate(()=>{tutorialEvent('cast');save()});
    await forceBite('float');await page.evaluate(()=>hook());
    assert.equal(await page.locator('#tutorialStrip').isVisible(),false);
    assert.equal(await page.evaluate(()=>tutorialData().step.float),2);
    await page.evaluate(()=>{tutorialEvent('catch');tutorialEvent('finish');idle('');save()});
    assert.ok(await page.evaluate(()=>tutorialData().done.float&&achievementProgress(lessonAchievementStart)===1));
    await page.evaluate(()=>{s.spinOwned=[];s.spinMode=false;s.lureStock=spinLures.map(()=>0);s.tutorial.offered.spin=false;showPanel('shop');shopSetGroup('spin');tab('spin');tutorialPurchaseAction('buySpin',[0]);tab('lures');const i=spinLures.findIndex(l=>l[1]>=spinRods[0][1]&&l[1]<=spinRods[0][2]);if(i<0)throw Error('No compatible lure');tutorialPurchaseAction('buyLure',[i])});
    assert.equal(await page.evaluate(()=>tutorialData().offers.spin),true);
    assert.equal(await page.locator('[data-action="tutorialAccept(\'spin\')"]').count(),1);
    if(await page.locator('#menuReadabilityAudit').count()){
      const offer=await page.locator('.tutorialOffer').first().evaluate(e=>({color:getComputedStyle(e).backgroundColor,stroke:getComputedStyle(e.querySelector('strong')).webkitTextStrokeWidth}));
      assert.equal(offer.color,'rgba(20, 55, 42, 0.18)');assert.equal(offer.stroke,'0.3px');
    }

    await page.locator('[data-action="tutorialDismiss(\'spin\')"]').click();
    assert.equal(await page.evaluate(()=>tutorialData().offers.spin),false);
    assert.equal(await page.evaluate(()=>tutorialData().offered.spin),true);
    await page.evaluate(()=>{closePanel();for(const k of ['spin','feeder','magnet']){const t=tutorialData();t.active=k;t.step[k]=0;s.feederMode=k==='feeder';s.spinMode=k==='spin';magnetMode=k==='magnet';tutorialEvent('cast');if(k==='magnet')tutorialEvent('search');else{tutorialEvent('hook');tutorialEvent('catch');tutorialEvent('finish')}}magnetLeave();s.spinMode=s.feederMode=false;save()});
    assert.ok(await page.evaluate(()=>lessonKeys.every(k=>tutorialData().done[k])&&achievementProgress(lessonAchievementStart+4)===4&&themedMedals[lessonMedalId][1].length===5));
    await page.evaluate(()=>{showPanel('achievements');for(const i of lessonAchievementIds)claimAchievement(i);if(!earnedMedals().includes(lessonMedalId))throw Error('School medal missing');closePanel();save()});
    console.log('PASS optional school, old-save opt-out, real hook progression, one-time kit offer, four lessons and school medal');
    await page.setViewportSize({width:360,height:640});
    await page.evaluate(()=>{s.feederMode=s.spinMode=false;magnetLeave();travel(0);showPanel('shop');shopSetGroup('float');tab('rod')});
    assert.equal(await page.locator('#panel').evaluate(e=>getComputedStyle(e).backdropFilter),'none');
    assert.equal(await page.locator('#app').evaluate(e=>e.classList.contains('menuOpen')),true);
    await page.evaluate(()=>{const p=$('panel');p.scrollTop=100;window._stableRow=p.querySelector('.gearRow');window._stableScroll=p.scrollTop;drawPanel()});
    assert.ok(await page.evaluate(()=>$('panel').querySelector('.gearRow')===window._stableRow&&$('panel').scrollTop===window._stableScroll),'Identical draw preserves list node and scroll');
    const beforeWater=await page.evaluate(()=>WaterFX.debug().animationTime);
    await page.evaluate(()=>WaterFX.invalidate());await page.waitForTimeout(300);
    assert.equal(await page.evaluate(()=>WaterFX.debug().animationTime),beforeWater,'Water paused behind menu even when invalidated');
    const session=await page.context().newCDPSession(page);await session.send('Emulation.setCPUThrottlingRate',{rate:4});
    const timings=await page.evaluate(async()=>{
      const frames=[],changes=[],p=$('panel');let prev=performance.now();
      for(let i=0;i<24;i++){const t=performance.now();tab(['rod','reel','line','hook'][i%4]);changes.push(performance.now()-t);await new Promise(requestAnimationFrame);p.scrollTop=80;const now=performance.now();frames.push(now-prev);prev=now}
      const percentile=(a,p)=>a.slice().sort((x,y)=>x-y)[Math.floor((a.length-1)*p)];
      return {switchMedianMs:percentile(changes,.5),switchP95Ms:percentile(changes,.95),frameP95Ms:percentile(frames,.95),imageCache:menuImageCache.size}
    });
    console.log('THROTTLED MENU MEASUREMENTS',JSON.stringify(timings));
    await session.send('Emulation.setCPUThrottlingRate',{rate:1});await session.detach();
    await page.evaluate(()=>{closePanel();save()});await page.waitForTimeout(350);
    assert.ok(await page.evaluate(t=>WaterFX.debug().animationTime>t,beforeWater),'Water resumes after menu');
    assert.equal(await page.locator('#app').evaluate(e=>e.classList.contains('menuOpen')),false);
    console.log('PASS menu scroll stability, paused background, 24 throttled tab transitions and full regressions');
    await page.evaluate(()=>goHome());
    if(await page.locator('#menuReadabilityAudit').count()){
      for(const viewport of [{width:360,height:800},{width:390,height:844},{width:320,height:568}]){
        await page.setViewportSize(viewport);
        const placement=await page.evaluate(()=>{
          const overlay=document.createElement('div');overlay.id='fishUpdateOverlay';overlay.className='open';overlay.style.cssText='position:fixed;inset:0;display:flex;justify-content:center;';
          const card=document.createElement('section');card.id='fishUpdateCard';card.style.cssText='width:90%;overflow:auto;';card.innerHTML='<h2>Оновлення</h2><p>Встановлена актуальна версія.</p><button>Добре</button>';
          overlay.append(card);document.body.append(overlay);window.fishPositionUpdate();
          const intro=$('intro'),actual=!!document.querySelector('#menuReadabilityAudit').textContent.includes('data-update-title-anchor');
          let top,titleText='',titleLines=0,menuTop=intro.querySelector('.homeCard').getBoundingClientRect().top;
          if(actual){
            // Independent check of the rendered glyphs, not the implementation's anchor or menu card.
            const walker=document.createTreeWalker(intro,NodeFilter.SHOW_TEXT);
            const words=[];while(walker.nextNode()){
              const n=walker.currentNode;if(!n.parentElement||!n.parentElement.getClientRects().length)continue;
              const matches=[...n.textContent.matchAll(/Українська|риболовля/giu)];
              for(const match of matches){const range=document.createRange();range.setStart(n,match.index);range.setEnd(n,match.index+match[0].length);const rect=range.getBoundingClientRect();if(rect.width>0&&rect.height>0)words.push({word:match[0],top:rect.top,bottom:rect.bottom,width:rect.width});}
            }
            const first=words.find(w=>w.word.toLowerCase()==='українська'),second=words.find(w=>w.word.toLowerCase()==='риболовля'&&first&&w.top>=first.top-1);
            if(!first||!second)throw Error('Cannot independently locate both visible title words: '+JSON.stringify(words));
            top=Math.min(first.top,second.top);titleLines=first.top!==second.top?2:1;titleText=first.word+' '+second.word;
            if(!intro.querySelector('[data-update-title-anchor="true"]'))throw Error('Real title anchor missing');
          }else{
            const title=[...intro.querySelectorAll('h1,h2,div,span')].find(e=>e.textContent.replace(/\s+/g,' ').trim()==='Українська риболовля'&&e.getBoundingClientRect().height>0)||intro.querySelector('.homeCard');
            top=title.getBoundingClientRect().top;
          }
          const r=card.getBoundingClientRect();
          const result={bottom:r.bottom,top,menuTop,titleText,titleLines,actual,stroke:getComputedStyle(card).webkitTextStrokeWidth};overlay.remove();return result;
        });
        assert.ok(placement.bottom<=placement.top+1,JSON.stringify({viewport,placement}));assert.equal(placement.stroke,'0.3px');
        const anchored=await page.locator('#menuReadabilityAudit').evaluate(e=>e.textContent.includes('--fish-update-align'));
        if(anchored)assert.ok(placement.top-placement.bottom>=10&&placement.top-placement.bottom<=14,JSON.stringify({viewport,placement,expectedGap:12}));
        if(placement.actual){assert.ok(placement.top<placement.menuTop-5,JSON.stringify(placement));assert.match(placement.titleText,/Українська риболовля/i);console.log('ACTUAL TITLE GLYPH GEOMETRY',JSON.stringify({viewport,placement}));}
      }
      await page.setViewportSize({width:360,height:640});
      console.log('PASS update placement above home title, exact 12px gap on anchored builds, three screen sizes and readable lettering');
    }
    const glass=await page.locator('#intro .homeCard').evaluate(e=>({image:getComputedStyle(e).backgroundImage,color:getComputedStyle(e).backgroundColor,blur:getComputedStyle(e).backdropFilter}));
    const clearGlass=await page.locator('#intro .homeCard').evaluate(e=>!!getComputedStyle(e).getPropertyValue('--clear-menu-surface').trim());
    if(clearGlass){
      const shoreContrast=await page.evaluate(()=>typeof retrieveDistance==='function');
      const alpha=shoreContrast&&!(await page.evaluate(()=>!!getComputedStyle($('panel')).getPropertyValue('--menu-ink-shadow').trim()))?'0.74':'0.18';assert.equal(glass.image,`linear-gradient(145deg, rgba(20, 55, 42, ${alpha}), rgba(20, 55, 42, ${alpha}))`);
    }else{
      assert.match(glass.image,/rgba\(18, 47, 35, 0\.5(?:0\d*)?\)/);
      assert.match(glass.image,/rgba\(8, 29, 21, 0\.58\d*\)/);
    }
    assert.equal(glass.blur,'none');assert.equal(glass.color,'rgba(0, 0, 0, 0)');
    await page.evaluate(()=>$('start').click());
    for(const section of ['menu','shop','gear','records','faq','settings']){
      await page.evaluate(k=>showPanel(k),section);
      const css=await page.locator('#panel').evaluate(e=>({image:getComputedStyle(e).backgroundImage,color:getComputedStyle(e).backgroundColor,blur:getComputedStyle(e).backdropFilter}));
      assert.equal(css.image,glass.image,'Panel and home glass must match: '+section);
      assert.equal(css.blur,'none');assert.equal(css.color,'rgba(0, 0, 0, 0)');
    }
    await page.evaluate(()=>{closePanel();save()});
    console.log('PASS matching glass gradients on home and six panels, no backdrop blur');
    if(await page.evaluate(()=>getComputedStyle($('panel')).getPropertyValue('--menu-card-bg').trim()!=='')){
      const screens=['menu','loc','shop','gear','gearResale','settings','records','orders','achievements','medals','avatars','ency','faq','saves','quicknet','feedQuick','waterTools'];
      const sharedGlass=await page.locator('#intro .homeCard').evaluate(e=>({image:getComputedStyle(e).backgroundImage,size:getComputedStyle(e).backgroundSize,repeat:getComputedStyle(e).backgroundRepeat}));
      const ornamentEnabled=await page.locator('#intro .homeCard').evaluate(e=>!!getComputedStyle(e).getPropertyValue('--unified-ornament').trim());
      if(ornamentEnabled){
        assert.match(sharedGlass.image,/data:image\/svg\+xml/);
        assert.match(sharedGlass.size,/^28px 28px/);
        assert.match(sharedGlass.repeat,/^repeat/);
      }
      for(const viewport of [{width:320,height:568},{width:393,height:852},{width:430,height:932}]){
        await page.setViewportSize(viewport);
        let reference=null;
        for(const screen of screens){
          await page.evaluate(k=>{if(modal)closePanel();showPanel(k)},screen);
          const style=await page.evaluate(()=>{
            const panel=$('panel'),head=panel.querySelector('.head'),sticky=panel.querySelector('.gearSticky');
            if(!head)throw Error('Missing common menu header');
            const h=getComputedStyle(head),r=head.getBoundingClientRect(),p=panel.getBoundingClientRect();
            return {color:h.backgroundColor,image:h.backgroundImage,height:h.minHeight,padding:h.padding,position:h.position,overflow:r.left<p.left-1||r.right>p.right+1,sticky:sticky?{image:getComputedStyle(sticky).backgroundImage,color:getComputedStyle(sticky).backgroundColor}:null};
          });
          if(ornamentEnabled){
            const surface=await page.locator('#panel').evaluate(e=>({image:getComputedStyle(e).backgroundImage,size:getComputedStyle(e).backgroundSize,repeat:getComputedStyle(e).backgroundRepeat}));
            assert.deepEqual(surface,sharedGlass,'Continuous shared ornament: '+screen);
          }
          assert.equal(style.color,'rgba(0, 0, 0, 0)',screen);
          assert.equal(style.image,'none',screen);
          assert.equal(style.height,'60px',screen);
          assert.equal(style.position,'relative',screen);
          assert.equal(style.overflow,false,screen);
          if(style.sticky)assert.deepEqual(style.sticky,{image:'none',color:'rgba(0, 0, 0, 0)'});
          if(reference===null)reference=style.padding;else assert.equal(style.padding,reference,screen);
        }
      }
      await page.evaluate(()=>{if(modal)closePanel();showPanel('shop');shopSetGroup('float')});
      const cardStyles=await page.evaluate(()=>[...$('panel').querySelectorAll('.shopBalance,.shopCompactSummary,.shopCategory')].map(e=>{const c=getComputedStyle(e);return [c.backgroundColor,c.borderRadius,c.borderTopColor]}));
      assert.ok(cardStyles.length>3);
      assert.ok(cardStyles.every(x=>JSON.stringify(x)===JSON.stringify(cardStyles[0])),'Shared shop card colors and borders: '+JSON.stringify(cardStyles));
      await page.evaluate(()=>{closePanel();showPanel('gear')});
      const modeStyles=await page.evaluate(()=>[...$('panel').querySelectorAll('.modeHint:not(.active)')].map(e=>getComputedStyle(e).backgroundColor));
      assert.ok(modeStyles.every(x=>x===cardStyles[0][0]),'Inactive mode tabs share glass surface: '+JSON.stringify(modeStyles));
      await page.evaluate(()=>closePanel());
      await page.setViewportSize({width:360,height:640});
      console.log('PASS unified transparent headers, gear wrapper, card colors and inactive tabs across 17 menus and 3 viewports');

      if(await page.evaluate(()=>typeof originalModeSetupPanel==='function')){
        const snapshot=await page.evaluate(()=>JSON.stringify(s));
        const checked=[];
        for(const size of [{width:320,height:568},{width:393,height:852}]){
          await page.setViewportSize(size);
          for(const section of ['menu','gear']){
            for(const label of ['Вудочка','Спінінг','Фідер']){
              await page.evaluate(({section,label})=>{
                if(modal)closePanel();
                s.feederOwned=[];s.basketOwned=[];s.spinOwned=[];s.groundbait=feeds.map(()=>0);s.lureStock=spinLures.map(()=>0);
                for(const k of Object.keys(gear)){s.owned[k]=[];s.wear[k]=0;s.condition[k]={}}
                for(const k of Object.keys(s.bait))s.bait[k]=0;
                s.feederMode=false;s.spinMode=label==='Вудочка';modeRequest=null;showPanel(section);
              },{section,label});
              const tab=page.locator('#panel .modeHint').filter({hasText:label}).first();
              await tab.click();
              if(section==='gear'){
                assert.equal(await page.locator('#panel .modeSetup,#panel .kitV2Row,#panel .gearMissing').count(),0,label+' no duplicate missing-items checklist');
                assert.equal(await page.locator('#panel .compactGearSummary').count(),1,label+' actual equipment management remains');
                assert.ok(await page.locator('#panel .compactGearCard').count()>0,label+' gear slots remain available');
                assert.ok(await page.locator('#panel .gearKitNotice').isVisible(),label+' short notice instead of checklist');
                assert.equal(await page.locator('#panel [data-action^="openModeShop("]').count(),0,label+' no purchase shortcuts');
                assert.ok(await page.evaluate(label=>s.feederMode===false&&s.spinMode===(label==='Вудочка')&&modeRequest===null,label),label+' incomplete kit must not change active mode');
                checked.push(section+' '+label+' '+size.width);
                continue;
              }
              const card=page.locator('#panel .modeSetup.kitV2');
              assert.equal(await card.count(),1,section+' '+label+' must render redesigned missing-kit card: '+(await page.locator('#panel').innerText()).slice(0,800));
              const rows=card.locator('.kitV2Row');
              assert.ok(await rows.count()>0,section+' '+label+' missing rows');
              if(await page.evaluate(()=>typeof terminalModel==='function'&&kitRequirementIcon.toString().includes('shopCategoryArt'))){
                assert.equal(await rows.locator('.kitV2Icon img').count(),await rows.count(),label+' every row has real equipment art');
                const previews=await rows.evaluateAll(async list=>{
                  const t=document.createElement('template');
                  return Promise.all(list.map(async r=>{
                    const im=r.querySelector('.kitV2Icon img'),key=r.dataset.kitKey;
                    t.innerHTML=shopCategoryArt(key,modeGroup(modeRequest));const expected=t.content.querySelector('img')?.getAttribute('src');
                    im.loading='eager';await im.decode();
                    return {key,same:im.getAttribute('src')===expected,w:im.naturalWidth,h:im.naturalHeight};
                  }));
                });
                assert.ok(previews.every(p=>p.key&&p.same&&p.w>0&&p.h>0),JSON.stringify(previews));
              }else assert.equal(await rows.locator('.kitV2Icon svg').count(),await rows.count(),label+' every row has icon');
              assert.equal(await rows.locator('.kitV2Label').count(),await rows.count());
              assert.equal(await rows.locator('.kitV2Buy,.kitV2Status').count(),await rows.count());
              assert.equal(await rows.locator('.kitV2Buy').count(),await rows.count());
              const expected=await tab.innerText();
              const missing=expected.match(/Не вистачає:\s*(\d+)/);
              assert.ok(missing,label+' missing count on tab');
              assert.equal(await rows.count(),Number(missing[1]),section+' '+label+' all missing items preserved');
              assert.ok(await card.locator('.kitV2Cancel').isVisible(),label+' cancel');
              const layout=await card.evaluate(e=>{
                const card=e.getBoundingClientRect();
                const buttons=[...e.querySelectorAll('.kitV2Buy,.kitV2Status')].map(b=>{const r=b.getBoundingClientRect();return [r.left,r.width,r.right<=card.right+1]});
                const old=document.createElement('template');old.innerHTML=originalModeSetupPanel();
                const keys=root=>[...root.querySelectorAll('button')].map(b=>[b.textContent.trim(),b.getAttribute('data-action'),b.getAttribute('onclick')]);
                const original=old.content.querySelector('.modeSetup');
                const oldText=original.textContent.replace(/\s+/g,' ').trim();
                const rows=[...e.querySelectorAll('.kitV2Row')].map(r=>({label:r.querySelector('.kitV2Label').textContent,status:r.querySelector('.kitV2Status')?.textContent||''}));
                return {buttons,actions:keys(e),original:keys(original),rows,oldText};
              });
              assert.ok(layout.buttons.every(b=>Math.abs(b[0]-layout.buttons[0][0])<1&&Math.abs(b[1]-layout.buttons[0][1])<1&&b[2]),section+' '+label+' aligned buttons '+JSON.stringify(layout.buttons));
              assert.deepEqual(layout.actions,layout.original,'Original actions retained '+label);
              for(const row of layout.rows){
                assert.ok(layout.oldText.includes(row.label),'Original label preserved '+row.label);
                if(row.status)assert.ok(layout.oldText.includes(row.status),'Original status preserved '+row.status);
              }
              if(size.width===393&&section==='menu'){
                require('node:fs').mkdirSync('/tmp/keepnet-performance',{recursive:true});
                await card.screenshot({path:'/tmp/keepnet-performance/kit-'+label+'.png'});
              }
              await card.locator('.kitV2Cancel').click();
              assert.equal(await card.count(),0,label+' cancel closes requirements');
              checked.push(section+' '+label+' '+size.width);
            }
          }
        }
        assert.equal(checked.length,12);
        await page.evaluate(raw=>{if(modal)closePanel();Object.assign(s,JSON.parse(raw));modeRequest=null;render();save()},snapshot);
        await page.setViewportSize({width:360,height:640});
        if(await page.evaluate(()=>typeof terminalModel==='function'&&kitRequirementIcon.toString().includes('shopCategoryArt'))){
          const audit=await page.evaluate(async()=>{
            const t=document.createElement('template'),rows=[];
            function img(markup){t.innerHTML=markup;return t.content.querySelector('img')?.getAttribute('src')}
            async function check(key,art,other){
              const a=img(art),b=img(other);if(!a||a!==b)throw Error('Equipment artwork mismatch '+key);
              const im=new Image();im.src=a;await im.decode();if(!im.naturalWidth||!im.naturalHeight)throw Error('Invalid preview '+key);rows.push(key);
            }
            for(const g of ['float','spin','feeder'])for(const {k} of shopSteps(g))await check('kit:'+g+':'+k,kitRequirementIcon(k,g),shopCategoryArt(k,g));
            for(const [k,list] of Object.entries(gear))for(let i=0;i<list.length;i++){
              const art=gearDisplayArt(k,i);await check(k+':'+i,art,gearRow(k,i,list[i][0],''));
              await check('compare:'+k+':'+i,art,comparisonEntry(k,i).art());
            }
            for(const [k,list,src] of [['spin',spinRods,spinArt],['feeder',feederRods,feederArt],['baskets',baskets,basketArt],['lures',spinLures,lureArt]])for(let i=0;i<list.length;i++){
              await check(k+':'+i,thumb(src(i)),assetRow(src(i),list[i][0],''));
              await check('compare:'+k+':'+i,thumb(src(i)),comparisonEntry(k,i).art());
            }
            for(let i=0;i<artifactGearModels.length;i++)await check('search:'+i,thumb(artifactGearModels[i]),artifactGearRow(i,'Audit','', ''));
            return rows;
          });
          assert.ok(audit.length>=120,JSON.stringify(audit));console.log('CANONICAL_EQUIPMENT_UI_AUDIT',JSON.stringify(audit));
        }
        if(await page.locator('#hudRodMetal').count()){
          const icons=await page.evaluate(()=>{
            const nodes=[...document.querySelectorAll('#fight .sideMeters .meterIcon')];
            return nodes.map(el=>({view:el.getAttribute('viewBox'),width:getComputedStyle(el).width,height:getComputedStyle(el).height,gradients:el.querySelectorAll('linearGradient').length,track:el.parentElement.querySelector('[role=meter]')?.id,value:el.parentElement.querySelector('b')?.id}));
          });
          assert.equal(icons.length,2);assert.deepEqual(icons.map(x=>x.track),['tensionMeter','energyMeter']);assert.deepEqual(icons.map(x=>x.value),['tval','eval']);
          assert.ok(icons.every(x=>x.view==='0 0 32 32'&&x.width==='16px'&&x.height==='16px'&&x.gradients===2),JSON.stringify(icons));
          console.log('FIGHT_METER_ICONS',JSON.stringify(icons));
        }
        console.log('PASS 6 fishing-menu purchase cards and 6 equipment views without duplicate checklist: '+checked.join(', '));
      }
    }
    if(await page.evaluate(()=>[...document.styleSheets].some(s=>{try{return [...s.cssRules].some(r=>r.selectorText?.includes('#app.menuOpen > :is(#top'))}catch(e){return false}}))){
      const hud=['top','bottom','fight','bitePrompt','tutorialStrip','waterTools','liveSonar','sonarCursor','calHelp'];
      const allHidden=()=>page.evaluate(ids=>ids.every(id=>getComputedStyle($(id)).display==='none'),hud);
      await page.evaluate(()=>{if(modal)closePanel();$('intro').style.display='none';s.spinMode=s.feederMode=false;render()});
      assert.ok(await page.locator('#top').isVisible());assert.ok(await page.locator('#bottom').isVisible());
      for(const section of ['menu','loc','shop','gear','gearResale','settings','records','orders','achievements','medals','avatars','ency','faq','saves','quicknet','feedQuick','waterTools']){
        await page.evaluate(k=>showPanel(k),section);
        assert.ok(await allHidden(),'Fishing HUD behind '+section);
        assert.ok(await page.locator('#scene').isVisible(),'Landscape behind '+section);
        assert.ok(await page.locator('#panel').isVisible(),'Menu visible '+section);
      }
      await page.evaluate(()=>{closePanel();render()});
      assert.ok(await page.locator('#top').isVisible());assert.ok(await page.locator('#bottom').isVisible());
      await page.evaluate(()=>goHome());assert.ok(await allHidden(),'HUD hidden on home');
      await page.evaluate(()=>$('start').click());assert.ok(await page.locator('#top').isVisible());assert.ok(await page.locator('#bottom').isVisible());
      console.log('PASS fishing HUD hidden behind all 17 menus and home, restored on return');
    }
    await page.evaluate(()=>{for(const [id,name,latin] of [[52,'Бичок-цуцик','Proterorhinus semilunaris'],[57,'Судак волзький','Sander volgensis'],[59,'Пічкур білоперий','Romanogobio albipinnatus'],[67,'Ласкир','Diplodus annularis'],[82,'Морська собачка-павич','Salaria pavo'],[91,'Смарида','Spicara smaris'],[92,'Морський окунь лаврак','Dicentrarchus labrax']]){if(fish[id].n!==name||fish[id].latin!==latin)throw Error('Species mismatch '+id);if(!packEntry('f'+id)?.credit?.generated)throw Error('Missing new artwork '+id)}});
    const catalogAudit=await page.evaluate(async()=>{
      const missing=[],seen=new Set(),names=new Set();let raster=0,hd=0;
      const canvas=document.createElement('canvas');canvas.width=240;canvas.height=180;const ctx=canvas.getContext('2d',{willReadFrequently:true});
      for(let id=0;id<fish.length;id++){
        const f=fish[id],entry=packEntry('f'+id),src=fishSrc(id);
        if(f.id!==id||!f.n||names.has(f.n)||!src)throw Error('Invalid catalogue entry '+id);
        names.add(f.n);
        const im=new Image();im.src=src;await im.decode();
        if(!im.naturalWidth||!im.naturalHeight)throw Error('Missing image '+id);
        if(!entry){missing.push(id);if(!src.startsWith('data:image/svg+xml'))throw Error('Wrong fallback '+id);continue}
        if(seen.has(src))throw Error('Duplicate image '+id);seen.add(src);raster++;
        if(im.naturalWidth===1280&&im.naturalHeight===960)hd++;
        const thumb=new Image();thumb.src=thumbnail(src);await thumb.decode();
        if(thumb.naturalWidth!==240||thumb.naturalHeight!==180||thumbnail(src)===src)throw Error('Missing optimized thumbnail '+id);
        ctx.clearRect(0,0,240,180);ctx.drawImage(thumb,0,0);
        for(const [x,y] of [[0,0],[239,0],[0,179],[239,179]])if(ctx.getImageData(x,y,1,1).data[3]!==0)throw Error('Opaque thumbnail corner '+id);
      }
      return {total:fish.length,raster,hd,missing};
    });
    const meta=JSON.parse(require('node:fs').readFileSync('/tmp/fish-candidate/report.json','utf8'));
    assert.deepEqual(catalogAudit,{total:103,raster:103,hd:meta.hd,missing:[]});
    await page.evaluate(async ids=>{for(const id of ids){const im=new Image();im.src=fishSrc(id);await im.decode();if(im.naturalWidth!==1280||im.naturalHeight!==960)throw Error('New artwork '+id)}},meta.ids);
    console.log('PASS full catalog decode and 103 transparent thumbnails',JSON.stringify(catalogAudit));
    const fishTransparency=await page.evaluate(async()=>{
      const ids=[0,1,2,3,5,6,7,8,9,45,4,10,12,24,25,29,43,11,13,14,16,17,18,19,20,26,27,15,28,30,32,33,42,44,56,64,93,94,98,97,34,35,36,46,62,52,57,59,67,82,91,92];
      const canvas=document.createElement('canvas');canvas.width=240;canvas.height=180;const ctx=canvas.getContext('2d',{willReadFrequently:true});
      for(const id of ids){
        const im=new Image();im.src=thumbnail(fishSrc(id));await im.decode();
        if(im.naturalWidth!==240||im.naturalHeight!==180)throw Error('Thumbnail resolution '+id);
        ctx.clearRect(0,0,240,180);ctx.drawImage(im,0,0);
        for(const [x,y] of [[0,0],[239,0],[0,179],[239,179]])if(ctx.getImageData(x,y,1,1).data[3]!==0)throw Error('Opaque fish thumb corner '+id);
      }
      showPanel('ency');s.records[2]=1;setAlbum(0,0);
      const thumbEl=$('panel').querySelector('.fishCutout');
      if(!thumbEl)throw Error('Rendered fish thumbnail missing');
      for(const el of [thumbEl,thumbEl.querySelector('img')]){
        const css=getComputedStyle(el);if(css.backgroundColor!=='rgba(0, 0, 0, 0)'||css.backgroundImage!=='none')throw Error('Opaque CSS fish background '+css.backgroundColor+' '+css.backgroundImage);
      }
      closePanel();save();return ids.length;
    });
    assert.equal(fishTransparency,52);
    console.log('PASS 52 transparent HD thumbnails and rendered encyclopedia fish backgrounds');
    await page.reload({waitUntil:'load'});await page.waitForFunction(()=>autoSaveReady);assert.ok(await page.evaluate(()=>s.money>1000000&&s.xp===xpThreshold(100)));
    await page.waitForTimeout(300);assert.ok(await page.evaluate(()=>lessonKeys.every(k=>tutorialData().done[k])&&earnedMedals().includes(lessonMedalId)));assert.deepEqual(errors,[]);
    console.log('PASS save reload, no uncaught browser errors');

      await page.evaluate(()=>{
        s.started=true;$('intro').style.display='none';if(modal)closePanel();if(phase!=='idle')idle('');
        s.spinMode=s.feederMode=false;
        for(const k of Object.keys(gear)){s.owned[k]=gear[k].map((_,i)=>i);s.items[k]=0;s.wear[k]=100;s.condition[k]={}}
        s.spinOwned=[0,1];s.spinRod=0;s.spinWear=spinRods.map(()=>75);s.spinKit={reel:1,line:1};
        s.feederOwned=[0,1];s.feederRod=0;s.feederWear=feederRods.map(()=>75);s.feederKit={reel:1,line:1,hook:1};
        s.basketOwned=[0,1];s.basket=0;s.sonarOwned=[0,1];s.sonarActive=0;
        render();showPanel('shop');
      });
      const saleMenu=page.getByRole('button',{name:'Продати спорядження',exact:true});
      const equipmentOnly=await page.evaluate(()=>gearResalePanel.toString().includes('‹ Спорядження'));
      if(equipmentOnly){
        for(const group of ['float','spin','feeder','common']){
          await page.evaluate(g=>{showPanel('shop');shopSetGroup(g)},group);
          assert.equal(await saleMenu.count(),0,'No sale entry in shop '+group);
          for(const tabName of await page.evaluate(g=>shopGroups[g].map(x=>x[0]),group)){
            await page.evaluate(k=>tab(k),tabName);
            assert.equal(await saleMenu.count(),0,'No sale entry in shop subcategory '+tabName);
          }
        }
        await page.evaluate(()=>{showPanel('gear');modeRequest=null;drawPanel()});
        assert.equal(await saleMenu.count(),1,'Sale entry only in equipment');
        await saleMenu.click();
        await page.getByRole('button',{name:'‹ Спорядження',exact:true}).click();
        assert.equal(await page.evaluate(()=>modal),'gear','Return to equipment');
        console.log('PASS equipment-only resale entry and back navigation');
      }
      if(await page.evaluate(()=>typeof setChangedText==='function')){
        if(!equipmentOnly)assert.deepEqual(await saleMenu.evaluate(el=>{const tab=document.querySelector('.shopGroups button:not(.primary)');const a=getComputedStyle(el),b=getComputedStyle(tab);return [a.backgroundColor===b.backgroundColor,a.backgroundImage===b.backgroundImage,a.borderColor===b.borderColor,el.classList.contains('primary')]}),[true,true,true,false],'Sale entry matches transparent inactive tabs');
        const hud=await page.evaluate(()=>{
          const el=$('netWeight'),bait=$('baitName'),initial=el.firstChild,baitInitial=bait.firstChild;
          for(let i=0;i<20;i++){updateQuickKeepnet();updateBaitFace()}
          return {stable:initial===el.firstChild&&baitInitial===bait.firstChild,format:fmt(1117)===(1117).toLocaleString('uk-UA')+' ₴'};
        });
        assert.ok(hud.stable&&hud.format,'Stable HUD text nodes and unchanged currency format');
        console.log('PASS transparent sale entry and unchanged HUD nodes');
      }
      await saleMenu.click();
      assert.equal(await page.evaluate(()=>modal),'gearResale');
      const bulk=await page.evaluate(()=>typeof resaleToggleGroup==='function');
      if(bulk){
        assert.equal(await page.locator('#panel [data-action^="sellEquipment("]').count(),0,'Groups start collapsed');
        await page.getByRole('button',{name:'Показати захищені',exact:true}).click();
        await page.evaluate(()=>{for(const [k] of resaleGroups)resaleToggleGroup(k)});
      }
      const sales=[['rod',1,225],['reel',2,700],['line',2,175],['hook',2,55],['float',1,null],['spin',1,1100],['feeder',1,1600],['baskets',1,60],['sonar',1,12500]];
      const buttonFor=(k,i)=>page.locator('[data-action="sellEquipment('+ "'" +k+ "'" +','+i+')"]');
      assert.equal(await buttonFor('reel',1).isDisabled(),true,'Shared active reel must be protected');
      assert.equal(await buttonFor('spin',0).isDisabled(),true,'Active spin rod must be protected');
      const initial=await page.evaluate(()=>s.money);
      await buttonFor('rod',1).click();await page.locator('#gameConfirmCancel').click();
      assert.equal(await page.evaluate(()=>s.money),initial,'Cancelled sale changes no money');
      assert.equal(await page.evaluate(()=>s.owned.rod.includes(1)),true);
      let earned=0;
      for(const [k,i,expectedPrice] of sales){
        const price=await page.evaluate(([k,i])=>Math.floor(resaleEntry(k,i).price/2),[k,i]);
        if(expectedPrice!==null)assert.equal(price,expectedPrice,k+' price');
        assert.ok(price>0,k+' positive value');
        await buttonFor(k,i).click();await page.locator('#gameConfirmOk').click();
        await page.waitForFunction(([k,i])=>!resaleEntry(k,i).owned.includes(i),[k,i]);
        earned+=price;
        assert.equal(await page.evaluate(()=>s.money),initial+earned,k+' balance');
        assert.equal(await buttonFor(k,i).count(),0,k+' sold item disappears');
      }
      await page.evaluate(async()=>{await sellEquipment('rod',1);await sellEquipment('reel',1);await sellEquipment('rod',0);save();await autoSaveWrite;});
      assert.equal(await page.evaluate(()=>s.money),initial+earned,'Duplicate, equipped and free sales must not credit money');
      assert.equal(await page.evaluate(()=>s.owned.reel.includes(1)&&s.owned.rod.includes(0)),true);
      await page.reload({waitUntil:'load'});await page.waitForFunction(()=>autoSaveReady);
      assert.equal(await page.evaluate(()=>s.money),initial+earned,'Sale balance persists');
      for(const [k,i] of sales)assert.equal(await page.evaluate(([k,i])=>resaleEntry(k,i).owned.includes(i),[k,i]),false,'Sold inventory stays removed '+k);
      // The reloaded save can still have a deferred panel render pending.
      await page.evaluate(()=>{s.started=true;$('intro').style.display='none';if(modal)closePanel();if(phase!=='idle')idle('');s.spinMode=s.feederMode=false;modeRequest=null;render();showPanel('gear')});
      const reloadedSaleEntry=page.locator('#panel').getByRole('button',{name:'Продати спорядження',exact:true});
      await reloadedSaleEntry.waitFor({state:'visible',timeout:10000});
      assert.equal(await reloadedSaleEntry.count(),1,'Equipment menu entry');
      assert.equal(await page.evaluate(()=>modal),'gear','Reloaded equipment panel');
      console.log('PASS reloaded equipment menu sale entry');
      if(bulk){
        await page.evaluate(()=>{for(const k of Object.keys(gear)){s.owned[k]=gear[k].map((_,i)=>i);s.items[k]=0;s.condition[k]={}}s.spinOwned=[0,1];s.spinRod=0;s.feederOwned=[0,1];s.feederRod=0;s.basketOwned=[0,1];s.basket=0;s.sonarOwned=[0,1];s.sonarActive=0;showPanel('gearResale')});
        const before=await page.evaluate(()=>s.money);
        if(await page.locator('.resaleCompact').count())assert.equal(await page.getByRole('button',{name:'Продати вибране',exact:true}).count(),0);else assert.ok(await page.getByRole('button',{name:'Продати вибране',exact:true}).isDisabled());
        await page.evaluate(()=>resaleToggleGroup('rod'));
        await page.locator('[data-action="resaleToggleItem(\'rod\',1)"]').click();
        assert.equal(await page.locator('[data-action="resaleToggleItem(\'rod\',1)"]').getAttribute('aria-checked'),'true');
        await page.getByRole('button',{name:'Очистити',exact:true}).click();
        if(await page.locator('.resaleCompact').count())assert.equal(await page.getByRole('button',{name:'Продати вибране',exact:true}).count(),0);else assert.ok(await page.getByRole('button',{name:'Продати вибране',exact:true}).isDisabled());
        await page.getByRole('button',{name:'Вибрати всі',exact:true}).click();
        const selected=await page.evaluate(()=>resalePlan([...resaleSelected]).map(r=>({k:r.k,i:r.i,value:r.value})));
        assert.ok(selected.length>10);
        const total=selected.reduce((sum,r)=>sum+r.value,0);
        await page.getByRole('button',{name:'Продати вибране',exact:true}).click();
        await page.locator('#gameConfirmCancel').click();
        assert.equal(await page.evaluate(()=>s.money),before);
        assert.equal(await page.evaluate(()=>resaleSelected.size),selected.length);
        await page.getByRole('button',{name:'Продати вибране',exact:true}).click();
        await page.locator('#gameConfirmOk').click();
        await page.waitForFunction(v=>s.money===v,before+total);
        for(const r of selected)assert.equal(await page.evaluate(r=>resaleOwned(r.k).includes(r.i),r),false);
        assert.ok(await page.evaluate(()=>resaleGroups.every(([k])=>resaleOwned(k).length>=1)));
        assert.ok(await page.evaluate(()=>s.owned.rod.includes(0)&&s.owned.reel.includes(1)&&s.spinOwned.includes(0)&&s.feederOwned.includes(0)));
        assert.equal(await page.evaluate(()=>resaleSelected.size),0);
        if(await page.locator('.resaleCompact').count()){
          assert.equal(await page.locator('.resaleEmpty').count(),1);
          assert.equal(await page.locator('.resaleCheckout').count(),0);
          assert.equal(await page.getByRole('button',{name:'Вибрати всі',exact:true}).count(),0);
          assert.equal(await page.getByRole('button',{name:'Продати вибране',exact:true}).count(),0);
          assert.ok(await page.locator('.resaleCompact').evaluate(e=>e.getBoundingClientRect().height<280),'Compact empty state');
          await page.getByRole('button',{name:'Показати захищені',exact:true}).click();
          assert.ok(await page.locator('.resaleGroup').count()>0);
          await page.getByRole('button',{name:'Приховати захищені',exact:true}).click();
          assert.equal(await page.locator('.resaleGroup').count(),0);
          console.log('PASS compact resale empty state and protected toggle');
        }
        await page.evaluate(async()=>{await resaleCommit(['rod:1','rod:1']);save();await autoSaveWrite});
        assert.equal(await page.evaluate(()=>s.money),before+total);
        await page.reload({waitUntil:'load'});await page.waitForFunction(()=>autoSaveReady);
        assert.equal(await page.evaluate(()=>s.money),before+total);
        for(const r of selected)assert.equal(await page.evaluate(r=>resaleOwned(r.k).includes(r.i),r),false);
        console.log('PASS compact groups, selection, bulk cancellation, protected gear, exact payout and persistence');
      }
      assert.deepEqual(errors,[]);
      console.log('PASS nine equipment resale categories, active item protection, cancellation, duplicate protection and saved inventory');

  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
