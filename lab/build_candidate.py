import hashlib,json,sys
from pathlib import Path
def literal(x):return json.dumps(x,ensure_ascii=True).replace('<','\\u003c')
def make_preview(game,report,output):
    data=Path(game).read_bytes()
    meta=json.loads(Path(report).read_text())
    assert hashlib.sha256(data).hexdigest()==meta['sha256']
    template=Path('lab/candidate.html').read_text()
    for a,b in [('const embeddedGame=null;','const embeddedGame='+literal(data.decode())+';'),('const embeddedReport=null;','const embeddedReport='+literal(meta)+';'),('const embeddedLab=null;','const embeddedLab='+literal(Path('lab/weather-lab.js').read_text())+';')]:
        assert template.count(a)==1
        template=template.replace(a,b,1)
    from build_all_locations_lab import build
    depth=build(data.decode(),Path('lab/Ros-3D-rods-v15.html').read_text())
    assert template.count('const embeddedDepth=null;')==1
    template=template.replace('const embeddedDepth=null;','const embeddedDepth='+literal(depth)+';',1)
    Path(output).write_text(template)
    print('BETA LAB',meta['target'],meta['sha256'])
if __name__=='__main__':
    make_preview(*sys.argv[1:])
