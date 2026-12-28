"""Runs changed_files.py and installer/GetChanges.ps1 against each other: python3 tools/test_changed_files.py
The environment variable RVF_POWERSHELL names a PowerShell that is not on the path."""
import hashlib
import http.server
import io
import os
import random
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import threading
import time
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
PUBLISHER = TOOLS / 'changed_files.py'
MODEL_PACKER = TOOLS / 'model_files.py'
CLIENT = TOOLS.parent / 'installer' / 'GetChanges.ps1'
POWERSHELL = os.environ.get('RVF_POWERSHELL') or shutil.which('powershell') or shutil.which('pwsh')
FOLDER_OF_A_FRIEND = "Zo\u00eb's [RV] pc & co"


class Releases(http.server.ThreadingHTTPServer):
    """Serves a folder as GitHub serves releases, and breaks the connection when told to."""
    daemon_threads = True

    def __init__(self, folder):
        super().__init__(('127.0.0.1', 0), ReleaseRequest)
        self.folder = folder
        self.be_well()
        threading.Thread(target=self.serve_forever, daemon=True).start()

    def be_well(self):
        self.requests = []
        self.bytes_before_it_breaks = None
        self.pack_bytes_a_connection = None
        self.knows_ranges = True
        self.answer = None
        self.seconds_a_megabyte = 0

    @property
    def address(self):
        return f'http://127.0.0.1:{self.server_address[1]}'

    @property
    def bytes_sent(self):
        return sum(sent for _, _, sent in self.requests)

    def handle_error(self, request, client_address):
        pass


class ReleaseRequest(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def log_message(self, *args):
        pass

    def do_GET(self):
        server = self.server
        asset = {f'/{path.relative_to(server.folder).as_posix()}': path for path in Path(server.folder).rglob('*') if path.is_file()}.get(self.path)
        if server.answer or not asset:
            self.send_error(server.answer or 404)
            return
        content = asset.read_bytes()
        start, end = 0, len(content)
        asked = re.fullmatch(r'bytes=(\d+)-(\d+)', self.headers.get('Range', '')) if server.knows_ranges else None
        if asked:
            start, end = int(asked[1]), min(int(asked[2]) + 1, len(content))
            if start >= len(content):
                self.send_error(416)
                return
        self.send_response(206 if asked else 200)
        if asked:
            self.send_header('Content-Range', f'bytes {start}-{end - 1}/{len(content)}')
        self.send_header('Content-Length', str(end - start))
        self.end_headers()
        allowed = end - start
        if server.pack_bytes_a_connection is not None and asset.suffix == '.pack':
            allowed = min(allowed, server.pack_bytes_a_connection)
        if server.bytes_before_it_breaks is not None:
            allowed = min(allowed, server.bytes_before_it_breaks)
            server.bytes_before_it_breaks -= allowed
        server.requests.append((asset.name, start, allowed))
        for at in range(start, start + allowed, 50_000):
            time.sleep(server.seconds_a_megabyte / 20)
            self.wfile.write(content[at:min(at + 50_000, start + allowed)])
        self.wfile.flush()
        if allowed < end - start:
            self.close_connection = True


def noise(seed, size):
    return random.Random(str(seed)).randbytes(size)


def read_tree(folder):
    return {path.relative_to(folder).as_posix(): path.read_bytes() for path in Path(folder).rglob('*') if path.is_file()}


def write_tree(folder, files):
    for path, content in files.items():
        target = Path(folder, path)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(content)


class Friend:
    def __init__(self, folder, releases):
        self.base = Path(folder, FOLDER_OF_A_FRIEND)
        self.base.mkdir()
        self.releases = releases
        self.app = self.base / 'app'
        self.new = self.base / 'download' / 'new'

    def install(self, files):
        shutil.rmtree(self.base / 'download', ignore_errors=True)
        shutil.rmtree(self.app, ignore_errors=True)
        write_tree(self.app, files)

    def update(self, version, wait=0, forget=True, **environment):
        variables = {**os.environ, 'RVF_FILES': self.releases.address, **environment}
        for name in [name for name, value in variables.items() if value is None]:
            del variables[name]
        if forget:
            self.releases.requests.clear()
        started = time.monotonic()
        ran = subprocess.run([POWERSHELL, '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', str(CLIENT), '-Base', str(self.base),
                              '-Version', version, '-WaitForList', str(wait)], env=variables, capture_output=True, timeout=110)
        self.seconds = time.monotonic() - started
        self.output = (ran.stdout + ran.stderr).decode('utf-8', 'replace')
        self.state, self.done, self.all, self.words = (self.base / 'get-changes.txt').read_text('utf-8').strip().split('|')
        return ran.returncode


class Case(unittest.TestCase):
    def setUp(self):
        holder = tempfile.TemporaryDirectory(prefix='rvf-files-')
        self.addCleanup(holder.cleanup)
        self.folder = Path(holder.name)
        self.repo = self.folder / 'repo'
        self.out = self.folder / 'releases'
        self.out.mkdir()
        self.repo.mkdir()
        self.git('init', '-q')
        self.releases = Releases(self.out)
        self.addCleanup(self.releases.server_close)
        self.addCleanup(self.releases.shutdown)
        self.friend = Friend(self.folder, self.releases)
        self.last_list = None

    def git(self, *words):
        settings = ['-c', 'core.autocrlf=false', '-c', 'user.name=t', '-c', 'user.email=t@t', '-c', 'commit.gpgsign=false', '-c', 'gc.auto=0']
        return subprocess.run(['git', '-C', str(self.repo), *settings, *words], check=True, capture_output=True).stdout

    def commit(self, version, files):
        for old in self.repo.iterdir():
            if old.name != '.git':
                shutil.rmtree(old) if old.is_dir() else old.unlink()
        write_tree(self.repo, {**files, 'version.txt': version.encode()})
        self.git('add', '-A', '-f')
        self.git('commit', '-q', '--allow-empty', '-m', version)

    def publish(self, version, files):
        self.commit(version, files)
        before = ['--before', str(self.last_list)] if self.last_list else []
        ran = subprocess.run([sys.executable, str(PUBLISHER), str(self.out), '--repo', str(self.repo), *before], capture_output=True, text=True)
        self.assertEqual(ran.returncode, 0, ran.stderr)
        tag = 'files-' + version.rpartition('.')[0]
        self.assertEqual(ran.stdout, tag + '\n')
        self.last_list = self.out / tag / f'{version}.txt'
        return self.archive()

    def archive(self):
        with tarfile.open(fileobj=io.BytesIO(self.git('archive', '--format=tar', 'HEAD'))) as tar:
            return {entry.name: tar.extractfile(entry).read() for entry in tar if entry.isfile()}

    def whole(self):
        return len(self.git('archive', '--format=zip', 'HEAD'))

    def pack(self):
        return max(self.out.rglob('*.pack'), key=lambda path: path.stat().st_mtime_ns)

    def assert_updates(self, version, wanted, wait=0):
        app = read_tree(self.friend.app)
        around = sorted(path.name for path in self.folder.iterdir())
        self.assertEqual(self.friend.update(version, wait), 0, (self.friend.words, self.friend.output))
        self.assertEqual(self.friend.state, 'done')
        self.assertEqual(self.friend.done, self.friend.all)
        self.assertTrue(read_tree(self.friend.new) == wanted, 'download/new is not what git archive gives')
        self.assertTrue(read_tree(self.friend.app) == app, 'app was changed')
        self.assertEqual(sorted(path.name for path in self.folder.iterdir()), around)

    def assert_takes_whole(self, version, wait=0, **environment):
        self.assertEqual(self.friend.update(version, wait, **environment), 1, (self.friend.words, self.friend.output))
        self.assertEqual(self.friend.state, 'whole')
        self.assertTrue(self.friend.words)
        self.assertFalse(self.friend.new.exists())


class OrdinaryUpdates(Case):
    def test_one_small_change_downloads_under_a_hundredth(self):
        files = {f'mods/m{i}/pic {i}.png': noise(i, 60_000) for i in range(100)}
        self.friend.install(self.publish('2026.1.2.1', files))
        files['mods/m7/pic 7.png'] = noise('new', 5_000)
        wanted = self.publish('2026.1.2.2', files)
        self.assertLess(self.pack().stat().st_size, 6_000)
        self.assert_updates('2026.1.2.2', wanted)
        self.assertLess(self.releases.bytes_sent, self.whole() / 100)

    def test_versions_behind_with_everything_that_can_happen_to_a_file(self):
        first = {f'keep/{i}.bin': noise(i, 20_000) for i in range(60)}
        first |= {'moves/here.bin': noise('moves', 90_000), 'goes.txt': b'gone soon', 'mods/a/twin.txt': b'same\r\n' * 50,
                  'mods/b/twin.txt': b'same\r\n' * 50, 'empty.txt': b'', 'becomes/a/folder': b'now a file', 'text.bat': b'@echo off\r\n',
                  "odd/it's [so] {1} #%20 &.txt": b'odd', 'odd/\u00e9t\u00e9 \u96e8.txt': b'accents'}
        self.friend.install(self.publish('2026.1.2.1', first))
        second = {**first, 'text.bat': b'@echo on\r\nrem\n', 'keep/3.bin': noise('3b', 30_000), 'late/deep/er/x.lua': b'x = 1\n' * 900}
        self.publish('2026.1.2.9', second)
        third = {**second, 'moved/there.bin': second['moves/here.bin'], 'filled.txt': b'', 'empty.txt': b'full', 'becomes': b'a file'}
        for gone in ('moves/here.bin', 'goes.txt', 'becomes/a/folder'):
            del third[gone]
        self.publish('2026.1.3.1', {**third, 'keep/9.bin': b'for one version'})
        wanted = self.publish('2026.2.1.1', third)
        (self.friend.app / 'keep/5.bin').unlink()
        (self.friend.app / 'keep/6.bin').write_bytes(noise('damaged', 20_000))
        (self.friend.app / 'keep/7.bin').write_bytes(noise(7, 20_000)[:9_000])
        (self.friend.app / 'left over by hand.txt').write_bytes(b'?')
        self.assert_updates('2026.2.1.1', wanted)
        self.assertLess(self.releases.bytes_sent, 200_000)

    def test_line_endings_and_left_out_files_are_those_of_the_zip(self):
        files = {'.gitattributes': b'*.bat text eol=crlf\nsecret.txt export-ignore\n', 'a.bat': b'one\ntwo\n', 'secret.txt': b's', 'b.bin': noise('b', 50_000)}
        self.friend.install(self.publish('2026.1.2.1', files))
        wanted = self.publish('2026.1.2.2', {**files, 'a.bat': b'one\nthree\n'})
        self.assertEqual(wanted['a.bat'], b'one\r\nthree\r\n')
        self.assertNotIn('secret.txt', wanted)
        self.assert_updates('2026.1.2.2', wanted)

    def test_a_second_push_of_the_same_version(self):
        files = {f'{i}.bin': noise(i, 30_000) for i in range(20)}
        self.friend.install(self.publish('2026.1.2.1', files))
        self.publish('2026.1.2.2', {**files, 'x.bin': noise('x', 3_000)})
        wanted = self.publish('2026.1.2.2', {**files, 'x.bin': noise('y', 3_000)})
        self.assert_updates('2026.1.2.2', wanted)

    def test_a_hundred_versions_behind_needs_few_downloads(self):
        files = {f'mods/{i}.bin': noise(i, 12_000) for i in range(300)}
        self.friend.install(self.publish('2026.1.1.1', files))
        most_packs = 0
        for number in range(1, 111):
            files[f'mods/{number * 37 % 300}.bin'] = noise(('v', number), 14_000)
            files[f'new/{number}.bin'] = noise(('n', number), number % 7 * 9_000)
            version = f'2026.2.{number // 10 + 1}.{number}'
            wanted = self.publish(version, files)
            most_packs = max(most_packs, self.last_list.read_text('utf-8').count('\npack '))
        self.assert_updates(version, wanted)
        self.assertLessEqual(len(self.releases.requests), 15)
        self.assertLessEqual(most_packs, 12)

    def test_files_damaged_all_over_need_few_downloads(self):
        files = {f'mods/{i:03}.bin': noise(i, 70_000) for i in range(200)}
        wanted = self.publish('2026.1.1.1', files)
        self.friend.install(wanted)
        for i in range(0, 200, 4):
            (self.friend.app / f'mods/{i:03}.bin').unlink()
        code = self.friend.update('2026.1.1.1')
        self.assertIn(code, (0, 1))
        self.assertLessEqual(len(self.releases.requests), 31)


class BadConnections(Case):
    def setUp(self):
        super().setUp()
        files = {f'keep/{i}.bin': noise(i, 100_000) for i in range(60)}
        self.friend.install(self.publish('2026.1.2.1', files))
        self.wanted = self.publish('2026.1.2.2', {**files, 'one.bin': noise('one', 900_000), 'two.bin': noise('two', 900_000)})
        self.size_of_list = self.last_list.stat().st_size

    def test_what_arrived_is_not_downloaded_again(self):
        self.releases.bytes_before_it_breaks = self.size_of_list + 1_200_000
        self.assertEqual(self.friend.update('2026.1.2.2'), 2, self.friend.output)
        self.assertEqual(self.friend.state, 'broke')
        self.assertFalse(self.friend.new.exists())
        self.assertGreater(int(self.friend.done), 1_100_000)
        self.releases.be_well()
        self.assert_updates('2026.1.2.2', self.wanted)
        self.assertLess(self.releases.bytes_sent, self.size_of_list + 700_000)
        self.assertEqual(int(self.friend.all), 1_800_000 + len('2026.1.2.2'))

    def test_a_connection_that_drops_now_and_then_gets_there(self):
        self.releases.pack_bytes_a_connection = 500_000
        self.assert_updates('2026.1.2.2', self.wanted)
        self.assertLess(self.releases.bytes_sent, self.size_of_list + 1_900_000)

    def test_a_server_that_knows_no_ranges(self):
        self.releases.knows_ranges = False
        self.releases.bytes_before_it_breaks = self.size_of_list + 1_200_000
        self.assertEqual(self.friend.update('2026.1.2.2'), 2)
        self.releases.bytes_before_it_breaks = None
        self.assert_updates('2026.1.2.2', self.wanted)

    def test_a_place_that_gives_nothing_is_left_for_the_whole_zip(self):
        self.releases.answer = 503
        self.assert_takes_whole('2026.1.2.2')
        self.assert_takes_whole('2026.1.2.2', RVF_FILES='http://127.0.0.1:1')
        self.releases.be_well()
        self.releases.bytes_before_it_breaks = self.size_of_list
        self.assert_takes_whole('2026.1.2.2')

    def test_an_answer_that_never_comes_later_keeps_what_arrived(self):
        self.releases.bytes_before_it_breaks = self.size_of_list + 1_200_000
        self.assertEqual(self.friend.update('2026.1.2.2'), 2)
        self.assertEqual(self.friend.update('2026.1.2.2', RVF_FILES='http://127.0.0.1:1'), 2)
        self.assertEqual(self.friend.state, 'broke')
        self.releases.be_well()
        self.assert_updates('2026.1.2.2', self.wanted)
        self.assertLess(self.releases.bytes_sent, self.size_of_list + 700_000)

    def test_a_download_that_was_ready_but_never_used_is_not_fetched_again(self):
        self.assert_updates('2026.1.2.2', self.wanted)
        self.assert_updates('2026.1.2.2', self.wanted)
        self.assertEqual(self.releases.bytes_sent, self.size_of_list)

    def test_a_second_run_waits_for_the_first(self):
        self.releases.seconds_a_megabyte = 3
        first = threading.Thread(target=self.friend.update, args=['2026.1.2.2'])
        first.start()
        time.sleep(3)
        second = Friend.__new__(Friend)
        second.__dict__.update(self.friend.__dict__)
        self.assertEqual(second.update('2026.1.2.2', forget=False), 0, second.output)
        first.join()
        self.assertTrue(read_tree(self.friend.new) == self.wanted)
        self.assertLess(self.releases.bytes_sent, 2 * self.size_of_list + 1_900_000)


class BadAssets(Case):
    def setUp(self):
        super().setUp()
        files = {f'keep/{i}.bin': noise(i, 50_000) for i in range(30)}
        files['text.lua'] = b'local a = 1\n' * 5_000
        self.friend.install(self.publish('2026.1.2.1', files))
        self.wanted = self.publish('2026.1.2.2', {**files, 'one.bin': noise('one', 90_000), 'text.lua': b'local b = 2\n' * 5_000})

    def rewrite_list(self, change, end=None):
        body = change(self.last_list.read_bytes().rpartition(b'end ')[0].decode('utf-8')).encode('utf-8')
        self.last_list.write_bytes(body + f'end {end or hashlib.sha256(body).hexdigest()}\n'.encode())

    def test_a_pack_that_is_wrong(self):
        good = self.pack().read_bytes()
        flipped = [good[:at] + bytes([good[at] ^ 1]) + good[at + 1:] for at in (0, 45_000, len(good) - 20, len(good) - 1)]
        for name, bad in {**{f'flipped {i}': bad for i, bad in enumerate(flipped)}, 'cut': good[:-30], 'cut early': good[:40], 'empty': b'',
                          'another': noise('another', len(good))}.items():
            with self.subTest(name):
                shutil.rmtree(self.friend.base / 'download', ignore_errors=True)
                self.pack().write_bytes(bad)
                if self.friend.update('2026.1.2.2') == 0:
                    self.assertTrue(read_tree(self.friend.new) == self.wanted, 'exit 0 with wrong files')
                    self.assertEqual(name, 'flipped 2', 'only the end of a deflated piece can change without a trace')
                else:
                    self.assert_takes_whole('2026.1.2.2')
        self.pack().write_bytes(good)
        self.assert_updates('2026.1.2.2', self.wanted)

    def test_a_pack_that_is_missing(self):
        self.pack().unlink()
        self.assert_takes_whole('2026.1.2.2')

    def test_damage_on_the_way_is_fetched_again(self):
        self.releases.bytes_before_it_breaks = self.last_list.stat().st_size + 50_000
        self.assertEqual(self.friend.update('2026.1.2.2'), 2)
        for part in (self.friend.base / 'download' / 'parts').iterdir():
            part.write_bytes(bytes(part.stat().st_size))
        self.releases.be_well()
        self.assert_updates('2026.1.2.2', self.wanted)

    def test_a_list_that_is_wrong(self):
        good = self.last_list.read_bytes()
        for name, bad in {'cut': good[:-100], 'cut at a line': good[:good.rindex(b'end ')], 'changed': good.replace(b'one.bin', b'0ne.bin'),
                          'empty': b'', 'a web page': b'<html>Sign in to the wifi</html>', 'later kind': good.replace(b'files 1', b'files 2', 1),
                          'not text': noise('list', 5_000), 'more after it': good + b'file'}.items():
            with self.subTest(name):
                self.last_list.write_bytes(bad)
                self.assert_takes_whole('2026.1.2.2')

    def test_a_list_that_means_harm(self):
        good = self.last_list.read_bytes()
        before = read_tree(self.folder / 'repo'), sorted(self.folder.iterdir())
        for name in ('../../evil.txt', '../evil.txt', '/evil.txt', 'C:/evil.txt', 'C:evil.txt', '..\\..\\evil.txt', 'a/../../evil.txt', 'a//evil.txt', './evil.txt',
                     'a/.. /evil.txt', 'nul', 'a/COM1.txt', 'evil.txt.', 'evil.txt:stream', 'evil\r', '//host/share/evil.txt', 'KEEP/1.bin', 'keep/1.bin/x'):
            with self.subTest(name):
                self.last_list.write_bytes(good)
                self.rewrite_list(lambda body: body.replace(' one.bin\n', f' {name}\n'))
                self.assert_takes_whole('2026.1.2.2')
        for name, change in {
                'pack elsewhere': lambda body: body.replace('pack files-2026.1.2/', 'pack files-2026.1.2/../../'),
                'pack of a stranger': lambda body: body.replace('pack files', 'pack http://127.0.0.1:1/files'),
                'no such pack': lambda body: re.sub(r'(file \w+ \d+) \d+ ', r'\1 77 ', body),
                'another version': lambda body: body.replace('version 2026.1.2.2', 'version 2026.1.2.1'),
                'another size': lambda body: re.sub(r'(file \w+) 90000 ', r'\1 90001 ', body),
                'no files': lambda body: re.sub(r'(?m)^file .*\n', '', body)}.items():
            with self.subTest(name):
                self.last_list.write_bytes(good)
                self.rewrite_list(change)
                self.assert_takes_whole('2026.1.2.2')
        self.assertEqual((read_tree(self.folder / 'repo'), sorted(self.folder.iterdir())), before)


class WholeZipInstead(Case):
    def setUp(self):
        super().setUp()
        self.files = {f'{i}.bin': noise(i, 40_000) for i in range(20)}
        self.first = self.publish('2026.1.2.1', self.files)
        self.friend.install(self.first)

    def test_no_list(self):
        self.assert_takes_whole('2026.1.2.2')
        self.assertLess(self.friend.seconds, 10)
        self.assert_takes_whole('2026.1.2.2', wait=4)
        self.assertGreater(self.friend.seconds, 4)

    def test_a_list_that_comes_later(self):
        wanted = self.publish('2026.1.2.2', {**self.files, 'x.txt': b'x'})
        hidden = self.last_list.with_suffix('.hidden')
        self.last_list.rename(hidden)
        threading.Timer(5, hidden.rename, [self.last_list]).start()
        self.assert_updates('2026.1.2.2', wanted, wait=60)
        self.assertGreater(self.friend.seconds, 4)

    def test_an_older_version_than_the_one_on_the_pc(self):
        self.friend.install(self.publish('2026.1.2.10', {**self.files, 'x.txt': b'x'}))
        self.assert_takes_whole('2026.1.2.1')
        self.assertIn('newer', self.friend.words)
        self.assertEqual(self.releases.requests, [])

    def test_everything_changed(self):
        self.publish('2026.1.2.2', {f'{i}.bin': noise(('n', i), 40_000) for i in range(20)})
        self.assert_takes_whole('2026.1.2.2')
        self.assertLess(self.releases.bytes_sent, 10_000)

    def test_a_trial_branch_or_no_setup_or_a_strange_version(self):
        self.assert_takes_whole('2026.1.2.1', wait=60, RVF_FILES=None, RVF_BRANCH='claude/x')
        self.assertLess(self.friend.seconds, 10)
        self.assert_takes_whole('../2026.1.2.1')
        shutil.rmtree(self.friend.app)
        self.assert_takes_whole('2026.1.2.1')
        self.assertEqual(self.releases.requests, [])


class Publisher(Case):
    def refusal(self, files, *words):
        self.commit('2026.1.2.1', files)
        ran = subprocess.run([sys.executable, str(PUBLISHER), str(self.out), '--repo', str(self.repo), *words], capture_output=True, text=True)
        self.assertNotEqual(ran.returncode, 0)
        self.assertEqual(ran.stdout, '')

    def test_refuses_what_it_cannot_publish_rightly(self):
        self.publish('2026.1.2.1', {'a': b'a'})
        cut = self.folder / 'cut.txt'
        cut.write_bytes(self.last_list.read_bytes()[:-9])
        self.refusal({'a': b'b'}, '--before', str(cut))
        if os.name != 'nt':
            self.refusal({'aux.lua': b''})
            self.refusal({'Same.txt': b'1', 'same.txt': b'2'})

    def test_a_push_without_new_contents_uploads_only_a_list(self):
        files = {'a.bin': noise('a', 9_000), 'v.txt': b'2026.1.2.2'}
        self.publish('2026.1.2.1', files)
        shutil.copy(self.last_list, self.folder / 'before.txt')
        self.last_list = self.folder / 'before.txt'
        shutil.rmtree(self.out / 'files-2026.1.2')
        self.publish('2026.1.2.2', files)
        self.assertEqual([path.name for path in (self.out / 'files-2026.1.2').iterdir()], ['2026.1.2.2.txt'])


class BigModels(Case):
    def setUp(self):
        super().setUp()
        self.mod = self.friend.base / "mods in the game's folder" / 'RVFGuns'
        self.ours = {'42/mod.info': b'id=RVFGuns', '42/media/lua/x.lua': b'x = 1'}
        write_tree(self.mod, self.ours)
        self.models = {f'42/media/models_X/gun {i}.x': noise(i, 40_000) for i in range(40)}
        self.models |= {'42/media/textures/skin.png': noise('skin', 300_000), '42/media/models_X/twin.x': noise(3, 40_000), '42/media/models_X/text.x': b'mesh ' * 9_000}
        self.list = None
        self.pack_models(1, self.models)

    def pack_models(self, number, models):
        folder = self.folder / 'packed' / 'RVFGuns'
        shutil.rmtree(folder, ignore_errors=True)
        write_tree(folder, models)
        before = ['--before', str(self.list)] if self.list else []
        ran = subprocess.run([sys.executable, str(MODEL_PACKER), str(self.out), str(folder), '--number', str(number), '--repository', 'someone/models', *before],
                             capture_output=True, text=True)
        self.assertEqual(ran.returncode, 0, ran.stderr)
        self.list = Path(ran.stdout.strip())

    def complete(self, *words, **environment):
        self.releases.requests.clear()
        ran = subprocess.run([POWERSHELL, '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', str(CLIENT), '-Base', str(self.friend.base), '-Models', str(self.list),
                              '-Into', str(self.mod), *words], env={**os.environ, 'RVF_FILES': self.releases.address, **environment}, capture_output=True, timeout=110)
        self.state, _, _, self.words = (self.friend.base / 'get-models.txt').read_text('utf-8').strip().split('|')
        self.output = (self.words, ran.stdout, ran.stderr)
        return ran.returncode

    def assert_complete(self, models):
        self.assertEqual(self.complete(), 0, self.output)
        self.assertEqual(self.state, 'done')
        self.assertTrue(read_tree(self.mod) == {**self.ours, **models}, 'the mod is not what was packed')
        self.assertFalse((self.friend.base / 'models').exists())

    def test_they_come_once(self):
        self.assert_complete(self.models)
        self.assertLess(self.releases.bytes_sent, 40 * 40_000 + 301_000)
        self.assert_complete(self.models)
        self.assertEqual(self.releases.requests, [])

    def test_a_newer_set_brings_only_what_changed(self):
        self.assert_complete(self.models)
        newer = {**self.models, '42/media/models_X/gun 5.x': noise('better', 41_000), '42/media/models_X/new.x': noise('new', 20_000)}
        self.pack_models(2, newer)
        self.assert_complete(newer)
        self.assertLess(self.releases.bytes_sent, 62_000)

    def test_a_newer_model_that_keeps_arriving_damaged_leaves_the_one_before(self):
        self.assert_complete(self.models)
        self.pack_models(2, {**self.models, '42/media/models_X/gun 5.x': noise('better', 41_000), '42/media/models_X/text.x': b'net ' * 9_000})
        good = self.pack().read_bytes()
        self.pack().write_bytes(noise('wrong', len(good)))
        self.assertEqual(self.complete(), 1, self.output)
        self.assertTrue(read_tree(self.mod) == {**self.ours, **self.models})

    def test_a_break_then_the_rest(self):
        self.releases.bytes_before_it_breaks = 900_000
        self.assertEqual(self.complete(), 2, self.output)
        self.assertEqual(self.state, 'broke')
        self.releases.be_well()
        self.assert_complete(self.models)
        self.assertLess(self.releases.bytes_sent, 40 * 40_000 + 301_000 - 850_000)

    def test_stopped_by_the_player(self):
        stop = self.folder / 'stop.flag'
        self.releases.seconds_a_megabyte = 8
        threading.Timer(5, stop.write_bytes, [b'stop']).start()
        started = time.monotonic()
        self.assertEqual(self.complete('-StopFile', str(stop)), 2, self.output)
        self.assertEqual(self.state, 'stopped')
        self.assertLess(time.monotonic() - started, 10)
        self.releases.be_well()
        self.assert_complete(self.models)
        self.assertLess(self.releases.bytes_sent, 40 * 40_000 + 301_000 - 100_000)

    def test_damaged_files_are_replaced_and_untouched_ones_only_looked_at(self):
        self.assert_complete(self.models)
        folder = self.mod / '42/media/models_X'
        (folder / 'gun 1.x').write_bytes(noise('damaged', 40_000))
        (folder / 'gun 2.x').write_bytes(noise(2, 40_000)[:100])
        (folder / 'gun 4.x').unlink()
        os.utime(folder / 'gun 6.x')
        self.assert_complete(self.models)
        self.assertLess(self.releases.bytes_sent, 200_000)
        self.assertGreater(self.releases.bytes_sent, 3 * 40_000 - 1)

    def test_what_cannot_be_had_leaves_the_mod_as_it_was(self):
        good = self.list.read_bytes()
        pack = self.pack()
        kept = pack.read_bytes()
        for name, break_it in {'no pack': pack.unlink, 'a wrong pack': lambda: pack.write_bytes(noise('wrong', len(kept))),
                               'a damaged list': lambda: self.list.write_bytes(good[:-90]), 'a list of another kind': lambda: self.list.write_bytes(b'?')}.items():
            with self.subTest(name):
                break_it()
                self.assertEqual(self.complete(), 1, self.output)
                self.assertEqual(read_tree(self.mod), self.ours)
                pack.write_bytes(kept)
                self.list.write_bytes(good)
        self.assert_complete(self.models)

    def test_the_list_says_where_they_are(self):
        self.assertIn(b'\nfrom https://github.com/someone/models/releases/download\n', self.list.read_bytes())
        body = self.list.read_bytes().rpartition(b'end ')[0].replace(b'from https://github.com/', b'from http://127.0.0.1/')
        self.list.write_bytes(body + f'end {hashlib.sha256(body).hexdigest()}\n'.encode())
        self.assertEqual(self.complete(), 1, self.output)
        self.assertEqual(self.releases.requests, [])


class TheRealSetup(Case):
    def test_one_version_behind_takes_seconds(self):
        packed = subprocess.run(['git', '-C', str(TOOLS.parent), 'archive', '--format=tar', 'HEAD'], check=True, stdout=subprocess.PIPE).stdout
        with tarfile.open(fileobj=io.BytesIO(packed)) as tar:
            files = {entry.name: tar.extractfile(entry).read() for entry in tar if entry.isfile()}
        self.friend.install(self.publish('2030.1.1.1', files))
        wanted = self.publish('2030.1.1.2', {**files, 'CHANGES.txt': b'2030.1.1.2 A small change\r\n' + files['CHANGES.txt'], 'new.png': noise('png', 300_000)})
        self.assert_updates('2030.1.1.2', wanted)
        print(f'\nreal setup: {len(wanted)} files, {self.releases.bytes_sent} of {self.whole()} bytes, {len(self.releases.requests)} requests, '
              f'{self.friend.seconds:.1f} s', file=sys.stderr)
        self.assertLess(self.releases.bytes_sent, self.whole() / 50)
        self.assertLess(self.friend.seconds, 30)


def serve(folder, port_file, bytes_before_it_breaks):
    releases = Releases(folder)
    releases.bytes_before_it_breaks = int(bytes_before_it_breaks) or None
    port_file = Path(port_file)
    port_file.write_text(str(releases.server_address[1]))
    while True:
        time.sleep(0.2)
        half_written = port_file.with_suffix('.sent-new')
        half_written.write_text(str(releases.bytes_sent))
        half_written.replace(port_file.with_suffix('.sent'))


if __name__ == '__main__':
    if sys.argv[1:2] == ['--serve']:
        serve(*sys.argv[2:])
    if not POWERSHELL:
        sys.exit('No PowerShell here: name one in RVF_POWERSHELL')
    unittest.main()
