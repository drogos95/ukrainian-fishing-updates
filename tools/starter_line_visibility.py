"""Improve perceptibility of existing visual-only line motion; retain float and rod assets."""
def patch(s):
    changes=[
        ("const sag=Math.min(9,length*.035)*Math.max(0,Math.min(1,slack));", "const sag=Math.min(25,length*.19)*Math.max(0,Math.min(1,slack));"),
        ("const sway=Math.min(1.2,length*.008)*wave*slack;", "const sway=Math.min(26,length*.30)*slack*(.88+.12*wave);"),
        ("f(a[0]+dx*2/3-sway*.35)", "f(a[0]+dx*2/3+sway*.82)"),
        ("s.items.rod===0&&s.items.reel===0&&s.items.float===0", "s.items.float===0"),
        ("phase==='bite'?.27:.84", "phase==='bite'?.22:.92"),
        ("// Visual only: one bounded damped slack value, no extra render loop or mesh.", "// Visual only: one bounded damped slack value, no extra render loop or mesh. Pilot line visibility v2: noticeable lateral bow on near-vertical casts.")
    ]
    for old,new in changes:
        assert s.count(old)==1,old
        s=s.replace(old,new,1)
    return s
