"""The parts of `gh` that publish_files.sh uses, with the releases kept in the folder $STAND_IN_GITHUB.
$STAND_IN_BREAKS names the kind of asset (.pack or .txt) whose upload breaks off halfway."""
import json
import os
import re
import subprocess
import sys
from pathlib import Path

folder = Path(os.environ['STAND_IN_GITHUB'])
kept = folder / 'releases.json'
state = json.loads(kept.read_text()) if kept.exists() else {'last': 0, 'releases': []}


def next_id():
    state['last'] += 1
    return {'id': state['last'], 'created_at': f"2026-12-27T{state['last']:06}", 'published_at': f"2026-12-27T{state['last']:06}"}


def file_of(asset):
    return folder / 'files' / asset['tag'] / asset['name']


def ask(words):
    address = next(word for word in words if word.startswith('repos/'))
    assets = [asset for release in state['releases'] for asset in release['assets']]
    if found := re.search(r'/releases/assets/(\d+)$', address):
        asset = next(asset for asset in assets if asset['id'] == int(found[1]))
        if asset['state'] != 'uploaded':
            sys.exit('gh: Not Found (HTTP 404)')
        sys.stdout.buffer.write(file_of(asset).read_bytes())
        return
    if found := re.search(r'/releases/(\d+)/assets', address):
        answer = next(release['assets'] for release in state['releases'] if release['id'] == int(found[1]))
    elif found := re.search(r'/releases/tags/(.+)$', address):
        answer = next(release for release in state['releases'] if release['tag_name'] == found[1])
    else:
        answer = state['releases']
    sys.exit(subprocess.run(['jq', '-r', words[words.index('--jq') + 1]], input=json.dumps(answer), text=True).returncode)


def change(action, tag, words):
    release = next((release for release in state['releases'] if release['tag_name'] == tag), None)
    if action == 'view':
        sys.exit(0 if release else 'release not found')
    if action == 'create':
        state['releases'].append({**next_id(), 'tag_name': tag, 'assets': []})
        (folder / 'files' / tag).mkdir(parents=True)
    if action == 'upload':
        source = Path(words[0])
        for old in [asset for asset in release['assets'] if asset['name'] == source.name]:
            release['assets'].remove(old)
            file_of(old).unlink(missing_ok=True)
        breaks = source.suffix == os.environ.get('STAND_IN_BREAKS')
        asset = {**next_id(), 'tag': tag, 'name': source.name, 'size': source.stat().st_size, 'state': 'starter' if breaks else 'uploaded'}
        release['assets'].append(asset)
        if not breaks:
            file_of(asset).write_bytes(source.read_bytes())
    kept.write_text(json.dumps(state))
    if action == 'upload' and breaks:
        sys.exit('HTTP 502')


if sys.argv[1] == 'api':
    ask(sys.argv[2:])
else:
    change(sys.argv[2], sys.argv[3], sys.argv[4:])
