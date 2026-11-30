"""Use the separately authored Ros city night artwork in the original photo and animation pipeline."""
import base64, hashlib, io
from pathlib import Path
from PIL import Image

def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1, ('ros night anchor',a[:120],s.count(a))
        s=s.replace(a,b,1)
    file=Path(__file__).with_name('ros-city-night.webp')
    assert file.is_file(),'Approved 720x1280 artwork is required; no placeholder is allowed'
    raw=file.read_bytes()
    assert hashlib.sha256(raw).hexdigest()=='aba970e275447125aa8c60382233a190f2917c59d8dfdd85d9e52d77238111ea'
    with Image.open(io.BytesIO(raw)) as im:
        im.load()
        assert im.format=='WEBP' and im.size==(720,1280) and im.mode=='RGB'
    src='data:image/webp;base64,'+base64.b64encode(raw).decode()
    edit("function nightAtmosphere(w,custom){","""// Ros authored night v1: clear sky only until separately authored cloudy/rain scenes are available.
const rosCityNightArt='"""+src+"""';
function rosNightArtActive(){
 return s.loc===0&&!lightingCustom&&lightState(s.minutes).w.night>0&&weatherState().w.clear>=.55;
}
function nightFrameForLocation(i){
 return i===0&&rosNightArtActive()?rosCityNightArt:lightFrames[i].night;
}
function nightAtmosphere(w,custom){""")
    edit(" updateNightGrade(n);\n if(!n)return", " updateNightGrade(n);\n if(!custom&&rosNightArtActive())return 'none';\n if(!n)return")
    edit("const night=w.night,dark=night+.20*w.dawn+.23*w.dusk,style=$('app').style,darkness=dark.toFixed(4);","const night=w.night,dark=night+.20*w.dawn+.23*w.dusk,style=$('app').style,darkness=dark.toFixed(4);$('app').classList.toggle('rosAuthoredNight',rosNightArtActive());if(s.loc===0&&!lightingCustom)setSceneImage($('lightNight'),nightFrameForLocation(0));")
    edit("setChangedStyle(root,'visibility',n>0&&scene?'visible':'hidden');","setChangedStyle(root,'visibility',n>0&&scene&&!rosNightArtActive()?'visible':'hidden');")
    edit("key=s.loc+':'+(custom?'custom':'embedded');if(sourceKey===key", "key=s.loc+':'+(custom?'custom':'embedded')+':'+(rosNightArtActive()?'authored':'legacy');if(sourceKey===key")
    edit("lightFrames[s.loc].dawn,lightFrames[s.loc].dusk,lightFrames[s.loc].night","lightFrames[s.loc].dawn,lightFrames[s.loc].dusk,nightFrameForLocation(s.loc)")
    # Rebuild foliage/grass selection on photo changes even when location and dimensions match.
    key="const key=[s.loc,W,H,maskKey,frame].join(':');"
    assert s.count(key)==2
    s=s.replace(key,"const key=[s.loc,W,H,maskKey,frame,sourceKey].join(':');")
    idx=s.rfind('</style>');assert idx>=0
    return s[:idx]+"\n/* Ros authored night v1: no additional whole-scene tint or duplicate moon. */\n#app.rosAuthoredNight #landscapeLight::after{opacity:0!important}\n"+s[idx:]
