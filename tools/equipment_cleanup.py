"""Equipment-only resale entry, navigation and less redundant inventory rendering."""
def patch(source):
    def edit(old,new):
        nonlocal source
        assert source.count(old)==1, 'Unexpected source anchor: '+old[:100]
        source=source.replace(old,new,1)
    edit("""if(shopTab==='guide'){html+='<div class="action tight">'+b('Продати спорядження',"showPanel('gearResale')")+'</div>'}else if(shopTab==='feeder')""",
         """if(shopTab==='guide'){}else if(shopTab==='feeder')""")
    edit("""b('‹ Магазин',"showPanel('shop')",false,'resaleLink')""",
         """b('‹ Спорядження',"showPanel('gear')",false,'resaleLink')""")
    # Build each category once per redraw; the same rows drive counts, selection and display.
    edit("const available=resaleEligible(),valid=new Set(available.map(r=>r.key));",
         "const groups=resaleGroups.map(([k,label])=>{const entries=resaleRows(k);return {k,label,entries,eligible:entries.filter(r=>!resaleReason(r.e,r.i))}}),available=groups.flatMap(g=>g.eligible),valid=new Set(available.map(r=>r.key));")
    edit("for(const [k,label] of resaleGroups){\n    const entries=resaleRows(k),eligible=entries.filter(r=>!resaleReason(r.e,r.i)),visible=resaleHideProtected?eligible:entries;",
         "for(const {k,label,entries,eligible} of groups){\n    const visible=resaleHideProtected?eligible:entries;")
    # Repeatedly setting identical inline styles/attributes on hidden groundbait zones is needless.
    edit("layer.toggleAttribute('hidden',!on);layer.style.display=on?'block':'none';",
         "if(layer.hasAttribute('hidden')===!!on)layer.toggleAttribute('hidden',!on);const zoneDisplay=on?'block':'none';if(layer.style.display!==zoneDisplay)layer.style.display=zoneDisplay;")
    return source
