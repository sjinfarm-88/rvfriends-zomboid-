"""Draws the letters of the PDA's screens on sheets: python3 build.py <folder with the .ttf files>"""
import pathlib
import sys

from PIL import Image, ImageDraw, ImageFont

FACES = {
    "head": ("oswald-600.ttf", (18, 21, 25, 30, 36, 43, 52, 62)),
    "typed": ("special-elite-400.ttf", (18, 21, 25, 30, 36)),
    "digits": ("DSEG7Classic-Bold.ttf", (21, 30, 40)),
    "body": ("barlow-condensed-600.ttf", (15, 18, 21, 25, 30, 36, 43, 52)),
    "hand": ("permanent-marker-400.ttf", (21, 25, 30, 36, 43)),
}
SHEETS = {"a": ("head", "typed", "digits"), "b": ("body", "hand")}
CHARS = [chr(c) for c in range(33, 127)] + list("\u00b0\u00b7\u00bd\u00bc\u00be\u2019\u2013") + [chr(c) for c in range(0xC0, 0x100)]
ONLY = {"digits": list("0123456789-:.")}
WIDE, HIGH, GAP = 1024, 2048, 2

MOD = pathlib.Path(__file__).resolve().parents[2] / "mods/Careers/RVFHandheld/42/media"


class Sheet:
    def __init__(self, name):
        self.name, self.image = name, Image.new("L", (WIDE, HIGH))
        self.x = self.y = self.tallest = 0

    def place(self, char, font):
        left, top, right, bottom = font.getbbox(char)
        width, height = right - left, bottom - top
        if self.x + width + GAP > WIDE:
            self.x, self.y, self.tallest = 0, self.y + self.tallest + GAP, 0
        if self.y + height > HIGH:
            raise SystemExit(f"sheet {self.name} is full")
        ImageDraw.Draw(self.image).text((self.x - left, self.y - top), char, font=font, fill=255)
        cell = f"{ord(char)} {self.x} {self.y} {width} {height} {left} {top} {font.getlength(char):.2f}"
        self.x, self.tallest = self.x + width + GAP, max(self.tallest, height)
        return cell

    def save(self):
        white = Image.new("L", self.image.size, 255)
        Image.merge("RGBA", (white, white, white, self.image)).save(MOD / f"ui/RVFHandheld/letters-{self.name}.png")
        print(self.name, "rows used:", self.y + self.tallest)


def face_list(face, sheet, fonts):
    name, sizes = FACES[face]
    rows = []
    for size in sizes:
        font = ImageFont.truetype(str(fonts / name), size)
        ascent, descent = font.getmetrics()
        tallest_first = sorted(ONLY.get(face, CHARS), key=lambda char: font.getbbox(char)[1] - font.getbbox(char)[3])
        cells = [f"32 0 0 0 0 0 0 {font.getlength(' '):.2f}"] + [sheet.place(char, font) for char in tallest_first]
        rows.append(f'        {{ size = {size}, height = {ascent + descent}, cells = "{";".join(cells)}" }},')
    return f'    {face} = {{\n        sheet = "{sheet.name}",\n' + "\n".join(rows) + "\n    },\n"


def main():
    fonts, body = pathlib.Path(sys.argv[1]), ""
    for name, faces in SHEETS.items():
        sheet = Sheet(name)
        body += "".join(face_list(face, sheet, fonts) for face in faces)
        sheet.save()
    target = MOD / "lua/client/RVFHandheld/LetterList.lua"
    target.write_text('require "RVFHandheld/Core"\n\nRVFHandheld.LETTERS = {\n' + body + "}\n")


main()
