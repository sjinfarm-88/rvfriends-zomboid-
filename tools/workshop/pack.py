#!/usr/bin/env python3
"""Checks that each Workshop pack in packs.json works alone, and builds its upload folder."""
import argparse
import hashlib
import json
import re
import shutil
import struct
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MODEL_LISTS = HERE.parent.parent / 'installer' / 'models'
DESCRIPTION_LIMIT = 8000
PRIVATE_WORDS = re.compile(r"RV ?Friends|Trevor|not on the Workshop|our mod list", re.I)
CODE = {'.lua', '.txt', '.java'}


class Mod:
    def __init__(self, info):
        self.folder = info.parent.parent
        self.version = info.parent
        self.info = info.read_text(encoding='utf-8-sig')
        self.id = self.value('id')
        self.source = None
        self.models = {}
        self.models_folder = None

    def value(self, key):
        found = re.search(rf'(?m)^{key}=(.*?)\s*$', self.info)
        return found.group(1) if found else ''

    @property
    def requires(self):
        return [part.strip().lstrip('\\') for part in self.value('require').split(',') if part.strip()]

    def files(self, *suffixes):
        return [p for p in self.version.rglob('*') if p.suffix.lower() in suffixes and p.is_file()]

    def text(self, *suffixes):
        return '\n'.join(p.read_text(encoding='utf-8', errors='replace') for p in self.files(*suffixes))

    def lua_names(self):
        names = set()
        for path in self.files('.lua'):
            parts = path.relative_to(self.version).parts
            if parts[:2] == ('media', 'lua') and len(parts) > 3:
                names.add('/'.join(parts[3:])[:-4].lower())
        return names

    def lua_wanted(self):
        """Each Lua file asked for with require, and the text above it."""
        for path in self.files('.lua'):
            text = path.read_text(encoding='utf-8', errors='replace')
            for found in re.finditer(r'''require\s*\(?\s*["']([^"']+)["']''', text):
                yield found.group(1).lower(), text[:found.start()]

    def item_modules(self):
        scripts = '\n'.join(p.read_text(encoding='utf-8', errors='replace') for p in self.files('.txt')
                            if 'scripts' in p.parts)
        return set(re.findall(r'(?m)^\s*module\s+(\w+)', scripts)) - {'Base'}


def find_mods(folders):
    mods = {}
    for folder in folders:
        for info in sorted(Path(folder).glob('**/42/mod.info')):
            mod = Mod(info)
            mods[mod.id] = mod
    return mods


def add_models(mods, lists, folder=None):
    """Names the big files a mod keeps in RVF-Models, from its list, and where a copy of them lies."""
    for mod in mods.values():
        listed = Path(lists) / f'{mod.folder.name}.txt'
        if listed.is_file():
            lines = [line.split(' ', 6) for line in listed.read_text(encoding='utf-8').split('\n') if line.startswith('file ')]
            mod.models = {path: digest for _, digest, *_, path in lines}
            mod.models_folder = Path(folder) / mod.folder.name if folder else None


def check_models(mod):
    if not mod.models:
        return []
    if not mod.models_folder:
        return [f'{mod.id} keeps {len(mod.models)} files in RVF-Models: name a copy of it with --models']
    wrong = [path for path, digest in mod.models.items() if not (mod.models_folder / path).is_file()
             or hashlib.sha256((mod.models_folder / path).read_bytes()).hexdigest() != digest]
    return [f'{mod.id}: {len(wrong)} files in {mod.models_folder} are missing or of another version, such as {wrong[0]}'] if wrong else []


def check_mod(mod, pack, mods, viewpoint_optional):
    allowed = set(pack['mods']) | set(pack['outside'])
    errors, notes = check_models(mod), []
    for needed in mod.requires:
        if needed not in allowed:
            errors.append(f'{mod.id} needs {needed}, which is not in this pack')

    own_lua = mod.lua_names()
    for name, above in sorted(mod.lua_wanted()):
        for other in mods.values():
            if name in own_lua or other.id in allowed or name not in other.lua_names():
                continue
            leaves_first = re.search(rf'''(?m)^if .*\bnot\b.*["']{other.id}["'].*\breturn\b''', above)
            error = f'{mod.id} loads the Lua file {name}, which only {other.id} has'
            if not leaves_first and error not in errors:
                errors.append(error)

    code = mod.text(*CODE)
    for other in mods.values():
        if other.id in allowed:
            continue
        for module in other.item_modules() - mod.item_modules():
            if re.search(rf'\b{module}\.[A-Z]\w+', code):
                notes.append(f"{mod.id} names things of {other.id} ({module}.*): make sure it runs without them")
        if re.search(rf'''["']{other.id}["']''', code):
            notes.append(f'{mod.id} looks for {other.id}: make sure it runs without it')

    java = mod.text('.java')
    if mod.source:
        java += '\n'.join(p.read_text(encoding='utf-8', errors='replace') for p in mod.source.rglob('*.java'))
    jars = mod.files('.jar')
    if jars and not java:
        errors.append(f'{mod.id} has a jar without its source')
    if jars and 'ZombieBuddy' not in mod.requires:
        notes.append(f'{mod.id} has a jar but does not require ZombieBuddy')
    if re.search(r'(?m)^import (static )?viewpoint\.', java) and 'Viewpoint' not in mod.requires:
        line = f'{mod.id} uses Viewpoint without requiring it'
        (notes if mod.id in viewpoint_optional else errors).append(line)

    description = mod.value('description')
    for name in sorted((other.value('name') for other in mods.values()), key=len, reverse=True):
        description = description.replace(name, '')
    words = sorted({w.strip() for w in PRIVATE_WORDS.findall(description)})
    if words:
        errors.append(f"{mod.id}'s mod.info is written for friends ({', '.join(words)})")
    return errors, notes


def png_size(path):
    head = path.read_bytes()[:24]
    return struct.unpack('>II', head[16:24]) if head[:8] == b'\x89PNG\r\n\x1a\n' else None


def check_pack(pack, mods, viewpoint_optional=()):
    errors, notes = [], []
    for mod_id in pack['mods']:
        if mod_id not in mods:
            errors.append(f'{mod_id} was not found')
            continue
        mod_errors, mod_notes = check_mod(mods[mod_id], pack, mods, viewpoint_optional)
        errors += mod_errors
        notes += mod_notes
        for name in pack.get('leaveOut', {}).get(mod_id, []):
            if not (mods[mod_id].version / name).is_file():
                errors.append(f'{mod_id} no longer has {name}, which the pack leaves out')
    errors += [f'still to do: {job}' for job in pack.get('todo', [])]
    if png_size(HERE / 'covers' / f"{pack['id']}.png") != (256, 256):
        errors.append('the cover must be a 256 x 256 PNG')
    if len(description(pack, mods)) > DESCRIPTION_LIMIT:
        errors.append(f'the description is over {DESCRIPTION_LIMIT} characters')
    return errors, notes


def description(pack, mods):
    def listed(lines):
        return '[list]\n' + '\n'.join(f'[*]{line}' for line in lines) + '\n[/list]'

    parts = [f"[b]{pack['lead']}[/b]", '[h2]What you get[/h2]', listed(pack['features'])]
    outside = [f'{name}: {why}' for name, why in pack['outside'].items()]
    parts += ['[h2]What it needs[/h2]', listed(outside) if outside else 'Nothing but Project Zomboid, Build 42.']
    if any(m in mods and mods[m].files('.jar') for m in pack['mods']):
        parts += ['[h2]Java[/h2]', 'Part of this is written in Java. ZombieBuddy asks you to approve it once. '
                  'The full source code is in the download, in each mod\'s src folder.']
    if pack.get('credits'):
        parts += ['[h2]Credits[/h2]', listed(pack['credits'])]
    parts += ['[h2]Using our work[/h2]', 'Play it, read the code, put it on a server. Before you upload any part of it again '
              'or use it in something you share, ask in the comments and wait for a yes. '
              'PERMISSIONS.txt in the download has the details.']
    parts += ['[h2]Mod IDs[/h2]', listed(pack['mods'])]
    return '\n\n'.join(parts)


def build_pack(pack, mods, out):
    target = Path(out) / pack['title']
    if target.exists():
        raise SystemExit(f'{target} is already there. Move it away or pick another --out.')
    cover = HERE / 'covers' / f"{pack['id']}.png"
    for mod_id in pack['mods']:
        copy = target / 'Contents' / 'mods' / mod_id
        shutil.copytree(mods[mod_id].folder, copy)
        for path in mods[mod_id].models:
            (copy / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(mods[mod_id].models_folder / path, copy / path)
        for name in pack.get('leaveOut', {}).get(mod_id, []):
            (copy / '42' / name).unlink()
        if mods[mod_id].source:
            shutil.copytree(mods[mod_id].source, copy / '42' / 'src',
                            ignore=shutil.ignore_patterns('*.jar', '*.class', '.*'))
        (copy / 'common').mkdir(exist_ok=True)
        (copy / 'common' / 'about.txt').write_text('The game wants this folder beside 42.\n', encoding='utf-8')
        shutil.copyfile(HERE / 'PERMISSIONS.txt', copy / 'PERMISSIONS.txt')
        info = copy / '42' / 'mod.info'
        text = info.read_text(encoding='utf-8-sig')
        if not mods[mod_id].value('poster'):
            shutil.copyfile(cover, copy / '42' / 'poster.png')
            info.write_text(text.rstrip('\n') + '\nposter=poster.png\n', encoding='utf-8')
    shutil.copyfile(cover, target / 'preview.png')
    lines = ['version=1', f"title={pack['title']}"]
    lines += [f'description={line}' for line in description(pack, mods).split('\n')]
    lines += [f"tags={';'.join(pack['tags'])}", 'visibility=private']
    (target / 'workshop.txt').write_text('\n'.join(lines) + '\n', encoding='utf-8')
    return target


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['check', 'build'])
    parser.add_argument('packs', nargs='*')
    parser.add_argument('--from', dest='folders', action='append')
    parser.add_argument('--source', action='append', default=[], metavar='MOD=FOLDER')
    parser.add_argument('--models', metavar='FOLDER')
    parser.add_argument('--out')
    args = parser.parse_args(argv)
    if args.action == 'build' and not args.out:
        parser.error('build needs --out')

    data = json.loads((HERE / 'packs.json').read_text(encoding='utf-8'))
    unknown = set(args.packs) - {pack['id'] for pack in data['packs']}
    if unknown:
        parser.error(f"no such pack: {', '.join(sorted(unknown))}")
    mods = find_mods(args.folders or [HERE.parent.parent / 'mods'])
    add_models(mods, MODEL_LISTS, args.models)
    for pair in args.source:
        mod_id, _, folder = pair.partition('=')
        if mod_id not in mods or not Path(folder).is_dir():
            parser.error(f'--source {pair}: no such mod or folder')
        mods[mod_id].source = Path(folder)

    failed = False
    for pack in data['packs']:
        if args.packs and pack['id'] not in args.packs:
            continue
        errors, notes = check_pack(pack, mods, data['viewpointOptional'])
        print(f"{pack['title']}: {'ready' if not errors else f'{len(errors)} to fix'}")
        for line in errors:
            print(f'  FIX  {line}')
        for line in notes:
            print(f'  look {line}')
        failed = failed or bool(errors)
        if args.action == 'build' and not errors:
            print(f'  built {build_pack(pack, mods, args.out)}')
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main())
