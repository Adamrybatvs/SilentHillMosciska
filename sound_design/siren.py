"""Distant air-raid siren for story/outbreak.gd: godot/audio/siren.wav (stereo, 44.1 kHz, 16-bit).

Electromechanical two-rotor sirens heard from across the town. A slotted rotor chops the air into
pulses, so the tone is a buzzy, breathy howl, not a clean whistle. Both rotors sit on one shaft, so
their pitches keep a fixed 6:5 ratio (10 and 12 ports): the minor-third chord of the classic siren.

Each siren spins up from a low flutter (5 s), wails up and down on a slow sine for 15 s (period
7.5 s, two full cycles), then the motor is cut and the pitch sinks in a long falling moan (8 s).
The heads rotate, so the level swells and dulls as each horn turns towards and away from the
listener. Three sirens at different distances start a little apart and drift out of step, which
gives the uneasy overlapping chorus. Distance: air absorption (low-pass), slap-back echoes from
the hills and a long diffuse tail, more of it for the farther sirens.

Run with Blender's Python (numpy):
    blender -b --factory-startup -P sound_design/siren.py
"""
import wave
from pathlib import Path
import numpy as np

root = Path(__file__).resolve().parents[1]
out = root / "godot" / "audio" / "siren.wav"

SR = 44100
SPIN_UP = 5.0          # s from rest to the top of the first rise
WAIL = 15.0            # s of rising and falling
PERIOD = 7.5           # s per up-and-down
RUN_DOWN = 8.0         # s, motor off, pitch sinks
TAIL = 5.0             # s of echo after the last siren stops
LOW, HIGH = 205.0, 420.0   # Hz, lower rotor; the upper one is x1.2
RATIO = 1.2            # 12 ports / 10 ports on one shaft
TARGET_DB = -13.0      # loudest second, dBFS RMS (outbreak.gd plays it at -7 dB)
rng = np.random.default_rng(7)


def lp(x, fc, order=2):
    X = np.fft.rfft(x)
    fr = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(X / (1 + (fr / fc) ** 2) ** (order / 2), len(x))


def hp(x, fc):
    X = np.fft.rfft(x)
    fr = np.fft.rfftfreq(len(x), 1 / SR)
    H = (fr / fc) ** 2 / (1 + (fr / fc) ** 2)
    return np.fft.irfft(X * H, len(x))


def bp(x, lo, hi):
    return hp(lp(x, hi), lo)


def convolve(x, ir):
    m = len(x) + len(ir)
    size = 1 << (m - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[: len(x)]


def reverb_ir(seconds, decay, seed, bright):
    r = np.random.default_rng(seed)
    m = int(SR * seconds)
    tt = np.arange(m) / SR
    ir = r.normal(0, 1, m) * np.exp(-tt * 6.9 / decay)
    ir[: int(SR * 0.12)] *= np.linspace(0, 1, int(SR * 0.12))
    return lp(ir, bright)


def pitch_curve(t, scale, period, wobble_seed):
    """Lower-rotor frequency over time for one siren."""
    r = np.random.default_rng(wobble_seed)
    lo, hi = LOW * scale, HIGH * scale
    f = np.zeros_like(t)
    # spin-up: slow at first (heavy rotor), then quicker into the top
    up = t < SPIN_UP
    k = t[up] / SPIN_UP
    f[up] = 18 + (hi - 18) * (1 - np.cos(np.pi * k ** 0.8)) / 2
    # wail: sine between lo and hi, starting at the top; lingers a little near the top like a loaded motor
    on = (t >= SPIN_UP) & (t < SPIN_UP + WAIL)
    w = 0.5 + 0.5 * np.cos(2 * np.pi * (t[on] - SPIN_UP) / period)
    f[on] = lo + (hi - lo) * w ** 0.85
    # run-down: friction and air drag, quick at first, then a slow sink to a stop
    dn = (t >= SPIN_UP + WAIL) & (t < SPIN_UP + WAIL + RUN_DOWN)
    f_end = lo + (hi - lo) * (0.5 + 0.5 * np.cos(2 * np.pi * WAIL / period)) ** 0.85
    kd = (t[dn] - SPIN_UP - WAIL) / RUN_DOWN
    f[dn] = f_end * np.exp(-1.4 * kd) * (1 - kd) ** 0.7
    # the motor is never perfectly steady
    knots = np.arange(0, t[-1] + 1, 0.35)
    jit = np.interp(t, knots, r.normal(0, 1, len(knots)))
    f *= 1 + 0.003 * jit + 0.002 * np.sin(2 * np.pi * 0.23 * t)
    return np.maximum(f, 0.0)


def siren_source(f, seed):
    """Chopped-air tone of one two-rotor siren with breathy turbulence on every pulse."""
    r = np.random.default_rng(seed)
    out = np.zeros_like(f)
    for mult, gain in ((1.0, 1.0), (RATIO, 0.8)):
        ph = 2 * np.pi * np.cumsum(f * mult) / SR + r.uniform(0, 6.28)
        # port opening: rounded square with a little asymmetry (adds even harmonics)
        pulse = np.tanh(2.6 * (np.sin(ph) + 0.22 * np.sin(2 * ph + 0.7)))
        # air pushed through each open port is turbulent: noise gated by the pulse
        gate = (0.5 + 0.5 * np.sin(ph)) ** 2
        breath = bp(r.normal(0, 1, len(f)), 400.0, 3500.0) * gate
        out += gain * (pulse + 0.55 * breath)
    # loudness follows rotor speed strongly (pressure rises with speed)
    speed = np.clip(f / HIGH, 0, 1.2)
    return out * speed ** 1.8


# siren: (start s, pitch scale, wail period, gain, pan -1..1, air low-pass Hz, rotation s, wet, seed)
SIRENS = [
    (0.0, 1.000, 7.5, 1.00, -0.15, 2300.0, 9.0, 0.55, 1),   # the nearest, over the shop roofs
    (1.6, 0.962, 7.9, 0.55, 0.55, 1700.0, 11.5, 0.80, 2),   # by the church
    (3.1, 1.035, 7.2, 0.32, -0.70, 1250.0, 13.0, 1.00, 3),   # far off, beyond the fields
]
end = max(s[0] for s in SIRENS) + SPIN_UP + WAIL + RUN_DOWN + TAIL
n = int(SR * end)
mix = np.zeros((n, 2))
report = []

for start, scale, period, gain, pan, air, rot, wet, seed in SIRENS:
    m = int(SR * (SPIN_UP + WAIL + RUN_DOWN))
    t = np.arange(m) / SR
    f = pitch_curve(t, scale, period, seed + 20)
    if seed == 1:
        report = f
    src = siren_source(f, seed)
    # rotating head: louder and brighter when the horn faces us
    face = 0.5 + 0.5 * np.cos(2 * np.pi * t / rot + rng.uniform(0, 6.28))
    bright = lp(src, air * 1.6)
    dull = lp(src, air * 0.6)
    s = (face * bright + (1 - face) * dull) * (0.45 + 0.55 * face)
    # wind gusts carry the sound in and out
    knots = np.arange(0, t[-1] + 2, 1.1)
    gust = np.interp(t, knots, rng.uniform(0.6, 1.0, len(knots)))
    w = int(SR * 0.6)
    gust = np.convolve(gust, np.ones(w) / w, mode="same")
    s = hp(lp(s * gust, air, order=2), 110.0)
    s /= np.sqrt((s ** 2).mean()) + 1e-9
    i0 = int(SR * start)
    dry = np.zeros(n)
    dry[i0:i0 + m] = s
    gl, gr = np.sqrt((1 - pan) / 2), np.sqrt((1 + pan) / 2)
    for c, g_pan in enumerate((gl, gr)):
        # slap-back from the hills and houses, later ones duller; different on each side
        echo = np.zeros(n)
        taps = [(0.38, 0.45), (0.97, 0.32), (1.71, 0.21), (2.64, 0.12)] if c == 0 else \
               [(0.52, 0.42), (1.18, 0.29), (2.02, 0.18), (2.95, 0.10)]
        for delay, g in taps:
            d = int(SR * (delay * (0.8 + 0.4 * wet)))
            echo[d:] += g * lp(dry, max(450.0, air * 0.8 - 120 * delay))[: n - d]
        tail = convolve(dry, reverb_ir(4.5, 4.0, seed * 10 + c, air * 0.9))
        tail *= 1.0 / (np.sqrt((tail ** 2).mean()) + 1e-9) * np.sqrt((dry ** 2).mean())
        ch = (1.0 - 0.45 * wet) * dry + (0.45 + 0.25 * wet) * echo + (0.35 + 0.45 * wet) * tail
        mix[:, c] += gain * g_pan * ch

fade = int(SR * 2.0)
mix[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
sec = np.array([np.sqrt((mix[i * SR:(i + 1) * SR] ** 2).mean()) for i in range(n // SR)])
mix *= 10 ** (TARGET_DB / 20) / sec.max()
peak = np.abs(mix).max()
if peak > 0.95:
    mix *= 0.95 / peak

pcm = np.clip(np.round(mix * 32767), -32768, 32767).astype("<i2")
with wave.open(str(out), "wb") as wv:
    wv.setnchannels(2)
    wv.setsampwidth(2)
    wv.setframerate(SR)
    wv.writeframes(pcm.tobytes())

sec = [20 * np.log10(np.sqrt((mix[i * SR:(i + 1) * SR] ** 2).mean()) + 1e-9) for i in range(n // SR)]
print("SIREN %.1f s, loudest second %.1f dBFS RMS, peak %.2f" % (n / SR, max(sec), np.abs(mix).max()))
print("SIREN level per second:", " ".join("%.0f" % v for v in sec))
print("SIREN near pitch every 0.5 s:", " ".join("%.0f" % report[int(i * SR / 2)] for i in range(int(len(report) / SR * 2))))
