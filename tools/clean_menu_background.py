"""Hide fishing HUD in every overlay and on the home screen, preserving the landscape."""
CSS = '''
/* Menus are translucent; the fishing interface must not show through them. */
#app.menuOpen > :is(#top,#bottom,#fight,#bitePrompt,#tutorialStrip,#waterTools,#liveSonar,#sonarCursor,#calHelp),
#app.homeLandscape > :is(#top,#bottom,#fight,#bitePrompt,#tutorialStrip,#waterTools,#liveSonar,#sonarCursor,#calHelp){
  display:none!important;
}
'''
def patch(source):
    anchor='#app.menuOpen #scene *,#app.menuOpen #scene{animation-play-state:paused!important;transition:none!important}'
    assert source.count(anchor)==1
    for id in ('top','bottom','fight','bitePrompt','tutorialStrip','waterTools','liveSonar','sonarCursor','calHelp'):
        assert ('id="'+id+'"') in source, id
    return source.replace(anchor,anchor+'\n'+CSS,1)
