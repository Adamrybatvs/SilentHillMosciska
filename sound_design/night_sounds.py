"""Procedural night sounds for the Godot project (standard library only, no numpy).

  godot/audio/night_drone.wav  12 s seamless loop: low beating drone, rumble, a faint high whine
  godot/audio/lamp_buzz.wav     2 s seamless loop: 100 Hz mains buzz of a failing sodium lamp, crackle
  godot/audio/kid_step.wav      one bare footstep on asphalt

Run:  py sound_design/night_sounds.py
The two loops need edit/loop_mode=2 in their .import files (set after the first Godot import).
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


if __name__ == "__main__":
    drone()
    buzz()
    step()
