(() => {
  'use strict';
  // This script runs before the original game's first storage read.
  const app=window.Telegram?.WebApp;
  const active=!!(app && typeof app.initData==='string' && app.initData);
  const id=active ? app.initDataUnsafe?.user?.id : null;
  // Device-only namespacing, never an authenticated identity.
  const profile=Number.isSafeInteger(id)&&id>0 ? 'tg-'+id : active ? 'session-'+Math.random().toString(36).slice(2) : 'browser';
  window.fishingProfile='uf2d:'+profile+':';
  if(!active) return;
  const call=(name,...args)=>{
    try { return app[name]?.(...args); } catch { console.warn('Telegram UI unavailable:',name); }
  };
  const supported=v=>!!call('isVersionAtLeast',v);
  function start(){
    const root=document.documentElement;
    root.dataset.telegramMiniApp='true';
    call('expand');
    if(supported('7.7')) call('disableVerticalSwipes');
    function layout(){
      if(!root.style)return;
      const set=(k,n)=>root.style.setProperty('--uf-'+k,Math.max(0,n)+'px');
      if(app.viewportHeight>0)set('height',app.viewportHeight);
      for(const edge of ['top','bottom','left','right']){
        const edgePx=obj=>Number.isFinite(obj?.[edge])?obj[edge]:0;
        set(edge,edgePx(app.safeAreaInset)+edgePx(app.contentSafeAreaInset));
      }
    }
    layout();
    call('onEvent','viewportChanged',layout);
    if(supported('8.0')){
      call('onEvent','safeAreaChanged',layout);
      call('onEvent','contentSafeAreaChanged',layout);
      call('onEvent','deactivated',()=>{
        window.ufInactive=true;
        window.clearReelInput?.();
        window.pauseMobile?.();
      });
      call('onEvent','activated',()=>{
        window.ufInactive=false;
        if(!document.hidden)window.resumeMobile?.();
        layout();
      });
    }
    const back=app.BackButton;
    if(back && supported('6.1')){
      // Use only real dismiss controls. A pending catch has no close button.
      const dialog=()=>document.querySelector('#tgPlayerDialog[open]');
      const dismiss=()=>document.querySelector('#gameConfirm.open #gameConfirmCancel')||
        document.querySelector('#overlay.open #panel .head [data-action="closePanel()"]');
      let shown;
      const sync=()=>{
        const show=!!(dialog()||dismiss());
        if(show===shown)return;
        shown=show;
        if(show)back.show();else back.hide();
      };
      back.onClick(()=>{
        const d=dialog();
        if(d)d.close();
        else dismiss()?.click();
        sync();
      });
      const observer=new MutationObserver(sync);
      for(const name of ['overlay','gameConfirm','tgPlayerDialog']){
        const node=document.getElementById(name);
        if(node)observer.observe(node,{attributes:true,attributeFilter:['class','open']});
      }
      const panel=document.getElementById('panel');
      if(panel)observer.observe(panel,{childList:true});
      sync();
    }
    call('ready');
  }
  // Window receives DOMContentLoaded after the game's document listeners.
  if(document.readyState==='loading'){
    const target=window.addEventListener?window:document;
    target.addEventListener('DOMContentLoaded',start,{once:true});
  }
  else start();
})();
