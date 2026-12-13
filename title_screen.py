"""Title screen art from textures/title_source.webp (the painted opening screen).

Writes into godot/ui/title/:
  title_bg.png      the painting with the baked-in menu (NEW GAME .. EXIT, separators, red brush
                    stroke) and "PRESS ANY KEY" painted out, so Godot can draw real buttons there
  title_stroke.png  the red brush stroke behind the selected item, cut out with alpha (text removed)
Run with Blender's Python (numpy, WebP loading):
    blender -b --factory-startup -P title_screen.py
"""
from pathlib import Path
import bpy
import numpy as np

root = Path(__file__).resolve().parent
src = root / "textures" / "title_source.webp"
dst = root / "godot" / "ui" / "title"
dst.mkdir(parents=True, exist_ok=True)

# boxes in source pixels (x0, y0, x1, y1), y from the top; measured on the 1672x941 source
MENU = (1250, 474, 1605, 718)
STROKE = (1252, 476, 1600, 536)
PRESS = (625, 858, 1050, 894)


def load(path):
    im = bpy.data.images.load(str(path))
    w, h = im.size
    px = np.array(im.pixels[:], dtype=np.float64).reshape(h, w, 4)[::-1].copy()
    return px


def save(path, px):
    h, w = px.shape[:2]
    im = bpy.data.images.new(path.stem, w, h, alpha=True)
    im.pixels[:] = px[::-1].ravel()
    im.filepath_raw = str(path)
    im.file_format = "PNG"
    im.save()


def box_blur(a, r):
    """Mean over a (2r+1)^2 window, edges clamped; works on 2D or 3D arrays."""
    pad = [(r + 1, r), (r + 1, r)] + [(0, 0)] * (a.ndim - 2)
    c = np.pad(a, pad, mode="edge").cumsum(0).cumsum(1)
    n = 2 * r + 1
    return (c[n:, n:] - c[:-n, n:] - c[n:, :-n] + c[:-n, :-n]) / (n * n)


def dilate(m, r):
    return box_blur(m.astype(np.float64), r) > 1e-6


def in_box(shape, b):
    m = np.zeros(shape, bool)
    m[b[1]:b[3], b[0]:b[2]] = True
    return m


def fill(px, hole, iters=1400):
    """Paint the hole by diffusing the surrounding colour inward, then add grain like the neighbourhood."""
    out = px.copy()
    known = ~hole
    est = box_blur(np.where(known[..., None], px, 0.0), 24)
    wgt = box_blur(known.astype(np.float64), 24)[..., None]
    out[hole] = (est / np.maximum(wgt, 1e-6))[hole]
    ys, xs = np.where(hole)
    y0, y1, x0, x1 = ys.min() - 2, ys.max() + 3, xs.min() - 2, xs.max() + 3
    sub = out[y0:y1, x0:x1]
    hm = hole[y0:y1, x0:x1]
    for _ in range(iters):
        avg = (np.roll(sub, 1, 0) + np.roll(sub, -1, 0) + np.roll(sub, 1, 1) + np.roll(sub, -1, 1)) / 4.0
        sub[hm] = avg[hm]
    # grain: the source has fine noise; a smooth patch would read as a smudge
    ring = dilate(hole, 10) & ~hole
    hf = px - box_blur(px, 2)
    sigma = hf[ring][:, :3].std(0)
    rng = np.random.default_rng(7)
    noise = rng.normal(0.0, 1.0, out.shape[:2])[..., None] * sigma.mean()
    noise = noise - box_blur(noise, 1) * 0.5
    soft = np.clip(box_blur(hole.astype(np.float64), 2), 0, 1)[..., None]
    out[..., :3] += noise * soft
    out[..., 3] = 1.0
    return np.clip(out, 0, 1)


px = load(src)
h, w = px.shape[:2]
lum = px[..., :3].mean(2)
red = px[..., 0] - np.maximum(px[..., 1], px[..., 2])
detail = lum - box_blur(lum, 12)

menu = in_box((h, w), MENU)
press = in_box((h, w), PRESS)
stroke_box = in_box((h, w), STROKE)
text = (menu | press) & (detail > 0.025)
reds = stroke_box & (red > 0.05)
hole = dilate(text | reds, 3)
hole &= dilate(menu | press, 0)
print("hole pixels", int(hole.sum()))
save(dst / "title_bg.png", fill(px, hole))

# brush stroke: painted procedurally in the source stroke's red (cutting the letters out of the
# original left streaks), ragged dry-brush edges and grain
sx0, sy0, sx1, sy1 = STROKE
sw, sh = 360, 64
reds_px = px[sy0:sy1, sx0:sx1][red[sy0:sy1, sx0:sx1] > 0.12][:, :3]
tone = np.median(reds_px, axis=0)
print("stroke red", np.round(tone, 3))
rng = np.random.default_rng(11)


def noise1(n, scale, seed):
    g = np.random.default_rng(seed).normal(size=n // scale + 3)
    x = np.arange(n) / scale
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    return g[i] * (1 - f) + g[i + 1] * f


yy, xx = np.mgrid[0:sh, 0:sw]
u = xx / (sw - 1)
v = (yy - sh / 2) / (sh / 2)
top = 0.62 + 0.10 * noise1(sw, 40, 1) + 0.05 * noise1(sw, 9, 2)
bot = 0.66 + 0.10 * noise1(sw, 37, 3) + 0.05 * noise1(sw, 7, 4)
edge = np.where(v < 0, -v / top[None, :], v / bot[None, :])
band = np.clip((1.0 - edge) / 0.25, 0, 1)
ends = np.clip(np.minimum(u, 1 - u) / 0.16, 0, 1) ** 0.8
# streaks along the brush: noise stretched in x
streak = np.stack([noise1(sw, 23, 100 + y) for y in range(sh)])
streak = box_blur(streak, 1)
grain = rng.normal(0, 1, (sh, sw))
dry = np.clip(0.95 + 0.30 * streak + 0.20 * grain, 0, 1)
dry_ends = np.where(ends < 1, np.clip(dry * 1.6 - (1 - ends) * 1.2, 0, 1), 1.0)
a = np.clip(band * ends * dry * dry_ends, 0, 1) * 0.92
shade = (0.75 + 0.25 * streak + 0.08 * grain)[..., None]
col = np.clip(tone[None, None, :] * shade * 2.1, 0, 1)
stroke = np.dstack([col, a])
save(dst / "title_stroke.png", stroke)
print("stroke", sw, "x", sh)
