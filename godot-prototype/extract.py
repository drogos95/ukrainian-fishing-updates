import re,json,base64,sys
from pathlib import Path
s=Path(sys.argv[1]).read_text()
m=re.search(r'const embeddedPhotoPack=(.*?);\s*// PHOTO_PACK_EMBEDDED',s,re.S)
assert m, 'Photo pack missing'
pack=json.loads(m.group(1))
entry=pack['l5']
uri=entry['src']
head,body=uri.split(',',1)
ext={'data:image/jpeg;base64':'jpg','data:image/png;base64':'png','data:image/webp;base64':'webp'}[head]
out=Path(__file__).parent/'assets';out.mkdir(exist_ok=True)

(out/'scene.json').write_text(json.dumps({'image':'res://assets/location_5.'+ext,'width':entry['w'],'height':entry['h'],'poly':entry.get('poly')},ensure_ascii=False))
print('ROS_SOURCE',entry['w'],entry['h'],ext)

# Preserve original location IDs and source metadata, without duplicating photos.
scenes=[]
for i in range(20):
    key=f'l{i}'
    entry=pack[key]
    head,body=entry['src'].split(',',1)
    ext={'data:image/jpeg;base64':'jpg','data:image/png;base64':'png','data:image/webp;base64':'webp'}[head]
    name=f'location_{i}.{ext}'
    (out/name).write_bytes(base64.b64decode(body,validate=True))
    scenes.append({'id':i,'image':'res://assets/'+name,'width':entry['w'],'height':entry['h'],'poly':entry.get('poly'),'credit':entry.get('credit')})
(out/'locations.json').write_text(json.dumps(scenes,ensure_ascii=False),encoding='utf-8')
print('LOCATION_ASSETS_PASS',len(scenes))
