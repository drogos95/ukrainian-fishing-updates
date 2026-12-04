(() => {
  'use strict';
  const app=window.Telegram?.WebApp;
  // Ordinary web browsers are not a Telegram session. No identity or tokens are stored.
  if(!app || typeof app.initData!=='string' || !app.initData) return;
  const call=(name,...args)=>{
    try { if(typeof app[name]==='function') app[name](...args); }
    catch(e) { console.warn('Telegram UI unavailable:',name); }
  };
  function start(){
    const root=document.documentElement;
    root.dataset.telegramMiniApp='true';
    // Keep the Telegram header accessible; only disable content swipes when supported.
    call('expand');
    if(typeof app.isVersionAtLeast==='function' && app.isVersionAtLeast('7.7')) call('disableVerticalSwipes');
    call('ready');
  }
  if(document.readyState==='loading') document.addEventListener('DOMContentLoaded',start,{once:true});
  else start();
})();
