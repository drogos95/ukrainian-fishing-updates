"""Single visible fishing-line path for the starter float; preserve approved water curve."""
def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,(old[:120],s.count(old))
        s=s.replace(old,new,1)
    edit("let engine=null,guideLayer=null,guidePath=null,failed=false", "let engine=null,guideLayer=null,guidePath=null,unifiedPath=null,unifiedTip=null,failed=false")
    edit("function clearGuide(){guideLayer?.remove();guideLayer=guidePath=null}", """function clearUnified(){
  $('app').classList.remove('tackleUnifiedActive');unifiedTip=null;
 }
 function clearGuide(){clearUnified();guideLayer?.remove();guideLayer=guidePath=unifiedPath=null}""")
    edit("guideLayer.append(guidePath);", """guideLayer.append(guidePath);
    unifiedPath=document.createElementNS(ns,'path');unifiedPath.id='tackleUnifiedPath';unifiedPath.setAttribute('fill','none');guideLayer.append(unifiedPath);""")
    edit("if(failed||magnetMode||!g.W||!g.H)return null;", "if(failed||magnetMode||!g.W||!g.H){clearUnified();return null;}")
    edit("if(pilot)next={...next,points:next.interiorPoints};", """if(pilot)next={...next,points:next.interiorPoints};
   if(!pilot||unifiedTip&&Math.hypot(next.tip[0]-unifiedTip[0],next.tip[1]-unifiedTip[1])>.02)clearUnified();""")
    edit("Math.sin(performance.now()/460)):next.d);", "Math.sin((starterLineMotion.last??performance.now())/460)):next.d);")
    edit(" function wind(dt,rate){if(engine&&!failed)engine.advance(dt,rate)}", r""" // Unified line render v5: draw once from one frame snapshot and one tension.
 function syncLine(now,waterD){
  if(!naturalGuideActive()||!lastRoute||!guidePath||!unifiedPath||failed||!Number.isFinite(now)){clearUnified();return false}
  const head=waterD.match(/^\s*M\s*([-+\d.eE]+)[ ,]+([-+\d.eE]+)\s*(C\s.*)$/);
  if(!head||!Number.isFinite(+head[1])||!Number.isFinite(+head[2])||Math.hypot(+head[1]-lastRoute.tip[0],+head[2]-lastRoute.tip[1])>.02){clearUnified();return false}
  const guideD=naturalGuidePath(lastRoute,starterLineMotion.slack,Math.sin(now/460));
  setChangedAttr(guidePath,'d',guideD);
  setChangedAttr(unifiedPath,'d',guideD+' '+head[3]);
  unifiedTip=lastRoute.tip.slice();
  $('app').classList.add('tackleUnifiedActive');
  return true;
 }
 function wind(dt,rate){if(engine&&!failed)engine.advance(dt,rate)}""")
    edit("return {route,wind,debug,testBackend};", "return {route,wind,debug,testBackend,syncLine,clearUnified};")
    edit("if(!active||typeof d!=='string'||!Number.isFinite(now)){m.cast=null;m.last=null;setChangedAttr(el,key,d);return}", "if(!active||typeof d!=='string'||!Number.isFinite(now)){m.cast=null;m.last=null;Tackle3D.clearUnified();setChangedAttr(el,key,d);return}")
    edit("setChangedAttr(el,key,starterLineCurve(d,m.slack,Math.sin(now/460)));", """const waterD=starterLineCurve(d,m.slack,Math.sin(now/460));
 setChangedAttr(el,key,waterD);
 Tackle3D.syncLine(now,waterD);""")
    edit("#tackleGuidePath,#app:not(.magnetMode) #thread{", "#tackleGuidePath,#tackleUnifiedPath,#app:not(.magnetMode) #thread{")
    css="""
#tackleUnifiedPath{visibility:hidden}
#app.tackleUnifiedActive #tackleUnifiedPath{visibility:visible}
#app.tackleUnifiedActive #tackleGuidePath,#app.tackleUnifiedActive #thread{visibility:hidden!important}
#app.homeLandscape #tackleUnifiedPath,#app.magnetMode #tackleUnifiedPath{visibility:hidden!important}
#app:has(#intro:not([style*="display: none"])) #tackleUnifiedPath{visibility:hidden!important}
"""
    i=s.rfind('</style>')
    assert i>=0
    return s[:i]+css+s[i:]
