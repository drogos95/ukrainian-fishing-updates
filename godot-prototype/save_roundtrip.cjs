const {chromium}=require('playwright'),fs=require('fs'),assert=require('node:assert/strict'),{execFileSync}=require('node:child_process');
(async()=>{
 const browser=await chromium.launch({executablePath:execFileSync('which',['google-chrome']).toString().trim(),args:['--no-sandbox'],headless:true});
 try{
 const page=await browser.newPage();
 await page.goto('file:///tmp/stable.html',{waitUntil:'load',timeout:90000});
 await page.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady);
 const raw=await page.evaluate(()=>{s.money=123456;s.xp=1200;s.loc=5;s.bag=[{id:0,w:1.25,loc:0}];s.records={0:1.25};s._migrationProbe={unknown:[1,'test',true]};return JSON.stringify(s)});
 fs.writeFileSync('/tmp/legacy-save.json',raw);
 execFileSync(process.env.GODOT,['--headless','--path','godot-prototype','--script','res://test_save_bridge.gd','--','/tmp/legacy-save.json','/tmp/godot-save.json'],{stdio:'inherit',timeout:60000});
 const exported=fs.readFileSync('/tmp/godot-save.json','utf8');
 assert.deepEqual(JSON.parse(exported),JSON.parse(raw));
 const imported=await page.evaluate(raw=>parseImportedSave(raw,false),exported);
 assert.equal(imported.money,123456);assert.equal(imported.xp,1200);assert.equal(imported.loc,5);assert.deepEqual(imported.bag,JSON.parse(raw).bag);assert.deepEqual(imported._migrationProbe,JSON.parse(raw)._migrationProbe);
 console.log('HTML_GODOT_HTML_ROUNDTRIP_PASS');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)});
