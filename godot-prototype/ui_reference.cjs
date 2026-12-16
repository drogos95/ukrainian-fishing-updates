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
  // Run the original procedural builder in a disposable renderer closure.
  const catalogue=await page.evaluate(()=>{
   const src=String(createTackleRenderer);
   const anchor='return {V,setGear,advance,sample,hide,show,dispose,debug,hitTackle,isLost:()=>lost};';
   if(src.split(anchor).length!==2)throw Error('Original renderer signature changed');
   const patched=src.replace(anchor,'return {catalog:()=>({rods,reels}),extract:(m,r,e,p)=>{setGear(m,r,e);rodRot={x:0,y:0,z:0,bend:0};theta=0;showLine=false;ensureGeometry();const origin=p==="reel"?mountPoint:[0,0,0],groups=new Map();for(const t of meshes){if(t.part!==p)continue;const k=JSON.stringify([t.motion,t.mat,t.kind]);if(!groups.has(k))groups.set(k,{motion:t.motion,mat:t.mat,kind:t.kind,pos:[],normals:[]});const g=groups.get(k);for(let i=0;i<3;i++){g.pos.push(...sub(t.p[i],origin));g.normals.push(...norm(t.n[i]));}}return {groups:[...groups.values()],mount:mountPoint,length:rodLength,guides:guidePoints,apertures:guideApertures.map(g=>({center:rodWorld(g.center),inner:g.inner})),motionRig:{...motionRig,anchor:sub(motionRig.anchor,origin)},proportions:proportionAudit};}};');
   window.__exportRig=eval('('+patched+')')(true);
   return window.__exportRig.catalog();
  });
  assert.deepEqual(Object.fromEntries(Object.entries(catalogue.rods).map(([k,v])=>[k,v.length])),{float:6,spin:6,feeder:4});
  assert.equal(catalogue.reels.length,6);
  const modelDir=path.join(out,'rig3d');fs.mkdirSync(modelDir,{recursive:true});
  function saveGLB(name,groups){
   const d={asset:{version:'2.0',generator:'Original r247 procedural tackle'},scene:0,scenes:[{nodes:[]}],nodes:[],meshes:[],materials:[],buffers:[{byteLength:0}],bufferViews:[],accessors:[]};
   let chunks=[],offset=0;const motions=new Map();
   function accessor(values,pos){
    assert.ok(values.length>0&&values.length%3===0&&values.every(Number.isFinite));
    const b=Buffer.alloc(values.length*4),min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity];
    for(let i=0;i<values.length;i++){b.writeFloatLE(values[i],i*4);const v=b.readFloatLE(i*4),k=i%3;min[k]=Math.min(min[k],v);max[k]=Math.max(max[k],v);}
    const view=d.bufferViews.length;d.bufferViews.push({buffer:0,byteOffset:offset,byteLength:b.length,target:34962});chunks.push(b);offset+=b.length;
    const id=d.accessors.length;d.accessors.push({bufferView:view,componentType:5126,count:values.length/3,type:'VEC3',...(pos?{min,max}:{})});return id;
   }
   for(const g of groups){
    assert.equal(g.pos.length,g.normals.length);assert.equal(g.pos.length%9,0);
    const [r,green,b,shine,metal]=g.mat,material=d.materials.length;
    d.materials.push({name:'original-kind-'+g.kind,pbrMetallicRoughness:{baseColorFactor:[r,green,b,1],metallicFactor:metal,roughnessFactor:({1:.86,2:.27,3:.52,4:.84,5:.32,6:.58,7:.20,8:.16}[g.kind]??.5)},doubleSided:true,extras:{originalShine:shine,originalKind:g.kind}});
    if(!motions.has(g.motion))motions.set(g.motion,[]);
    motions.get(g.motion).push({attributes:{POSITION:accessor(g.pos,true),NORMAL:accessor(g.normals,false)},material,mode:4});
   }
   for(const [motion,primitives] of motions){const mesh=d.meshes.length;d.meshes.push({name:motion,primitives});d.scenes[0].nodes.push(d.nodes.length);d.nodes.push({name:motion,mesh});}
   d.buffers[0].byteLength=offset;
   const raw=Buffer.from(JSON.stringify(d)),json=Buffer.concat([raw,Buffer.alloc((4-raw.length%4)%4,32)]),bin=Buffer.concat(chunks);
   const h=Buffer.alloc(12);h.write('glTF');h.writeUInt32LE(2,4);h.writeUInt32LE(12+8+json.length+8+bin.length,8);
   const j=Buffer.alloc(8);j.writeUInt32LE(json.length);j.write('JSON',4);
   const k=Buffer.alloc(8);k.writeUInt32LE(bin.length);k.write('BIN\0',4);
   const file=Buffer.concat([h,j,json,k,bin]);assert.equal(file.length,h.readUInt32LE(8));
   fs.writeFileSync(path.join(modelDir,name+'.glb'),file);
   return {file:name+'.glb',triangles:groups.reduce((n,g)=>n+g.pos.length/9,0),parts:[...motions.keys()]};
  }
  const manifest={source:'r247 createTackleRenderer',coordinates:'metres, +X along blank, reel origin at rod mount',rods:{},reels:[]};
  for(const [mode,items] of Object.entries(catalogue.rods)){
   manifest.rods[mode]=[];
   for(let i=0;i<items.length;i++){
    const m=await page.evaluate(({mode,i})=>window.__exportRig.extract(mode,i,0,'rod'),{mode,i});
    const result=saveGLB('rod-'+mode+'-'+i,m.groups);
    assert.ok(result.triangles>1000&&m.guides.length>=7);
    assert.equal(m.apertures.length,m.guides.length);
    for(let j=0;j<m.apertures.length;j++){
     const a=m.apertures[j];
     assert.ok(a.inner>0&&a.center.every(Number.isFinite));
     assert.ok(Math.abs(Math.hypot(...a.center.map((v,k)=>v-m.guides[j][k]))-(a.inner-.0004))<1e-8,'Original guide lip and aperture mismatch');
    }
    manifest.rods[mode].push({...result,name:items[i][0],mount:m.mount,length:m.length,guides:m.guides,apertures:m.apertures,proportions:m.proportions});
   }
  }
  for(let i=0;i<catalogue.reels.length;i++){
   const m=await page.evaluate(i=>window.__exportRig.extract('float',0,i,'reel'),i);
   const result=saveGLB('reel-'+i,m.groups);
   assert.ok(result.triangles>1000&&['static','rotor','handle','spool','shaft'].every(p=>result.parts.includes(p)));
   manifest.reels.push({...result,name:catalogue.reels[i][0],motionRig:m.motionRig,proportions:m.proportions});
  }
  fs.writeFileSync(path.join(modelDir,'manifest.json'),JSON.stringify(manifest,null,2));
  console.log('ORIGINAL_3D_EXPORT_PASS',16,6);

 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
