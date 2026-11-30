"""Explicit moonlight channel grading, not a hue rotation of a desaturated photograph."""
def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1, ('blue night anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    a=s.index('function nightAtmosphere(w,custom){')
    b=s.index('function moonlightVisibility(',a)
    s=s[:a]+"""// Blue night grade v4: interpolate a luminance-based blue palette in sRGB.
const nightMatrixIdentity=[1,0,0,0,0, 0,1,0,0,0, 0,0,1,0,0, 0,0,0,1,0];
const nightMatrixBlue=[.17,.25,.05,0,.003, .23,.51,.08,0,.009, .29,.73,.17,0,.018, 0,0,0,1,0];
let nightGradeLast=-1;
function updateNightGrade(n){
 if(n===nightGradeLast)return;
 nightGradeLast=n;
 $('nightGradeMatrix').setAttribute('values',nightMatrixIdentity.map((v,i)=>(v+(nightMatrixBlue[i]-v)*n).toFixed(5)).join(' '));
}
function nightAtmosphere(w,custom){
 const n=w.night,d=w.dawn,e=w.dusk;
 updateNightGrade(n);
 if(!n)return custom?'brightness('+(1-d*.13-e*.15)+') contrast(1) saturate('+(1+e*.12)+') sepia('+(e*.43+d*.10)+') hue-rotate(0deg)':'none';
 const base=custom?'brightness('+(1-n*.48-d*.13-e*.15)+') contrast('+(1+n*.04)+')':'brightness('+(1+n*.24)+') contrast('+(1+n*.02)+')';
 return base+' url(#nightColorGrade)';
}
"""+s[b:]
    edit('<svg id="moonlightScene" aria-hidden="true" preserveAspectRatio="xMidYMid slice"></svg>', '<svg id="nightGradeDefs" width="0" height="0" aria-hidden="true" style="position:absolute;pointer-events:none"><defs><filter id="nightColorGrade" x="0%" y="0%" width="100%" height="100%" color-interpolation-filters="sRGB"><feColorMatrix id="nightGradeMatrix" type="matrix" values="1 0 0 0 0 0 1 0 0 0 0 0 1 0 0 0 0 0 1 0"/></filter></defs></svg><svg id="moonlightScene" aria-hidden="true" preserveAspectRatio="xMidYMid slice"></svg>')
    edit("setChangedStyle($('weatherFog'),'opacity',w.fog*(.84-night*.53));return label", """setChangedStyle($('weatherFog'),'opacity',w.fog*(.84-night*.53));$('app').classList.toggle('blueNightWeather',night>.02);return label""")
    idx=s.rfind('</style>');assert idx>=0
    css="""
/* Blue night grade v4: keep cloud cover navy rather than a flat grey veil. */
#app.blueNightWeather #weatherCloud{background:linear-gradient(180deg,rgba(3,12,30,.70),rgba(8,22,42,.38) 36%,rgba(5,20,38,.17) 75%,rgba(2,13,27,.12))!important}
#app.blueNightWeather #weatherFog{background:linear-gradient(180deg,transparent 14%,rgba(77,107,139,.20) 39%,rgba(40,71,103,.25) 67%,rgba(13,35,58,.06))!important}
#moonlightScene [data-moon-reflection]{mix-blend-mode:screen}
"""
    return s[:idx]+css+s[idx:]
