"""Publish prerelease assets using Git Credential Manager without logging credentials."""
import hashlib
import json
import tomllib
import urllib.parse
from pathlib import Path
import subprocess
import urllib.request

PACKAGE_VERSION = tomllib.loads(Path('Cargo.toml').read_text())['package']['version']
VERSION = 'v' + PACKAGE_VERSION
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
    assets = [
        Path('dist') / f'Lab-Manager-{PACKAGE_VERSION}-windows-x64-setup.exe',
        Path('dist') / f'Lab-Manager-{PACKAGE_VERSION}-windows-x64-portable.zip',
        Path('dist/Lab-Manager-Prerelease.cer'),
        Path('dist/THIRD-PARTY-NOTICES.txt'),
        Path('dist/mobile/Lab-Manager-Android/Lab-Manager-0.1.0-android-test-signed.apk'),
        Path('dist/mobile/Lab-Manager-play-upload.aab'),
        Path('privacy-policy.html'), Path('terms-and-conditions.html'),
        Path('account-deletion.html'),
    ]
    # Validate every input before creating a remote release. Never sweep older
    # platform artifacts or private build/signing files into a new release.
    for path in assets:
        if not path.is_file():
            raise SystemExit(f'Missing release asset: {path}')
    staging = Path('dist') / VERSION
    staging.mkdir(parents=True, exist_ok=True)
    checksums = staging / 'SHA256SUMS.txt'
    checksums.write_text(''.join(
        f'{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.name}\n'
        for path in sorted(assets)
    ), encoding='ascii')
    assets.append(checksums)
    release = request(API + '/releases', {
        'tag_name': VERSION, 'target_commitish': subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip(),
        'name': f'Lab Manager {PACKAGE_VERSION} — Windows and Android', 'prerelease': True, 'draft': True,
        'body': Path('packaging/RELEASE_NOTES.md').read_text(encoding='utf-8'),
    })
    upload = release['upload_url'].split('{')[0]
    for path in sorted(assets):
        asset = request(upload + '?name=' + urllib.parse.quote(path.name), path.read_bytes(), 'application/octet-stream')
        print('Uploaded', asset['name'], flush=True)
    published = request(API + '/releases/' + str(release['id']), {'draft': False}, method='PATCH')
    print(published['html_url'])
