"""The PDA's perk pictures: one white sheet in two sizes, and the Lua list of what stands where. See docs/MAINTAINING.md."""
import re
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

COLUMNS, ROWS, MARGIN = 32, 16, 1
HERE = Path(__file__).parent
MOD = HERE.parents[1] / "mods/Careers/RVFHandheld/42/media"
SHAPES = {"disc": '<circle cx="12" cy="12" r="11.5" fill="#fff"/>', "diamond": '<path d="M12 .5 23.5 12 12 23.5 .5 12Z" fill="#fff"/>'}


def drawing(name, svg_folder):
    if name in SHAPES:
        return SHAPES[name]
    path = re.search(r'<path d="([^"]+)"', (svg_folder / f"{name}.svg").read_text()).group(1)
    return f'<path d="{path}" fill="#fff"/>'


def sheet(names, svg_folder, cell, chromium, folder):
    inner = cell - 2 * MARGIN
    shapes = [f'<g transform="translate({i % COLUMNS * cell + MARGIN} {i // COLUMNS * cell + MARGIN}) scale({inner / 24})">'
              f"{drawing(name, svg_folder)}</g>" for i, name in enumerate(names)]
    width, height = COLUMNS * cell, ROWS * cell
    html, shot = Path(folder, f"{cell}.html"), Path(folder, f"{cell}.png")
    html.write_text(f'<body style="margin:0"><svg width="{width}" height="{height}">{"".join(shapes)}</svg>')
    subprocess.run([chromium, "--headless", "--no-sandbox", "--hide-scrollbars", "--force-device-scale-factor=1",
                    "--default-background-color=00000000", f"--window-size={width},{height}",
                    f"--screenshot={shot}", html.as_uri()], check=True, capture_output=True)
    picture = Image.new("RGBA", (width, height), "white")
    picture.putalpha(Image.open(shot).convert("RGBA").getchannel("A"))
    picture.save(MOD / f"ui/RVFHandheld/icons{cell}.png")


def lua_list(ids):
    lines, line = [], "   "
    for name in ids:
        if len(line) + len(name) > 140:
            lines.append(line)
            line = "   "
        line += f' "{name}",'
    return "\n".join(lines + [line])


def main(svg_folder, chromium):
    icons = [("disc", "disc"), ("diamond", "diamond")] + [tuple(line.split()) for line in (HERE / "list.txt").read_text().splitlines()]
    if len(icons) > COLUMNS * ROWS:
        sys.exit(f"The sheet holds {COLUMNS * ROWS} pictures, the list has {len(icons)}")
    with tempfile.TemporaryDirectory() as folder:
        for cell in (32, 64):
            sheet([source for _, source in icons], Path(svg_folder), cell, chromium, folder)
    (MOD / "lua/client/RVFHandheld/IconList.lua").write_text(
        "-- Written by tools/handheld-icons/build.py\nRVFHandheld.ICON_COLUMNS = %d\nRVFHandheld.ICONS = {\n%s\n}\n"
        % (COLUMNS, lua_list(name for name, _ in icons)))
    print(f"{len(icons)} pictures")


main(*sys.argv[1:3])
