const assert=require('node:assert/strict');
const vm=require('node:vm');
const fs=require('node:fs');
const code=fs.readFileSync(__dirname+'/bridge.js','utf8');
function test({session=true,supported=true,loading=false,broken=false,noSDK=false}={}){
  const calls=[], dataset={}, listeners={};
  const app={initData:session?'test-session':'',isVersionAtLeast:v=>supported,
    expand(){calls.push('expand');if(broken)throw Error('unsupported');},
    disableVerticalSwipes(){calls.push('swipes');},ready(){calls.push('ready');}};
  const document={readyState:loading?'loading':'complete',documentElement:{dataset},
    addEventListener:(name,fn,opts)=>{assert.equal(opts.once,true);listeners[name]=fn;}};
  vm.runInNewContext(code,{window:noSDK?{}:{Telegram:{WebApp:app}},document,console:{warn(){}}});
  if(loading){assert.deepEqual(calls,[]);listeners.DOMContentLoaded();}
  return {calls,dataset};
}
assert.deepEqual(test().calls,['expand','swipes','ready']);
assert.deepEqual(test({supported:false}).calls,['expand','ready']);
assert.deepEqual(test({loading:true}).calls,['expand','swipes','ready']);
assert.deepEqual(test({broken:true}).calls,['expand','swipes','ready']);
assert.deepEqual(test({session:false}).calls,[]);
assert.deepEqual(test({noSDK:true}).calls,[]);
assert.equal(test().dataset.telegramMiniApp,'true');
assert.equal(test({session:false}).dataset.telegramMiniApp,undefined);
console.log('PASS Telegram bridge: compatibility, fallback and DOM readiness');
