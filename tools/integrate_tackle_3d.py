"""Embed the approved, cached 3D tackle renderer in the existing game."""
from pathlib import Path
def patch(s):
    def edit(a,b,n=1):
        nonlocal s
        assert s.count(a)==n,(a[:120],s.count(a),n)
        s=s.replace(a,b)
    root=Path(__file__).parent
    js=(root/'tackle_3d_engine.js').read_text()+'\n'+(root/'tackle_3d_bridge.js').read_text()
    edit('let lastRigLayoutKey="";function drawRig(){',js+'\nlet lastRigLayoutKey="";function drawRig(){')
    edit('function rodLinePath(g){const', 'function rodLinePath(g){const projected=Tackle3D.route(g);if(projected)return projected;const')
    edit('if(winding){reelAngle=(reelAngle+dt*(520+activeItem(\'reel\')*65))%360;', "if(winding){Tackle3D.wind(dt,520+activeItem('reel')*65);reelAngle=(reelAngle+dt*(520+activeItem('reel')*65))%360;")
    # Don't perform needless hidden SVG animation/layout every frame.
    edit("if(handle)handle.setAttribute('transform',", "if(handle&&!$('app').classList.contains('tackle3dActive'))handle.setAttribute('transform',")
    # The current route places the hit target after drawRig's legacy layout;
    # force a placement even when it matches the previous frame's position.
    edit("if(k!==lastPosition){lastPosition=k;$('reel').style.left=pos[0]+'px';$('reel').style.top=pos[1]+'px'}", "if(k!==lastPosition||parseFloat($('reel').style.left)!==pos[0]||parseFloat($('reel').style.top)!==pos[1]){lastPosition=k;$('reel').style.left=pos[0]+'px';$('reel').style.top=pos[1]+'px'}")
    css="""
#tackle3dCanvas{position:absolute;bottom:0;left:0;pointer-events:none;z-index:1;filter:brightness(calc(1 - var(--darkness)*.43));}
#app.tackle3dActive #rod{visibility:hidden}
#app.magnetMode #tackle3dCanvas,#app.homeLandscape #tackle3dCanvas{visibility:hidden!important}
"""
    i=s.rfind('</style>')
    assert i>=0
    return s[:i]+css+s[i:]
