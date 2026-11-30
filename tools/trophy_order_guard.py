"""Require explicit permission before a trade order consumes a trophy."""
def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('trophy order anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    edit("function deliverOrder(i){", """function orderTrophies(q){return q.selected.filter(c=>appraisal(fish[c.id],c.w)>0)}
async function deliverOrder(i){""")
    edit("if(!q.ready)return;const ids=new Set(q.selected.map(c=>c.i));", """if(!q.ready||gameConfirmResolver)return;
const trophies=orderTrophies(q);
if(trophies.length){
 const batch=q.selected.map(c=>({i:c.i,ref:s.bag[c.i],id:c.id,w:c.w}));
 const loss=trophies.reduce((n,c)=>n+Math.max(0,appraisal(fish[c.id],c.w)-marketValue(fish[c.id],c.w)),0);
 const details=trophies.slice(0,6).map(c=>fish[c.id].n+' · '+kg(c.w)).join('; ')+(trophies.length>6?'; ще '+(trophies.length-6)+' шт.':'');
 const message='У це замовлення піде '+trophies.length+' трофейна риба (шт.): '+details+'. Окрема оцінка цих трофеїв дає на '+fmt(loss)+' більше, ніж продаж їх на вагу (без бонусу замовлення). Здати замовлення за '+fmt(q.value+o.bonus)+'?';
 if(!await openGameConfirm(message,'Увага: трофей у замовленні','Здати з трофеєм','Зберегти трофей'))return;
 if(modal!=='orders'||!s.orderState.active.includes(i)||anglerLevel()<o.level)return;
 const current=orderSelection(o);
 if(!current.ready||current.value!==q.value||current.selected.length!==batch.length||batch.some((c,j)=>s.bag[c.i]!==c.ref||c.ref.id!==c.id||c.ref.w!==c.w||current.selected[j].i!==c.i||current.selected[j].w!==c.w||current.selected[j].id!==c.id)){questFeedback='Улов змінився. Перевір замовлення ще раз.';drawPanel();return}
}
const ids=new Set(q.selected.map(c=>c.i));""")
    edit("У здачі є трофей. Окрема оцінка в садку може бути вигіднішою.","⚠ У замовлення піде трофей. Потрібне окреме підтвердження.")
    edit("b('Здати',"+chr(96)+"deliverOrder("+chr(36)+"{o.id})"+chr(96)+",!q.ready,'primary')","b(q.ready&&orderTrophies(q).length?'Здати з трофеєм':'Здати',"+chr(96)+"deliverOrder("+chr(36)+"{o.id})"+chr(96)+",!q.ready,'primary')")
    return s
