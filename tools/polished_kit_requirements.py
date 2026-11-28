"""Polish the shared kit requirements UI without changing purchases or saves."""
CSS = r'''/* Penguin Games: compact missing-kit requirements for every fishing method. */
#panel[data-section] .modeSetup{
  --kit-edge:rgba(200,184,125,.50);
  --kit-button:rgba(20,55,42,.28);
  --kit-action-width:clamp(82px,26vw,118px);
  background:rgba(8,29,21,.23)!important;
  border:1px solid var(--kit-edge)!important;
  border-radius:14px!important;
  padding:10px!important;
  margin:0 0 10px!important;
  display:flex;flex-direction:column;gap:6px;
  box-sizing:border-box;min-width:0;
}
#panel[data-section] .modeSetup > :is(h2,h3,h4,strong,b,.modeSetupTitle){
  display:block;margin:0!important;padding:0 0 8px!important;
  font-size:clamp(15px,4.3vw,19px);line-height:1.25;
  color:var(--glass-text);border-bottom:1px solid rgba(200,184,125,.24);
}
#panel[data-section] .modeSetup :is(div,li,p):has(>button):not(:has(> :is(div,li,p)>button)):not(:has(>button:only-child)){
  display:grid!important;grid-template-columns:minmax(0,1fr) var(--kit-action-width);
  gap:8px;align-items:center;min-width:0;
  padding:6px 0!important;margin:0!important;
  border-bottom:1px solid rgba(200,184,125,.18);
  background:transparent!important;box-shadow:none!important;
}
#panel[data-section] .modeSetup :is(div,li,p):has(>button)>:not(button){
  min-width:0;overflow-wrap:anywhere;line-height:1.25;
}
#panel[data-section] .modeSetup button{
  background:var(--kit-button)!important;
  border:1px solid var(--kit-edge)!important;
  border-radius:10px!important;
  color:var(--glass-text)!important;box-shadow:none!important;
  min-height:40px;height:auto;padding:8px 6px!important;
  font-size:clamp(13px,3.8vw,15px);line-height:1.2;
  white-space:normal;margin:0!important;
}
#panel[data-section] .modeSetup :is(div,li,p):has(>button):not(:has(>button:only-child))>button{
  width:100%;min-width:0;max-width:none;
}
#panel[data-section] .modeSetup>button,
#panel[data-section] .modeSetup> :is(div,p):has(>button:only-child)>button{
  width:100%;min-width:0;max-width:none;
}
#panel[data-section] .modeSetup button:focus-visible{outline:2px solid #d3e2ae;outline-offset:2px}
#panel[data-section] .modeSetup button:active{background:rgba(117,157,88,.32)!important}
#panel[data-section] .modeSetup .kitNeedRow{
  display:grid!important;grid-template-columns:minmax(0,1fr) var(--kit-action-width);
  align-items:center;gap:8px;min-width:0;padding:6px 0!important;margin:0!important;
  border:0!important;border-bottom:1px solid rgba(200,184,125,.18)!important;
  background:transparent!important;box-shadow:none!important;
}
#panel[data-section] .modeSetup .kitBuyAction{width:var(--kit-action-width)!important;min-width:0!important;max-width:100%;justify-self:end}
#panel[data-section] .modeSetup .kitCancelAction{width:100%!important;min-width:0!important;max-width:none!important;margin-top:4px!important}
'''
SCRIPT = r'''<script>
(function(){
  const panel=document.getElementById('panel');
  if(!panel)return;
  function decorate(){
    for(const card of panel.querySelectorAll('.modeSetup')){
      for(const button of card.querySelectorAll('button')){
        const label=button.textContent.trim();
        if(/^Купити(?:\\s|$|→)/.test(label)){
          button.classList.add('kitBuyAction');
          const row=button.parentElement;
          if(row!==card&&row.querySelectorAll('button').length===1)row.classList.add('kitNeedRow');
        }else if(label==='Скасувати'){
          button.classList.add('kitCancelAction');
        }
      }
    }
  }
  new MutationObserver(decorate).observe(panel,{childList:true,subtree:true});
  decorate();
})();
</script>'''
def patch(source):
    assert 'function modeSetupPanel(' in source and '.modeSetup' in source
    assert 'Penguin Games: compact missing-kit requirements' not in source
    i=source.rfind('</style>')
    assert i>=0
    source=source[:i]+CSS+'\n'+source[i:]
    i=source.lower().rfind('</body>')
    assert i>=0
    return source[:i]+SCRIPT+'\n'+source[i:]
