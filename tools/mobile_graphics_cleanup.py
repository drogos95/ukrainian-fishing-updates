"""Reduce unused image decoding, reclaim inactive buffers and remove synthetic wet stripes."""
import json
from ros_night_masks import source_value

def patch(s):
    protected=('embeddedPhotoPack','waterVisualMasks','rosNightLightingMaps','reviewedWaterAnimationMasks','photoSkyMattes','terminalModels','artifactGearModels')
    before={k:source_value(s,k)[1] for k in protected}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('mobile cleanup anchor',a[:120],s.count(a))
        s=s.replace(a,b,1)
    # Native locations use spatial night maps; custom locations use a
    # CSS grade and their own photograph. No path uses old night images.
    frames,_=source_value(s,'lightFrames')
    maps,_=source_value(s,'rosNightLightingMaps')
    assert len(maps)==20 and all(m.get('shade') and m.get('light') for m in maps)
    assert "const isRos=i=>rosIds.includes(i)" in s
    assert "lightingCustom=!isRos(i)||src!==embeddedPhotoPack['l'+i]?.src" in s
    assert "function rosNightMaskActive(){return !!rosNightLightingMaps[s.loc]&&photoLocation(s.loc)?.src===embeddedPhotoPack['l'+s.loc]?.src}" in s
    assert "function lightingTextureWeights(w){return rosNightMaskActive()?[w.day+w.night,w.dawn,w.dusk,0]" in s
    start=s.index('const lightFrames=')+len('const lightFrames=')
    _,n=json.JSONDecoder().raw_decode(s[start:])
    obsolete=sum(len(f['night']) for f in frames if f)
    for f in frames:
        if f:del f['night']
    packed=json.dumps(frames,separators=(',',':'))
    s=s[:start]+packed+s[start+n:]
    edit("['lightDawn','dawn'],['lightDusk','dusk'],['lightNight','night']",
         "['lightDawn','dawn'],['lightDusk','dusk']")
    edit("lightingCustom?null:lightFrames[i][key])}applyLighting()}",
         "lightingCustom?null:lightFrames[i][key])}setSceneImage($('lightNight'),null);applyLighting()}")
    edit("[day,lightFrames[s.loc].dawn,lightFrames[s.loc].dusk,lightFrames[s.loc].night]",
         "[day,lightFrames[s.loc].dawn,lightFrames[s.loc].dusk]")
    edit("for(let i=1;i<4;i++){cumulative+=quant[i];","for(let i=1;i<images.length;i++){cumulative+=quant[i];")
    # Explicitly release old scene buffers and temporary CPU readback
    # surfaces. ImageData is independent of the backing canvas.
    edit("function clearLeaf(){leafImage=null;",
         """// Mobile graphics cleanup v1.
function releaseRaster(c){if(c){if(c.width!==1)c.width=1;if(c.height!==1)c.height=1}}
function clearLeaf(){releaseRaster(leafMaskCanvas);releaseRaster(leafLayer);leafImage=null;""")
    edit("grassPixels=0;grassLayer=null;grassFailed=false;plantWork=",
         "grassPixels=0;releaseRaster(grassLayer);grassLayer=null;grassFailed=false;plantWork=")
    edit("const rgb=sc.getImageData(0,0,W,H).data,cut=c.getImageData(0,0,W,H);",
         "const rgb=sc.getImageData(0,0,W,H).data,cut=c.getImageData(0,0,W,H);releaseRaster(sample);")
    edit("const rgb=sc.getImageData(0,0,W,H).data,water=weatherMaskPixels();",
         "const rgb=sc.getImageData(0,0,W,H).data,water=weatherMaskPixels();releaseRaster(sample);")
    edit("const sc=source.getContext('2d');sc.drawImage(im,(a-dw)/2,(b-dh)/2,dw,dh);",
         "const sc=source.getContext('2d',{willReadFrequently:true});sc.drawImage(im,(a-dw)/2,(b-dh)/2,dw,dh);")
    edit("const rgb=sc.getImageData(0,0,a,b).data,sky=skyCtx.getImageData(0,0,a,b).data,water=weatherMaskPixels();",
         "const rgb=sc.getImageData(0,0,a,b).data,sky=skyCtx.getImageData(0,0,a,b).data,water=weatherMaskPixels();releaseRaster(source);")
    # Keep the approved irregular damp shading and highlights. The old
    # x-only artificial stripe term can create vertical bands after rain.
    edit(",stripeX=Array.from({length:a},(_,x)=>Math.pow(.5+.5*Math.sin(x*.83+Math.sin(x*.12+s.loc)*3),9))","")
    edit("  const stripe=solid?stripeX[x]*(.3+.7*Math.sin(y*.045+x*.08)**2):0;\n","")
    edit("  const solid=!vegetation&&!earth;\n","")
    edit("+patch*13+stripe*25;","+patch*13;")
    edit("else if(wetSurfaceKey!==natureKey){if(wetSurface.width!==1)wetSurface.width=1;if(wetSurface.height!==1)wetSurface.height=1;wetSurfaceKey='';wetSurfaceCount=0;wetSurfaceKind=[0,0,0];}",
         "else if(wetSurfaceKey||wetSurface.width!==1||wetSurface.height!==1){releaseRaster(wetSurface);wetSurfaceKey='';wetSurfaceCount=0;wetSurfaceKind=[0,0,0];}")
    # Rain canvas requires full resolution only while drops are visible.
    # Allocate lazily, before the cadence guard; reset the transform on
    # any reallocation. All drop counts and water impacts are unchanged.
    edit("for(const c of [canvas,rain,base,mask]){c.width=W;c.height=H}",
         "for(const c of [canvas,base,mask]){c.width=W;c.height=H}")
    edit("if(previous>0)rc.clearRect(0,0,W,H);",
         "releaseRaster(rain);")
    edit(" const rasterMode=graphicsMode(),rasterKey=[s.loc,W,H,ratio,rasterMode].join(':');",
         " if(rain.width!==W||rain.height!==H){rain.width=W;rain.height=H;rainRasterKey='';rainRasterTime=-Infinity;}\n const rasterMode=graphicsMode(),rasterKey=[s.loc,W,H,ratio,rasterMode].join(':');")
    # Unreferenced earlier ripple renderer, superseded by current water.
    assert s.count('rosCurrent(')==1
    a=s.index('function rosCurrent(')
    b=s.index('// Transparent highlights:',a)
    s=s[:a]+s[b:]
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('MOBILE_GRAPHICS_CLEANUP',{'obsolete_night_images':sum(f is not None for f in frames),'removed_base64_chars':obsolete,'removed_html_chars':n-len(packed),'protected_assets':before})
    return s
