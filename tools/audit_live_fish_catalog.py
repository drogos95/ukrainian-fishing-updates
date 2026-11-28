"""Export dimensions from the checksum-verified live game. Read-only."""
import base64, hashlib, io, json, re
from pathlib import Path
from PIL import Image
m=json.loads(base64.b64decode(json.loads(Path('update.json').read_text())['payload'],validate=True))
v=m['version']
assert re.fullmatch(r'\d+\.\d+\.\d+',v)
raw=Path('game-'+v+'.html').read_bytes()
assert hashlib.sha256(raw).hexdigest()==m['sha256']
s=raw.decode()
anchor='const embeddedPhotoPack='
assert s.count(anchor+'{')==1
pack,_=json.JSONDecoder().raw_decode(s[s.index(anchor+'{')+len(anchor):])
catalog=json.loads(Path('/tmp/live-fish-catalog.json').read_text())
assert len(catalog)==103 and {f"f{f['id']}" for f in catalog}=={f'f{i}' for i in range(103)}
rows=[]
for f in sorted(catalog,key=lambda f:f['id']):
    k=f"f{f['id']}"
    with Image.open(io.BytesIO(base64.b64decode(pack[k]['src'].split(',',1)[1],validate=True))) as im:
        im.load()
        w,h=im.size
    rows.append(dict(id=f['id'],key=k,name=f['name'],width=w,height=h,hd=(w,h)==(1280,960)))
hd=sum(r['hd'] for r in rows)
result=dict(version=v,sha256=m['sha256'],total=len(rows),hd=hd,remaining=len(rows)-hd,fish=rows)
out=Path('/tmp/live-fish-report');out.mkdir(exist_ok=True)
(out/'fish-catalog.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
lines=[f'# Fish catalog — {v}',f'HD: {hd}/{len(rows)}; remaining: {len(rows)-hd}', '', '| ID | Name | Dimensions | HD |','|---|---|---|---|']
lines += [f"| {r['key']} | {r['name']} | {r['width']}×{r['height']} | {'yes' if r['hd'] else 'NO'} |" for r in rows]
(out/'fish-catalog.md').write_text('\n'.join(lines)+'\n')
print('\n'.join(lines))
print('REMAINING:',json.dumps([r for r in rows if not r['hd']],ensure_ascii=False))
