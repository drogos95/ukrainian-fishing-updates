"""Standalone Ros animation experiment; preserve the original photo and game meshes."""
import sys,json,base64,hashlib
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'tools'))
from ros_depth_planes import bake,TEMPLATE
def replace(s,a,b):
    assert s.count(a)==1,(a[:80],s.count(a))
    return s.replace(a,b,1)
def main():
    envelope=json.loads((ROOT/'update.json').read_text())
    manifest=json.loads(base64.b64decode(envelope['payload']))
    raw=(ROOT/('game-'+manifest['version']+'.html')).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==manifest['sha256']
    data=bake(raw.decode())
    engine=(ROOT/'tools/tackle_3d_engine.js').read_text()
    # Expose the existing projected grip. Do not alter geometry or materials.
    engine=replace(engine,'const value={d:points.map','const grip=point(rodWorld([.12,0,0]));const value={grip:[grip[0],grip[1]+offsetY],d:points.map')
    data['engineHash']=hashlib.sha256((ROOT/'tools/tackle_3d_engine.js').read_bytes()).hexdigest()
    html=TEMPLATE.replace('__DATA__',json.dumps(data,separators=(',',':')),1)
    html=replace(html,"'use strict';\nconst data=","'use strict';\n"+engine+"\nconst data=")
    a=html.index('function drawRod(');b=html.index('// Inverse mapping:',a)
    html=html[:a]+(ROOT/'lab/ros-rod-motion.js').read_text()+'\n'+html[b:]
    html=replace(html,'Рось · 2.5D без швів','Рось · штатні 3D-снасті')
    html=replace(html,'<button id="hideUI">Сховати</button>','<button id="hideUI">Сховати</button><button id="cast">Закидання</button><button id="hook">Підсікання</button>')
    html=replace(html,'<div id="note">','<label>Тип <select id="gearMode"><option value="float">Поплавкова</option><option value="spin">Спінінг</option><option value="feeder">Фідер</option></select></label><label>Вудка <select id="gearRod"></select></label><label>Котушка <select id="gearReel"></select></label><div id="note">')
    html=replace(html,'Вудка реагує на камеру. Це окремий графічний тест, не режим риболовлі.','Оригінальні 3D-моделі гри. Закидання з відведенням назад і махом, підсікання по дузі. Тест анімацій, без зміни збережень.')
    html=replace(html,'auto=!reduced','auto=false')
    html=replace(html,"sourceHash:data.sourceHash,rodVisible","sourceHash:data.sourceHash,engineHash:data.engineHash,rodVisible")
    out=Path('/tmp/ros-rod-preview');out.mkdir(exist_ok=True)
    (out/'Ros-3D-rods.html').write_text(html,encoding='utf-8')
    print('ORIGINAL_ROS_AND_TACKLE',data['sourceHash'],data['engineHash'])
if __name__=='__main__':main()
