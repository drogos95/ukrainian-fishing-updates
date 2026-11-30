"""Rain-only ambient grade, masked to the landscape, not the sky."""
from ros_night_masks import source_value

def patch(s):
    before={k:source_value(s,k)[1] for k in ('embeddedPhotoPack','waterVisualMasks','lightFrames','rosNightLightingMaps','reviewedWaterAnimationMasks','photoSkyMattes')}
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1,('rain grade anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    edit('<canvas id="natureFx"', '<canvas id="rainLandscapeGrade" aria-hidden="true" style="position:absolute;inset:0;width:100%;height:100%;pointer-events:none;z-index:0;opacity:0;transition:opacity 2.4s ease-in-out"></canvas><canvas id="natureFx"')
    edit('function applyWeather(){',"""function rainLandscapeShade(rain,night){
 const q=Math.max(0,Math.min(1,rain||0)),n=Math.max(0,Math.min(1,night||0));
 return .48*q*q*(3-2*q)*(1-.72*n);
}
function applyWeather(){""")
    edit("setChangedStyle($('weatherCloud'),'opacity',w.rain*.90);",
         "setChangedStyle($('rainLandscapeGrade'),'opacity',rainLandscapeShade(w.rain,night).toFixed(4));setChangedStyle($('weatherCloud'),'opacity',w.rain*.90);")
    # Bake the inverse of the existing reviewed sky mask once per layout.
    # The sky/cloud, rain streaks, fog and UI render after the new layer.
    # No extra image decoding, per-frame canvas work or pixel readback.
    edit('function natureLayout(){',"""const rainGradeCanvas=$('rainLandscapeGrade'),rainGradeCtx=rainGradeCanvas.getContext('2d');
function rainLandscapeMask(){
 const a=skyMask.width,b=skyMask.height;
 rainGradeCtx.clearRect(0,0,a,b);
 rainGradeCtx.fillStyle='#252e36';rainGradeCtx.fillRect(0,0,a,b);
 rainGradeCtx.globalCompositeOperation='destination-out';
 rainGradeCtx.drawImage(skyMask,0,0);
 rainGradeCtx.globalCompositeOperation='source-over';
}
function rainLandscapeAudit(){
 const a=skyMask.width,b=skyMask.height,shade=rainGradeCtx.getImageData(0,0,a,b).data,sky=skyCtx.getImageData(0,0,a,b).data;
 let land=0,skyLeak=0,mismatch=0;
 for(let i=3;i<sky.length;i+=4){
  if(!sky[i]&&shade[i]===255)land++;
  if(sky[i]===255&&shade[i])skyLeak++;
  if(Math.abs(shade[i]+sky[i]-255)>1)mismatch++;
 }
 return {land,skyLeak,mismatch};
}
function natureLayout(){""")
    edit(' natureCanvas.width=skyMask.width=a;natureCanvas.height=skyMask.height=b;',
         ' natureCanvas.width=skyMask.width=a;natureCanvas.height=skyMask.height=b;\n rainGradeCanvas.width=a;rainGradeCanvas.height=b;')
    edit(' skyCtx.putImageData(out,0,0);',' skyCtx.putImageData(out,0,0);rainLandscapeMask();')
    edit('wetSurfaceAudit:wetSurfaceAudit,','rainLandscapeAudit:rainLandscapeAudit,wetSurfaceAudit:wetSurfaceAudit,')
    assert all(source_value(s,k)[1]==v for k,v in before.items())
    print('RAIN_LANDSCAPE_GRADE_ASSETS_UNCHANGED',before)
    return s
