import json
import uuid
from itertools import combinations
from pathlib import Path

MEDIA = Path(__file__).resolve().parent.parent / 'mods/Body/RVFLimbs/42/media'
MESHES = MEDIA / 'models_X/Skinned/RVFLimbs'
TEXTURES = MEDIA / 'textures/Clothes/RVFLimbs'
CLOTHING = MEDIA / 'clothing/clothingItems'
SIDES = {'L': 'Left', 'R': 'Right'}
END_PIECE = {'Arm': 'Hand', 'Leg': 'Foot'}
MASK_PARTS = {'Arm_L': 3, 'Hand_L': 4, 'Arm_R': 5, 'Hand_R': 6, 'Leg_L': 7, 'Foot_L': 8, 'Leg_R': 9, 'Foot_R': 10}
HALF_PARTS = {'LA': 'Hand_L', 'RA': 'Hand_R', 'LL': 'Foot_L', 'RL': 'Foot_R'}

LIMBS = {
    'RebarArm': dict(name='Rebar Arm', weight=1.8, half=True),
    'PegLeg': dict(name='Peg Leg', weight=1.6, half=True),
    'HookArm': dict(name='Hook Arm', weight=1.1, half=True),
    'PylonLeg': dict(name='Pylon Leg', weight=1.7, half=True),
    'ShellArm': dict(name='Shell Bionic Arm', weight=3.2),
    'ShellLeg': dict(name='Shell Bionic Leg', weight=4.2),
    'PlateArm': dict(name='Plated Bionic Arm', weight=4.4),
    'PlateLeg': dict(name='Plated Bionic Leg', weight=5.8),
    'FrameArm': dict(name='Frame Bionic Arm', weight=2.6),
    'FrameLeg': dict(name='Frame Bionic Leg', weight=3.4),
    'LegendArm': dict(name='Black Site Arm', weight=3.0),
    'LegendLeg': dict(name='Black Site Leg', weight=3.9),
}
STUMPS = {'StumpArm': 'Arm', 'StumpLeg': 'Leg', 'StumpArmHigh': 'Arm', 'StumpLegHigh': 'Leg'}


def guid(name):
    return str(uuid.uuid5(uuid.NAMESPACE_URL, f'rvflimbs/{name}'))


def mesh(sex, design, piece, side):
    return f'{sex}_RVFLimb{design}{piece}_{side}'


def picture(limb, side, piece='', ground=''):
    of_piece = f'{limb[:-3]}{piece}' if limb in LIMBS else limb
    for name in (of_piece, limb):
        for own in (f'RVFLimb{name}_R{ground}',) * (side == 'R') + (f'RVFLimb{name}{ground}',):
            if (TEXTURES / f'{own}.png').exists():
                return own
    return picture(limb, side) if ground else f'RVFLimb{limb}'


def pieces_of(limb):
    if limb in STUMPS:
        return [('Stump', limb[len('Stump'):], side) for side in SIDES]
    design, kind = limb[:-3], limb[-3:]
    return [(design, piece, side) for side in SIDES for piece in (kind, END_PIECE[kind])]


def masks_of(limb, piece, side):
    if limb.endswith('High'):
        kind = STUMPS[limb]
        return MASK_PARTS[f'{kind}_{side}'], MASK_PARTS[f'{END_PIECE[kind]}_{side}']
    if limb in STUMPS or LIMBS[limb].get('half'):
        return ()
    return (MASK_PARTS[f'{piece}_{side}'],)


def is_there(limb):
    meshes = [MESHES / f'{mesh(sex, *piece)}.fbx' for piece in pieces_of(limb) for sex in ('Bob', 'Kate')]
    found = [path for path in meshes if path.exists()]
    if found and len(found) < len(meshes):
        raise SystemExit(f'{limb}: missing {", ".join(p.name for p in meshes if p not in found)}')
    return bool(found)


def clothing_xml(name, male='', female='', masks=(), underlay='', texture='', painted=''):
    lines = ['<?xml version="1.0" encoding="utf-8"?>', '<clothingItem>',
             f'\t<m_MaleModel>{male}</m_MaleModel>', f'\t<m_FemaleModel>{female}</m_FemaleModel>',
             f'\t<m_GUID>{guid(name)}</m_GUID>', '\t<m_Static>false</m_Static>',
             '\t<m_AllowRandomHue>false</m_AllowRandomHue>', '\t<m_AllowRandomTint>false</m_AllowRandomTint>',
             '\t<m_AttachBone></m_AttachBone>']
    lines += [f'\t<m_Masks>{part}</m_Masks>' for part in masks]
    lines.append('\t<m_MasksFolder>none</m_MasksFolder>')
    if underlay:
        lines.append(f'\t<m_UnderlayMasksFolder>{underlay}</m_UnderlayMasksFolder>')
    if painted:
        lines.append(f'\t<m_BaseTextures>{painted}</m_BaseTextures>')
    if texture:
        lines.append(f'\t<textureChoices>{texture}</textureChoices>')
    (CLOTHING / f'{name}.xml').write_text('\n'.join(lines + ['</clothingItem>', '']), encoding='utf-8', newline='\n')
    return name


def worn_item(clothing, location):
    return f"""    item {clothing.replace('RVFLimbs_', 'Worn_')}
    {{
        DisplayCategory = Hidden,
        ItemType = base:clothing,
        ClothingItem = {clothing},
        BodyLocation = rvflimbs:{location},
        Weight = 0,
        CanHaveHoles = false,
        hidden = true,
    }}
"""


def limb_item(limb, side):
    ground = f'RVFLimb{limb}_{side}_Ground'
    return f"""    item {limb}_{side}
    {{
        DisplayCategory = FirstAid,
        ItemType = base:normal,
        Icon = RVFLimb{limb}_{side},
        Weight = {LIMBS[limb]['weight']},
        WorldStaticModel = RVFLimbs.{ground},
    }}

    model {ground}
    {{
        mesh = WorldItems/RVFLimbs/{ground},
        texture = Clothes/RVFLimbs/{picture(limb, side, limb[-3:], '_Ground')},
        scale = 1.0,
    }}
"""


def write_limb(limb):
    items = []
    for design, piece, side in pieces_of(limb):
        name = f'RVFLimbs_{design}{piece}_{side}'
        clothing_xml(name, masks=masks_of(limb, piece, side),
                     texture=f'clothes\\rvflimbs\\{picture(limb, side, piece).lower()}',
                     **{sex: f'media\\models_X\\Skinned\\RVFLimbs\\{mesh(who, design, piece, side)}.fbx'
                        for sex, who in (('male', 'Bob'), ('female', 'Kate'))})
        items.append(worn_item(name, f'{STUMPS.get(limb, piece)}_{side}'.lower()))
    if limb in LIMBS:
        items += [limb_item(limb, side) for side in SIDES]
    return items


def write_masks():
    items = []

    def add(name, location, parts, underlay=''):
        clothing_xml(name, masks=[MASK_PARTS[part] for part in parts], underlay=underlay, painted='clothes\\rvflimbs\\empty')
        items.append(worn_item(name, location))

    for count in range(1, len(HALF_PARTS) + 1):
        for mix in combinations(HALF_PARTS, count):
            parts, limbs = [HALF_PARTS[limb] for limb in mix], '_'.join(mix)
            folder = f'media/textures/Clothes/RVFLimbs/Masks/Half_{limbs}'
            add(f'RVFLimbs_Half_{limbs}', 'half', parts, folder)
            add(f'RVFLimbs_Over_{limbs}', 'over', parts, folder)
    for part in HALF_PARTS.values():
        add(f'RVFLimbs_No{part}', f'no_{part}'.lower(), [part])
        kind = {'Hand': 'Arm', 'Foot': 'Leg'}[part[:-2]] + part[-2:]
        add(f'RVFLimbs_No{kind}', f'no_{part}'.lower(), [kind, part])
    return items


def write_guid_table():
    rows = [f"""    <files>
        <path>media/clothing/clothingItems/{path.name}</path>
        <guid>{guid(path.stem)}</guid>
    </files>
""" for path in sorted(CLOTHING.glob('*.xml'))]
    text = '<?xml version="1.0" encoding="utf-8"?>\n<fileGuidTable>\n' + ''.join(rows) + '</fileGuidTable>\n'
    (MEDIA / 'fileGuidTable.xml').write_text(text, encoding='utf-8', newline='\n')


def main():
    CLOTHING.mkdir(parents=True, exist_ok=True)
    for old in CLOTHING.glob('*.xml'):
        old.unlink()
    limbs = [limb for limb in (*LIMBS, *STUMPS) if is_there(limb)]
    blocks = [block for limb in limbs for block in write_limb(limb)] + write_masks()
    script = 'module RVFLimbs\n{\n' + '\n'.join(blocks) + '}\n'
    (MEDIA / 'scripts/rvflimbs_items.txt').write_text(script, encoding='utf-8', newline='\n')
    names = {f'RVFLimbs.{limb}_{side}': f'{LIMBS[limb]["name"]} ({word})'
             for limb in limbs if limb in LIMBS for side, word in SIDES.items()}
    (MEDIA / 'lua/shared/Translate/EN/ItemName.json').write_text(json.dumps(names, indent=2) + '\n', encoding='utf-8', newline='\n')
    write_guid_table()
    print(f'{", ".join(limbs)}: {len(blocks)} script blocks')


if __name__ == '__main__':
    main()
