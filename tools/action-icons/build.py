"""Draws the action pictures of list.txt (our name, Material Design Icons name) as white 128 px PNGs with an alpha channel.

python3 tools/action-icons/build.py <@mdi/svg folder> <chromium>
"""
import re
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

SIZE, COLUMNS = 128, 10
HERE = Path(__file__).parent
OUT = HERE.parents[1] / "mods/Interface/RVFRadial/42/media/ui/RVFUI/actions"


def sheet(icons, svg_folder):
    shapes = []
    for i, (_, source) in enumerate(icons):
        path = re.search(r'<path d="([^"]+)"', (svg_folder / f"{source}.svg").read_text()).group(1)
        x, y = i % COLUMNS * SIZE, i // COLUMNS * SIZE
        shapes.append(f'<path transform="translate({x} {y}) scale({SIZE / 24})" d="{path}" fill="#fff"/>')
    width, height = COLUMNS * SIZE, -(-len(icons) // COLUMNS) * SIZE
    page = f'<body style="margin:0"><svg width="{width}" height="{height}">{"".join(shapes)}</svg>'
    return page, width, height


def main(svg_folder, chromium):
    icons = [line.split() for line in (HERE / "list.txt").read_text().splitlines() if line]
    page, width, height = sheet(icons, Path(svg_folder))
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.png"):
        old.unlink()
    with tempfile.TemporaryDirectory() as folder:
        html, shot = Path(folder, "sheet.html"), Path(folder, "sheet.png")
        html.write_text(page)
        subprocess.run([chromium, "--headless", "--no-sandbox", "--hide-scrollbars", "--force-device-scale-factor=1",
                        "--default-background-color=00000000", f"--window-size={width},{height}",
                        f"--screenshot={shot}", html.as_uri()], check=True, capture_output=True)
        alpha = Image.open(shot).convert("RGBA").getchannel("A")
    for i, (name, _) in enumerate(icons):
        x, y = i % COLUMNS * SIZE, i // COLUMNS * SIZE
        picture = Image.new("RGBA", (SIZE, SIZE), "white")
        picture.putalpha(alpha.crop((x, y, x + SIZE, y + SIZE)))
        picture.save(OUT / f"{name}.png")
    print(f"{len(icons)} pictures in {OUT}")


main(*sys.argv[1:3])
