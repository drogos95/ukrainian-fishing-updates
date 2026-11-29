"""Anchor update dialog immediately above the home title, not at the top of the screen."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,(old,s.count(old))
        s=s.replace(old,new,1)
    assert 'id="menuReadabilityAudit"' in s
    edit('align-items:flex-start!important;\n  padding-top:max(12px,env(safe-area-inset-top))!important;',
         'align-items:var(--fish-update-align,flex-start)!important;\n  padding-bottom:var(--fish-update-bottom,12px)!important;\n  padding-top:max(12px,env(safe-area-inset-top))!important;')
    edit('let limit=window.innerHeight-24;',
         "let limit=window.innerHeight-24;\n    let align='flex-start',bottom=12;")
    edit('limit=Math.max(72,Math.floor(boundary-top-12));',
         "const bounds=overlay.getBoundingClientRect();\n        bottom=Math.max(12,Math.ceil(bounds.bottom-boundary+12));\n        limit=Math.max(1,Math.floor(bounds.height-top-bottom));\n        align='flex-end';")
    edit("overlay.style.setProperty('--fish-update-space',limit+'px');",
         "overlay.style.setProperty('--fish-update-align',align);\n    overlay.style.setProperty('--fish-update-bottom',bottom+'px');\n    overlay.style.setProperty('--fish-update-space',limit+'px');")
    # Do not reset scroll on each content mutation; long update notes remain scrollable.
    edit("    if(card&&card.scrollHeight>card.clientHeight)card.scrollTop=0;",'    // Preserve the user’s scroll position when the dialog is remeasured.')
    return s
