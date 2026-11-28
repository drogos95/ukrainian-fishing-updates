const {chromium}=require('/tmp/fish-audit/node_modules/playwright');
const assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
const fs=require('node:fs');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const errors=[];
 try{
  const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true});
  page.on('pageerror',e=>errors.push(e.message));
  await page.goto('file:///tmp/live-game.html',{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
  const result=await page.evaluate(async()=>{
   s.started=true;$('intro').style.display='none';if(modal)closePanel();
   const catalog=fish.map(f=>({id:f.id,name:f.n,src:fishSrc(f.id),thumb:thumbnail(fishSrc(f.id))}));
   const known=new Map(catalog.flatMap(f=>[[f.src,{id:f.id,kind:'full'}],[f.thumb,{id:f.id,kind:'thumb'}]]));
   for(const f of catalog)s.records[f.id]=1;
   showPanel('ency');setAlbum(0,0);
   const found=[];
   for(const el of $('panel').querySelectorAll('.fishCutout img')){
    await el.decode();
    const k=known.get(el.getAttribute('src'))||known.get(el.src);
    if(!k)throw Error('Encyclopedia uses unknown image');
    const p=el.closest('.fishCutout');
    for(const q of [el,p]){
     const style=getComputedStyle(q);
     if(style.backgroundColor!=='rgba(0, 0, 0, 0)'||style.backgroundImage!=='none')throw Error('Opaque fish background');
    }
    found.push({...k,w:el.naturalWidth,h:el.naturalHeight});
   }
   if(!found.length)throw Error('No encyclopedia fish rendered');
   return {catalog:catalog.length,encyclopedia:found,source:fishSrc.toString().slice(0,1200),thumbSource:thumbnail.toString().slice(0,1200)};
  });
  await page.screenshot({path:'/tmp/final-catalog-audit/encyclopedia.jpg',type:'jpeg',quality:85});
  assert.equal(result.catalog,103);
  assert.deepEqual(errors,[]);
  fs.writeFileSync('/tmp/final-catalog-audit/ui-report.json',JSON.stringify(result,null,2));
  console.log('UI_IMAGE_AUDIT',JSON.stringify(result));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
