"""Pause expensive scene raster work while an idle fishing scene is covered by a menu.
Preserve the original render function for manual draws, scene changes and active fishing.
"""
def patch(source):
    anchor="function draw(dt=.04){if(document.hidden)return;"
    assert source.count(anchor)==1, "Water renderer anchor changed"
    # A dirty scene must still initialize, even if a menu is open. A manual draw
    # (dt=0) is never skipped. Active casts, bites and fights retain full cadence.
    new="""let menuRasterSkipped=0;
function draw(dt=.04){if(document.hidden)return;
 if(dt>0&&modal&&phase==='idle'&&!waterDirty&&document.getElementById('overlay')?.classList.contains('open')){
  menuRasterSkipped++;return;
 }
"""
    source=source.replace(anchor,new,1)
    # Existing diagnostic object is used by the real browser tests.
    anchor="animationTime:t"
    assert source.count(anchor)==1, "Water diagnostics anchor changed"
    source=source.replace(anchor,"menuRasterSkipped,animationTime:t",1)
    return source
