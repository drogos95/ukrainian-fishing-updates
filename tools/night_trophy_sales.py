"""Natural night grading and safe bulk trophy appraisal, no changes to prices or catch data."""
def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1, ('night trophy anchor',a[:120],s.count(a))
        s=s.replace(a,b,1)
    edit("function applyLighting(){", """// Night atmosphere v1: cool graded luminance and a sky-to-water gradient.
// The existing dusk/dawn/night photos, water masks and animation remain intact.
function nightAtmosphere(w,custom){
 const n=w.night,d=w.dawn,e=w.dusk;
 if(custom)return 'brightness('+(1-n*.73-d*.13-e*.15)+') contrast('+(1+n*.18)+') saturate('+(1-n*.60+e*.12)+') sepia('+(n*.30+e*.43+d*.10)+') hue-rotate('+(n*170)+'deg)';
 return n>0?'brightness('+(1-n*.12)+') contrast('+(1+n*.14)+') saturate('+(1-n*.38)+') sepia('+(n*.16)+') hue-rotate('+(n*170)+'deg)':'none';
}
function applyLighting(){""")
    edit("const night=w.night,dark=night+.20*w.dawn+.23*w.dusk,style=$('app').style,darkness=dark.toFixed(4);","const night=w.night,dark=night+.20*w.dawn+.23*w.dusk,style=$('app').style,darkness=dark.toFixed(4);style.setProperty('--night-atmosphere',night.toFixed(4));")
    edit("$('landscapeLight').style.filter=`brightness(${1-night*.69-w.dawn*.13-w.dusk*.15}) saturate(${1-night*.38+w.dusk*.12}) sepia(${w.dusk*.43+w.dawn*.10}) hue-rotate(${night*18}deg)`","setChangedStyle($('landscapeLight'),'filter',nightAtmosphere(w,true))")
    edit("$('landscapeLight').style.filter='none';a.style.opacity","setChangedStyle($('landscapeLight'),'filter',nightAtmosphere(w,false));a.style.opacity")
    edit("function quickKeepnetPanel(){const total=bagWeight(),cap=bagCapacity(),value=s.bag.reduce((a,c)=>a+marketValue(fish[c.id],c.w),0);","""// Trophy sales v1: derive all quotes from the existing appraisal function.
function keepnetQuotes(batch=s.bag){
 let value=0,trophyValue=0,trophyMarket=0,count=0;
 for(const c of batch){const f=fish[c.id],v=marketValue(f,c.w),a=appraisal(f,c.w);value+=v;if(a>0){count++;trophyValue+=a;trophyMarket+=v}}
 return {value,trophyValue,trophyMarket,count,loss:trophyValue-trophyMarket};
}
function quickKeepnetPanel(){const total=bagWeight(),cap=bagCapacity(),quotes=keepnetQuotes(),value=quotes.value;""")
    edit("b('Продати весь улов · '+fmt(value),'sellAll()',!s.bag.length,'primary netSell')","""b('Продати весь улов на вагу · '+fmt(value),'sellAll()',!s.bag.length,'netSell')+(quotes.count?'<div class="trophySaleSummary"><strong>Трофеї на оцінку: '+quotes.count+' шт.</strong><small>Додаткова вигода від оцінки: '+fmt(quotes.loss)+'</small></div>':'')+b('Оцінити всю рибу · '+fmt(quotes.trophyValue),'appraiseAll()',!quotes.count,'primary netSell')""")
    edit("async function sellAll(){if(modal!=='quicknet'||!s.bag.length)return;const batch=s.bag.slice(),value=batch.reduce((a,c)=>a+marketValue(fish[c.id],c.w),0);if(!await openGameConfirm('Продати весь улов ('+batch.length+' шт.) за '+fmt(value)+'?','Продаж улову','Продати')","""async function appraiseAll(){
 if(modal!=='quicknet'||gameConfirmResolver)return;
 const snapshot=s.bag.slice(),batch=snapshot.filter(c=>appraisal(fish[c.id],c.w)>0),q=keepnetQuotes(batch);
 if(!batch.length)return;
 if(!await openGameConfirm('Оцінити й продати всі трофеї ('+q.count+' шт.) за '+fmt(q.trophyValue)+'? Звичайна риба залишиться в садку.','Оцінка всіх трофеїв','Оцінити й продати')||modal!=='quicknet'||s.bag.length!==snapshot.length||snapshot.some((c,i)=>s.bag[i]!==c))return;
 const selected=new Set(batch);let n=0;for(const c of batch)n+=sold(fish[c.id],c.w,true);
 s.bag=snapshot.filter(c=>!selected.has(c));quickNetFeedback='Трофеї оцінено · +'+fmt(n);save();render();drawPanel();
}
async function sellAll(){if(modal!=='quicknet'||!s.bag.length)return;const batch=s.bag.slice(),q=keepnetQuotes(batch),value=q.value;const question=q.count?'У садку є трофеї на оцінку: '+q.count+' шт. Ви впевнені, що хочете продати їх на вагу? Втратите '+fmt(q.loss)+' порівняно з оцінкою. Весь улов: '+fmt(value)+'.':'Продати весь улов ('+batch.length+' шт.) на вагу за '+fmt(value)+'?';if(!await openGameConfirm(question,q.count?'Увага: трофеї':'Продаж улову','Продати на вагу')""")
    edit("const f=fish[c.id],amount=a?appraisal(f,c.w):marketValue(f,c.w);if(!await openGameConfirm((a?'Продати як трофей: ':'Продати: ')+f.n+' · '+kg(c.w)+' за '+fmt(amount)+'?','Продаж риби','Продати')","""const f=fish[c.id],trophy=appraisal(f,c.w),amount=a?trophy:marketValue(f,c.w),warn=!a&&trophy>0;const question=warn?'Цю рибу можна оцінити як трофей за '+fmt(trophy)+'. Ви впевнені, що хочете продати її на вагу за '+fmt(amount)+'? Втратите '+fmt(trophy-amount)+'.':(a?'Продати як трофей: ':'Продати на вагу: ')+f.n+' · '+kg(c.w)+' за '+fmt(amount)+'?';if(!await openGameConfirm(question,warn?'Увага: трофей':'Продаж риби',a?'Продати':'Продати на вагу')""")
    edit("directSell,sellAll,sellOne,toggleVib","directSell,sellAll,sellOne,appraiseAll,toggleVib")
    edit("(finishCatch|directSell|sellAll|sellOne)","(finishCatch|directSell|sellAll|sellOne|appraiseAll)")
    css="""
/* Night atmosphere v1: static composited gradient, no extra canvas or image. */
#landscapeLight::after{content:"";position:absolute;inset:0;z-index:3;pointer-events:none;background:linear-gradient(180deg,rgba(5,12,30,.57) 0%,rgba(9,20,39,.32) 24%,rgba(13,28,45,.14) 48%,rgba(5,14,27,.06) 74%,rgba(2,10,20,.18) 100%);opacity:var(--night-atmosphere,0);transition:opacity .3s linear}
#panel .trophySaleSummary{display:grid;gap:4px;padding:7px 9px;margin:5px 0;color:#e6e8ce;border:1px solid #a8be8266;border-radius:10px}
#panel .trophySaleSummary small{font-size:12px}
"""
    idx=s.rfind('</style>');assert idx>=0
    return s[:idx]+css+s[idx:]
