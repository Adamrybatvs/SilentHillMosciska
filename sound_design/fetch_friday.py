"""Download the takes of Friday's errands (godot/story/friday.json) and of the gallery visitors' remarks on the KSU cover
("Bonus" in godot/gallery/comments.json) from saved ElevenLabs run-status JSON files into the game. The takes, one per
line, are listed in godot/story/friday_voices.json and godot/gallery/bonus_voices.json.
    python sound_design/fetch_friday.py <status.json> [...]
A take is matched to its line by the voice and the text after the [direction]. If the model speaks part of the direction
or waits before the first word, the MP3 frames before that word are cut (ElevenLabs' word timestamps: 0.12 s before the
word, but not before the end of the direction).
Untouched copies stay in out/friday_raw. A line that is not in the given files keeps the take and the entry it has."""
import json, sys, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "out/friday_raw"
VOICES = {
    "Halinka": "lqJpYZ185uAhVny7fXot", "Marysia": "n2a9VtkZLl8j1FSXHsL7", "Mlody": "D8ErlhVOf4GjkEycIO7I",
    "Krzychu": "emx2zGfwHEge0NfDgmgA", "Stasiu": "GYIFzZqrrlcE48raxPZg", "Ewonka": "6qkrzTbAj75WW5U8X5mB",
    "Marian": "a0dqNixIRHh8WNiryxzp", "Walker": "4sTkAZ73VySRfc1SEE97", "Ty": "fLZhk4WU3IP6iEe0HEPQ",
}
# Here the timestamps come a little late and would clip the first sound: cut in the silence before it, by the level of the take.
CUTS = {"Ty_zad_dwa": 1.24, "Ty_zad_cztery": 1.36, "Ty_zad_pismo": .72, "Krzychu_zad_clo": 1.9, "Stasiu_zad_smycz": .46,
        "Stasiu_Bonus_1": .2}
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
        rate = RATES[(h[2] >> 2) & 3]
        size = 144 * BITRATES[h[2] >> 4] * 1000 // rate + ((h[2] >> 1) & 1)
        yield i, size, 1152 / rate
        i += size


def cut_start(data, seconds):
    clock, out = 0.0, bytearray()
    for pos, size, length in frames(data):
        if clock >= seconds:
            out += data[pos:pos + size]
        clock += length
    return bytes(out)


found = {}
for f in sys.argv[1:]:
    text = Path(f).read_text(encoding="utf8")
    for m in json.loads(text[text.index("{"):]).get("media", []):
        found[m["voice"]["voice_id"], m["prompt"].split("] ", 1)[-1]] = m

RAW.mkdir(parents=True, exist_ok=True)


def save(lines, listing, scene):
    """lines: (who, text, target below godot/). Saves the takes found and rewrites the listing."""
    old = {e["file"]: e for e in json.loads(listing.read_text(encoding="utf8"))["lines"]} if listing.exists() else {}
    entries, missing = [], []
    for who, line, target in lines:
        file = target.relative_to(ROOT / "godot").as_posix()
        m = found.get((VOICES[who], line))
        if m is None:
            if file in old and old[file]["text"] == line and target.exists():
                entries.append(old[file])
            else:
                missing.append(file)
            continue
        direction = m["prompt"].split("] ", 1)[0] + "]"
        count = len(direction.split())                     # words of the direction come first in the list
        start = m["words"][count]["start"]
        data = urllib.request.urlopen(m["url"], timeout=30).read()
        take = f"{who}_{target.stem}"
        (RAW / (take + ".mp3")).write_bytes(data)
        cut = round(max(start - .12, m["words"][count - 1]["end"]), 3) if start > .35 else 0
        cut = CUTS.get(take, cut)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(cut_start(data, cut) if cut else data)
        entries.append({"file": file, "who": who, "text": line, "direction": direction,
                        "generation_id": m["generation_id"], "seconds": round(m["duration_secs"] - cut, 2), "cut_start": cut})
        print(f"{file:44} {m['duration_secs']:5.2f} s  first word '{m['words'][count]['text']}' at {start:.2f} s" + (f"  CUT {cut:.2f} s" if cut else ""))
    used = {e["who"] for e in entries}
    listing.write_text(json.dumps({
        "scene": scene, "provider": "ElevenLabs", "model_id": "eleven_v4", "takes": "one per line", "flow_id": "Vyvm393gvBwufNw5fn28",
        "voices": {k: v for k, v in VOICES.items() if k in used}, "lines": entries}, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
    print(listing.name, len(entries), "lines,", len(missing), "missing:", *missing)


friday = []
for speaker, talk in json.loads((ROOT / "godot/story/friday.json").read_text(encoding="utf8")).items():
    for node in talk["nodes"].values():
        for name in node["voice"]:
            if Path(name).name.startswith("zad_"):
                who = node.get("speaker", speaker) if node.get("speaker", speaker) in VOICES else speaker
                friday.append((who, node["text"], (ROOT / "godot" / talk["folder"].removeprefix("res://") / name).resolve()))
save(friday, ROOT / "godot/story/friday_voices.json", "Friday's errands, texts in friday.json")

comments = json.loads((ROOT / "godot/gallery/comments.json").read_text(encoding="utf8"))
save([(who, works["Bonus"], ROOT / f"godot/gallery/voice/{who.lower()}/Bonus_1.mp3") for who, works in comments.items()],
     ROOT / "godot/gallery/bonus_voices.json", "Visitors about the KSU album cover, texts in comments.json")
