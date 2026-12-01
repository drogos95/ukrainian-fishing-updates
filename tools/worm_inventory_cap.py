"""Enforce the inventory limit of 50 worms, including existing saves and imports."""
def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('worm inventory cap anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    # Function declaration is hoisted: old local saves are parsed early.
    edit('function parseImportedSave(raw,forceStarted=true){',
         """function capWormInventory(data){
  if(!data.bait||typeof data.bait!=='object'||Array.isArray(data.bait))data.bait={};
  const value=Number(data.bait['Хробак']);
  data.bait['Хробак']=Number.isFinite(value)?Math.max(0,Math.min(50,Math.floor(value))):0;
  return data.bait['Хробак'];
}
function parseImportedSave(raw,forceStarted=true){""")
    edit("return {...fresh(),...data,controlHints:data.controlHints!==false,",
         "capWormInventory(data);return {...fresh(),...data,controlHints:data.controlHints!==false,")
    edit('function applyAutoSave(data){s=data;',
         'function applyAutoSave(data){capWormInventory(data);s=data;')
    edit('function save(){if(!autoSaveReady)return false;persistAchievementUnlocks();',
         'function save(){if(!autoSaveReady)return false;capWormInventory(s);persistAchievementUnlocks();')
    edit("const stock=s.bait['Хробак']||0,dug=Math.max(0,Math.min(5,50-stock));if(!dug){notice='Запас хробаків: '+stock+' шт. · ліміт накопування 50';render();return}",
         "const previous=s.bait['Хробак'],stock=capWormInventory(s),dug=Math.max(0,Math.min(5,50-stock));if(!dug){notice='Запас хробаків: '+stock+' / 50 шт. · інвентар повний';if(previous!==stock)save();render();return}")
    edit('Хробаків можна накопати прямо на локації — у магазині вони не продаються.',
         'Хробаків можна накопати прямо на локації — максимум 50 шт. в інвентарі. У магазині вони не продаються.')
    d=chr(36)
    edit('assetRow(baitSrc(i),n,'+chr(96)+d+'{s.bait[n]} шт.<br>'+d+'{localBaitHint(i)}',
         'assetRow(baitSrc(i),n,'+chr(96)+d+"{s.bait[n]}"+d+"{n==='Хробак'?' / 50':''} шт.<br>"+d+'{localBaitHint(i)}')
    print('WORM_INVENTORY_CAP: 50 on local/backup/manual/JSON import, save and dig')
    return s
