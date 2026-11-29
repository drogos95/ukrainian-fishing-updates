"""Remove the unoccluded spool overlay; preserve roller contact and the main fishing line."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1, ('Reel overlay cleanup anchor',old[:120],s.count(old))
        s=s.replace(old,new,1)
    edit("const lead=document.createElementNS(ns,'path');lead.id='tackleReelLead';lead.setAttribute('fill','none');lead.setAttribute('stroke-linecap','round');guideLayer.append(lead);",
         "// Reel overlay cleanup v12: the spool already has wound-line geometry; no extra foreground stroke.")
    edit("""   const lead=$('tackleReelLead');
   if(lead){const l=next.reelLead;const f=p=>p.map(v=>v.toFixed(3)).join(' ');
    setChangedAttr(lead,'d',l&&Number.isFinite(l.spool[0])&&Number.isFinite(l.spool[1])&&Number.isFinite(l.roller[0])&&Number.isFinite(l.roller[1])?'M'+f(l.spool)+' L'+f(l.roller):'');
   }""", "")
    edit("""#tackleReelLead{stroke:rgba(222,235,226,.82);stroke-width:.8;fill:none;pointer-events:none;visibility:hidden}
#app.tackle3dActive:not(.magnetMode):not(.homeLandscape) #tackleReelLead{visibility:visible}
#app.menuOpen #tackleReelLead,#app:has(#intro:not([style*="display: none"])) #tackleReelLead{visibility:hidden!important}
""", "")
    assert 'tackleReelLead' not in s, 'Obsolete overlay remains'
    return s
