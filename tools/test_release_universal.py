import base64
import hashlib
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

import release_universal as release


class ReleaseTest(unittest.TestCase):
    def test_synthetic_release_and_rejections(self):
        with tempfile.TemporaryDirectory() as d:
            root = Path(d)
            old_cwd = Path.cwd()
            os.chdir(root)
            try:
                work = root / "work"
                work.mkdir()
                keyfile = root / "test.pem"
                publicfile = root / "test.der"
                subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt",
                                "rsa_keygen_bits:2048", "-out", str(keyfile)],
                               check=True, capture_output=True)
                subprocess.run(["openssl", "pkey", "-in", str(keyfile), "-pubout",
                                "-outform", "DER", "-out", str(publicfile)], check=True)
                public = publicfile.read_bytes()
                key = keyfile.read_text()
                base = b"<html>test old</html>"
                html = b"<html>test new</html>"
                Path("game-1.2.3.html").write_bytes(base)
                original = dict(version="1.2.3", url=release.CHANNEL + "game-1.2.3.html",
                                sha256=release.sha(base), minShell=1)
                payload = json.dumps(original).encode()
                sig = release.sign_payload(payload, key)
                Path("update.json").write_text(json.dumps(dict(
                    payload=base64.b64encode(payload).decode(),
                    signature=base64.b64encode(sig).decode())))
                request = root / "next.json"
                archive = work / "candidate.zip"
                with ZipFile(archive, "w") as z:
                    z.writestr("game.html", html)
                    z.writestr("report.json", json.dumps(dict(
                        base="1.2.3", target="1.2.4", sha256=release.sha(html))))
                req = dict(base="1.2.3", target="1.2.4", run_id=1, artifact_id=2,
                           source_commit="a"*40, archive_sha256=release.sha(archive.read_bytes()),
                           notes="test release")
                request.write_text(json.dumps(req))
                (work / "request.json").write_bytes(request.read_bytes())
                with patch.object(release, "WORK", work), patch.object(release, "REQUEST", request), \
                     patch.object(release, "public_key", return_value=public):
                    self.assertEqual(release.current_manifest(public), original)
                    self.assertEqual(release.candidate(req), (html, release.sha(html)))
                    # Risk gate: identical HTML and source must receive explicit human approval.
                    with ZipFile(archive, "w") as z:
                        z.writestr("game.html", html)
                        z.writestr("report.json", json.dumps(dict(base="1.2.3", target="1.2.4",
                            sha256=release.sha(html), lab_required=True)))
                    risky = dict(req, archive_sha256=release.sha(archive.read_bytes()))
                    with self.assertRaises(SystemExit):
                        release.candidate(risky)
                    approval = dict(source_commit=req["source_commit"], html_sha256=release.sha(html), approved=True)
                    for invalid in (dict(approval, approved=False), dict(approval, source_commit="b"*40),
                                    dict(approval, html_sha256="0"*64)):
                        with self.assertRaises(SystemExit):
                            release.candidate(dict(risky, lab_approval=invalid))
                    self.assertEqual(release.candidate(dict(risky, lab_approval=approval)), (html, release.sha(html)))
                    # Restore ordinary release archive for the signing checks below.
                    with ZipFile(archive, "w") as z:
                        z.writestr("game.html", html)
                        z.writestr("report.json", json.dumps(dict(base="1.2.3", target="1.2.4", sha256=release.sha(html))))
                    req["archive_sha256"] = release.sha(archive.read_bytes())
                    request.write_text(json.dumps(req))
                    (work / "request.json").write_bytes(request.read_bytes())
                    with self.assertRaises(SystemExit):
                        release.candidate(dict(req, archive_sha256="0"*64))
                    with self.assertRaises(SystemExit):
                        release.check_target(dict(req, base="0.0.1"), original)
                    with patch.dict(os.environ, {"FISH_SIGNING_KEY": ""}):
                        with self.assertRaises(SystemExit):
                            release.sign()
                    self.assertFalse(Path("game-1.2.4.html").exists())
                    with patch.dict(os.environ, {"FISH_SIGNING_KEY": key}):
                        release.sign()
                    self.assertEqual(Path("game-1.2.4.html").read_bytes(), html)
                    published = release.current_manifest(public)
                    self.assertEqual(published["version"], "1.2.4")
                    self.assertEqual(published["minShell"], 1)
                    with self.assertRaises(SystemExit):
                        release.check_target(req, published)
            finally:
                os.chdir(old_cwd)


if __name__ == "__main__":
    unittest.main()
