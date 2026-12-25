"""Download the night score, its ambience, the far calls and the stork's voice from saved ElevenLabs run-status JSON
files into the game, and write godot/audio/music/night.json (prompts and generation ids).
    python sound_design/fetch_night.py <status.json> [...]
The score falls almost silent after 130 s and stays so to its end at 180 s; it is cut at 146 s, inside the silence, so that
the loop comes back to its beginning after a pause of about a quarter of a minute.
A take is matched by the start of its prompt. One that is not in the given files keeps the file and the entry it has."""
import json, sys, urllib.request
from pathlib import Path

AUDIO = Path(__file__).resolve().parents[1] / "godot/audio"
FILES = {   # file under godot/audio -> start of the prompt
    "music/night_music.mp3": "Extremely frightening dark ambient",
    "music/night_whispers.mp3": "Hoarse whispering crowd",
    "music/night_moan.mp3": "Low night wind moaning",
    "night_far/scream.mp3": "A woman's long terrified scream",
    "night_far/beast.mp3": "Huge unknown creature howling",
    "night_far/child.mp3": "Small child crying alone",
    "night_far/cackle.mp3": "Old woman laughing slowly",
    "night_far/gate.mp3": "Heavy rusty metal gate",
    "night_far/bell.mp3": "Cracked old church bell",
    "night_far/pig.mp3": "Pig squealing in terror",
    "night_far/dog.mp3": "Dog howling far away",
    "night_far/cellar.mp3": "Man begging and moaning",
    "night_far/drag.mp3": "Something heavy dragged",
    "night_far/lullaby.mp3": "Woman humming a slow broken lullaby",
    "stork_clatter.mp3": "Stork bill clattering",
    "stork_shriek.mp3": "Monstrous bird shriek",
}
CUT = {"music/night_music.mp3": 146.0}      # seconds
BITRATES = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320]


def cut_end(data, seconds):
    """The MP3 frames (MPEG 1 layer 3) of the first `seconds`."""
    i = 0
    if data[:3] == b"ID3":
        i = 10 + ((data[6] & 127) << 21 | (data[7] & 127) << 14 | (data[8] & 127) << 7 | (data[9] & 127))
    start, clock = i, 0.0
    while i + 4 <= len(data) and clock < seconds:
        h = data[i:i + 4]
        assert h[0] == 0xFF and h[1] & 0xFE == 0xFA, (i, h)
        rate = [44100, 48000, 32000][(h[2] >> 2) & 3]
        if b"Xing" in data[i:i + 64] or b"Info" in data[i:i + 64]:     # it states the old length: leave it out
            start = i + 144 * BITRATES[h[2] >> 4] * 1000 // rate + ((h[2] >> 1) & 1)
        else:
            clock += 1152 / rate
        i += 144 * BITRATES[h[2] >> 4] * 1000 // rate + ((h[2] >> 1) & 1)
    return data[start:i]


LIST = AUDIO / "music/night.json"
old = json.loads(LIST.read_text(encoding="utf8"))["tracks"] if LIST.exists() else {}
found = [m for f in sys.argv[1:] for m in json.loads(Path(f).read_text(encoding="utf8"))["media"]]
tracks = {}
for name, start in FILES.items():
    m = next((m for m in found if m["prompt"].startswith(start)), None)
    if m is None:
        if name in old:
            tracks[name] = old[name]
        else:
            print("missing:", name)
        continue
    data = urllib.request.urlopen(m["url"]).read()
    if name in CUT:
        data = cut_end(data, CUT[name])
    (AUDIO / name).parent.mkdir(parents=True, exist_ok=True)
    (AUDIO / name).write_bytes(data)
    tracks[name] = {"model": m["model_id"], "length_s": m["duration_secs"], "generation_id": m["generation_id"], "prompt": m["prompt"]}
    if name in CUT:
        tracks[name]["cut_at_s"] = CUT[name]
    print(f"{name:28} {len(data):8} B  {m['duration_secs']} s")
LIST.write_text(json.dumps({"flow": "https://elevenlabs.io/app/flows/NjiJUxoTUWaEnkGvGmml", "generated": "2026-12-24",
                            "takes": "one per file", "tracks": tracks}, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
