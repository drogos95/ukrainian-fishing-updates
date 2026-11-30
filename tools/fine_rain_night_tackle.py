"""Smaller rain streaks and subtle additional night-only tackle shading."""
from ros_night_masks import source_value

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('fine rain anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    edit('{count:44,speed:145,length:12,width:1.0,alpha:.23}',
         '{count:44,speed:145,length:8,width:.70,alpha:.23}')
    edit('{count:36,speed:250,length:22,width:1.65,alpha:.38}',
         '{count:36,speed:250,length:14,width:1.05,alpha:.38}')
    edit('{count:16,speed:385,length:36,width:2.4,alpha:.32}',
         '{count:16,speed:385,length:23,width:1.50,alpha:.32}')
    edit('ww=Math.max(1.5,p.width*d.size*ratio*3.8)',
         'ww=Math.max(1.0,p.width*d.size*ratio*3.8)')
    edit('rainDepth:rainStats,lightingSourceWeights:lightQuant',
         'rainDepth:rainStats,rainProfile:rainPlanes.map(p=>({length:p.length,width:p.width})),lightingSourceWeights:lightQuant')
    # Preserve line opacity, thickness, dash/occlusion and all float visibility.
    # Apply the same modest luminance reduction to every segment of the line.
    css="""
/* Fine rain and night tackle v1: no changes in daylight or to luminous floats. */
#app #rod,#app #tackle3dCanvas{filter:brightness(calc(1 - var(--darkness,0)*.43 - var(--night-atmosphere,0)*.08))}
#app:not(.magnetMode) :is(#tackleGuidePath,#tackleUnifiedPath,#tackleRearSpan,#thread){filter:brightness(calc(1 - var(--night-atmosphere,0)*.15))}
"""
    idx=s.rfind('</style>');assert idx>=0
    s=s[:idx]+css+s[idx:]
    assert all(source_value(s,k)[1]==v for k,v in before.items()),'Photo or night lighting assets changed'
    print('FINE_RAIN_NIGHT_TACKLE_ORIGINALS_UNCHANGED',before)
    return s
