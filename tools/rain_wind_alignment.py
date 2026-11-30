"""Gentle, time-integrated rain drift and velocity-aligned drop sprites."""
from ros_night_masks import source_value

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('rain wind anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    edit('function rainDraw(dt,w){',"""// Rain wind alignment v1: integrate bounded wind instead of multiplying
// elapsed animation time by the instantaneous wind. The derivative of the
// old formula grew with session length and caused exaggerated sideways motion.
function rainWindMotion(time,loc){
 const mean=.045+.025*weatherHash(loc*19+11),amp=.012,omega=.55;
 const slope=mean+amp*Math.sin(time*omega);
 const drift=mean*time+amp*(1-Math.cos(time*omega))/omega;
 return {slope,drift,angle:-Math.atan(slope)};
}
function rainDraw(dt,w){""")
    edit('const wind=.07+.12*weatherHash(s.loc*19+11)+.035*Math.sin(t*.55);',
         'const wind=rainWindMotion(t,s.loc);')
    edit('t*speed*wind)%spanX','speed*wind.drift)%spanX')
    edit('rc.rotate(-wind);','rc.rotate(wind.angle);')
    edit('rainStats={level:rainLevel,counts,rings};',
         'rainStats={level:rainLevel,counts,rings,windSlope:wind.slope,dropAngle:wind.angle};')
    edit('rainSnapshot:()=>','rainWindSample:rainWindMotion,rainSnapshot:()=>')
    assert all(source_value(s,k)[1]==v for k,v in before.items()),'Photo or night lighting assets changed'
    print('RAIN_WIND_ORIGINALS_UNCHANGED',before)
    return s
