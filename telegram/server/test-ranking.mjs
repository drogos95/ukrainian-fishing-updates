import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {DatabaseSync} from 'node:sqlite';
import {createHmac} from 'node:crypto';
import worker,{verifyLaunch} from './api.mjs';

const now=Math.floor(Date.now()/1000);
// Throwaway fixtures only. The HTTP route always pins Telegram's real key.
const key=await crypto.subtle.generateKey('Ed25519',true,['sign','verify']);
const pub=await crypto.subtle.exportKey('raw',key.publicKey);
const user=JSON.stringify({id:125,first_name:'Рибалка'});
const message='1001:WebAppData\nauth_date='+now+'\nuser='+user;
const sig=await crypto.subtle.sign('Ed25519',key.privateKey,new TextEncoder().encode(message));
const launch=new URLSearchParams({user,signature:Buffer.from(sig).toString('base64url'),auth_date:now,hash:'ignored'}).toString();
assert.equal((await verifyLaunch(launch,'1001',now,pub)).id,'125');
assert.equal(await verifyLaunch(launch,'1002',now,pub),null);
assert.equal(await verifyLaunch(launch,'1001',now+3601,pub),null);
assert.equal(await verifyLaunch(launch+'&user=another','1001',now,pub),null);
assert.equal(await verifyLaunch(launch,'1001',now),null);

const db=new DatabaseSync(':memory:');
db.exec(readFileSync(new URL('schema.sql',import.meta.url),'utf8'));
const DB={prepare(sql){const q=db.prepare(sql);return {bind(...v){return {
  async run(){return {meta:q.run(...v)}},async first(){return q.get(...v)},
  async all(){return {results:q.all(...v)}}
}}}}};
const token='1001:local-only-fixture';
function signed(id){
  const data=new URLSearchParams({auth_date:now,user:JSON.stringify({id,first_name:'Private'})});
  const k=createHmac('sha256','WebAppData').update(token).digest();
  data.set('hash',createHmac('sha256',k).update([...data].map(a=>a.join('=')).join('\n')).digest('hex'));
  return data.toString();
}
async function call(id,path,body,env={DB,BOT_TOKEN:token},code=200){
  const r=await worker.fetch(new Request('https://test.invalid/api/'+path,{
    method:body?'PUT':'GET',body:body?JSON.stringify(body):undefined,
    headers:{authorization:'tma '+signed(id),'content-type':'application/json'}}),env);
  assert.equal(r.status,code);return r.json();
}
await call(1,'me',null,{DB,BOT_ID:'1001',BOT_TOKEN:token},401);
for(const id of [1,2,3])await call(id,'me/ranking',{optIn:id!==3,alias:'Player '+id});
const put=db.prepare('INSERT INTO verified_catches VALUES(?,?,?,?,?,?) ON CONFLICT(event_id) DO NOTHING');
for(const row of [['a','1','pike',900,4,now],['b','1','carp',600,3,now],
                  ['c','2','carp',1400,8,now],['d','3','carp',2800,19,now],
                  ['e','2','carp',400,2,now-40*86400]]){put.run(...row);put.run(...row)}
for(const [metric,values] of Object.entries({count:[2,2],weight:[1800,1500],xp:[10,7],trophy:[1400,900]})){
  const {rows}=await call(1,'leaderboard?metric='+metric);
  assert.deepEqual(rows.map(r=>r.value),values);
  assert(rows.every(r=>r.name==='Player 1'||r.name==='Player 2'));
  assert.equal(rows.find(r=>r.self).name,'Player 1');
}
for(const period of ['week','month']){
  const {rows}=await call(2,'leaderboard?metric=weight&period='+period);
  assert.deepEqual(rows.map(r=>r.value),[1500,1400]);
}
assert.deepEqual((await call(2,'leaderboard?metric=trophy&species=carp')).rows.map(r=>r.value),[1400,600]);
await call(1,'me/ranking',{optIn:false});
assert.deepEqual((await call(2,'leaderboard')).rows.map(r=>r.name),['Player 2']);
db.close();
console.log('PASS signed launch fixtures + SQLite ranking: opt-in, periods, species, duplicate events and four metrics');
