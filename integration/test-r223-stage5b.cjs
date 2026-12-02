const {chromium}=require('playwright');
const fs=require('node:fs'),assert=require('node:assert/strict'),{execFileSync}=require('node:child_process');
const out='/tmp/r223-catalog-audit';fs.mkdirSync(out,{recursive:true});
(async()=>{
const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),headless:true,args:['--no-sandbox','--disable-dev-shm-usage']});
const errors=[];
try{
 const page=await browser.newPage({viewport:{width:393,height:852},hasTouch:true,isMobile:true,deviceScaleFactor:1});
 page.on('pageerror',e=>errors.push(e.message));
 await page.addInitScript(()=>{window.__fishingLabIsolated=true});
 await page.goto('file:///tmp/game.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:30000});
 const report=await page.evaluate(async()=>{
   const rows=fish.map(f=>({id:f.id,name:f.n,locations:f.loc,permit:f.permit,max:f.max,keys:Object.keys(f)}));
   const empty=fish.filter(f=>!f.loc?.length).map(f=>({...f}));
   const locationNames=locs.map((l,i)=>({i,name:l.n??l.name??l[0]??String(i),parent:parentWater(i),fish:fish.filter(f=>f.loc?.includes(parentWater(i))).map(f=>f.id)}));
   const images=[];
   for(const f of fish){
     const p=embeddedPhotoPack['f'+f.id],r={id:f.id,fields:{}};
     for(const k of ['src','thumb']){
       const im=new Image();
       try{im.src=p?.[k]||'';await im.decode();r.fields[k]=[im.naturalWidth,im.naturalHeight]}catch(e){r.fields[k]=null}
     }
     images.push(r);
   }
   const oldLoc=s.loc,oldBait=s.selected;
   const poolCoverage=[];
   for(let i=0;i<locs.length;i++){
     s.loc=i;const ids=new Set(),unrecognized=[];
     for(const [name] of baits){s.selected=name;for(const v of currentBaitPool()){
       const id=typeof v==='number'?v:v?.id??v?.f?.id??v?.fish?.id??(typeof v?.f==='number'?v.f:undefined)??(Array.isArray(v)?(typeof v[0]==='number'?v[0]:v[0]?.id):undefined);
       if(Number.isInteger(id))ids.add(id);else if(unrecognized.length<1)unrecognized.push(JSON.stringify(v).slice(0,450));
     }}
     poolCoverage.push({i,parent:parentWater(i),ids:[...ids],unrecognized});
   }
   s.loc=oldLoc;s.selected=oldBait;
   return {rows,empty,locationNames,images,poolCoverage,missingKeys:allPhotoKeys().filter(k=>!hasPhoto(k)),poolSource:currentBaitPool.toString()};
 });
 console.log('CATALOG_EMPTY_LOC',JSON.stringify(report.empty));
 console.log('CATALOG_LOCATIONS',JSON.stringify(report.locationNames));
 console.log('CATALOG_CATCH_POOLS',JSON.stringify(report.poolCoverage));
 console.log('CATALOG_POOL_SOURCE',report.poolSource.slice(0,6500));
 console.log('CATALOG_IMAGE_STATUS',JSON.stringify({total:report.images.length,bad:report.images.filter(r=>!r.fields.src||!r.fields.thumb||r.fields.src[0]!==1280||r.fields.src[1]!==960||r.fields.thumb[0]!==240||r.fields.thumb[1]!==180),missingKeys:report.missingKeys}));
 fs.writeFileSync(out+'/report.json',JSON.stringify({...report,errors},null,2));
 assert.equal(report.rows.length,103);
 assert.equal(new Set(report.rows.map(r=>r.id)).size,103);
 assert.ok(report.rows.every(r=>r.name&&Number.isFinite(r.max)&&Array.isArray(r.locations)&&r.locations.every(i=>Number.isInteger(i)&&i>=0&&i<20)));
 assert.equal(report.missingKeys.length,0);
 assert.ok(report.images.every(r=>r.fields.src?.join('x')==='1280x960'&&r.fields.thumb?.join('x')==='240x180'),'Missing or non-HD fish images');
 assert.deepEqual(errors,[]);
 // Empty habitat entries are reported explicitly, and not silently repaired.
 assert.ok(report.locationNames.every(l=>l.fish.length>0),'Empty effective location');
 assert.ok(report.poolCoverage.every(p=>p.ids.length>0&&!p.unrecognized.length),'Unknown or empty catch pool '+JSON.stringify(report.poolCoverage.filter(p=>!p.ids.length||p.unrecognized.length)));
 for(const [id,water] of [[52,2],[57,2],[59,2],[67,4],[82,4],[91,4],[92,4],[93,4]]) {
   assert.ok(report.poolCoverage.filter(p=>p.parent===water).every(p=>p.ids.includes(id)),'Restored fish not in effective bait pool: '+id);
 }
 for(const id of [57,59,82,93])assert.equal(report.rows.find(f=>f.id===id).permit,'release','Release protection '+id);
 assert.equal(report.empty.length,0,'Fish with no assigned habitat: '+report.empty.map(f=>f.n).join(', '));
}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
