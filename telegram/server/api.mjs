// Telegram Mini App API foundation. No public deploy, no Android writes.
const enc = new TextEncoder();
const MAX_BODY = 256 * 1024;
const MAX_AGE = 3600;
const metrics = Object.freeze({xp:'xp',count:'catch_count',weight:'catch_grams',trophy:'trophy_grams'});
const periodMetrics=Object.freeze({xp:'SUM(c.xp)',count:'COUNT(*)',weight:'SUM(c.grams)',trophy:'MAX(c.grams)'});
// UTC calendar periods, Monday start; end is exclusive.
export function rankingWindow(period,now){
  if(period==='all')return null;
  if(period!=='week'&&period!=='month')throw new HttpError(400,'invalid_period');
  const start=new Date(now*1000);
  start.setUTCHours(0,0,0,0);
  if(period==='week')start.setUTCDate(start.getUTCDate()-((start.getUTCDay()+6)%7));
  else start.setUTCDate(1);
  const end=new Date(start);
  if(period==='week')end.setUTCDate(end.getUTCDate()+7);
  else end.setUTCMonth(end.getUTCMonth()+1);
  return {start:start.getTime()/1000,end:end.getTime()/1000};
}
const json = (value,status=200) => new Response(JSON.stringify(value),{status,headers:{
  'content-type':'application/json; charset=utf-8','cache-control':'no-store',
  'x-content-type-options':'nosniff'
}});
class HttpError extends Error { constructor(status,message){super(message);this.status=status;} }
async function hmac(key,data){
  const k=await crypto.subtle.importKey('raw',key,{name:'HMAC',hash:'SHA-256'},false,['sign']);
  return new Uint8Array(await crypto.subtle.sign('HMAC',k,enc.encode(data)));
}
export async function authenticate(raw,token,now=Math.floor(Date.now()/1000)){
  if(typeof raw!=='string'||!raw||raw.length>8192||!token) return null;
  const p=new URLSearchParams(raw), seen=new Set();
  for(const [key] of p){if(seen.has(key))return null;seen.add(key);}
  const hash=p.get('hash');
  if(!hash||!/^[a-f0-9]{64}$/.test(hash))return null;
  p.delete('hash');
  const data=[...p.entries()].sort(([a],[b])=>a<b?-1:a>b?1:0).map(([k,v])=>k+'='+v).join('\n');
  const expected=await hmac(await hmac(enc.encode('WebAppData'),token),data);
  let diff=0;
  for(let i=0;i<32;i++)diff|=expected[i]^parseInt(hash.slice(i*2,i*2+2),16);
  if(diff!==0)return null;
  return readSignedUser(p,now);
}
function readSignedUser(p,now){
  const auth=p.get('auth_date');
  if(!auth||!/^\d+$/.test(auth))return null;
  const age=now-Number(auth);
  if(!Number.isFinite(age)||age < -30||age>MAX_AGE)return null;
  try{
    const u=JSON.parse(p.get('user'));
    if(!Number.isSafeInteger(u.id)||u.id<=0)return null;
    const name=[u.first_name,u.last_name].filter(v=>typeof v==='string').join(' ').trim();
    return {id:String(u.id),name:[...name].slice(0,60).join('')||'Рибалка'};
  }catch{return null;}
}
// https://core.telegram.org/bots/webapps#validating-data-for-third-party-use
// Use only Telegram's production key in the request handler. No bot secret on
// static hosting and no bot ID, verifier key or player ID chosen by the caller.
const telegramKey=Uint8Array.from('e7bf03a2fa4602af4580703d88dda5bb59f32ed8b02a56c187fe7d34caed242d'.match(/../g),v=>parseInt(v,16));
export async function verifyLaunch(raw,botId,now,publicKey=telegramKey){
  if(typeof raw!=='string'||!raw||raw.length>8192||!/^[1-9][0-9]{0,15}$/.test(botId))return null;
  const fields=new URLSearchParams(raw);
  const seen=new Set();
  for(const [k,v] of fields){
    if(seen.has(k)||!/^[A-Za-z0-9_]+$/.test(k)||/[\r\n]/.test(v))return null;
    seen.add(k);
  }
  const sig=fields.get('signature');
  if(!sig||!/^[A-Za-z0-9_-]{86}(?:==)?$/.test(sig))return null;
  fields.delete('signature');
  fields.delete('hash');
  fields.sort();
  const message=botId+':WebAppData\n'+[...fields].map(([k,v])=>k+'='+v).join('\n');
  const bytes=Uint8Array.from(atob(sig.slice(0,86).replace(/-/g,'+').replace(/_/g,'/')+'=='),c=>c.charCodeAt(0));
  const key=await crypto.subtle.importKey('raw',publicKey,'Ed25519',false,['verify']);
  return await crypto.subtle.verify('Ed25519',key,bytes,enc.encode(message))?readSignedUser(fields,now):null;
}
async function body(req){
  if((req.headers.get('content-type')||'').split(';')[0].trim().toLowerCase()!=='application/json')
    throw new HttpError(415,'json_required');
  if(Number(req.headers.get('content-length'))>MAX_BODY)throw new HttpError(413,'save_too_large');
  if(!req.body)throw new HttpError(400,'missing_body');
  const reader=req.body.getReader(), chunks=[]; let size=0;
  try{
    while(true){
      const {value,done}=await reader.read();if(done)break;
      size+=value.length;if(size>MAX_BODY){await reader.cancel();throw new HttpError(413,'save_too_large');}
      chunks.push(value);
    }
    const bytes=new Uint8Array(size);let at=0;
    for(const chunk of chunks){bytes.set(chunk,at);at+=chunk.length;}
    const v=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(bytes));
    if(!v||typeof v!=='object'||Array.isArray(v))throw Error('object required');
    return v;
  }catch(e){if(e instanceof HttpError)throw e;throw new HttpError(400,'invalid_json');}
}
function payload(v){
  if(!v||typeof v!=='object'||Array.isArray(v))throw new HttpError(400,'invalid_save');
  return JSON.stringify(v);
}
export default {async fetch(req,env){
  try{
    const url=new URL(req.url), path=url.pathname;
    if(!path.startsWith('/api/'))return json({error:'not_found'},404);
    if((!env.BOT_TOKEN&&!env.BOT_ID)||!env.DB)return json({error:'not_configured'},503);
    // Same-origin frontend only. Never accept account id from client payload.
    const origin=req.headers.get('origin');
    if(origin&&origin!==url.origin)return json({error:'origin_denied'},403);
    const auth=req.headers.get('authorization')||'';
    const raw=auth.startsWith('tma ')?auth.slice(4):'';
    const user=env.BOT_ID
      ?await verifyLaunch(raw,env.BOT_ID,Math.floor(Date.now()/1000))
      :await authenticate(raw,env.BOT_TOKEN);
    if(!user)return json({error:'telegram_auth_required'},401);
    const db=env.DB, id=user.id, now=Math.floor(Date.now()/1000);
    const q=(sql,...args)=>db.prepare(sql).bind(...args);
    await q('INSERT INTO players(telegram_id,display_name) VALUES(?,?) ON CONFLICT(telegram_id) DO NOTHING',id,user.name).run();
    if(req.method==='GET'&&path==='/api/me'){
      const row=await q('SELECT display_name,ranking_opt_in FROM players WHERE telegram_id=?',id).first();
      return json({name:row.display_name,rankingOptIn:!!row.ranking_opt_in});
    }
    if(req.method==='PUT'&&path==='/api/me/ranking'){
      const b=await body(req);
      if(typeof b.optIn!=='boolean')throw new HttpError(400,'opt_in_required');
      // Ranking uses a player-chosen alias, not Telegram username or ID.
      const alias=typeof b.alias==='string'?b.alias.trim():'';
      if(b.optIn&&(!alias||[...alias].length>40||/[\x00-\x1f\x7f]/.test(alias)))throw new HttpError(400,'invalid_alias');
      await q('UPDATE players SET ranking_opt_in=?,display_name=CASE WHEN ?=1 THEN ? ELSE display_name END WHERE telegram_id=?',
        +b.optIn,+b.optIn,alias,id).run();
      return json({ok:true});
    }
    if(req.method==='GET'&&path==='/api/leaderboard'){
      const metric=url.searchParams.get('metric')||'xp';
      if(!Object.hasOwn(metrics,metric))throw new HttpError(400,'invalid_metric');
      const period=url.searchParams.get('period')||'all';
      const window=rankingWindow(period,now);
      const species=url.searchParams.get('species');
      if(species!==null&&(!/^[a-zA-Z0-9_-]{1,80}$/.test(species)||metric!=='trophy'))throw new HttpError(400,'invalid_species');
      const column=metrics[metric];
      let rows;
      if(!window&&species===null){
        rows=await q('SELECT p.display_name AS name,s.'+column+' AS value,CASE WHEN p.telegram_id=? THEN 1 ELSE 0 END AS self FROM verified_scores s JOIN players p ON p.telegram_id=s.telegram_id WHERE p.ranking_opt_in=1 ORDER BY s.'+column+' DESC,s.telegram_id ASC LIMIT 100',id).all();
      }else{
        const conditions=['p.ranking_opt_in=1'],args=[id];
        if(window){conditions.push('c.caught_at>=? AND c.caught_at<?');args.push(window.start,Math.min(window.end,now+1));}
        if(species!==null){conditions.push('c.species_id=?');args.push(species);}
        rows=await q('SELECT p.display_name AS name,'+periodMetrics[metric]+' AS value,CASE WHEN p.telegram_id=? THEN 1 ELSE 0 END AS self FROM verified_catches c JOIN players p ON p.telegram_id=c.telegram_id WHERE '+conditions.join(' AND ')+' GROUP BY p.telegram_id,p.display_name ORDER BY value DESC,p.telegram_id ASC LIMIT 100',...args).all();
      }
      return json({metric,period,species,window,rows:rows.results.map((r,i)=>({rank:i+1,name:r.name,value:r.value,self:!!r.self}))});
    }
    if(req.method==='GET'&&path==='/api/save'){
      const row=await q('SELECT revision,payload,updated_at FROM saves WHERE telegram_id=?',id).first();
      return json(row?{revision:row.revision,save:JSON.parse(row.payload),updatedAt:row.updated_at}:{revision:0,save:null});
    }
    if(req.method==='PUT'&&path==='/api/save'){
      const b=await body(req), rev=b.revision, data=payload(b.save);
      if(!Number.isSafeInteger(rev)||rev<0||rev>=Number.MAX_SAFE_INTEGER)throw new HttpError(400,'invalid_revision');
      const result=rev===0
        ?await q('INSERT INTO saves(telegram_id,revision,payload,updated_at) VALUES(?,1,?,?) ON CONFLICT(telegram_id) DO NOTHING',id,data,now).run()
        :await q('UPDATE saves SET revision=revision+1,payload=?,updated_at=? WHERE telegram_id=? AND revision=?',data,now,id,rev).run();
      if(result.meta.changes!==1)return json({error:'revision_conflict'},409);
      return json({revision:rev+1});
    }
    if(req.method==='POST'&&path==='/api/import'){
      const b=await body(req), data=payload(b.save);
      // Stage untrusted legacy save only; no overwrite of active saves or scores.
      const r=await q('INSERT INTO imports(telegram_id,payload,received_at) VALUES(?,?,?) ON CONFLICT(telegram_id) DO NOTHING',id,data,now).run();
      if(r.meta.changes!==1)return json({error:'import_already_pending'},409);
      return json({status:'pending_validation'},202);
    }
    if(req.method==='GET'&&path==='/api/import'){
      const r=await q('SELECT received_at FROM imports WHERE telegram_id=?',id).first();
      return json({status:r?'pending_validation':'none',receivedAt:r?.received_at??null});
    }
    if(req.method==='DELETE'&&path==='/api/import'){
      await q('DELETE FROM imports WHERE telegram_id=?',id).run();return json({ok:true});
    }
    return json({error:'not_found'},404);
  }catch(e){
    if(e instanceof HttpError)return json({error:e.message},e.status);
    // Do not log initData, saves or secrets.
    return json({error:'internal_error'},500);
  }
}};
