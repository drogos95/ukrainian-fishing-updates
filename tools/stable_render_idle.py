"""Pause idle scene raster work behind open menus; preserve manual and dirty draws."""
import re

def patch(source):
    # Match the current declaration independently of whitespace/default dt.
    anchors=list(re.finditer(r'\bfunction\s+draw\s*\(\s*dt(?:\s*=\s*[^)\n]+)?\s*\)\s*\{',source))
    if len(anchors)!=1:
        declarations=[m.group(0) for m in re.finditer(r'\bfunction\s+draw\s*\([^)\n]*\)\s*\{',source)]
        raise AssertionError(f"Expected one dt water draw, got {len(anchors)}; draw declarations: {declarations[:12]}")
    m=anchors[0]
    print("Water renderer declaration:",m.group(0),repr(source[m.end():m.end()+180]))
    new="""let menuRasterSkipped=0,menuRasterDrawn=0;
"""+m.group(0)+"""
 if(dt>0&&modal&&phase==='idle'&&!waterDirty&&document.getElementById('overlay')?.classList.contains('open')){
  menuRasterSkipped++;return;
 }
 menuRasterDrawn++;
"""
    source=source[:m.start()]+new+source[m.end():]
    anchor=re.compile(r'\banimationTime\s*:\s*t\b')
    assert len(list(anchor.finditer(source)))==1,"Water diagnostics anchor changed"
    source=anchor.sub("menuRasterSkipped,menuRasterDrawn,animationTime:t",source,count=1)
    return source
