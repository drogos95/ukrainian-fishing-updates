import assert from 'node:assert/strict';
import {createHmac,webcrypto} from 'node:crypto';
import worker,{authenticate} from './api.mjs';
if(!globalThis.crypto)globalThis.crypto=webcrypto;
const token='123456:test-only-token',now=Math.floor(Date.now()/1000);
function signed(user={id:42,first_name:'Test'},date=now){
  const p=new URLSearchParams({auth_date:String(date),user:JSON.stringify(user),query_id:'test'});
  const key=createHmac('sha256','WebAppData').update(token).digest();
  const data=[...p].sort(([a],[b])=>a<b?-1:a>b?1:0).map(([k,v])=>k+'='+v).join('\n');
  p.set('hash',createHmac('sha256',key).update(data).digest('hex'));
  return p.toString();
}
assert.deepEqual(await authenticate(signed(),token,now),{id:'42',name:'Test'});
assert.equal(await authenticate(signed(),token+'wrong',now),null);
assert.equal(await authenticate(signed(undefined,now-3601),token,now),null);
assert.equal(await authenticate(signed(undefined,now+31),token,now),null);
assert.equal(await authenticate(signed()+'&user=%7B%7D',token,now),null);
assert.equal(await authenticate(signed({id:-1}),token,now),null);
const p=new URLSearchParams(signed());p.set('user',JSON.stringify({id:99}));
assert.equal(await authenticate(p.toString(),token,now),null);
// Mock D1 to assert route isolation and write behavior, not SQLite execution.
let calls=[],changes=1;
const db={prepare(sql){return {bind(...args){calls.push({sql,args});return {
  async run(){return {meta:{changes}};},
  async first(){return null;},
  async all(){return {results:[]};}
};}};}};
const env={BOT_TOKEN:token,DB:db};
function request(path,method='GET',data,auth=signed(),extra={}){
  return worker.fetch(new Request('https://preview.example/api/'+path,{method,
    headers:{authorization:'tma '+auth,'content-type':'application/json',...extra},
    ...(data===undefined?{}:{body:JSON.stringify(data)})}),env);
}
assert.equal((await request('save','GET',undefined,'bad')).status,401);
assert.equal(calls.length,0);
assert.equal((await request('save','GET',undefined,signed(),{origin:'https://other.example'})).status,403);
assert.equal(calls.length,0);
assert.equal((await request('save','PUT',{revision:0,save:{xp:999},telegram_id:'99'})).status,200);
assert.equal(calls.at(-1).args[0],'42');
changes=0;
assert.equal((await request('save','PUT',{revision:3,save:{xp:999}})).status,409);
changes=1;calls=[];
assert.equal((await request('import','POST',{save:{xp:999}})).status,202);
assert.equal(calls.some(c=>/INSERT INTO imports/.test(c.sql)),true);
assert.equal(calls.some(c=>/verified_scores|INSERT INTO saves|UPDATE saves/.test(c.sql)),false);
assert.equal((await request('leaderboard?metric=xp')).status,200);
assert.equal((await request('leaderboard?metric=__proto__')).status,400);
assert.equal((await request('leaderboard','PUT',{xp:999})).status,404);
assert.equal((await request('save','PUT',{revision:0,save:{huge:'a'.repeat(270000)}})).status,413);
assert.equal((await request('me/ranking','PUT',{optIn:true})).status,400);
console.log('PASS Telegram API auth, isolation, save conflicts and import staging');
