#!/usr/bin/env python3
"""Packs the files of a commit that no earlier pack holds, and writes the list installer/GetChanges.ps1 reads.

    python3 tools/changed_files.py OUT [--before LIST]      see docs/MAINTAINING.md, "What an update downloads"
"""
import argparse
import hashlib
import io
import subprocess
import sys
import zipfile
from pathlib import Path

FIRST_LINE = "RV Friends files 1"
PACK_BYTES = 16_000_000
MOST_PACKS = 100
SMALL_PACK_BYTES = 2_000_000


def git(repo, *args, stdin=None):
    return subprocess.run(["git", "-C", str(repo), *args], input=stdin, stdout=subprocess.PIPE, check=True).stdout


def files_of(repo, commit):
    """{path: content} exactly as the commit has them, which is also what GitHub's own zip holds."""
    rows = [row.split(b"\t", 1) for row in git(repo, "ls-tree", "-r", "-z", commit).split(b"\0") if row]
    blobs = [(path.decode(), meta.split()[2]) for meta, path in rows if meta.split()[1] == b"blob"]
    out, at, files = git(repo, "cat-file", "--batch", stdin=b"\n".join(blob for _, blob in blobs) + b"\n"), 0, {}
    for path, _ in blobs:
        head_end = out.index(b"\n", at)
        size = int(out[at:head_end].split()[2])
        files[path] = out[head_end + 1:head_end + 1 + size]
        at = head_end + size + 2
    return files


def read_list(text):
    lines = text.splitlines()
    if not lines or lines[0] != FIRST_LINE:
        raise ValueError("this is not a list of ours")
    packs, held = {}, {}
    for line in lines[1:]:
        kind, *rest = line.split("\t")
        if kind == "pack":
            packs[rest[0]] = (int(rest[1]), rest[2])
        elif kind == "file":
            held[rest[0]] = rest[2]
    return packs, held


def merge_small(packs, held):
    """Many small packs mean many small downloads for someone who was away: forget them, so their files go into new ones."""
    if len(packs) <= MOST_PACKS:
        return held
    small = {name for name, (size, _) in packs.items() if size < SMALL_PACK_BYTES}
    return {sha: name for sha, name in held.items() if name not in small}


def new_packs(contents):
    """Groups of files, in the order given, that stay under PACK_BYTES unless one file is larger by itself."""
    group, size = [], 0
    for sha, content in contents:
        if group and size + len(content) > PACK_BYTES:
            yield group
            group, size = [], 0
        group.append((sha, content))
        size += len(content)
    if group:
        yield group


def zip_of(group):
    held = io.BytesIO()
    with zipfile.ZipFile(held, "w", zipfile.ZIP_DEFLATED) as out:
        for sha, content in group:
            out.writestr(zipfile.ZipInfo(sha), content, zipfile.ZIP_DEFLATED)
    return held.getvalue()


def build(repo, out, before="", commit="HEAD"):
    files = files_of(repo, commit)
    version = files["version.txt"].decode().strip()
    folder = "files-" + version.rsplit(".", 1)[0]
    packs, held = read_list(before) if before else ({}, {})
    sha_of = {path: hashlib.sha256(content).hexdigest() for path, content in files.items()}
    in_use = {sha: held[sha] for sha in sha_of.values() if sha in held}
    in_use = merge_small({name: packs[name] for name in set(in_use.values())}, in_use)
    missing = {sha_of[path]: files[path] for path in sorted(files) if sha_of[path] not in in_use}
    (out / folder).mkdir(parents=True, exist_ok=True)
    for group in new_packs(missing.items()):
        data = zip_of(group)
        sha = hashlib.sha256(data).hexdigest()
        name = f"{folder}/{version}-{sha[:12]}.zip"
        (out / name).write_bytes(data)
        packs[name] = (len(data), sha)
        in_use.update((content_sha, name) for content_sha, _ in group)
    whole = len(git(repo, "archive", "--format=zip", commit))
    lines = [FIRST_LINE, f"version\t{version}", f"commit\t{git(repo, 'rev-parse', commit).decode().strip()}", f"whole\t{whole}"]
    lines += [f"pack\t{name}\t{packs[name][0]}\t{packs[name][1]}" for name in sorted(set(in_use.values()))]
    lines += [f"file\t{sha_of[path]}\t{len(files[path])}\t{in_use[sha_of[path]]}\t{path}" for path in sorted(files)]
    listed = out / folder / f"{version}.txt"
    listed.write_bytes(("\n".join(lines) + "\n").encode())
    return listed


def main():
    ask = argparse.ArgumentParser(description=__doc__)
    ask.add_argument("out", type=Path)
    ask.add_argument("--before", type=Path)
    ask.add_argument("--repo", type=Path, default=Path(__file__).resolve().parent.parent)
    ask.add_argument("--commit", default="HEAD")
    given = ask.parse_args()
    listed = build(given.repo, given.out, given.before.read_text(encoding="utf-8") if given.before else "", given.commit)
    fresh = sorted(listed.parent.glob("*.zip"))
    print(f"{listed}: {len(fresh)} new packs, {sum(p.stat().st_size for p in fresh) / 1e6:.1f} MB", file=sys.stderr)
    print(listed.parent.name)


if __name__ == "__main__":
    main()
