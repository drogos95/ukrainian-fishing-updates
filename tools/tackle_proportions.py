"""Refine only the 3D engine; preserve bridge, legacy fallback, assets and save schema."""
from pathlib import Path
def patch(s):
    a=s.index('/* Approved tackle_smooth.html 3D model and materials; game integration. */')
    b=s.index('const Tackle3D=(()=>{',a)
    old=s[a:b]
    assert 'STEM_EXTENSION=.035' in old and 'fits[0].scale=120' in old
    engine=(Path(__file__).parent/'tackle_3d_engine.js').read_text()
    assert 'proportionAudit' in engine and 'TACKLE_RIGHT_SHIFT=.05' in engine
    return s[:a]+engine.rstrip()+'\n\n'+s[b:]
