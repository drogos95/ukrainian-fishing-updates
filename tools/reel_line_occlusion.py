"""Occlude only the reel-to-first-guide span behind the opaque 3D tackle canvas."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1, ('Reel occlusion anchor',old[:120],s.count(old))
        s=s.replace(old,new,1)
    edit("let engine=null,guideLayer=null,guidePath=null,unifiedPath=null,unifiedTip=null,failed=false",
         "let engine=null,guideLayer=null,guidePath=null,unifiedPath=null,unifiedTip=null,rearLayer=null,rearSpan=null,failed=false")
    edit("guideLayer?.remove();guideLayer=guidePath=unifiedPath=null",
         "guideLayer?.remove();rearLayer?.remove();guideLayer=guidePath=unifiedPath=rearLayer=rearSpan=null")
    edit("guideLayer.append(guidePath);", """// Reel line occlusion v13: the first chord is physically below the 3D canvas.
    rearLayer=document.createElementNS(ns,'svg');rearLayer.id='tackleRearLayer';rearLayer.setAttribute('aria-hidden','true');
    rearSpan=document.createElementNS(ns,'path');rearSpan.id='tackleRearSpan';rearSpan.setAttribute('fill','none');
    rearLayer.append(guidePath,rearSpan);
    $('scene').insertBefore(rearLayer,$('line'));""")
    edit("if(pilot){if(guideLayer.previousElementSibling!==engine.V)scene.insertBefore(guideLayer,water);}",
         "if(pilot){if(guideLayer.previousElementSibling!==engine.V)scene.insertBefore(guideLayer,water);if(rearLayer.nextElementSibling!==engine.V)scene.insertBefore(rearLayer,engine.V);}")
    edit("else if(guideLayer.nextElementSibling!==engine.V)scene.insertBefore(guideLayer,engine.V);",
         "else{if(guideLayer.nextElementSibling!==engine.V)scene.insertBefore(guideLayer,engine.V);if(rearLayer.nextElementSibling!==guideLayer)scene.insertBefore(rearLayer,guideLayer);}")
    edit("setChangedAttr(guideLayer,'viewBox',`0 0 ${g.W} ${g.H}`);",
         "setChangedAttr(guideLayer,'viewBox',`0 0 ${g.W} ${g.H}`);setChangedAttr(rearLayer,'viewBox',`0 0 ${g.W} ${g.H}`);")
    edit("setChangedAttr(unifiedPath,'d',smooth+' '+head[3]);",
         """setChangedAttr(unifiedPath,'d',smooth+' '+head[3]);
  // The first two cubic segments are a straight chord in v1 mobile feedback.
  // Keep the full continuous geometry for the foreground path but start its
  // visible dash at the first guide; render the omitted chord under the canvas.
  const a=lastRoute.points[0].map(n=>+n.toFixed(3)),b=lastRoute.points[1].map(n=>+n.toFixed(3));
  const chord=Math.hypot(b[0]-a[0],b[1]-a[1]);
  if(!Number.isFinite(chord)){clearUnified();return false}
  setChangedAttr(rearSpan,'d','M'+a.join(' ')+' L'+b.join(' '));
  setChangedAttr(unifiedPath,'stroke-dasharray','100000 '+chord);
  setChangedAttr(unifiedPath,'stroke-dashoffset',String(-chord));""")
    edit("#tackleGuideLayer{position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:1}",
         "#tackleGuideLayer,#tackleRearLayer{position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:1}")
    edit("#tackleGuidePath,#tackleUnifiedPath,#app:not(.magnetMode) #thread{",
         "#tackleGuidePath,#tackleUnifiedPath,#tackleRearSpan,#app:not(.magnetMode) #thread{")
    css="""
#tackleRearSpan{visibility:hidden}
#app.tackleUnifiedActive #tackleRearSpan{visibility:visible}
#app:not(.tackle3dActive) #tackleRearLayer,#app.magnetMode #tackleRearLayer,#app.homeLandscape #tackleRearLayer,#app:has(#intro:not([style*="display: none"])) #tackleRearLayer{visibility:hidden!important}
#app:not(.tackle3dActive) #tackleRearSpan,#app.magnetMode #tackleRearSpan,#app.homeLandscape #tackleRearSpan,#app:has(#intro:not([style*="display: none"])) #tackleRearSpan{visibility:hidden!important}
"""
    i=s.rfind('</style>');assert i>=0
    return s[:i]+css+s[i:]
