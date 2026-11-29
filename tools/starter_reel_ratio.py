"""Make the starter reel exactly 90% of Flagman 2000; no other geometry changes."""
from pathlib import Path
def patch(s):
    a=s.index('/* Approved tackle_smooth.html 3D model and materials; game integration. */')
    b=s.index('const Tackle3D=(()=>{',a)
    old=s[a:b]
    anchor="['Стартова 1000','424b50','718451',.43]"
    target="['Стартова 1000','424b50','718451',.432]"
    assert old.count(anchor)==1
    engine=(Path(__file__).parent/'tackle_3d_engine.js').read_text()
    assert old.rstrip().replace(anchor,target)==engine.rstrip()
    return s[:a]+engine.rstrip()+'\n\n'+s[b:]
