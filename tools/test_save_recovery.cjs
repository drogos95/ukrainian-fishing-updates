const assert=require('node:assert/strict');
const {chromium,webkit}=require('playwright');
(async()=>{for(const [name,engine] of [['Chromium',chromium],['WebKit',webkit]]){
 const browser=await engine.launch();
 try{const c=await browser.newContext();const p=await c.newPage();
 await p.goto('http://127.0.0.1:8765/game.html',{timeout:120000});
 await p.waitForFunction(()=>typeof autoSaveReady!=='undefined'&&autoSaveReady,undefined,{timeout:90000});
 const setup=await p.evaluate(async()=>{s.money=12345;s.xp=42;s.started=true;save();await autoSaveWrite;return {key:SAVE_KEY,raw:JSON.stringify(s)}});
 await p.evaluate(async({key,raw})=>{const blank=fresh();blank._savedAt=Date.now()+5000;localStorage.setItem(key,JSON.stringify(blank));const rejected=await writeAutoBackup(JSON.stringify(blank));if(rejected)throw Error('Blank replaced IndexedDB progress');},setup);
 await p.reload({timeout:120000});await p.waitForFunction(()=>autoSaveReady,undefined,{timeout:90000});
 assert.equal(await p.evaluate(()=>s.money),12345);
 const result=await p.evaluate(async()=>{save();await autoSaveWrite;const recovered=await recoveryCandidate();return {money:recovered?.money,blocked:(()=>{const prev=s;s=fresh();const result=save();s=prev;return result===false})()}});
 assert.equal(result.money,12345);assert.equal(result.blocked,true);
 await p.evaluate(async()=>{await autoSaveWrite;localStorage.removeItem(SAVE_KEY);const db=await openAutoSaveDb();await new Promise((res,rej)=>{const tx=db.transaction('saves','readwrite');tx.objectStore('saves').delete('current');tx.oncomplete=res;tx.onerror=rej})});
 await p.reload({timeout:120000});await p.waitForFunction(()=>autoSaveReady,undefined,{timeout:90000});
 assert.equal(await p.evaluate(()=>s.money),12345);
 await p.evaluate(()=>showPanel('saves'));assert.ok(await p.getByRole('button',{name:'Відновити резервну копію'}).count());
 console.log('PASS',name,'newer blank rejected, checkpoint recovery, menu');
 }finally{await browser.close()}
}})().catch(e=>{console.error(e);process.exit(1)});
