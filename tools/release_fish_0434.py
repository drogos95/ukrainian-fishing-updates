import argparse
import base64
import hashlib
import io
import json
import os
import re
import subprocess
import tempfile
from pathlib import Path
from zipfile import ZipFile


BASE_VERSION = "0.40.33"
VERSION = "0.40.34"
CHANNEL_URL = "https://raw.githubusercontent.com/drogos95/ukrainian-fishing-updates/main/"
ARCHIVE_SHA256 = "d1a945e49738a1a3fa3470ca19e862ec7e926b2dae4a3db3ab0199e6b0fcd761"
NOTES = (
    "Оновлено зображення синця, чебачка амурського, сомика американського та бичка-гонця. "
    "71 із 103 зображень у HD. Додано перепродаж спорядження за 50% стандартної ціни."
)


def verify_signature(public_key, payload, signature):
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        public_path = root / "public.der"
        payload_path = root / "payload"
        signature_path = root / "signature"
        public_path.write_bytes(public_key)
        payload_path.write_bytes(payload)
        signature_path.write_bytes(signature)
        result = subprocess.run(
            ["openssl", "dgst", "-sha256", "-verify", str(public_path), "-keyform", "DER",
             "-signature", str(signature_path), str(payload_path)],
            capture_output=True,
        )
    if result.returncode != 0:
        raise SystemExit("Update manifest signature verification failed.")


def read_candidate(archive_path):
    archive_bytes = archive_path.read_bytes()
    if hashlib.sha256(archive_bytes).hexdigest() != ARCHIVE_SHA256:
        raise SystemExit("Candidate ZIP does not match the recorded SHA-256.")
    with ZipFile(io.BytesIO(archive_bytes)) as archive:
        if sorted(archive.namelist()) != ["game.html", "report.json"]:
            raise SystemExit("Candidate ZIP has unexpected files.")
        report = json.loads(archive.read("report.json"))
        html = archive.read("game.html")
    digest = hashlib.sha256(html).hexdigest()
    if report["base"] != BASE_VERSION or report["target"] != VERSION or report["sha256"] != digest:
        raise SystemExit("Candidate HTML does not match the tested version and SHA-256 in the report.")
    return html, digest


def read_current_manifest(manifest_path, public_key):
    envelope = json.loads(manifest_path.read_bytes())
    payload = base64.b64decode(envelope["payload"], validate=True)
    signature = base64.b64decode(envelope["signature"], validate=True)
    verify_signature(public_key, payload, signature)
    current = json.loads(payload)
    base_filename = f"game-{BASE_VERSION}.html"
    if current["version"] != BASE_VERSION or current["url"] != CHANNEL_URL + base_filename:
        raise SystemExit(f"Expected live update {BASE_VERSION} on the current channel.")
    if hashlib.sha256(Path(base_filename).read_bytes()).hexdigest() != current["sha256"]:
        raise SystemExit("The current live HTML does not match its signed SHA-256.")
    return current


def sign_payload(payload, key):
    with tempfile.TemporaryDirectory() as directory:
        payload_path = Path(directory) / "payload"
        payload_path.write_bytes(payload)
        result = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", "/dev/stdin", "-passin", "pass:", str(payload_path)],
            input=(key + "\n").encode(),
            capture_output=True,
        )
    if result.returncode != 0:
        raise SystemExit("OpenSSL could not sign the update manifest.")
    return result.stdout


def main():
    parser = argparse.ArgumentParser(description=f"Verify the {VERSION} release candidate.")
    parser.add_argument("archive", type=Path)
    parser.add_argument("--sign", action="store_true", help="Write the signed manifest and tested HTML.")
    args = parser.parse_args()

    key = os.environ.pop("FISH_SIGNING_KEY", "").strip()
    if args.sign and not key:
        raise SystemExit("FISH_SIGNING_KEY is required for signing.")

    html, digest = read_candidate(args.archive)
    # Use the same trusted public key as the existing Android update workflows.
    reference = Path(".github/workflows/fix-hd-fish-0403.yml").read_text()
    public = re.search(r"public\s*=\s*base64.b64decode\('([^']+)'", reference)
    if not public:
        raise SystemExit("The existing update verification key was not found.")
    public_key = base64.b64decode(public.group(1), validate=True)
    manifest_path = Path("update.json")
    current = read_current_manifest(manifest_path, public_key)
    target = Path(f"game-{VERSION}.html")
    if target.exists():
        raise SystemExit(f"{target} already exists.")
    print(f"Verified candidate {VERSION} (SHA-256 {digest}) and live update {BASE_VERSION}.")
    if not args.sign:
        return

    manifest = dict(current, version=VERSION, url=CHANNEL_URL + target.name, sha256=digest, notes=NOTES)
    payload = json.dumps(manifest, ensure_ascii=False, separators=(",", ":")).encode()
    signature = sign_payload(payload, key)
    verify_signature(public_key, payload, signature)
    envelope = {
        "payload": base64.b64encode(payload).decode(),
        "signature": base64.b64encode(signature).decode(),
    }
    with target.open("xb") as output:
        output.write(html)
    manifest_path.write_text(json.dumps(envelope, indent=2) + "\n", encoding="utf-8")
    print(f"Signed and verified the {VERSION} update manifest.")


if __name__ == "__main__":
    main()
