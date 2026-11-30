import json,base64,hashlib,subprocess
from pathlib import Path
def literal(x):return json.dumps(x,ensure_ascii=True).replace('<','\\u003c')
def make(envelope,output):
    e=json.loads(envelope)
    m=json.loads(base64.b64decode(e['payload']))
    p=Path('game-'+m['version']+'.html')
    data=p.read_bytes() if p.exists() else subprocess.check_output(['git','show','16f521ef1d4caa9d613bb2d445fac62f6783ef07:'+str(p)])
    assert hashlib.sha256(data).hexdigest()==m['sha256']
    template=Path('lab/auto.html').read_text().replace('__LAB_CSP__',literal("default-src 'none'; script-src 'unsafe-inline' 'unsafe-eval' blob: data:; style-src 'unsafe-inline'; img-src data: blob:; font-src data:; media-src data: blob:; worker-src blob:; connect-src 'none'; frame-src 'none'; object-src 'none'; form-action 'none'; base-uri 'none'"))
    for a,b in [('__PUBLIC_KEY__',Path('tools/update-public-key.b64').read_text().strip()),('const embeddedGame=null;','const embeddedGame='+literal(data.decode())+';'),('const embeddedEnvelope=null;','const embeddedEnvelope='+literal(e)+';'),('const embeddedLab=null;','const embeddedLab='+literal(Path('lab/weather-lab.js').read_text())+';')]:
        assert template.count(a)==1
        template=template.replace(a,b,1)
    Path(output).write_text(template)
    print('LAB',m['version'],output)
make(Path('update.json').read_bytes(),'/tmp/weather-lab/ukrainian-fishing-lab-auto.html')
make(subprocess.check_output(['git','show','16f521ef1d4caa9d613bb2d445fac62f6783ef07:update.json']),'/tmp/lab-fixture/old.html')
