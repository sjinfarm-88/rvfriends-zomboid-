#!/usr/bin/env python3
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIST, PAGE = ROOT / 'mods/mods.json', ROOT / 'README.md'
START, END = '<!-- our mods: written by tools/front_page.py -->\n', '<!-- end of our mods -->\n'


def value(info, key):
    return re.search(rf'(?m)^{key}=(.*?)\s*$', info).group(1)


def main(check):
    problems = []
    data = json.loads(LIST.read_text(encoding='utf-8'))
    listed = set()
    for section in data['sections']:
        about = (ROOT / 'mods' / section['id'] / 'README.md').read_text(encoding='utf-8')
        for mod in section['mods']:
            folder = f"mods/{section['id']}/{mod['id']}"
            listed.add(folder)
            info = ROOT / folder / '42/mod.info'
            if not info.exists():
                problems.append(f'mods/mods.json lists {folder}, which is not there')
                continue
            text = info.read_text(encoding='utf-8')
            mod['name'], mod['version'] = value(text, 'name'), value(text, 'modversion')
            if f"]({mod['id']})" not in about:
                problems.append(f"mods/{section['id']}/README.md has no part about {mod['id']}")
    for info in ROOT.glob('mods/**/mod.info'):
        folder = info.relative_to(ROOT).parent.parent.as_posix()
        if folder not in listed:
            problems.append(f'{folder} is not in mods/mods.json: add it to its section there')
    for left in {p.relative_to(ROOT).parts[1] for p in ROOT.glob('installer/RVF*/**/*') if p.is_file()}:
        problems.append(f'installer/{left} belongs in mods/<Section>/{left}')

    count = sum(len(section['mods']) for section in data['sections'])
    page = [f"{count} mods of our own, all named RVF, in {len(data['sections'])} sections. "
            'The setup installs every one of them. A section\'s page describes its mods in full.\n']
    for section in data['sections']:
        page.append(f"### [{section['title']}](mods/{section['id']})\n\n{section['about']}\n\n| Mod | Version | What it does |\n|---|---|---|")
        page += [f"| [{m['name']}](mods/{section['id']}/{m['id']}) | {m['version']} | {m['what']} |" for m in section['mods']]
        page.append('')
    readme = PAGE.read_text(encoding='utf-8')
    before, rest = readme.split(START)
    wanted = {LIST: json.dumps(data, indent=2, ensure_ascii=False) + '\n',
              PAGE: before + START + '\n' + '\n'.join(page) + '\n' + END + rest.split(END)[1]}
    for path, text in wanted.items():
        if path.read_text(encoding='utf-8') == text:
            continue
        if check:
            problems.append(f'{path.relative_to(ROOT)} is out of date: run python3 tools/front_page.py')
        else:
            path.write_text(text, encoding='utf-8', newline='\n')
            print(f'wrote {path.relative_to(ROOT)}')
    for problem in problems:
        print('FAIL  ' + problem)
    if not problems:
        print(f'ok    the front page and mods/mods.json list our {count} mods with the versions they have')
    return 1 if problems else 0


sys.exit(main(sys.argv[1:] == ['check']))
