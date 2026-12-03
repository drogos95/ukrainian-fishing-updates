(() => {
'use strict';
if(location.origin!=='https://appassets.androidplatform.net')return;
function repair(){
 const root=location.origin,action=name=>{location.href=root+'/native/update/'+name;};
 const grid=document.getElementById('homegrid');
 if(grid&&!document.getElementById('androidShellMenu')){
  const b=document.createElement('button');b.id='androidShellMenu';b.type='button';
  const t=document.createElement('span');t.className='homeBtnT';t.textContent='Оновлення';
  const sub=document.createElement('small');sub.textContent='Версія гри';b.append(t,sub);
  b.onclick=()=>{location.href=root+'/native/menu';};grid.appendChild(b);
 }
 if(!window.__fishShell){
  window.__fishShell=true;
  if(typeof exportSave==='function')window.exportSave=function(){try{save()}catch(e){}location.href=root+'/native/export';};
 }
 if(window.fishUpdateUI&&document.getElementById('fishUpdateOverlay'))return;
 // Minimal fallback for older WebViews that do not re-run native injection after document.write.
 const d=document.createElement('div');d.id='fishUpdateOverlay';
 Object.assign(d.style,{position:'fixed',inset:'0',display:'none',alignItems:'center',justifyContent:'center',background:'#07110ddd',zIndex:'10000'});
 const c=document.createElement('section');Object.assign(c.style,{width:'min(90%,380px)',padding:'18px',background:'#183529',border:'1px solid #b9aa71',borderRadius:'16px',color:'#f1f5ed'});d.append(c);document.body.append(d);
 let current='';
 function close(){d.style.display='none';}
 function draw(title,body){c.replaceChildren();const h=document.createElement('h2');h.textContent=title;c.append(h);if(body){const p=document.createElement('p');p.textContent=body;c.append(p);}d.style.display='flex';}
 function button(label,fn){const b=document.createElement('button');b.type='button';b.textContent=label;Object.assign(b.style,{display:'block',width:'100%',padding:'10px',margin:'7px 0'});b.onclick=fn;c.append(b);}
 function home(v){if(v)current=v;draw('Оновлення гри',current);button('Перевірити оновлення',()=>action('check'));button('Встановити з файлу',()=>action('zip'));button('Канал оновлень',()=>action('channel'));button('Попередня версія',()=>ui.rollback());button('Закрити',close);}
 const ui={open:home,offer(v,n,cur){if(cur)current=cur;draw('Доступне оновлення '+v,n);button('Оновити',()=>action('install'));button('Пізніше',close);},busy(t){draw('Оновлення',t);},message(t){draw('Оновлення',t);button('Добре',()=>home());button('Закрити',close);},rollback(){draw('Попередня версія','Поточний прогрес буде збережено окремо.');button('Повернути',()=>action('rollback-confirm'));button('Скасувати',()=>home());},channel(url){draw('Канал оновлень');const i=document.createElement('input');i.type='url';i.value=url||'';c.append(i);button('Зберегти',()=>action('channel-save/'+encodeURIComponent(i.value.trim())));button('Назад',()=>home());},notice(v){const b=document.querySelector('#androidShellMenu small');if(b)b.textContent=v?'Доступна версія '+v:'Версія гри';},close,back(){if(d.style.display==='none')return false;close();return true;}};
 window.fishUpdateUI=ui;
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',()=>setTimeout(repair,1200),{once:true});else setTimeout(repair,1200);
})();