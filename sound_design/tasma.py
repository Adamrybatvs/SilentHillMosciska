"""The curse on the hero's phone, from the take sr_tasma (kwestie_dni.py): godot/story/klatwa.wav, which phone.gd plays after
the broken bottle of telefon.wav, and godot/story/klatwa_koniec.wav, the same from "świata nie widzieli!" on, which he plays
to Krzychu (fog.json, node "tasma"). It gets the dictaphone sound of generate_phone_recording.py: narrow band, soft
clipping, wind and hiss.
    Godot_console --headless --path godot --script ../sound_design/decode_mp3.gd -- --from=<abs. out/dni_raw> --out=<dir>
    python sound_design/tasma.py <dir>
The model says the whole curse, wanders off after "Dopóki ten, co…" and then says it once more from "I nikt stąd" on.
TAKE leaves out the first ending. Prints when each sentence begins, for the captions in phone.gd."""
import sys, wave
from pathlib import Path
import numpy as np

STORY = Path(__file__).resolve().parents[1] / "godot/story"
SR = 22050
TAKE = [(0.0, 8.20), (14.19, 19.62)]                       # seconds of the take
SENTENCES = {"Ostatnia była!": .04, "Żebyście, kurwa": 3.36, "świata": 4.39, "Żeby wam pająk": 5.85, "I nikt stąd": 14.45, "Dopóki ten": 17.61}
LEAD = .3                                                  # seconds of wind before the first word


def bandpass(x, lo, hi):                                   # as in generate_phone_recording.py
    f = np.fft.rfftfreq(len(x), 1 / SR)
    low = .5 - .5 * np.cos(np.pi * np.clip((f - lo * .65) / (lo * .35), 0, 1))
    high = .5 + .5 * np.cos(np.pi * np.clip((f - hi) / (hi * .35), 0, 1))
    return np.fft.irfft(np.fft.rfft(x) * low * high, len(x))


def edges(x, seconds=.012):
    n = int(seconds * SR)
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-n:] *= np.linspace(1, 0, n)
    return x


def save(name, x):
    with wave.open(str(STORY / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print("%-20s %.2f s" % (name, len(x) / SR))


pcm = np.fromfile(Path(sys.argv[1]) / "sr_tasma_44100.raw", dtype="<f4").astype(float)
pcm = np.fft.irfft(np.fft.rfft(pcm)[:len(pcm) // 4 + 1], len(pcm) // 2) / 2     # to 22050 Hz
voice = np.concatenate([np.zeros(int(LEAD * SR))] + [edges(pcm[int(a * SR):int(b * SR)]) for a, b in TAKE])
with wave.open(str(STORY.parent / "audio/wind.wav")) as w:
    wind = np.frombuffer(w.readframes(w.getnframes()), "<i2").reshape(-1, w.getnchannels()).mean(1) / 32768
    wind = np.interp(np.arange(len(voice)) / SR, np.arange(len(wind)) / w.getframerate(), wind)
mix = voice / abs(voice).max() * .9 + wind / abs(wind).max() * .8 * .055 + np.random.default_rng(7).normal(0, .0045, len(voice))
mix = np.tanh(bandpass(mix, 160, 6800) * 1.45) / np.tanh(1.45)
mix *= .89 / abs(mix).max()
save("klatwa.wav", edges(mix, .003))


def at(second):
    """Where this second of the take is in klatwa.wav."""
    clock = LEAD
    for a, b in TAKE:
        if a <= second < b:
            return clock + second - a
        clock += b - a


save("klatwa_koniec.wav", edges(mix[int(at(SENTENCES["świata"]) * SR):], .003))
for text, second in SENTENCES.items():
    print("%6.2f  %s" % (at(second), text))
