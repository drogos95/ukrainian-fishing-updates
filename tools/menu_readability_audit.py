"""Unify menu cards and strengthen thin letter strokes; position shell notices above home title."""
import re

CSS = '''
/* Penguin Games: menu readability audit 0.40.89 */
#app,#fishUpdateCard{
  -webkit-text-stroke:.30px currentColor;
}
#app input,#app textarea,#fishUpdateCard input{
  -webkit-text-stroke:0;
}
#panel#panel :is(.tutorialOffer,.modeSetup,.modeSetup.kitV2,.kitV2Row,.kitV2Icon,.kitV2Status,.resaleCheckout,.shopBalance,.shopCompactSummary,.shopCategory,.compactGearSummary,.compactGearCard,.row,.pill,.faqItem,.questCard,.medalCollection,.medalDetail,.soundSettings,.shopComparePanel,.profileNext,.anglerHeading){
  background:rgba(20,55,42,.18)!important;
}
#panel#panel :is(.kitV2Buy,.kitV2Cancel,.tutorialOffer button:not(.primary):not(.active)){
  background:rgba(20,55,42,.18)!important;
}
#panel#panel :is(.tutorialOffer,.modeSetup,.kitV2Row,.resaleCheckout)::before{
  background-image:none!important;
}
#fishUpdateOverlay{
  align-items:flex-start!important;
  padding-top:max(12px,env(safe-area-inset-top))!important;
  box-sizing:border-box!important;
}
#fishUpdateCard{
  box-sizing:border-box!important;
  max-height:var(--fish-update-space,calc(100dvh - 24px))!important;
  overscroll-behavior:contain;
}
'''
# Discover other neutral card classes with a pre-existing dark green background.
# Never select active/disabled/status/progress elements or photos and image layers.
def extra_cards(s):
    classes=set()
    for css in re.findall(r'<style\b[^>]*>([\s\S]*?)</style\s*>',s,re.I):
        css=re.sub(r'/\*[\s\S]*?\*/','',css)
        for sel,body in re.findall(r'([^{}]+)\{([^{}]*)\}',css):
            if not re.search(r'background(?:-color)?\s*:',body): continue
            if re.search(r'url\s*\(|(?:^|;)\s*background-image\s*:',body,re.I): continue
            if not re.search(r'background(?:-color)?\s*:\s*(?:#|rgba?\(|linear-gradient\()',body,re.I): continue
            for branch in sel.split(','):
                branch=branch.strip()
                m=re.search(r'(?:^|\s|>)\.([A-Za-z][\w-]*)$',branch)
                if not m: continue
                name=m.group(1)
                if not re.search(r'(?:Card|Box|Summary|Section|Item|Row|Offer|Checkout|Detail|Heading|Settings|Balance|Notice|Thumb|Panel)$',name,re.I): continue
                if re.search(r'active|selected|disabled|locked|warn|danger|error|success|progress|meter|bar|photo|image|thumb|fishArt|water|icon|button|badge|preview',name,re.I): continue
                # Only green-dominant dark colors; retain semantic and illustration backgrounds.
                colors=[]
                for h in re.findall(r'#([0-9a-fA-F]{3,8})\b',body.split('background',1)[1].split(';',1)[0]):
                    if len(h) in (3,4): colors.append(tuple(int(c*2,16) for c in h[:3]))
                    elif len(h) in (6,8): colors.append(tuple(int(h[i:i+2],16) for i in (0,2,4)))
                for rgb in re.findall(r'rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)',body.split('background',1)[1].split(';',1)[0]):
                    colors.append(tuple(map(int,rgb)))
                if colors and all(g>=r and g>=b and max(r,g,b)<150 for r,g,b in colors): classes.add(name)
    return sorted(classes)

SCRIPT = '''
(function(){
  function positionUpdate(){
    const overlay=document.getElementById('fishUpdateOverlay');
    if(!overlay||!overlay.classList.contains('open'))return;
    const intro=document.getElementById('intro');
    const home=intro&&getComputedStyle(intro).display!=='none'&&intro.getBoundingClientRect().height>0;
    let limit=window.innerHeight-24;
    if(home){
      const title=[...intro.querySelectorAll('h1,h2,div,span')].find(e=>
        e.textContent.replace(/\\s+/g,' ').trim()==='Українська риболовля'&&e.getBoundingClientRect().height>0);
      const fallback=intro.querySelector('.homeCard');
      const boundary=(title||fallback)?.getBoundingClientRect().top;
      if(Number.isFinite(boundary)){
        const top=parseFloat(getComputedStyle(overlay).paddingTop)||12;
        limit=Math.max(72,Math.floor(boundary-top-12));
      }
    }
    overlay.style.setProperty('--fish-update-space',limit+'px');
    const card=document.getElementById('fishUpdateCard');
    if(card&&card.scrollHeight>card.clientHeight)card.scrollTop=0;
  }
  let watched=null;
  const observer=new MutationObserver(()=>{requestAnimationFrame(positionUpdate)});
  function watch(){
    const overlay=document.getElementById('fishUpdateOverlay');
    if(overlay===watched)return;
    observer.disconnect();watched=overlay;
    if(overlay){observer.observe(overlay,{attributes:true,attributeFilter:['class'],childList:true,subtree:true});requestAnimationFrame(positionUpdate)}
  }
  const start=()=>{watch();new MutationObserver(watch).observe(document.body,{childList:true});window.addEventListener('resize',positionUpdate,{passive:true})};
  if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start,{once:true});else start();
  window.fishPositionUpdate=positionUpdate;
})();
'''
def patch(s):
    assert 'Penguin Games: clear shell updater' in s
    assert 'class="tutorialOffer"' in s or 'class=\\"tutorialOffer\\"' in s
    assert 'Penguin Games: menu readability audit' not in s
    classes=extra_cards(s)
    extra=''
    if classes:
        extra='#panel#panel :is('+','.join('.'+n for n in classes)+'):not(.active):not(.selected):not(.primary):not([aria-selected="true"]){background:rgba(20,55,42,.18)!important;}\n'
    i=s.rfind('</style>');assert i>=0
    s=s[:i]+CSS+extra+'\n'+s[i:]
    i=s.rfind('</body>');assert i>=0
    print('Neutral menu card classes audited:',classes)
    return s[:i]+'<script id="menuReadabilityAudit">'+SCRIPT+'</script>\n'+s[i:]
