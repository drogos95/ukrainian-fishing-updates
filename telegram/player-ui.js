(() => {
  'use strict';
  const MAX_FILE=250*1024;
  const METRICS={xp:'Досвід',count:'Кількість риб',weight:'Вага улову',trophy:'Найбільший трофей'};
  function parseSave(text){
    if(typeof text!=='string'||new TextEncoder().encode(text).length>MAX_FILE)throw Error('Файл завеликий (максимум 250 КіБ).');
    let save;try{save=JSON.parse(text);}catch{throw Error('Оберіть JSON-файл експорту гри.');}
    if(!save||typeof save!=='object'||Array.isArray(save))throw Error('Невідомий формат збереження.');
    return save;
  }
  async function api(path,initData,options={},send=fetch){
    if(!initData)throw Error('Відкрийте гру через Telegram.');
    const {method='GET',body}=options;
    const response=await send('/api/'+path,{method,cache:'no-store',
      headers:{authorization:'tma '+initData,...(body===undefined?{}:{'content-type':'application/json'})},
      ...(body===undefined?{}:{body:JSON.stringify(body)})});
    const data=await response.json().catch(()=>null);
    if(!response.ok||!data){
      const messages={401:'Відкрийте гру заново через Telegram.',409:'Є незавершений імпорт або конфлікт збережень.',413:'Файл завеликий.',503:'Сервер ще не підключений.'};
      throw Error(messages[response.status]||'Сервер недоступний. Спробуйте пізніше.');
    }
    return data;
  }
  function formatValue(metric,value){
    if(!Number.isSafeInteger(value)||value<0)return '—';
    return metric==='weight'||metric==='trophy'||metric==='species'
      ?new Intl.NumberFormat('uk-UA',{maximumFractionDigits:3}).format(value/1000)+' кг'
      :new Intl.NumberFormat('uk-UA').format(value)+(metric==='xp'?' XP':'');
  }
  // Local, untrusted statistics. Never submit these to the leaderboard.
  const LEDGER_LIMIT=20000;
  function validEvent(e){return e&&Number.isInteger(e.id)&&e.id>=0&&typeof e.name==='string'&&e.name.length<=160&&Number.isSafeInteger(e.grams)&&e.grams>0&&Number.isSafeInteger(e.xp)&&e.xp>=0&&Number.isFinite(e.at)&&e.at>=0&&e.at<=8640000000000000;}
  function localLedger(){
    let events=[];
    return {
      record(f,kg,award,at=Date.now()){
        if(!f||f.permit==='trash'||!Number.isInteger(f.id)||typeof f.n!=='string'||!Number.isFinite(kg)||kg<=0||!Number.isFinite(at))return false;
        const grams=Math.round(kg*1000);
        if(!Number.isSafeInteger(grams)||grams<1)return false;
        const xp=Array.isArray(award?.parts)?award.parts.reduce((a,p)=>a+(Number.isSafeInteger(p?.[1])&&p[1]>0?p[1]:0),0):0;
        const event={id:f.id,name:f.n,grams,xp,at};if(events.length>=LEDGER_LIMIT||!validEvent(event))return false;
        events.push(event);return true;
      },
      snapshot(){return events.map(e=>({...e}));},
      restore(data){if(!Array.isArray(data)||data.length>LEDGER_LIMIT||!data.every(validEvent))return false;events=data.map(e=>({...e}));return true;},
      rows(metric,period,now=Date.now()){
        const begin=new Date(now);begin.setUTCHours(0,0,0,0);
        if(period==='week')begin.setUTCDate(begin.getUTCDate()-((begin.getUTCDay()+6)%7));
        if(period==='month')begin.setUTCDate(1);
        const selected=events.filter(e=>e.at<=now&&(period==='all'||e.at>=begin.getTime()));
        if(metric==='species'){
          const best=new Map();
          for(const e of selected){if(!best.has(e.id)||best.get(e.id).grams<e.grams)best.set(e.id,e);}
          return [...best.values()].sort((a,b)=>b.grams-a.grams||a.id-b.id).map((e,i)=>({rank:i+1,name:e.name,value:e.grams}));
        }
        const value=metric==='count'?selected.length:metric==='weight'?selected.reduce((a,e)=>a+e.grams,0):metric==='trophy'?selected.reduce((a,e)=>Math.max(a,e.grams),0):selected.reduce((a,e)=>a+e.xp,0);
        return [{rank:'—',name:'Мій результат',value,self:true}];
      }
    };
  }
  if(typeof module!=='undefined'&&module.exports){module.exports={parseSave,api,formatValue,localLedger,isGameUpdateButton};return;}
  const ledger=localLedger();
  let storageState='session',storageReady=false,writeId=0;
  const labBridge=window.__fishingLabIsolated&&window.__fishingLabRankingStorage===1&&window.__fishingLabChannel==='beta';
  const send=(type,data={})=>window.parent.postMessage({type,nonce:window.__fishingLabNonce,...data},'*');
  const storageLabel=()=>storageState==='saved'?'Локально збережено':storageState==='loading'?'Завантаження статистики…':storageState==='saving'?'Збереження…':storageState==='error'?'Не вдалося зберегти статистику':storageState==='full'?'Сховище заповнене (20 000 уловів)':'Лише цей сеанс · потрібна нова оболонка LAB';
  let onStorageChange=()=>{};
  const setStorage=state=>{storageState=state;onStorageChange();};
  // Static Telegram builds have no leaderboard server. Keep the existing
  // LAB host protocol separate and never forward launch data to a static host.
  const deviceProfile=window.fishingProfile;
  const ledgerKey=deviceProfile+'landed-v1';
  if(!labBridge&&deviceProfile){
    try{
      const raw=localStorage.getItem(ledgerKey);
      if(raw!==null&&!ledger.restore(JSON.parse(raw)))throw Error('invalid ledger');
      storageReady=true;
      setStorage('saved');
    }catch{ setStorage('error'); }
  }
  function persistLedger(){
    if(!labBridge&&deviceProfile&&storageReady){
      try{
        localStorage.setItem(ledgerKey,JSON.stringify(ledger.snapshot()));
        setStorage('saved');
      }catch{setStorage('error');}
      return;
    }
    if(!labBridge||!storageReady)return;
    setStorage('saving');send('fishing-lab-ranking-save',{events:ledger.snapshot(),writeId:++writeId});
  }
  if(labBridge){
    setStorage('loading');
    window.addEventListener('message',e=>{
      if(e.source!==window.parent||e.data?.nonce!==window.__fishingLabNonce)return;
      const d=e.data;
      if(d.type==='fishing-lab-ranking-loaded'&&!storageReady){
        const recent=ledger.snapshot();
        if(!ledger.restore(d.events)||d.events.length+recent.length>LEDGER_LIMIT){setStorage('error');return;}
        ledger.restore([...d.events,...recent]);storageReady=true;
        setStorage('saved');if(recent.length)persistLedger();
      }
      if(d.type==='fishing-lab-ranking-ack'&&d.writeId===writeId)setStorage(d.ok?'saved':'error');
      if(d.type==='fishing-lab-ranking-error')setStorage('error');
    });
    send('fishing-lab-ranking-load');
    setTimeout(()=>{if(!storageReady)setStorage('error');},10000);
  }
  window.TelegramLocalCatch=(f,kg,award)=>{
    const ok=ledger.record(f,kg,award);
    if(ok)persistLedger();else if(ledger.snapshot().length>=LEDGER_LIMIT)setStorage('full');
    return ok;
  };
  function isGameUpdateButton(button){
    const title=button.querySelector?.('.homeBtnT')?.textContent||button.textContent||'';
    return /^(оновлення|оновити|перевірити оновлення)(\s|$)/iu.test(title.trim())||
      /^(homeUpdate|introUpdate|gameUpdate|updateHome|checkUpdate)(Btn|Button)?$/i.test(button.id||'');
  }
  function init(){
    const app=window.Telegram?.WebApp;
    const demo=!app?.initData || !!deviceProfile;
    const grid=document.querySelector('#intro .homegrid');
    if(!grid||document.getElementById('tgRankingButton'))return;
    const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!==undefined)n.textContent=text;if(cls)n.className=cls;return n;};
    const btn=(label,action)=>{const n=el('button',label);n.type='button';n.addEventListener('click',action);return n;};
    const call=(path,options)=>api(path,app.initData,options);
    const style=el('style');
    style.textContent="#tgPlayerDialog{box-sizing:border-box;width:min(96vw,540px);max-height:92dvh;overflow:auto;border:1px solid #b9aa71;border-radius:16px;background:#172b23;color:#f6f3e5;padding:12px;box-shadow:0 8px 30px #0009;font:14px/1.35 system-ui,sans-serif}#tgPlayerDialog::backdrop{background:#06150fbd}#tgPlayerDialog *{box-sizing:border-box}#tgPlayerDialog button,#tgPlayerDialog input{min-height:38px;border:1px solid #a79f6680;border-radius:8px;background:#254632;color:#f6f3e5;padding:7px;font:inherit;max-width:100%}#tgPlayerDialog h2{font:700 20px/1.2 system-ui;margin:0}#tgPlayerDialog p{font:13px/1.4 system-ui;margin:0}#tgPlayerDialog .tgHead{display:flex;gap:8px;align-items:center;justify-content:space-between;margin-bottom:12px}#tgPlayerDialog .tgStack{display:grid;gap:10px}#tgPlayerDialog .tgTabs{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:5px}#tgPlayerDialog .tgPeriods{grid-template-columns:repeat(3,minmax(0,1fr))}#tgPlayerDialog .tgTabs button{font-size:13px;min-width:0;white-space:normal}#tgPlayerDialog .tgTabs button[aria-pressed=true]{background:#b4d78c;color:#183021;font-weight:700;border-color:#c9dcaa}#tgPlayerDialog .tgTable{background:#11231c;border-radius:10px;overflow:auto;max-height:46dvh}#tgPlayerDialog .tgRow{display:grid;grid-template-columns:28px minmax(0,1fr) auto;gap:8px;align-items:center;padding:10px 8px;border-bottom:1px solid #52675a;font-variant-numeric:tabular-nums}#tgPlayerDialog .tgRow span:nth-child(2){overflow-wrap:anywhere}#tgPlayerDialog .tgRow span:last-child{text-align:right;font-weight:650;white-space:nowrap}#tgPlayerDialog .tgHeader{font-size:11px;color:#b4c8b9;background:#1d3429;position:sticky;top:0}#tgPlayerDialog .tgSelf{background:#36513c}#tgPlayerDialog .tgStatus{font-size:12px;color:#d4e8ac;margin-top:8px}#tgPlayerDialog .tgStatus:empty{display:none}#tgPlayerDialog .tgDemo{font-size:12px;color:#d4e8ac}#tgPlayerDialog .tgRank1{color:#efd081;font-weight:700}#tgPlayerDialog .tgRank2{color:#d7dedc;font-weight:700}#tgPlayerDialog .tgRank3{color:#d9ab84;font-weight:700}";
    document.head.append(style);
    const dialog=el('dialog');dialog.id='tgPlayerDialog';dialog.setAttribute('aria-labelledby','tgPlayerTitle');
    document.body.append(dialog);
    let generation=0;
    dialog.addEventListener('close',()=>{generation++;});
    function open(title){
      const version=++generation;
      const heading=el('h2',title);heading.id='tgPlayerTitle';
      const head=el('div',undefined,'tgHead');head.append(heading,btn('Закрити',()=>dialog.close()));
      const content=el('div',undefined,'tgStack');
      const status=el('p','', 'tgStatus');status.setAttribute('role','status');status.setAttribute('aria-live','polite');
      dialog.replaceChildren(head,content,status);
      if(!dialog.open)dialog.showModal();
      const active=()=>generation===version&&dialog.open;
      return {content,status,active};
    }
    async function ranking(){
      const {content,status,active}=open(demo?'Мої улови':'Рейтинг рибалок');
      let selectedMetric='xp',selectedPeriod='all';
      function tabs(entries,current,set,label,cls){
        const group=el('div',undefined,'tgTabs '+cls);group.setAttribute('role','group');group.setAttribute('aria-label',label);
        const buttons=entries.map(([key,name])=>{
          const b=btn(name,()=>{set(key);for(const [k,node] of buttons)node.setAttribute('aria-pressed',String(k===key));load();});
          b.setAttribute('aria-pressed',String(key===current));group.append(b);return [key,b];
        });
        return group;
      }
      const categories=[['xp','Досвід'],['count','Кількість'],['weight','Вага улову'],['trophy','Трофей']];
      if(demo)categories.push(['species','Рекорди за видами']);
      const metric=tabs(categories,selectedMetric,k=>selectedMetric=k,'Категорія рейтингу','');
      const period=tabs([['all','Увесь час'],['week','Тиждень'],['month','Місяць']],selectedPeriod,k=>selectedPeriod=k,'Період рейтингу (UTC)','tgPeriods');
      const rows=el('div',undefined,'tgTable'),alias=el('input');alias.maxLength=40;alias.placeholder='Ім’я в рейтингу';alias.setAttribute('aria-label','Ім’я в рейтингу');
      let optIn=false, requestNumber=0;
      const toggle=btn('Участь у рейтингу',async()=>{
        toggle.disabled=true;
        try{await call('me/ranking',{method:'PUT',body:{optIn:!optIn,alias:alias.value.trim()}});optIn=!optIn;
          toggle.textContent=optIn?'Вийти з рейтингу':'Приєднатися до рейтингу';
          await load();
        }catch(e){if(active())status.textContent=e.message;}finally{toggle.disabled=false;}
      });toggle.disabled=true;
      const storageNote=el('p',demo?storageLabel()+' · Не онлайн. XP до обмеження рівня.':'Підтверджені сервером результати','tgDemo');
      content.append(storageNote,metric,period,rows);
      if(demo){onStorageChange=()=>{if(active()){storageNote.textContent=storageLabel()+' · Не онлайн. XP до обмеження рівня.';load();}};}
      if(!demo)content.append(alias,toggle);
      async function load(){
        const n=++requestNumber;status.textContent='Завантаження…';rows.replaceChildren();
        try{
          const selected=selectedMetric,p=selectedPeriod,data=demo?{rows:ledger.rows(selected,p)}:await call('leaderboard?metric='+encodeURIComponent(selected)+'&period='+encodeURIComponent(p));
          if(!active()||n!==requestNumber)return;
          const list=data.rows||[];
          const header=el('div',undefined,'tgRow tgHeader');header.append(el('span','№'),el('span',selected==='species'?'Вид риби':'Рибалка'),el('span',selected==='species'?'Рекорд':METRICS[selected]));rows.append(header);
          for(const r of list){
            const row=el('div',undefined,'tgRow'+(r.self?' tgSelf':''));
            row.append(el('span',String(r.rank),'tgRank'+r.rank),el('span',r.name+(r.self?' (ви)':'')),el('span',formatValue(selected,r.value)));rows.append(row);
          }
          status.textContent=list.length?'':demo?'Ще немає спійманої риби.':'Поки немає підтверджених результатів.';
        }catch(e){if(active()&&n===requestNumber)status.textContent=e.message;}
      }
      if(demo){await load();return;}
      try{
        const me=await call('me');if(!active())return;
        optIn=me.rankingOptIn;alias.value=optIn?me.name:'';
        toggle.textContent=optIn?'Вийти з рейтингу':'Приєднатися до рейтингу';toggle.disabled=false;
        await load();
      }catch(e){if(active())status.textContent=e.message;}
    }
    function transfer(){
      const {content,status,active}=open('Перенесення прогресу');
      const file=el('input');file.type='file';file.accept='.json,application/json';file.setAttribute('aria-label','Файл збереження Android');
      const restore=btn('Відновити прогрес',async()=>{
        const selected=file.files?.[0];
        if(!selected){status.textContent='Спочатку оберіть файл.';return;}
        restore.disabled=true;
        try{
          if(selected.size>50*1024*1024)throw Error('Файл завеликий (максимум 50 МіБ).');
          const hook=window.TelegramGameRestore;
          if(typeof hook!=='function')throw Error('Механізм відновлення недоступний.');
          // Validate against the actual game catalog before closing this top-layer dialog.
          await hook(selected, false);
          if(!active())return;
          dialog.close();
          // The original game handles explicit overwrite confirmation and persistence.
          await hook(selected, true);
        }catch(e){if(active())status.textContent=e.message;else console.warn('Local restore unavailable');}
        finally{restore.disabled=false;}
      });
      content.append(el('p','В основній грі відкрийте збереження → Перенесення прогресу → Експортувати. Оберіть файл ua-fishing-save.json тут.'),file,restore,el('p','Після перевірки гра попросить підтвердити заміну поточного прогресу. Android-копія не зміниться. Це локальне відновлення; хмарна синхронізація ще не підключена.'));
    }
    const add=(id,label,sub,action)=>{
      const button=btn('',action);button.id=id;button.append(el('span',label,'homeBtnT'),el('small',sub));
      if(id==='tgRankingButton'){
        const original=Array.from(grid.querySelectorAll?.('button')||[]).find(isGameUpdateButton);
        if(original){
          button.className=original.className;
          if(original.parentElement===grid){grid.insertBefore(button,original.nextSibling);return;}
        }
        // Some web builds omit the native Android update tile. In LAB use the
        // existing weather panel update action, which communicates with its host.
        if(demo&&window.__fishingLabIsolated&&!original){
          const update=btn('',()=>{
            const existing=document.getElementById('weatherLabUpdate');
            if(existing){existing.click();return;}
            window.parent.postMessage({type:'fishing-lab-check',nonce:window.__fishingLabNonce},'*');
          });
          update.id='tgLabHomeUpdate';update.append(el('span','Оновлення','homeBtnT'),el('small','Перевірити версію'));grid.append(update);
        }
      }
      grid.append(button);
    };
    add('tgRankingButton',deviceProfile?'Мої улови':'Рейтинг',deviceProfile?'Рекорди на пристрої':demo?'Мої улови':'Результати рибалок',ranking);
    if(deviceProfile?.startsWith('uf2d:session-')){
      grid.before(el('p','Telegram не передав профіль. Перед виходом експортуйте збереження.','tgNotice'));
    }
    // The original lab opens directly in the fishing scene. Add a shortcut to its test panel.
    if(demo&&window.__fishingLabIsolated){
      const attach=()=>{
        const panel=document.getElementById('weatherLabPanel');
        if(!panel)return false;
        if(!document.getElementById('tgLabRankingButton')){
          const shortcut=btn('Рейтинг (тест)',ranking);shortcut.id='tgLabRankingButton';panel.append(shortcut);
        }
        return true;
      };
      if(!attach()){
        const observer=new MutationObserver(()=>{if(attach())observer.disconnect();});
        observer.observe(document.body,{childList:true,subtree:true});
      }
    }
    if(app?.initData)add('tgImportButton','Перенесення','З Android',transfer);
  }
  if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',init,{once:true});else init();
})();
