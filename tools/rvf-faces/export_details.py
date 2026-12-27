import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image
import layers as Ly
import numpy as np


def clean(a):
    a = a.copy(); a[a[:, :, 3] == 0, :3] = 0; return Image.fromarray(a)


out = os.path.join(sys.argv[1], 'Detail')
os.makedirs(out, exist_ok=True)
files = {}
for i in range(len(Ly.AGE_LEVELS)):
    files['Age%d' % (i + 1)] = Ly.age_layer(i)
for level in range(len(Ly.FRECKLE_LEVELS)):
    for spread in range(len(Ly.FRECKLE_SPREADS)):
        files['Freckles%d' % (level * 2 + spread + 1)] = Ly.freckles_layer(level, spread)
for i in range(len(Ly.MOLES)):
    files['Moles%d' % (i + 1)] = Ly.moles_layer(i)
for i in range(len(Ly.SCARS)):
    files['Scar%d' % (i + 1)] = Ly.scar_layer(i)
for k, name in enumerate(('Liner', 'Shadow', 'Blush', 'Lips')):
    for s in range(3):
        files['%s%d' % (name, s + 1)] = Ly.makeup_layer(k, s)
for s in range(3):
    files['Lips%d' % (s + 4)] = Ly.makeup_layer(3, s, 'M')
for i in range(len(Ly.MARKS)):
    files['Mark%d' % (i + 1)] = Ly.mark_layer(i)
for name, a in files.items():
    clean(a).save(os.path.join(out, name + '.png'))
print(len(files), 'files')
