"""Improve menu contrast, align retrieval distance to reachable shore, add a ninth portrait."""
import base64, io, json, re, math
from PIL import Image, ImageDraw

def portrait():
    # Original illustrated river otter, warm fur, small flower, river-green background.
    im=Image.new('RGB',(512,512)); d=ImageDraw.Draw(im)
    for y in range(512):
        t=y/511
        d.line((0,y,511,y),fill=(int(24+40*t),int(62+38*t),int(52+26*t)))
    for k in range(6):
        y=365+k*25
        d.arc((5-k*6,y-20,508+k*6,y+37),0,180,fill=(104,150,125),width=3)
    d.ellipse((116,300,396,557),fill='#835438',outline='#4c3328',width=6)
    d.ellipse((176,330,336,543),fill='#d9ad79')
    d.ellipse((91,84,203,202),fill='#875a3d',outline='#543729',width=6)
    d.ellipse((310,84,422,202),fill='#875a3d',outline='#543729',width=6)
    d.ellipse((113,105,179,173),fill='#c48d73')
    d.ellipse((333,105,399,173),fill='#c48d73')
    d.ellipse((113,92,399,367),fill='#a97349',outline='#543729',width=6)
    d.ellipse((136,113,377,326),fill='#b98554')
    d.ellipse((145,218,281,340),fill='#efc99b')
    d.ellipse((230,218,367,340),fill='#efc99b')
    for x in (202,310):
        d.ellipse((x-21,180,x+21,223),fill='#402c26')
        d.ellipse((x-10,184,x+2,197),fill='#fff5df')
        d.line((x-19,190,x-30,181),fill='#402c26',width=5)
    d.ellipse((224,230,288,273),fill='#49332b')
    d.ellipse((239,236,254,244),fill='#99786a')
    d.arc((217,253,257,291),5,110,fill='#704b3b',width=4)
    d.arc((255,253,295,291),70,175,fill='#704b3b',width=4)
    for x,side in ((179,-1),(333,1)):
        for k in range(3):
            d.line((x,267+k*9,x+side*(38+k*5),260+k*17),fill='#684a3b',width=3)
    # Flower tucked beside one ear, with a subtle golden center.
    cx,cy=354,119
    for j in range(5):
        a=j*2*math.pi/5
        px,py=cx+24*math.cos(a),cy+24*math.sin(a)
        d.ellipse((px-19,py-19,px+19,py+19),fill='#e9a8a5',outline='#ae726b',width=2)
    d.ellipse((cx-13,cy-13,cx+13,cy+13),fill='#eac36e')
    im=im.resize((320,320),Image.Resampling.LANCZOS); out=io.BytesIO();im.save(out,'WEBP',quality=90)
    return 'data:image/webp;base64,'+base64.b64encode(out.getvalue()).decode()

def patch(s):
    def edit(a,b):
        nonlocal s
        assert s.count(a)==1, ('shore feedback anchor',a[:100],s.count(a))
        s=s.replace(a,b,1)
    # No changes to the cast-distance limits or fishing tension/energy equations.
    # Use the actual reachable endpoint rather than an arbitrary fixed screen baseline.
    edit('function prepareFightMotion(){', """// Shore feedback v1: remaining distance is measured along the reachable retrieval route.
function retrieveDistance(ax,ay,bx,by){
 return Math.max(.5,Math.min(castDistance(ax,ay),Math.hypot((bx-ax)*5,(by-ay)*43)));
}
function prepareFightMotion(){""")
    edit('const distance=castDistance(x,y);\n fightPathCache.push', 'const distance=retrieveDistance(x,y,best[0],best[1]);\n fightPathCache.push')
    m=re.search(r'const profileAvatars=(\[\[.*?\]\]);',s,re.S)
    assert m, 'Profile portrait array not found'
    avatars=json.loads(m.group(1));assert len(avatars)==8
    avatars.append(['Видра-рибалочка',portrait()])
    s=s[:m.start(1)]+json.dumps(avatars,ensure_ascii=False,separators=(',',':'))+s[m.end(1):]
    edit('[0,1,6,7,3,4,2,5].map(i=>{const name=profileAvatars', '[0,1,6,7,3,4,2,5,8].map(i=>{const name=profileAvatars')
    css="""
/* Shore feedback v1: consistent translucent contrast, no pattern or blur. */
#app,#fishUpdateOverlay{--glass-pattern:none}
#panel,#intro .homeCard,#gameConfirm :is(.confirmCard,.confirmBox,.confirmPanel),#gameConfirm > div:has(.confirmActions),#fishUpdateCard{
 --clear-menu-surface:linear-gradient(145deg,rgba(20,55,42,.74),rgba(20,55,42,.74));
 background-image:var(--clear-menu-surface)!important;
 background-color:transparent!important;
 text-shadow:0 1px 2px #03150e,0 0 2px #03150e;
}
#panel :is(p,small,strong,h1,h2,h3,li,label):not(.primary *),#intro .homeCard :is(p,small,strong,h1,h2,h3):not(.primary *),#fishUpdateCard :is(p,small,strong,h1,h2,h3):not(.primary *){
 text-shadow:0 1px 2px #03150e,0 0 2px #03150e;
}
"""
    idx=s.rfind('</style>');assert idx>=0
    return s[:idx]+css+s[idx:]
