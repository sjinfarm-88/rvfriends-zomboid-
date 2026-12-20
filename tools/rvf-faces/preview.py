import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image
import gen, faces

def comp(sex, tone, p, brow, eyeL, eyeR, browC):
    skin = np.asarray(Image.open(gen.REF + '%sBody0%d.png' % ('Male' if sex == 'M' else 'Female', tone)).convert('RGBA').resize((512, 512), Image.BICUBIC))
    im = Image.fromarray(skin)
    base, _ = gen.build(p, sex, tone)
    im.alpha_composite(Image.fromarray(base))
    for side, c in ((-1, eyeL), (1, eyeR)):
        ir = gen.iris_layer(p, side).astype(float)
        ir[:, :, :3] *= np.array(c)[None, None, :]
        im.alpha_composite(Image.fromarray(ir.astype(np.uint8)))
    br = gen.brow_layer(p, brow).astype(float)
    br[:, :, :3] *= np.array(browC)[None, None, :]
    im.alpha_composite(Image.fromarray(br.astype(np.uint8)))
    return im

if __name__ == '__main__':
    sex = sys.argv[1]; out = sys.argv[2]
    tiles = []
    for i, (name, p) in enumerate(faces.FACES[sex]):
        tone = 1 + i % 5
        im = comp(sex, tone, p, faces.BROWS[i % len(faces.BROWS)][1], (0.35, 0.55, 0.8), (0.35, 0.55, 0.8) if i != 3 else (0.45, 0.6, 0.3), (0.32, 0.22, 0.15))
        tiles.append(im.crop((208, 20, 304, 124)).resize((288, 312), Image.NEAREST))
    sheet = Image.new('RGBA', (288 * 4, 312 * 2))
    for i, t in enumerate(tiles): sheet.paste(t, ((i % 4) * 288, (i // 4) * 312))
    sheet.save(out)
