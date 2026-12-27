"""Writes the downloads that take a PC with an older setup to this version; installer/GetChanges.ps1 reads them.
Upload the pack before the .txt. How it works: docs/MAINTAINING.md, "What an update downloads"."""
import argparse
import hashlib
import io
import re
import subprocess
import sys
import zipfile
import zlib
from collections import defaultdict
from pathlib import Path
from typing import NamedTuple

FIRST_LINE = 'rvfriends-files 1'
SMALL_PACK = 256 * 1024
VERSION = re.compile(r'[0-9]+(\.[0-9]+)+')
NAME_WINDOWS_REFUSES = re.compile(
    r'[\x00-\x1f<>:"\\|?*]|(^|/)(/|$)|[. ](/|$)|(^|/)(con|prn|aux|nul|conin\$|conout\$|com[0-9\xb9\xb2\xb3]|lpt[0-9\xb9\xb2\xb3])[ .]*([./]|$)',
    re.IGNORECASE)


class Place(NamedTuple):
    pack: str
    offset: int
    stored: int


def zip_of_commit(repo, commit):
    # The same command makes GitHub's zip, so .gitattributes and the size come out as a friend's PC would get them.
    return subprocess.run(['git', '-C', repo, '-c', 'core.autocrlf=false', 'archive', '--format=zip', commit],
                          check=True, stdout=subprocess.PIPE).stdout


def read_files(zipped):
    files = {}
    seen = set()
    with zipfile.ZipFile(io.BytesIO(zipped)) as archive:
        for entry in archive.infolist():
            if entry.is_dir():
                continue
            path = entry.filename
            is_link = (entry.external_attr >> 16) & 0o170000 == 0o120000
            if is_link or NAME_WINDOWS_REFUSES.search(path) or path.lower() in seen:
                sys.exit(f'Windows cannot hold this file as it is: {path!r}')
            seen.add(path.lower())
            files[path] = archive.read(entry)
    return files


def places_in(list_file):
    body, _, last_line = list_file.read_bytes().decode('utf-8').rpartition('end ')
    if last_line.strip() != hashlib.sha256(body.encode('utf-8')).hexdigest():
        sys.exit(f'{list_file} is not a whole list of changes')
    lines = body.split('\n')
    if lines[0] != FIRST_LINE:
        sys.exit(f'{list_file} is of another kind: {lines[0]}')
    packs = [line.split(' ')[1] for line in lines if line.startswith('pack ')]
    places = {}
    for line in lines:
        if line.startswith('file '):
            _, digest, _, pack, offset, stored, _ = line.split(' ', 6)
            places[digest] = Place(packs[int(pack)], int(offset), int(stored))
    return places


def pack_form(content):
    squeezer = zlib.compressobj(9, zlib.DEFLATED, -15)
    deflated = squeezer.compress(content) + squeezer.flush()
    return deflated if len(deflated) < len(content) else content


def pieces_to_pack(contents, places):
    """New contents come first, then those of older packs that are small next to them: a PC far behind needs few packs."""
    pieces = {digest: pack_form(content) for digest, content in contents.items() if digest not in places}
    if not pieces:
        return pieces
    held = defaultdict(list)
    for digest in contents.keys() & places.keys():
        held[places[digest].pack].append(digest)
    size_held = {pack: sum(places[digest].stored for digest in held[pack]) for pack in held}
    size_taken = sum(map(len, pieces.values()))
    taken = set()
    for pack in sorted(held, key=size_held.get):
        if size_held[pack] > max(SMALL_PACK, 2 * size_taken):
            break
        taken.update(held[pack])
        size_taken += size_held[pack]
    pieces.update({digest: pack_form(content) for digest, content in contents.items() if digest in taken})
    return pieces


def build_list(version, whole, files, places):
    packs = sorted({place.pack for place in places.values()})
    lines = [FIRST_LINE, f'version {version}', f'whole {whole}']
    lines += [f'pack {pack}' for pack in packs]
    for path, content in files.items():
        digest = hashlib.sha256(content).hexdigest()
        place = places[digest]
        lines.append(f'file {digest} {len(content)} {packs.index(place.pack)} {place.offset} {place.stored} {path}')
    body = ('\n'.join(lines) + '\n').encode('utf-8')
    return body + f'end {hashlib.sha256(body).hexdigest()}\n'.encode()


def publish(out, repo, commit, before):
    zipped = zip_of_commit(repo, commit)
    files = read_files(zipped)
    version = files.get('version.txt', b'').decode('utf-8-sig', 'replace').strip()
    if not VERSION.fullmatch(version):
        sys.exit(f'version.txt holds no version: {version!r}')
    tag = 'files-' + version.rpartition('.')[0]
    folder = Path(out, tag)
    folder.mkdir(parents=True, exist_ok=True)

    places = places_in(before) if before else {}
    contents = {hashlib.sha256(content).hexdigest(): content for content in files.values()}
    pieces = pieces_to_pack(contents, places)
    places = {digest: place for digest, place in places.items() if digest in contents}
    if pieces:
        packed = b''.join(pieces.values())
        name = f'{version}-{hashlib.sha256(packed).hexdigest()[:12]}.pack'
        (folder / name).write_bytes(packed)
        offset = 0
        for digest, piece in pieces.items():
            places[digest] = Place(f'{tag}/{name}', offset, len(piece))
            offset += len(piece)
    (folder / f'{version}.txt').write_bytes(build_list(version, len(zipped), files, places))
    return tag


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('out', metavar='OUT')
    parser.add_argument('--before', metavar='FILE', type=Path, help='<version>.txt of the last published version')
    parser.add_argument('--repo', metavar='DIR', default='.')
    parser.add_argument('--commit', metavar='C', default='HEAD')
    given = parser.parse_args()
    print(publish(given.out, given.repo, given.commit, given.before))
