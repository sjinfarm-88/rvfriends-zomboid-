"""Packs the big models of one mod for release files; the setup fetches them with installer/GetChanges.ps1 -Models.
Upload the packs, then put the list into installer/models/<mod>.txt. How it works: docs/MAINTAINING.md, "Big models"."""
import argparse
import hashlib
import re
import sys
from pathlib import Path

from changed_files import build_list, check_paths, pieces_to_pack, places_in, write_packs


def read_folder(folder):
    files = {path.relative_to(folder).as_posix(): path.read_bytes() for path in sorted(folder.rglob('*')) if path.is_file()}
    if not files:
        sys.exit(f'{folder} holds no files')
    check_paths(files)
    return files


def pack_models(out, mod, folder, number, source, before):
    files = read_folder(folder)
    contents = {hashlib.sha256(content).hexdigest(): content for content in files.values()}
    known = places_in(before) if before else {}
    places = {digest: place for digest, place in known.items() if digest in contents}
    release = Path(out, f'models-{number}')
    places.update(write_packs(release, mod, pieces_to_pack(contents, places)))
    made = release / f'{mod}.txt'
    made.write_bytes(build_list([f'from {source}'], files, places))
    return made


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('out', metavar='OUT')
    parser.add_argument('folder', metavar='FOLDER', type=Path, help="the mod's folder with its big files only, laid out as in the mod")
    parser.add_argument('--number', required=True, help='of the release, models-<number>')
    parser.add_argument('--repository', required=True, metavar='OWNER/NAME', help='whose releases hold the packs')
    parser.add_argument('--before', metavar='FILE', type=Path, help="the mod's list of the last release")
    given = parser.parse_args()
    if not re.fullmatch(r'[0-9]+(\.[0-9]+)*', given.number):
        parser.error('--number takes digits and dots')
    source = f'https://github.com/{given.repository}/releases/download'
    print(pack_models(given.out, given.folder.resolve().name, given.folder, given.number, source, given.before))
