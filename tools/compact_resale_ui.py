"""Compact resale presentation only; preserve all transaction functions."""
PANEL = r'''function gearResalePanel(){
  const available=resaleEligible(),valid=new Set(available.map(r=>r.key));
  for(const key of resaleSelected)if(!valid.has(key))resaleSelected.delete(key);
  if(resaleSelected.size&&!resalePlan([...resaleSelected]))resaleSelected.clear();
  const total=available.filter(r=>resaleSelected.has(r.key)).reduce((sum,r)=>sum+resaleValue(r.e),0);
  let html=head('Продаж спорядження')+'<div class="resaleCompact">';
  html+='<div class="resaleTop">'+b('‹ Магазин',"showPanel('shop')",false,'resaleLink')+'<span>Баланс <strong>'+fmt(s.money)+'</strong></span></div>';
  html+='<div class="resaleMeta"><span>Викуп за 50%</span><span>Доступно: <strong>'+available.length+'</strong></span></div>';
  if(!available.length)html+='<div class="resaleEmpty"><strong>Немає снастей для продажу</strong><small>Активні, стартові й останні снасті залишаються у вас.</small></div>';
  if(available.length){
    html+='<div class="resaleToolbar">'+b(available.every(r=>resaleSelected.has(r.key))?'Зняти вибір усіх':'Вибрати всі',"resaleSelectGroup('all')",false,'resaleLink')+(resaleSelected.size?b('Очистити','resaleClear()',false,'resaleLink'):'')+'</div>';
    if(resaleSelected.size)html+='<div class="resaleCheckout"><div id="resaleSummary"><small>Вибрано: '+resaleSelected.size+'</small><strong>'+fmt(total)+'</strong></div>'+b('Продати вибране','sellSelectedEquipment()',false,'primary')+'</div>';
  }
  html+='<div class="resaleProtected">'+b(resaleHideProtected?'Показати захищені':'Приховати захищені','resaleToggleProtected()',false,'resaleLink')+'</div>';
  for(const [k,label] of resaleGroups){
    const entries=resaleRows(k),eligible=entries.filter(r=>!resaleReason(r.e,r.i)),visible=resaleHideProtected?eligible:entries;
    if(!visible.length)continue;
    const expanded=resaleExpanded.has(k),selected=eligible.filter(r=>resaleSelected.has(r.key)).length;
    html+='<div class="resaleGroup">'+b((expanded?'▾ ':'▸ ')+label+' ('+eligible.length+')'+(selected?' · ✓ '+selected:''),"resaleToggleGroup('"+k+"')",false,'resaleGroupButton')+'</div>';
    if(!expanded)continue;
    if(eligible.length)html+='<div class="resaleGroupTools">'+b(selected===eligible.length?'Зняти вибір категорії':'Вибрати категорію',"resaleSelectGroup('"+k+"')",false,'resaleLink')+'</div>';
    for(const {i,e,key} of visible){
      const reason=resaleReason(e,i),price=resaleValue(e),checked=resaleSelected.has(key);
      const sub=fmt(price)+(Number.isFinite(e.wear)?' · стан '+Math.round(e.wear)+'%':'')+(reason?'<br>'+esc(reason):'');
      const select='<button class="'+(checked?'primary':'')+'" role="checkbox" aria-checked="'+checked+'" aria-label="'+esc('Вибрати '+e.name)+'" data-action="resaleToggleItem(\''+k+'\','+i+')" '+(reason?'disabled':'')+'>'+(checked?'☑':'☐')+'</button>';
      const buttons=select+b('Продати',"sellEquipment('"+k+"',"+i+")",!!reason);
      html+=Object.prototype.hasOwnProperty.call(gear,k)?gearRow(k,i,e.name,sub,buttons):assetRow(k==='spin'?spinArt(i):k==='feeder'?feederArt(i):k==='baskets'?basketArt(i):sonarArt(i),e.name,sub,buttons);
    }
  }
  return html+'</div>';
}
'''
CSS = r'''/* Resale only: keep the game's original glass panel and typeface. */
#panel .resaleCompact{font-size:14px;line-height:1.35}
#panel .resaleTop,#panel .resaleMeta,#panel .resaleToolbar{display:flex;align-items:center;justify-content:space-between;gap:8px}
#panel .resaleTop{margin:2px 0 6px}#panel .resaleTop span{font-size:13px;text-align:right;color:#c4d0bd}
#panel .resaleTop strong,#panel .resaleCheckout strong{color:#c8dfaa;font-size:17px}
#panel .resaleMeta{font-size:12px;color:#c4d0bd;padding:7px 0;border-bottom:1px solid #b1c5a238}
#panel .resaleCompact button.resaleLink{font-size:12px;line-height:1.2;padding:6px 8px;min-height:34px;width:auto;flex:0 1 auto;background:transparent;border:0;box-shadow:none;color:#d0e2bd}
#panel .resaleEmpty{text-align:center;padding:22px 8px 12px;display:grid;gap:6px}
#panel .resaleEmpty strong{font-size:16px;color:#e4ebd9}
#panel .resaleEmpty small{font-size:12px;line-height:1.4;color:#b6c6ae}
#panel .resaleProtected{display:flex;justify-content:center;margin:4px 0 6px}
#panel .resaleToolbar{margin:3px 0;justify-content:flex-start}
#panel .resaleCheckout{position:sticky;top:0;z-index:3;display:flex;align-items:center;justify-content:space-between;gap:8px;background:#18392b;border:1px solid #718e67;border-radius:10px;padding:7px 9px;margin:5px 0}
#panel .resaleCheckout div{min-width:0}#panel .resaleCheckout small,#panel .resaleCheckout strong{display:block}
#panel .resaleCheckout button{width:auto;min-height:40px;padding:7px 10px;font-size:13px;flex:0 1 auto}
#panel .resaleGroup{margin:5px 0}#panel .resaleGroup button.resaleGroupButton{width:100%;text-align:left;min-height:42px;padding:8px 10px;font-size:14px}
#panel .resaleGroupTools{display:flex;justify-content:flex-end}
#panel .resaleCompact .row{margin:4px 0;padding:6px;gap:6px}#panel .resaleCompact .rowCopy{min-width:0;overflow-wrap:anywhere}
#panel .resaleCompact .rowActions{display:flex;gap:4px;align-items:center}
#panel .resaleCompact .rowActions button{min-height:38px;font-size:12px;padding:6px}
#panel .resaleCompact button[role=checkbox]{min-width:36px;font-size:18px}
'''
def patch(source):
    start=source.index('function gearResalePanel(){')
    end=source.index('function resaleRemove(',start)
    assert source.count('function gearResalePanel(){')==1
    assert source.count('function resaleCommit(')==1
    source=source[:start]+PANEL+source[end:]
    anchor='</style>'
    assert anchor in source
    return source.replace(anchor,CSS+'\n'+anchor,1)
