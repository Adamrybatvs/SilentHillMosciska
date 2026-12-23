"""Draws the leaf atlas used by realism.py (Blender) and leaf_cards.gdshader (Godot).

    python make_foliage_atlas.py

4 x 4 cells of 512 px, one leafy twig in each; the twig enters at the bottom centre of its cell:
    0 broadleaf A   1 broadleaf B   2 ivy A      3 lilac A
    4 willow A      5 thuja A       6 florets    7 birch
    8 ivy B         9 lilac B      10 willow B  11 thuja B
   12 bough A      13 bough B      14 bough C   15 willow bough
Boughs carry many small leaves: they go on cards over about half a metre, where a twig's leaves would
grow to the size of a plate. Leaves at the back of a twig are darker, so a card reads as leaves with
gaps between them and not as one flat patch. Every cell has the same mean tint (MEAN).
godot/textures/foliage_atlas_col.png  RGB = tint around mid grey (0.5 = leave the vertex colour alone),
                                      A = coverage
godot/textures/foliage_atlas_dat.png  RG = tangent normal (OpenGL), B = light let through
All shapes are drawn from formulas; no photographs are used.
"""
import os
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

CELL, SS, ROWS = 512, 2, 4
MEAN = 0.46
N = CELL * SS
OUT = Path(__file__).resolve().parent / "godot" / "textures"


UP = np.pi / 2


class Cell:
    def __init__(self):
        self.col = np.full((N, N, 3), 0.5, np.float32)
        self.a = np.zeros((N, N), np.float32)
        self.nor = np.zeros((N, N, 2), np.float32)
        self.thin = np.zeros((N, N), np.float32)
        self.contact, self.blur = 0.55, 6                # shadow a leaf drops on the ones below it

    def window(self, cx, cy, r):
        """Pixel window around a point given in cell units (0..1, y up), with its coordinates."""
        x0, x1 = int(max(0, (cx - r) * N)), int(min(N, (cx + r) * N + 1))
        y0, y1 = int(max(0, (1 - cy - r) * N)), int(min(N, (1 - cy + r) * N + 1))
        if x1 <= x0 or y1 <= y0:
            return None
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        return slice(y0, y1), slice(x0, x1), xx / N - cx, 1 - yy / N - cy

    def put(self, win, mask, col, nx, ny, thin):
        ys, xs = win
        # contact shadow of this leaf on whatever lies below it
        im = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(self.blur * SS))
        shade = 1 - self.contact * np.asarray(im, np.float32) / 255
        self.col[ys, xs] *= shade[..., None]
        m = mask[..., None]
        self.col[ys, xs] = self.col[ys, xs] * (1 - m) + col * m
        self.nor[ys, xs] = self.nor[ys, xs] * (1 - m) + np.stack([nx, ny], -1) * m
        self.thin[ys, xs] = self.thin[ys, xs] * (1 - mask) + thin * mask
        self.a[ys, xs] = np.maximum(self.a[ys, xs], mask)

    def leaf(self, rnd, x, y, ang, length, width, kind="ovate", lum=1.0):
        """Leaf with its stalk at x, y, pointing along ang (radians, 0 = right)."""
        win = self.window(x + np.cos(ang) * length / 2, y + np.sin(ang) * length / 2, length * 0.72)
        if win is None:
            return
        ys, xs, dx, dy = win
        dx, dy = dx + np.cos(ang) * length / 2, dy + np.sin(ang) * length / 2
        u = (dx * np.cos(ang) + dy * np.sin(ang)) / length
        v = (-dx * np.sin(ang) + dy * np.cos(ang)) / length
        v = v + rnd.uniform(-0.16, 0.16) * u * u                      # bent midrib
        uc = np.clip(u, 0, 1)
        if kind == "ovate":
            w = width * np.sin(np.pi * uc ** 0.72) ** 0.85 + 0.012 * np.abs((uc * 15) % 1 - 0.5) * (uc > 0.1)
        elif kind == "heart":
            w = width * np.sin(np.pi * uc ** 0.52) ** 0.95
        elif kind == "narrow":
            w = width * np.sin(np.pi * uc ** 0.8) ** 0.8
        if kind == "ivy":                                               # five pointed lobes around the stalk
            t = np.arctan2(v, u - 0.36)
            r = np.hypot(v, u - 0.36)
            point = 1 - np.abs((t / (2 * np.pi) * 5 + 0.5) % 1 - 0.5) * 2          # 1 at the tip of a lobe
            edge = width * (0.62 + 0.40 * point ** 1.1) * (1 - 0.34 * np.abs(t / np.pi) ** 3)
            inside = edge - r
            vein = np.abs(np.sin(t * 2.5)) * r
        else:
            inside = np.where((u > 0) & (u < 1), w - np.abs(v), -1.0)
            vein = np.abs(v)
        px = 1.0 / (N * length)
        mask = np.clip(inside / px + 0.5, 0, 1)
        if mask.max() <= 0:
            return
        rib = np.exp(-(vein / 0.012) ** 2)
        side = np.abs(((u - 0.55 * np.abs(v) * 1.6) * 8.0) % 1 - 0.5) * 2
        side = np.clip((side - 0.80) * 5, 0, 1) * (0 if kind == "narrow" else 1)
        tone = rnd.uniform(0.40, 0.62)
        hue = rnd.uniform(-0.05, 0.06)
        base = np.array([tone + hue, tone + hue * 0.25, tone - 0.03], np.float32)
        blotch = 0.045 * np.sin(u * 9 + tone * 60) * np.cos(v * 17 + tone * 90)
        rim = np.clip(1 - inside / 0.035, 0, 1) * 0.055
        k = 0.88 + 0.22 * uc + blotch
        col = base * k[..., None]
        col += (rib * 0.13 + side * 0.055)[..., None] * np.array([1.0, 1.05, 0.72], np.float32)
        col += rim[..., None] * np.array([0.9, 0.55, 0.1], np.float32)
        # the blade folds along the midrib and curls down towards its tip
        across = np.clip(v / max(width, 0.05), -1, 1) * 0.42 - np.sign(v) * 0.24 * (1 - rib)
        along = (uc - 0.45) * 0.55 + side * 0.10
        tilt = rnd.normal(0, 0.26, 2)
        nx = along * np.cos(ang) - across * np.sin(ang) + tilt[0]
        ny = along * np.sin(ang) + across * np.cos(ang) + tilt[1]
        self.put((ys, xs), mask, col * lum, nx, ny, 0.92 - 0.55 * rib - 0.22 * side)

    def twig(self, p, q, w0, w1, tone=0.34):
        p, q = np.array(p), np.array(q)
        d = q - p
        length = np.hypot(*d)
        win = self.window(*((p + q) / 2), length / 2 + w0 * 2)
        if win is None or length < 1e-5:
            return
        ys, xs, dx, dy = win
        dx, dy = dx + d[0] / 2, dy + d[1] / 2
        t = np.clip((dx * d[0] + dy * d[1]) / length ** 2, 0, 1)
        side = (-dx * d[1] + dy * d[0]) / length
        dist = np.hypot(dx - t * d[0], dy - t * d[1])
        w = w0 + (w1 - w0) * t
        mask = np.clip((w - dist) * N + 0.5, 0, 1)
        s = np.clip(side / np.maximum(w, 1e-5), -1, 1)
        col = np.stack([np.full_like(s, tone * 1.35), np.full_like(s, tone * 0.92), np.full_like(s, tone * 0.85)], -1)
        self.put((ys, xs), mask, col * (0.85 + 0.15 * s)[..., None], -d[1] / length * s * 0.8, d[0] / length * s * 0.8,
                 np.zeros_like(s))


def bend(rnd, start, ang, length, curl, n=14):
    pts, a = [np.array(start, float)], ang
    for _ in range(n):
        a += curl / n + rnd.normal(0, 0.03)
        pts.append(pts[-1] + np.array([np.cos(a), np.sin(a)]) * length / n)
    return pts


def sprig(rnd, kind, size, width, stems, per_stem, spread=0.95):
    c = Cell()
    lines = []
    for ang, length in stems:
        pts = bend(rnd, (0.5, 0.02), ang, length, rnd.uniform(-0.45, 0.45))
        lines.append(pts)
        for a, b in zip(pts, pts[1:]):
            c.twig(a, b, 0.0062, 0.0045)
    leaves = []
    for pts in lines:
        for j in range(per_stem):
            t = 0.24 + 0.76 * (j + rnd.uniform(0, 0.6)) / per_stem
            i = min(int(t * (len(pts) - 1)), len(pts) - 2)
            d = pts[i + 1] - pts[i]
            a = np.arctan2(d[1], d[0]) + (1 if j % 2 else -1) * rnd.uniform(0.45, 1.15) * spread * (1.2 - t)
            leaves.append((rnd.random(), pts[i], a, size * rnd.uniform(0.72, 1.12)))
        d = pts[-1] - pts[-2]
        leaves.append((1.0, pts[-1], np.arctan2(d[1], d[0]), size))
    paint(c, rnd, leaves, width, kind)
    return c


def paint(c, rnd, leaves, width, kind, dark=0.50):
    """Back to front; the back ones sit in the shade of the front ones."""
    for rank, (_, p, a, s) in enumerate(sorted(leaves, key=lambda x: x[0])):
        # keep every leaf inside its cell, or its cut edge shows as a straight line
        tip = p + np.array([np.cos(a), np.sin(a)]) * s
        s *= min(1.0, *(max(0.25, 1 - 1.15 * max(0.0, 0.03 - q, q - 0.97) / s) for q in tip))
        c.leaf(rnd, p[0], p[1], a, s, width, kind, dark + (1.12 - dark) * rank / len(leaves))


def bough(rnd, kind, size, width, stems, side, per_twig, reach, droop=0.0):
    """A branch with side twigs and small leaves, open enough to see through."""
    c = Cell()
    c.contact, c.blur = 0.5, 3
    leaves = []
    for ang, length in stems:
        main = bend(rnd, (0.5, 0.02), ang, length, rnd.uniform(-0.5, 0.5), 18)
        for a, b in zip(main, main[1:]):
            c.twig(a, b, 0.0055, 0.004, 0.26)
        for j in range(side):
            t = 0.14 + 0.86 * (j + rnd.uniform(0, 0.8)) / side
            i = min(int(t * 17), 16)
            d = main[i + 1] - main[i]
            sign = 1 if j % 2 else -1
            a0 = np.arctan2(d[1], d[0]) + sign * rnd.uniform(0.5, 1.05) * (1.15 - 0.6 * t)
            twig = bend(rnd, main[i], a0, reach * (1.15 - 0.7 * t) * rnd.uniform(0.65, 1.15), -sign * droop, 8)
            back = rnd.random()                             # whole twigs lie behind or in front
            for a, b in zip(twig, twig[1:]):
                c.twig(a, b, 0.0028, 0.002, 0.26)
            for k in range(per_twig):
                m = min(int((k + 0.6) / per_twig * 8), 7)
                e = twig[m + 1] - twig[m]
                turn = (1 if k % 2 else -1) * rnd.uniform(0.35, 1.2)
                leaves.append((back + rnd.uniform(0, 0.45), twig[m], np.arctan2(e[1], e[0]) + turn, size * rnd.uniform(0.7, 1.15)))
            leaves.append((back + 0.45, twig[-1], np.arctan2(*(twig[-1] - twig[-2])[::-1]), size))
    leaves = [x for x in leaves if 0.03 < x[1][0] < 0.97 and 0.02 < x[1][1] < 0.97]
    paint(c, rnd, leaves, width, kind)
    return c


def thuja(rnd):
    c = Cell()
    c.contact, c.blur = 0.5, 3

    scales = []

    def branch(p, ang, length, depth, back):
        pts = bend(rnd, p, ang, length, rnd.uniform(-0.35, 0.35), max(4, int(length * 36)))
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            t = i / len(pts)
            d = np.arctan2(*(b - a)[::-1])
            if depth and i > 1 and i % 3 == 0:
                for s in (-1, 1):
                    branch(a, d + s * rnd.uniform(0.42, 0.68), length * (0.42 - 0.27 * t) * rnd.uniform(0.7, 1.15), depth - 1,
                           back + rnd.uniform(-0.35, 0.35))
            for s in (-1, 1):                                          # flat overlapping scales
                scales.append((back + rnd.uniform(0, 0.1), a, d + s * 0.40, 0.030))
            scales.append((back + 0.1, a, d, 0.038))
    for a, l in ((UP + rnd.uniform(-0.1, 0.1), 0.84), (UP + rnd.uniform(0.35, 0.6), 0.66), (UP - rnd.uniform(0.35, 0.6), 0.66)):
        branch(np.array([0.5, 0.03]), a, l, 2, rnd.random())
    scales = [x for x in scales if 0.03 < x[1][0] < 0.97 and 0.02 < x[1][1] < 0.96]
    paint(c, rnd, scales, 0.25, "narrow", 0.32)
    return c


def florets(rnd):
    c = Cell()
    spots = []
    while len(spots) < 170:
        t = rnd.random()
        spots.append((rnd.random(), 0.5 + rnd.normal(0, 0.30) * (1 - 0.72 * t), 0.06 + 0.86 * t))
    for _, x, y in sorted(spots):
        if not 0.05 < x < 0.95:
            continue
        a0, s = rnd.uniform(0, np.pi), rnd.uniform(0.040, 0.054)
        for k in range(4):
            c.leaf(rnd, x, y, a0 + k * np.pi / 2, s, 0.33, "narrow")
    c.col = 0.5 + (c.col - 0.5) * 0.8 + 0.05
    return c


def box_blur(x, r):
    """Mean over a (2r + 1) square, edges clamped."""
    for axis in (0, 1):
        pad = [(0, 0)] * x.ndim
        pad[axis] = (r + 1, r)
        acc = np.cumsum(np.pad(x, pad, "edge"), axis, dtype=np.float64)
        n = x.shape[axis]
        x = (np.take(acc, range(2 * r + 1, 2 * r + 1 + n), axis) - np.take(acc, range(n), axis)) / (2 * r + 1)
    return x.astype(np.float32)


def down(x):
    return x.reshape(CELL, SS, CELL, SS, -1).mean((1, 3))


def bleed(rgb, a):
    """Spreads the colour of the leaves outward, so mip levels do not pick up a grey fringe."""
    out, filled = rgb * a[..., None], a.copy()
    for r in (1, 3, 9, 27, 80, 200):
        w = box_blur(a, r)
        need = (filled < 0.02) & (w > 1e-4)
        out[need] = (box_blur(rgb * a[..., None], r) / np.maximum(w, 1e-4)[..., None])[need]
        filled[need] = 1.0
    leaf = a >= 0.02
    out[leaf] /= a[leaf][:, None]
    return out


IVY = ("ivy", 0.215, 0.56, [(UP + 0.1, 0.78), (UP + 0.85, 0.56), (UP - 0.8, 0.56)], 9)
LILAC = ("heart", 0.225, 0.36, [(UP, 0.74), (UP + 0.72, 0.58), (UP - 0.72, 0.58)], 8)
WILLOW = ("narrow", 0.20, 0.062, [(UP, 0.80), (UP + 0.24, 0.78), (UP - 0.24, 0.78)], 20, 0.62)
CELLS = [                                 # leaf shape, size, width, stems (angle, length), leaves per stem, spread
    ("ovate", 0.165, 0.29, [(UP, 0.80), (UP + 0.62, 0.68), (UP - 0.62, 0.68), (UP + 0.3, 0.6)], 12),
    ("ovate", 0.155, 0.33, [(UP + 0.12, 0.80), (UP + 0.8, 0.60), (UP - 0.72, 0.64), (UP - 0.3, 0.6)], 12),
    IVY, LILAC, WILLOW, thuja, florets,
    ("ovate", 0.115, 0.34, [(UP, 0.86), (UP + 0.42, 0.80), (UP - 0.42, 0.80), (UP + 0.8, 0.56), (UP - 0.8, 0.56)], 16),
    IVY, LILAC, WILLOW, thuja,
    lambda rnd: bough(rnd, "ovate", 0.072, 0.31, [(UP, 0.82), (UP + 0.62, 0.68), (UP - 0.62, 0.68)], 11, 9, 0.27),
    lambda rnd: bough(rnd, "ovate", 0.078, 0.34, [(UP + 0.15, 0.80), (UP + 0.85, 0.60), (UP - 0.5, 0.74)], 11, 8, 0.29),
    lambda rnd: bough(rnd, "ovate", 0.066, 0.30, [(UP - 0.1, 0.84), (UP + 0.45, 0.76), (UP - 0.8, 0.60)], 12, 9, 0.25),
    lambda rnd: bough(rnd, "narrow", 0.095, 0.075, [(UP, 0.86), (UP + 0.22, 0.84), (UP - 0.22, 0.84), (UP + 0.42, 0.7), (UP - 0.42, 0.7)], 9, 9, 0.17),
]


def draw(i):
    spec, rnd = CELLS[i], np.random.default_rng(i + 1)
    c = spec(rnd) if callable(spec) else sprig(rnd, *spec)
    a = down(c.a)[..., 0]
    # premultiplied averages, so half-covered pixels keep the leaf's own colour
    mean = lambda x: down(x * c.a[..., None]) / np.maximum(a, 1e-4)[..., None]
    tint = mean(c.col)
    tint *= MEAN / tint[a > 0.5].mean()
    return a, bleed(tint, a), bleed(mean(np.dstack([c.nor * 0.5 + 0.5, c.thin])), a)


def main():
    col = np.zeros((ROWS * CELL, 4 * CELL, 4), np.float32)
    dat = np.zeros((ROWS * CELL, 4 * CELL, 3), np.float32)
    with ProcessPoolExecutor(min(6, os.cpu_count() or 1)) as pool:
        for i, (a, rgb, d) in enumerate(pool.map(draw, range(len(CELLS)))):
            ys, xs = slice(i // 4 * CELL, (i // 4 + 1) * CELL), slice(i % 4 * CELL, (i % 4 + 1) * CELL)
            col[ys, xs, :3], col[ys, xs, 3], dat[ys, xs] = rgb, a, d
            print("cell", i, "coverage %.2f" % a.mean(), "mean tint", rgb[a > 0.5].mean(0).round(2))
    for x, name in ((col, "foliage_atlas_col.png"), (dat, "foliage_atlas_dat.png")):
        Image.fromarray((np.clip(x, 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT / name)


if __name__ == "__main__":
    main()
