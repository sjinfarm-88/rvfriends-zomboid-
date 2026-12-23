import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image
import numpy as np
def clean(a):
    a=a.copy(); a[a[:,:,3]==0,:3]=0; return Image.fromarray(a)

import gen, faces
out = sys.argv[1]
for sex in ('M', 'F'):
    d = os.path.join(out, sex); os.makedirs(d, exist_ok=True)
    for f, (name, p) in enumerate(faces.FACES[sex], 1):
        for tone in range(1, 6):
            for colour, tag in ((None, ''), (gen.OWN_SKIN[tone - 1], 'own')):
                base, _ = gen.build(p, sex, tone, colour)
                clean(base).save(os.path.join(d, 'Face%d_%d%s.png' % (f, tone, tag)))
        for tone_id, colour in gen.ELVEN_SKIN.items():
            base, _ = gen.build(p, sex, gen.nearest_tone(colour), colour)
            clean(base).save(os.path.join(d, 'Face%d_%s.png' % (f, tone_id)))
        for side, tag in ((-1, 'L'), (1, 'R')):
            clean(gen.iris_layer(p, side)).save(os.path.join(d, 'Eye%d_%s.png' % (f, tag)))
    ref = faces.BASE_M if sex == 'M' else faces.BASE_F
    for b, (name, bp) in enumerate(faces.BROWS, 1):
        clean(gen.brow_layer(ref, bp)).save(os.path.join(d, 'Brows%d.png' % b))
print('done')
