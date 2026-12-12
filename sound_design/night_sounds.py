"""Procedural night sounds for the Godot project (standard library only, no numpy).

  godot/audio/night_drone.wav  12 s seamless loop: low beating drone, rumble, a faint high whine
  godot/audio/lamp_buzz.wav     2 s seamless loop: 100 Hz mains buzz of a failing sodium lamp, crackle
  godot/audio/kid_step.wav      one bare footstep on asphalt
  godot/audio/spider_skitter.wav  1.2 s seamless loop: many hard leg tips ticking on a surface
  godot/audio/spider_bite.wav     the spider hitting the face: thump, wet crunches, hiss
  godot/audio/heartbeat.wav       5 s of a racing heartbeat slowing down, after an attack
  godot/audio/spider_scratch_1..4.wav  short claw scratching / chittering a lurking spider makes

Run:  py sound_design/night_sounds.py
The three loops need edit/loop_mode=2 in their .import files (set after the first Godot import).
"""
import math
import random
import struct
import wave
from pathlib import Path

SR = 22050
OUT = Path(__file__).resolve().parents[1] / "godot" / "audio"
rng = random.Random(1313)


def save(name, x, peak):
    m = max(abs(v) for v in x) or 1.0
    k = 32767 * peak / m
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(round(v * k))) for v in x))
    print("wrote", OUT / name, len(x) / SR, "s")


def lowpass_noise(n, a):
    """One-pole low-passed white noise, made seamless by running it twice round the loop."""
    y = 0.0
    out = [0.0] * n
    for rep in range(2):
        for i in range(n):
            y += a * (rng.uniform(-1, 1) - y)
            out[i] = y
    return out


def drone():
    T = 12.0
    n = int(SR * T)
    rumble = lowpass_noise(n, 0.004)
    hiss = lowpass_noise(n, 0.05)
    x = []
    for i in range(n):
        t = i / SR
        swell = 0.5 + 0.5 * math.sin(2 * math.pi * t / T)               # one breath per loop
        slow = 0.5 + 0.5 * math.sin(2 * math.pi * 2 * t / T + 1.3)
        # every frequency is a whole number of cycles per 12 s, so the loop has no seam
        v = (0.55 * math.sin(2 * math.pi * (493 / 12) * t)
             + 0.45 * math.sin(2 * math.pi * (501 / 12) * t)            # beats with the first, 0.67 Hz
             + 0.30 * math.sin(2 * math.pi * (660 / 12) * t + 0.4) * slow
             + 0.12 * math.sin(2 * math.pi * (989 / 12) * t) * swell)
        v += 9.0 * rumble[i]
        v += 0.25 * hiss[i] * slow
        v += 0.035 * math.sin(2 * math.pi * (22000 / 12) * t + 3 * math.sin(2 * math.pi * t / 4)) * swell ** 3
        x.append(v)
    save("night_drone.wav", x, 0.8)


def buzz():
    T = 2.0
    n = int(SR * T)
    x = []
    crackle = 0.0
    for i in range(n):
        t = i / SR
        h = math.sin(2 * math.pi * 100 * t)
        v = math.tanh(3.0 * h) * 0.5                                    # clipped hum: buzzy, not a pure tone
        v += 0.25 * math.sin(2 * math.pi * 200 * t + 0.3)
        v += 0.12 * math.sin(2 * math.pi * 300 * t + 1.1)
        v += 0.08 * math.sin(2 * math.pi * 1100 * t) * (0.5 + 0.5 * math.sin(2 * math.pi * 3 * t))
        if rng.random() < 0.0009:
            crackle = rng.uniform(0.5, 1.0)
        v += crackle * rng.uniform(-1, 1)
        crackle *= 0.985
        x.append(v)
    save("lamp_buzz.wav", x, 0.7)


def step():
    n = int(SR * 0.16)
    x = []
    y = 0.0
    for i in range(n):
        t = i / SR
        y += 0.35 * (rng.uniform(-1, 1) - y)
        slap = y * math.exp(-t / 0.012)                                 # skin on asphalt
        thump = 0.8 * math.sin(2 * math.pi * 85 * t) * math.exp(-t / 0.03)
        grit = 0.15 * rng.uniform(-1, 1) * math.exp(-t / 0.05)
        x.append(slap + thump + grit)
    save("kid_step.wav", x, 0.9)


def skitter():
    T = 1.2
    n = int(SR * T)
    x = [0.0] * n
    t0 = 0.0
    while t0 < T:                                                       # 8 legs, fast and uneven
        i = int(t0 * SR)
        amp = rng.uniform(0.4, 1.0)
        f = rng.uniform(2500, 5200)
        for k in range(int(SR * 0.012)):
            tt = k / SR
            x[(i + k) % n] += amp * math.sin(2 * math.pi * f * tt) * math.exp(-tt / 0.0016) + 0.4 * amp * rng.uniform(-1, 1) * math.exp(-tt / 0.0008)
        t0 += rng.uniform(0.008, 0.035)
    y = 0.0
    for i in range(n):                                                  # faint scraping under the ticks
        y += 0.2 * (rng.uniform(-1, 1) - y)
        x[i] += 0.12 * y * (0.6 + 0.4 * math.sin(2 * math.pi * 5 * i / SR))
    save("spider_skitter.wav", x, 0.85)


def bite():
    n = int(SR * 0.7)
    x = [0.0] * n
    for i in range(n):                                                  # body blow
        t = i / SR
        x[i] += 1.2 * math.sin(2 * math.pi * (70 - 30 * t) * t) * math.exp(-t / 0.06)
    for c in range(7):                                                  # wet crunches
        start = int(SR * (0.01 + c * rng.uniform(0.03, 0.07)))
        y = 0.0
        for k in range(int(SR * 0.04)):
            if start + k >= n:
                break
            y += 0.55 * (rng.uniform(-1, 1) - y)
            x[start + k] += rng.uniform(0.5, 0.9) * y * math.exp(-k / SR / 0.009)
    y = 0.0
    for i in range(int(SR * 0.15), n):                                  # hiss tail
        t = (i - SR * 0.15) / SR
        y += 0.5 * (rng.uniform(-1, 1) - y)
        x[i] += 0.25 * y * math.exp(-t / 0.18)
    save("spider_bite.wav", x, 0.95)


def heartbeat():
    T = 5.0
    n = int(SR * T)
    x = [0.0] * n
    t0 = 0.05
    while t0 < T - 0.4:
        bpm = 150 - 60 * (t0 / T)                                       # racing, then calming a little
        for lag, amp in ((0.0, 1.0), (0.17, 0.6)):                      # lub - dub
            start = int((t0 + lag) * SR)
            for k in range(int(SR * 0.16)):
                if start + k >= n:
                    break
                tt = k / SR
                x[start + k] += amp * math.sin(2 * math.pi * (48 + 20 * math.exp(-tt / 0.02)) * tt) * math.exp(-tt / 0.045)
        t0 += 60.0 / bpm
    save("heartbeat.wav", x, 0.9)


def scratch(idx):
    """Claws dragged over plaster or wood in a few short strokes, grainy ticks inside each stroke,
    sometimes a wet chitter of the mouthparts at the end."""
    T = rng.uniform(0.45, 0.9)
    n = int(SR * T)
    x = [0.0] * n
    t0 = rng.uniform(0.0, 0.05)
    strokes = rng.randint(2, 4)
    for _ in range(strokes):
        L = rng.uniform(0.06, 0.18)
        start = int(t0 * SR)
        lp = hp = 0.0
        a = rng.uniform(0.25, 0.5)                                       # brightness of the scrape
        grain = 0.0
        for k in range(int(L * SR)):
            if start + k >= n:
                break
            u = k / (L * SR)
            env = math.sin(math.pi * u) ** 0.6
            w = rng.uniform(-1, 1)
            lp += a * (w - lp)
            hp = w - lp                                                 # crude band: noise minus its low part
            if rng.random() < 0.004:                                    # catching on grain
                grain = 1.0
            grain *= 0.93
            x[start + k] += env * (0.5 * hp + 0.35 * lp) * (0.5 + 0.8 * grain)
        t0 += L + rng.uniform(0.02, 0.12)
        if t0 > T - 0.1:
            break
    if rng.random() < 0.7:                                              # chitter: fast clicks
        c = int(min(t0, T - 0.12) * SR)
        for j in range(rng.randint(5, 12)):
            i = c + int(j * SR * rng.uniform(0.007, 0.013))
            f = rng.uniform(1800, 3600)
            for k in range(int(SR * 0.008)):
                if i + k >= n:
                    break
                tt = k / SR
                x[i + k] += 0.8 * math.sin(2 * math.pi * f * tt) * math.exp(-tt / 0.0015)
    for i in range(int(SR * 0.01)):                                     # no clicks at the edges
        x[i] *= i / (SR * 0.01)
        x[n - 1 - i] *= i / (SR * 0.01)
    save("spider_scratch_%d.wav" % idx, x, 0.9)


if __name__ == "__main__":
    drone()
    buzz()
    step()
    skitter()
    bite()
    heartbeat()
    for i in range(1, 5):
        scratch(i)
