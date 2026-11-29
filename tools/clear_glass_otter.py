"""Restore 18% glass and replace only the approved ninth portrait."""
import base64, hashlib, io, json, re
from pathlib import Path
from PIL import Image

def patch(s):
    old='--clear-menu-surface:linear-gradient(145deg,rgba(20,55,42,.74),rgba(20,55,42,.74));'
    assert s.count(old)==1
    s=s.replace(old,old.replace('.74','.18'),1)
    m=re.search(r'const profileAvatars=(\[\[.*?\]\]);',s,re.S)
    assert m
    avatars=json.loads(m.group(1))
    assert len(avatars)==9 and avatars[8][0]=='Видра-рибалочка'
    raw=Path(__file__).with_name('otter-avatar.webp').read_bytes()
    assert hashlib.sha256(raw).hexdigest()=='ae3ad44c3f166a1837d2c3ccbb7a8b81d83bebd576ddb372cc28ebcfe4fcf406'
    with Image.open(io.BytesIO(raw)) as im:
        im.load()
        assert im.size==(160,160) and im.format=='WEBP'
    avatars[8][1]='data:image/webp;base64,'+base64.b64encode(raw).decode()
    s=s[:m.start(1)]+json.dumps(avatars,ensure_ascii=False,separators=(',',':'))+s[m.end(1):]
    css="""
/* Clear glass otter v1: contrast on glyphs, never on the entire panel. */
#panel,#intro .homeCard,#gameConfirm :is(.confirmCard,.confirmBox,.confirmPanel),#gameConfirm > div:has(.confirmActions),#fishUpdateCard{
 --menu-ink-shadow:-.7px 0 0 #03150e,.7px 0 0 #03150e,0 -.7px 0 #03150e,0 .7px 0 #03150e,0 1px 3px #03150e,0 0 4px #03150e;
 text-shadow:var(--menu-ink-shadow)!important;
}
#panel :is(p,small,strong,h1,h2,h3,li,label,span,b,button):not(.primary):not(.primary *):not(.active):not(.active *):not(.selected):not(.selected *),
#intro .homeCard :is(p,small,strong,h1,h2,h3,span,b,button):not(.primary):not(.primary *):not(.active):not(.active *),
#fishUpdateCard :is(p,small,strong,h1,h2,h3,span,b,button):not(.primary):not(.primary *),
#gameConfirm :is(p,small,strong,h1,h2,h3,span,b,button):not(.primary):not(.primary *){
 text-shadow:var(--menu-ink-shadow)!important;
}
#panel :is(.primary,.active,.selected),#panel :is(.primary,.active,.selected) *,
#intro .homeCard :is(.primary,.active),#intro .homeCard :is(.primary,.active) *,
#fishUpdateCard .primary,#fishUpdateCard .primary *,#gameConfirm .primary,#gameConfirm .primary *{
 text-shadow:none!important;
}
#panel .rowCopy small,#panel .avatarTile:not(.primary) small,#panel .resaleMeta,#panel .profileIdentity small{
 color:#fff9e9!important;
}
"""
    idx=s.rfind('</style>');assert idx>=0
    return s[:idx]+css+s[idx:]
