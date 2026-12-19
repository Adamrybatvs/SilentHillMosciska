"""Synthesize realistic deep medium-large village dog ("burek") barks and panting
using pure NumPy + standard library (no downloads, runs with Blender's bundled Python).

    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python sound_design/brutus_bark.py

Writes into godot/characters/brutus/:
    bark_1.wav  punchy single chesty "woof"
    bark_2.wav  energetic double "hau-hau"
    bark_3.wav  deeper gruff yard-guard bark
    bark_4.wav  excited playful short bark pair
    pant.wav    soft panting burst
"""
import math
import os
import wave
from pathlib import Path
import numpy as np

SR = 24000
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "godot" / "characters" / "brutus"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(7711)


def biquad_bandpass(x, f0, q, sr=SR):
    """Direct-form II bandpass filter (constant-skirt peak gain)."""
    w0 = 2.0 * math.pi * f0 / sr
    alpha = math.sin(w0) / (2.0 * q)
    b0 = alpha
    b1 = 0.0
    b2 = -alpha
    a0 = 1.0 + alpha
    a1 = -2.0 * math.cos(w0)
    a2 = 1.0 - alpha
    b0 /= a0; b2 /= a0; a1 /= a0; a2 /= a0
    y = np.zeros_like(x)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(len(x)):
        xi = float(x[i])
        yi = b0 * xi + b2 * x2 - a1 * y1 - a2 * y2
        y[i] = yi
        x2, x1 = x1, xi
        y2, y1 = y1, yi
    return y


def time_varying_formant(x, f_curve, q, sr=SR):
    """Smooth piecewise-short-window formant filter for vowel shift (hA -> U -> f)."""
    y = np.zeros_like(x)
    win = 256
    for i in range(0, len(x), win):
        end = min(len(x), i + win)
        f = float(np.mean(f_curve[i:end]))
        w0 = 2.0 * math.pi * np.clip(f, 80.0, sr * 0.44) / sr
        alpha = math.sin(w0) / (2.0 * q)
        b0 = alpha / (1.0 + alpha)
        b2 = -b0
        a1 = -2.0 * math.cos(w0) / (1.0 + alpha)
        a2 = (1.0 - alpha) / (1.0 + alpha)
        s0 = max(0, i - 128)
        seg = x[s0:end]
        out = np.zeros(len(seg), dtype=np.float32)
        x1 = x2 = y1 = y2 = 0.0
        for k in range(len(seg)):
            xi = float(seg[k])
            yi = b0 * xi + b2 * x2 - a1 * y1 - a2 * y2
            out[k] = yi
            x2, x1 = x1, xi
            y2, y1 = y1, yi
        offset = i - s0
        y[i:end] = out[offset:]
    return y


def one_bark(dur=0.26, f_peak=320.0, f_end=155.0, rasp=0.45, growl=0.0):
    n = int(SR * dur)
    t = np.linspace(0.0, dur, n, endpoint=False, dtype=np.float32)

    # Sharp canine attack -> rounded chest peak -> fast decay
    attack = np.clip(t / 0.022, 0.0, 1.0) ** 0.7
    decay = np.exp(-np.maximum(0.0, t - 0.032) / (dur * 0.34))
    env = attack * decay * np.clip((dur - t) / 0.03, 0.0, 1.0)

    # Pitch contour with natural vocal fold jitter & subharmonic chaos (crucial for realism!)
    u = t / dur
    f0 = f_peak * (0.72 + 0.38 * np.exp(-((u - 0.14) / 0.14) ** 2))
    f0 = f0 * (1.0 - 0.42 * (u ** 1.25))
    f0 = np.maximum(f_end * 0.75, f0)
    # Slow wobble + micro cycle jitter
    f0 += 16.0 * np.sin(2.0 * np.pi * 29.0 * t) * env
    f0 += rng.normal(0.0, 9.0 + 18.0 * rasp, n)
    phase = np.cumsum(f0 / SR) % 1.0

    # Asymmetric glottal pulse (rich odd + even harmonics, slight soft clipping)
    glottal = np.where(phase < 0.38, np.sin(phase / 0.38 * np.pi), -0.35 * np.sin((phase - 0.38) / 0.62 * np.pi))
    # Subharmonic gravelly roughness typical of a big mutt bark
    sub = np.sin(2.0 * np.pi * np.cumsum(f0 * 0.5 / SR))
    source = (glottal + 0.28 * rasp * sub * glottal) * env
    source = np.tanh(source * (2.2 + rasp * 1.4))

    # Breath burst at onset ("h-") and exhale tail ("-f")
    noise = rng.standard_normal(n).astype(np.float32)
    onset_n = np.exp(-((t - 0.018) / 0.028) ** 2)
    tail_n = np.exp(-((t - dur * 0.42) / (dur * 0.28)) ** 2) * 0.65
    breath = noise * (onset_n * 0.75 + tail_n * 0.45)

    # Dynamic vocal tract formants closing from open "HA" to closed "U/F"
    f1 = 620.0 - 290.0 * (u ** 0.75)
    f2 = 1380.0 - 620.0 * (u ** 0.85)
    f3 = 2600.0 - 700.0 * u
    y = (
        1.15 * time_varying_formant(source, f1, 3.0)
        + 0.78 * time_varying_formant(source, f2, 4.0)
        + 0.35 * rasp * time_varying_formant(source, f3, 4.5)
        + 0.48 * biquad_bandpass(breath, 1050.0, 1.3)
        + 0.22 * biquad_bandpass(breath, 2400.0, 1.8)
    )
    if growl > 0.0:
        am = 0.55 + 0.45 * np.sin(2.0 * np.pi * 24.0 * t + rng.uniform(0, 6.28))
        y += growl * biquad_bandpass(noise, 340.0, 2.2) * am * env * 1.4

    # Chest low body thump
    y += 0.25 * biquad_bandpass(source, 165.0, 1.6)
    return y


def add_yard_echo(x):
    """Subtle duplex-wall & fence outdoor slapback reflections."""
    pad = int(SR * 0.22)
    y = np.zeros(len(x) + pad, dtype=np.float32)
    y[:len(x)] += x
    for delay_ms, gain in ((44.0, 0.14), (112.0, 0.07)):
        d = int(SR * delay_ms / 1000.0)
        y[d:d + len(x)] += x * gain
    # Soft low-pass on tail via 2-tap smoothing
    y = 0.75 * y + 0.25 * np.roll(y, 1)
    y[0] = 0.0
    return y


def save_wav(name, x, peak=0.88):
    m = float(np.max(np.abs(x))) or 1.0
    pcm = np.clip(x * (peak / m), -1.0, 1.0)
    data = (pcm * 32767.0).astype("<i2").tobytes()
    path = OUT / name
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)
    print(f"wrote {path} ({len(x) / SR:.2f} s)")


def main():
    # 1. Punchy single "WOOF!"
    save_wav("bark_1.wav", add_yard_echo(one_bark(0.25, 340.0, 150.0, rasp=0.45)))

    # 2. Double energetic "HAU-HAU!"
    b2a = one_bark(0.21, 365.0, 165.0, rasp=0.42)
    gap = np.zeros(int(SR * 0.11), dtype=np.float32)
    b2b = one_bark(0.24, 330.0, 145.0, rasp=0.52)
    save_wav("bark_2.wav", add_yard_echo(np.concatenate([b2a, gap, b2b])))

    # 3. Deeper gruff guard bark
    save_wav("bark_3.wav", add_yard_echo(one_bark(0.32, 265.0, 125.0, rasp=0.68, growl=0.45)))

    # 4. Excited playful triple bark
    b4a = one_bark(0.17, 410.0, 200.0, rasp=0.35)
    g1 = np.zeros(int(SR * 0.09), dtype=np.float32)
    b4b = one_bark(0.19, 390.0, 185.0, rasp=0.40)
    g2 = np.zeros(int(SR * 0.13), dtype=np.float32)
    b4c = one_bark(0.22, 350.0, 155.0, rasp=0.46)
    save_wav("bark_4.wav", add_yard_echo(np.concatenate([b4a, g1, b4b, g2, b4c])))

    # 5. Soft happy panting cycle
    n = int(SR * 0.52)
    t = np.linspace(0.0, 0.52, n, endpoint=False, dtype=np.float32)
    noise = rng.standard_normal(n).astype(np.float32)
    in_env = np.exp(-((t - 0.12) / 0.075) ** 2)
    out_env = np.exp(-((t - 0.36) / 0.085) ** 2)
    pant = biquad_bandpass(noise, 1300.0, 1.8) * in_env * 0.8 + biquad_bandpass(noise, 950.0, 1.6) * out_env
    save_wav("pant.wav", pant, peak=0.45)


main()
