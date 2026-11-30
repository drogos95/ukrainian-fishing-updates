"""Targeted visual feedback from BETA r116; preserve the other eleven locations."""
import json

def patch(s):
    def edit(a,b,n=1):
        nonlocal s
        assert s.count(a)==n,('local water tuning anchor',a[:100],s.count(a))
        s=s.replace(a,b)
    # No changes to shared photo assets, casting polygons or weather.
    edit("function riverFlow(x,y,time,parent,strength){", """// Location-specific visual tuning r117 (only owner-requested spots).
function localWaterAmplitude(){
 return ({1:1.65,9:1.48,10:1.42,11:.36,12:.82,13:.46,15:.58,4:.67})[s.loc]??1;
}
function localWaterSpeed(){
 return ({1:1.35,9:1.25,10:1.20,11:.67,12:.94,13:.68,15:1.12,4:.88})[s.loc]??1;
}
function riverFlow(x,y,time,parent,strength){""")
    edit('const speed=(parent===3?23:parent===2?18:parent===1?10:parent===4?19:15)*ratio*depth;',
         'const speed=(parent===3?23:parent===2?18:parent===1?10:parent===4?19:15)*ratio*depth*localWaterSpeed();',2)
    edit('const amp=(parent===3?2.5:parent===2?2.9:parent===1?1.85:parent===4?5.2:2.25)*ratio*depth*Math.min(1.35,Math.max(.8,strength));',
         'const amp=(parent===3?2.5:parent===2?2.9:parent===1?1.85:parent===4?5.2:2.25)*ratio*depth*Math.min(1.35,Math.max(.8,strength))*localWaterAmplitude();',2)
    # Traveling light ripples rather than broad sideways photo motion.
    edit('const vx=ratio*(parent===0?(j===0?18:11):(j===0?9:5)),vy=0;',
         'const vx=ratio*(({1:[23,14],9:[21,12],10:[19,11],11:[10,6],15:[24,15]})[s.loc]?.[j]??(parent===0?(j===0?18:11):(j===0?9:5))),vy=0;')
    edit('if(parent!==0&&parent!==1)return;',
         'if(parent!==0&&parent!==1&&s.loc!==11&&s.loc!==15)return;')
    edit('const river=parent===0,boost=s.loc===8||s.loc===10?1: s.loc===1?.90:.77;',
         'const river=parent===0,boost=({1:1.65,9:1.55,10:1.48,11:.78,15:.90})[s.loc]??(s.loc===8?1:.77);')
    edit('ctx.globalAlpha=boost*weatherStrength*(j===0?.72:.43);',
         'ctx.globalAlpha=Math.min(1,boost*weatherStrength*(j===0?.72:.43));')
    # Protect the pale separate rock and the larger foreground stone edge at Prut.
    anchor='const reviewedWaterAnimationMasks='
    start=s.index(anchor)+len(anchor)
    masks,n=json.JSONDecoder().raw_decode(s[start:])
    old={k:json.dumps(v,sort_keys=True) for k,v in masks.items()}
    masks['3']['exclude'].extend([
      [[.445,.665],[.475,.652],[.515,.652],[.55,.666],[.552,.682],[.526,.696],[.481,.697],[.45,.685]],
      [[.285,.712],[.325,.708],[.36,.721],[.415,.746],[.463,.774],[.505,.812],[.544,.85],[.58,.896],[.615,.948],[.615,1],[0,1],[0,.712]]
    ])
    assert all(json.dumps(v,sort_keys=True)==old[k] for k,v in masks.items() if k!='3')
    s=s[:start]+json.dumps(masks,separators=(',',':'))+s[start+n:]
    # Stone colors can also be mistaken for straw by the foreground detector.
    edit('if(s.loc===18&&photoLocation(18)?.src===embeddedPhotoPack.l18?.src){grassKey="";grassPixels=0;grassBands=[];grassLayer=null;grassFailed=false;return;}',
         'if((s.loc===18||s.loc===3)&&photoLocation(s.loc)?.src===embeddedPhotoPack["l"+s.loc]?.src){grassKey="";grassPixels=0;grassBands=[];grassLayer=null;grassFailed=false;return;}')
    # Avoid a wide dry halo around the lily exclusions, while keeping a safety
    # margin larger than the now very small local refraction displacement.
    edit('const retreat=Math.max(2,10*ratio),feather=Math.max(3,9*ratio);',
         'const retreat=Math.max(2,(s.loc===11?5:10)*ratio),feather=Math.max(3,(s.loc===11?5:9)*ratio);')
    print('LOCAL_WATER_TUNING', [1,9,10,11,12,13,3,15,4])
    return s
