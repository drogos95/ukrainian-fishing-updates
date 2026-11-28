import base64, hashlib, io, json, re, subprocess, tempfile, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import numpy as np
from scipy.ndimage import label
sys.path.insert(0,'tools')
from audit_candidate_assets import run
env=json.loads(Path('update.json').read_text())
payload=base64.b64decode(env['payload'],validate=True)
m=json.loads(payload)
version=m['version']
assert re.fullmatch(r'\d+\.\d+\.\d+',version)
public=re.search(r"public\s*=\s*base64.b64decode\('([^']+)'",Path('.github/workflows/fix-hd-fish-0403.yml').read_text()).group(1)
with tempfile.TemporaryDirectory() as d:
    p=Path(d)
    (p/'pub').write_bytes(base64.b64decode(public,validate=True))
    (p/'payload').write_bytes(payload)
    (p/'sig').write_bytes(base64.b64decode(env['signature'],validate=True))
    subprocess.run(['openssl','dgst','-sha256','-verify',str(p/'pub'),'-keyform','DER','-signature',str(p/'sig'),str(p/'payload')],check=True)
path=Path('game-'+version+'.html')
raw=path.read_bytes()
assert hashlib.sha256(raw).hexdigest()==m['sha256']
run(path)
source=raw.decode()
anchor='const embeddedPhotoPack='
pack,_=json.JSONDecoder().raw_decode(source[source.index(anchor)+len(anchor):])
out=Path('/tmp/final-catalog-audit');out.mkdir()
def image(uri):
    im=Image.open(io.BytesIO(base64.b64decode(uri.split(',',1)[1],validate=True)))
    im.load()
    return im
rows=[];issues=[];images=[]
for i in range(103):
    k=f'f{i}'
    for field,size in [('src',(1280,960)),('thumb',(240,180))]:
        im=image(pack[k][field])
        assert im.size==size,(k,field,im.size)
        alpha=np.asarray(im.convert('RGBA'))[:,:,3]
        transparent=float(np.mean(alpha==0))
        partial=float(np.mean((alpha>0)&(alpha<255)))
        bbox=im.convert('RGBA').getchannel('A').getbbox()
        edge=int(np.count_nonzero(alpha[0,:])+np.count_nonzero(alpha[-1,:])+np.count_nonzero(alpha[:,0])+np.count_nonzero(alpha[:,-1]))
        labels,n=label(alpha>=24,structure=np.ones((3,3),dtype=int))
        counts=np.bincount(labels.ravel())[1:]
        biggest=int(counts.max()) if n else 0
        detached=int(counts.sum())-biggest
        detached_ratio=detached/max(1,int(counts.sum()))
        flags=[]
        if im.mode!='RGBA':flags.append('no native alpha')
        if alpha.max()!=255:flags.append('no fully opaque pixels')
        if transparent<=.25:flags.append('low transparency')
        if edge:flags.append('nonzero border alpha')
        if not bbox:flags.append('empty silhouette')
        if detached_ratio>.005:flags.append('detached alpha islands: visual review')
        row=dict(id=k,field=field,size=list(im.size),mode=im.mode,transparent=round(transparent,5),partial_alpha=round(partial,5),bbox=bbox,border_pixels=edge,components=int(n),detached_pixels=detached,detached_ratio=round(detached_ratio,5),flags=flags)
        rows.append(row)
        if flags:issues.append(row)
        if field=='src':images.append(im.convert('RGBA').resize((240,180),Image.Resampling.LANCZOS))
    print('TEXTURE',json.dumps({'id':k,'full':rows[-2],'thumb':rows[-1]},ensure_ascii=False))
# Review sheets at the actual thumbnail scale, on two solid
# backgrounds. Numerical alpha checks cannot identify every halo
# or a fish with inaccurate anatomy.
font=ImageFont.load_default(size=18)
for bg,name in [((25,31,37),'dark'),((245,245,240),'light')]:
    for page,start in enumerate(range(0,103,20),1):
        sheet=Image.new('RGB',(5*260,4*214),bg);draw=ImageDraw.Draw(sheet)
        for j,im in enumerate(images[start:start+20]):
            x=(j%5)*260;y=(j//5)*214
            thumb=im
            sheet.paste(thumb,(x+10,y+4),thumb)
            draw.text((x+10,y+188),f'f{start+j}',font=font,fill=(230,230,230) if name=='dark' else (20,20,20))
        sheet.save(out/f'{name}-{page:02}.png')
# All distinct embedded raster data URIs, including alternate
# lighting frames and masks outside embeddedPhotoPack.
other=set(re.findall(r'data:image/(?:png|jpeg|webp);base64,[A-Za-z0-9+/=]+',source))
decoded=0
for uri in other:
    im=image(uri)
    assert im.width>0 and im.height>0
    decoded+=1
for i in range(20):
    im=image(pack[f'l{i}']['src'])
    assert im.width>0 and im.height>0
result=dict(version=version,sha256=m['sha256'],full=103,thumbs=103,distinct_raster_uris=decoded,location_photos=20,flagged=len(issues),issues=issues,rows=rows)
(out/'report.json').write_text(json.dumps(result,ensure_ascii=False,indent=2))
print('FINAL_CATALOG_AUDIT',json.dumps({k:v for k,v in result.items() if k!='rows'},ensure_ascii=False))
# Print real renderer callsites without printing embedded base64 assets.
for i,line in enumerate(source.splitlines(),1):
    if re.search(r'\bfishSrc\s*\(|fishCutout|catchPhoto|catchPic',line):
        clean=re.sub(r'data:image/[^\s"\']+', '[embedded-image]',line)
        if len(clean)>1600:
            for hit in re.finditer(r'\bfishSrc\s*\(|fishCutout|catchPhoto|catchPic',clean):
                print('IMAGE_CALLSITE',i,clean[max(0,hit.start()-250):hit.start()+450])
        else:
            print('IMAGE_CALLSITE',i,clean)
Path('/tmp/live-game.html').write_bytes(raw)

