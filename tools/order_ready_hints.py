"""Show actual keepnet readiness for unlocked orders, using existing notification queue."""
from ros_night_masks import source_value

READY_JS="function readyOrderIds(fishId=null){\n  const level=anglerLevel();\n  return new Set(orderCatalog.filter(o=>o.level<=level&&validOrder(o)&&(fishId===null||(o.mix?o.mix.some(([id])=>id===fishId):o.fish===fishId))&&orderSelection(o).ready).map(o=>o.id));\n}\nfunction orderReadyToasts(before,fishId=null){\n  const fresh=[...readyOrderIds(fishId)].filter(i=>!before.has(i));\n  if(fresh.length){\n    const names=fresh.slice(0,2).map(i=>orderCatalog[i].title).join(' · ');\n    queueOrderToast(fresh.length===1?'Замовлення готове!':'Готові замовлення: '+fresh.length,names+(fresh.length>2?' · ще '+(fresh.length-2):''),'Риби достатньо в садку · Щоденник → Замовлення',fresh);\n  }\n  return fresh;\n}\n"
PROGRESS_JS="// Order ready hints v1: use the delivery selection itself, not a separate estimate.\nfunction orderProgressMarkup(o,q){\n  const amount=n=>o.kg?kg(n/1000):n+' шт.';\n  const parts=q.parts.length?'<div class=\"orderParts\">'+q.parts.map(p=>'<small>'+esc(fish[p.id].n)+': '+p.have+'/'+p.count+' шт.'+(p.have<p.count?' · бракує '+(p.count-p.have)+' шт.':' · ✓')+'</small>').join('')+'</div>':'';\n  return '<div class=\"orderProgress\" data-order-progress=\"'+o.id+'\" data-ready=\"'+(q.ready?'1':'0')+'\">'+questBar(q.progress,q.goal)+'<small>'+(o.min?'Підходить: ':'У садку: ')+amount(q.progress)+' / '+amount(q.goal)+'</small>'+parts+(q.ready?'<p class=\"questDone orderReadyHint\">✓ Достатньо риби в садку</p>':'<small class=\"orderMissing\">'+(o.mix?'Не вистачає: '+q.parts.filter(p=>p.have<p.count).map(p=>esc(fish[p.id].n)+': '+(p.count-p.have)+' шт.').join(' · '):'Не вистачає: '+amount(q.goal-q.progress))+'</small>')+'</div>';\n}\n"

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','rosNightLightingMaps','photoSkyMattes','terminalModels','artifactGearModels')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('order hint anchor',a[:120],s.count(a))
        s=s.replace(a,b,1)
    a=s.index('function readyOrderIds(){')
    b=s.index('function queueOrderToast(',a)
    s=s[:a]+READY_JS+s[b:]
    edit("function queueOrderToast(label,name,detail){achievementToastQueue.push({order:true,label,name,detail});",
         "function queueOrderToast(label,name,detail,readyIds=null){achievementToastQueue.push({order:true,label,name,detail,readyIds});")
    # Compare only orders whose requirement can change after this particular fish.
    edit("const before=readyOrderIds();s.bag.push({id:pending.id,w:pending.w});orderReadyToasts(before);",
         "const before=readyOrderIds(pending.id);s.bag.push({id:pending.id,w:pending.w});orderReadyToasts(before,pending.id);")
    edit("const before=readyOrderIds();s.orderState.active.push(i);questFeedback='Замовлення прийнято.';orderReadyToasts(before);",
         "s.orderState.active.push(i);questFeedback='Замовлення прийнято.';")
    # Discard stale queued readiness notices if the fish were sold or delivered.
    edit("const q=achievementToastQueue.shift(),a=achievementCatalog[q.i],el=$('achievementToast');achievementToastBusy=true;",
         "const q=achievementToastQueue.shift();if(q.readyIds){const ids=q.readyIds.filter(i=>validOrder(orderCatalog[i])&&anglerLevel()>=orderCatalog[i].level&&orderSelection(orderCatalog[i]).ready);if(!ids.length){showNextAchievementToast();return}q.label=ids.length===1?'Замовлення готове!':'Готові замовлення: '+ids.length;q.name=ids.slice(0,2).map(i=>orderCatalog[i].title).join(' · ')+(ids.length>2?' · ще '+(ids.length-2):'')}const a=achievementCatalog[q.i],el=$('achievementToast');achievementToastBusy=true;")
    edit("function orderCard(o){const active=s.orderState.active.includes(o.id),locked=anglerLevel()<o.level,q=active?orderSelection(o):null,",
         PROGRESS_JS+"function orderCard(o,selection=null){const active=s.orderState.active.includes(o.id),locked=anglerLevel()<o.level,q=locked?null:selection||orderSelection(o),")
    edit(",pr=active?(o.kg?kg(q.progress/1000):q.progress+' шт.'):'';", ";")
    d=chr(36)
    bt=chr(96)
    a=d+"{active?questBar(q.progress,q.goal)+"+bt
    start=s.index(a)
    end=s.index(d+"{q.ready?"+bt,start)
    s=s[:start]+d+"{q?orderProgressMarkup(o,q):''}"+d+"{active&&!locked?"+bt+s[end:]
    # Keep the existing deliver/cancel and level-lock paths, including trophies.
    edit("locked?'🔒 Рівень '+o.level:'Прийняти',"+bt+"acceptOrder("+d+"{o.id})"+bt,
         "locked?'🔒 Рівень '+o.level:q.ready?'Прийняти готове':'Прийняти',"+bt+"acceptOrder("+d+"{o.id})"+bt)
    edit("function ordersPanel(){const active=orderCatalog.filter(o=>s.orderState.active.includes(o.id)),available=orderCatalog.filter(o=>validOrder(o)&&!s.orderState.active.includes(o.id)&&(orderFilter<0||orderWaters(o).includes(orderFilter))).sort((a,b)=>(anglerLevel()<a.level)-(anglerLevel()<b.level)||a.level-b.level||a.id-b.id);",
         """function ordersPanel(){const level=anglerLevel(),selections=new Map(orderCatalog.filter(o=>validOrder(o)&&o.level<=level).map(o=>[o.id,orderSelection(o)])),ready=[...selections.values()].filter(q=>q.ready).length;
const card=o=>orderCard(o,selections.get(o.id)),active=orderCatalog.filter(o=>s.orderState.active.includes(o.id)),available=orderCatalog.filter(o=>validOrder(o)&&!s.orderState.active.includes(o.id)&&(orderFilter<0||orderWaters(o).includes(orderFilter))).sort((a,b)=>Number(!!selections.get(b.id)?.ready)-Number(!!selections.get(a.id)?.ready)||(level<a.level)-(level<b.level)||a.level-b.level||a.id-b.id);""")
    edit("Для асорті потрібні всі зазначені види.</p>", "Для асорті потрібні всі зазначені види.<br><strong class="+chr(34)+"orderReadySummary"+chr(34)+">Достатньо риби для замовлень: "+d+"{ready}</strong><br><small>Риба не резервується: після здачі чи продажу готовність інших замовлень може змінитися.</small></p>")
    edit("active.map(orderCard).join('')","active.map(card).join('')")
    edit("available.map(orderCard).join('')","available.map(card).join('')")
    # Use existing green/glass visual language, no new image assets.
    css="""/* Order ready hints v1 */
#panel .orderProgress{display:grid;gap:4px;margin:6px 0 9px;min-width:0}
#panel .orderParts{display:grid;gap:3px;min-width:0}
#panel .orderProgress small{overflow-wrap:anywhere;line-height:1.3}
#panel .orderReadyHint,#panel .orderReadySummary{color:#c7e5a0}
#panel .orderReadyHint{margin:3px 0;font-weight:bold}
#panel .orderMissing{color:#e8d5a1}
"""
    i=s.rfind('</style>');assert i>=0
    s=s[:i]+css+s[i:]
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    return s
