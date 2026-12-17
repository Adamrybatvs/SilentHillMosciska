"""Copy Marysia's ElevenLabs takes (out/marysia_raw) into the game, cutting MP3 frames that start
before the first spoken word (start times from ElevenLabs' word timestamps, minus 0.12 s)."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
START = {"majonez_1": 2.017, "majonez_2": 2.097, "majonez_3": .251, "majonez_4": .251,
         "oi_1": .388, "oi_2": .175, "mam_1": .24, "mam_2": .24}
BITRATES = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320]
RATES = [44100, 48000, 32000]


def frames(data):
    i = 0
    if data[:3] == b"ID3":
        i = 10 + ((data[6] & 127) << 21 | (data[7] & 127) << 14 | (data[8] & 127) << 7 | (data[9] & 127))
    while i + 4 <= len(data):
        h = data[i:i + 4]
        if h[0] != 0xFF or h[1] & 0xE0 != 0xE0:
            i += 1
            continue
        br = BITRATES[h[2] >> 4] * 1000; sr = RATES[(h[2] >> 2) & 3]; pad = (h[2] >> 1) & 1
        size = 144 * br // sr + pad
        yield i, size, 1152 / sr
        i += size


for name, t in START.items():
    data = (ROOT / "out/marysia_raw" / (name + ".mp3")).read_bytes()
    cut = max(0.0, t - .12); clock = 0.0; out = bytearray()
    for pos, size, dur in frames(data):
        if clock >= cut:
            out += data[pos:pos + size]
        clock += dur
    (ROOT / "godot/characters/marysia" / (name + ".mp3")).write_bytes(bytes(out))
    print(name, f"{clock:.2f}s -> {clock - cut:.2f}s")
