"""Use the same shop artwork for every missing-kit preview, including repair rows."""
from ros_night_masks import source_value

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','terminalModels','artifactGearModels','newItemArt','feederMenuTextures','waterVisualMasks','photoSkyMattes')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('kit canonical anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    a=s.index('function kitRequirementIcon(label){')
    b=s.index('function modeSetupPanel(){',a)
    s=s[:a]+"""function kitRequirementIcon(key,group=modeGroup(modeRequest)){
  return shopCategoryArt(key,group);
}
"""+s[b:]
    edit('requirements.push({button,label,source:row});',
         "requirements.push({button,label,source:row,key:row.closest('[data-kit-key]')?.dataset.kitKey});")
    edit("icon.innerHTML=kitRequirementIcon(item.label);",
         "icon.innerHTML=kitRequirementIcon(item.key);row.dataset.kitKey=item.key;")
    d=chr(36)
    edit('<div class="setupLine"><span>'+d+'{n.label}',
         '<div class="setupLine" data-kit-key="'+d+'{n.key}"><span class="kitV2Icon">'+d+'{kitRequirementIcon(n.key,modeGroup(spin))}</span><span class="kitRawLabel">'+d+'{n.label}')
    edit('return assetCatalogRow(key,itemPhoto(key)||gearThumb(catalogTab,i))',
         'return assetCatalogRow(key,terminalModel(catalogTab,i)?.src||itemPhoto(key)||gearThumb(catalogTab,i))')
    edit("label=isPhoto?(c?.generated?'Фотореалістична ілюстрація':'Фото додано'):'Ілюстрація';",
         "label=/^g(?:float|hook|line)-[0-9]+$/.test(key)&&typeof terminalModel==='function'?'Ігрова модель 2.5D':isPhoto?(c?.generated?'Фотореалістична ілюстрація':'Фото додано'):'Ілюстрація';")
    css="""
/* Canonical equipment previews: same image as shop, no pictogram layer. */
#panel .modeSetup .kitV2Icon{width:38px;height:38px;flex:0 0 38px;display:grid;place-items:center;overflow:hidden;box-sizing:border-box;border-radius:8px}
#panel .modeSetup .kitV2Icon .thumbBox{width:100%!important;height:100%!important;min-width:0!important;max-width:100%!important;flex:none!important;margin:0!important;padding:2px!important;box-sizing:border-box;display:flex!important;align-items:center;justify-content:center;background:none!important;border:0!important;box-shadow:none!important}
#panel .modeSetup .kitV2Icon img{width:100%!important;height:100%!important;max-width:100%!important;max-height:100%!important;object-fit:contain;display:block}
#panel .modeSetup .kitRawLabel{flex:1;min-width:0}
#panel[data-section] .kitV2 .kitV2Row{grid-template-columns:38px minmax(0,1fr) var(--kit-action)}
@media(max-width:340px){#panel .modeSetup .kitV2Icon{width:30px;height:30px;flex-basis:30px}#panel[data-section] .kitV2 .kitV2Row{grid-template-columns:30px minmax(0,1fr) var(--kit-action)}}
"""
    idx=s.rfind('</style>');assert idx>=0
    s=s[:idx]+css+s[idx:]
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    return s
