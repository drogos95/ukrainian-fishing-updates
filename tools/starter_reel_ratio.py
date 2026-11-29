"""Starter reel ratio and camera refinement, no changes to other rod geometry."""
from pathlib import Path
def patch(s):
    a=s.index('/* Approved tackle_smooth.html 3D model and materials; game integration. */')
    b=s.index('const Tackle3D=(()=>{',a)
    old=s[a:b]
    anchor="['Стартова 1000','424b50','718451',.43]"
    target="['Стартова 1000','424b50','718451',.432]"
    assert old.count(anchor)==1
    engine=(Path(__file__).parent/'tackle_3d_engine.js').read_text()
    assert target in engine and 'starterView=mode' in engine
    # Confirm all changes outside the camera function are limited to the
    # starter scale and the diagnostic property.
    def strip_view(x):
        a=x.index('function view(W,H){')
        b=x.index('function point(p){',a)
        return x[:a]+x[b:]
    expected=old.rstrip().replace(anchor,target).replace('let clearanceMm=0,proportionAudit=null,guideAudit=[]','let clearanceMm=0,proportionAudit=null,perspectiveAudit=null,guideAudit=[]').replace('clearanceMm,proportionAudit,stemExtensionMm:','clearanceMm,proportionAudit,perspectiveAudit,stemExtensionMm:')
    assert strip_view(expected)==strip_view(engine.rstrip())
    return s[:a]+engine.rstrip()+'\n\n'+s[b:]
