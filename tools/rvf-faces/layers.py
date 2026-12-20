import math
import numpy as np
from scipy.ndimage import gaussian_filter
from gen import S, CX, mask_of, poly, ellipse, lerp

H = 256 * S
YY, XX = np.mgrid[0:H, 0:H] / S


def rgba(alpha, lum=1.0):
    lum = np.broadcast_to(lum, alpha.shape)
    return (np.clip(np.dstack([lum, lum, lum, alpha]), 0, 1) * 255 + 0.5).astype(np.uint8)


def blob(cx, cy, rx, ry):
    return np.clip(1 - ((XX - cx) / rx) ** 2 - ((YY - cy) / ry) ** 2, 0, 1)


def stroke(points, width, soft=0.35):
    out = np.zeros((H, H))
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        dx, dy = x1 - x0, y1 - y0
        L2 = dx * dx + dy * dy or 1e-6
        t = np.clip(((XX - x0) * dx + (YY - y0) * dy) / L2, 0, 1)
        d = np.hypot(XX - (x0 + t * dx), YY - (y0 + t * dy))
        w = lerp(width[0], width[1], t) if isinstance(width, tuple) else width
        out = np.maximum(out, np.clip((w - d) / soft, 0, 1))
    return out


def both(fn):
    return np.maximum(fn(-1), fn(1))


def curve(p0, p1, bend, n=12):
    (x0, y0), (x1, y1) = p0, p1
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    nx, ny = -(y1 - y0), x1 - x0
    L = math.hypot(nx, ny) or 1
    cx, cy = mx + nx / L * bend, my + ny / L * bend
    return [((1 - t) ** 2 * x0 + 2 * (1 - t) * t * cx + t * t * x1, (1 - t) ** 2 * y0 + 2 * (1 - t) * t * cy + t * t * y1) for t in np.linspace(0, 1, n)]


AGE_LEVELS = ['Thirties', 'Forties', 'Fifties', 'Sixties', 'Old']


def age_layer(level):
    k = level + 1
    lines = np.zeros((H, H))
    for i in range(min(k, 4)):
        y = 22.5 - i * 2.2
        lines = np.maximum(lines, stroke(curve((CX - 9 + i, y), (CX + 9 - i, y), -0.8), 0.4, 0.6) * (0.16 + 0.06 * k))
    for side in (-1, 1):
        ex = CX + side * 10.2
        for j in range(min(k, 3)):
            a = math.radians(-25 + j * 25)
            pts = [(ex + side * math.cos(a) * r, 33 + math.sin(a) * r) for r in (0.6, 2.6 + 0.3 * k)]
            lines = np.maximum(lines, stroke(pts, (0.35, 0.08), 0.5) * (0.12 + 0.06 * k))
        nl = curve((CX + side * 3.2, 41.8), (CX + side * 5.6, 48.6), side * -0.9)
        lines = np.maximum(lines, stroke(nl, (0.7, 0.2), 0.7) * min(0.6, 0.15 + 0.09 * k))
        bag = blob(CX + side * 6.6, 36.2, 3.2, 1.1) * 0.06 * k
        lines = np.maximum(lines, bag)
        if k >= 3:
            jowl = curve((CX + side * 6.2, 49), (CX + side * 7.2, 51.6), side * 0.6)
            lines = np.maximum(lines, stroke(jowl, (0.5, 0.15), 0.6) * 0.06 * k)
            mar = curve((CX + side * 3.6, 47.5), (CX + side * 4.6, 51.2), side * 0.3)
            lines = np.maximum(lines, stroke(mar, (0.45, 0.12), 0.6) * 0.06 * k)
    if k >= 2:
        g = stroke([(CX - 1.1, 27.2), (CX - 0.8, 30.2)], 0.22) + stroke([(CX + 1.1, 27.2), (CX + 0.8, 30.2)], 0.22)
        lines = np.maximum(lines, np.clip(g, 0, 1) * 0.07 * k)
    face = blob(CX, 34, 23, 24)
    return rgba(np.clip(gaussian_filter(lines, 0.35 * S) * face, 0, 0.6), 1.0)


FRECKLE_LEVELS = ['Light', 'Some', 'Lots']
FRECKLE_SPREADS = ['Nose and cheeks', 'Whole face']


def freckles_layer(level, spread, seed=7):
    rng = np.random.default_rng(seed + 31 * spread)
    n = [70, 150, 280][level] * (1 if spread == 0 else 2)
    if spread == 0:
        zone = np.maximum(blob(CX, 39.5, 10.5, 4.5), blob(CX, 37.5, 2.2, 5.5))
    else:
        zone = np.maximum(blob(CX, 36, 18, 15), blob(CX, 22, 13, 8) * 0.6)
    out = np.zeros((H, H))
    tries = 0
    while n > 0 and tries < 20000:
        tries += 1
        x, y = rng.uniform(CX - 20, CX + 20), rng.uniform(12, 56)
        w = zone[int(y * S), int(x * S)]
        if rng.random() > w or eye_clear(x, y) or mouth_clear(x, y):
            continue
        r = rng.uniform(0.3, 0.75)
        out = np.maximum(out, blob(x, y, r, r * rng.uniform(0.75, 1.25)) ** 0.8 * rng.uniform(0.15, 0.45) * (0.6 + 0.4 * w))
        n -= 1
    return rgba(gaussian_filter(out, 0.25 * S), 1.0)


def eye_clear(x, y):
    return min(math.hypot((x - (CX - 6.5)) / 4.4, (y - 33) / 2.0), math.hypot((x - (CX + 6.5)) / 4.4, (y - 33) / 2.0)) < 1


def mouth_clear(x, y):
    return math.hypot((x - CX) / 4.8, (y - 46.6) / 1.4) < 1


MOLES = [('Cheek', [(CX - 8.5, 42.5)]), ('Lip', [(CX + 3.6, 44.6)]), ('Chin and jaw', [(CX + 5.5, 50.6), (CX - 9.5, 46.5)])]


def moles_layer(which):
    out = np.zeros((H, H))
    for x, y in MOLES[which][1]:
        out = np.maximum(out, blob(x, y, 0.55, 0.55) ** 0.5)
    return rgba(gaussian_filter(out, 0.12 * S) * 0.9, 1.0)


SCARS = [
    ('Brow cut', lambda: stroke(curve((CX - 9.5, 26.5), (CX - 6.0, 31.8), 0.4), (0.18, 0.32))),
    ('Cheek slash', lambda: stroke(curve((CX + 5.5, 37.5), (CX + 12.5, 45.5), -0.8), (0.42, 0.2))),
    ('Lip split', lambda: stroke([(CX + 1.6, 44.2), (CX + 2.1, 48.4)], (0.25, 0.18))),
    ('Jaw line', lambda: stroke(curve((CX - 13, 46), (CX - 7.0, 51.0), 1.0), (0.3, 0.42))),
    ('Claw marks', lambda: np.maximum.reduce([stroke(curve((CX - 15 + i * 2.2, 31 + i * 0.6), (CX - 9 + i * 2.2, 44 + i * 0.6), 0.5), (0.15, 0.3)) for i in range(3)])),
    ('Burn', lambda: burn(CX + 10.5, 40, 5.5, 6.5)),
]


def burn(cx, cy, rx, ry, seed=5):
    rng = np.random.default_rng(seed)
    n = gaussian_filter(rng.random((H, H)), 0.9 * S)
    n = (n - n.min()) / (n.max() - n.min())
    b = blob(cx, cy, rx, ry)
    shape = (b + (n - 0.5) * 0.9) * (b > 0)
    return np.clip(shape * 3, 0, 1) * (0.55 + 0.45 * n)


def scar_layer(which):
    m = np.clip(SCARS[which][1](), 0, 1)
    edge = np.clip(gaussian_filter(m, 0.35 * S) - m * 0.6, 0, 1)
    lum = 0.75 + 0.25 * m
    return rgba(np.clip(gaussian_filter(m, 0.12 * S) * 0.85 + edge * 0.25, 0, 0.9), lum)


MAKEUP = ['Eyeliner', 'Eye shadow', 'Blush', 'Lips']


def makeup_layer(kind, strength):
    s = [0.45, 0.7, 0.95][strength]
    if kind == 0:
        m = both(lambda side: stroke(curve((CX + side * 3.6, 32.0), (CX + side * 10.6, 31.6), side * 0.5), (0.16, 0.3)))
        m = np.maximum(m, both(lambda side: stroke([(CX + side * 10.4, 31.7), (CX + side * 11.9, 30.9)], (0.26, 0.05))))
        return rgba(gaussian_filter(m, 0.08 * S) * s, 1.0)
    if kind == 1:
        m = both(lambda side: blob(CX + side * 6.9, 31.0, 4.4, 1.9) ** 0.7)
        return rgba(gaussian_filter(m, 0.5 * S) * s * 0.8, 1.0)
    if kind == 2:
        m = both(lambda side: blob(CX + side * 9.4, 41.0, 4.2, 2.8))
        return rgba(gaussian_filter(m, 1.0 * S) * s * 0.55, 1.0)
    m = blob(CX, 46.7, 4.1, 1.25) ** 0.5
    return rgba(gaussian_filter(m, 0.15 * S) * s * 0.8, 1.0)


MARKS = [
    ('High elf filigree', lambda: both(lambda side: np.maximum.reduce([
        stroke(curve((CX + side * 11.5, 24), (CX + side * 13.5, 33), side * -1.0), (0.12, 0.2)),
        stroke(curve((CX + side * 13.5, 33), (CX + side * 11.0, 38), side * -0.6), (0.2, 0.08)),
        blob(CX + side * 12.6, 29.0, 0.45, 0.45) ** 0.5]))),
    ('Wood elf vines', lambda: both(lambda side: np.maximum.reduce([
        stroke(curve((CX + side * 4.0, 36.5), (CX + side * 12.5, 44.5), side * 1.6), (0.3, 0.1)),
        stroke(curve((CX + side * 7.5, 39.5), (CX + side * 8.5, 36.0), side * 0.4), (0.18, 0.05)),
        stroke(curve((CX + side * 10.5, 42.6), (CX + side * 12.5, 40.4), side * -0.4), (0.18, 0.05))]))),
    ('Dark elf lines', lambda: np.maximum.reduce([
        stroke([(CX, 16), (CX, 29.5)], (0.12, 0.3)),
        both(lambda side: stroke([(CX + side * 6.5, 35.2), (CX + side * 6.9, 41.5)], (0.25, 0.06))),
        stroke([(CX, 48.8), (CX, 51.6)], (0.26, 0.06))])),
    ('Brow dots', lambda: both(lambda side: np.maximum.reduce([blob(CX + side * (2.5 + i * 2.6), 25.2 - i * 0.6, 0.42, 0.42) ** 0.5 for i in range(4)]))),
]


def mark_layer(which):
    m = np.clip(MARKS[which][1](), 0, 1)
    m = np.maximum(m, gaussian_filter(m, 0.3 * S) * 1.6)
    return rgba(np.clip(m, 0, 1) * 0.85, 1.0)
