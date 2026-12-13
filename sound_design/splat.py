"""Three original wet impact cues. Run with python sound_design/splat.py."""
from math import exp, sin, tau, tanh
from pathlib import Path
from random import Random
import struct
import wave

SR = 44100
OUT = Path(__file__).resolve().parents[1] / "godot/audio"


def render(index):
    rng = Random(3261 + index)
    samples = [0.] * SR

    def burst(start, duration, level, freq, end, noise, cutoff):
        phase = low = 0.
        count = int(duration * SR)
        for i in range(count):
            u = i / count
            low += cutoff * (rng.uniform(-1, 1) - low)
            phase += tau / SR * (end + (freq - end) * (1-u)**3)
            env = min(1., i/22) * exp(-4.3*u) * (1-u*u)
            samples[int(start*SR)+i] += env * level * (sin(phase) + noise * low)

    # Woody contact and deep, falling body resonance.
    burst(0, .068, .43, 730, 275, 1.8, .8)
    burst(.004, .29, .94, 146+index*8, 41, .32, .14)
    burst(.012, .13, .33, 248, 154, .7, .31)
    # A cluster of damped, rising bubble resonances and wet tearing noises.
    for i in range(90):
        t = .015 + .28*rng.random()**2
        f = rng.uniform(135, 1250)
        burst(t, rng.uniform(.023,.11), rng.uniform(.05,.21)*exp(-4*t),
              f, f*rng.uniform(1.3,3.8), rng.uniform(.5,2.4), rng.uniform(.1,.78))
    for i in range(18):
        t = rng.uniform(.17,.71)
        f = rng.uniform(280, 1550)
        burst(t, rng.uniform(.03,.13), .13*(1-t), f, f*1.95, .88, .37)
    # Short scattered reflections.
    dry = samples.copy()
    for delay, gain in [(.031,.14),(.052,.09),(.092,.055),(.139,.035)]:
        for i in range(int(delay*SR),SR):
            samples[i] += dry[i-int(delay*SR)]*gain
    with wave.open(str(OUT / f"slime_{index}.wav"), "wb") as w:
        w.setparams((1,2,SR,0,"NONE",""))
        w.writeframes(b"".join(struct.pack("<h",round(29300*tanh(v*1.17))) for v in samples))


for variant in range(1,4):
    render(variant)
