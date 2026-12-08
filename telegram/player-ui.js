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
    return metric==='weight'||metric==='trophy'
      ?new Intl.NumberFormat('uk-UA',{maximumFractionDigits:3}).format(value/1000)+' кг'
      :new Intl.NumberFormat('uk-UA').format(value)+(metric==='xp'?' XP':'');
  }
  // Offline LAB examples are synthetic, never submitted or mixed with online ranks.
  function demoRows(metric,period){
    const values={xp:[4200,3100,1900],count:[240,180,95],weight:[142500,91000,58400],trophy:[8400,7200,5100]};
    const factor=period==='week'?0.15:period==='month'?0.45:1;
    return (values[metric]||[]).map((value,i)=>({rank:i+1,name:'Тестовий рибалка '+(i+1),value:Math.round(value*factor)}));
  }
  if(typeof module!=='undefined'&&module.exports){module.exports={parseSave,api,formatValue,demoRows};return;}
  function init(){
    const app=window.Telegram?.WebApp;
    const demo=!app?.initData;
    const grid=document.querySelector('#intro .homegrid');
    if(!grid||document.getElementById('tgRankingButton'))return;
    const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!==undefined)n.textContent=text;if(cls)n.className=cls;return n;};
    const btn=(label,action)=>{const n=el('button',label);n.type='button';n.addEventListener('click',action);return n;};
    const call=(path,options)=>api(path,app.initData,options);
    const style=el('style');
    style.textContent='#tgPlayerDialog{box-sizing:border-box;width:min(94vw,500px);max-height:86dvh;overflow:auto;border:1px solid #b9aa71;border-radius:22px;background:#172b23;color:#f6f3e5;padding:16px;box-shadow:0 8px 30px #0009}#tgPlayerDialog::backdrop{background:#06150fbd}#tgPlayerDialog button,#tgPlayerDialog select,#tgPlayerDialog input{box-sizing:border-box;min-height:44px;border:1px solid #a79f6680;border-radius:10px;background:#254632;color:#f6f3e5;padding:8px;font:inherit;max-width:100%}#tgPlayerDialog h2{font-size:21px;margin:0}#tgPlayerDialog p{line-height:1.4}#tgPlayerDialog .tgHead,#tgPlayerDialog .tgRow{display:flex;gap:8px;align-items:center;justify-content:space-between}#tgPlayerDialog .tgRow{padding:10px 0;border-bottom:1px solid #52675a;overflow-wrap:anywhere}#tgPlayerDialog .tgStack{display:grid;gap:9px}#tgPlayerDialog .tgStatus{font-size:14px;color:#d4e8ac;white-space:pre-wrap}#tgPlayerDialog .tgRow span:first-child{min-width:0;flex:1}#tgPlayerDialog .tgRow span:last-child{flex-shrink:0}';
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
      const {content,status,active}=open('Рейтинг рибалок');
      const metric=el('select');metric.setAttribute('aria-label','Категорія рейтингу');
      for(const [key,label] of Object.entries(METRICS)){const opt=el('option',label);opt.value=key;metric.append(opt);}
      const period=el('select');period.setAttribute('aria-label','Період рейтингу');
      for(const [key,label] of [['all','За весь час'],['week','Цей тиждень (UTC)'],['month','Цей місяць (UTC)']]){const opt=el('option',label);opt.value=key;period.append(opt);}
      const rows=el('div'),alias=el('input');alias.maxLength=40;alias.placeholder='Ім’я в рейтингу';alias.setAttribute('aria-label','Ім’я в рейтингу');
      let optIn=false, requestNumber=0;
      const toggle=btn('Участь у рейтингу',async()=>{
        toggle.disabled=true;
        try{await call('me/ranking',{method:'PUT',body:{optIn:!optIn,alias:alias.value.trim()}});optIn=!optIn;
          toggle.textContent=optIn?'Вийти з рейтингу':'Приєднатися до рейтингу';
          await load();
        }catch(e){if(active())status.textContent=e.message;}finally{toggle.disabled=false;}
      });toggle.disabled=true;
      content.append(el('p',demo?'ЛАБОРАТОРІЯ • Демонстраційні дані. Це не реальні гравці; онлайн-рейтинг ще не підключений.':'Рейтинг враховує лише підтверджені сервером результати. Старий прогрес не додається до балів.'),metric,period,rows);
      if(!demo)content.append(alias,toggle);
      async function load(){
        const n=++requestNumber;status.textContent='Завантаження…';rows.replaceChildren();
        try{
          const selected=metric.value||'xp',data=demo?{rows:demoRows(selected,period.value||'all')}:await call('leaderboard?metric='+encodeURIComponent(selected)+'&period='+encodeURIComponent(period.value));
          if(!active()||n!==requestNumber)return;
          for(const r of data.rows||[]){
            const row=el('div',undefined,'tgRow');
            row.append(el('span',r.rank+'. '+r.name+(r.self?' (ви)':'')),el('span',formatValue(selected,r.value)));rows.append(row);
          }
          status.textContent=rows.children.length?'':'Поки немає підтверджених результатів.';
        }catch(e){if(active()&&n===requestNumber)status.textContent=e.message;}
      }
      metric.addEventListener('change',load);
      period.addEventListener('change',load);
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
      const button=btn('',action);button.id=id;button.append(el('span',label,'homeBtnT'),el('small',sub));grid.append(button);
    };
    add('tgRankingButton','Рейтинг',demo?'Тестова таблиця':'Результати рибалок',ranking);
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
    if(!demo)add('tgImportButton','Перенесення','З Android',transfer);
  }
  if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',init,{once:true});else init();
})();
