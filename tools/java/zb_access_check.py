#!/usr/bin/env python3
import os
import re
import struct
import sys
import zipfile

PATCH = 'Lme/zed_0xff/zombie_buddy/Patch;'
ADVICE_PREFIX = 'Lme/zed_0xff/zombie_buddy/Patch$'
ACC_PUBLIC = 0x0001

OPLEN = {}
for _o in range(0x00, 0x10): OPLEN[_o] = 1
OPLEN.update({0x10: 2, 0x11: 3, 0x12: 2, 0x13: 3, 0x14: 3})
for _o in range(0x15, 0x1a): OPLEN[_o] = 2
for _o in range(0x1a, 0x36): OPLEN[_o] = 1
for _o in range(0x36, 0x3b): OPLEN[_o] = 2
for _o in range(0x3b, 0x84): OPLEN[_o] = 1
OPLEN[0x84] = 3
for _o in range(0x85, 0x99): OPLEN[_o] = 1
for _o in range(0x99, 0xa9): OPLEN[_o] = 3
OPLEN[0xa9] = 2
for _o in range(0xac, 0xb2): OPLEN[_o] = 1
for _o in range(0xb2, 0xb9): OPLEN[_o] = 3
OPLEN.update({0xb9: 5, 0xba: 5, 0xbb: 3, 0xbc: 2, 0xbd: 3, 0xbe: 1, 0xbf: 1, 0xc0: 3,
              0xc1: 3, 0xc2: 1, 0xc3: 1, 0xc5: 4, 0xc6: 3, 0xc7: 3, 0xc8: 5, 0xc9: 5})


def u2(b, i):
    return struct.unpack('>H', b[i:i + 2])[0]


def parse_class(b):
    major = u2(b, 6)
    n = u2(b, 8)
    cp = [None] * n
    i, k = 10, 1
    while k < n:
        t = b[i]
        if t == 1:
            ln = u2(b, i + 1)
            cp[k] = ('Utf8', b[i + 3:i + 3 + ln].decode('utf-8', 'replace'))
            i += 3 + ln
        elif t in (3, 4):
            cp[k] = ('Num',); i += 5
        elif t in (5, 6):
            cp[k] = ('Wide',); i += 9; k += 1
        elif t in (7, 8, 16, 19, 20):
            cp[k] = ({7: 'Class', 8: 'String', 16: 'MT', 19: 'Module', 20: 'Package'}[t], u2(b, i + 1)); i += 3
        elif t in (9, 10, 11):
            cp[k] = ({9: 'Field', 10: 'Method', 11: 'IMethod'}[t], u2(b, i + 1), u2(b, i + 3)); i += 5
        elif t == 12:
            cp[k] = ('NAT', u2(b, i + 1), u2(b, i + 3)); i += 5
        elif t == 15:
            cp[k] = ('MH', b[i + 1], u2(b, i + 2)); i += 4
        elif t in (17, 18):
            cp[k] = ({17: 'Dyn', 18: 'Indy'}[t], u2(b, i + 1), u2(b, i + 3)); i += 5
        else:
            raise ValueError('unknown constant tag %d' % t)
        k += 1

    def utf(ix):
        return cp[ix][1]

    acc, this, sup = struct.unpack('>HHH', b[i:i + 6]); i += 6
    i += 2 + 2 * u2(b, i)  # interfaces

    def attrs_at(i):
        out = []
        for _ in range(u2(b, i - 2)):
            an, al = struct.unpack('>HI', b[i:i + 6])
            out.append((utf(an), b[i + 6:i + 6 + al]))
            i += 6 + al
        return i, out

    def members(i):
        out = []
        cnt = u2(b, i); i += 2
        for _ in range(cnt):
            a, ni, di = struct.unpack('>HHH', b[i:i + 6]); i += 8
            i, at = attrs_at(i)
            out.append({'acc': a, 'name': utf(ni), 'desc': utf(di), 'attrs': at})
        return i, out

    i, fields = members(i)
    i, methods = members(i)
    i += 2
    i, cattrs = attrs_at(i)
    return {'major': major, 'cp': cp, 'acc': acc, 'name': utf(cp[this][1]),
            'super': utf(cp[sup][1]) if sup else None,
            'fields': fields, 'methods': methods, 'attrs': cattrs, 'utf': utf}


def annotations(data, utf, pos=None):
    """[(type, {name: raw})] from a Runtime(In)VisibleAnnotations body."""
    pos = pos or [0]

    def r1():
        v = data[pos[0]]; pos[0] += 1; return v

    def r2():
        v = u2(data, pos[0]); pos[0] += 2; return v

    def elem():
        tag = chr(r1())
        if tag in 'BCDFIJSZsc':
            return (tag, r2())
        if tag == 'e':
            return (tag, r2(), r2())
        if tag == '@':
            return (tag, annotation())
        if tag == '[':
            return (tag, [elem() for _ in range(r2())])
        raise ValueError('annotation tag ' + tag)

    def annotation():
        t = utf(r2())
        pairs = {}
        for _ in range(r2()):
            name = utf(r2())
            pairs[name] = elem()
        return (t, pairs)

    return [annotation() for _ in range(r2())]


def parameter_annotations(data, utf):
    pos = [1]
    return [annotations(data, utf, pos) for _ in range(data[0])]


def parameter_types(desc):
    return re.findall(r'\[*(?:L[^;]+;|[A-Z])', desc[1:desc.index(')')])


def code_refs(code):
    clen = struct.unpack('>I', code[4:8])[0]
    bc = code[8:8 + clen]
    pc = 0
    while pc < len(bc):
        op = bc[pc]
        if op in (0xaa, 0xab):
            p = pc + 1 + (4 - ((pc + 1) % 4)) % 4
            if op == 0xaa:
                low, high = struct.unpack('>ii', bc[p + 4:p + 12])
                pc = p + 12 + (high - low + 1) * 4
            else:
                pc = p + 8 + struct.unpack('>i', bc[p + 4:p + 8])[0] * 8
            continue
        if op == 0xc4:
            pc += 6 if bc[pc + 1] == 0x84 else 4
            continue
        if op not in OPLEN:
            raise ValueError('unknown opcode 0x%02x at %d' % (op, pc))
        if 0xb2 <= op <= 0xb9:
            yield ('member', u2(bc, pc + 1))
        elif op in (0xbb, 0xbd, 0xc0, 0xc1, 0xc5, 0x13):
            yield ('const', u2(bc, pc + 1))
        elif op == 0x12:
            yield ('const', bc[pc + 1])
        elif op == 0xba:
            yield ('indy', u2(bc, pc + 1))
        pc += OPLEN[op]


def class_of(desc_or_name):
    s = desc_or_name.lstrip('[')
    if s.startswith('L') and s.endswith(';'):
        return s[1:-1]
    return s


def scan_jar(path):
    problems, notes = [], []
    with zipfile.ZipFile(path) as z:
        classes = {}
        for n in z.namelist():
            if n.endswith('.class') and not n.startswith('META-INF/'):
                c = parse_class(z.read(n))
                classes[c['name']] = c

    def find_member(owner, name, desc, kind):
        seen = set()
        while owner in classes and owner not in seen:
            seen.add(owner)
            c = classes[owner]
            for m in (c['fields'] if kind == 'Field' else c['methods']):
                if m['name'] == name and m['desc'] == desc:
                    return owner, m
            owner = c['super']
        return None, None

    def check_class(name, where):
        name = class_of(name)
        if name in classes and not classes[name]['acc'] & ACC_PUBLIC:
            problems.append('%s uses class %s, which is not public' % (where, name.replace('/', '.')))

    def check_member(c, ix, where):
        cp, utf = c['cp'], c['utf']
        kind, ci, nti = cp[ix]
        owner = utf(cp[ci][1])
        name, desc = utf(cp[nti][1]), utf(cp[nti][2])
        check_class(owner, where)
        found_in, m = find_member(owner, name, desc, kind)
        if m is not None and not m['acc'] & ACC_PUBLIC:
            problems.append('%s uses %s %s.%s%s, which is not public (flags 0x%04x)'
                            % (where, 'field' if kind == 'Field' else 'method',
                               found_in.replace('/', '.'), name, '' if kind == 'Field' else desc, m['acc']))

    patch_classes = advice_methods = 0
    for cname, c in sorted(classes.items()):
        cp, utf = c['cp'], c['utf']
        ctypes = []
        for an, data in c['attrs']:
            if an in ('RuntimeVisibleAnnotations', 'RuntimeInvisibleAnnotations'):
                ctypes += annotations(data, utf)
        if not any(t == PATCH for t, _ in ctypes):
            continue
        patch_classes += 1
        bsms = None
        for an, data in c['attrs']:
            if an == 'BootstrapMethods':
                bsms, p = [], 2
                for _ in range(u2(data, 0)):
                    ref, na = u2(data, p), u2(data, p + 2)
                    bsms.append((ref, [u2(data, p + 4 + 2 * j) for j in range(na)]))
                    p += 4 + 2 * na
        for m in c['methods']:
            mtypes = []
            for an, data in m['attrs']:
                if an in ('RuntimeVisibleAnnotations', 'RuntimeInvisibleAnnotations'):
                    mtypes += annotations(data, utf)
            advice = [(t, p) for t, p in mtypes if t.startswith(ADVICE_PREFIX)]
            if not advice:
                continue
            advice_methods += 1
            where = '%s.%s (%s)' % (cname.replace('/', '.'), m['name'],
                                    ', '.join(t[len(ADVICE_PREFIX):-1] for t, _ in advice))
            for t, pairs in advice:
                if 'inline' in pairs:
                    notes.append('%s sets inline=... (check: not copied into the game class)' % where)
            for an, data in m['attrs']:
                if an != 'RuntimeVisibleParameterAnnotations':
                    continue
                for ptype, marks in zip(parameter_types(m['desc']), parameter_annotations(data, utf)):
                    if ptype.startswith('[') and any(t == ADVICE_PREFIX + 'Argument;' for t, _ in marks):
                        problems.append('%s takes an array as @Patch.Argument, so ZombieBuddy leaves the patch out and says nothing: '
                                        'declare it Object and cast it in a public method of ours' % where)
            code = next((d for an, d in m['attrs'] if an == 'Code'), None)
            if code is None:
                continue
            for kind, ix in code_refs(code):
                ent = cp[ix]
                if kind == 'member':
                    check_member(c, ix, where)
                elif kind == 'const' and ent[0] == 'Class':
                    check_class(utf(ent[1]), where)
                elif kind == 'indy':
                    ref, args = bsms[ent[1]]
                    owner = utf(cp[cp[cp[ref][2]][1]][1])
                    if owner == 'java/lang/invoke/StringConcatFactory':
                        continue
                    for a in args:
                        if cp[a][0] == 'MH':
                            mref = cp[a][2]
                            check_member(c, mref, where + ' (lambda or method reference)')
                    if owner != 'java/lang/invoke/LambdaMetafactory':
                        notes.append('%s uses invokedynamic with %s: check by hand' % (where, owner))
    return patch_classes, advice_methods, list(dict.fromkeys(problems)), list(dict.fromkeys(notes))


def main(argv):
    if not argv:
        print('usage: zb_access_check.py JAR_OR_FOLDER...  (exit 1 = a problem found, 2 = a jar could not be read)')
        return 2
    jars = []
    for p in argv:
        if os.path.isdir(p):
            for root, _, files in os.walk(p):
                jars += [os.path.join(root, f) for f in files if f.lower().endswith('.jar')]
        else:
            jars.append(p)
    code = 0
    for j in sorted(jars):
        try:
            pc, am, problems, notes = scan_jar(j)
        except Exception as e:
            print('UNREADABLE %s: %s' % (j, e))
            code = max(code, 2)
            continue
        if pc == 0:
            continue
        status = 'PROBLEM' if problems else 'ok'
        print('%-7s %s  (%d patch classes, %d advice methods)' % (status, j, pc, am))
        for p in problems:
            print('        - ' + p)
        for n in notes:
            print('        note: ' + n)
        if problems:
            code = max(code, 1)
    return code


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
