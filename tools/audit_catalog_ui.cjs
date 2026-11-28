const {chromium}=require('/tmp/fish-audit/node_modules/playwright');
const assert=require('node:assert/strict');
const {execFileSync}=require('node:child_process');
const fs=require('node:fs');
(async()=>{
 const source=fs.readFileSync('/tmp/live-game.html','utf8');
 for(const [i,line] of source.split('\n').entries()){
  const pattern=/\b(?:fishArt|fishRow|menuImage|thumbnail)\s*\(/g;
  if(!pattern.test(line))continue;
  const clean=line.replace(/data:image\/[^\s"'\x60]+/g,'[image]');
  for(const hit of clean.matchAll(/\b(?:fishArt|fishRow|menuImage|thumbnail)\s*\(/g)){
   if(hit[0].startsWith('thumbnail')||hit[0].startsWith('menuImage')){
    if(!/function\s+(?:thumbnail|menuImage)\s*\(/.test(clean))continue;
   }
   console.log('RENDERER_CALLSITE',i+1,clean.slice(Math.max(0,hit.index-400),hit.index+480));
  }
 }
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
 const errors=[];
 try{
  const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true});
  page.on('pageerror',e=>errors.push(e.message));
  page.on('console',m=>{if(m.text().startsWith('CATALOG_PROGRESS'))console.log(m.text())});
  await page.goto('file:///tmp/live-game.html',{waitUntil:'load',timeout:90000});
  await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
  const result=await page.evaluate(async()=>{
   s.started=true;$('intro').style.display='none';if(modal)closePanel();
   const panel=$('panel');
   const canvas=document.createElement('canvas');canvas.width=240;canvas.height=180;
   const ctx=canvas.getContext('2d',{willReadFrequently:true});
   async function decode(im){
    im.loading='eager';
    let timer;
    try{await Promise.race([im.decode(),new Promise((_,reject)=>{timer=setTimeout(()=>reject(Error('Image decode timeout: '+(im.getAttribute('src')||'').slice(0,60))),5000)})]);}
    finally{clearTimeout(timer)}
   }
   async function pixels(input){
    const im=typeof input==='string'?new Image():input;
    if(typeof input==='string')im.src=input;
    await decode(im);
    ctx.clearRect(0,0,240,180);ctx.drawImage(im,0,0,240,180);
    return ctx.getImageData(0,0,240,180).data;
   }
   function equal(a,b){return a.length===b.length&&a.every((v,i)=>v===b[i])}
   function transparent(el){
    const c=getComputedStyle(el);
    return c.backgroundColor==='rgba(0, 0, 0, 0)'&&c.backgroundImage==='none';
   }
   const known=[],rowResults=[],artResults=[];
   for(const f of fish){
    const src=fishSrc(f.id),entry=packEntry('f'+f.id),thumbSrc=thumbnail(src);
    if(src!==entry.src||thumbSrc!==entry.thumb)throw Error('Catalog source mismatch '+f.id);
    known.push({id:f.id,pixels:await pixels(thumbSrc)});
    s.records[f.id]=1;
   }
   console.log('CATALOG_PROGRESS reference thumbnails '+known.length);
   showPanel('ency');setAlbum(0,0);
   for(const im of panel.querySelectorAll('img'))im.loading='eager';
   const found=[];
   for(const el of panel.querySelectorAll('.fishCutout img')){
    const rgba=await pixels(el);
    const k=known.find(r=>equal(r.pixels,rgba));
    if(!k)throw Error('Encyclopedia pixel mismatch');
    if(!transparent(el)||!transparent(el.closest('.fishCutout')))throw Error('Opaque encyclopedia fish background');
    found.push({id:k.id,w:el.naturalWidth,h:el.naturalHeight});
   }
   if(!found.length)throw Error('No encyclopedia fish rendered');
   console.log('CATALOG_PROGRESS encyclopedia visible records '+found.length);
   const test=document.createElement('div');test.style.cssText='position:absolute;left:-10000px;top:0;width:320px;';panel.append(test);
   try{
    for(const f of fish){
     test.innerHTML=fishRow(f,'audit');
     const row=test.querySelector('img');
     if(!row)throw Error('Missing row image '+f.id);
     const rgba=await pixels(row);
     if(!equal(known[f.id].pixels,rgba)||row.naturalWidth!==240||row.naturalHeight!==180)throw Error('Row mismatch '+f.id);
     const cutout=row.closest('.fishCutout');
     if(cutout&&(!transparent(row)||!transparent(cutout)))throw Error('Opaque row '+f.id);
     rowResults.push(f.id);
     test.innerHTML=fishArt(f);
     const art=test.querySelector('.fishphoto img');
     if(!art||art.getAttribute('src')!==fishSrc(f.id))throw Error('Full artwork source mismatch '+f.id);
     await decode(art);
     if(art.naturalWidth!==1280||art.naturalHeight!==960||!transparent(art))throw Error('Full artwork dimensions/background '+f.id);
     artResults.push(f.id);
     if(artResults.length%10===0||artResults.length===fish.length)console.log('CATALOG_PROGRESS row and artwork '+artResults.length+'/'+fish.length);
    }
   }finally{test.remove()}
   return {catalog:fish.length,encyclopedia:found,rows:rowResults.length,fullArtwork:artResults.length,source:fishSrc.toString().slice(0,1200),thumbSource:thumbnail.toString().slice(0,1200)};
  });
  await page.screenshot({path:'/tmp/final-catalog-audit/encyclopedia.jpg',type:'jpeg',quality:85});
  assert.equal(result.catalog,103);assert.equal(result.rows,103);assert.equal(result.fullArtwork,103);
  assert.deepEqual(errors,[]);
  fs.writeFileSync('/tmp/final-catalog-audit/ui-report.json',JSON.stringify(result,null,2));
  console.log('UI_IMAGE_AUDIT',JSON.stringify(result));
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
