"""Build an unsigned, isolated Telegram web preview from the exact stable game."""
import base64
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from release_universal import public_key, verify_signature

def build(out):
    envelope = json.loads((ROOT / "update.json").read_bytes())
    payload = base64.b64decode(envelope["payload"], validate=True)
    verify_signature(public_key(), payload, base64.b64decode(envelope["signature"], validate=True))
    manifest = json.loads(payload)
    assert manifest["version"] == "0.42.8"
    source = (ROOT / "game-0.42.8.html").read_bytes()
    assert hashlib.sha256(source).hexdigest() == manifest["sha256"] == "f6cd145b364e15809336731fb99f0932ffae77cf206713680c6b996ba73d7536"
    source.decode("utf-8", errors="strict")
    heads = list(re.finditer(br"<head(?:\s[^>]*)?>", source, re.I))
    assert len(heads) == 1, "Expected a single HTML head"
    at = heads[0].end()
    injection = b'\n<script src="https://telegram.org/js/telegram-web-app.js" defer></script>\n<script src="./bridge.js" defer></script>\n<script src="./player-ui.js" defer></script>\n'
    html = source[:at] + injection + source[at:]
    assert html[:at] + html[at+len(injection):] == source
    out.mkdir(parents=True, exist_ok=False)
    (out / "index.html").write_bytes(html)
    (out / "bridge.js").write_bytes((ROOT / "telegram/bridge.js").read_bytes())
    (out / "player-ui.js").write_bytes((ROOT / "telegram/player-ui.js").read_bytes())
    assert b'class="homegrid"' in source, "Expected main menu grid"
    print("Telegram preview:", len(html), "bytes; unchanged original game and assets")

if __name__ == "__main__":
    build(Path(sys.argv[1]))
