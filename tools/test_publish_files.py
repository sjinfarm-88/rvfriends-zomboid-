"""Runs publish_files.sh against a stand-in for GitHub's releases: python3 tools/test_publish_files.py"""
import json
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent


class Publishing(unittest.TestCase):
    def setUp(self):
        holder = tempfile.TemporaryDirectory(prefix='rvf-publish-')
        self.addCleanup(holder.cleanup)
        self.folder = Path(holder.name)
        self.repo, self.github = self.folder / 'repo', self.folder / 'github'
        for new in (self.repo / 'tools', self.github, self.folder / 'bin'):
            new.mkdir(parents=True)
        for tool in ('changed_files.py', 'publish_files.sh'):
            shutil.copy(TOOLS / tool, self.repo / 'tools')
        gh = self.folder / 'bin' / 'gh'
        gh.write_text(f'#!/bin/sh\nexec "{sys.executable}" "{TOOLS / "stand_in_gh.py"}" "$@"\n')
        gh.chmod(0o755)
        self.git('init', '-q')
        self.contents = random.Random(1)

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
        variables = {**os.environ, 'PATH': f'{self.folder / "bin"}{os.pathsep}{os.environ["PATH"]}', 'STAND_IN_GITHUB': str(self.github),
                     'STAND_IN_BREAKS': breaks, 'GITHUB_REPOSITORY': 'o/r', 'GITHUB_SHA': 'x', 'GITHUB_OUTPUT': str(output)}
        ran = subprocess.run(['sh', 'tools/publish_files.sh'], cwd=self.repo, env=variables, capture_output=True, text=True)
        self.said = ran.stdout + ran.stderr
        return output.read_text().strip() if ran.returncode == 0 else 'failed'

    def noise(self, size=50_000):
        return self.contents.randbytes(size)

    def online(self):
        return {f"{asset['tag']}/{asset['name']}": asset for release in json.loads((self.github / 'releases.json').read_text())['releases']
                for asset in release['assets'] if asset['state'] == 'uploaded'}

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


if __name__ == '__main__':
    unittest.main()
