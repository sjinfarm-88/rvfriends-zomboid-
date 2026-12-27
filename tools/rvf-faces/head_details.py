import os
import sys

import numpy as np
from PIL import Image
from scipy.interpolate import CubicSpline
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

N = 1024
EYE_BOX = 0.17
IRIS = 0.199
MOUTH = [(362, 765), (375, 719), (409, 684), (470, 661), (512, 659), (554, 661), (615, 684), (649, 719), (662, 765), (639, 829), (588, 858), (512, 863), (436, 858), (385, 829)]
UPPER_LID, LOWER_LID = 369.5, 386.0
CREASE = [(263, 361), (279, 351), (313, 346), (347, 351), (366, 361)]
OUTER, INNER = 262, 366

rows, cols = np.mgrid[0:N, 0:N].astype(np.float32)


class Face:
    def __init__(self, place):
        self.place = place
        along, down = np.gradient(place, axis=1), np.gradient(place, axis=0)
        normal = np.cross(down, along)
        self.front = normal[..., 2] / (np.linalg.norm(normal, axis=-1) + 1e-9)
        seen = (self.front > 0.12) & (place[..., 2] > 1.5)
        self.points = place[seen]
        self.tree = cKDTree(self.points[:, :2])

    def on(self, x, y):
        _, near = self.tree.query(np.column_stack([x, y]), k=6)
        return self.points[near].mean(axis=1)

    def stroke(self, points, width, wobble=0.0, seed=0, steps=60):
        return self.trail(points, width, wobble, seed, steps)[0]

    def trail(self, points, width, wobble=0.0, seed=0, steps=60):
        """How far each dot lies from a line on the skin, in line widths, how far along it, and on which side: 1 left of its direction, -1 right."""
        points = np.array(points, float)
        t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))]
        fine = np.linspace(0, 1, steps)
        path = CubicSpline(t / t[-1], points)(fine) if len(points) > 2 else points[0] + fine[:, None] * (points[1] - points[0])
        if wobble:
            rng = np.random.default_rng(seed)
            path = path + gaussian_filter(rng.normal(size=path.shape), (3, 0)) * wobble * 4
        width = np.interp(fine, np.linspace(0, 1, len(width)), width)
        spots = self.on(path[:, 0], path[:, 1])
        reach = 12 * width.max() + 0.25
        near = np.all((self.place > spots.min(axis=0) - reach) & (self.place < spots.max(axis=0) + reach), axis=-1)
        where = self.place[near]
        best, along, left = np.full(len(where), 99.0), np.zeros(len(where)), np.zeros(len(where))
        for k, (a, b) in enumerate(zip(spots, spots[1:])):
            d = b - a
            part = np.clip((where - a) @ d / max(d @ d, 1e-9), 0, 1)
            gap = np.linalg.norm(where - a - part[:, None] * d, axis=1) / np.maximum(width[k] + (width[k + 1] - width[k]) * part, 1e-3)
            closer = gap < best
            best[closer], along[closer] = gap[closer], (k + part[closer]) / (steps - 1)
            left[closer] = np.sign(d[0] * (where[closer, 1] - a[1]) - d[1] * (where[closer, 0] - a[0]))
        far, on, side = np.full((N, N), 99.0), np.zeros((N, N)), np.zeros((N, N))
        far[near], on[near], side[near] = best, along, left
        return far, on, side

    def spot(self, x, y, radius):
        return np.linalg.norm(self.place - self.on([x], [y])[0], axis=-1) / radius


def line(distance, soft=0.5):
    return np.clip((1 + soft - distance) / (2 * soft), 0, 1)


def groove(distance, along, softness=0.0):
    near = np.minimum(distance, 60)
    shape = sum(share * np.exp(-0.5 * (near / reach) ** 2) for share, reach in (
        (0.50 - 0.32 * softness, 1.0), (0.34 - 0.04 * softness, 2.4), (0.16 + 0.36 * softness, 5.5)))
    return shape * ends(along)


def ends(along):
    return np.clip(along / 0.22, 0, 1) ** 0.8 * np.clip((1 - along) / 0.30, 0, 1) ** 0.8


def mirrored(fn):
    left = fn(-1)
    return np.maximum(left, left[:, ::-1])


def noise(size, seed):
    rng = np.random.default_rng(seed)
    n = gaussian_filter(rng.normal(size=(N, N)), size, mode='wrap')
    return n / n.std()


def picture(cover, light=1.0):
    cover = np.clip(cover, 0, 1)
    light = np.broadcast_to(np.clip(light, 0, 1), cover.shape)
    return (np.dstack([light, light, light, cover]) * 255 + 0.5).astype(np.uint8)


def age(face, level):
    """The shadows of an ageing face, and the raised skin beside its folds that catches the light."""
    k = (level + 1) / 5
    out, raised = np.zeros((N, N)), np.zeros((N, N))
    uneven = np.clip(1 + 0.12 * noise(12, 5) + 0.07 * noise(3, 6), 0.5, 1.4)

    def shade(depth, shape):
        nonlocal out
        out = 1 - (1 - out) * (1 - np.clip((0.85 + 0.50 * k) * depth * shape * uneven, 0, 0.95))

    def fold(points, width, depth, seed=0, wobble=0.0, high=0, softness=0.0):
        nonlocal raised
        distance, along, side = face.trail(points, [width * w for w in (0.7, 1.0, 1.0, 0.7)], wobble, seed)
        beside = 1 if high == 0 else np.where(side == high, 1.0, 0.25)
        shade(depth, groove(np.where(side == high, distance * 1.8, distance) if high else distance, along, softness))
        raised = np.maximum(raised, 0.75 * depth * np.exp(-0.5 * ((np.minimum(distance, 60) - 4.2) / 1.9) ** 2) * ends(along) * beside)

    def hollow(x, y, radius, depth):
        shade(depth, mirrored(lambda side: np.exp(-0.5 * np.minimum(face.spot(side * x, y, radius), 9) ** 2)))

    for i, (height, half, start) in enumerate([(8.05, 3.9, 0), (7.35, 3.3, 0.3), (8.75, 3.6, 0.5), (9.45, 2.9, 0.7)]):
        if k > start:
            bow = [(-half, height - 0.42), (-half * 0.5, height + 0.10), (0, height - 0.10), (half * 0.55, height + 0.13), (half, height - 0.38)]
            fold(bow, 0.056, 0.62 * np.clip((k - start) / (1 - start) + 0.12, 0, 1), 11 + i, 0.035, softness=0.6)
    hollow(3.0, 2.0, 0.85, 0.05 + 0.20 * k)
    hollow(4.9, -1.9, 1.5, 0.45 * max(k - 0.4, 0))
    hollow(6.4, 5.6, 1.2, 0.40 * max(k - 0.4, 0))
    for side in (-1, 1):
        if k > 0.3:
            fold([(side * 0.72, 6.7), (side * 0.60, 5.9), (side * 0.78, 5.1)], 0.056, 0.66 * (k - 0.1), 21 + side, 0.02, softness=0.6)
        for j, (rise, length) in enumerate([(0.10, 1.0), (0.55, 0.9), (-0.40, 0.9), (0.95, 0.7), (-0.85, 0.7)][:1 + int(k * 4.5)]):
            start = (side * 4.75, 3.35 + rise * 0.35)
            end = (side * (5.3 + length * (0.80 + 0.6 * k)), start[1] + rise * length * 0.8)
            fold([start, ((start[0] + end[0]) / 2, (start[1] + end[1]) / 2 - 0.06), end], 0.026, 0.30 + 0.45 * k, 31 + j, 0.012)
        fold([(side * 1.55, 2.85), (side * 2.2, 2.10), (side * 3.1, 1.66), (side * 4.2, 1.70)], 0.072, 0.14 + 0.42 * k, 41, 0, side, 0.6)
        if k > 0.5:
            fold([(side * 2.0, 1.75), (side * 2.8, 1.10), (side * 3.8, 0.86), (side * 4.9, 1.15)], 0.072, 0.62 * (k - 0.35), 43, 0.01, side, 0.6)
        fold([(side * 1.72, 0.0), (side * 2.28, -0.95), (side * 2.95, -2.2), (side * 3.35, -3.9)], 0.105, 0.22 + 0.50 * k, 51, 0, side, 0.9)
        if k > 0.35:
            fold([(side * 2.70, -3.6), (side * 3.02, -4.4), (side * 3.22, -5.4)], 0.095, 0.60 * (k - 0.2), 53, 0, side, 1.0)
    if k > 0.55:
        for i, x in enumerate((-1.55, -1.0, -0.5, 0.45, 0.95, 1.5)):
            fold([(x, -2.62 - abs(x) * 0.24), (x * 1.05, -1.75 + 0.25 * np.sin(i * 2.4) - abs(x) * 0.2)], 0.026, (0.62 + 0.2 * np.sin(i * 1.7)) * (k - 0.4), 71 + i, 0.01)
        fold([(-1.4, -5.50), (0, -5.2), (1.4, -5.50)], 0.075, 0.8 * (k - 0.3), 81)
    if k > 0.7:
        creases = np.clip(1 - np.abs(noise((1.6, 4.2), 9)) * 2.6, 0, 1)
        zone = gaussian_filter(mirrored(lambda side: np.clip(1.6 - face.spot(side * 4.3, 0.9, 1.9), 0, 1)), 8)
        shade(0.8 * (k - 0.6), creases * zone)
        spots = np.clip(noise(5, 10) * 1.6 - 2.8, 0, 1) * np.clip(1.5 - np.abs(face.place[..., 0]) / 7, 0, 1)
        shade(0.6 * (k - 0.6), gaussian_filter(spots, 1.5) * (1 - eyes_and_mouth()))
    return picture(out), picture(gaussian_filter(raised * (1 - out), 1.0))


def freckles(face, level, whole):
    rng = np.random.default_rng(7 + 31 * whole)
    many = [420, 900, 1700][level] * (2 if whole else 1)
    clumps = np.clip(1 + 0.55 * noise(26, 3), 0.1, 2.2)
    x, y, z = face.place[..., 0], face.place[..., 1], face.place[..., 2]
    bridge = np.exp(-(x / 1.5) ** 2 - ((y - 1.6) / 1.9) ** 2)
    cheeks = np.exp(-((np.abs(x) - 3.4) / 1.9) ** 2 - ((y - 1.0) / 1.35) ** 2)
    zone = np.maximum(bridge * 0.9, cheeks)
    if whole:
        zone = np.maximum(zone, 0.30 * np.exp(-(x / 5.6) ** 4 - ((y - 1.5) / 7.5) ** 6))
    zone = np.clip(zone * clumps * (z > 2) * (1 - eyes_and_mouth()), 0, None)
    weight = (zone / zone.sum()).ravel()
    picks = rng.choice(N * N, many, p=weight, replace=False)
    out = np.zeros((N, N))
    for pick in picks:
        row, col = divmod(pick, N)
        radius = np.clip(rng.lognormal(np.log(0.040), 0.38), 0.022, 0.095)
        window = np.s_[max(row - 14, 0):row + 15, max(col - 14, 0):col + 15]
        d = face.place[window] - face.place[row, col]
        turn = rng.uniform(0, np.pi)
        a, b = d[..., 0] * np.cos(turn) + d[..., 1] * np.sin(turn), d[..., 1] * np.cos(turn) - d[..., 0] * np.sin(turn)
        r = np.sqrt(a * a + (b * rng.uniform(1.0, 1.5)) ** 2 + d[..., 2] ** 2) / radius
        out[window] = np.maximum(out[window], line(r, 0.55) * rng.uniform(0.22, 0.62))
    return picture(out)


def eyes_and_mouth():
    out = np.zeros((N, N))
    out[334:396, 236:378] = 1
    out = np.maximum(out, out[:, ::-1])
    out[inside(MOUTH) > -6] = 1
    return gaussian_filter(out, 4)


def inside(points):
    from PIL import ImageDraw
    ring = np.vstack([points, points[:1]]).astype(float)
    t = np.linspace(0, 1, len(ring))
    ring = CubicSpline(t, ring, bc_type='periodic')(np.linspace(0, 1, 400))
    mask = Image.new('L', (N * 2, N * 2), 0)
    ImageDraw.Draw(mask).polygon([(x * 2 + 1, y * 2 + 1) for x, y in ring], fill=255)
    mask = np.asarray(mask) > 0
    return ((distance_transform_edt(mask) - distance_transform_edt(~mask)) / 2)[::2, ::2]


def moles(face, which):
    spots = [[(-3.9, 0.2, 0.115)], [(2.35, -2.15, 0.10)], [(1.9, -5.7, 0.115), (-4.6, -3.6, 0.13)]][which]
    out, light = np.zeros((N, N)), np.ones((N, N))
    grain = noise(2.0, 5)
    for x, y, radius in spots:
        d = face.spot(x, y, radius) + 0.08 * grain
        out = np.maximum(out, line(d, 0.28) * 0.92)
        light = np.where(d < 2, 0.8 + 0.35 * np.clip(d, 0, 1), light)
    return picture(out, light)


def scar(face, which):
    paths = [
        [([(-3.6, 7.3), (-3.95, 6.1), (-4.05, 5.0)], [0.03, 0.075, 0.03])],
        [([(2.3, 2.0), (3.9, 0.9), (5.3, -0.9), (6.0, -2.3)], [0.03, 0.085, 0.075, 0.015])],
        [([(1.25, -1.6), (1.12, -2.6), (1.2, -3.2)], [0.02, 0.07, 0.05]), ([(1.2, -3.45), (1.3, -4.3), (1.15, -5.0)], [0.05, 0.065, 0.015])],
        [([(-6.0, -2.9), (-5.2, -4.4), (-3.7, -5.6), (-2.6, -6.0)], [0.02, 0.09, 0.08, 0.02])],
        [([(-6.1 + i * 1.15, 5.0 - i * 0.55), (-5.3 + i * 1.05, 1.6 - i * 0.5), (-3.9 + i * 0.95, -1.7 - i * 0.35)], [0.015, 0.075, 0.015]) for i in range(3)],
    ]
    if which == 5:
        return burn(face)
    deep, halo, ticks = np.zeros((N, N)), np.zeros((N, N)), np.zeros((N, N))
    grain = noise(2.2, 40 + which)
    for i, (points, width) in enumerate(paths[which]):
        d = face.stroke(points, width, 0.05, 90 + which * 7 + i) + 0.10 * grain
        deep = np.maximum(deep, line(d, 0.35))
        halo = np.maximum(halo, np.exp(-0.5 * (np.minimum(d, 20) / 2.1) ** 2))
        if which in (1, 3):
            curve = CubicSpline(np.linspace(0, 1, len(points)), np.array(points))
            for t in np.linspace(0.14, 0.82, 7):
                at, along = curve(t), curve(t, 1)
                across = np.array([-along[1], along[0]]) / np.linalg.norm(along) * 0.24
                ticks = np.maximum(ticks, line(face.stroke([at - across, at + across], [0.02, 0.028, 0.02], steps=12), 0.5))
    light = 0.84 + 0.16 * deep
    cover = np.maximum.reduce([deep * 0.92, halo * 0.52, ticks * 0.62])
    keep = 1 - gaussian_filter((eyes_and_mouth() > 0.99).astype(float), 1.5) if which == 4 else 1
    return picture(cover * keep, light)


def burn(face):
    d = np.minimum.reduce([face.spot(4.9, 0.9, 2.1), face.spot(5.4, -1.3, 2.0), face.spot(4.2, -2.6, 1.3)])
    broad, mid, fine = noise(16, 61), noise(6, 62), noise(2.2, 63)
    shape = 1.05 - d + 0.16 * broad + 0.07 * mid
    body = np.clip(shape / 0.16, 0, 1)
    ridges = np.clip(1 - np.abs(mid + 0.5 * broad) * 1.6, 0, 1)
    rim = np.exp(-(shape / 0.10) ** 2)
    cover = body * (0.56 + 0.26 * ridges + 0.05 * fine) + rim * 0.18
    cover = cover * (1 - eyes_and_mouth())
    return picture(cover, 0.88 + 0.12 * ridges - 0.08 * rim + 0.03 * fine)


def lid(points, x):
    points = np.array(points, float)
    return CubicSpline(points[:, 0], points[:, 1], bc_type='natural')(x)


def liner(face, strength):
    s = strength / 2
    x = np.clip((cols - OUTER) / (INNER - OUTER), -0.4, 1.3)
    span = np.clip((x + 0.01) / 0.05, 0, 1) * np.clip((1.02 - x) / 0.22, 0, 1)
    top = UPPER_LID - (4.0 + 4.5 * s) * np.interp(x, [0, 0.35, 1], [1.0, 0.75, 0.30])
    out = np.clip(rows - top + 0.8, 0, 1) * np.clip(378.5 - rows, 0, 1) * span
    tip = (OUTER - 17 - 12 * s, UPPER_LID - 9 - 9 * s)
    wing = pixels([(OUTER + 10, UPPER_LID + 1), (OUTER - 3, UPPER_LID), tip], [3.4 + 1.8 * s, 3.2 + 1.6 * s, 0.5])
    out = np.maximum(out, line(wing, 0.35))
    under = np.exp(-0.5 * ((rows - LOWER_LID) / (1.3 + 0.5 * s)) ** 2) * np.clip(x / 0.1, 0, 1) * np.clip((0.95 - x) / 0.6, 0, 1)
    out = np.maximum(out, under * (0.25 + 0.55 * s))
    out = gaussian_filter(out, 0.7) * [0.72, 0.86, 0.96][strength]
    return picture(np.maximum(out, out[:, ::-1]))


def pixels(points, width):
    points = np.array(points, float)
    t = np.linspace(0, 1, 40)
    curve = CubicSpline(np.linspace(0, 1, len(points)), points)(t) if len(points) > 2 else points[0] + t[:, None] * (points[1] - points[0])
    width = np.interp(t, np.linspace(0, 1, len(width)), width)
    best = np.full((N, N), 99.0, np.float32)
    for a, b, w in zip(curve, curve[1:], width):
        d = b - a
        k = np.clip(((cols - a[0]) * d[0] + (rows - a[1]) * d[1]) / (d @ d), 0, 1)
        best = np.minimum(best, np.hypot(cols - a[0] - k * d[0], rows - a[1] - k * d[1]) / w)
    return best


def shadow(face, strength):
    s = strength / 2
    x = (cols - OUTER) / (INNER - OUTER)
    crease = lid(CREASE, np.clip(cols, 255, 372))
    top = crease - (8 + 15 * s) * np.interp(x, [-0.2, 0.3, 1.1], [1.25, 1, 0.5])
    out = np.clip((rows - top) / (9 + 10 * s), 0, 1) * np.clip((379 - rows) / 2, 0, 1)
    out = out * np.clip((x + 0.20 + 0.05 * s) / 0.22, 0, 1) * np.clip((1.10 - x) / 0.25, 0, 1)
    out = out * (0.80 + 0.35 * np.exp(-0.5 * ((rows - crease) / 4.0) ** 2) * np.clip(1.2 - x, 0, 1))
    under = np.exp(-0.5 * ((rows - LOWER_LID - 2) / (2.4 + s)) ** 2) * np.clip((x + 0.08) / 0.15, 0, 1) * np.clip((0.8 - x) / 0.6, 0, 1)
    out = np.maximum(out, under * 0.55 * s)
    out = gaussian_filter(out, 2.4) * [0.48, 0.70, 0.90][strength]
    return picture(np.maximum(out, out[:, ::-1]))


def blush(face, strength):
    def cheek(side):
        near = face.spot(side * 4.1, 0.6, 1.9)
        back = face.spot(side * 5.6, 1.7, 1.6)
        return np.maximum(np.exp(-0.5 * (near * 1.25) ** 2), 0.8 * np.exp(-0.5 * (back * 1.25) ** 2))
    out = gaussian_filter(mirrored(cheek), 9) * [0.22, 0.36, 0.52][strength]
    return picture(out * (1 - eyes_and_mouth()))


def lips(face, strength, soft):
    d = inside(MOUTH)
    edge = np.clip((d + (1.0 if not soft else -1.0)) / (2.2 if not soft else 7.0), 0, 1)
    angle = np.arctan2(rows - 762, (cols - 512) * 0.55)
    rng = np.random.default_rng(4)
    folds = gaussian_filter(rng.normal(size=720), 1.3, mode='wrap')
    folds = map_coordinates(folds / folds.std(), [((angle + np.pi) / (2 * np.pi) * 720).ravel()], order=1, mode='wrap').reshape(N, N)
    middle = np.exp(-0.5 * ((d - 26) / 13) ** 2)
    cover = edge * [0.42, 0.64, 0.86][strength] * (0.5 if soft else 1) * (1 - 0.10 * np.clip(folds, 0, 1))
    return picture(cover, 0.86 + 0.14 * middle - 0.05 * np.clip(folds, 0, 2) - 0.06 * np.exp(-0.5 * ((d - 2) / 2.5) ** 2))


def mark(face, which):
    def leaf(x, y, turn, length, wide):
        a, b = np.array([x, y]), np.array([x + np.cos(turn) * length, y + np.sin(turn) * length])
        side = np.array([-np.sin(turn), np.cos(turn)]) * length * 0.12
        return line(face.stroke([a, (a + b) / 2 + side, b], [0.012, wide, wide * 0.6, 0.006], steps=24), 0.4)

    def curl(points, width):
        return line(face.stroke(points, width), 0.4)

    if which == 0:
        def draw(side):
            s = side
            return np.maximum.reduce([
                curl([(s * 5.7, 6.9), (s * 6.35, 5.4), (s * 6.3, 3.6), (s * 5.7, 2.0), (s * 4.6, 1.0)], [0.027, 0.074, 0.101, 0.074, 0.016]),
                curl([(s * 6.32, 4.6), (s * 5.75, 4.9), (s * 5.45, 4.55), (s * 5.65, 4.25)], [0.061, 0.061, 0.047, 0.027]),
                curl([(s * 6.15, 3.0), (s * 6.55, 2.2), (s * 6.45, 1.2), (s * 5.95, 0.4)], [0.068, 0.068, 0.047, 0.011]),
                curl([(s * 5.75, 2.1), (s * 5.35, 2.35), (s * 5.05, 2.1), (s * 5.2, 1.85)], [0.054, 0.047, 0.041, 0.02]),
                leaf(s * 6.3, 5.6, np.pi / 2 - s * 0.9, 0.75, 0.06),
                line(face.spot(s * 5.42, 4.52, 0.075), 0.3), line(face.spot(s * 5.16, 1.86, 0.065), 0.3), line(face.spot(s * 4.35, 0.85, 0.06), 0.3)])
        out = mirrored(draw)
        out = np.maximum.reduce([out, curl([(0, 8.3), (0, 7.4), (0, 6.6)], [0.01, 0.07, 0.01]), mirrored(lambda s: curl([(s * 0.1, 7.0), (s * 0.55, 7.55), (s * 0.75, 8.2)], [0.045, 0.05, 0.008]))])
    elif which == 1:
        def draw(side):
            s = side
            stem = [(s * 1.7, 1.2), (s * 3.0, 0.6), (s * 4.3, 0.75), (s * 5.4, 0.0), (s * 5.9, -1.5), (s * 5.6, -3.0)]
            parts = [curl(stem, [0.015, 0.05, 0.065, 0.065, 0.05, 0.012])]
            curve = CubicSpline(np.linspace(0, 1, len(stem)), np.array(stem))
            for i, t in enumerate((0.18, 0.31, 0.44, 0.57, 0.70, 0.83)):
                at, along = curve(t), curve(t, 1)
                turn = np.arctan2(along[1], along[0]) + (0.85 if i % 2 else -0.85)
                parts.append(leaf(at[0], at[1], turn, 0.78 - 0.05 * i, 0.10))
            return np.maximum.reduce(parts)
        out = mirrored(draw)
    elif which == 2:
        out = mirrored(lambda s: np.maximum.reduce([
            curl([(s * 3.15, 2.0), (s * 3.25, 0.4), (s * 3.05, -1.4)], [0.10, 0.075, 0.008]),
            curl([(s * 4.15, 2.1), (s * 4.35, 0.9), (s * 4.25, -0.3)], [0.075, 0.055, 0.008]),
            curl([(s * 0.42, 9.2), (s * 0.40, 7.6), (s * 0.16, 6.3)], [0.008, 0.05, 0.008]),
            curl([(s * 1.05, 8.6), (s * 1.0, 7.7), (s * 0.7, 6.9)], [0.008, 0.045, 0.008])]))
        out = np.maximum.reduce([out, curl([(0, 9.7), (0, 7.8), (0, 5.4)], [0.01, 0.085, 0.012]), curl([(0, -4.75), (0, -5.6), (0, -6.9)], [0.10, 0.075, 0.008])])
    else:
        out = mirrored(lambda s: np.maximum.reduce([line(face.spot(s * (1.15 + i * 0.95), 7.0 + 0.42 * np.sin(i * 0.75) - 0.05 * i * i, 0.15 - 0.018 * i), 0.22) for i in range(6)]))
        out = np.maximum(out, line(face.spot(0, 7.0, 0.19), 0.2))
    worn = 1 - 0.10 * np.clip(noise(1.6, 77), 0, 2)
    ink = out * 0.92 * worn
    edge = np.clip(gaussian_filter(out, 1.6) * 1.5, 0, 1) * (1 - out) * 0.42
    cover = ink + edge * (1 - ink)
    return picture(cover, (ink + 0.42 * (cover - ink)) / np.maximum(cover, 1e-6))


def eyes():
    side = int(round(N * EYE_BOX))
    big = side * 4
    y, x = np.mgrid[0:big, 0:big] / (big - 1) * 2 - 1
    r, a = np.hypot(x, y) / (IRIS * 2), np.arctan2(y, x)
    rng = np.random.default_rng(12)
    turn = (a + np.pi) / (2 * np.pi) * 1440

    def spokes(width, seed):
        s = gaussian_filter(np.random.default_rng(seed).normal(size=1440), width, mode='wrap')
        return map_coordinates(s / s.std(), [(turn + 14 * np.sin(r * 5 + seed)).ravel()], order=1, mode='wrap').reshape(r.shape)

    fibre = 0.60 * spokes(3.0, 1) + 0.40 * spokes(1.4, 2)
    collar = 0.52 + 0.035 * spokes(18, 3)
    light = 0.80 + 0.12 * fibre + 0.16 * np.exp(-((r - collar) / 0.06) ** 2)
    light = light * np.interp(r, [0.3, 0.45, 0.8, 0.93, 1.0], [0.75, 0.95, 1.0, 0.72, 0.42])
    light = light * np.interp(-y / (IRIS * 2), [-1, 0.1, 1], [1.12, 0.95, 0.62])
    light = light * 0.86
    cover = np.clip((1.0 - r) / 0.07, 0, 1) * np.clip((r - 0.37) / 0.06, 0, 1) * 0.88
    for cx, cy, size in ((-0.13, -0.17, 0.075), (0.10, 0.12, 0.05)):
        cover = cover * (1 - np.exp(-(((x - cx) / size) ** 2 + ((y - cy) / size) ** 2) ** 2))
    small = lambda v: np.asarray(Image.fromarray(v.astype(np.float32)).resize((side, side), Image.BOX))
    whole, bright = np.zeros((N, N)), np.ones((N, N))
    whole[:side, :side], bright[:side, :side] = small(cover), small(light)
    return picture(whole, bright)


def pictures(face):
    for level in range(5):
        shadows, raised = age(face, level)
        yield 'Age%d' % (level + 1), shadows
        yield 'Relief%d' % (level + 1), raised
    for level in range(3):
        for whole in range(2):
            yield 'Freckles%d' % (level * 2 + whole + 1), freckles(face, level, whole)
    for which in range(3):
        yield 'Moles%d' % (which + 1), moles(face, which)
    for which in range(6):
        yield 'Scar%d' % (which + 1), scar(face, which)
    for strength in range(3):
        yield 'Liner%d' % (strength + 1), liner(face, strength)
        yield 'Shadow%d' % (strength + 1), shadow(face, strength)
        yield 'Blush%d' % (strength + 1), blush(face, strength)
        yield 'Lips%d' % (strength + 1), lips(face, strength, False)
        yield 'Lips%d' % (strength + 4), lips(face, strength, True)
    for which in range(4):
        yield 'Mark%d' % (which + 1), mark(face, which)
    yield 'HeadEyes1', eyes()


if __name__ == '__main__':
    place, out, only = sys.argv[1], sys.argv[2], sys.argv[3:]
    os.makedirs(out, exist_ok=True)
    for name, pixel in pictures(Face(np.load(place))):
        if not only or any(name.startswith(o) for o in only):
            pixel[pixel[..., 3] == 0, :3] = 0
            Image.fromarray(pixel).save(os.path.join(out, name + '.png'))
            print(name, flush=True)
