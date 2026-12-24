#!/usr/bin/env python3
"""changed_files.py and installer/GetChanges.ps1 together, over HTTP: python3 tools/test_changed_files.py"""
import http.server
import os
import random
import shutil
import subprocess
import tempfile
import threading
import unittest
from pathlib import Path

import changed_files

FETCHER = Path(__file__).resolve().parent.parent / "installer" / "GetChanges.ps1"
SHELL = os.environ.get("RVF_SHELL") or ("powershell" if os.name == "nt" else shutil.which("pwsh"))
READY, WHOLE, BROKE = 0, 1, 2


class Site(http.server.SimpleHTTPRequestHandler):
    asked, spoil, breaks_off, appears_after = [], set(), {}, {}

    def do_GET(self):
        name = self.path.lstrip("/")
        self.asked.append(name)
        if self.asked.count(name) <= self.appears_after.get(name, 0):
            return self.send_error(404)
        file = Path(self.directory, name)
        if not file.is_file():
            return self.send_error(404)
        data = file.read_bytes()
        if name in self.spoil:
            data = data[:-1] + bytes([data[-1] ^ 1])
        self.send_response(200)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        if self.breaks_off.get(name, 0) > 0:
            self.breaks_off[name] -= 1
            self.wfile.write(data[: len(data) // 2])
            self.close_connection = True
            return None
        return self.wfile.write(data)

    def log_message(self, *_):
        pass


def noise(seed, size):
    return random.Random(seed).randbytes(size)


def tree(folder):
    return {p.relative_to(folder).as_posix(): p.read_bytes() for p in Path(folder).rglob("*") if p.is_file()}


class ChangedFiles(unittest.TestCase):
    def setUp(self):
        self.room = Path(tempfile.mkdtemp(prefix="rvf changes [test] "))
        self.addCleanup(shutil.rmtree, self.room, True)
        self.repo, self.site, self.base = self.room / "repo", self.room / "site", self.room / "John Smith"
        self.repo.mkdir()
        self.site.mkdir()
        self.git("init", "-q")
        self.git("config", "core.autocrlf", "false")
        self.listed = ""
        for name in "asked", "spoil", "breaks_off", "appears_after":
            getattr(Site, name).clear()
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), lambda *a: Site(*a, directory=str(self.site)))
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        self.address = f"http://127.0.0.1:{server.server_port}"
        self.first = {
            "version.txt": b"2026.12.24.1\n",
            "installer/setup.ps1": b"one\r\ntwo\r\n",
            "mods/Body/Big/skin.png": noise("skin", 900_000),
            "mods/Body/Big/empty.txt": b"",
            "mods/Fixes/Small [1]/42/a b.lua": b"return 1\n",
        }
        self.publish(self.first)

    def git(self, *args):
        subprocess.run(["git", "-C", str(self.repo), "-c", "user.name=t", "-c", "user.email=t@t", *args], check=True)

    def publish(self, files):
        for old in self.repo.iterdir():
            if old.name != ".git":
                shutil.rmtree(old) if old.is_dir() else old.unlink()
        for path, content in files.items():
            (self.repo / path).parent.mkdir(parents=True, exist_ok=True)
            (self.repo / path).write_bytes(content)
        self.git("add", "-A")
        self.git("commit", "-q", "--allow-empty", "-m", "x")
        self.listed = changed_files.build(self.repo, self.site, self.listed).read_text(encoding="utf-8")
        return self.listed

    def install(self, files):
        shutil.rmtree(self.base / "app", True)
        for path, content in files.items():
            (self.base / "app" / path).parent.mkdir(parents=True, exist_ok=True)
            (self.base / "app" / path).write_bytes(content)

    def fetch(self, version, wait=0):
        Site.asked.clear()
        env = {k: v for k, v in os.environ.items() if k != "RVF_BRANCH"} | {"RVF_FILES": self.address}
        done = subprocess.run([SHELL, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(FETCHER), "-Base", str(self.base),
                               "-Version", version, "-WaitForList", str(wait)], env=env, capture_output=True, text=True, timeout=120)
        note = self.base / "get-changes.txt"
        self.said = note.read_text(encoding="utf-8") if note.exists() else done.stdout + done.stderr
        return done.returncode

    def packs_asked(self):
        return [name for name in Site.asked if name.endswith(".zip")]

    def second(self, **more):
        return {**self.first, "version.txt": b"2026.12.24.2\n", "mods/Fixes/Small [1]/42/a b.lua": b"return 2\n", **more}

    def test_only_the_change_is_fetched_and_the_setup_is_whole(self):
        after = self.second(**{"mods/Vehicles/New/new.lua": b"new"})
        del after["installer/setup.ps1"]
        self.install(self.first)
        self.publish(after)
        self.assertEqual(self.fetch("2026.12.24.2"), READY, self.said)
        self.assertEqual(tree(self.base / "download" / "new"), after)
        self.assertEqual(tree(self.base / "app"), self.first)
        self.assertEqual(len(self.packs_asked()), 1)
        self.assertLess((self.site / self.packs_asked()[0]).stat().st_size, 1000)
        self.assertFalse((self.base / "packs").exists())

    def test_a_moved_file_is_not_fetched_again(self):
        after = self.second()
        after["mods/Bodies/Big/skin.png"] = after.pop("mods/Body/Big/skin.png")
        self.install(self.first)
        self.publish(after)
        self.assertEqual(self.fetch("2026.12.24.2"), READY, self.said)
        self.assertEqual(tree(self.base / "download" / "new"), after)
        self.assertLess(sum((self.site / p).stat().st_size for p in self.packs_asked()), 1000)

    def test_someone_who_was_away_gets_several_versions_at_once(self):
        self.install(self.first)
        self.publish(self.second())
        third = {**self.second(), "version.txt": b"2026.12.25.1\n", "mods/Vehicles/New/new.lua": b"new"}
        self.publish(third)
        self.assertEqual(self.fetch("2026.12.25.1"), READY, self.said)
        self.assertEqual(tree(self.base / "download" / "new"), third)
        self.assertEqual({p.split("/")[0] for p in self.packs_asked()}, {"files-2026.12.24", "files-2026.12.25"})

    def test_a_damaged_and_a_missing_file_here_are_replaced(self):
        big = {**self.second(), "mods/Body/Other/other.png": noise("other", 17_000_000)}
        self.publish(big)
        here = {**big, "mods/Fixes/Small [1]/42/a b.lua": b"return 9\n", "not ours.txt": b"left over"}
        del here["version.txt"]
        self.install(here)
        self.assertEqual(self.fetch("2026.12.24.2"), READY, self.said)
        self.assertEqual(tree(self.base / "download" / "new"), big)

    def test_the_whole_download_when_that_is_smaller(self):
        self.install({"version.txt": b"2026.12.20.1\n"})
        self.assertEqual(self.fetch("2026.12.24.1"), READY, self.said)
        whole = next(line for line in self.listed.splitlines() if line.startswith("whole"))
        (self.site / "files-2026.12.24" / "2026.12.24.1.txt").write_bytes(self.listed.replace(whole, "whole\t1000").encode())
        self.assertEqual(self.fetch("2026.12.24.1"), WHOLE, self.said)
        self.assertEqual(self.packs_asked(), [])

    def test_the_whole_download_without_a_list_and_with_one_from_the_future(self):
        self.install(self.first)
        self.assertEqual(self.fetch("2026.12.24.7"), WHOLE, self.said)
        (self.site / "files-2026.12.24" / "2026.12.24.8.txt").write_text("RV Friends files 2\nversion\t2026.12.24.8\n")
        self.assertEqual(self.fetch("2026.12.24.8"), WHOLE, self.said)

    def test_a_list_that_comes_a_little_later(self):
        self.install(self.first)
        self.publish(self.second())
        Site.appears_after["files-2026.12.24/2026.12.24.2.txt"] = 1
        self.assertEqual(self.fetch("2026.12.24.2", wait=30), READY, self.said)

    def test_a_pack_that_arrives_changed_is_never_used(self):
        self.install(self.first)
        self.publish(self.second())
        Site.spoil.update(p.relative_to(self.site).as_posix() for p in self.site.rglob("*.zip"))
        self.assertEqual(self.fetch("2026.12.24.2"), WHOLE, self.said)
        self.assertEqual(tree(self.base / "app"), self.first)
        self.assertEqual(tree(self.base / "download" / "new"), {})

    def test_a_broken_connection_is_tried_again_and_what_arrived_is_kept(self):
        after = self.second(**{"mods/A/a.png": noise("a", 9_000_000), "mods/B/b.png": noise("b", 9_000_000)})
        self.install(self.first | {"mods/Body/Big/huge.png": b""})
        self.publish(after)
        packs = sorted(p.relative_to(self.site).as_posix() for p in self.site.rglob("2026.12.24.2-*.zip"))
        self.assertEqual(len(packs), 2)
        whole = self.listed.replace("whole\t", "whole\t9")
        (self.site / "files-2026.12.24" / "2026.12.24.2.txt").write_bytes(whole.encode())
        Site.breaks_off[packs[0]] = 1
        Site.breaks_off[packs[1]] = 9
        self.assertEqual(self.fetch("2026.12.24.2"), BROKE, self.said)
        Site.breaks_off.clear()
        kept = {p.name for p in (self.base / "packs").iterdir()}
        self.assertEqual(self.fetch("2026.12.24.2"), READY, self.said)
        self.assertEqual(tree(self.base / "download" / "new"), after)
        self.assertLessEqual(len(self.packs_asked()), 3 - len(kept))

    def test_a_path_out_of_the_folder_is_refused(self):
        self.install(self.first)
        listed = self.site / "files-2026.12.24" / "2026.12.24.1.txt"
        for path in "../out.txt", "a/../../out.txt", "/out.txt", "C:/out.txt", "a\\..\\out.txt":
            listed.write_bytes(self.listed.replace("version.txt", path).encode())
            self.assertEqual(self.fetch("2026.12.24.1"), WHOLE, self.said)
            self.assertIn("makes no sense", self.said)

    def test_an_unchanged_commit_needs_no_new_pack_and_many_small_ones_are_joined(self):
        before = self.listed
        self.publish(self.first)
        self.assertEqual([l for l in before.splitlines() if l[:4] in ("pack", "file")], [l for l in self.listed.splitlines() if l[:4] in ("pack", "file")])
        files = dict(self.first)
        self.addCleanup(setattr, changed_files, "MOST_PACKS", changed_files.MOST_PACKS)
        changed_files.MOST_PACKS = 4
        for n in range(2, 8):
            files = {**files, "version.txt": f"2026.12.24.{n}\n".encode(), f"mods/M/{n}.lua": str(n).encode()}
            self.publish(files)
        self.assertLess(self.listed.count("\npack\t"), 5)


if __name__ == "__main__":
    unittest.main()
