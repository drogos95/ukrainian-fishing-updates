"""Distance-dependent atmospheric extinction for ordinary and luminous floats."""
def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('fog float anchor',a[:120],s.count(a))
        s=s.replace(a,b,1)
    edit('function updateFloatRig(now){',"""function floatFogTransmission(fog,distance){
 const q=Math.max(0,Math.min(1,Number(fog)||0)),d=Math.max(0,Math.min(1,((Number(distance)||0)-2)/30));
 // At full fog a near float retains about 56% visibility and a distant
 // float about 12%. Luminous floats also lose contrast through the mist.
 return Math.exp(-q*q*(.58+1.54*d));
}
function updateFloatRig(now){""")
    edit(' const pose=floatWaterPose(fi,pos[0],pos[1],now,phase,hold),fx=pos[0]*W,wy=pos[1]*H;',
         """ const pose=floatWaterPose(fi,pos[0],pos[1],now,phase,hold),fx=pos[0]*W,wy=pos[1]*H;
 const fogTransmission=floatFogTransmission(weatherState().w.fog,pose.distance).toFixed(3);
 if(f.style.getPropertyValue('--float-fog')!==fogTransmission)f.style.setProperty('--float-fog',fogTransmission);""")
    # Multiply, rather than replace, the approved night visibility.
    # A CSS opacity transition also smooths the laboratory weather slider.
    css="""
/* Atmospheric visibility applies only to float fishing. */
#app:not(.spinMode):not(.feederMode) #floatRig{opacity:calc((1 - var(--darkness,0)*.66)*var(--float-fog,1));transition:opacity .38s linear}
#app:not(.spinMode):not(.feederMode) #floatRig.luminous{opacity:var(--float-fog,1)}
"""
    idx=s.rfind('</style>');assert idx>=0
    return s[:idx]+css+s[idx:]
