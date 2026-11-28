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
  const upgrades=keepnets.map(([n,cap,c],i)=>{
    if(i<=s.keepnet)return '';
    const price=shopPrice(c),min=requiredLevel('keepnet',i),locked=level<min,short=Math.max(0,price-s.money);
    const status=locked?'Від рівня '+min:short?'Не вистачає '+fmt(short):'Доступно';
    const sub=cap+' кг · '+fmt(price)+'<br>'+status;
    return '<div data-keepnet-tier="'+i+'">'+assetRow(itemPhoto('k'+i)||keepnetArt(i),n,sub,levelBuy('keepnet',i,c,'buyKeepnet('+i+')'))+'</div>';
  }).join('');
  return upgrades?'<p class="muted">Улов зберігається при розширенні садка.</p>'+upgrades:'<p class="pill">Максимальну місткість досягнуто.</p>';
}""")
    # The shop sells upgrades only. Keep all fishing-menu information intact.
    edit("function currentKeepnet(){","function currentKeepnet(){if(modal==='shop'&&shopTab==='keepnet')return '';")
    edit("s.money-=shopPrice(c);s.keepnet=i;save();render();drawPanel()","s.money-=shopPrice(c);s.keepnet=i;shopComparison=null;save();render();drawPanel()")
    return source
