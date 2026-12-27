"""Runs publish_files.sh and publish_models.sh against a stand-in for GitHub's releases: python3 tools/test_publish_files.py"""
import json
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
import unittest.mock
from pathlib import Path

import changed_files

TOOLS = Path(__file__).resolve().parent


class OnAStandIn(unittest.TestCase):
    def setUp(self):
        holder = tempfile.TemporaryDirectory(prefix='rvf-publish-')
        self.addCleanup(holder.cleanup)
        self.folder = Path(holder.name)
        self.github = self.folder / 'github'
        for new in (self.github, self.folder / 'bin'):
            new.mkdir()
        gh = self.folder / 'bin' / 'gh'
        gh.write_text(f'#!/bin/sh\nexec "{sys.executable}" "{TOOLS / "stand_in_gh.py"}" "$@"\n')
        gh.chmod(0o755)
        self.contents = random.Random(1)

    def run_script(self, *words, folder=None, breaks='', **variables):
        ran = subprocess.run(['sh', *map(str, words)], cwd=folder, capture_output=True, text=True, env={
            **os.environ, 'PATH': f'{self.folder / "bin"}{os.pathsep}{os.environ["PATH"]}', 'STAND_IN_GITHUB': str(self.github),
            'STAND_IN_BREAKS': breaks, 'GITHUB_REPOSITORY': 'o/r', 'GITHUB_SHA': 'x', **variables})
        self.said = ran.stdout + ran.stderr
        return ran.returncode

    def noise(self, size=50_000):
        return self.contents.randbytes(size)

    def online(self):
        return {f"{asset['tag']}/{asset['name']}": asset for release in json.loads((self.github / 'releases.json').read_text())['releases']
                for asset in release['assets'] if asset['state'] == 'uploaded'}


class Publishing(OnAStandIn):
    def setUp(self):
        super().setUp()
        self.repo = self.folder / 'repo'
        (self.repo / 'tools').mkdir(parents=True)
        for tool in ('changed_files.py', 'publish_files.sh'):
            shutil.copy(TOOLS / tool, self.repo / 'tools')
        self.git('init', '-q')

    def git(self, *words):
        who = ['-c', 'user.name=t', '-c', 'user.email=t@t', '-c', 'commit.gpgsign=false']
        return subprocess.run(['git', '-C', str(self.repo), *who, *words], check=True, capture_output=True, text=True).stdout.strip()

    def commit(self, version, **files):
        (self.repo / 'version.txt').write_text(version)
        for name, content in files.items():
            (self.repo / name).write_bytes(content)
        self.git('add', '-A')
        self.git('commit', '-q', '--allow-empty', '-m', version)

    def publish(self, breaks=''):
        output = self.folder / 'output'
        output.write_text('')
        code = self.run_script('tools/publish_files.sh', folder=self.repo, breaks=breaks, GITHUB_OUTPUT=str(output))
        return output.read_text().strip() if code == 0 else 'failed'

    def assert_lists_are_whole(self, *versions):
        online = self.online()
        lists = [name for name in online if name.endswith('.txt')]
        self.assertEqual({Path(name).stem for name in lists}, set(versions))
        for name in lists:
            for pack in re.findall(r'(?m)^pack (\S+)$', (self.github / 'files' / name).read_text()):
                self.assertIn(pack, online, f'{name} points to a pack that is not online')

    def test_only_new_contents_are_uploaded(self):
        self.commit('2026.1.2.1', a=self.noise(500_000))
        self.assertEqual(self.publish(), 'changed=yes', self.said)
        self.commit('2026.1.3.1', b=self.noise(3_000))
        self.assertEqual(self.publish(), 'changed=yes', self.said)
        self.assert_lists_are_whole('2026.1.2.1', '2026.1.3.1')
        self.assertLess(max(asset['size'] for name, asset in self.online().items() if '/2026.1.3.1' in name), 5_000)
        self.assertEqual(self.publish(), 'changed=no', self.said)

    def test_a_list_whose_upload_broke_off_does_not_stop_the_next_ones(self):
        self.commit('2026.1.2.1', a=self.noise())
        self.publish()
        self.commit('2026.1.2.2', a=self.noise())
        self.assertEqual(self.publish(breaks='.txt'), 'failed')
        self.commit('2026.1.3.1', a=self.noise())
        self.assertEqual(self.publish(), 'changed=yes', self.said)
        self.assert_lists_are_whole('2026.1.2.1', '2026.1.3.1')
        self.git('checkout', '-q', 'HEAD^')
        self.assertEqual(self.publish(), 'changed=yes', self.said)
        self.assert_lists_are_whole('2026.1.2.1', '2026.1.2.2', '2026.1.3.1')

    def test_a_version_file_with_a_windows_line_end(self):
        self.commit('2026.1.2.1', a=self.noise(), **{'version.txt': b'2026.1.2.1\r\n'})
        self.assertEqual(self.publish(), 'changed=yes', self.said)
        self.assert_lists_are_whole('2026.1.2.1')

    def test_a_list_that_cannot_be_read_does_not_stop_the_next_ones(self):
        self.commit('2026.1.2.1', a=self.noise())
        self.publish()
        (self.github / 'files/files-2026.1.2/2026.1.2.1.txt').write_text('something else')
        self.commit('2026.1.2.2', a=self.noise())
        self.assertEqual(self.publish(), 'changed=yes', self.said)

    def test_running_an_old_version_again_leaves_its_pack_alone(self):
        self.commit('2026.1.2.1', a=self.noise())
        self.publish()
        self.commit('2026.1.2.2', b=self.noise(400_000))
        self.publish()
        old = self.git('rev-parse', 'HEAD')
        self.git('rm', '-q', 'b')
        self.commit('2026.1.2.3')
        self.publish()
        self.git('checkout', '-q', old)
        self.assertEqual(self.publish(breaks='.pack'), 'changed=yes', self.said)
        self.assert_lists_are_whole('2026.1.2.1', '2026.1.2.2', '2026.1.2.3')


class PublishingModels(OnAStandIn):
    def put(self, mod, name, content):
        path = self.folder / 'models' / mod / '42' / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(content)

    def publish(self, number, breaks=''):
        return self.run_script(TOOLS / 'publish_models.sh', self.folder / 'models', breaks=breaks, GITHUB_RUN_NUMBER=str(number))

    def packs_of(self, asset):
        return re.findall(r'(?m)^pack (\S+)$', (self.github / 'files' / asset).read_text())

    def test_each_mod_uploads_only_what_is_new(self):
        self.put('RVFGuns', 'a.x', self.noise(600_000))
        self.put('RVFWalls', 'b.obj', self.noise())
        self.assertEqual(self.publish(1), 0, self.said)
        self.put('RVFGuns', 'c.x', self.noise(4_000))
        self.assertEqual(self.publish(2), 0, self.said)
        self.assertIn('RVFWalls: nothing changed', self.said)
        online = self.online()
        self.assertEqual(sorted(name for name in online if name.endswith('.txt')), ['models-1/RVFGuns.txt', 'models-1/RVFWalls.txt', 'models-2/RVFGuns.txt'])
        self.assertEqual([pack.split('-')[1] for pack in self.packs_of('models-2/RVFGuns.txt')], ['1/RVFGuns', '2/RVFGuns'])
        self.assertLess(sum(asset['size'] for name, asset in online.items() if name.startswith('models-2/')), 6_000)
        self.assertEqual(self.publish(3), 0, self.said)
        self.assertEqual(self.online(), online)

    def test_an_upload_that_broke_off_is_made_good_by_the_next(self):
        self.put('RVFGuns', 'a.x', self.noise())
        for number, kind in enumerate(('.pack', '.txt'), 1):
            self.assertNotEqual(self.publish(number, breaks=kind), 0)
            self.assertFalse([name for name in self.online() if name.endswith('.txt')])
        self.assertEqual(self.publish(3), 0, self.said)
        for pack in self.packs_of('models-3/RVFGuns.txt'):
            self.assertIn(pack, self.online())

    def test_packs_stay_under_the_size_github_takes(self):
        pieces = {str(number): self.noise(40_000) for number in range(10)}
        with unittest.mock.patch.object(changed_files, 'MOST_BYTES_IN_A_PACK', 100_000):
            places = changed_files.write_packs(self.folder / 'models-1', 'RVFGuns', pieces)
        packs = {f'models-1/{pack.name}': pack.read_bytes() for pack in (self.folder / 'models-1').iterdir()}
        self.assertEqual([len(pack) for pack in packs.values()], [80_000] * 5)
        for digest, (pack, offset, stored) in places.items():
            self.assertEqual(packs[pack][offset:offset + stored], pieces[digest])


if __name__ == '__main__':
    unittest.main()
