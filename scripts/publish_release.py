"""Publish prerelease assets using Git Credential Manager without logging credentials."""
import json
from pathlib import Path
import subprocess
import urllib.request

VERSION = 'v0.1.0-alpha.3'
API = 'https://api.github.com/repos/exenreco/Lab-Manager'

def credentials():
    result = subprocess.run(['git', 'credential', 'fill'], input='protocol=https\nhost=github.com\n\n', capture_output=True, text=True, check=True)
    fields = dict(line.split('=', 1) for line in result.stdout.splitlines() if '=' in line)
    return fields['password']

token = credentials()

def request(url, body=None, content_type='application/json', method=None):
    data = json.dumps(body).encode() if isinstance(body, dict) else body
    req = urllib.request.Request(url, data=data, method=method, headers={
        'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.github+json',
        'User-Agent': 'Lab-Manager-Release', 'Content-Type': content_type,
    })
    with urllib.request.urlopen(req, timeout=180) as response:
        return json.load(response)

if __name__ == '__main__':
    import sys
    if '--inspect' in sys.argv:
        print(json.dumps(request(API + '/releases'), indent=2))
        raise SystemExit()
    release = request(API + '/releases', {
        'tag_name': VERSION, 'target_commitish': subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip(),
        'name': 'Lab Manager 0.1.0 Alpha 1 — Windows', 'prerelease': True, 'draft': True,
        'body': Path('packaging/RELEASE_NOTES.md').read_text(encoding='utf-8'),
    })
    upload = release['upload_url'].split('{')[0]
    assets = [p for p in Path('dist').iterdir() if p.is_file() and ('alpha.3' in p.name or p.name in ['SHA256SUMS.txt', 'Lab-Manager-Prerelease.cer', 'THIRD-PARTY-NOTICES.txt'])]
    for folder in [Path('dist/mobile'), Path('dist/native')]:
        for manifest in folder.rglob('SHA256SUMS-*.txt'):
            assets.append(manifest)
            for line in manifest.read_text().splitlines():
                _, name = line.split('  ', 1)
                assets.append(manifest.parent / name)
    assets += [Path('privacy-policy.html'), Path('terms-and-conditions.html')]
    for path in sorted(assets):
        asset = request(upload + '?name=' + path.name, path.read_bytes(), 'application/octet-stream')
        print('Uploaded', asset['name'], flush=True)
    published = request(API + '/releases/' + str(release['id']), {'draft': False}, method='PATCH')
    print(published['html_url'])
