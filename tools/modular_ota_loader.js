(() => {
'use strict';
const $=id=>document.getElementById(id);
const status=$('otaStatus'),progress=$('otaProgress'),error=$('otaError'),retry=$('otaRetry'),rollback=$('otaRollback');
const native=location.origin==='https://appassets.androidplatform.net';
let running=false;
const req=r=>new Promise((ok,no)=>{r.onsuccess=()=>ok(r.result);r.onerror=()=>no(r.error);});
const done=t=>new Promise((ok,no)=>{t.oncomplete=ok;t.onabort=()=>no(t.error||new Error('Запис скасовано'));t.onerror=()=>no(t.error);});
async function open(){
 const r=indexedDB.open('uf_modular_ota_v1',1);
 r.onupgradeneeded=()=>r.result.createObjectStore('parts');
 return req(r);
}
async function get(db,key){return req(db.transaction('parts','readonly').objectStore('parts').get(key));}
async function put(db,key,bytes){const t=db.transaction('parts','readwrite'),p=done(t);t.objectStore('parts').put(bytes,key);await p;}
async function hash(bytes){return Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),b=>b.toString(16).padStart(2,'0')).join('');}
async function valid(bytes,p){return bytes instanceof ArrayBuffer&&bytes.byteLength===p.size&&await hash(bytes)===p.sha;}
async function download(p){
 const controller=new AbortController(),timeout=setTimeout(()=>controller.abort(),120000);
 try{
  const u=new URL(p.url);
  if(u.protocol!=='https:')throw Error('Потрібне HTTPS');
  const r=await fetch(u.href,{mode:'cors',credentials:'omit',cache:'no-store',redirect:'error',signal:controller.signal});
  if(!r.ok)throw Error('HTTP '+r.status);
  if(!r.body||!r.body.getReader){const b=await r.arrayBuffer();if(b.byteLength!==p.size)throw Error('Розмір частини не збігається');return b;}
  const reader=r.body.getReader(),bytes=new Uint8Array(p.size);let used=0;
  try{while(true){const x=await reader.read();if(x.done)break;if(x.value.byteLength>p.size-used)throw Error('Частина завелика');bytes.set(x.value,used);used+=x.value.byteLength;}
  if(used!==p.size)throw Error('Неповна частина');return bytes.buffer;
  }finally{try{await reader.cancel()}catch(e){}}
 }finally{clearTimeout(timeout)}
}
async function run(){
 if(running)return;running=true;retry.hidden=true;error.textContent='';let db;
 try{
  if(!window.crypto||!crypto.subtle||!window.indexedDB)throw Error('Ця оболонка не підтримує перевірене локальне кешування');
  db=await open();
  const whole=new Uint8Array(OTA_META.size);let offset=0,number=0;
  for(const p of OTA_META.parts){
   status.textContent='Ресурси '+(++number)+' / '+OTA_META.parts.length;
   let bytes=await get(db,p.sha);
   if(!await valid(bytes,p)){
    bytes=await download(p);
    if(!await valid(bytes,p))throw Error('Контрольна сума частини не збігається');
    await put(db,p.sha,bytes);
   }
   whole.set(new Uint8Array(bytes),offset);offset+=p.size;progress.value=offset/OTA_META.size;
  }
  if(offset!==OTA_META.size||await hash(whole)!==OTA_META.sha)throw Error('Контрольна сума гри не збігається');
  const html=new TextDecoder('utf-8',{fatal:true}).decode(whole);
  if(!/^<!doctype html/i.test(html))throw Error('Некоректний HTML гри');
  db.close();db=null;
  status.textContent='Запускаємо гру…';
  // Native onPageFinished may already have run on the loading screen.
  // Reset its guards; the signed bridge repairs the UI only if reinjection did not occur.
  delete window.__fishShell;delete window.fishUpdateUI;
  document.open();
  document.write(html.replace(/<\/body\s*>/i,()=>'<script>'+OTA_BRIDGE+'</'+'script></body>'));
  document.close();
 }catch(e){
  if(db)db.close();status.textContent='Не вдалося завантажити ресурси';
  error.textContent=e&&e.message?e.message:String(e);retry.hidden=false;
 }finally{running=false}
}
retry.onclick=run;
rollback.hidden=!native;
rollback.onclick=()=>{if(confirm('Повернути попередню встановлену версію?'))location.href=location.origin+'/native/update/rollback-confirm';};
run();
})();