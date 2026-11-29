"""Audit the signed live build and reduce avoidable DOM/graphics work.
Preserve game rules, save schema, all assets and fallback rendering."""
import collections, hashlib, json, re
from html.parser import HTMLParser

def patch(s):
    def edit(a,b,n=1):
        nonlocal s
        assert s.count(a)==n,('Revision anchor',a[:100],s.count(a),n)
        s=s.replace(a,b)
    # Keep the 2D renderer available, but never animate its hidden SVG
    # while the 3D renderer supplies the actual guide path.
    edit("return [tip[0]+ux*bend,tip[1]+uy*bend]}","}")
    edit("const bend=g.bend;if(g.renderedBend===bend)return [tip[0]+ux*bend,tip[1]+uy*bend];g.renderedBend=bend;","const bend=g.bend;if(!$('app').classList.contains('tackle3dActive'))syncLegacyBend(g);return [tip[0]+ux*bend,tip[1]+uy*bend]}\nfunction syncLegacyBend(g){const {L,bend}=g;if(g.renderedBend===bend)return;g.renderedBend=bend;")
    edit("if(projected)return projected;const {L,width,base,angle,bend,guideCenters,reelExit}=g;","if(projected)return projected;syncLegacyBend(g);const {L,width,base,angle,bend,guideCenters,reelExit}=g;")
    # Reuse a single reel body resource in the generated fallback markup.
    body=chr(36)+'{reel.body}'
    edit('<image href="'+body+'" width="362" height="362"/>','<use href="#rigReelBodyTex"/>',2)
    edit('<defs><image id="rigRodTexture"','<defs><image id="rigReelBodyTex" href="'+body+'" width="362" height="362"/><image id="rigRodTexture"')
    edit('<clipPath id="fixedReelFoot"><rect x="0" y="0" width="362" height="53"/></clipPath><clipPath id="rotatingReelBody"><rect x="0" y="60" width="362" height="302"/></clipPath>','')
    # Avoid rebuilding an unchanged water-line/float/wake SVG attribute.
    a=s.index('function updateFloatRig(now){');b=s.index('function gearThumb(',a)
    part=s[a:b]
    part,n=re.subn(r"\b(thread|f|wake|e)\.setAttribute\(",r"setChangedAttr(\1,",part)
    assert n>=10
    s=s[:a]+part+s[b:]
    # Avoid identical DOM writes during HUD refresh.
    a=s.index('function render(){');b=s.index('const rigRodTextures=',a)
    part=s[a:b]
    part,n=re.subn(r"(\$\('[^']+'\))\.setAttribute\(",r"setChangedAttr(\1,",part)
    assert n>=2
    s=s[:a]+part+s[b:]
    # Release the redundant markup string on closing a panel. Existing DOM,
    # focus handling, event delegation, animations and save handling remain.
    edit("previousPanelSection=null;if(panelFade){panelFade.cancel();panelFade=null}render();","previousPanelSection=null;previousPanelMarkup=null;if(panelFade){panelFade.cancel();panelFade=null}render();")
    # Skip redundant layout writes in the lighting and weather HUD.
    edit("function applyWeather(){","function setChangedStyle(el,key,value){value=String(value);if(el.style[key]!==value)el.style[key]=value}\nfunction applyWeather(){")
    edit("$('weatherCloud').style.opacity=String(w.cloud*.66+w.rain*.90);$('weatherFog').style.opacity=String(w.fog*(.84-night*.53));","setChangedStyle($('weatherCloud'),'opacity',w.cloud*.66+w.rain*.90);setChangedStyle($('weatherFog'),'opacity',w.fog*(.84-night*.53));")
    edit("const night=w.night,dark=night+.20*w.dawn+.23*w.dusk;$('app').style.setProperty('--darkness',dark.toFixed(4));","const night=w.night,dark=night+.20*w.dawn+.23*w.dusk,style=$('app').style,darkness=dark.toFixed(4);if(style.getPropertyValue('--darkness')!==darkness)style.setProperty('--darkness',darkness);")
    # Repeated rule confirmed in the same unconditional stylesheet. The sonar
    # empty-hint rule inside a media query is intentionally retained.
    edit('.assetRow{gap:8px}.assetRow>div:first-of-type{min-width:0}.assetRow button','.assetRow{gap:8px}.assetRow button')
    return s

class HTMLAudit(HTMLParser):
    def __init__(self):
        super().__init__();self.ids=collections.Counter();self.tags=collections.Counter()
    def handle_starttag(self,tag,attrs):
        self.tags[tag]+=1
        for k,v in attrs:
            if k=='id':self.ids[v]+=1

def inventory(s):
    uri=re.compile(r'data:(?:image|audio|font)/[A-Za-z0-9.+-]+;base64,[A-Za-z0-9+/=]+')
    counts=collections.Counter()
    payload=0
    for m in uri.finditer(s):
        data=m.group();counts[hashlib.sha256(data.encode()).hexdigest()]+=1;payload+=len(data)
    p=HTMLAudit();p.feed(s)
    return counts,p,dict(html_bytes=len(s.encode()),data_uri_count=sum(counts.values()),unique_data_uris=len(counts),data_uri_bytes=payload,duplicate_data_uris=sum(n-1 for n in counts.values()),style_blocks=p.tags['style'],script_blocks=p.tags['script'],static_ids=len(p.ids),duplicate_static_ids=sorted(k for k,n in p.ids.items() if n>1))

def audit(before,after,path):
    a,pa,ia=inventory(before);b,pb,ib=inventory(after)
    assert a==b,'Embedded asset changed or removed'
    assert pa.ids==pb.ids,'Static HTML IDs changed'
    assert not ib['duplicate_static_ids']
    assert ia['script_blocks']==ib['script_blocks']
    assert ia['style_blocks']==ib['style_blocks']
    report=dict(before=ia,after=ib,bytes_saved=ia['html_bytes']-ib['html_bytes'],assets_exactly_preserved=True,static_ids_preserved=True,changes=['hidden fallback SVG animation skipped','fallback geometry resynchronized on demand','duplicate runtime reel image reference removed','two unused clip paths removed','unchanged HUD/rig attributes skipped','closed-panel cached markup released','duplicate unconditional CSS rule removed'],limitations=['No asset recompression; no visual quality reduction','Browser benchmarks are not measurements on physical Android'])
    path.write_text(json.dumps(report,indent=2,ensure_ascii=False))
    print('FULL_REVISION_AUDIT',json.dumps(report,ensure_ascii=False))
