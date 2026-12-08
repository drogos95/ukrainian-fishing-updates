const assert=require('node:assert/strict');
const fs=require('node:fs'),vm=require('node:vm');
const {parseSave,api,formatValue,localLedger,isGameUpdateButton}=require('./player-ui.js');
async function main(){
  assert.deepEqual(parseSave('{"xp":4}'),{xp:4});
  for(const value of ['[]','null','7','bad','{"x":"'+ 'a'.repeat(260000)+'"}'])assert.throws(()=>parseSave(value));
  assert.equal(formatValue('weight',1500),'1,5 кг');
  assert.equal(formatValue('xp',-1),'—');
  let calls=0;
  const send=async(path,options)=>{calls++;assert.equal(path,'/api/import');assert.equal(options.method,'POST');assert.equal(options.headers.authorization,'tma signed');assert.deepEqual(JSON.parse(options.body),{save:{xp:4}});return new Response('{"status":"pending_validation"}',{status:202});};
  assert.equal((await api('import','signed',{method:'POST',body:{save:{xp:4}}},send)).status,'pending_validation');
  await assert.rejects(api('import','',{},send),/Telegram/);assert.equal(calls,1);
  await assert.rejects(api('me','signed',{},async()=>new Response('{}',{status:503})),/не підключений/);
  const script=fs.readFileSync(__dirname+'/player-ui.js','utf8');
  assert.equal(isGameUpdateButton({textContent:'Оновлення Перевірити версію'}),true);
  assert.equal(isGameUpdateButton({textContent:'Збереження'}),false);
  assert.equal(isGameUpdateButton({id:'homeUpdateBtn'}),true);
  const nodes=[];
  function element(tag){return {tag,children:[],append(...n){this.children.push(...n);},setAttribute(){},addEventListener(){}};}
  const grid=element('div');
  const document={readyState:'complete',querySelector(s){assert.equal(s,'#intro .homegrid');return grid;},getElementById(){return null;},createElement:element,head:element('head'),body:element('body')};
  vm.runInNewContext(script,{window:{},document});
  assert.deepEqual(grid.children.map(n=>n.id),['tgRankingButton']);
  const ledger=localLedger(),t=Date.parse('2026-12-09T12:00:00Z');
  assert.equal(ledger.rows('count','all',t)[0].value,0);
  assert.equal(ledger.record({id:21,n:'Сміття',permit:'trash'},1,{parts:[['x',1]]},t),false);
  assert.equal(ledger.record({id:0,n:'Карась'},1.25,{gain:0,parts:[['Улов',20],['Рекорд',25]]},t),true);
  ledger.record({id:0,n:'Карась'},2,{parts:[['Улов',30]]},t-8*86400000);
  ledger.record({id:1,n:'Короп'},3,{parts:[['Улов',40]]},t-2*86400000);
  assert.equal(ledger.rows('count','all',t)[0].value,3);
  assert.equal(ledger.rows('count','week',t)[0].value,2);
  assert.equal(ledger.rows('weight','all',t)[0].value,6250);
  assert.equal(ledger.rows('trophy','all',t)[0].value,3000);
  assert.equal(ledger.rows('xp','week',t)[0].value,85);
  assert.equal(ledger.rows('species','all',t)[1].value,2000);
  assert.equal(ledger.rows('species','week',t)[1].value,1250);
  assert.equal(formatValue('species',1250),'1,25 кг');
  const restored=localLedger();assert.equal(restored.restore(JSON.parse(JSON.stringify(ledger.snapshot()))),true);
  assert.deepEqual(restored.rows('species','all',t),ledger.rows('species','all',t));
  assert.equal(restored.rows('weight','all',t)[0].value,6250);
  assert.equal(restored.restore([{id:0,name:'x',grams:-1,xp:0,at:t}]),false);
  assert.equal(restored.rows('count','all',t)[0].value,3);
  restored.record({id:0,n:'Карась'},.75,{parts:[]},t);
  assert.equal(restored.rows('count','all',t)[0].value,4);
  assert.equal(restored.rows('weight','all',t)[0].value,7000);
  grid.children.length=0;
  vm.runInNewContext(script,{window:{Telegram:{WebApp:{initData:'signed'}}},document});
  assert.deepEqual(grid.children.map(n=>n.id),['tgRankingButton','tgImportButton']);
  grid.children.length=0;
  const native=element('button');native.id='homeUpdateBtn';native.textContent='Оновлення';native.parentElement=grid;
  native.setAttribute=()=>{throw Error('Native update button must not be modified');};
  grid.children.push(native);grid.querySelectorAll=()=>[native];
  grid.insertBefore=(node,before)=>{const i=grid.children.indexOf(before);if(i<0)grid.children.push(node);else grid.children.splice(i,0,node);};
  vm.runInNewContext(script,{window:{},document});
  assert.deepEqual(grid.children.map(n=>n.id),['homeUpdateBtn','tgRankingButton']);
  assert.equal(grid.children[0],native);
  console.log('PASS Telegram player UI: browser isolation, menu insertion, file limits and API requests');
}

async function testNativeRestore(){
  // Execute the actual preview importer with synthetic catalog and storage.
  const html=fs.readFileSync(process.env.TELEGRAM_PREVIEW_HTML||'/tmp/telegram-preview/index.html','utf8');
  const start=html.indexOf('function capWormInventory(data)');
  const end=html.indexOf('function importSave(){',start);
  assert.ok(start>=0&&end>start,'native save functions missing');
  const valid={money:725,loc:0,items:{rod:0},wear:{rod:98},owned:{rod:[0]},bait:{'Хробак':75},bag:[{id:0,w:0.5}],records:{},permits:[],xp:120,frameRate:30};
  const old={money:15},calls=[];
  let agree=false;
  const ctx={window:{Telegram:{WebApp:{initData:'signed'}}},autoSaveReady:true,manualSaveBusy:false,
    locs:[{}],gear:{rod:[{}]},fish:[{}],fresh:()=>({started:false}),s:old,pending:null,
    openGameConfirm:async()=>{calls.push('confirm');return agree;},
    magnetLeave:()=>{},applyAutoSave:next=>{ctx.s=next;calls.push('apply');},
    refreshScene:()=>{},render:()=>{},MenuMusic:{setVolume(){}},LakeAudio:{update(){}},
    save:()=>calls.push('save'),autoSaveWrite:Promise.resolve(true),storage:false,
    SAVE_KEY:'test-save',loadedSaveKey:null,migrationStored:true,
    saveMenuMessage:msg=>calls.push(msg),drawPanel:()=>{},fmt:String,
    gameNotice:msg=>calls.push(msg)};
  vm.createContext(ctx);
  vm.runInContext(html.slice(start,end),ctx);
  const restore=ctx.window.TelegramGameRestore;
  assert.equal(typeof restore,'function');
  const file=(value,size)=>{const raw=typeof value==='string'?value:JSON.stringify(value);return {size:size??Buffer.byteLength(raw),text:async()=>raw};};
  await restore(file('\uFEFF'+JSON.stringify(valid)),false);
  assert.equal(ctx.s,old);
  assert.deepEqual(calls,[]);
  for(const invalid of ['broken',{}, {...valid,money:-1}, {...valid,loc:99},
    {...valid,items:{rod:99}}, {...valid,bag:[{id:0,w:0}]}]){
    await assert.rejects(restore(file(invalid),false));
  }
  await assert.rejects(restore(file(valid,50*1024*1024+1),false),/завеликий/);
  ctx.autoSaveReady=false;
  await assert.rejects(restore(file(valid),false),/завантажується/);
  ctx.autoSaveReady=true;ctx.manualSaveBusy=true;
  await assert.rejects(restore(file(valid),false),/завантажується/);
  ctx.manualSaveBusy=false;ctx.window.Telegram.WebApp.initData='';
  await assert.rejects(restore(file(valid),false),/Telegram required/);
  ctx.window.Telegram.WebApp.initData='signed';
  assert.equal(ctx.s,old);
  assert.deepEqual(calls,[]);
  await restore(file(valid),true);
  assert.equal(ctx.s,old);
  assert.deepEqual(calls,['confirm']);
  agree=true;calls.length=0;
  await restore(file(valid),true);
  assert.equal(ctx.s.money,725);assert.equal(ctx.s.xp,120);
  assert.equal(ctx.s.bag[0].w,0.5);assert.equal(ctx.s.items.rod,0);
  assert.equal(ctx.s.bait['Хробак'],50);assert.equal(ctx.s.frameRate,30);
  assert.equal(ctx.s.started,true);assert.equal(ctx.loadedSaveKey,'test-save');
  assert.deepEqual(calls.slice(0,3),['confirm','apply','save']);
  assert.match(calls[3],/Збережено/);
  ctx.autoSaveWrite=Promise.resolve(false);calls.length=0;
  await restore(file(valid),true);
  assert.match(calls[3],/Сховище недоступне/);
  console.log('PASS native Telegram restore: validation, cancellation, importer and persistence feedback');
}

main().then(testNativeRestore).catch(e=>{console.error(e);process.exitCode=1;});
