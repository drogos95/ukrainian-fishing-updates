"""Match starter float rod visual length and camera to Ultralight, preserving gameplay."""
from pathlib import Path
def patch(s):
    a=s.index('/* Approved tackle_smooth.html 3D model and materials; game integration. */')
    b=s.index('const Tackle3D=(()=>{',a)
    old=s[a:b]
    anchor="['Бамбукова 3 м','b28742',3,.012,0]"
    target="['Бамбукова 3 м','b28742',2.05,.012,0]"
    assert old.count(anchor)==1
    engine=(Path(__file__).parent/'tackle_3d_engine.js').read_text()
    assert target in engine and 'starterView=mode' not in engine
    def strip_view(x):
        a=x.index('function view(W,H){')
        b=x.index('function point(p){',a)
        return x[:a]+x[b:]
    assert strip_view(old.rstrip().replace(anchor,target))==strip_view(engine.rstrip())
    return s[:a]+engine.rstrip()+'\n\n'+s[b:]
