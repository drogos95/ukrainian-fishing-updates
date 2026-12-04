const assert=require('node:assert/strict');
const fs=require('node:fs'),vm=require('node:vm');
const {parseSave,api,formatValue}=require('./player-ui.js');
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
  const nodes=[];
  function element(tag){return {tag,children:[],append(...n){this.children.push(...n);},setAttribute(){},addEventListener(){}};}
  const grid=element('div');
  const document={readyState:'complete',querySelector(s){assert.equal(s,'#intro .homegrid');return grid;},getElementById(){return null;},createElement:element,head:element('head'),body:element('body')};
  vm.runInNewContext(script,{window:{},document});
  assert.equal(grid.children.length,0);
  vm.runInNewContext(script,{window:{Telegram:{WebApp:{initData:'signed'}}},document});
  assert.deepEqual(grid.children.map(n=>n.id),['tgRankingButton','tgImportButton']);
  console.log('PASS Telegram player UI: browser isolation, menu insertion, file limits and API requests');
}
main().catch(e=>{console.error(e);process.exitCode=1;});
