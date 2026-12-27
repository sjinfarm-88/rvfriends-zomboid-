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
MOST_BYTES_IN_A_PACK = 1_900_000_000  # GitHub refuses a release file of 2 GiB: https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases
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


def check_paths(paths):
    seen = set()
    for path in paths:
        if NAME_WINDOWS_REFUSES.search(path) or path.lower() in seen:
            sys.exit(f'Windows cannot hold this file as it is: {path!r}')
        seen.add(path.lower())


def read_files(zipped):
    with zipfile.ZipFile(io.BytesIO(zipped)) as archive:
        entries = [entry for entry in archive.infolist() if not entry.is_dir()]
        links = [entry.filename for entry in entries if (entry.external_attr >> 16) & 0o170000 == 0o120000]
        if links:
            sys.exit(f'A link does not work on Windows: {links[0]!r}')
        check_paths(entry.filename for entry in entries)
        return {entry.filename: archive.read(entry) for entry in entries}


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


def write_packs(folder, prefix, pieces):
    folder.mkdir(parents=True, exist_ok=True)
    groups, size = [], 0
    for digest, piece in pieces.items():
        if not groups or size + len(piece) > MOST_BYTES_IN_A_PACK:
            groups.append({})
            size = 0
        groups[-1][digest] = piece
        size += len(piece)
    places = {}
    for group in groups:
        packed = b''.join(group.values())
        name = f'{prefix}-{hashlib.sha256(packed).hexdigest()[:12]}.pack'
        (folder / name).write_bytes(packed)
        offset = 0
        for digest, piece in group.items():
            places[digest] = Place(f'{folder.name}/{name}', offset, len(piece))
            offset += len(piece)
    return places


def build_list(about, files, places):
    packs = sorted({place.pack for place in places.values()})
    lines = [FIRST_LINE, *about]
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

    places = places_in(before) if before else {}
    contents = {hashlib.sha256(content).hexdigest(): content for content in files.values()}
    pieces = pieces_to_pack(contents, places)
    places = {digest: place for digest, place in places.items() if digest in contents}
    places.update(write_packs(folder, version, pieces))
    (folder / f'{version}.txt').write_bytes(build_list([f'version {version}', f'whole {len(zipped)}'], files, places))
    return tag


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('out', metavar='OUT')
    parser.add_argument('--before', metavar='FILE', type=Path, help='<version>.txt of the last published version')
    parser.add_argument('--repo', metavar='DIR', default='.')
    parser.add_argument('--commit', metavar='C', default='HEAD')
    given = parser.parse_args()
    print(publish(given.out, given.repo, given.commit, given.before))
