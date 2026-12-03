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
(out/('ros.'+ext)).write_bytes(base64.b64decode(body))
(out/'scene.json').write_text(json.dumps({'image':'res://assets/ros.'+ext,'width':entry['w'],'height':entry['h'],'poly':entry.get('poly')},ensure_ascii=False))
print('ROS_SOURCE',entry['w'],entry['h'],ext)
