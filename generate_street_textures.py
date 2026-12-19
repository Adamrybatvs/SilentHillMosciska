"""Seamless procedural PBR detail maps for Mościska street materials (no downloads).

Run with Blender's bundled Python (NumPy):
    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python generate_street_textures.py

Writes 1024x1024 tileable PNG sets into godot/textures/proc_<name>_{alb,nor,rough}.png
and matching .import files (high-quality BC7/normal-map compressed with mipmaps).
Albedo maps are neutral multipliers (except birch dark lenticels) so materials.json colors stay faithful.
"""
from pathlib import Path
import os
import sys
import numpy as np
import bpy

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "godot" / "textures"
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT.mkdir(parents=True, exist_ok=True)


def smoothstep(e0, e1, x):
    if e0 > e1:
        t = np.clip((e0 - x) / max(e0 - e1, 1e-6), 0.0, 1.0)
    else:
        t = np.clip((x - e0) / max(e1 - e0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def vnoise(n, cx, cy, seed):
    rng = np.random.default_rng(seed)
    g = rng.random((cy, cx), dtype=np.float32)

    def axis(cells):
        t = np.arange(n, dtype=np.float32) * cells / n
        i0 = np.floor(t).astype(np.int64)
        f = t - i0
        f = f * f * (3.0 - 2.0 * f)
        return i0 % cells, (i0 + 1) % cells, f

    x0, x1, fx = axis(cx)
    y0, y1, fy = axis(cy)
    a = g[:, x0] * (1.0 - fx) + g[:, x1] * fx
    return a[y0, :] * (1.0 - fy)[:, None] + a[y1, :] * fy[:, None]


def fbm(n, cells, octaves, seed, gain=0.5, stretch=(1.0, 1.0)):
    s = np.zeros((n, n), dtype=np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        c = cells * (2 ** o)
        cx = max(1, min(n // 2, int(round(c * stretch[0]))))
        cy = max(1, min(n // 2, int(round(c * stretch[1]))))
        s += vnoise(n, cx, cy, seed + 37 * o) * amp
        tot += amp
        amp *= gain
    return s / tot


def voronoi(n, nx, ny, seed, jitter=0.82):
    """Tileable Voronoi F1, F2-F1, and cell random value on an (nx x ny) grid."""
    rng = np.random.default_rng(seed)
    px = rng.random((ny, nx), dtype=np.float32) * jitter + (1.0 - jitter) * 0.5
    py = rng.random((ny, nx), dtype=np.float32) * jitter + (1.0 - jitter) * 0.5
    cid = rng.random((ny, nx), dtype=np.float32)

    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    gx = xx * nx
    gy = yy * ny
    ix = np.floor(gx).astype(np.int64)
    iy = np.floor(gy).astype(np.int64)
    fx = gx - ix
    fy = gy - iy

    f1 = np.full((n, n), 1e9, dtype=np.float32)
    f2 = np.full((n, n), 1e9, dtype=np.float32)
    best_id = np.zeros((n, n), dtype=np.float32)
    for dy in (-1, 0, 1):
        cy = (iy + dy) % ny
        for dx in (-1, 0, 1):
            cx = (ix + dx) % nx
            rx = (dx + px[cy, cx] - fx) / nx
            ry = (dy + py[cy, cx] - fy) / ny
            d = np.sqrt(rx * rx + ry * ry)
            m1 = d < f1
            f2 = np.where(m1, f1, np.minimum(f2, d))
            f1 = np.where(m1, d, f1)
            best_id = np.where(m1, cid[cy, cx], best_id)
    return f1, f2 - f1, best_id


def normal_from(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    dy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * 0.5
    nx, ny, nz = -dx * strength, -dy * strength, np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5


def save(name, rgb, normal=False):
    rgb = np.clip(rgb, 0.0, 1.0).astype(np.float32)
    if rgb.ndim == 2:
        rgb = np.repeat(rgb[..., None], 3, -1)
    h, w = rgb.shape[:2]
    rgba = np.concatenate([rgb, np.ones((h, w, 1), dtype=np.float32)], -1)
    img = bpy.data.images.new(name, w, h, alpha=False, float_buffer=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(np.flipud(rgba).ravel())
    path = OUT / f"{name}.png"
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    imp = OUT / f"{name}.png.import"
    # Keep existing UID if present so Godot scene references stay stable.
    uid_line = ""
    if imp.exists():
        for line in imp.read_text(encoding="utf-8", errors="ignore").splitlines():
            if line.startswith("uid="):
                uid_line = line + "\n"
                break
    imp.write_text(
        '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n'
        + uid_line
        + '\n[params]\n\n'
        + 'compress/mode=2\n'
        + 'compress/high_quality=true\n'
        + f'compress/normal_map={1 if normal else 2}\n'
        + 'mipmaps/generate=true\n',
        encoding="utf-8",
        newline="\n",
    )
    print("wrote", path)


def write_set(name, alb, rough, height, strength):
    save(f"proc_{name}_alb", alb)
    save(f"proc_{name}_rough", rough)
    save(f"proc_{name}_nor", normal_from(height, strength), normal=True)


def roof_tile():
    """Polish beaver-tail clay tiles (karpiówka): overlapping rounded scalloped rows."""
    n = 1024
    cols, rows = 8, 12
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    ry = yy * rows
    row = np.floor(ry).astype(np.int64)
    fy = ry - row  # 0 at top of tile, 1 at bottom tip

    # Stagger every second row.
    rx = xx * cols + 0.5 * (row % 2)
    col = np.floor(rx).astype(np.int64)
    fx = rx - col - 0.5  # -0.5..0.5

    # Also test neighbor row above because rounded tails overhang.
    def eval_tile(rr, cc, lx, ly):
        rng_id = np.sin(cc * 127.1 + rr * 311.7) * 43758.5453
        tid = rng_id - np.floor(rng_id)
        # Distance inside rounded bottom edge (semicircle from ly=0.62 to 1.0)
        dy = np.maximum(0.0, ly - 0.55) / 0.45
        dist_r = np.sqrt((lx * 2.0) ** 2 + dy ** 2)
        inside = (np.abs(lx) < 0.485) & (ly >= 0.0) & (np.where(ly > 0.55, dist_r < 0.98, True))
        # Subtle longitudinal camber + downward slope + bevel near edge
        edge_side = smoothstep(0.49, 0.43, np.abs(lx))
        edge_bot = np.where(ly > 0.55, smoothstep(0.99, 0.87, dist_r), 1.0)
        camber = 1.0 - (lx * 1.6) ** 2 * 0.25
        slope = 0.35 + 0.65 * ly
        tilt = (tid - 0.5) * 0.07
        h = (slope * camber * 0.8 + 0.2) * edge_side * edge_bot + tilt
        return inside, h, tid, edge_bot * edge_side

    ins0, h0, tid0, e0 = eval_tile(row % rows, col % cols, fx, fy)
    # Row above overhanging into the upper half of current row
    ry_up = ry - 1.0
    r_up = (row - 1) % rows
    rx_up = xx * cols + 0.5 * (r_up % 2)
    c_up = np.floor(rx_up).astype(np.int64) % cols
    fx_up = rx_up - np.floor(rx_up) - 0.5
    fy_up = fy + 0.48  # overhang into top of lower tile
    ins1, h1, tid1, e1 = eval_tile(r_up, c_up, fx_up, fy_up)
    use_up = ins1 & (fy < 0.42)
    h_raw = np.where(use_up, h1 + 0.14, np.where(ins0, h0, 0.04))
    h = np.clip(h_raw / 1.15, 0.0, 1.0)
    tid = np.where(use_up, tid1, tid0)
    edge = np.where(use_up, e1, e0)

    grit = fbm(n, 32, 4, 101)
    moss = smoothstep(0.62, 0.86, fbm(n, 8, 5, 102)) * (1.0 - smoothstep(0.10, 0.48, edge))
    streak = fbm(n, 10, 4, 103, stretch=(2.5, 0.25))
    underlap = (1.0 - smoothstep(0.0, 0.09, fy - 0.42)) * (fy >= 0.42)
    # Darken tiny gaps between adjacent vertical sides instead of leaving pale cracks.
    side_gap = 1.0 - smoothstep(0.0, 0.05, np.where(use_up, 0.485 - np.abs(fx_up), 0.485 - np.abs(fx)))
    h = np.clip(h + (grit - 0.5) * 0.05 - underlap * 0.22 - side_gap * 0.35, 0.0, 1.0)
    crevice = np.clip((1.0 - smoothstep(0.08, 0.35, edge)) * 0.65 + underlap * 0.75 + side_gap * 0.85, 0.0, 1.0)

    val = np.clip(0.84 + (tid - 0.5) * 0.22 + (grit - 0.5) * 0.10 - (streak - 0.5) * 0.10, 0.55, 0.98)
    val *= 1.0 - crevice * 0.38
    alb = np.stack([val * (1.0 - moss * 0.22), val * (1.0 - moss * 0.05), val * (1.0 - moss * 0.30)], -1)
    rough = 0.68 + (grit - 0.5) * 0.16 + crevice * 0.18 + moss * 0.22 - (tid - 0.5) * 0.08
    write_set("roof_tile", alb, rough, h, 10.0)


def metal_tile():
    """Stamped sheet-metal roofing tile (blachodachówka): waves + sharp horizontal steps."""
    n = 1024
    waves_x, steps_y = 6, 4
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    wx = xx * waves_x * 2.0 * np.pi
    wave = 0.5 + 0.5 * np.cos(wx)
    # Sharpen crowns slightly like real formed steel
    wave = wave ** 0.85

    sy = (yy * steps_y) % 1.0
    step_drop = smoothstep(0.0, 0.09, sy)
    slope = sy * 0.42
    h = wave * 0.58 + step_drop * 0.45 + slope * 0.12

    micro = fbm(n, 24, 3, 201)
    streak = fbm(n, 8, 4, 202, stretch=(3.0, 0.2))
    h += (micro - 0.5) * 0.015

    # Under-step shadow AO & subtle weather streaks
    step_ao = smoothstep(0.0, 0.12, sy)
    val = 0.90 + 0.10 * step_ao + (wave - 0.5) * 0.08 - (streak - 0.5) * 0.10
    alb = np.repeat(val[..., None], 3, -1)
    rough = 0.36 + (streak - 0.5) * 0.16 + (1.0 - step_ao) * 0.22 + (micro - 0.5) * 0.08
    write_set("metal_tile", alb, rough, h, 14.0)


def bark():
    """Deeply furrowed deciduous tree bark with flaky vertical plates and subtle lichen."""
    n = 1024
    furrow1 = fbm(n, 14, 5, 301, stretch=(2.4, 0.24))
    furrow2 = fbm(n, 26, 4, 302, stretch=(1.8, 0.42))
    flaky = fbm(n, 42, 4, 303, stretch=(1.3, 0.55))
    cracks = smoothstep(0.32, 0.68, furrow1 * 0.62 + furrow2 * 0.38)
    # Deep narrow fissures carved across broader rough plates
    fissure = 1.0 - smoothstep(0.03, 0.16, np.abs(furrow1 - 0.48))
    h = np.clip(cracks * 0.72 + flaky * 0.30 - fissure * 0.45, 0.0, 1.0)
    lichen = smoothstep(0.70, 0.88, fbm(n, 8, 4, 304)) * smoothstep(0.45, 0.85, cracks)

    val = np.clip(0.48 + cracks * 0.42 + (flaky - 0.5) * 0.24 - fissure * 0.30, 0.22, 0.94)
    alb = np.stack([val, val * (1.0 + lichen * 0.06), val * (1.0 - lichen * 0.10)], -1)
    alb = alb * (1.0 - lichen[..., None] * 0.22) + np.array([0.46, 0.52, 0.40], np.float32) * lichen[..., None] * 0.24
    rough = 0.92 - cracks * 0.08 + fissure * 0.06 + (flaky - 0.5) * 0.10
    write_set("bark", alb, rough, h, 18.0)


def birch_bark():
    """Polish silver birch bark: bright papery skin with horizontal dark lenticels & fissures."""
    n = 1024
    base_n = fbm(n, 6, 5, 401, stretch=(0.5, 2.5))
    lent = fbm(n, 14, 4, 402, stretch=(0.22, 6.5))
    knot = fbm(n, 4, 4, 403, stretch=(0.7, 1.4))
    fine = fbm(n, 40, 3, 404, stretch=(0.35, 3.0))

    dash = smoothstep(0.60, 0.72, lent)
    scar = smoothstep(0.73, 0.83, knot) * smoothstep(0.35, 0.75, fbm(n, 16, 3, 405))
    peel = smoothstep(0.48, 0.55, base_n) - smoothstep(0.55, 0.62, base_n)
    dark = np.clip(dash * 0.78 + scar * 0.92, 0.0, 0.95)
    h = 0.65 + (base_n - 0.5) * 0.15 + peel * 0.18 - dash * 0.35 - scar * 0.60 + (fine - 0.5) * 0.08

    # Pale neutral cream skin darkened to charcoal in lenticels/scars
    val = (0.95 - dark * 0.82) * (0.92 + 0.14 * fine)
    alb = np.stack([val * 1.01, val * 0.99, val * 0.95], -1)
    rough = 0.68 + dark * 0.26 + peel * 0.15 + (fine - 0.5) * 0.08
    write_set("birch", alb, rough, h, 10.0)


def fieldstone():
    """Irregular rounded Polish fieldstone masonry with deep lime mortar joints."""
    n = 1024
    f1, edge, cid = voronoi(n, 6, 5, 501, jitter=0.78)
    f1c = f1 * 5.5
    edgec = edge * 5.5 + (fbm(n, 16, 4, 504) - 0.5) * 0.12
    stone = smoothstep(0.04, 0.15, edgec) * smoothstep(0.76, 0.52, f1c + (fbm(n, 20, 3, 507) - 0.5) * 0.12)
    grain = fbm(n, 32, 4, 505)
    spark = vnoise(n, 256, 256, 506)

    dome = np.sqrt(np.clip(1.0 - (f1c / 0.75) ** 2, 0.0, 1.0))
    h = np.clip(stone * (0.40 + dome * 0.55 + (grain - 0.5) * 0.22 + (spark - 0.5) * 0.08) + (1.0 - stone) * (0.06 + grain * 0.08), 0.0, 1.0)

    tint = 0.56 + cid * 0.36
    stone_c = np.stack([
        tint * (0.95 + (grain - 0.5) * 0.18),
        tint * (0.92 + (grain - 0.5) * 0.16),
        tint * (0.88 + (grain - 0.5) * 0.16),
    ], -1)
    mortar_c = np.array([0.74, 0.72, 0.67], np.float32) * (0.82 + grain[..., None] * 0.24)
    alb = np.clip(stone_c * stone[..., None] + mortar_c * (1.0 - stone[..., None]), 0.0, 0.96)
    rough = stone * (0.64 + (grain - 0.5) * 0.22 - (spark > 0.90) * 0.14) + (1.0 - stone) * 0.94
    write_set("stone", alb, rough, h, 20.0)


def gravel():
    """Dense multi-scale rounded pebbles & grit for rural lanes, yards, and dirt."""
    n = 1024
    f1, e1, id1 = voronoi(n, 18, 18, 601, jitter=0.88)
    f2, e2, id2 = voronoi(n, 34, 34, 602, jitter=0.92)
    fine = fbm(n, 64, 4, 603)
    grit = vnoise(n, 256, 256, 604)
    # Cell-space distances (0..~0.7) produce crisp rounded pebbles at any grid density.
    f1c = f1 * 18.0
    e1c = e1 * 18.0
    f2c = f2 * 34.0
    e2c = e2 * 34.0
    p1 = smoothstep(0.60, 0.28, f1c + (fine - 0.5) * 0.16) * smoothstep(0.02, 0.14, e1c)
    p2 = smoothstep(0.58, 0.24, f2c + (fine - 0.5) * 0.14) * smoothstep(0.02, 0.12, e2c)
    h = np.clip(np.maximum(p1 * (0.55 + 0.35 * id1), p2 * (0.38 + 0.25 * id2)) + fine * 0.22 + grit * 0.10, 0.0, 1.0)
    alb_v = np.clip(0.52 + 0.34 * p1 * (0.30 + 0.70 * id1) + 0.22 * p2 * (1.0 - p1) * (0.25 + 0.75 * id2) + (fine - 0.5) * 0.20 + (grit - 0.5) * 0.12, 0.30, 0.95)
    alb = np.stack([alb_v * 1.02, alb_v * 0.99, alb_v * 0.94], -1)
    rough = 0.88 - p1 * 0.16 - p2 * 0.06 + (fine - 0.5) * 0.12
    write_set("gravel", alb, rough, h, 18.0)


def rust():
    """Pitted oxidized sheet metal with blistered rust patches & vertical streaks."""
    n = 1024
    blot = fbm(n, 6, 5, 701)
    pit = fbm(n, 36, 4, 702)
    streak = fbm(n, 10, 4, 703, stretch=(2.6, 0.22))
    mask = smoothstep(0.40, 0.66, blot * 0.65 + streak * 0.45 + (pit - 0.5) * 0.25)
    h = (1.0 - mask) * 0.55 + mask * (0.35 + pit * 0.45) - (pit > 0.72) * 0.18

    val = 0.98 - mask * 0.36 + (pit - 0.5) * 0.16
    alb = np.stack([val * (1.0 + mask * 0.10), val * (1.0 - mask * 0.12), val * (1.0 - mask * 0.24)], -1)
    rough = 0.32 + mask * 0.58 + (pit - 0.5) * 0.14
    write_set("rust", alb, rough, h, 8.0)


def fabric():
    """Sheer woven Polish lace curtain (firanka) pattern with delicate floral mesh."""
    n = 512
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    gx = np.abs(np.sin(xx * 32.0 * np.pi))
    gy = np.abs(np.sin(yy * 32.0 * np.pi))
    weave = np.maximum(smoothstep(0.62, 0.90, gx), smoothstep(0.62, 0.90, gy))
    diag = smoothstep(0.75, 0.96, np.abs(np.sin((xx + yy) * 16.0 * np.pi))) * smoothstep(0.75, 0.96, np.abs(np.sin((xx - yy) * 16.0 * np.pi)))
    fold = 0.5 + 0.5 * np.sin(xx * 4.0 * np.pi)
    h = weave * 0.55 + diag * 0.35 + fold * 0.25
    val = 0.80 + weave * 0.16 + diag * 0.08 + (fold - 0.5) * 0.10
    alb = np.repeat(val[..., None], 3, -1)
    rough = 0.92 - weave * 0.12
    write_set("fabric", alb, rough, h, 6.0)


def foliage():
    """Organic fine multi-scale leaf cluster relief (no Voronoi crystal cells)."""
    n = 512
    macro = fbm(n, 6, 4, 801)
    clusters = fbm(n, 16, 4, 802)
    leaves = fbm(n, 36, 4, 803, stretch=(1.2, 0.85))
    veins = vnoise(n, 128, 128, 804)
    h = np.clip(clusters * 0.45 + leaves * 0.40 + veins * 0.15, 0.0, 1.0)
    val = np.clip(0.76 + (macro - 0.5) * 0.24 + (clusters - 0.5) * 0.22 + (leaves - 0.5) * 0.16, 0.56, 1.0)
    alb = np.stack([val * 0.98, val * 1.02, val * 0.92], -1)
    rough = 0.56 + (1.0 - leaves) * 0.26 + (macro - 0.5) * 0.14
    write_set("foliage", alb, rough, h, 9.0)


JOBS = {
    "roof_tile": roof_tile,
    "metal_tile": metal_tile,
    "bark": bark,
    "birch": birch_bark,
    "stone": fieldstone,
    "gravel": gravel,
    "rust": rust,
    "fabric": fabric,
    "foliage": foliage,
}

for k, fn in JOBS.items():
    if not ARGS or k in ARGS:
        fn()
