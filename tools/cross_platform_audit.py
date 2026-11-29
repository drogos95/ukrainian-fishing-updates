"""Cross-platform maintenance: exact-output changes, comprehensive embedded media audit."""
import base64, collections, hashlib, io, json, re
from PIL import Image
from full_revision import inventory

def patch(s):
    def edit(old,new):
        nonlocal s
        assert s.count(old)==1, ('Maintenance anchor',old[:100],s.count(old))
        s=s.replace(old,new,1)
    # The same projected roller point was calculated twice per route.
    edit('rollerPhase:{center:projectLine(rotorCenter),point:projectLine(p0),visiblePoint:points[0],vector:rotorReference}',
         'rollerPhase:{center:projectLine(rotorCenter),point:roller,visiblePoint:points[0],vector:rotorReference}')
    # Keep validation of all coordinates without allocating a temporary array each update.
    edit("l&&[...l.spool,...l.roller].every(Number.isFinite)?'M'",
         "l&&Number.isFinite(l.spool[0])&&Number.isFinite(l.spool[1])&&Number.isFinite(l.roller[0])&&Number.isFinite(l.roller[1])?'M'")
    return s

def audit(before,after,path):
    a,pa,ia=inventory(before)
    b,pb,ib=inventory(after)
    assert a==b, 'Embedded media changed'
    assert pa.ids==pb.ids and not ib['duplicate_static_ids'], 'Static DOM changed'
    assert ia['script_blocks']==ib['script_blocks'] and ia['style_blocks']==ib['style_blocks']
    pattern=re.compile(r'data:image/([A-Za-z0-9.+-]+);base64,([A-Za-z0-9+/=]+)')
    seen=set()
    formats=collections.Counter()
    other=collections.Counter()
    decoded=0
    raster={'webp','jpeg','jpg','png','gif','bmp','x-icon','vnd.microsoft.icon','avif'}
    for m in pattern.finditer(after):
        mime=m.group(1).lower()
        encoded=m.group(2)
        raw=base64.b64decode(encoded,validate=True)
        digest=hashlib.sha256(raw).hexdigest()
        key=(mime,digest)
        if key in seen: continue
        seen.add(key)
        if mime not in raster:
            other[mime]+=1
            continue
        with Image.open(io.BytesIO(raw)) as im:
            im.load()
            assert im.width>0 and im.height>0, (mime,digest)
            formats[im.format]+=1
        decoded+=1
    report={'before':ia,'after':ib,'assets_exactly_preserved':True,'static_ids_preserved':True,
            'unique_raster_images_decoded':decoded,'raster_formats':dict(formats),
            'other_image_mime_types_not_raster_decoded':dict(other),
            'changes':['reuse projected roller point','avoid temporary coordinate array'],
            'limitations':['Physical Android and iPhone tests still required','No asset recompression or quality change']}
    path.write_text(json.dumps(report,indent=2,ensure_ascii=False))
    print('MAINTENANCE_AUDIT',json.dumps(report,ensure_ascii=False))
