"""Procedural sounds of the night centipede (numpy).
  godot/audio/centipede_walk.wav    2.4 s seamless loop: thirty-odd long nails ticking on the ground one after another, something wet dragged along
  godot/audio/centipede_rattle.wav  3 s: it rears up; plates rattle against each other, a wet breath through a full mouth
Run: python sound_design/centipede_sounds.py    (the loop needs edit/loop_mode=2 in its .import file)
"""
import wave
from pathlib import Path
import numpy as np

SR = 22050
OUT = Path(__file__).resolve().parents[1] / "godot" / "audio"
r = np.random.default_rng(77)


def band(n, lo, hi):
    """Noise between two frequencies; seamless, as it is made of whole waves."""
    f = np.fft.rfftfreq(n, 1 / SR)
    x = np.fft.irfft((r.normal(size=len(f)) + 1j * r.normal(size=len(f))) * np.exp(-np.clip((lo - f) / (lo * .3), 0, None) ** 2 - np.clip((f - hi) / (hi * .3), 0, None) ** 2), n)
    return x / x.std()


def tick(out, at, gain, hz, decay):
    n = int(.03 * SR); t = np.arange(n) / SR
    s = gain * (np.sin(6.283 * hz * t) * np.exp(-t * decay) + .7 * r.normal(size=n) * np.exp(-t * decay * 2.2))
    np.add.at(out, (int(at * SR) + np.arange(n)) % len(out), s)


def save(name, x, peak):
    x = np.clip(x / np.abs(x).max() * peak * 32767, -32767, 32767).astype("<i2")
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(x.tobytes())
    print(name, round(len(x) / SR, 2), "s")


T = 2.4; n = int(T * SR); t = np.arange(n) / SR
x = np.zeros(n)
for wave_ in range(6):                                  # the wave of steps runs along the body
    for leg in range(17):
        for side in (0, .2):
            tick(x, (wave_ * .4 + leg * .4 * .16 + side + r.normal(0, .008)) % T, r.uniform(.25, 1) ** 1.5, r.uniform(1500, 3900), r.uniform(220, 420))
drag = band(n, 250, 1100) * (.55 + .45 * np.sin(6.283 * t / T * 6)) ** 2
save("centipede_walk.wav", x + .10 * drag, .6)

T = 3.0; n = int(T * SR); t = np.arange(n) / SR
x = np.zeros(n); at = 0.0
while at < 2.6:
    env = np.sin(np.pi * min(1, at / 2.6)) ** .5
    tick(x, at, r.uniform(.4, 1) * env, r.uniform(700, 2300), r.uniform(140, 300))
    at += r.uniform(.012, .030) * (1 + .8 * np.sin(at * 9) ** 2)
breath = band(n, 350, 2400) * np.interp(t, [0, .5, 1.3, 2.4, 3], [0, .8, 1, .35, 0])
gurgle = np.zeros(n); at = .15
while at < 2.6:
    m = int(.05 * SR); u = np.arange(m) / SR; f = r.uniform(140, 420)
    np.add.at(gurgle, (int(at * SR) + np.arange(m)) % n, np.sin(6.283 * (f * u + f * 5 * u * u)) * np.exp(-u * 60)); at += r.exponential(.05) + .015
save("centipede_rattle.wav", x * .8 + .16 * breath * (.6 + .4 * np.sin(6.283 * 27 * t)) + .55 * gurgle * np.interp(t, [0, .4, 2.2, 3], [0, 1, .8, 0]), .75)
