"""Increase reel size by 20% after phone review; leave all rod dimensions untouched."""
from pathlib import Path
def patch(s):
    a=s.index('/* Approved tackle_smooth.html 3D model and materials; game integration. */')
    b=s.index('const Tackle3D=(()=>{',a)
    old=s[a:b]
    assert 'proportionAudit' in old and 'REEL_VISUAL_SCALE' not in old
    engine=(Path(__file__).parent/'tackle_3d_engine.js').read_text()
    assert 'REEL_VISUAL_SCALE=1.20' in engine
    # Require that the current engine differs only by the three reel-scale edits.
    expected=old.rstrip().replace('let sc=reels[ei][3]*fit.scale/100;','let sc=reels[ei][3]*fit.scale/100*REEL_VISUAL_SCALE;').replace('STEM_EXTENSION=.020,TACKLE_RIGHT_SHIFT=.05;','STEM_EXTENSION=.020,TACKLE_RIGHT_SHIFT=.05,REEL_VISUAL_SCALE=1.20;').replace('STEM_EXTENSION*reels[ei][3]*fit.scale*10','STEM_EXTENSION*reels[ei][3]*fit.scale*10*REEL_VISUAL_SCALE')
    assert expected==engine.rstrip(), 'Unexpected engine change'
    return s[:a]+engine.rstrip()+'\n\n'+s[b:]
