"""Make the shell-injected Android update UI match the signed game's glass theme."""
CSS = '''
/* Penguin Games: clear shell updater, including styles injected after page load. */
#fishUpdateOverlay{
  --clear-update-dialog:1;
  background:transparent!important;
  backdrop-filter:none!important;-webkit-backdrop-filter:none!important;
}
#fishUpdateCard{
  --menu-card-bg:rgba(20,55,42,.18);
  background-color:transparent!important;
  background-image:linear-gradient(145deg,rgba(20,55,42,.18),rgba(20,55,42,.18))!important;
  background-size:100% 100%!important;
  background-repeat:no-repeat!important;
  background-position:center!important;
  background-attachment:scroll!important;
  backdrop-filter:none!important;-webkit-backdrop-filter:none!important;
  border-color:rgba(200,184,125,.67)!important;
  box-shadow:inset 0 0 0 2px #c3b57920,0 4px 12px #0005!important;
}
#fishUpdateOverlay::before,#fishUpdateOverlay::after,#fishUpdateCard::before,#fishUpdateCard::after{
  content:none!important;background:none!important;box-shadow:none!important;
}
#fishUpdateCard button:not(.primary),#fishUpdateCard input{
  background:var(--menu-card-bg)!important;
  border-color:rgba(200,184,125,.38)!important;
  box-shadow:none!important;
}
#intro .homeCard :is(#androidShellMenu,#pwaUpdateBtn):not(.primary):not(.active){
  background:rgba(20,55,42,.18)!important;
}
'''
def patch(s):
    assert 'Penguin Games: uniform clear glass' in s
    assert 'Penguin Games: clear shell updater' not in s
    i=s.rfind('</style>')
    assert i>=0
    return s[:i]+CSS+'\n'+s[i:]
