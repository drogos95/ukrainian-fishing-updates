#!/usr/bin/env python3
"""Add equipment resale to a compatible Ukrainian Fishing HTML candidate.
No publishing, signing or save migration is performed.
"""
import argparse
from pathlib import Path

RESALE = r'''function resaleEntry(k,i){
  if(!Number.isInteger(i)||i<0)return null;
  if(Object.prototype.hasOwnProperty.call(gear,k)){
    const d=gear[k][i];if(!d)return null;
    const active=s.items[k]===i||(s.spinOwned.length>0&&['reel','line'].includes(k)&&s.spinKit?.[k]===i)||(s.feederOwned.length>0&&['reel','line','hook'].includes(k)&&s.feederKit?.[k]===i);
    return {name:d[0],price:d[1],owned:s.owned[k],active,wear:ownedWear(k,i),kind:k};
  }
  const d=k==='spin'?spinRods[i]:k==='feeder'?feederRods[i]:k==='baskets'?baskets[i]:k==='sonar'?sonars[i]:null;
  if(!d)return null;
  if(k==='spin')return {name:d[0],price:d[3],owned:s.spinOwned,active:s.spinRod===i,wear:s.spinWear[i],kind:k};
  if(k==='feeder')return {name:d[0],price:d[3],owned:s.feederOwned,active:s.feederRod===i,wear:s.feederWear[i],kind:k};
  if(k==='baskets')return {name:d[0],price:d[3],owned:s.basketOwned,active:s.basket===i,kind:k};
  if(k==='sonar')return {name:d.name,price:d.cost,owned:s.sonarOwned,active:s.sonarActive===i,kind:k};
  return null;
}
function resaleReason(e,i){
  if(!e||!e.owned.includes(i))return 'Не придбано';
  if(e.price<=0)return 'Стартове спорядження';
  if(e.active)return 'У комплекті · спочатку заміни';
  if(e.owned.length<=1)return 'Остання снасть цього типу';
  return '';
}
function resaleValue(e){return Math.floor(e.price/2)}
function gearResalePanel(){
  const groups=[['rod','Поплавкові вудилища'],['spin','Спінінги'],['feeder','Фідерні вудилища'],['reel','Котушки'],['line','Волосінь'],['hook','Гачки'],['float','Поплавки'],['baskets','Годівниці'],['sonar','Ехолоти']];
  let html=head('Продаж спорядження')+'<p class="pill">Магазин викуповує зайві снасті за 50% звичайної ціни незалежно від стану. Активні снасті, стартове спорядження та останню річ кожного типу продати не можна.</p><div class="shopBalance"><strong>'+fmt(s.money)+'</strong><small>Баланс</small></div>'+b('‹ До магазину',"showPanel('shop')",false,'shopBack');
  let count=0;
  for(const [k,label] of groups){
    const owned=Object.prototype.hasOwnProperty.call(gear,k)?s.owned[k]:k==='spin'?s.spinOwned:k==='feeder'?s.feederOwned:k==='baskets'?s.basketOwned:s.sonarOwned;
    const entries=owned.slice().sort((a,b)=>a-b).map(i=>[i,resaleEntry(k,i)]).filter(([,e])=>e&&e.price>0);
    if(!entries.length)continue;
    html+='<h3 style="margin:16px 0 8px">'+label+'</h3>';
    for(const [i,e] of entries){
      const reason=resaleReason(e,i),price=resaleValue(e);
      if(!reason)count++;
      const sub=fmt(price)+(Number.isFinite(e.wear)?' · стан '+Math.round(e.wear)+'%':'')+(reason?'<br>'+esc(reason):'');
      const button=b('Продати',"sellEquipment('"+k+"',"+i+")",!!reason);
      html+=Object.prototype.hasOwnProperty.call(gear,k)?gearRow(k,i,e.name,sub,button):assetRow(k==='spin'?spinArt(i):k==='feeder'?feederArt(i):k==='baskets'?basketArt(i):sonarArt(i),e.name,sub,button);
    }
  }
  if(!count)html+='<p class="muted">Поки немає вільних снастей для продажу. Придбай або обери іншу снасть, щоб звільнити стару.</p>';
  return html;
}
async function sellEquipment(k,i){
  if(modal!=='gearResale'||phase!=='idle'||pending)return;
  const state=s,e=resaleEntry(k,i);
  if(resaleReason(e,i))return;
  const value=resaleValue(e);
  if(!await openGameConfirm('Продати '+e.name+' за '+fmt(value)+'?','Продаж спорядження','Продати'))return;
  if(s!==state||modal!=='gearResale'||phase!=='idle'||pending)return;
  const current=resaleEntry(k,i);
  if(resaleReason(current,i)||current.owned!==e.owned||resaleValue(current)!==value)return;
  current.owned.splice(current.owned.indexOf(i),1);
  if(Object.prototype.hasOwnProperty.call(gear,k)){
    delete s.condition[k][i];
    if(!s.spinOwned.length&&s.spinKit?.[k]===i)s.spinKit[k]=k==='reel'?(s.owned[k].find(j=>j>0)??0):s.items[k];
    if(!s.feederOwned.length&&s.feederKit?.[k]===i)s.feederKit[k]=k==='reel'?(s.owned[k].find(j=>j>0)??0):s.items[k];
  }else if(k==='spin')s.spinWear[i]=100;
  else if(k==='feeder')s.feederWear[i]=100;
  s.money+=value;save();render();drawPanel();
}
'''

def patch(source):
    def edit(old,new):
        nonlocal source
        if source.count(old)!=1: raise ValueError('Unexpected source anchor: '+old[:100])
        source=source.replace(old,new,1)
    edit('function drawPanel(){',RESALE+'\nfunction drawPanel(){')
    edit("if(shopTab==='guide'){}else if(shopTab==='feeder')", "if(shopTab==='guide'){html+='<div class=\"action tight\">'+b('Продати спорядження',\"showPanel('gearResale')\",false,'primary')+'</div>'}else if(shopTab==='feeder')")
    edit("else if(modal==='ownedSonars'){html=ownedSonarPanel()}","else if(modal==='gearResale'){html=gearResalePanel()}\nelse if(modal==='ownedSonars'){html=ownedSonarPanel()}")
    edit("html+='<div class=\"action tight\">'+b('Стартові снасті','rescue()',!isRos(s.loc))+'</div>';","html+='<div class=\"action tight\">'+b('Продати спорядження',\"showPanel('gearResale')\")+b('Стартові снасті','rescue()',!isRos(s.loc))+'</div>';")
    edit('const actions={tutorialAccept,','const actions={sellEquipment,tutorialAccept,')
    return source

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('input',type=Path);p.add_argument('output',type=Path)
    a=p.parse_args()
    if a.input.resolve()==a.output.resolve():p.error('Use a separate output file.')
    a.output.write_text(patch(a.input.read_text(encoding='utf-8')),encoding='utf-8')
