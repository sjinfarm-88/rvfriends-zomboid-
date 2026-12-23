import sys, os, json, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import median_filter, gaussian_filter

REF = os.environ.get('PZ_BODY_TEXTURES', 'ref') + '/'
S = 2
SS = 4
CX = 127.5       # face centre line in game texels

# The skin of our own bodies (RVFBodyModel) round the face, tones 1 to 5; it is less yellow than the game's
OWN_SKIN = [(247, 197, 167), (241, 182, 145), (203, 144, 107), (149, 99, 73), (107, 71, 55)]

# TONE_COLOURS of the body mod, in the order of ELVEN_TONES in FaceKit.lua. The game darkens soft edges of a tinted picture, so each tone has its own
ELVEN_SKIN = {
    'HighElfMoon': (248, 213, 198), 'HighElfRose': (244, 198, 182), 'HighElfGold': (238, 194, 146),
    'WoodElfFawn': (222, 172, 132), 'WoodElfOlive': (190, 143, 103), 'WoodElfCopper': (172, 120, 90), 'WoodElfBark': (124, 84, 61),
    'DarkElfMoonpale': (206, 196, 206), 'DarkElfAsh': (158, 149, 162), 'DarkElfSlate': (110, 106, 122), 'DarkElfObsidian': (68, 60, 74),
}

def game_skin(sex, tone):
    return np.asarray(Image.open(REF + '%sBody0%d.png' % ('Male' if sex == 'M' else 'Female', tone)).convert('RGB')).astype(float) / 255

def clean_skin(sex, tone):
    a = game_skin(sex, tone)
    out = a.copy()
    for c in range(3):
        ch = median_filter(a[:, :, c], size=9)
        out[:, :, c] = gaussian_filter(ch, 1.6)
    up = np.asarray(Image.fromarray((out * 255).astype(np.uint8)).resize((256 * S, 256 * S), Image.BICUBIC)).astype(float) / 255
    return up

def own_skin(sex, tone, colour):
    skin = clean_skin(sex, tone)
    face = mask_of(ellipse(CX, 39.5, 17.5, 13.5)) > 0.5
    return skin * (np.array(colour) / 255 / np.median(skin[face], axis=0))

def canvas():
    return Image.new('L', (256 * S * SS, 256 * S * SS), 0)

def P(x, y):
    return (x * S * SS, y * S * SS)

def mask_of(draw_fn, blur=0.0):
    im = canvas()
    draw_fn(ImageDraw.Draw(im))
    im = im.resize((256 * S, 256 * S), Image.LANCZOS)
    a = np.asarray(im).astype(float) / 255
    if blur > 0:
        a = gaussian_filter(a, blur * S)
    return a

def ellipse(cx, cy, rx, ry):
    return lambda d: d.ellipse([P(cx - rx, cy - ry), P(cx + rx, cy + ry)], fill=255)

def poly(points):
    return lambda d: d.polygon([P(x, y) for x, y in points], fill=255)

def mirror_pts(pts):
    return [(2 * CX - x, y) for x, y in pts]

def lerp(a, b, t):
    return a + (b - a) * t

def eye_shape(p, side):
    w = p['eyeW']; h = p['eyeH']; tilt = p['eyeTilt']
    cx = CX - p['eyeGap'] if side < 0 else CX + p['eyeGap']
    cy = p['eyeY']
    pts = []
    for i in range(24):
        t = i / 23
        x = lerp(-w, w, t)
        top = h * math.sin(math.pi * t) ** p['lidCurve'] * (1 - p['lidHeavy'] * 0.35)
        pts.append((x, -top - tilt * x / w))
    for i in range(24):
        t = 1 - i / 23
        x = lerp(-w, w, t)
        bot = h * 0.75 * math.sin(math.pi * t) ** 0.9
        pts.append((x, bot - tilt * x / w))
    return [(cx + (x * side * -1 if side < 0 else x), cy + y) for x, y in pts], (cx, cy)

def nearest_tone(colour):
    return 1 + min(range(5), key=lambda i: abs(sum(OWN_SKIN[i]) - sum(colour)))

def build(p, sex, tone, colour=None):
    skin = own_skin(sex, tone, colour) if colour else clean_skin(sex, tone)
    H = 256 * S
    col = skin.copy()
    def shade(mask, rgb, amount):
        nonlocal col
        m = (mask * amount)[:, :, None]
        col = col * (1 - m) + col * np.array(rgb)[None, None, :] * m

    # structure: sockets, cheekbones, nose sides, jaw, chin
    for side in (-1, 1):
        ex = CX + side * p['eyeGap']
        shade(mask_of(ellipse(ex, p['eyeY'] - 0.6, p['eyeW'] + 1.9, 2.4), 1.5), (0.80, 0.70, 0.66), p['socket'])
        shade(mask_of(ellipse(CX + side * 10.5, 41.5, 3.2, 5.0), 2.0), (0.90, 0.85, 0.83), p['cheek'])
    shade(mask_of(poly([(CX - 1.2, 35), (CX - p['noseW'] - 0.6, 42.5), (CX - p['noseW'] + 0.6, 43.2), (CX - 0.4, 38)]), 0.8), (0.80, 0.74, 0.72), 0.55)
    shade(mask_of(poly(mirror_pts([(CX - 1.2, 35), (CX - p['noseW'] - 0.6, 42.5), (CX - p['noseW'] + 0.6, 43.2), (CX - 0.4, 38)])), 0.8), (0.86, 0.80, 0.78), 0.35)
    shade(mask_of(ellipse(CX, p['noseY'] + 0.8, p['noseW'] * 0.95, 0.9), 0.5), (0.62, 0.52, 0.50), 0.75)
    for side in (-1, 1):
        shade(mask_of(ellipse(CX + side * (p['noseW'] * 0.55), p['noseY'] + 0.6, 0.6, 0.45), 0.2), (0.45, 0.36, 0.34), 0.8)
    shade(mask_of(ellipse(CX, p['noseY'] - 1.5, 0.9, 2.8), 0.9), (1.10, 1.08, 1.06), 0.35)
    shade(mask_of(ellipse(CX, p['mouthY'] + p['lipLo'] + 0.45, 2.6 * p['chinW'], 0.3), 0.35), (0.84, 0.78, 0.76), 0.55)
    shade(mask_of(ellipse(CX, p['mouthY'] - 1.8, 0.7, 1.0), 0.5), (0.85, 0.79, 0.77), 0.5)

    # lips
    lw = p['mouthW']; my = p['mouthY']
    up = [(CX - lw, my)] + [(CX - lw + t * lw, my - p['lipUp'] * math.sin(math.pi * t / 1.0) ** 0.6 + (0.35 if 0.4 < t < 0.6 else 0) * p['cupid']) for t in [i / 12 for i in range(1, 12)]] + [(CX, my - p['lipUp'] * 0.75)]
    up = up + mirror_pts(up[::-1])
    lo = [(CX - lw, my)] + [(CX - lw + 2 * lw * t, my + p['lipLo'] * math.sin(math.pi * t) ** 0.8) for t in [i / 24 for i in range(1, 24)]] + [(CX + lw, my)]
    lipc = np.array(p['lipTint'])
    shade(mask_of(poly(up), 0.25), lipc * 0.92, 0.85)
    shade(mask_of(poly(lo), 0.25), lipc, 0.8)
    shade(mask_of(poly([(CX - lw - 0.2, my - 0.22), (CX + lw + 0.2, my - 0.22), (CX + lw + 0.2, my + 0.1), (CX - lw - 0.2, my + 0.1)]), 0.12), (0.48, 0.34, 0.33), 0.8)

    # eyes: white, lid line, lashes (iris is its own layer)
    eye_masks = []
    for side in (-1, 1):
        pts, c = eye_shape(p, side)
        m = mask_of(poly(pts), 0.15)
        eye_masks.append(m)
        white = np.array([0.90, 0.88, 0.85]) * (1.0 - 0.07 * tone)
        mm = m[:, :, None] * 0.92
        col = col * (1 - mm) + white[None, None, :] * mm
        lid = mask_of(lambda d, pts=pts: d.line([P(x, y) for x, y in pts[:24]], fill=255, width=int(0.75 * S * SS * (1.25 if sex == 'F' else 1.0))), 0.1)
        shade(lid, (0.22, 0.16, 0.14), 0.95)
        crease = [(x, y - p['eyeH'] * 0.9 - 0.4) for x, y in pts[3:21]]
        shade(mask_of(lambda d, cr=crease: d.line([P(x, y) for x, y in cr], fill=255, width=int(0.45 * S * SS)), 0.25), (0.62, 0.52, 0.48), 0.5 * (1 - p['lidHeavy']))
        lower = pts[24:]
        shade(mask_of(lambda d, lw_=lower: d.line([P(x, y + 0.15) for x, y in lw_], fill=255, width=int(0.35 * S * SS)), 0.2), (0.66, 0.56, 0.52), 0.45)

    # cover area: where this layer is opaque
    cover = mask_of(ellipse(CX, 39.5, 17.5, 13.5), 2.2)
    cover = np.clip(cover * 1.25, 0, 1)
    alpha = cover
    rgba = np.dstack([np.clip(col, 0, 1), alpha])
    return (rgba * 255 + 0.5).astype(np.uint8), [m for m in eye_masks]

def iris_layer(p, side, style='round'):
    pts, (cx, cy) = eye_shape(p, side)
    eye = mask_of(poly(pts), 0.1)
    r = p['eyeH'] * 1.05
    H = 256 * S
    yy, xx = np.mgrid[0:H, 0:H] / S
    d = np.sqrt((xx - cx) ** 2 + (yy - (cy + 0.1)) ** 2)
    iris = np.clip((r - d) * S * 0.9, 0, 1)
    g = 0.55 + 0.45 * np.clip(d / r, 0, 1)
    g = g * (1 - 0.35 * np.clip((cy - yy) / r + 0.4, 0, 1))
    pupil = np.clip((r * 0.36 - d) * S * 1.2, 0, 1)
    lum = g * (1 - pupil)
    hl = np.clip((0.35 - np.sqrt((xx - cx - r * 0.35) ** 2 + (yy - cy + r * 0.35) ** 2)) * S * 2, 0, 1)
    lum = np.maximum(lum, hl)
    a = iris * eye
    rgba = np.dstack([lum, lum, lum, a])
    return (np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8)

def brow_layer(p, b):
    out = np.zeros((256 * S, 256 * S))
    for side in (-1, 1):
        ex = CX + side * p['eyeGap']
        inner = ex - side * (p['eyeW'] + b['in'])
        outer = ex + side * (p['eyeW'] + b['out'])
        y0 = p['eyeY'] - p['eyeH'] - b['lift']
        pts_top, pts_bot = [], []
        for i in range(21):
            t = i / 20
            x = lerp(inner, outer, t)
            arch = b['arch'] * math.sin(math.pi * min(1, t / b['peak']) * 0.5) if t <= b['peak'] else b['arch'] * (1 - (t - b['peak']) / (1 - b['peak'])) ** 1.4
            th = lerp(b['thickIn'], b['thickOut'], t)
            yc = y0 - arch + b['tiltIn'] * (1 - t)
            pts_top.append((x, yc - th * 0.5))
            pts_bot.append((x, yc + th * 0.5))
        m = mask_of(poly(pts_top + pts_bot[::-1]), 0.25)
        out = np.maximum(out, m)
    hair = np.random.default_rng(b['seed']).random(out.shape)
    hair = gaussian_filter(hair, (0.3, 1.2))
    hair = (hair - hair.min()) / (hair.max() - hair.min())
    alpha = out * (0.55 + 0.45 * hair) * b['dense']
    lum = 0.85 + 0.15 * hair
    rgba = np.dstack([lum, lum, lum, alpha])
    return (np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8)
