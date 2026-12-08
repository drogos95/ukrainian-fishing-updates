"""Build an unsigned, isolated Telegram web preview from the exact stable game."""
import base64
import hashlib
import json
import re
import sys
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from release_universal import public_key, verify_signature

def test_restore(patched):
    # Exercise the actual signed game's parser and injected adapter in Node.
    # The small catalog fixture isolates format and dispatch tests from the DOM.
    start = patched.index(b"function parseImportedSave(")
    end = patched.index(b"function exportProgressFile()", start)
    hook_start = patched.index(b"window.TelegramGameRestore=async function")
    hook_end = patched.index(b"function importSave(){", hook_start)
    code = patched[start:end].decode("utf-8") + patched[hook_start:hook_end].decode("utf-8")
    harness = r"""
const assert = require('node:assert/strict');
const window = {Telegram:{WebApp:{initData:'test-session'}}};
let autoSaveReady=true, manualSaveBusy=false, applied=0;
const locs=[{}], gear={rod:[{}]}, fish={1:{}};
const fresh=()=>({xp:0,started:false});
const capWormInventory=()=>{};
async function importProgressFile(file){applied++; return parseImportedSave(await file.text());}
"""
    checks = r"""
const data={money:1234,loc:0,items:{rod:0},wear:{rod:100},owned:{rod:[0]},bait:{},bag:[{id:1,w:1.5}],records:{1:1.5},permits:[],xp:42};
const file=(value)=>({size:100,text:async()=>JSON.stringify(value)});
(async()=>{
  const restored=parseImportedSave(JSON.stringify(data));
  assert.equal(restored.money,1234);
  assert.equal(restored.xp,42);
  assert.deepEqual(restored.bag,data.bag);
  assert.equal(restored.started,true);
  assert.equal(parseImportedSave('\uFEFF'+JSON.stringify(data)).money,1234);
  await window.TelegramGameRestore(file(data),false);
  assert.equal(applied,0);
  for(const bad of [{...data,money:-1},{...data,loc:99},{...data,items:{rod:99}},{...data,bag:[{id:99,w:1}]},{}]){
    await assert.rejects(window.TelegramGameRestore(file(bad),false));
  }
  await assert.rejects(window.TelegramGameRestore({size:100,text:async()=>'{broken'},false));
  await assert.rejects(window.TelegramGameRestore({size:50*1024*1024+1},false));
  autoSaveReady=false;
  await assert.rejects(window.TelegramGameRestore(file(data),true));
  autoSaveReady=true; manualSaveBusy=true;
  await assert.rejects(window.TelegramGameRestore(file(data),true));
  manualSaveBusy=false; window.Telegram.WebApp.initData='';
  await assert.rejects(window.TelegramGameRestore(file(data),true));
  assert.equal(applied,0);
  window.Telegram.WebApp.initData='test-session';
  const result=await window.TelegramGameRestore(file(data),true);
  assert.equal(result.money,1234);
  assert.equal(applied,1);
  console.log('Native restore parser and Telegram adapter tests passed');
})().catch(e=>{console.error(e);process.exitCode=1;});
"""
    subprocess.run(["node", "-"], input=harness+code+checks, text=True, encoding="utf-8", check=True)

def build(out):
    envelope = json.loads((ROOT / "telegram/baseline.json").read_bytes())
    payload = base64.b64decode(envelope["payload"], validate=True)
    verify_signature(public_key(), payload, base64.b64decode(envelope["signature"], validate=True))
    manifest = json.loads(payload)
    assert manifest["version"] == "0.42.11"
    source = (ROOT / "game-0.42.11.html").read_bytes()
    assert hashlib.sha256(source).hexdigest() == manifest["sha256"] == "11303310d840496cae04da7d6ef44ad9424d7f0768289bb007be46dfbfb3386c"
    source.decode("utf-8", errors="strict")
    heads = list(re.finditer(br"<head(?:\s[^>]*)?>", source, re.I))
    assert len(heads) == 1, "Expected a single HTML head"
    at = heads[0].end()
    # Android content:// viewers may not permit loading sibling JS files.
    # Embed the ranking UI so the local index.html is independently testable.
    ui = (ROOT / "telegram/player-ui.js").read_bytes()
    assert b"</script" not in ui.lower()
    injection = b'\n<script src="https://telegram.org/js/telegram-web-app.js" defer></script>\n<script src="./bridge.js" defer></script>\n<script>\n' + ui + b'\n</script>\n'
    # Reuse the signed game's actual parser and import flow without touching its release.
    anchor = b"function importSave(){"
    assert source.count(anchor) == 1, "Unexpected native import entry point"
    hook = """window.TelegramGameRestore=async function(file,apply){
  if(!window.Telegram?.WebApp?.initData)throw Error('Telegram required');
  if(!autoSaveReady||manualSaveBusy)throw Error('Збереження ще завантажується. Спробуйте знову.');
  if(!file||file.size>50*1024*1024)throw Error('Файл завеликий.');
  if(apply===true)return importProgressFile(file);
  parseImportedSave(await file.text());
};
""".encode("utf-8")
    patched = source.replace(anchor, hook + anchor, 1)
    assert patched.replace(hook, b"", 1) == source
    test_restore(patched)
    # Only a completed, newly landed catch is recorded; keep/release/sale never add it again.
    catch_anchor = b"s.pendingCatch=pending;s.caught++;if(f.permit!=='trash'){s.total+=w;s.records[f.id]=Math.max(s.records[f.id]||0,w)}"
    assert patched.count(catch_anchor) == 1
    catch_hook = b"try{window.TelegramLocalCatch?.(f,w,pending.xpAward)}catch(_){}"
    patched = patched.replace(catch_anchor, catch_anchor + catch_hook, 1)
    assert patched.count(catch_hook) == 1
    html = patched[:at] + injection + patched[at:]
    assert html[:at] + html[at+len(injection):] == patched
    out.mkdir(parents=True, exist_ok=False)
    (out / "index.html").write_bytes(html)
    (out / "bridge.js").write_bytes((ROOT / "telegram/bridge.js").read_bytes())
    (out / "player-ui.js").write_bytes((ROOT / "telegram/player-ui.js").read_bytes())
    assert b'class="homegrid"' in source, "Expected main menu grid"
    print("Telegram preview:", len(html), "bytes; native import adapter; original game assets preserved")

if __name__ == "__main__":
    build(Path(sys.argv[1]))
