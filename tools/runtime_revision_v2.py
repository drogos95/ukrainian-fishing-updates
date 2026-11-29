"""Runtime revision v2: retain identical geometry, line dynamics and embedded artwork."""
import json
from full_revision import inventory

def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1,(old[:120],s.count(old))
        s=s.replace(old,new,1)
    edit("function motionMatrices(){let r=motionRig,", """// Runtime revision v2: reuse the matrices for the exact rendered rotor pose.
let motionCache=null,motionBuilds=0,motionHits=0,guideProjectionCache=null,guideProjectionBuilds=0,guideProjectionHits=0;
function cachedMotionMatrices(){
 const cached=motionCache;
 if(cached&&cached.mesh===meshKey&&cached.theta===theta){motionHits++;return cached.value}
 const value=motionMatrices();motionCache={mesh:meshKey,theta,value};motionBuilds++;return value;
}
function motionMatrices(){let r=motionRig,""")
    edit("let mats=motionMatrices(),vp=currentVP,eye=currentEye;","let mats=cachedMotionMatrices(),vp=currentVP,eye=currentEye;")
    edit("try{return motionMatrices()}finally{theta=a}","try{return cachedMotionMatrices()}finally{theta=a}")
    edit("const projectLine=p=>{let q=point(p);return [q[0]+shift(q[1],f),q[1]+offsetY]};const points=[p0,...guidePoints].map(projectLine),interiorPoints=[p0,...guideInteriorPoints].map(projectLine);", """const warpLine=q=>[q[0]+shift(q[1],f),q[1]+offsetY],projectLine=p=>warpLine(point(p));
 // Static world projection changes only with gear or camera; flex is applied every time.
 if(!guideProjectionCache||guideProjectionCache.mesh!==meshKey||guideProjectionCache.view!==viewKey){
  const probes=guideApertures.map(g=>{
   const probe=Math.max(.001,g.contact),projectLocal=p=>point(rodWorld(p));
   return {center:projectLocal(g.center),blank:projectLocal(g.blank),
    down:projectLocal(add(g.center,mul(g.down,probe))),side:projectLocal(add(g.center,mul(g.side,probe))),
    blankD:projectLocal(add(g.blank,mul(g.down,g.blankRadius))),blankS:projectLocal(add(g.blank,mul(g.side,g.blankRadius)))};
  });
  guideProjectionCache={mesh:meshKey,view:viewKey,points:guidePoints.map(point),interiors:guideInteriorPoints.map(point),probes};guideProjectionBuilds++;
 }else guideProjectionHits++;
 const roller=projectLine(p0),points=[roller,...guideProjectionCache.points.map(warpLine)],interiorPoints=[roller,...guideProjectionCache.interiors.map(warpLine)];""")
    edit("const center2=projectLine(rodWorld(g.center)),blank2=projectLine(rodWorld(g.blank));\n  const probe=Math.max(.001,g.contact),pd=projectLine(rodWorld(add(g.center,mul(g.down,probe)))),ps=projectLine(rodWorld(add(g.center,mul(g.side,probe))));", """const cached=guideProjectionCache.probes[i],center2=warpLine(cached.center),blank2=warpLine(cached.blank);
  const pd=warpLine(cached.down),ps=warpLine(cached.side);""")
    edit("const blankD=projectLine(rodWorld(add(g.blank,mul(g.down,g.blankRadius)))),blankS=projectLine(rodWorld(add(g.blank,mul(g.side,g.blankRadius))));","const blankD=warpLine(cached.blankD),blankS=warpLine(cached.blankS);")
    # Keep one copy of uniform matrices per motion group for the entire raster.
    edit("for(let b of batches){let m=new Float32Array(mats[b.motion]||ID4);","const uniformMats=new Map();for(let b of batches){let m=uniformMats.get(b.motion);if(!m){m=new Float32Array(mats[b.motion]||ID4);uniformMats.set(b.motion,m)}")
    edit("if(engine.debug().lost){disable();return null}","if(engine.isLost()){disable();return null}")
    edit("return {V,setGear,advance,sample,hide,show,dispose,debug};","return {V,setGear,advance,sample,hide,show,dispose,debug,isLost:()=>lost};")
    edit("guideAudit,lost}}","guideAudit,lost,runtimeRevision:{motionBuilds,motionHits,guideProjectionBuilds,guideProjectionHits}}}")
    # The same curve is generated twice on some frames; exact-input cache only.
    edit("function naturalGuidePath(next,slack,wave){","""let naturalGuideMemo=null;
function naturalGuidePath(next,slack,wave){
 const cached=naturalGuideMemo;
 if(cached&&cached.points===next.points&&cached.slack===slack&&cached.wave===wave)return cached.d;
 const d=computeNaturalGuidePath(next,slack,wave);
 naturalGuideMemo={points:next.points,slack,wave,d};return d;
}
function computeNaturalGuidePath(next,slack,wave){""")
    return s

def audit(before,after,path):
    a,pa,ia=inventory(before);b,pb,ib=inventory(after)
    assert a==b,'Embedded media changed'
    assert pa.ids==pb.ids,'Static DOM IDs changed'
    assert not ib['duplicate_static_ids']
    assert ia['script_blocks']==ib['script_blocks'] and ia['style_blocks']==ib['style_blocks']
    report={'before':ia,'after':ib,'assets_exactly_preserved':True,'static_ids_preserved':True,'changes':['one matrix set per exact gear and rotor pose','static guide projections reused with live flex','one uniform matrix per motion group per raster','no diagnostic object allocation for context-loss checks','exact-input guide path memoization'],'limitations':['No artwork compression or FPS cap changes','Performance requires comparative browser and physical phone measurements']}
    path.write_text(json.dumps(report,indent=2,ensure_ascii=False))
    print('RUNTIME_REVISION_AUDIT',json.dumps(report,ensure_ascii=False))
