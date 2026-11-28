"""Replace the shared missing-kit markup, retaining the actual action buttons."""
from polished_kit_requirements import CSS as OLD_CSS, SCRIPT as OLD_SCRIPT
CSS = r'''/* Penguin Games: structural kit cards V2 */
#panel[data-section] .modeSetup.kitV2{
  --kit-action:clamp(76px,24vw,108px);
  --kit-line:rgba(200,184,125,.42);
  display:grid!important;gap:8px!important;
  background:rgba(8,29,21,.29)!important;
  border:1px solid rgba(210,195,133,.73)!important;
  border-radius:15px!important;padding:10px!important;margin:0 0 10px!important;
  box-shadow:inset 0 0 0 1px #d1c18b16!important;
  min-width:0;box-sizing:border-box;
}
#panel[data-section] .kitV2 .kitTitle{
  margin:0;padding:1px 0 9px;border-bottom:1px solid var(--kit-line);
  display:flex;align-items:center;justify-content:space-between;gap:6px;
  color:var(--glass-text);font-size:clamp(15px,4.4vw,19px);line-height:1.25;
}
#panel[data-section] .kitV2 .kitCount{
  color:#e5d5aa;flex-shrink:0;font-size:12px;line-height:1;
  border:1px solid var(--kit-line);border-radius:8px;padding:5px 7px;
}
#panel[data-section] .kitV2 .kitV2Row{
  display:grid!important;grid-template-columns:34px minmax(0,1fr) var(--kit-action);
  align-items:center;gap:7px;padding:6px!important;margin:0!important;
  border:1px solid rgba(200,184,125,.25)!important;border-radius:10px;
  background:rgba(20,55,42,.22)!important;box-sizing:border-box;min-width:0;
}
#panel[data-section] .kitV2 .kitV2Icon{
  width:34px;height:34px;display:grid;place-items:center;
  border:1px solid var(--kit-line);border-radius:8px;
  background:rgba(15,47,32,.42);box-sizing:border-box;
}
#panel[data-section] .kitV2 .kitV2Icon svg{width:27px;height:27px;display:block}
#panel[data-section] .kitV2 .kitV2Label{
  font-size:clamp(13px,3.8vw,16px);line-height:1.2;
  color:var(--glass-text);min-width:0;overflow-wrap:anywhere;
}
#panel[data-section] .kitV2 button.kitV2Buy,#panel[data-section] .kitV2 button.kitV2Cancel{
  box-sizing:border-box;min-width:0!important;min-height:40px;height:auto!important;
  padding:7px 5px!important;margin:0!important;
  border:1px solid rgba(200,184,125,.50)!important;border-radius:9px!important;
  background:linear-gradient(150deg,rgba(68,109,63,.42),rgba(16,48,34,.38))!important;
  box-shadow:none!important;color:var(--glass-text)!important;
  font-size:clamp(12px,3.5vw,15px);line-height:1.2;white-space:nowrap;
}
#panel[data-section] .kitV2 button.kitV2Buy{width:100%!important;max-width:none!important}
#panel[data-section] .kitV2 .kitV2Status{
  display:grid;place-items:center;min-width:0;min-height:34px;
  padding:5px 3px;box-sizing:border-box;text-align:center;
  color:#e5d5aa;font-size:clamp(11px,3.3vw,13px);line-height:1.15;
  border:1px solid rgba(200,184,125,.28);border-radius:8px;
  background:rgba(20,55,42,.18);overflow-wrap:anywhere;
}
#panel[data-section] .kitV2 button.kitV2Cancel{width:100%!important;max-width:none!important;margin-top:2px!important}
#panel[data-section] .kitV2 button:active{filter:brightness(1.18)}
#panel[data-section] .kitV2 button:focus-visible{outline:2px solid #d3e2ae;outline-offset:1px}
@media(max-width:340px){
  #panel[data-section] .modeSetup.kitV2{padding:7px!important}
  #panel[data-section] .kitV2 .kitV2Row{grid-template-columns:28px minmax(0,1fr) var(--kit-action);gap:5px;padding:5px!important}
  #panel[data-section] .kitV2 .kitV2Icon{width:28px;height:28px}
  #panel[data-section] .kitV2 .kitV2Icon svg{width:23px;height:23px}
}
'''
JS = r'''function kitRequirementIcon(label){
  const t=label.toLowerCase();
  let art='<circle cx="16" cy="16" r="10" fill="#344b32"/><path d="M11 16h10M16 11v10" stroke="#dfd4a2" stroke-width="1.7"/>';
  if(/вудил|вудоч|спінінг/.test(t))art='<path d="M5 27 27 5" stroke="#d7c28c" stroke-width="1.6"/><path d="M5 27 12 20" stroke="#b47d49" stroke-width="3" stroke-linecap="round"/><path d="M18 14l3 2m3-7 3 2" stroke="#d9e0ca"/>';
  else if(/годівниц/.test(t)&&!/прикорм/.test(t))art='<g transform="rotate(-30 16 16)" fill="none" stroke="#c4b994" stroke-width="1.2"><rect x="6" y="9" width="20" height="14" rx="4"/><path d="M10 9v14m5-14v14m5-14v14M6 13h20M6 19h20"/><path d="M26 13h3v6h-3"/></g>';
  else if(/прикорм|корм|суміш/.test(t))art='<circle cx="16" cy="16" r="11" fill="#b48a43" stroke="#d8bd79"/><g fill="#705a31"><circle cx="12" cy="10" r="1.5"/><circle cx="21" cy="14" r="1.7"/><circle cx="10" cy="19" r="1"/><circle cx="17" cy="23" r="1.6"/><circle cx="15" cy="15" r="1.2"/></g>';
  else if(/котуш/.test(t))art='<circle cx="15" cy="15" r="10" fill="#45574b" stroke="#d4d5be" stroke-width="1.7"/><circle cx="15" cy="15" r="4" fill="#b7b5a0"/><g fill="#142f25"><circle cx="15" cy="8" r="2"/><circle cx="22" cy="15" r="2"/><circle cx="15" cy="22" r="2"/><circle cx="8" cy="15" r="2"/></g><path d="M20 23l7 4" stroke="#d4d5be" stroke-width="2"/>';
  else if(/волосін|ліск|шнур/.test(t))art='<ellipse cx="16" cy="10" rx="11" ry="5" fill="#bed398"/><path d="M5 10v12c0 6 22 6 22 0V10" fill="#72985a" stroke="#cbdba7"/><ellipse cx="16" cy="10" rx="6" ry="2.5" fill="#243b2b"/><path d="M6 15q10 6 20 0M6 20q10 6 20 0" fill="none" stroke="#bdcf9b"/>';
  else if(/гач/.test(t))art='<path d="M21 4v17a8 8 0 1 1-16 0v-5l4 4" fill="none" stroke="#e0e0d2" stroke-width="2" stroke-linecap="round"/><circle cx="21" cy="4" r="2" fill="none" stroke="#e0e0d2"/>';
  else if(/поплав/.test(t))art='<g transform="rotate(35 16 16)"><path d="M16 2v28" stroke="#e1d5b7"/><ellipse cx="16" cy="16" rx="4" ry="9" fill="#e2e0cd"/><path d="M12 14q0-7 4-7t4 7z" fill="#d36539"/></g>';
  else if(/нажив|черв|опар/.test(t))art='<path d="M5 22Q4 9 16 12T25 20Q27 25 17 26T11 6" fill="none" stroke="#a65e48" stroke-width="5" stroke-linecap="round"/><path d="M5 22Q4 9 16 12T25 20" fill="none" stroke="#dd9a77" stroke-width="1.2"/>';
  else if(/приманк|блеш|воблер|силікон/.test(t))art='<path d="M4 14q13-11 24 0-11 11-24 0Z" fill="#a4b993" stroke="#e1ce91"/><circle cx="23" cy="13" r="1.6" fill="#26392d"/><path d="M14 20v5m-4-2q4 6 8 0" fill="none" stroke="#dfdfc7"/>';
  return '<svg viewBox="0 0 32 32" aria-hidden="true" focusable="false">'+art+'</svg>';
}
function modeSetupPanel(){
  const raw=originalModeSetupPanel.apply(this,arguments);
  if(typeof raw!=='string'||!raw.includes('modeSetup'))return raw;
  const template=document.createElement('template');
  template.innerHTML=raw;
  const card=template.content.querySelector('.modeSetup');
  if(!card)return raw;
  const all=[...card.querySelectorAll('button')];
  const buys=all.filter(b=>b.textContent.trim().startsWith('Купити'));
  const cancel=all.find(b=>b.textContent.trim()==='Скасувати');
  if(!cancel||all.length!==buys.length+1)return raw;
  const title=card.textContent.match(/Потрібно для комплекту:\s*(Вудочка|Спінінг|Фідер)/i);
  if(!title)return raw;
  const requirements=[];
  for(const button of buys){
    let row=button.parentElement,label='';
    while(row&&row!==card&&row.querySelectorAll('button').length===1){
      const copy=row.cloneNode(true);copy.querySelectorAll('button').forEach(b=>b.remove());
      label=copy.textContent.replace(/\s+/g,' ').trim();
      if(label)break;
      row=row.parentElement;
    }
    if(!row||row===card||!label)return raw;
    requirements.push({button,label,source:row});
  }
  // Equipment uses read-only status rows rather than shop actions. Locate
  // their original row and keep its status verbatim, never create a shop link.
  const statusPattern=/^(?:Не придбано|Не куплено|Зламано|Немає|Відсутн[яєій]|Не вистачає|Несумісн|Не підходить|Потрібн|Нема|Обрати|Немає в запасі)/i;
  const compactText=e=>e.textContent.replace(/\s+/g,' ').trim();
  for(const el of card.querySelectorAll('*')){
    const status=compactText(el);
    if(!statusPattern.test(status)||el.querySelector('button')||
       [...el.children].some(c=>statusPattern.test(compactText(c))))continue;
    let row=el.parentElement,label='';
    while(row&&row!==card&&!row.querySelector('button')){
      const copy=row.cloneNode(true);
      const walker=document.createTreeWalker(copy,NodeFilter.SHOW_ELEMENT);
      let match=null,n;
      while(n=walker.nextNode()){
        if(compactText(n)===status)match=n;
      }
      if(match){match.remove();label=compactText(copy);}
      if(label)break;
      row=row.parentElement;
    }
    if(!row||row===card||row.querySelector('button')||!label)continue;
    if(requirements.some(item=>item.source===row||item.source.contains(row)||row.contains(item.source)))continue;
    requirements.push({label,status,source:row});
  }
  if(!requirements.length)return raw;
  requirements.sort((a,b)=>a.source===b.source?0:a.source.compareDocumentPosition(b.source)&Node.DOCUMENT_POSITION_FOLLOWING?-1:1);
  card.classList.add('kitV2');card.replaceChildren();
  const header=document.createElement('div');header.className='kitTitle';
  const heading=document.createElement('strong');heading.textContent=title[0];
  const count=document.createElement('span');count.className='kitCount';count.textContent='−'+requirements.length;
  header.append(heading,count);card.append(header);
  for(const item of requirements){
    const row=document.createElement('div');row.className='kitV2Row';
    const icon=document.createElement('span');icon.className='kitV2Icon';icon.innerHTML=kitRequirementIcon(item.label);
    const label=document.createElement('span');label.className='kitV2Label';label.textContent=item.label;
    let action=item.button;
    if(action){action.classList.add('kitV2Buy');}
    else{action=document.createElement('span');action.className='kitV2Status';action.textContent=item.status;}
    row.append(icon,label,action);card.append(row);
  }
  cancel.classList.add('kitV2Cancel');card.append(cancel);
  return template.innerHTML;
}
'''
def patch(source):
    assert source.count(OLD_CSS)==1 and source.count(OLD_SCRIPT)==1
    source=source.replace(OLD_CSS,'',1).replace(OLD_SCRIPT,'',1)
    anchor='function modeSetupPanel('
    assert source.count(anchor)==1
    source=source.replace(anchor,JS+'function originalModeSetupPanel(',1)
    i=source.rfind('</style>')
    assert i>=0
    return source[:i]+CSS+'\n'+source[i:]
