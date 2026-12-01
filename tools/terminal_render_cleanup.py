"""Keep approved RGBA models and geometry; remove redundant art and DOM writes."""
import base64,io,json
from PIL import Image
from ros_night_masks import source_value

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks','photoSkyMattes','artifactGearModels')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('terminal cleanup anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    def read(name):
        start=s.index('const '+name+'=')+len('const '+name+'=')
        obj,n=json.JSONDecoder().raw_decode(s[start:])
        return start,n,obj
    start,n,models=read('terminalModels')
    oldlen=n
    for group in models.values():
        for model in group:
            raw=base64.b64decode(model['src'].split(',')[1])
            im=Image.open(io.BytesIO(raw)).convert('RGBA')
            buf=io.BytesIO();im.save(buf,'WEBP',lossless=True,method=6,exact=True)
            data=buf.getvalue()
            assert Image.open(io.BytesIO(data)).convert('RGBA').tobytes()==im.tobytes()
            if len(data)<len(raw):model['src']='data:image/webp;base64,'+base64.b64encode(data).decode()
    packed=json.dumps(models,separators=(',',':'))
    s=s[:start]+packed+s[start+n:]
    # Legacy lure images have no remaining consumer. Other item art stays intact.
    assert 'newItemArt.lure' not in s and "newItemArt['lure']" not in s and 'newItemArt["lure"]' not in s
    start,n,art=read('newItemArt')
    assert len(art['lure'])==8
    del art['lure']
    art_new=json.dumps(art,separators=(',',':'))
    removed=n-len(art_new)+oldlen-len(packed)
    s=s[:start]+art_new+s[start+n:]
    # Share the existing bounded menu image cache with the live SVG.
    # menuImage has a data-URI fallback on unsupported browsers or cache limits.
    edit("""function terminalSprite(k,i,x,y,w,h,cls=''){""",
         """function terminalTextureURL(k,i){const m=terminalModel(k,i);return m?menuImage(m.src):''}
function terminalSprite(k,i,x,y,w,h,cls=''){""")
    edit("""+'-"'""", """+'-"'""") if False else None
    edit("""+'"'""","""+'"'""") if False else None
    edit("""+'\" href=\"'+m.src+'\" x=\"'+x.toFixed(3)""",
         """+'\" href=\"'+terminalTextureURL(k,i)+'\" x=\"'+x.toFixed(3)""")
    # Keep exact path and pose; skip unchanged writes and hidden model pose.
    edit("svg.style.display='none';$('magnetHead').setAttribute('visibility','hidden');return}svg.style.display='block';",
         "setChangedStyle(svg,'display','none');setChangedAttr($('magnetHead'),'visibility','hidden');return}setChangedStyle(svg,'display','block');")
    edit("svg.setAttribute('viewBox',"+chr(96)+"0 0 "+chr(36)+"{W} "+chr(36)+"{H}"+chr(96)+");const ax=W*.83",
         "setChangedAttr(svg,'viewBox',"+chr(96)+"0 0 "+chr(36)+"{W} "+chr(36)+"{H}"+chr(96)+");const ax=W*.83")
    edit("const pose=magnetEyePose(model,size,ih,ax,ay,px,py);const d=m.stage==='cast'?",
         "const pose=m.stage==='cast'?magnetEyePose(model,size,ih,ax,ay,px,py):null;const d=m.stage==='cast'?")
    edit("for(const id of ['magnetRopeShadow','magnetRope','magnetRopeBraid'])$(id).setAttribute('d',d);",
         "for(const id of ['magnetRopeShadow','magnetRope','magnetRopeBraid'])setChangedAttr($(id),'d',d);")
    edit("head.setAttribute('visibility',visible?'visible':'hidden');if(visible){const src=artifactGearModels[model];if(src&&pic.getAttribute('href')!==src)pic.setAttribute('href',src);",
         "setChangedAttr(head,'visibility',visible?'visible':'hidden');if(visible){const src=menuImage(artifactGearModels[model]);if(src)setChangedAttr(pic,'href',src);")
    edit("$('magnetRipple').setAttribute('transform',"+chr(96)+"translate("+chr(36)+"{rx??px} "+chr(36)+"{ry??py})"+chr(96)+");$('magnetRipple').setAttribute('opacity',ripple?'.65':'0')",
         "setChangedAttr($('magnetRipple'),'transform',"+chr(96)+"translate("+chr(36)+"{rx??px} "+chr(36)+"{ry??py})"+chr(96)+");setChangedAttr($('magnetRipple'),'opacity',ripple?'.65':'0')")
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('TERMINAL_CLEANUP_LOSSLESS',{'sprites':sum(map(len,models.values())),'removed_html_bytes':removed})
    return s
