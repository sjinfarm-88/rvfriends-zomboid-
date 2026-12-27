"""Lists maps in the given media folders that no picture finds, and pictures that miss a map of their name."""
import re
import sys
from pathlib import Path

SOURCE = Path(__file__).parent / "42/src/rvfriends/normals/MapStore.java"
MAP = re.compile(r"_(?:n|orm)\.png$")


def shared_name():
    return re.compile(re.search(r'VARIANT = Pattern\.compile\("(.+)"\)', SOURCE.read_text()).group(1))


def pictures(folders):
    return {path.relative_to(folder).as_posix().lower() for folder in map(Path, folders) for path in folder.rglob("*.png")}


def misses(files):
    variant = shared_name()
    maps = {MAP.sub("", file) for file in files if MAP.search(file)}
    names = {file.removesuffix(".png") for file in files if not MAP.search(file)}
    used = {name: name if name in maps else variant.sub("", "/" + name).removeprefix("/") for name in names}
    lost = [f"no picture finds the map of {base}" for base in sorted(maps - set(used.values()))]
    bare = [
        f"{name} goes without the map of {base}"
        for name in sorted(names)
        for base in sorted(maps)
        if used[name] not in maps and name.startswith(base + "_")
    ]
    return lost + bare


if __name__ == "__main__":
    found = misses(pictures(sys.argv[1:]))
    print("\n".join(found) or "every map is found, and no picture misses one of its name")
    sys.exit(bool(found))
