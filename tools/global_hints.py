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
function controlHintsSettings(){
 return row('Підказки',hintsEnabled()?'Увімкнено · навчальні та контекстні':'Вимкнено · тільки стан гри та важливі повідомлення',
 '<button type="button" data-control-hints aria-pressed="'+String(hintsEnabled())+'">'+(hintsEnabled()?'Вимкнути':'Увімкнути')+'</button>');
}
$('panel').addEventListener('click',e=>{
 const button=e.target.closest?.('[data-control-hints]');
 if(button){e.preventDefault();e.stopImmediatePropagation();toggleControlHints()}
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
    # Explicitly requested lessons remain available via FAQ; hide unsolicited offers.
    idx=s.rfind('</style>');assert idx>=0
    return s[:idx]+"\n#app.noControlHints .tutorialOffer,#app.noControlHints #tutorialStrip{display:none!important}\n"+s[idx:]
