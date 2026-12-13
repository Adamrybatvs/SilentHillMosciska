"""Post-process raw Jacek SAPI voice WAVs (subtle pitch warmth, trimming, outdoor reflections).
Run with Blender's bundled Python (has numpy):
    blender -b --factory-startup -P sound_design/process_jacek_voice.py
"""
import os, wave
from pathlib import Path
import numpy as np

root = Path(__file__).resolve().parents[1]
raw_dir = root / "out" / "voice_jacek"
dst_dir = root / "godot" / "characters" / "jacek"
dst_dir.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(713)

for wav_path in sorted(raw_dir.glob("*.wav")):
    with wave.open(str(wav_path), "rb") as w:
        sr = w.getframerate()
        nch = w.getnchannels()
        frames = w.readframes(w.getnframes())
    x = np.frombuffer(frames, dtype="<i2").astype(np.float64) / 32768.0
    if nch > 1:
        x = x.reshape(-1, nch).mean(axis=1)

    # Trim leading/trailing silence neatly
    peak = np.max(np.abs(x)) + 1e-9
    active = np.where(np.abs(x) > peak * 0.015)[0]
    if len(active):
        lo = max(0, active[0] - int(sr * 0.04))
        hi = min(len(x), active[-1] + int(sr * 0.14))
        x = x[lo:hi]

    # Subtle 5% pitch/tempo drop so voice sounds slightly deeper and more natural/casual
    new_len = int(len(x) * 1.05)
    x = np.interp(np.linspace(0, len(x) - 1, new_len), np.arange(len(x)), x)

    # Simple high-pass (remove DC/rumble) + gentle compression
    alpha = 0.97
    y = np.empty_like(x)
    y[0] = x[0]
    for i in range(1, len(x)):
        y[i] = alpha * (y[i - 1] + x[i] - x[i - 1])
    x = np.tanh(y * 1.45) / np.tanh(1.45)

    # Sparse outdoor reflection tail (matches synthesize.py outdoor acoustics)
    tail = int(sr * 0.28)
    imp = np.zeros(tail, dtype=np.float64)
    imp[0] = 1.0
    for delay, vol in [(0.032, 0.07), (0.068, 0.042), (0.115, 0.025)]:
        idx = int(sr * delay)
        if idx < tail:
            imp[idx] = vol
    imp += rng.normal(0.0, 0.001, tail) * np.exp(-np.arange(tail) / (sr * 0.08))
    out = np.convolve(x, imp, mode="full")[: len(x) + int(sr * 0.12)]

    # Smooth fade-out and normalize
    fade = min(int(sr * 0.05), len(out))
    out[-fade:] *= np.linspace(1.0, 0.0, fade)
    out = out * (0.86 / (np.max(np.abs(out)) + 1e-9))
    pcm = np.clip(np.round(out * 32767.0), -32768, 32767).astype("<i2")

    dst = dst_dir / wav_path.name
    with wave.open(str(dst), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(pcm.tobytes())
    print(f"OK {dst.name}: {len(pcm)/sr:.2f}s")
