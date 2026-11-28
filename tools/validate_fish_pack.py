#!/usr/bin/env python3
"""Read-only validation of Ukrainian Fishing texture packages. Requires Pillow."""
import argparse, base64, hashlib, io, json, re
from pathlib import Path
from PIL import Image

def require(condition, message):
    if not condition:
        raise ValueError(message)

def version(value):
    require(isinstance(value, str) and re.fullmatch(r'\d+\.\d+\.\d+', value), 'Invalid version')
    return tuple(map(int, value.split('.')))

def validate_image(uri, size, label):
    prefix = 'data:image/webp;base64,'
    require(isinstance(uri, str) and uri.startswith(prefix), f'{label}: not WebP data URI')
    raw = base64.b64decode(uri[len(prefix):], validate=True)
    with Image.open(io.BytesIO(raw)) as im:
        require(im.format == 'WEBP' and im.mode == 'RGBA' and im.size == size, f'{label}: unexpected image format or dimensions')
        im.load()
        alpha = im.getchannel('A')
        require(alpha.getextrema() == (0, 255), f'{label}: invalid alpha range')
        x1,y1,x2,y2 = alpha.getbbox()
        require(x1 > 0 and y1 > 0 and x2 < im.width and y2 < im.height, f'{label}: clipped silhouette')
        require(alpha.histogram()[0] > .25 * im.width * im.height, f'{label}: insufficient transparency')
    return hashlib.sha256(raw).hexdigest()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('package', type=Path)
    p.add_argument('--catalog', type=Path, required=True)
    p.add_argument('--base-version', required=True)
    p.add_argument('--sha256')
    args = p.parse_args()
    raw = args.package.read_bytes()
    digest = hashlib.sha256(raw).hexdigest()
    if args.sha256:
        require(digest == args.sha256.lower(), 'Package checksum mismatch')
    data = json.loads(raw)
    require(data['base_version'] == args.base_version, 'Unexpected base version')
    require(version(data['version']) > version(args.base_version), 'Target version must be newer')
    catalog = json.loads(args.catalog.read_text(encoding='utf-8'))
    names = {f"f{r['id']}":r['name'] for r in catalog}
    require(len(names) == len(catalog), 'Duplicate catalogue IDs')
    assets = data['assets']
    require(isinstance(assets, list) and 0 < len(assets) <= len(names), 'Invalid number of assets')
    seen, full_hashes, thumb_hashes = set(), set(), set()
    for a in assets:
        k = a['key']
        require(k in names and k not in seen, f'{k}: unknown or repeated ID')
        require(a['name'] == names[k], f'{k}: name does not match catalogue')
        require((a['w'],a['h']) == (1280,960), f'{k}: incorrect metadata dimensions')
        require(isinstance(a.get('credit'),dict) and a['credit'].get('source'), f'{k}: missing source credit')
        full = validate_image(a['src'], (1280,960), k+' full')
        thumb = validate_image(a['thumb'], (240,180), k+' thumbnail')
        require(full not in full_hashes and thumb not in thumb_hashes, f'{k}: duplicate image')
        seen.add(k); full_hashes.add(full); thumb_hashes.add(thumb)
        print(f'PASS {k} {a["name"]}')
    print(f'PASS {len(seen)} assets; {args.base_version} -> {data["version"]}; SHA256 {digest}')

if __name__ == '__main__':
    main()
