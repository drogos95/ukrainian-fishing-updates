"""Optional automatic instructional hints; retain actual state and controls."""
def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1, ('global hints anchor',a[:110],s.count(a))
        s=s.replace(a,b,1)
    edit("const fresh=()=>({tutorial:null,money:500,","const fresh=()=>({tutorial:null,controlHints:true,money:500,")
    edit("return {...fresh(),...data,xp:Number.isFinite(data.xp)?data.xp:null,","return {...fresh(),...data,controlHints:data.controlHints!==false,xp:Number.isFinite(data.xp)?data.xp:null,")
    edit("function toggleVib(){", """// Global hints v1: a single persistent opt-out for automatic instructions.
function hintsEnabled(){return s.controlHints!==false}
function hintDisplayText(value){
 if(hintsEnabled()||!value)return value||'';
 // Keep event/status clauses, discard instructions. Also retain non-instructional
 // notices (catch, cash, error, equipment damage, etc.) unmodified.
 const replacements=[
 ['Утримуй котушку для проводки. Відпускай для паузи.',''],
 ['Утримуй котушку',''],
 ['Закинь трохи ближче до берега.',''],
 ['Обери придбану приманку відповідного тесту.','Потрібна сумісна приманка.'],
 ['Відремонтуй спінінговий комплект.','Спінінговий комплект потребує ремонту.'],
 ['Спочатку витягни снасть.','Снасть у воді.'],
 ['УДАР! Торкнись води або котушки!','УДАР!'],
 ['КЛЮЄ! Торкнися води або котушки.','КЛЮЄ!'],
 ['Риба втомилась. Підтягуй до берега!','Риба втомилась.'],
 ['Садок повний. Продай улов.','Садок повний.'],
 ['На цю приманку тут риба не клює. Обери іншу.','На цю приманку тут риба не клює.'],
 ['На цю наживку тут риба не клює. Обери іншу.','На цю наживку тут риба не клює.'],
 ['Наживка закінчилась. Відкрий магазин або накопай хробаків.','Наживка закінчилась.'],
 ['Спорядження зламане. Відремонтуй або заміни в рюкзаку.','Спорядження зламане.'],
 ['Занадто далеко для цього фідера. Закинь ближче.','Занадто далеко для цього фідера.'],
 ['Магніт на дні. Утримуй кнопку, щоб витягнути.','Магніт на дні.'],
 ['Гак на дні. Утримуй кнопку, щоб протягнути по дну.','Гак на дні.'],
 ['Торкнися води, щоб закинути пошуковий комплект.',''],
 ['Торкнись води для проміру дна.',''],
 ['Торкнись води, щоб закинути прикормку.','']
 ];
 const match=replacements.find(([from])=>from===value);
 if(match)return match[1];
 return value.replace(/ · стеж за кінчиком$/i,'')
   .replace(/(?:[ .!]+)(?:Закинь знову|Спробуй іншу точку(?: або наживку)?|Зміни наживку|Обери іншу)[.!]?$/i,'.')
   .replace(/^(?:Торкнися|Торкнись|Натисни|Тицяй|Утримуй|Відпусти|Підмотуй|Стеж за|Обери|Закинь)\\b.*$/iu,'');
}
function setGameNotice(value){
 const text=hintDisplayText(value),el=$('msg');
 setChangedText(el,text);
 el.classList.toggle('quiet',!text||phase==='idle'&&['Улов!','Вудку витягнуто.'].includes(text));
}
function toggleControlHints(){
 if(modal!=='settings')return;
 s.controlHints=!hintsEnabled();save();render();drawPanel();
}
// Settings switches v1: identical styling and accessible state for both preferences.
function preferenceSwitch(key,title,on,disabled=false){
 return '<button type="button" class="preferenceSwitch" data-'+key+' aria-label="'+title+'" aria-pressed="'+String(!!on)+'" '+(disabled?'disabled':'')+'><span aria-hidden="true" class="preferenceTrack"><span class="preferenceKnob"></span></span></button>';
}
function controlHintsSettings(){
 return row('Підказки',hintsEnabled()?'Увімкнено · навчальні та контекстні':'Вимкнено · тільки стан гри та важливі повідомлення',preferenceSwitch('control-hints','Підказки',hintsEnabled()));
}
function vibrationSettings(){
 const supported=vibrationSupported();
 const status=supported?(s.vibrate?'Увімкнено · 3 імпульси':'Вимкнено'):'Недоступно у цьому браузері · скористайся звуком клювання';
 return row('Вібрація при клюванні','<span id="vibStatus">'+status+'</span>',preferenceSwitch('vibration-toggle','Вібрація при клюванні',supported&&s.vibrate,!supported)+b('Тест','testVibration()',!s.vibrate||!supported));
}
$('panel').addEventListener('click',e=>{
 const button=e.target.closest?.('[data-control-hints],[data-vibration-toggle]');
 if(!button)return;
 e.preventDefault();e.stopImmediatePropagation();
 if(button.disabled||modal!=='settings')return;
 if(button.hasAttribute('data-control-hints'))toggleControlHints();
 else if(vibrationSupported())toggleVib();
},true);
function toggleVib(){""")
    # JS word boundaries are ASCII; use whitespace/punctuation for Ukrainian prefixes.
    s=s.replace(r')\b.*$/iu',r')(?:\s|[,.!?:]|$).*$/iu')
    edit("html=head('Налаштування')+graphicsSettings()+audioSettings()+row('Вібрація при клюванні'", "html=head('Налаштування')+graphicsSettings()+audioSettings()+controlHintsSettings()+row('Вібрація при клюванні'")
    edit("const show=autoSaveReady&&s.started&&!modal&&!pending", "const show=hintsEnabled()&&autoSaveReady&&s.started&&!modal&&!pending")
    edit("const msg=tutorialFightHint(),el=$('bitePrompt');","const msg=hintsEnabled()?tutorialFightHint():null,el=$('bitePrompt');")
    edit("const text=biting?'КЛЮЄ! Торкнися води або котушки.':fighting?(energy<=0?'Риба втомилась. Підтягуй до берега!':'Утримуй котушку. Стеж за натягом.'):'';",
         "const text=hintsEnabled()?(biting?'КЛЮЄ! Торкнися води або котушки.':fighting?(energy<=0?'Риба втомилась. Підтягуй до берега!':'Утримуй котушку. Стеж за натягом.'):''):(biting?(spinning()?'УДАР!':'КЛЮЄ!'):fighting&&energy<=0?'Риба втомилась.':'');if(!hintsEnabled()&&(biting||fighting))setGameNotice('');")
    edit("function render(){populationSchools();","function render(){$('app').classList.toggle('noControlHints',!hintsEnabled());populationSchools();")
    edit("setChangedText($('msg'),notice);$('msg').classList.toggle('quiet',!notice||phase==='idle'&&['Улов!','Вудку витягнуто.'].includes(notice));","setGameNotice(notice);")
    edit("$('msg').textContent=active?notice:magnetHint();$('msg').classList.remove('quiet');","setGameNotice(active?notice:hintsEnabled()?magnetHint():'');")
    assert s.count("$('msg').textContent=notice")==4
    s=s.replace("$('msg').textContent=notice","setGameNotice(notice)")
    edit("setGameNotice(notice);$('msg').classList.remove('quiet');return}armSonar()", "setGameNotice(notice);return}armSonar()")
    edit("""row('Вібрація при клюванні',`<span id="vibStatus">${vibrationSupported()?(s.vibrate?'Увімкнено · 3 імпульси':'Вимкнено'):'Браузер не підтримує вібрацію'}</span>`,b(s.vibrate?'Вимкнути':'Увімкнути','toggleVib()')+b('Тест','testVibration()',!s.vibrate||!vibrationSupported()))""","vibrationSettings()")
    # Explicitly requested lessons remain available via FAQ; hide unsolicited offers.
    idx=s.rfind('</style>');assert idx>=0
    css="""
#app.noControlHints .tutorialOffer,#app.noControlHints #tutorialStrip{display:none!important}
#panel button.preferenceSwitch{display:inline-flex;align-items:center;justify-content:center;min-width:48px;width:54px;max-width:54px;min-height:44px;height:44px;padding:4px;border:0;background:transparent;box-shadow:none;flex:0 0 auto;touch-action:manipulation}
#panel .preferenceSwitch .preferenceTrack{display:flex;align-items:center;justify-content:flex-start;width:46px;height:26px;box-sizing:border-box;padding:3px;border:1px solid #b1c5a270;border-radius:20px;background:#52635c}
#panel .preferenceSwitch .preferenceKnob{display:block;width:18px;height:18px;border-radius:50%;background:#f1f0e4;flex:none;transition:transform .12s}
#panel .preferenceSwitch[aria-pressed="true"] .preferenceTrack{background:#5e864e;border-color:#c0d69a}
#panel .preferenceSwitch[aria-pressed="true"] .preferenceKnob{transform:translateX(20px)}
#panel .preferenceSwitch:disabled{opacity:.45;cursor:default}
#panel .preferenceSwitch:focus-visible{outline:2px solid #c0d69a;outline-offset:2px}
"""
    return s[:idx]+css+s[idx:]
