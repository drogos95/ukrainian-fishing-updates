"""Upgrade existing resale UI without changing saves or the 50% rate."""
UI = r'''const resaleGroups=[['rod','Поплавкові вудилища'],['spin','Спінінги'],['feeder','Фідерні вудилища'],['reel','Котушки'],['line','Волосінь'],['hook','Гачки'],['float','Поплавки'],['baskets','Годівниці'],['sonar','Ехолоти']];
let resaleExpanded=new Set(),resaleSelected=new Set(),resaleHideProtected=true;
function resaleReset(){resaleExpanded.clear();resaleSelected.clear();resaleHideProtected=true}
function resaleOwned(k){return Object.prototype.hasOwnProperty.call(gear,k)?s.owned[k]:k==='spin'?s.spinOwned:k==='feeder'?s.feederOwned:k==='baskets'?s.basketOwned:k==='sonar'?s.sonarOwned:[]}
function resaleRows(k){return resaleOwned(k).slice().sort((a,b)=>a-b).map(i=>({k,i,key:k+':'+i,e:resaleEntry(k,i)})).filter(r=>r.e&&r.e.price>0)}
function resaleEligible(){return resaleGroups.flatMap(([k])=>resaleRows(k)).filter(r=>!resaleReason(r.e,r.i))}
function resalePlan(keys){
  if(!keys.length||new Set(keys).size!==keys.length)return null;
  const rows=[],counts=new Map();
  for(const key of keys){
    const [k,id]=key.split(':'),i=Number(id);
    if(!resaleGroups.some(g=>g[0]===k)||key!==k+':'+i)return null;
    const e=resaleEntry(k,i);
    if(resaleReason(e,i))return null;
    const n=(counts.get(e.owned)||0)+1;
    if(n>=e.owned.length)return null;
    counts.set(e.owned,n);
    rows.push({key,k,i,e,value:resaleValue(e),snapshot:e.owned.join(',')});
  }
  return rows;
}
function resaleRedraw(){if(modal==='gearResale'){const y=$('panel').scrollTop;drawPanel();$('panel').scrollTop=y}}
function resaleToggleGroup(k){if(modal!=='gearResale'||!resaleGroups.some(g=>g[0]===k))return;resaleExpanded.has(k)?resaleExpanded.delete(k):resaleExpanded.add(k);resaleRedraw()}
function resaleToggleProtected(){if(modal!=='gearResale')return;resaleHideProtected=!resaleHideProtected;resaleRedraw()}
function resaleToggleItem(k,i){
  if(modal!=='gearResale')return;
  const key=k+':'+i;
  if(resaleSelected.has(key))resaleSelected.delete(key);
  else if(resalePlan([...resaleSelected,key]))resaleSelected.add(key);
  resaleRedraw();
}
function resaleSelectGroup(k){
  if(modal!=='gearResale')return;
  const rows=resaleEligible().filter(r=>r.k===k||k==='all');
  if(rows.length&&rows.every(r=>resaleSelected.has(r.key)))rows.forEach(r=>resaleSelected.delete(r.key));
  else for(const r of rows)if(!resaleSelected.has(r.key)&&resalePlan([...resaleSelected,r.key]))resaleSelected.add(r.key);
  resaleRedraw();
}
function resaleClear(){if(modal!=='gearResale')return;resaleSelected.clear();resaleRedraw()}
function gearResalePanel(){
  const available=resaleEligible(),valid=new Set(available.map(r=>r.key));
  for(const key of resaleSelected)if(!valid.has(key))resaleSelected.delete(key);
  if(resaleSelected.size&&!resalePlan([...resaleSelected]))resaleSelected.clear();
  const total=available.filter(r=>resaleSelected.has(r.key)).reduce((sum,r)=>sum+resaleValue(r.e),0);
  let html=head('Продаж спорядження')+'<p class="pill">Викуп за 50% звичайної ціни. Активні, стартові та останні снасті захищено.</p><div class="shopBalance"><strong>'+fmt(s.money)+'</strong><small>Баланс</small></div>'+b('‹ До магазину',"showPanel('shop')",false,'shopBack');
  html+='<div class="pill"><strong>Доступно для продажу: '+available.length+'</strong><div class="action tight">'+b(resaleHideProtected?'Показати захищені':'Приховати захищені','resaleToggleProtected()')+'</div></div>';
  html+='<div style="position:sticky;top:0;z-index:3;background:#18392b;border:1px solid #718e67;border-radius:12px;padding:8px;margin:8px 0"><strong id="resaleSummary">Вибрано: '+resaleSelected.size+' · '+fmt(total)+'</strong><div class="action tight">'+b('Продати вибране','sellSelectedEquipment()',!resaleSelected.size,'primary')+'</div><div class="action tight">'+b(available.length&&available.every(r=>resaleSelected.has(r.key))?'Зняти вибір усіх':'Вибрати всі',"resaleSelectGroup('all')",!available.length)+b('Очистити','resaleClear()',!resaleSelected.size)+'</div></div>';
  for(const [k,label] of resaleGroups){
    const entries=resaleRows(k),eligible=entries.filter(r=>!resaleReason(r.e,r.i)),visible=resaleHideProtected?eligible:entries;
    if(!visible.length)continue;
    const expanded=resaleExpanded.has(k),selected=eligible.filter(r=>resaleSelected.has(r.key)).length;
    html+='<div class="action tight">'+b((expanded?'▾ ':'▸ ')+label+' ('+eligible.length+')'+(selected?' · ✓ '+selected:''),"resaleToggleGroup('"+k+"')",false,'shopBack')+'</div>';
    if(!expanded)continue;
    if(eligible.length)html+='<div class="action tight">'+b(selected===eligible.length?'Зняти вибір категорії':'Вибрати категорію',"resaleSelectGroup('"+k+"')")+'</div>';
    for(const {i,e,key} of visible){
      const reason=resaleReason(e,i),price=resaleValue(e),checked=resaleSelected.has(key);
      const sub=fmt(price)+(Number.isFinite(e.wear)?' · стан '+Math.round(e.wear)+'%':'')+(reason?'<br>'+esc(reason):'');
      const select='<button class="'+(checked?'primary':'')+'" role="checkbox" aria-checked="'+checked+'" aria-label="'+esc('Вибрати '+e.name)+'" data-action="resaleToggleItem(\''+k+'\','+i+')" '+(reason?'disabled':'')+'>'+(checked?'☑':'☐')+'</button>';
      const buttons=select+b('Продати',"sellEquipment('"+k+"',"+i+")",!!reason);
      html+=Object.prototype.hasOwnProperty.call(gear,k)?gearRow(k,i,e.name,sub,buttons):assetRow(k==='spin'?spinArt(i):k==='feeder'?feederArt(i):k==='baskets'?basketArt(i):sonarArt(i),e.name,sub,buttons);
    }
  }
  if(!available.length)html+='<p class="muted">Поки немає вільних снастей для продажу. Придбай або обери іншу снасть, щоб звільнити стару.</p>';
  return html;
}
function resaleRemove(k,i,current){
  current.owned.splice(current.owned.indexOf(i),1);
  if(Object.prototype.hasOwnProperty.call(gear,k)){
    delete s.condition[k][i];
    if(!s.spinOwned.length&&s.spinKit?.[k]===i)s.spinKit[k]=k==='reel'?(s.owned[k].find(j=>j>0)??0):s.items[k];
    if(!s.feederOwned.length&&s.feederKit?.[k]===i)s.feederKit[k]=k==='reel'?(s.owned[k].find(j=>j>0)??0):s.items[k];
  }else if(k==='spin')s.spinWear[i]=100;
  else if(k==='feeder')s.feederWear[i]=100;
}
async function resaleCommit(keys){
  if(modal!=='gearResale'||phase!=='idle'||pending)return;
  const state=s,plan=resalePlan(keys);
  if(!plan)return;
  const value=plan.reduce((sum,r)=>sum+r.value,0);
  const message=plan.length===1?'Продати '+plan[0].e.name+' за '+fmt(value)+'?':'Продати вибране спорядження ('+plan.length+') за '+fmt(value)+'?';
  if(!await openGameConfirm(message,'Продаж спорядження','Продати'))return;
  if(s!==state||modal!=='gearResale'||phase!=='idle'||pending)return;
  const current=resalePlan(keys);
  if(!current||current.some((r,j)=>r.e.owned!==plan[j].e.owned||r.snapshot!==plan[j].snapshot||r.value!==plan[j].value))return;
  for(const r of current){resaleRemove(r.k,r.i,r.e);resaleSelected.delete(r.key)}
  s.money+=value;save();render();resaleRedraw();
}
async function sellEquipment(k,i){return resaleCommit([k+':'+i])}
async function sellSelectedEquipment(){return resaleCommit([...resaleSelected])}
'''
def patch(source):
    start=source.index('function gearResalePanel(){')
    end=source.index('function drawPanel(){',start)
    assert source.count('function gearResalePanel(){')==1
    source=source[:start]+UI+'\n'+source[end:]
    anchor='function showPanel(which,keepMode=false){'
    assert source.count(anchor)==1
    source=source.replace(anchor,anchor+"if(which==='gearResale'&&modal!=='gearResale')resaleReset();",1)
    anchor='const actions={sellEquipment,'
    assert source.count(anchor)==1
    return source.replace(anchor,'const actions={sellSelectedEquipment,resaleToggleGroup,resaleToggleProtected,resaleToggleItem,resaleSelectGroup,resaleClear,sellEquipment,',1)
