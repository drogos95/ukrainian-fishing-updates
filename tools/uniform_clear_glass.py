"""Match all outer menu surfaces to the existing lightest neutral card opacity."""
CSS = '''
/* Penguin Games: uniform clear glass 18 percent, no extra scrim. */
#intro,#gameConfirm{
  background:transparent!important;
  backdrop-filter:none!important;-webkit-backdrop-filter:none!important;
}
#intro::before,#intro::after,#gameConfirm::before,#gameConfirm::after{
  background:none!important;box-shadow:none!important;
  backdrop-filter:none!important;-webkit-backdrop-filter:none!important;
}
#panel,#intro .homeCard,#gameConfirm :is(.confirmCard,.confirmBox,.confirmPanel),#gameConfirm > div:has(.confirmActions){
  --clear-menu-surface:linear-gradient(145deg,rgba(20,55,42,.18),rgba(20,55,42,.18));
  --menu-card-bg:rgba(20,55,42,.18);
  background-color:transparent!important;
  background-image:var(--clear-menu-surface)!important;
  background-size:100% 100%!important;
  background-repeat:no-repeat!important;
  background-position:center!important;
  background-attachment:scroll!important;
  backdrop-filter:none!important;-webkit-backdrop-filter:none!important;
}
#intro .homeCard #homegrid [data-home]:not(.primary):not(.active){
  background:var(--menu-card-bg)!important;
}
#panel::before,#intro .homeCard::before,#panel[data-section] .head::before{
  background-image:none!important;
}
'''
def patch(s):
    assert 'Penguin Games: clean glass menus, no grid.' in s
    assert '--menu-card-bg:rgba(20,55,42,.18)' in s
    assert 'Penguin Games: uniform clear glass' not in s
    i=s.rfind('</style>')
    assert i>=0
    return s[:i]+CSS+'\n'+s[i:]
