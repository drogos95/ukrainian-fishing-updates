"""Reduce redundant UI work without altering fishing, saves, FPS or artwork."""
import re

def patch(source):
    def edit(old,new):
        nonlocal source
        assert source.count(old)==1, 'Unexpected optimization anchor: '+old[:100]
        source=source.replace(old,new,1)
    edit("""b('Продати спорядження',"showPanel('gearResale')",false,'primary')""",
         """b('Продати спорядження',"showPanel('gearResale')")""")
    edit("const $=id=>document.getElementById(id), fmt=n=>Math.round(n).toLocaleString('uk-UA')+' ₴',",
         "const moneyFormatter=new Intl.NumberFormat('uk-UA'), netFormatter=new Intl.NumberFormat('uk-UA',{maximumFractionDigits:1});\nconst $=id=>document.getElementById(id), fmt=n=>moneyFormatter.format(Math.round(n))+' ₴',")
    edit('function updateQuickKeepnet(){',"""function setChangedText(el,value){value=String(value);if(el.textContent!==value)el.textContent=value}
function setChangedAttr(el,key,value){value=String(value);if(el.getAttribute(key)!==value)el.setAttribute(key,value)}
function updateQuickKeepnet(){""")
    edit("""$('netWeight').textContent=w.toLocaleString('uk-UA',{maximumFractionDigits:1})+'/'+cap+' кг';$('netFill').style.width=Math.min(100,ratio*100)+'%';""",
         """setChangedText($('netWeight'),netFormatter.format(w)+'/'+cap+' кг');const fill=Math.min(100,ratio*100)+'%',bar=$('netFill');if(bar.style.width!==fill)bar.style.width=fill;""")
    edit("""btn.setAttribute('aria-label',""","""setChangedAttr(btn,'aria-label',""")
    # Limit rewrites to render(), where the same HUD elements receive identical text on many calls.
    a=source.index('function render(){');z=source.index('const rigRodTextures=',a)
    render=source[a:z]
    render,n=re.subn(r"\$\('([^']+)'\)\.textContent=([^;]+);",r"setChangedText($('\1'),\2);",render)
    assert n>=12
    source=source[:a]+render+source[z:]
    edit("""$('baitName').textContent=match?label.slice(0,match.index):label;$('baitCount').textContent=match?'×'+match[1]:'';""",
         """setChangedText($('baitName'),match?label.slice(0,match.index):label);setChangedText($('baitCount'),match?'×'+match[1]:'');""")
    # Avoid constructing all comparison objects just to find an item's stable name.
    edit("""const i=comparisonCatalog(shopTab).findIndex(v=>v.name===t);return wrapShopComparison(shopTab,i,markup)""",
         """const list=shopTab==='spin'?spinRods:shopTab==='feeder'?feederRods:shopTab==='baskets'?baskets:shopTab==='lures'?spinLures:shopTab==='keepnet'?keepnets:sonars;const i=list.findIndex(v=>(shopTab==='sonar'?v.name:v[0])===t);return wrapShopComparison(shopTab,i,markup)""")
    # Avoid repeated locale format setup and repeated level lookups in the shop header.
    edit("const g=shopGroup,steps=g==='common'?[]:shopSteps(g),missing=steps.filter(v=>!v.ok),next=missing[0],guide=shopTab==='guide';",
         "const g=shopGroup,steps=g==='common'?[]:shopSteps(g),missing=steps.filter(v=>!v.ok),next=missing[0],guide=shopTab==='guide',level=anglerLevel(),discount=discountPercent();")
    a=source.index('function shopHeader(){');z=source.index('if(guide){',a)
    header=source[a:z].replace("+'Рівень '+anglerLevel()","+ 'Рівень '+level")
    header=header.replace("'Рівень '+anglerLevel()", "'Рівень '+level").replace("Рівень '+anglerLevel()", "Рівень '+level").replace("(discountPercent()?' · Знижка '+discountPercent()", "(discount?' · Знижка '+discount").replace("return b(anglerLevel()<min?", "return b(level<min?")
    assert "return b(level<min?" in header
    source=source[:a]+header+source[z:]
    # Constant SVG attributes do not need mutations on each animation frame.
    a=source.index('function updateFloatRig(now){');z=source.index('function gearThumb(',a)
    rig=source[a:z]
    rig,n=re.subn(r"\bwake\.setAttribute\('visibility',([^;]+?)\)",r"setChangedAttr(wake,'visibility',\1)",rig)
    assert n==4
    rig=rig.replace("e.setAttribute('stroke-width','.8')","setChangedAttr(e,'stroke-width','.8')")
    source=source[:a]+rig+source[z:]
    return source
