"""Prepare a one-time isolated legacy BETA payload from successful Telegram CI output."""
import hashlib,json,os,re,sys
from pathlib import Path
src=Path(sys.argv[1]); out=Path(sys.argv[2]); old=json.loads(Path(sys.argv[3]).read_text())
assert old['channel']=='beta' and old['revision']==250 and old['version']=='0.52.16'
html=(src/'index.html').read_bytes()
for script in [b'<script src="https://telegram.org/js/telegram-web-app.js" defer></script>',b'<script src="./bridge.js" defer></script>']:
    assert html.count(script)==1
    html=html.replace(script,b'',1)
assert b'id="homegrid"' in html and b'tgLabRankingButton' in html and b'TelegramLocalCatch' in html
assert 0<len(html)<80*1024*1024
sha=hashlib.sha256(html).hexdigest()
source=os.environ['GITHUB_SHA']; assert re.fullmatch(r'[a-f0-9]{40}',source)
filename='game-'+sha+'.html'
manifest=dict(channel='beta',base='0.42.11',version='0.52.17',sha256=sha,revision=251,run_id=int(os.environ['GITHUB_RUN_ID']),source_commit=source,url='https://raw.githubusercontent.com/drogos95/ukrainian-fishing-updates/lab-beta/'+filename)
out.mkdir(exist_ok=True)
(out/filename).write_bytes(html)
(out/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
