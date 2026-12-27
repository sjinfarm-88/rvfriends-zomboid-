#!/usr/bin/env python3
import os
import re
import sys

KNOWN = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'lua_messages_known.txt')
TOO_EARLY = ('OnNewGame', 'OnInitWorld', 'OnPreMapLoad', 'OnGameStart', 'OnCreatePlayer', 'OnLoad')
SENDS = ('sendClientCommand', 'sendServerCommand')
RECEIVES = {'sendClientCommand': 'OnClientCommand', 'sendServerCommand': 'OnServerCommand'}
RUNS_NOW = ('pcall', 'xpcall')
CALLS_WITH_A_RESULT = ('tostring', 'type', 'getOnlineID', 'getID', 'getId', 'getUsername', 'getDisplayName', 'getX', 'getY', 'getZ',
                   'getFullType', 'getType', 'getTimestampMs', 'getTimestamp', 'ZombRand', 'ZombRandFloat')
RESULT_IS_A_NUMBER = re.compile(r'^math\.\w+$')
ASKS_YES_OR_NO = re.compile(r'^(?:is|has|can)[A-Z]')
TOKEN = re.compile(r'''
    (?P<skip>\s+|--\[(?P<c>=*)\[.*?\](?P=c)\]|--[^\n]*)
  | (?P<text>\[(?P<s>=*)\[.*?\](?P=s)\]|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')
  | (?P<number>0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+)
  | (?P<name>[A-Za-z_]\w*)
  | (?P<sign>\.\.\.|\.\.|==|~=|<=|>=|.)
''', re.S | re.X)
OPENS = {'(': ')', '{': '}', '[': ']'}


class Function:
    def __init__(self, file, first, name, params):
        self.file, self.first, self.name, self.params = file, first, name, params
        self.body = self.last = None
        self.only_here = file.text(first - 1) == 'local' or file.text(first - 1) == '=' and file.text(first - 3) == 'local'
        self.inner = []

    def tokens(self):
        at, tokens = self.body, self.file.tokens
        file = self.file
        inner = {f.first: f for f in self.inner}
        branch_ends = []
        while at < self.last:
            while branch_ends and at >= branch_ends[-1]:
                branch_ends.pop()
            if tokens[at].kind == 'name' and tokens[at].text in ('then', 'else', 'do', 'repeat') and file.text(at - 1) not in ('.', ':'):
                branch_ends.append(file.end_of_branch(at + 1))
            if file.words(at, 6) == ['if', 'isClient', '(', ')', 'then', 'return'] and file.text(at + 6) == 'end':
                if not branch_ends:
                    return
                at = branch_ends.pop()
                continue
            if file.words(at, 6) == ['if', 'not', 'isClient', '(', ')', 'then'] or file.words(at, 5) == ['if', 'isServer', '(', ')', 'then']:
                at = file.end_of_branch(at + 1)
                continue
            if at in inner:
                held = inner[at]
                before = tokens[at - 2].text if at > 1 else ''
                called = tokens[at - 1].text == '(' and held.last + 2 < len(tokens) and [t.text for t in tokens[held.last + 1:held.last + 3]] == [')', '(']
                if tokens[at - 1].text == '(' and (before in RUNS_NOW or called):
                    yield from held.tokens()
                at = held.last + 1
                continue
            yield at
            at += 1


class Token:
    __slots__ = ('kind', 'text', 'line')

    def __init__(self, kind, text, line):
        self.kind, self.text, self.line = kind, text, line


class LuaFile:
    def __init__(self, path):
        self.path = path
        with open(path, encoding='utf-8-sig', errors='replace') as lua:
            source = lua.read()
        self.source = source
        self.tokens, line = [], 1
        for found in TOKEN.finditer(source):
            kind = next(k for k in ('skip', 'text', 'number', 'name', 'sign') if found.group(k) is not None)
            if kind != 'skip':
                self.tokens.append(Token(kind, found.group(), line))
            line += found.group().count('\n')
        self.functions = []
        self.find_functions()
        self.own_names = set(re.findall(r'\blocal\s+(\w+)', source))
        self.modules = {name: path for name, path in re.findall(r'local\s+(\w+)\s*=\s*require\s*\(?\s*["\']([^"\']+)["\']', source)}

    def text(self, at):
        return self.tokens[at].text if 0 <= at < len(self.tokens) else ''

    def words(self, at, count):
        return [token.text for token in self.tokens[at:at + count]]

    def end_of_branch(self, at):
        depth = 0
        while at < len(self.tokens):
            word = self.text(at) if self.tokens[at].kind == 'name' and self.text(at - 1) not in ('.', ':') else ''
            if word in ('if', 'do', 'repeat', 'function'):
                depth += 1
            elif depth == 0 and word in ('else', 'elseif', 'end', 'until'):
                return at
            elif word in ('end', 'until'):
                depth -= 1
            at += 1
        return at

    def find_functions(self):
        blocks, at = [], 0
        while at < len(self.tokens):
            token = self.tokens[at]
            word = token.text if token.kind == 'name' and self.text(at - 1) not in ('.', ':') else ''
            if word == 'function':
                function = self.function_at(at)
                owner = next((b for b in reversed(blocks) if isinstance(b, Function)), None)
                if owner:
                    owner.inner.append(function)
                self.functions.append(function)
                blocks.append(function)
                at = function.body
                continue
            if word in ('if', 'do', 'repeat'):
                blocks.append(word)
            elif word in ('end', 'until') and blocks:
                closed = blocks.pop()
                if isinstance(closed, Function):
                    closed.last = at
            at += 1
        for function in self.functions:
            if function.last is None:
                function.last = len(self.tokens)

    def function_at(self, first):
        at, name = first + 1, ''
        while self.text(at) != '(':
            name += self.text(at)
            at += 1
        if not name and self.text(first - 1) == '=':
            name = self.chain_before(first - 2)
        end = self.closing(at)
        function = Function(self, first, name.replace(':', '.'), [self.text(i) for i in range(at + 1, end) if self.tokens[i].kind == 'name'])
        function.body = end + 1
        return function

    def closing(self, at):
        depth = 0
        while at < len(self.tokens):
            if self.text(at) in OPENS and self.tokens[at].kind == 'sign':
                depth += 1
            elif self.text(at) in OPENS.values() and self.tokens[at].kind == 'sign':
                depth -= 1
                if depth == 0:
                    return at
            at += 1
        return at

    def chain_before(self, at):
        if at < 0 or self.tokens[at].kind != 'name':
            return ''
        name = self.text(at)
        while self.text(at - 1) in ('.', ':') and at > 1:
            if self.tokens[at - 2].kind != 'name':
                return '?.' + name
            name = self.text(at - 2) + '.' + name
            at -= 2
        return name

    def arguments(self, opening):
        end, parts, start, at = self.closing(opening), [], opening + 1, opening + 1
        while at < end:
            if self.tokens[at].kind == 'sign' and self.text(at) in OPENS:
                at = self.closing(at)
            elif self.text(at) == 'function':
                at = next((f.last for f in self.functions if f.first == at), at)
            elif self.text(at) == ',':
                parts.append((start, at))
                start = at + 1
            at += 1
        if start < end:
            parts.append((start, end))
        return parts


class Mod:
    def __init__(self, folder):
        self.files = []
        for at, _, names in os.walk(folder):
            self.files += [LuaFile(os.path.join(at, name)) for name in sorted(names) if name.endswith('.lua')]

    def named(self, file, name, on_an_object=False):
        last = name.rsplit('.', 1)[-1]
        here = [f for f in file.functions if f.name == name]
        if not here and name.startswith('self.'):
            here = [f for f in file.functions if f.name.endswith('.' + last)]
        if here or '.' not in name:
            return here or [f for other in self.files for f in other.functions if f.name == name and other is not file and not f.only_here]
        if on_an_object:
            objects = self.made_from(file, name.split('.')[0])
            return [f for f in file.functions if f.name.rsplit('.', 1) in [[made, last] for made in objects]] or [
                f for other in self.files for f in other.functions if f.name == name and name.split('.')[0] not in other.own_names | file.own_names]
        module = file.modules.get(name.split('.')[0])
        if module:
            return [f for other in self.files if other.path.replace(os.sep, '/').endswith('/' + module + '.lua')
                    for f in other.functions if f.name.endswith('.' + last)]
        return [f for other in self.files for f in other.functions if f.name == name or f.name.endswith('.' + '.'.join(name.split('.')[1:]))]

    def made_from(self, file, name):
        return {found.group(1) for found in re.finditer(r'\b' + re.escape(name) + r'\s*=\s*([\w.]+)[.:]new\b', file.source)}

    def handlers(self, event):
        for file in self.files:
            for at, token in enumerate(file.tokens):
                if token.text == event and file.text(at - 1) == '.' and [file.text(at + 1), file.text(at + 2), file.text(at + 3)] == ['.', 'Add', '(']:
                    held = next((f for f in file.functions if f.first == at + 4), None)
                    if held:
                        yield file, token.line, [held]
                    else:
                        name = file.chain_before(file.closing(at + 3) - 1)
                        yield file, token.line, self.named(file, name) if name else []

    def way_to_send(self, function, seen):
        if function in seen:
            return None
        seen.add(function)
        file = function.file
        for at in function.tokens():
            if file.tokens[at].kind != 'name':
                continue
            handed_on = file.text(at - 1) == '(' and file.text(at - 2) in RUNS_NOW and file.text(at + 1) in (',', ')')
            if file.text(at + 1) not in ('(', '{') and not handed_on or file.text(at + 1) == '{' and file.tokens[at].text in ('return', 'in'):
                continue
            name = file.chain_before(at)
            if name == 'sendClientCommand':
                return [(file, file.tokens[at].line)]
            for called in self.named(file, name, file.text(at - 1) == ':'):
                way = self.way_to_send(called, seen)
                if way:
                    return [(file, file.tokens[at].line)] + way
        return None

    def too_early(self):
        for event in TOO_EARLY:
            for file, line, functions in self.handlers(event):
                for function in functions:
                    way = self.way_to_send(function, set())
                    if way:
                        sent, sent_line = way[-1]
                        yield file.path, line, '%s sends a message to the server (%s:%d). It never arrives in a hosted game: that early the game drops it. Send it from the first OnTick instead.' % (
                            event, os.path.basename(sent.path), sent_line)

    def can_be_empty(self):
        for file in self.files:
            for at, token in enumerate(file.tokens):
                if token.text not in SENDS or file.text(at + 1) != '(':
                    continue
                for start, end in file.arguments(at + 1)[2:]:
                    if file.text(start) != '{' or file.closing(start) != end - 1:
                        continue
                    values = file.arguments(start)
                    if not values or any(seems_there(file, *value) for value in values):
                        continue
                    reader = self.reads_without_looking(RECEIVES[token.text])
                    if reader:
                        yield file.path, token.line, 'Every value of this message can be nil. Then it arrives as nil, not as a table, and %s:%d reads it as a table. Check it there first, or send a value that is always there.' % reader

    def reads_without_looking(self, event):
        for file, line, functions in self.handlers(event):
            for function in functions:
                place = 3 if event == 'OnClientCommand' else 2
                if len(function.params) <= place:
                    continue
                name = function.params[place]
                words = [(at, file.text(at)) for at in range(function.body, function.last)]
                looks = any(word == name and (file.text(at - 1) in ('if', 'not', 'and') and file.text(at + 1) not in ('.', '[')
                                              or file.text(at + 1) in ('or', 'and') or [file.text(at - 2), file.text(at - 1)] == ['type', '('])
                            for at, word in words)
                used = next((at for at, word in words if word == name), None)
                if used is not None and not looks:
                    return os.path.basename(file.path), function.file.tokens[used].line
        return None


def seems_there(file, start, end):
    if file.tokens[start].kind == 'name' and file.text(start + 1) == '=':
        start += 2
    elif file.text(start) == '[':
        start = file.closing(start) + 2
    top, at = [], start
    while at < end:
        top.append(at)
        if file.tokens[at].kind == 'sign' and file.text(at) in OPENS:
            at = file.closing(at)
        elif file.text(at) == 'function':
            return True
        at += 1
    words = [file.text(at) for at in top]
    if 'or' in words:
        last = len(words) - 1 - words[::-1].index('or')
        return seems_there(file, top[last] + 1, end)
    if 'and' in words:
        return False
    if any(word in ('==', '~=', '<', '>', '<=', '>=', '..', '+', '-', '*', '/', '%', '^', '#', 'not') for word in words):
        return True
    if len(words) == 1:
        return words[0] != 'nil'
    called = file.chain_before(top[-1] - 1) if words[-1] == '(' else ''
    last = called.rsplit('.', 1)[-1]
    return bool(last in CALLS_WITH_A_RESULT or ASKS_YES_OR_NO.match(last) or RESULT_IS_A_NUMBER.match(called))


def known_faults():
    with open(KNOWN, encoding='utf-8') as lines:
        return {tuple(line.split()[:2]): ' '.join(line.split()[2:]) for line in lines if line.strip()}


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else 'mods'
    known = known_faults()
    folders = sorted({(at + os.sep).split(os.sep + '42' + os.sep)[0] for at, _, _ in os.walk(root) if os.sep + '42' + os.sep in at + os.sep})
    faults = []
    for folder in folders:
        mod = Mod(folder)
        for kind, found in (('early', mod.too_early()), ('empty', mod.can_be_empty())):
            faults += [(kind, os.path.basename(path)) + (path, line, text) for path, line, text in sorted(set(found))]
    waiting = [fault for fault in faults if fault[:2] in known]
    faults = [fault for fault in faults if fault[:2] not in known]
    for kind, name, path, line, _ in waiting:
        print('known %s:%d: %s' % (path, line, known[kind, name]))
    for kind, name in sorted(known.keys() - {fault[:2] for fault in waiting}):
        print('note  %s %s is mended or not here: take its line out of %s' % (kind, name, os.path.basename(KNOWN)))
    for _, _, path, line, text in faults:
        print('FAIL  %s:%d: %s' % (path, line, text))
    print('%d mods read, %d messages that get lost, %d more known' % (len(folders), len(faults), len(waiting)))
    return 1 if faults or not folders else 0


if __name__ == '__main__':
    sys.exit(main())
