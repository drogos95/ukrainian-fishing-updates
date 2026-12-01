/* Weather laboratory for the exact released game. No production changes. */
(() => {
 const makeStore=()=>{const m=new Map();return {get length(){return m.size},key:i=>[...m.keys()][i]??null,getItem:k=>m.has(String(k))?m.get(String(k)):null,setItem:(k,v)=>m.set(String(k),String(v)),removeItem:k=>m.delete(String(k)),clear:()=>m.clear()}};
 for(const [key,value] of [['localStorage',makeStore()],['sessionStorage',makeStore()],['indexedDB',undefined]]){
  try{Object.defineProperty(window,key,{configurable:true,get:()=>value})}catch(e){throw Error('Cannot isolate laboratory storage: '+key)}
 }
 window.__fishingLabIsolated=true;
 window.addEventListener('DOMContentLoaded',()=>{
  async function boot(){
   for(let i=0;i<200;i++){
    if(typeof autoSaveReady!=='undefined'&&autoSaveReady&&typeof WaterFX!=='undefined')break;
    await new Promise(r=>setTimeout(r,100));
   }
   if(typeof autoSaveReady==='undefined'||!autoSaveReady)throw Error('Game initialization did not finish');
   const realWeather=weatherState;
   let current='clear',strength=1,minute=720,held=true;
   const title={clear:'Ясно',cloud:'Хмарно',rain:'Дощ',fog:'Туман'};
   weatherState=()=>current==='auto'?realWeather():({kind:current,w:{clear:current==='clear'?1:0,cloud:current==='cloud'?strength:0,rain:current==='rain'?strength:0,fog:current==='fog'?strength:0},label:title[current]});
   // Laboratory-only: the synthetic level 100 must never produce a backlog
   // of level/achievement/medal notifications. Keep game logic and saves intact.
   function silenceLabToasts(){
    clearTimeout(achievementToastTimer);achievementToastTimer=0;
    achievementToastQueue.length=0;achievementToastBusy=false;
    unlockToastLevel=anglerLevel();
    $('achievementToast').classList.remove('visible');
   }
   if(typeof resetAchievementToasts==='function'&&typeof checkAchievementToasts==='function'&&typeof showNextAchievementToast==='function'){
    checkAchievementToasts=silenceLabToasts;
    showNextAchievementToast=silenceLabToasts;
    if(typeof checkUnlockToasts==='function')checkUnlockToasts=silenceLabToasts;
    window.__fishingLabQuietToasts=true;
    silenceLabToasts();
   }
   s.started=true;s.xp=xpThreshold(100);s.money=10000000;
   if(window.__fishingLabQuietToasts){resetAchievementToasts();silenceLabToasts();}
   $('intro').style.display='none';if(modal)closePanel();
   const root=document.createElement('section');root.id='weatherLab';
   root.innerHTML='<style>#weatherLab{position:fixed;top:calc(8px + env(safe-area-inset-top));right:8px;z-index:2147483647;color:#edf5e9;font:12px system-ui;max-width:calc(100vw - 16px);text-align:left}#weatherLab *{box-sizing:border-box}#weatherLab button,#weatherLab select{font:inherit;color:#f0f7e7;background:#294239;border:1px solid #759182;border-radius:7px;padding:7px}#weatherLabPanel{background:rgba(12,27,23,.94);border:1px solid #668175;border-radius:11px;padding:10px;margin-top:5px;width:min(320px,calc(100vw - 16px));box-shadow:0 5px 25px #0005}#weatherLab label{display:block;margin:7px 0 4px}#weatherLab select,#weatherLab input[type=range]{width:100%}#weatherLab input[type=range]{accent-color:#b4d78c}#weatherLab .labRow{display:flex;gap:4px;flex-wrap:wrap}#weatherLab .labRow button{flex:1}#weatherLab .labNote{color:#b4c8b6;font-size:10px;line-height:1.3;margin-top:7px}#weatherLabTime{font-variant-numeric:tabular-nums}</style><button id="weatherLabToggle">⚙ Тест погоди</button><div id="weatherLabPanel"><strong>Лабораторія · <span id="weatherLabVersion"></span></strong><label for="weatherLabLoc">Локація</label><select id="weatherLabLoc"></select><label>Час доби · <b id="weatherLabTime">12:00</b></label><input id="weatherLabMinutes" type="range" min="0" max="1439" step="1" value="720"><div class="labRow"><button data-minute="345">Світанок</button><button data-minute="720">День</button><button data-minute="1140">Захід</button><button data-minute="120">Ніч</button></div><label for="weatherLabWeather">Погода</label><select id="weatherLabWeather"><option value="clear">Ясно</option><option value="cloud">Хмарно</option><option value="rain">Дощ</option><option value="fog">Туман</option><option value="auto">Природна погода гри</option></select><label>Інтенсивність · <b id="weatherLabStrengthLabel">100%</b></label><input id="weatherLabStrength" type="range" min="10" max="100" step="5" value="100"><label><input id="weatherLabHold" type="checkbox" checked> Зафіксувати час</label><div class="labRow"><button id="weatherLabHide">Згорнути панель</button></div><div class="labNote">Окремий тестовий сеанс. Прогрес не зберігається. Усі локації відкриті.</div></div>';
   document.body.append(root);
   document.getElementById('weatherLabVersion').textContent=window.__fishingLabVersion;
   const update=document.createElement('button');update.textContent='Перевірити оновлення';update.id='weatherLabUpdate';update.onclick=()=>parent.postMessage({type:'fishing-lab-check',nonce:window.__fishingLabNonce},'*');if(!window.__fishingLabCandidate||window.__fishingLabChannel)document.getElementById('weatherLabPanel').append(update);
   else{const note=document.createElement('p');note.className='labNote';note.textContent='BETA · тільки для перевірки. Не оновлює основну гру.';document.getElementById('weatherLabPanel').append(note)}
   const el=id=>document.getElementById(id), loc=el('weatherLabLoc'), slider=el('weatherLabMinutes'), panel=el('weatherLabPanel');
   for(let i=0;i<locs.length;i++){const option=document.createElement('option');option.value=i;option.textContent=locs[i].name||locs[i].n||String(locs[i][0]||i);loc.append(option)}
   if(window.__fishingLabHasDepth){
    const open=document.createElement('button');open.id='allLocationDepthPreview';open.textContent='2.5D · всі локації';panel.append(open);
    open.onclick=()=>parent.postMessage({type:'fishing-lab-depth',nonce:window.__fishingLabNonce},'*');
   }else if(window.__rosDepthPreviewHTML){
    const open=document.createElement('button');open.id='rosDepthPreview';open.textContent='Рось · 2.5D';panel.append(open);
    open.onclick=()=>{
     const shell=document.createElement('div');shell.style.cssText='position:fixed;inset:0;z-index:2147483647;background:#14241d';
     const frame=document.createElement('iframe');frame.style.cssText='width:100%;height:100%;border:0';frame.setAttribute('sandbox','allow-scripts');frame.srcdoc=window.__rosDepthPreviewHTML;
     const close=document.createElement('button');close.textContent='✕ До гри';close.style.cssText='position:absolute;right:20px;top:80px;z-index:2;padding:9px;color:white;background:#254a3d;border:1px solid #a9c3ac;border-radius:8px';
     close.onclick=()=>shell.remove();shell.append(frame,close);document.body.append(shell);
    };
   }
   const fmt=m=>String(Math.floor(m/60)).padStart(2,'0')+':'+String(Math.floor(m%60)).padStart(2,'0');
   const syncTime=()=>{el('weatherLabTime').textContent=fmt(minute);slider.value=minute};
   function apply(){s.minutes=minute;s.permitClock+=1;applyLighting();applyWeather();render();WaterFX.invalidate();syncTime()}
   function setTime(m){minute=Math.max(0,Math.min(1439,Math.round(m)));apply()}
   function go(i){if(modal)closePanel();if(phase!=='idle')idle('');s.loc=i;loc.value=i;refreshScene();apply()}
   slider.oninput=()=>setTime(+slider.value);
   root.querySelectorAll('[data-minute]').forEach(b=>b.onclick=()=>setTime(+b.dataset.minute));
   loc.onchange=()=>go(+loc.value);
   el('weatherLabWeather').onchange=e=>{current=e.target.value;apply()};
   el('weatherLabStrength').oninput=e=>{strength=+e.target.value/100;el('weatherLabStrengthLabel').textContent=e.target.value+'%';apply()};
   el('weatherLabHold').onchange=e=>{held=e.target.checked;if(!held)minute=s.minutes;syncTime()};
   el('weatherLabToggle').onclick=()=>{panel.hidden=!panel.hidden};
   el('weatherLabHide').onclick=()=>{panel.hidden=true};
   setInterval(()=>{
    if(held&&s.minutes!==minute){s.minutes=minute;applyLighting();applyWeather()}
    else if(!held&&s.minutes!==minute){minute=s.minutes;syncTime()}
    if(+loc.value!==s.loc)loc.value=s.loc;
   },150);
   go(0);
   window.__fishingLabReady=true;
   parent.postMessage({type:'fishing-lab-ready',nonce:window.__fishingLabNonce},'*');
  }
  boot().catch(e=>{parent.postMessage({type:'fishing-lab-error',nonce:window.__fishingLabNonce,message:String(e)},'*');console.error(e)});
 });
})();