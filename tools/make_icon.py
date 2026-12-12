# Draws the RV Friends icon (our own artwork: a white camper on a green tile) and writes gui/rvfriends.ico.
# Run: python tools/make_icon.py   (needs Pillow)
import os
from PIL import Image, ImageDraw

S = 1024
GREEN = (30, 107, 67, 255)
DARK = (18, 66, 42, 255)
WHITE = (255, 255, 255, 255)

img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.rounded_rectangle([32, 32, S - 32, S - 32], radius=200, fill=GREEN)

# camper body with a sloped cab at the front (right)
d.rounded_rectangle([150, 330, 700, 680], radius=56, fill=WHITE)
d.polygon([(660, 430), (790, 430), (874, 560), (874, 680), (660, 680)], fill=WHITE)
d.rounded_rectangle([640, 600, 874, 680], radius=30, fill=WHITE)
# roof vent
d.rounded_rectangle([300, 290, 470, 345], radius=20, fill=WHITE)
# windows and door
d.rounded_rectangle([215, 400, 395, 510], radius=22, fill=GREEN)
d.rounded_rectangle([450, 400, 590, 640], radius=22, fill=GREEN)
d.polygon([(690, 462), (772, 462), (832, 556), (690, 556)], fill=GREEN)
# ground line and wheels
d.rounded_rectangle([130, 668, 894, 700], radius=16, fill=WHITE)
for cx in (300, 730):
    d.ellipse([cx - 92, 608, cx + 92, 792], fill=DARK)
    d.ellipse([cx - 40, 660, cx + 40, 740], fill=WHITE)

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'gui', 'rvfriends.ico')
img256 = img.resize((256, 256), Image.LANCZOS)
img256.save(out, format='ICO', sizes=[(256, 256), (64, 64), (48, 48), (40, 40), (32, 32), (24, 24), (20, 20), (16, 16)])
img256.save('/tmp/icon-preview.png')
print('wrote', os.path.normpath(out), os.path.getsize(out), 'bytes')
