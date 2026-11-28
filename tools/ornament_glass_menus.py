"""Use a single lightweight translucent ornament layer on all menus."""
CSS = r'''/* Penguin Games: one continuous ornament across all game menus. */
#panel, #intro .homeCard, #gameConfirm :is(.confirmCard,.confirmBox,.confirmPanel), #gameConfirm > div:has(.confirmActions){
  --unified-ornament:url("data:image/svg+xml,%3Csvg%20xmlns%3D%22http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%22%20width%3D%2228%22%20height%3D%2228%22%20viewBox%3D%220%200%2028%2028%22%3E%3Cg%20fill%3D%22none%22%20stroke%3D%22%23c5c6a0%22%20stroke-opacity%3D%22.23%22%20stroke-width%3D%22.65%22%3E%3Cpath%20d%3D%22M0%2014%2014%200%2028%2014%2014%2028Z%20M0%200%2028%2028%20M28%200%200%2028%22%2F%3E%3Cpath%20d%3D%22M14%209%2019%2014%2014%2019%209%2014Z%22%2F%3E%3C%2Fg%3E%3Ccircle%20cx%3D%2214%22%20cy%3D%2214%22%20r%3D%22.8%22%20fill%3D%22%23d0c8a1%22%20fill-opacity%3D%22.32%22%2F%3E%3C%2Fsvg%3E");
  background-color:transparent!important;
  background-image:var(--unified-ornament),radial-gradient(ellipse at 50% 0%,#93b77215,transparent 54%),linear-gradient(145deg,rgba(18,47,35,.50),rgba(8,29,21,.58))!important;
  background-size:28px 28px,100% 100%,100% 100%!important;
  background-repeat:repeat,no-repeat,no-repeat!important;
  background-position:0 0,center,center!important;
  background-attachment:local,scroll,scroll!important;
  border-color:rgba(200,184,125,.67)!important;
  box-shadow:inset 0 0 0 2px #c3b57920,0 4px 12px #0005!important;
  backdrop-filter:none!important;-webkit-backdrop-filter:none!important;
}
#panel::before,#intro .homeCard::before,#panel[data-section] .head::before{
  background-image:none!important;
}
#panel{--menu-card-bg:rgba(20,55,42,.18);--menu-border:rgba(200,184,125,.38)}
#panel[data-section] :is(.shopBalance,.shopCompactSummary,.shopCategory,.compactGearSummary,.compactGearCard,.row,.pill,.faqItem,.questCard,.medalCollection,.medalDetail,.modeSetup,.soundSettings,.shopComparePanel,.profileNext,.anglerHeading){
  background:var(--menu-card-bg)!important;
}
#panel[data-section] :is(.shopGroups,.modeHints,.journalTabs,.catalogTabs,.tabs) button:not(.active):not(.primary):not([aria-selected="true"]),
#panel[data-section="menu"] .pauseGrid button:not(.primary):not(.active){
  background:var(--menu-card-bg)!important;
}
#panel[data-section] .head,#panel[data-section="gear"] .gearSticky{
  background:transparent!important;
}
'''
def patch(source):
    assert 'Penguin Games: common glass menu design' in source
    assert 'Penguin Games: one continuous ornament' not in source
    assert '#intro .homeCard' in source and '#panel' in source
    i=source.rfind('</style>')
    assert i>=0
    return source[:i]+CSS+'\n'+source[i:]
