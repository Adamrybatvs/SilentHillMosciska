"""Cut ElevenLabs footstep recordings (out/steps_raw/<kind>_<take>.mp3) into single steps
godot/audio/steps/<kind>_<n>.wav, mono 44.1 kHz 16-bit.
Run with Blender's bundled Python (aud decodes MP3, numpy is there):
    blender -b --factory-startup -P sound_design/cut_footsteps.py
"""
import wave
from pathlib import Path
import numpy as np
import aud

root = Path(__file__).resolve().parents[1]
raw_dir = root / "out" / "steps_raw"
dst_dir = root / "godot" / "audio" / "steps"
dst_dir.mkdir(parents=True, exist_ok=True)

KINDS = ["asphalt", "concrete", "grass", "gravel", "dirt", "wood"]
MAX_PER_KIND = 12
MIN_GAP = 0.32          # seconds between two steps
MAX_LEN = 0.55          # longest step kept
PEAK = 0.72             # every step normalised to this peak


def load(path):
    snd = aud.Sound(str(path))
    rate = int(snd.specs[0])
    x = np.asarray(snd.data(), dtype=np.float64)
    if x.ndim > 1:
        x = x.mean(axis=1)
    return x, rate


def envelope(x, rate, ms=8.0):
    n = max(1, int(rate * ms / 1000.0))
    k = np.ones(n) / n
    return np.convolve(np.abs(x), k, mode="same")


def onsets(env, rate):
    floor = np.percentile(env, 20)
    thr = max(env.max() * 0.18, floor * 5.0)
    above = env > thr
    starts = np.where(above & ~np.roll(above, 1))[0]
    out = []
    for s in starts:
        if not out or s - out[-1] > MIN_GAP * rate:
            out.append(int(s))
    return out, thr


def cut(x, env, rate, start, stop):
    a = max(0, start - int(rate * 0.012))
    b = min(len(x), stop)
    seg = x[a:b].copy()
    e = env[a:b]
    pk = e.max()
    tail = np.where(e > pk * 0.04)[0]
    if len(tail):
        seg = seg[: min(len(seg), tail[-1] + int(rate * 0.04))]
    if len(seg) < rate * 0.07:
        return None
    fi = min(len(seg), int(rate * 0.003))
    fo = min(len(seg), int(rate * 0.035))
    seg[:fi] *= np.linspace(0.0, 1.0, fi)
    seg[-fo:] *= np.linspace(1.0, 0.0, fo)
    seg -= seg.mean()
    return seg * (PEAK / (np.abs(seg).max() + 1e-9))


def save(path, seg, rate):
    pcm = np.clip(np.round(seg * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes(pcm.tobytes())


for old in dst_dir.glob("*.wav"):
    old.unlink()
for kind in KINDS:
    found = []                                # (loudness, segment, rate, source)
    for take in sorted(raw_dir.glob(f"{kind}_*.mp3")):
        x, rate = load(take)
        env = envelope(x, rate)
        ons, thr = onsets(env, rate)
        for i, s in enumerate(ons):
            stop = ons[i + 1] - int(rate * 0.02) if i + 1 < len(ons) else len(x)
            stop = min(stop, s + int(rate * MAX_LEN))
            loud = float(env[s:stop].max())
            seg = cut(x, env, rate, s, stop)
            if seg is not None:
                found.append((loud, seg, rate, take.name))
    if not found:
        print(f"{kind}: no steps found")
        continue
    # drop the faintest and the loudest quarter (scuffs, double hits), keep the even middle
    found.sort(key=lambda f: f[0])
    q = len(found) // 4 if len(found) >= 8 else 0
    keep = found[q: len(found) - q] if q else found
    if len(keep) > MAX_PER_KIND:
        idx = np.linspace(0, len(keep) - 1, MAX_PER_KIND).round().astype(int)
        keep = [keep[i] for i in idx]
    for n, (loud, seg, rate, src) in enumerate(keep, 1):
        save(dst_dir / f"{kind}_{n}.wav", seg, rate)
    print(f"{kind}: {len(found)} steps found, kept {len(keep)}, lengths "
          + ", ".join(f"{len(k[1]) / k[2]:.2f}" for k in keep))
