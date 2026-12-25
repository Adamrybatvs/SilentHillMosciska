"""Work out from the recordings how Henas moves: writes godot/characters/henas/tempo.json. Run after decode_henas.gd:
    python sound_design/envelope_henas.py <dir with the raw files>
Per second there are FPS values, each 0..99:
  voice lines  mouth    how far the mouth opens
  every piece  loud     loudness; notes = the times (s) at which a new note starts
  gitara       mouth    the singing alone (the voice is the only sound above 2 kHz in that recording)
  akordeon     draw     the bellows, 0 closed, 99 drawn; it turns between two notes and moves as fast as it is loud
  skrzypce     draw     the bow, 0 at the frog, 99 at the tip; it turns on the notes"""
import glob, json, os, sys
from pathlib import Path
import numpy as np

FPS, N = 30, 2048
OUT = Path(__file__).resolve().parents[1] / "godot/characters/henas/tempo.json"


def spectrum(path):
    rate = int(Path(path).stem.split("_")[-1])
    a = np.fromfile(path, dtype=np.float32)
    n = int(len(a) / rate * FPS)
    a = np.pad(a, N // 2)
    w = np.hanning(N)
    s = np.array([np.abs(np.fft.rfft(a[int(k * rate / FPS):][:N] * w)) for k in range(n)])
    return s, np.fft.rfftfreq(N, 1 / rate)


def band(s, f, lo, hi):
    return np.sqrt((s[:, (f >= lo) & (f < hi)] ** 2).sum(1))


def smooth(a, k):
    w = np.hanning(k + 2)[1:-1]
    return np.convolve(np.pad(a, k, mode="edge"), w / w.sum(), "same")[k:-k]


def level(a, floor=.05):
    a = a / np.percentile(a, 97)
    return np.clip((a - floor) / (1 - floor), 0, 1)


def ints(a):
    return [int(round(x)) for x in np.clip(a, 0, 1) * 99]


def notes(s, f, lo, hi, least, gap):
    """Rises of the log spectrum: the start of every note."""
    m = np.log1p(40 * s[:, (f >= lo) & (f < hi)] / s.max())
    flux = np.concatenate([[m[0].sum()], np.clip(np.diff(m, axis=0), 0, None).sum(1)])
    ref = smooth(flux, 21) + least * np.median(flux[flux > 0])
    out = []
    for k in range(len(flux)):
        if flux[k] > ref[k] and flux[k] == flux[max(0, k - 2):k + 3].max() and (not out or k - out[-1] >= gap * FPS):
            out.append(k)
    return out


def swing(loud, turns, travel, lo, hi):
    """A bow or a bellows: `travel` seconds from end to end at full loudness, turning only at `turns`."""
    x, d, out, last = lo + .15, 1, [], 0
    turns = set(turns)
    for k, v in enumerate(loud):
        x += d * (.25 + .75 * v) / (travel * FPS) if v > .02 else 0
        room = hi - x if d > 0 else x - lo
        if (k in turns and room < .45 * (hi - lo) and k - last > .5 * FPS) or room <= 0:
            d, last = -d, k
        x = min(max(x, lo), hi)
        out.append(x)
    return smooth(np.array(out), 3)


files = {tuple(Path(p).stem.split("_", 1)): p for p in glob.glob(os.path.join(sys.argv[1], "*.raw"))}
data = {"fps": FPS, "voice": {}, "muzyka": {}}
for (kind, rest), path in sorted(files.items()):
    name = rest.rsplit("_", 1)[0]
    s, f = spectrum(path)
    if kind == "voice":
        v = level(smooth(band(s, f, 250, 3500), 3), .06) ** .8
        data["voice"][name] = ints(v)
        continue
    loud = level(smooth(band(s, f, 60, 5000), 3), .03)
    e = {"loud": ints(loud)}
    if name == "gitara":
        n = notes(s, f, 80, 1100, 1.6, .16)
        sung = band(s, f, 2000, 7000)
        sung = level(smooth(sung, 3), .10)
        e["mouth"] = ints(sung ** .7)
        print("sung %.0f%% of the time" % (100 * (sung > .1).mean()))
    elif name == "akordeon":
        n = notes(s, f, 200, 4000, .9, .12)
        e["draw"] = ints(swing(loud, n, 2.6, .10, .95))
    elif name == "skrzypce":
        n = notes(s, f, 200, 6000, .7, .14)
        e["draw"] = ints(swing(loud, n, .95, .08, .92))
    else:
        n = notes(s, f, 200, 4000, 2.0, .16)
    e["notes"] = [round(k / FPS, 2) for k in n]
    data["muzyka"][name] = e
    print("%-9s %5.1f s  %3d notes  first %s" % (name, len(loud) / FPS, len(n), e["notes"][:8]))
OUT.write_text(json.dumps(data, separators=(",", ":")) + "\n", encoding="utf8")
print(OUT.name, OUT.stat().st_size, "B,", len(data["voice"]), "lines")
