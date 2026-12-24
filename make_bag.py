"""Draws the things around the player's bag (godot/ui/bag/bag.gd): the shop's plastic bag, the oilcloth its
contents are spilled on, and the rustle. Run: py make_bag.py   (Pillow and numpy; writes into godot/ui/bag)

  reklamowka.png    colour and silhouette (alpha) of the bag lying flat, handles up
  reklamowka_h.png  its height: puffed up in the middle, with creases
  reklamowka_n.png  normals from the same height (OpenGL, green up)
  cerata.png        checked oilcloth, 1.7 x 1.13 m, with glass rings and a cigarette burn
  szelest.wav       half a second of crackling plastic, synthesised
  brzek.wav         a bottle knocked against another, synthesised
"""
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = Path(__file__).parent / "godot/ui/bag"
FONTS = Path("C:/Windows/Fonts")
W, H = 1024, 1536                     # the bag: 0.30 x 0.45 m
BAG_M = 0.30
HEIGHT_M = 0.034                      # what white means in reklamowka_h.png; bag.gd uses the same
RNG = np.random.default_rng(22)


def smooth_noise(w, h, cell):
    small = RNG.random((h // cell + 3, w // cell + 3)) * 255
    big = Image.fromarray(small.astype("uint8")).resize((w + 2 * cell, h + 2 * cell), Image.BICUBIC)
    return np.asarray(big, dtype=float)[cell:cell + h, cell:cell + w] / 255


def blur(a, sigma):
    """Gaussian in floats; Pillow's own works in 8 bits, which shows as steps in the normals."""
    fy, fx = np.fft.fftfreq(a.shape[0])[:, None], np.fft.rfftfreq(a.shape[1])[None, :]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * sigma) ** 2 * (fx ** 2 + fy ** 2)), a.shape)


def silhouette():
    big = Image.new("L", (W * 2, H * 2), 0)
    d = ImageDraw.Draw(big)
    d.rounded_rectangle((110, 700, 1938, 3010), 36, fill=255)                    # body
    for x0, x1 in [(150, 590), (1458, 1898)]:                                    # handles
        d.rounded_rectangle((x0, 60, x1, 1000), 90, fill=255)
    d.rectangle((560, 640, 1488, 820), fill=255)
    d.rounded_rectangle((590, 300, 1458, 880), 260, fill=0)                      # the neck
    return big.resize((W, H), Image.LANCZOS)


def creases():
    """Folds of crumpled foil: many straight ridges, bent a little by slow noise."""
    y, x = np.mgrid[0:H, 0:W] / W
    x = x + (smooth_noise(W, H, 256) - 0.5) * 0.10
    y = y + (smooth_noise(W, H, 256) - 0.5) * 0.10
    h = np.zeros((H, W))
    for i in range(90):
        a = RNG.uniform(0, np.pi)
        cx, cy = RNG.uniform(0, 1), RNG.uniform(0, 1.5)
        reach = RNG.uniform(0.25, 0.55) if i < 30 else RNG.uniform(0.06, 0.2)
        near = np.exp(-(((x - cx) ** 2 + (y - cy) ** 2) / reach ** 2))
        h += RNG.normal() * near * np.abs((x - cx) * np.cos(a) + (y - cy) * np.sin(a))
    return h / np.abs(h).max()


def bag():
    mask = silhouette()
    alpha = np.asarray(mask, dtype=float) / 255
    puff = np.clip((blur(alpha, 70) - 0.35) / 0.65, 0, 1)
    height = blur(0.55 * puff + 0.75 * creases() * (0.2 + 0.8 * puff), 2.0)
    height = (height - height.min()) / (height.max() - height.min())
    Image.fromarray((height * 255).astype("uint8")).save(OUT / "reklamowka_h.png")
    px = BAG_M / W
    gy, gx = np.gradient(height * HEIGHT_M, px)
    n = np.dstack([-gx, gy, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype("uint8")).save(OUT / "reklamowka_n.png")

    paint = Image.new("RGB", (W, H), (236, 238, 234))
    d = ImageDraw.Draw(paint)
    blue, red = (28, 62, 138), (188, 32, 36)
    for y0, y1 in [(520, 546), (560, 568), (1330, 1338), (1352, 1378)]:
        d.rectangle((110, y0, 914, y1), fill=blue)

    def line(text, y, size, color, font="arialbd.ttf"):
        d.text((W / 2, y), text, font=ImageFont.truetype(str(FONTS / font), size), fill=color, anchor="mm")

    line("GS", 750, 330, red, "ariblk.ttf")
    line("SKLEP NR 22", 965, 92, blue)
    line("MOŚCISKA", 1068, 92, blue)
    line("DZIĘKUJEMY ZA ZAKUPY", 1190, 56, blue)
    line("NIE ROZMIENIAMY", 1262, 56, red)
    color = np.asarray(paint, dtype=float)
    worn = smooth_noise(W, H, 5) * 0.6 + smooth_noise(W, H, 40) * 0.4                # the print rubs off
    fade = np.clip((worn - 0.60) * 6, 0, 1)[..., None] * 0.55
    color = color * (1 - fade) + np.array([236, 238, 234]) * fade
    color[1478:1484] *= 0.86                                                       # welded bottom
    for x in (96, 926):                                                            # side folds
        color[380:1478, x:x + 3] *= 0.90
    rgba = np.dstack([color, alpha * 255]).astype("uint8")
    Image.fromarray(rgba, "RGBA").save(OUT / "reklamowka.png")


def oilcloth():
    w, h, step = 3072, 2048, 72                                                    # 4 cm squares
    y, x = np.mgrid[0:h, 0:w]
    a = ((x // step) % 2).astype(float) * 0.5
    b = ((y // step) % 2).astype(float) * 0.5
    red = (a + b)[..., None]
    color = np.array([232, 224, 206]) * (1 - red) + np.array([150, 26, 28]) * red
    color *= 0.97 + 0.03 * np.sin(x * np.pi / 3)[..., None] * np.sin(y * np.pi / 3)[..., None]     # weave
    color *= (0.86 + 0.20 * smooth_noise(w, h, 300) + 0.05 * smooth_noise(w, h, 9))[..., None]
    stain = np.zeros((h, w))
    for cx, cy, r in [(1130, 420, 62), (1196, 372, 62), (2640, 1130, 70)]:         # glasses
        far = np.hypot(x - cx, y - cy)
        stain += 0.42 * np.exp(-((far - r) / 5.0) ** 2) * (0.4 + 0.9 * smooth_noise(w, h, 60)) + 0.05 * (far < r)
    burn = np.hypot((x - 1480) * 0.8, y - 1190)
    stain = np.clip(stain + 0.55 * np.exp(-(burn / 26.0) ** 2), 0, 1)[..., None]
    color = color * (1 - stain) + np.array([74, 44, 24]) * stain
    color[burn < 11] = (22, 17, 14)
    Image.fromarray(np.clip(color, 0, 255).astype("uint8")).save(OUT / "cerata.png")


def rustle():
    rate, seconds = 44100, 0.55
    n = int(rate * seconds)
    t = np.arange(n) / rate
    envelope = np.interp(t, [0, 0.03, 0.12, 0.2, 0.3, 0.42, seconds], [0, 1, 0.45, 0.9, 0.3, 0.35, 0])
    out = np.zeros(n + 2000)
    for _ in range(420):                                                           # each fold snaps once
        at = int(RNG.uniform(0, n - 1))
        if RNG.random() > envelope[at]:
            continue
        length = int(rate * RNG.uniform(0.0006, 0.005))
        snap = RNG.normal(size=length) * np.exp(-np.arange(length) / (length / 4))
        out[at:at + length] += snap * RNG.lognormal(-1.2, 0.8)
    out = out[:n] + RNG.normal(size=n) * envelope * 0.02
    out = np.diff(out, prepend=0) * 0.6 + out * 0.4                                # thin, no lows
    save("szelest.wav", out, 0.35)


def clink():
    rate, seconds = 44100, 0.7
    t = np.arange(int(rate * seconds)) / rate
    out = np.zeros(t.size)
    for start, loud, pitch in [(0.0, 1.0, 1.0), (0.085, 0.45, 1.06)]:              # knocks once and again
        s = np.clip(t - start, 0, None)
        for tone, level, fall in [(1870, 0.5, 9), (2960, 1.0, 13), (4730, 0.7, 19), (7120, 0.4, 30), (9800, 0.2, 45)]:
            out += (t >= start) * loud * level * np.sin(2 * np.pi * tone * pitch * s) * np.exp(-fall * s)
        out += (t >= start) * loud * RNG.normal(size=t.size) * np.exp(-900 * s) * 0.8
    save("brzek.wav", out * np.clip((seconds - t) / 0.05, 0, 1), 0.3)


def save(name, out, peak, rate=44100):
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(rate)
        f.writeframes((out * peak / np.abs(out).max() * 32767).astype("<i2").tobytes())


bag()
oilcloth()
rustle()
clink()
print("saved to", OUT)
