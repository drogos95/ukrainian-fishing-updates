"""Extend the approved v9 line physics to float, spinning and feeder tackle."""
def patch(s):
    def edit(old,new,n=1):
        nonlocal s
        assert s.count(old)==n,(old[:120],s.count(old))
        s=s.replace(old,new)
    edit("return !s.spinMode&&!s.feederMode&&s.items.float===0&&!$('app').classList.contains('magnetMode')&&['wait','bite','fight'].includes(phase);", """// All tackle line physics v10: identical guide solver, mode-specific terminal tension.
 return !magnetMode&&!$('app').classList.contains('magnetMode')&&['wait','bite','fight','spin'].includes(phase);""")
    edit("const active=!s.spinMode&&!s.feederMode&&s.items.float===0&&!$('app').classList.contains('magnetMode')&&['wait','bite','fight'].includes(phase);","const active=naturalGuideActive();")
    edit("const starterLineMotion={cast:null,last:null,slack:0};","const starterLineMotion={cast:null,last:null,slack:0,mode:null};")
    edit("const target=phase==='fight'?(hold?.07:.20):phase==='bite'?.22:.92;", """const mode=feeder()?'feeder':spinning()?'spin':'float';
 const target=phase==='fight'?(hold?.07:.20):phase==='bite'?.22:mode==='feeder'?.25:mode==='spin'?(hold?.07:.46):.92;""")
    edit("if(m.cast!==castAt||m.last===null||now<m.last){m.cast=castAt;m.slack=target;m.last=now}","if(m.cast!==castAt||m.mode!==mode||m.last===null||now<m.last){m.cast=castAt;m.mode=mode;m.slack=target;m.last=now}")
    edit("const load=phase==='fight'&&hold?clamp((.92-slack)/.65,0,1):phase==='bite'?clamp((.92-slack)/.68,0,1):0;", """const load=phase==='fight'&&hold||phase==='spin'&&hold?clamp((.92-slack)/.65,0,1):phase==='bite'?clamp((.92-slack)/.68,0,1):feeder()&&phase==='wait'?clamp((.92-slack)/.68,0,1):0;""")
    # Inactive modes retain the old rendering, including magnet fishing.
    # Float profiles and terminal objects are intentionally unchanged.
    return s
