"""Keepnet upgrade UI and direct comparison lookup; no balance changes."""
def patch(source):
    def edit(old,new):
        nonlocal source
        assert source.count(old)==1, 'Unexpected keepnet anchor: '+old[:100]
        source=source.replace(old,new,1)
    def replace_function(name,next_name,new):
        nonlocal source
        a=source.index('function '+name+'(')
        z=source.index('function '+next_name+'(',a)
        source=source[:a]+new+'\n'+source[z:]
    # Existing comparison catalog built every entry even for one lookup.
    # Preserve data and lazy art functions; resolve a single indexed item.
    replace_function('comparisonCatalog','groupItem',"""function comparisonList(k){
  return gear[k]||(k==='spin'?spinRods:k==='feeder'?feederRods:k==='baskets'?baskets:k==='lures'?spinLures:k==='keepnet'?keepnets:k==='sonar'?sonars:[]);
}
function comparisonEntry(k,i){
  if(!Number.isInteger(i)||i<0)return undefined;
  const v=comparisonList(k)[i];if(!v)return undefined;
  if(gear[k]){const owned=s.owned[k].includes(i);return {name:v[0],strength:v[2],wear:owned?ownedWear(k,i):100,owned,art:()=>itemPhoto('g'+k+'-'+i)?thumb(itemPhoto('g'+k+'-'+i)):gearThumb(k,i)}}
  if(k==='spin'||k==='feeder'){const owned=(k==='spin'?s.spinOwned:s.feederOwned).includes(i),wear=k==='spin'?s.spinWear:s.feederWear;return {name:v[0],strength:v[4],min:v[1],max:v[2],wear:owned?wear[i]:100,owned,art:()=>thumb(k==='spin'?spinArt(i):feederArt(i))}}
  if(k==='baskets')return {name:v[0],weight:basketWeight(i),portions:v[2],owned:s.basketOwned.includes(i),art:()=>thumb(basketArt(i))};
  if(k==='lures')return {name:v[0],weight:v[1],owned:!!s.lureStock[i],art:()=>thumb(lureArt(i))};
  if(k==='keepnet')return {name:v[0],capacity:v[1],owned:i===s.keepnet,art:()=>thumb(itemPhoto('k'+i)||keepnetArt(i))};
  if(k==='sonar')return {name:v.name,step:v.step,owned:s.sonarOwned.includes(i),art:()=>thumb(sonarArt(i))};
}
function comparisonCatalog(k){return comparisonList(k).map((_,i)=>comparisonEntry(k,i));}""")
    edit("const i=groupItem(g,k),v=comparisonCatalog(k)[i];","const i=groupItem(g,k),v=comparisonEntry(k,i);")
    edit("v=comparisonCatalog(key)[index];","v=comparisonEntry(key,index);")
    edit("!comparisonCatalog(shopTab)[i]||groupCurrent(shopGroup,shopTab)===i","!comparisonEntry(shopTab,i)||groupCurrent(shopGroup,shopTab)===i")
    edit("!comparisonCatalog(k)[i])return html;","!comparisonEntry(k,i))return html;")
    # Keepnet upgrades are permanent replacements, not an inventory of old nets.
    replace_function('keepnetShop','buyKeepnet',"""function keepnetShop(){
  const level=anglerLevel();
  return '<p class="muted">Новий садок замінює попередній. Увесь улов зберігається. Ціна — за повне розширення.</p>'+keepnets.map(([n,cap,c],i)=>{
    if(i===s.keepnet)return '';
    const old=i<s.keepnet,price=shopPrice(c),locked=level<requiredLevel('keepnet',i),short=Math.max(0,price-s.money);
    const status=old?'Замінено':locked?'Від рівня '+requiredLevel('keepnet',i):short?'Не вистачає '+fmt(short):'Доступно';
    const sub=cap+' кг'+(old?'':' · '+fmt(price))+'<br>'+status;
    const btn=old?'<small>Замінено</small>':levelBuy('keepnet',i,c,'buyKeepnet('+i+')');
    return '<div data-keepnet-tier="'+i+'">'+assetRow(itemPhoto('k'+i)||keepnetArt(i),n,sub,btn)+'</div>';
  }).join('');
}""")
    replace_function('currentKeepnet','quickKeepnetPanel',"""function currentKeepnet(){
  const total=bagWeight(),cap=bagCapacity(),free=Math.max(0,cap-total);
  return '<div class="netSummary keepnetShopCurrent" data-keepnet-current="'+s.keepnet+'"><div style="display:flex;align-items:center;gap:10px">'+thumb(itemPhoto('k'+s.keepnet)||keepnetArt(s.keepnet))+'<div style="flex:1;min-width:0"><small>Поточний садок</small><strong style="display:block">'+keepnets[s.keepnet][0]+'</strong><div class="netSummaryLine"><span>Заповнення</span><strong>'+kg(total)+' / '+cap+' кг</strong></div></div></div><div class="track"><div class="fill '+(total>=cap?'danger':'')+'" style="width:'+Math.min(100,100*total/cap)+'%"></div></div><div class="netSummaryLine" style="margin:7px 0 0"><small>'+s.bag.length+' шт.</small><small>Вільно: '+kg(free)+'</small></div></div>';
}""")
    edit("s.money-=shopPrice(c);s.keepnet=i;save();render();drawPanel()","s.money-=shopPrice(c);s.keepnet=i;shopComparison=null;save();render();drawPanel()")
    return source
