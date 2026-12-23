"""neutral.py TEXTURES: FaceN_tint.png from FaceN_1own.png, with the skin near white so that the game can colour it as an elven tone"""
import os, sys
import numpy as np
from PIL import Image

SKIN = (247, 197, 167)
LEVEL = 0.97

for sex in 'MF':
    for face in range(1, 9):
        path = os.path.join(sys.argv[1], sex, 'Face%d_%s.png' % (face, '%s'))
        a = np.asarray(Image.open(path % '1own').convert('RGBA')).astype(float)
        a[:, :, :3] = np.clip(a[:, :, :3] / SKIN * LEVEL, 0, 1) * 255
        a[a[:, :, 3] == 0, :3] = 0
        Image.fromarray(np.round(a).astype('uint8')).save(path % 'tint')
