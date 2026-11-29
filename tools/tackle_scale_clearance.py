"""Scale 3D tackle, seat the line on guide liners, and extend reel stems."""
from pathlib import Path
def patch(s):
    a=s.index('/* Approved tackle_smooth.html 3D model and materials; game integration. */')
    b=s.index('let lastRigLayoutKey="";function drawRig(){',a)
    assert a>=0 and b>a
    root=Path(__file__).parent
    s=s[:a]+(root/'tackle_3d_engine.js').read_text()+'\n'+(root/'tackle_3d_bridge.js').read_text()+'\n'+s[b:]
    css="""
#tackleGuideLayer{position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:1}
#tackleGuidePath,#app:not(.magnetMode) #thread{stroke:#cbd3c3;stroke-width:.44;opacity:.61;vector-effect:non-scaling-stroke;stroke-linecap:round;stroke-linejoin:round}
#app:not(.tackle3dActive) #tackleGuideLayer,#app.magnetMode #tackleGuideLayer,#app.homeLandscape #tackleGuideLayer{visibility:hidden!important}
#app:has(#intro:not([style*="display: none"])) #tackleGuideLayer,#app:has(#intro:not([style*="display: none"])) #tackle3dCanvas{visibility:hidden!important}
"""
    old="#tackleGuidePath{stroke:#c2cdbb;stroke-width:.38;opacity:.56;vector-effect:non-scaling-stroke}\n#app.tackle3dActive #thread{stroke:#d2d9c9;stroke-width:.48;opacity:.66;vector-effect:non-scaling-stroke}"
    unified="#tackleGuidePath,#app:not(.magnetMode) #thread{stroke:#cbd3c3;stroke-width:.44;opacity:.61;vector-effect:non-scaling-stroke;stroke-linecap:round;stroke-linejoin:round}"
    if old in s:
        assert s.count(old)==1
        return s.replace(old,unified)
    if unified in s:
        return s
    i=s.rfind('</style>')
    assert i>=0
    return s[:i]+css+s[i:]
