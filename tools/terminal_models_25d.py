"""Canonical 2.5D terminal models from the reviewed physical artwork, shared by scene and shop."""
import json,base64,io,re
from PIL import Image
from ros_night_masks import source_value

def patch(s,pack):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks','photoSkyMattes')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('terminal model anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    def source(name):
        start=s.index('const '+name+'=')+len('const '+name+'=')
        return json.JSONDecoder().raw_decode(s[start:])[0]
    def sprite(src,rotation=0):
        im=Image.open(io.BytesIO(base64.b64decode(src.split(',',1)[1]))).convert('RGBA')
        if rotation: im=im.rotate(rotation,resample=Image.Resampling.BICUBIC,expand=True)
        im=im.crop(im.getbbox())
        im.thumbnail((384,384),Image.Resampling.LANCZOS)
        # Add two transparent pixels to avoid filtering the cropped edges.
        p=Image.new('RGBA',(im.width+4,im.height+4));p.paste(im,(2,2))
        buf=io.BytesIO();p.save(buf,format='WEBP',lossless=True)
        return dict(src='data:image/webp;base64,'+base64.b64encode(buf.getvalue()).decode(),w=p.width,h=p.height)
    models={k:[sprite(pack['g'+k+'-'+str(i)]['src'],45 if k=='float' and i==0 else 0) for i in range(n)] for k,n in [('float',7),('line',6),('hook',6)]}
    models['basket']=[sprite(v) for v in source('basketFlightTextures')]
    models['lure']=[sprite(v) for v in source('newItemArt')['lure']]
    assert len(models['basket'])==5 and len(models['lure'])==8
    # All existing 3D geometry, original images and save fields are preserved.
    js=r"""
// Canonical terminal model sprites, generated once at build time. No new RAF,
// runtime canvas or image generation. Both scene and shop use the same src.
function terminalModel(k,i){return terminalModels[k]?.[i]}
function terminalSprite(k,i,x,y,w,h,cls=''){
 const m=terminalModel(k,i);return m?'<image class="'+cls+'" data-terminal="'+k+'-'+i+'" href="'+m.src+'" x="'+x.toFixed(3)+'" y="'+y.toFixed(3)+'" width="'+w.toFixed(3)+'" height="'+h.toFixed(3)+'" preserveAspectRatio="xMidYMid meet"/>':'';
}
function terminalMenu(k,i){const m=terminalModel(k,i);return m?thumb(m.src):''}
function gearDisplayArt(k,i){if(terminalModel(k,i))return terminalMenu(k,i);const src=itemPhoto('g'+k+'-'+i);return src?thumb(src):gearThumb(k,i)}
function terminalFloatArt(i){
 const m=terminalModel('float',i),p=floatProfiles[i],z=floatStyles[i][2];
 const h=(p.keel-p.top)*z,w=h*m.w/m.h;
 // Marine spherical float has its waterline at the centre of its body,
 // not the generic antenna/bottom profile used by the old flat SVG.
 const line=[.65,.61,.63,.62,.55,.53,.62][i],y=-h*line;
 return '<g class="'+(i===0?'starterFloatVolume':i===6?'floatGlow':'terminalFloatVolume')+'">'+terminalSprite('float',i,-w/2,y,w,h)+'</g>';
}
function terminalFeederArt(i){
 const m=terminalModel('basket',i);if(!m)return '';
 const h=[19,22,23,26,29][i],w=h*m.w/m.h;
 // Eye is centred near the top of the cropped physical feeder sprite.
 return '<g class="feederFlightModel" data-basket="'+i+'" data-anchor="0 0">'+terminalSprite('basket',i,-w/2,-h*.062,w,h)+'</g>';
}
function terminalLureArt(i){
 const m=terminalModel('lure',i);if(!m)return '';
 const vertical=[0,1,5].includes(i),w=vertical?18:26,h=w*m.h/m.w;
 return terminalSprite('lure',i,vertical?-w/2:-1,vertical?-1:-h*.38,w,h);
}
"""
    # Place const before any render path; functions are hoisted as before.
    a=s.index('function floatArt(i){')
    b=s.index('function floatWaterArt(i){',a)
    s=s[:a]+'const terminalModels='+json.dumps(models,separators=(',',':'))+';\n'+js+'\nfunction floatArt(i){return terminalFloatArt(i)}\n'+s[b:]
    a=s.index('function feederFlightArt(i){')
    b=s.index('function floatFogTransmission(',a)
    s=s[:a]+'function feederFlightArt(i){return terminalFeederArt(i)}\n'+s[b:]
    # These old menu and flight sources are no longer separate at runtime.
    edit('function basketArt(i){return basketMenuTextures[i]}','function basketArt(i){return terminalModel("basket",i).src}')
    a=s.index('function feederRigSvg(i){');b=s.index('function feederShop(',a)
    s=s[:a]+'function feederRigSvg(i){return terminalFeederArt(i)}\n'+s[b:]
    a=s.index('function lureShape(i){');b=s.index('function spinShop(',a)
    s=s[:a]+'function lureShape(i){return terminalLureArt(i)}\nfunction lureArt(i){return terminalModel("lure",i).src}\n'+s[b:]
    edit('itemPhoto("g"+k+"-"+i)?thumb(itemPhoto("g"+k+"-"+i)):gearThumb(k,i)','gearDisplayArt(k,i)')
    a="itemPhoto('g'+k+'-'+i)?thumb(itemPhoto('g'+k+'-'+i)):gearThumb(k,i)"
    assert s.count(a)==2
    s=s.replace(a,'gearDisplayArt(k,i)')
    edit("const src=itemPhoto('g'+k+'-'+i);return src?thumb(src):gearThumb(k,i)}\n  const src=k==='spin'", "return gearDisplayArt(k,i)}\n  const src=k==='spin'")
    # Remove the obsolete independent basket menu and flight images: all
    # users of these arrays were replaced by the canonical cropped sprites.
    for name in ('basketMenuTextures','basketFlightTextures'):
        a=s.index('const '+name+'=')
        start=a+len('const '+name+'=')
        _,n=json.JSONDecoder().raw_decode(s[start:])
        assert s[start+n]==';'
        s=s[:a]+s[start+n+1:]
        assert name not in s
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('TERMINAL_MODELS_25D', {k:len(v) for k,v in models.items()})
    from magnet_eye_attachment import patch as eye_patch
    from terminal_render_cleanup import patch as cleanup_patch
    from kit_canonical_art import patch as kit_patch
    from fight_meter_icons import patch as meter_patch
    from worm_inventory_cap import patch as worm_patch
    from clock_period_labels import patch as clock_patch
    from mobile_graphics_cleanup import patch as mobile_patch
    return mobile_patch(clock_patch(worm_patch(meter_patch(kit_patch(cleanup_patch(eye_patch(s)))))))
