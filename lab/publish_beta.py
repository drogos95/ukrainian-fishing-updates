"""Prepare a BETA-only manifest from the exact successful CI artifact; never sign or write the live channel."""
import base64, hashlib, json, os, re, shutil, subprocess, sys, tempfile
from pathlib import Path

repo='drogos95/ukrainian-fishing-updates'
version_re=r'\d+\.\d+\.\d+'
def version(v):
    assert isinstance(v,str) and re.fullmatch(version_re,v)
    return tuple(map(int,v.split('.')))
event=json.loads(Path(os.environ['GITHUB_EVENT_PATH']).read_text())['workflow_run']
assert event['conclusion']=='success' and event['status']=='completed'
assert event['head_branch']=='main' and event['head_repository']['full_name']==repo
assert event['path']=='.github/workflows/test-fish-candidate.yml'
source=event['head_sha']
assert re.fullmatch(r'[a-f0-9]{40}',source)
raw=Path('update.json').read_bytes()
# Confirm source and current baseline are identical and correctly signed.
source_manifest=subprocess.check_output(['git','show',source+':update.json'])
assert json.loads(raw)==json.loads(source_manifest),'Signed baseline has changed'
e=json.loads(raw);payload=base64.b64decode(e['payload'],validate=True)
with tempfile.TemporaryDirectory() as d:
    p=Path(d);(p/'pub').write_bytes(base64.b64decode(Path('tools/update-public-key.b64').read_text().strip(),validate=True));(p/'payload').write_bytes(payload);(p/'sig').write_bytes(base64.b64decode(e['signature'],validate=True))
    subprocess.run(['openssl','dgst','-sha256','-verify',str(p/'pub'),'-keyform','DER','-signature',str(p/'sig'),str(p/'payload')],check=True)
current=json.loads(payload)
src=Path(sys.argv[1]);out=Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
assert sorted(x.name for x in src.iterdir())==['game.html','report.json']
report=json.loads((src/'report.json').read_bytes());html=(src/'game.html').read_bytes()
digest=hashlib.sha256(html).hexdigest()
assert 0<len(html)<=80*1024*1024 and report['sha256']==digest
assert report['base']==current['version'] and version(report['target'])>version(report['base'])
assert b'id="homegrid"' in html and re.search(rb'<head(?:\s[^>]*)?>',html,re.I)
filename='game-'+digest+'.html'
manifest=dict(channel='beta',base=report['base'],version=report['target'],sha256=digest,revision=event['run_number'],run_id=event['id'],source_commit=source,url='https://raw.githubusercontent.com/'+repo+'/lab-beta/'+filename)
assert type(manifest['revision']) is int and manifest['revision']>0
shutil.copyfile(src/'game.html',out/filename)
(out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print('BETA_ONLY_MANIFEST',json.dumps(manifest))
