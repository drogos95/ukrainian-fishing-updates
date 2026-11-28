"""Audit all embedded images in the actual candidate; report byte-identical duplicates."""
import base64,collections,hashlib,io,json,re,sys
from pathlib import Path
from PIL import Image
from html.parser import HTMLParser
def run(path):
    source=Path(path).read_text(encoding='utf-8')
    anchor='const embeddedPhotoPack='
    assert source.count(anchor+'{')==1
    pack,_=json.JSONDecoder().raw_decode(source[source.index(anchor)+len(anchor):])
    groups=collections.defaultdict(list)
    checked=0
    for key,entry in pack.items():
        assert key==entry['key'],key
        for field in ('src','thumb'):
            prefix,encoded=entry[field].split(',',1)
            assert re.fullmatch(r'data:image/(webp|jpeg|png);base64',prefix),(key,field)
            raw=base64.b64decode(encoded,validate=True)
            with Image.open(io.BytesIO(raw)) as im:
                assert im.width>0 and im.height>0,(key,field)
                im.load()
                if field=='src':
                    assert (im.width,im.height)==(entry['w'],entry['h']),(key,field)
            groups[hashlib.sha256(raw).hexdigest()].append((key,field,len(raw)))
            checked+=1
    duplicates=[v for v in groups.values() if len(v)>1]
    print('ASSET AUDIT',json.dumps(dict(entries=len(pack),decoded=checked,duplicate_groups=duplicates,duplicate_bytes=sum(sum(x[2] for x in g[1:]) for g in duplicates)),ensure_ascii=False))
    assert len([k for k in pack if re.fullmatch(r'f\d+',k)])==103
    assert all('l'+str(i) in pack for i in range(20))
    class Audit(HTMLParser):
        def __init__(self):super().__init__();self.ids=collections.Counter()
        def handle_starttag(self,tag,attrs):
            for k,v in attrs:
                if k=='id':self.ids[v]+=1
    parser=Audit();parser.feed(source)
    duplicates=[k for k,n in parser.ids.items() if n>1]
    print('STATIC DOM AUDIT',json.dumps(dict(ids=len(parser.ids),duplicate_ids=duplicates)))
    assert not duplicates,duplicates
if __name__=='__main__':run(sys.argv[1])
