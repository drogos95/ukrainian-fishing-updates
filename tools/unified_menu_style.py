"""Shared menu appearance; preserve the original glass surface and content."""
CSS = '''
/* Penguin Games: common glass menu design. No opaque secondary headers. */
#panel{
  --menu-card-bg:rgba(20,55,42,.42);
  --menu-border:rgba(200,184,125,.38);
  --menu-radius:12px;
  --menu-gap:8px;
  --menu-pad:10px;
  --menu-active:linear-gradient(160deg,#d3e2ae,#a0c17c);
}
#panel[data-section] .head,
#panel[data-section="gear"] .gearSticky .head{
  position:relative;top:auto;z-index:auto;
  margin:0 0 10px;padding:10px 0 9px;
  min-height:60px;box-sizing:border-box;gap:8px;
  background:transparent!important;
  border:0;border-radius:0;box-shadow:none!important;
}
#panel[data-section] .head:before{
  content:"";position:absolute;inset:0;
  background-image:var(--glass-pattern);background-size:28px 28px;
  opacity:.48;pointer-events:none;z-index:-1;
  mask-image:linear-gradient(#000,transparent);
  -webkit-mask-image:linear-gradient(#000,transparent);
}
#panel[data-section] .head h2{
  font-size:clamp(20px,5.7vw,24px);line-height:1.15;
  font-weight:750;min-width:0;margin:0;
}
#panel[data-section] .headnav{gap:6px;flex-shrink:0}
#panel[data-section] .headnav button{
  width:40px;min-width:40px;height:40px;padding:0;
  border:1px solid var(--menu-border);border-radius:var(--menu-radius);
  background:var(--menu-card-bg)!important;color:var(--glass-text);
  box-shadow:none!important;font-size:19px;
}
#panel[data-section="gear"] .gearSticky{
  position:relative;top:auto;z-index:auto;
  margin:0 0 10px;padding:0;
  background:none!important;border:0;box-shadow:none!important;
}
#panel[data-section="gear"] .gearSticky .modeHints{margin:0 0 10px}
#panel[data-section] :is(.shopBalance,.shopCompactSummary,.compactGearSummary,.pill,.faqItem,.questCard,.medalCollection,.medalDetail,.modeSetup,.soundSettings,.shopComparePanel,.profileNext,.anglerHeading){
  background:var(--menu-card-bg);border:1px solid var(--menu-border);
  border-radius:var(--menu-radius);padding:var(--menu-pad);
  margin:0 0 var(--menu-gap);box-shadow:none;
}
#panel[data-section] :is(.row,.compactGearCard,.shopCategory){
  background:var(--menu-card-bg);border:1px solid var(--menu-border);
  border-radius:var(--menu-radius);box-shadow:none;
}
#panel[data-section] .row{padding:8px;gap:8px;margin:0 0 var(--menu-gap)}
#panel[data-section] :is(.shopGroups,.modeHints,.journalTabs,.catalogTabs,.tabs){gap:var(--menu-gap)}
#panel[data-section] :is(.shopGroups,.modeHints) button{
  border-radius:var(--menu-radius);min-height:44px;
}
#panel[data-section] button.modeHint:not(.active),
#panel[data-section] button.modeHint.bad:not(.active),
#panel[data-section] button.modeHint.ok:not(.active){
  background:var(--menu-card-bg);border-color:var(--menu-border);box-shadow:none;
}
#panel[data-section] button.modeHint.active{background:var(--menu-active);border-color:#d9d09b;box-shadow:none}
#panel[data-section] button.modeHint.bad:not(.active) small{color:#f2ce9d}
#panel[data-section="menu"] .pauseGrid button{
  background:var(--menu-card-bg);border:1px solid var(--menu-border);
  border-radius:var(--menu-radius);box-shadow:none;
}
#panel[data-section] .loc{border-radius:var(--menu-radius)}
/* Neutral card surfaces must override legacy per-screen rules, including inline backgrounds. */
#panel[data-section] :is(.shopBalance,.shopCompactSummary,.shopCategory,.compactGearSummary,.compactGearCard){
  background:var(--menu-card-bg)!important;
  border:1px solid var(--menu-border)!important;
  border-radius:var(--menu-radius)!important;
  box-shadow:none!important;
}
#panel[data-section] .modeHint:not(.active){
  background:var(--menu-card-bg)!important;
  border-color:var(--menu-border)!important;
}
#panel[data-section] .modeHint.active{background:var(--menu-active)!important}
/* Preserve photograph gradients, cutouts, active buttons and status colors. */
'''
def patch(source):
    assert source.count('function head(t)')==1
    assert '.gearSticky' in source and '--glass-pattern' in source
    assert 'Penguin Games: common glass menu design' not in source
    # Append after all existing menu rules, so historic per-screen overrides cannot win.
    i=source.rfind('</style>')
    assert i>=0
    return source[:i]+CSS+'\n'+source[i:]
