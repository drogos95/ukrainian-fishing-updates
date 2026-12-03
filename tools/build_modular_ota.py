#!/usr/bin/env python3
"""Build an unsigned, lossless, content-addressed modular OTA test package."""
import argparse, hashlib, json
from pathlib import Path

CHUNK=8*1024*1024
CAP=50*1024*1024
def digest(data): return hashlib.sha256(data).hexdigest()

def build(source,out,base):
    raw=source.read_bytes()
    assert raw[:512].lower().find(b'<!doctype html')>=0
    raw.decode('utf-8',errors='strict')
    out.mkdir(parents=True,exist_ok=True)
    assets=out/'packs';assets.mkdir(exist_ok=True)
    parts=[]
    for pos in range(0,len(raw),CHUNK):
        part=raw[pos:pos+CHUNK];sha=digest(part);name=sha+'.bin'
        (assets/name).write_bytes(part)
        parts.append({'sha':sha,'size':len(part),'url':base.rstrip('/')+'/'+name})
    meta={'schema':1,'sha':digest(raw),'size':len(raw),'parts':parts}
    # Inline scripts are in the future signed HTML; all remote bytes are authenticated.
    loader=Path(__file__).with_name('modular_ota_loader.js').read_text()
    bridge=Path(__file__).with_name('modular_ota_bridge.js').read_text()
    def safe_json(obj):return json.dumps(obj,ensure_ascii=True,separators=(',',':')).replace('<',r'\u003c')
    html='''<!doctype html><html lang="uk"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Українська риболовля</title><style>body{margin:0;background:#101d19;color:#f1f5ed;font:17px system-ui;display:grid;place-items:center;min-height:100vh}main{max-width:420px;padding:24px;text-align:center}button{font:inherit;padding:12px;background:#294c38;color:inherit;border:1px solid #93ad7a;border-radius:12px;margin:6px}progress{width:100%;accent-color:#a6d481}</style></head><body><main><h2>Українська риболовля</h2><p id="otaStatus">Підготовка ресурсів…</p><progress id="otaProgress" value="0" max="1"></progress><p id="otaError" role="alert"></p><button id="otaRetry" hidden>Повторити</button><button id="otaRollback">Попередня версія</button></main><script>'''
    assert '</script' not in loader.lower()
    html+='const OTA_META='+safe_json(meta)+';const OTA_BRIDGE='+safe_json(bridge)+';\n'+loader+'\n</script></body></html>'
    payload=html.encode('utf-8')
    assert len(payload)<CAP
    (out/'game.html').write_bytes(payload)
    (out/'manifest-test-only.json').write_text(json.dumps(meta,indent=2))
    restored=b''.join((assets/(p['sha']+'.bin')).read_bytes() for p in parts)
    assert restored==raw and digest(restored)==meta['sha']
    print(f'SOURCE_BYTES={len(raw)} BOOTSTRAP_BYTES={len(payload)} PARTS={len(parts)} MAX_PART={max(p["size"] for p in parts)} SHA256={meta["sha"]}')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('out',type=Path);p.add_argument('--base',required=True)
    a=p.parse_args();build(a.source,a.out,a.base)
