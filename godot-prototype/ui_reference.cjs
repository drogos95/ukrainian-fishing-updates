const {chromium}=require('playwright');
const fs=require('fs');
const path=require('path');
const assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
(async()=>{
 const out=process.env.UI_REFERENCE_DIR;
 assert.ok(out);
 fs.mkdirSync(out,{recursive:true});
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox'],headless:true});
 try{
  const html=fs.readFileSync('/tmp/r247.html','utf8');
  const names=[...new Set([...html.matchAll(/\b(?:const|let|var|function)\s+([A-Za-z_$][\w$]*)/g)].map(m=>m[1]).filter(n=>/draw|render|panel|menu|hud|rod|reel|float|icon|photo|sound|audio|music|cast|home|intro|theme/i.test(n)))];
  const page=await browser.newPage({viewport:{width:393,height:852},deviceScaleFactor:1,isMobile:true,hasTouch:true});
  await page.goto('file:///tmp/r247.html',{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
  const reference=await page.evaluate(names=>{
   const functions={},assets={},styles=[],controls=[];
   for(const name of names){
    if(!/^[A-Za-z_$][\w$]*$/.test(name))continue;
    try{
     const value=eval(name);
     if(typeof value==='function')functions[name]=String(value);
     else if(value&&typeof value==='object'&&/photo|icon|sound|audio|music|rod|reel|float/i.test(name)){
      if(Array.isArray(value))assets[name]={count:value.length};
      else assets[name]={keys:Object.keys(value).slice(0,250)};
     }
    }catch{}
   }
   for(const sheet of document.styleSheets){
    try{for(const rule of sheet.cssRules)styles.push(rule.cssText.replace(/data:[^)"'\s]+/g,'[embedded asset]'));}catch{}
   }
   for(const el of document.querySelectorAll('button,select,input,canvas,[role="button"],[id]')){
    const r=el.getBoundingClientRect(),cs=getComputedStyle(el);
    controls.push({tag:el.tagName,id:el.id,className:typeof el.className==='string'?el.className:'',text:(el.textContent||'').trim().slice(0,200),action:el.getAttribute('onclick')||el.getAttribute('data-action'),rect:{x:r.x,y:r.y,w:r.width,h:r.height},display:cs.display,visibility:cs.visibility});
   }
   return {functions,assets,styles,controls,actions:typeof actions==='object'?Object.keys(actions):[]};
  },names);
  assert.ok(Object.keys(reference.functions).length>0,'Original UI functions missing');
  assert.ok(reference.controls.length>0,'Original controls missing');
  fs.writeFileSync(path.join(out,'original-ui.json'),JSON.stringify(reference,null,2));
  await page.screenshot({path:path.join(out,'01-original-launch.png')});
  // Capture original gameplay via original rendering code, not a redesigned mockup.
  await page.evaluate(()=>{
   s.started=true;
   s.loc=0;
   if(typeof closePanel==='function')closePanel();
   if(typeof refreshScene==='function')refreshScene();
   const intro=document.getElementById('intro');
   if(intro)intro.style.display='none';
   if(typeof render==='function')render();
  });
  await page.waitForTimeout(600);
  await page.screenshot({path:path.join(out,'02-original-fishing.png')});
  const results=[];
  for(const kind of ['shop','gear','equipment','keepnet','fish','settings','map','menu']){
   try{
    const capture=await page.evaluate(kind=>{
     if(typeof actions!=='object'||typeof actions[kind]!=='function')return false;
     actions[kind]();
     return typeof modal!=='undefined'&&!!modal;
    },kind);
    if(capture){
     await page.waitForTimeout(150);
     await page.screenshot({path:path.join(out,'menu-'+kind+'.png')});
     results.push(kind);
     await page.evaluate(()=>{if(typeof closePanel==='function')closePanel()});
    }
   }catch(err){console.log('UI_REFERENCE_MENU_SKIPPED',kind,String(err).slice(0,180));}
  }
  fs.writeFileSync(path.join(out,'capture-info.json'),JSON.stringify({source:'r247',viewport:[393,852],menus:results,notes:'Disposable browser only. Menu captures depend on actual source action names; inspect original-ui.json for all actions.'},null,2));
  console.log('UI_REFERENCE_PASS',Object.keys(reference.functions).length,reference.controls.length,JSON.stringify(results));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
