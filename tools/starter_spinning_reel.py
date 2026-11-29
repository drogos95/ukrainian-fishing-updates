"""Replace reel slot zero in place; preserve economics, save IDs and wear."""
import base64,io,json,re,copy
from PIL import Image

def recolor(src):
    # Reuse the correct photographic spinning-reel silhouette and its
    # precisely aligned body/handle layers. Give the starter a distinct
    # gunmetal and cool silver finish, retaining every original alpha pixel.
    im=Image.open(io.BytesIO(base64.b64decode(src.split(',',1)[1]))).convert('RGBA')
    out=[]
    for r,g,b,a in im.getdata():
        lum=round(.299*r+.587*g+.114*b)
        # Cool steel on the bright spool, graphite on the dark housing.
        v=max(0,min(255,round(lum*.91)))
        out.append((max(0,v-4),min(255,v+3),min(255,v+9),a))
    im.putdata(out)
    f=io.BytesIO()
    im.save(f,'WEBP',lossless=True,method=6)
    return 'data:image/webp;base64,'+base64.b64encode(f.getvalue()).decode()

def patch(s):
    def edit(a,b,n=1):
        nonlocal s
        assert s.count(a)==n,(a[:100],s.count(a),n)
        s=s.replace(a,b)
    def read(anchor):
        start=s.index(anchor)+len(anchor)
        obj,length=json.JSONDecoder().raw_decode(s[start:])
        return start,obj,length
    def write(start,obj,length):
        nonlocal s
        s=s[:start]+json.dumps(obj,ensure_ascii=False,separators=(',',':'))+s[start+length:]
    i,pack,n=read('const embeddedPhotoPack=')
    model=copy.deepcopy(pack['greel-1'])
    model['key']='greel-0'
    model['credit']={'source':'Стартова безінерційна: окремий графітово-срібний варіант текстури снастей','generated':True}
    for k in ('src','thumb'):model[k]=recolor(model[k])
    pack['greel-0']=model
    write(i,pack,n)
    i,rig,n=read('const rigReelTextures=')
    model=copy.deepcopy(rig[1])
    for k in ('body','handle'):model[k]=recolor(model[k])
    rig[0]=model
    write(i,rig,n)
    i,old,n=read('const correctedReel=')
    s=s[:i-len('const correctedReel=')]+s[i+n+1:]
    edit("['Інерційна',0,2]","['Стартова безінерційна 1000',0,2]")
    edit("function itemPhoto(key){return","function itemPhoto(key){if(key==='greel-0')return safeSrc(embeddedPhotoPack[key].src);return")
    edit("function packEntry(k){return photoPack[k]||null}","function packEntry(k){return (k==='greel-0'?embeddedPhotoPack[k]:photoPack[k])||null}")
    # Normalize and select all owned spinning reels, including slot zero.
    edit("||!gear[k][i]||(k==='reel'&&i===0)","||!gear[k][i]")
    edit("gear[k][j]&&(k!=='reel'||j>0)","gear[k][j]")
    edit("s.owned[k].find(i=>k!=='reel'||i>0)","s.owned[k].find(i=>!!gear[k][i])",2)
    edit("s.owned[v.k].some(i=>v.k!=='reel'||i>0)","s.owned[v.k].some(i=>!!gear[v.k][i])")
    edit("&&!(spin&&k==='reel'&&i===0)","",2)
    edit("if(activeItem('reel')===0){notice='Для спінінга встанови безінерційну котушку у спорядженні.';render();return}","")
    edit("||!s.feederKit.reel)","||!s.owned.reel.includes(s.feederKit.reel))")
    edit(",wrongReel=(spinning()||feeder())&&k==='reel'&&i===0","")
    edit("if(!owned||wrongReel)","if(!owned)")
    edit("wrongReel?'Потрібна безінерційна котушка':'Обери снасть'","'Обери снасть'")
    edit("v&&v.owned&&!(k==='reel'&&g!=='float'&&g!=='common'&&i===0)?i:null","v&&v.owned?i:null")
    edit("  if(k==='reel'&&g!=='float'&&g!=='common'&&i===0)return ['bad','Потрібна безінерційна котушка'];\n","")
    edit("k==='reel'?(s.owned[k].find(j=>j>0)??0):s.items[k]","s.items[k]",2)
    edit(".filter(i=>!((spinning()||feeder())&&k==='reel'&&i===0))","")
    edit("!s.owned.reel.some(i=>i>0)","!s.owned.reel.length")
    edit("if(k==='reel'&&i===0)return;","",2)
    edit("||((spinning()||feeder())&&k==='reel'&&i===0)","")
    edit("(spinning()&&k==='reel'&&activeItem(k)===0?0:Math.ceil((100-activeWear(k))/100*Math.max(20,gear[k][activeItem(k)][1]*.35)))","Math.ceil((100-activeWear(k))/100*Math.max(20,gear[k][activeItem(k)][1]*.35))")
    edit("if(!(spinning()&&k==='reel'&&activeItem(k)===0))setActiveWear(k,100)","setActiveWear(k,100)")
    edit("let mechanical=activeItem('reel')===0","let mechanical=false")
    # Same mounting, angle, line roller and winding pivot as the proven
    # spinning reel geometry, retaining the original tier-zero scale.
    edit("const reelTrim=[{angle:-2,offset:2,drop:-7},","const reelTrim=[{angle:3,offset:1,drop:3},")
    edit("const reelLineExit=[[0,0],","const reelLineExit=[[48,202],")
    edit("footAngle=[98,96,98,98,98,98]","footAngle=[96,96,98,98,98,98]")
    edit("footTop=[9,7,7,7,8,7]","footTop=[7,7,7,7,8,7]")
    start=s.index("const mountedReel=activeItem('reel')===0?")
    end=s.index(':\x60<g id="rodReel"',start)
    s=s[:start]+"const mountedReel="+s[end+1:]
    start=s.index(" if(reelIndex===0){const q=rotatePoint(")
    end=s.index(" else{const [ex,ey]=reelLineExit",start)
    s=s[:start]+" {"+s[end+6:]
    edit('<clipPath id="inertialBodyClip"><rect x="0" y="61" width="362" height="301"/></clipPath>','')
    # Remove the obsolete fallback inertial illustration too.
    start=s.index("if(i===0)return \x60<g>",s.index("function reelArt("))
    end=s.index("\nreturn \x60<g transform=",start)
    s=s[:start]+s[end:]
    edit("const reelStyles=[['#555c56','#b7b9a5'],","const reelStyles=[['#343e45','#c4d0d7'],")
    assert 'correctedReel' not in s and 'inertialBodyClip' not in s
    assert "activeItem('reel')===0" not in s and "k==='reel'&&i===0" not in s
    return s
