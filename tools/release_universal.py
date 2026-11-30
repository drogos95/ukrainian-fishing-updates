"""Verify a tested release candidate; sign only in the authorized publish job."""
import base64
import hashlib
import io
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path
from zipfile import ZipFile

REPO = "drogos95/ukrainian-fishing-updates"
CHANNEL = "https://raw.githubusercontent.com/" + REPO + "/main/"
REQUEST = Path("release/next.json")
WORK = Path(os.environ["RUNNER_TEMP"]) / "universal-release"
VERSION = re.compile(r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)")
HEX = re.compile(r"[0-9a-f]{64}")
COMMIT = re.compile(r"[0-9a-f]{40}")


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def version(value):
    require(isinstance(value, str) and VERSION.fullmatch(value), "Invalid version.")
    return tuple(map(int, value.split(".")))


def public_key():
    return base64.b64decode(Path("tools/update-public-key.b64").read_text().strip(), validate=True)


def verify_signature(key, payload, signature):
    with tempfile.TemporaryDirectory() as d:
        p = Path(d)
        (p / "pub.der").write_bytes(key)
        (p / "payload").write_bytes(payload)
        (p / "sig").write_bytes(signature)
        subprocess.run(["openssl", "dgst", "-sha256", "-verify", str(p / "pub.der"),
                        "-keyform", "DER", "-signature", str(p / "sig"),
                        str(p / "payload")], check=True)


def current_manifest(key):
    envelope = json.loads(Path("update.json").read_bytes())
    payload = base64.b64decode(envelope["payload"], validate=True)
    verify_signature(key, payload, base64.b64decode(envelope["signature"], validate=True))
    current = json.loads(payload)
    version(current["version"])
    file = "game-" + current["version"] + ".html"
    require(current["url"] == CHANNEL + file and HEX.fullmatch(current["sha256"]),
            "Invalid live manifest.")
    require(sha(Path(file).read_bytes()) == current["sha256"], "Live HTML checksum mismatch.")
    return current


def request_data():
    raw = REQUEST.read_bytes()
    req = json.loads(raw)
    fields = {"base", "target", "run_id", "artifact_id", "source_commit", "archive_sha256", "notes"}
    require(set(req) in (fields, fields | {"lab_approval"}), "Unexpected request fields.")
    if "lab_approval" in req:
        require(isinstance(req["lab_approval"], dict) and set(req["lab_approval"]) ==
                {"source_commit", "html_sha256", "approved"}, "Invalid lab approval fields.")
    require(version(req["target"]) > version(req["base"]), "Version must increase.")
    require(all(type(req[x]) is int and req[x] > 0 for x in ("run_id", "artifact_id")),
            "Invalid Actions identifiers.")
    require(isinstance(req["source_commit"], str) and COMMIT.fullmatch(req["source_commit"]),
            "Invalid source commit.")
    require(isinstance(req["archive_sha256"], str) and HEX.fullmatch(req["archive_sha256"]),
            "Invalid archive checksum.")
    require(isinstance(req["notes"], str) and 0 < len(req["notes"]) <= 2000, "Invalid notes.")
    return raw, req


def api(endpoint):
    return json.loads(subprocess.check_output(["gh", "api", endpoint]))


def download_candidate(req):
    prefix = "repos/" + REPO
    run = api(f"{prefix}/actions/runs/{req['run_id']}")
    require(run["status"] == "completed" and run["conclusion"] == "success"
            and run["head_branch"] == "main"
            and run["path"] == ".github/workflows/test-fish-candidate.yml"
            and run["head_sha"] == req["source_commit"],
            "Candidate must come from a successful main-branch test run.")
    art = api(f"{prefix}/actions/artifacts/{req['artifact_id']}")
    require(art["workflow_run"]["id"] == req["run_id"] and not art["expired"]
            and art["name"] == "unsigned-fish-test-candidate",
            "Wrong or expired test artifact.")
    previous = api(f"{prefix}/contents/update.json?ref={req['source_commit']}")
    require(json.loads(base64.b64decode(previous["content"])) ==
            json.loads(Path("update.json").read_bytes()),
            "The tested source used a different signed baseline.")
    endpoint = f"https://api.github.com/{prefix}/actions/artifacts/{req['artifact_id']}/zip"
    subprocess.run(["curl", "--fail", "--silent", "--show-error", "--location", "--retry", "3",
                    "--header", "Authorization: Bearer " + os.environ["GH_TOKEN"],
                    "--output", str(WORK / "candidate.zip"), endpoint], check=True)


def candidate(req):
    data = (WORK / "candidate.zip").read_bytes()
    require(sha(data) == req["archive_sha256"], "Candidate ZIP checksum mismatch.")
    with ZipFile(io.BytesIO(data)) as archive:
        require(sorted(archive.namelist()) == ["game.html", "report.json"],
                "Unexpected candidate archive members.")
        report = json.loads(archive.read("report.json"))
        html = archive.read("game.html")
    digest = sha(html)
    require(report["base"] == req["base"] and report["target"] == req["target"]
            and report["sha256"] == digest, "Candidate does not match test report.")
    require(type(report.get("lab_required", False)) is bool, "Invalid lab requirement.")
    if report.get("lab_required", False) or "lab_approval" in req:
        approval = req.get("lab_approval")
        require(isinstance(approval, dict) and approval.get("approved") is True
                and approval.get("source_commit") == req["source_commit"]
                and approval.get("html_sha256") == digest,
                "Risky candidate requires explicit laboratory approval of this exact build.")
    return html, digest


def check_target(req, current):
    require(req["base"] == current["version"], "Stale release request.")
    require(not Path("game-" + req["target"] + ".html").exists(), "Target file already exists.")


def output_ready(ready):
    with open(os.environ["GITHUB_OUTPUT"], "a") as output:
        output.write("ready=" + ("true" if ready else "false") + "\n")


def verify():
    current = current_manifest(public_key())
    if not REQUEST.exists():
        print("Live baseline verified; no release request.")
        output_ready(False)
        return
    raw, req = request_data()
    if req["target"] == current["version"]:
        print("Requested version already published.")
        output_ready(False)
        return
    check_target(req, current)
    WORK.mkdir(parents=True, exist_ok=False)
    download_candidate(req)
    _, digest = candidate(req)
    (WORK / "request.json").write_bytes(raw)
    print(f"Verified candidate {req['target']}, HTML SHA-256 {digest}.")
    output_ready(True)


def sign_payload(payload, key):
    with tempfile.TemporaryDirectory() as d:
        p = Path(d) / "payload"
        p.write_bytes(payload)
        result = subprocess.run(["openssl", "dgst", "-sha256", "-sign", "/dev/stdin",
                                 "-passin", "pass:", str(p)],
                                input=(key + "\n").encode(), capture_output=True)
        require(result.returncode == 0, "OpenSSL signing failed.")
        return result.stdout


def sign():
    key = os.environ.pop("FISH_SIGNING_KEY", "").strip()
    require(bool(key), "Existing signing secret is required.")
    public = public_key()
    current = current_manifest(public)
    raw, req = request_data()
    require(raw == (WORK / "request.json").read_bytes(), "Release request changed after verification.")
    check_target(req, current)
    html, digest = candidate(req)
    filename = "game-" + req["target"] + ".html"
    manifest = dict(current, version=req["target"], url=CHANNEL + filename,
                    sha256=digest, notes=req["notes"])
    payload = json.dumps(manifest, ensure_ascii=False, separators=(",", ":")).encode()
    signature = sign_payload(payload, key)
    verify_signature(public, payload, signature)
    with open(filename, "xb") as output:
        output.write(html)
    envelope = {"payload": base64.b64encode(payload).decode(),
                "signature": base64.b64encode(signature).decode()}
    Path("update.json").write_text(json.dumps(envelope, indent=2) + "\n", encoding="utf-8")
    print(f"Signed and verified {req['target']}.")


if __name__ == "__main__":
    require(len(sys.argv) == 2 and sys.argv[1] in ("verify", "sign"), "Expected verify or sign.")
    {"verify": verify, "sign": sign}[sys.argv[1]]()
