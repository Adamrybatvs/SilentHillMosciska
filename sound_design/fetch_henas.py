"""Download Henas's lines and the four Czar PRL pieces from saved ElevenLabs run-status JSON files into the game and
write henas/voice.json and henas/muzyka.json.
    python sound_design/fetch_henas.py <status.json> [...]
The texts and the prompts come from henas_kwestie.py; the game must show the same texts. A line or a piece that is not in
the given files keeps the take and the entry it already has. A take in which the voice reads the direction aloud is
refused: the words in brackets then take many seconds, otherwise about one at most."""
import json, sys, urllib.request
from pathlib import Path
from henas_kwestie import PROMPTS, SUBTITLES

OUT = Path(__file__).resolve().parents[1] / "godot/characters/henas"
MUSIC = {"C8d0WrnybSA0kgQ3tbIb": "akordeon", "mrDavA5f4EjTtQkploeH": "skrzypce",
         "ujTfYFR1Lzvq36bYkArv": "trabka", "zqxjq4CrqFWM0oou8DKZ": "gitara"}


def load(path):
    return json.loads(path.read_text(encoding="utf8"))


lines = {n["voice"][0]: n["text"] for n in load(OUT / "dialogue.json")["nodes"].values()}
lines.update({"voice/%s.mp3" % k: t for k, t in load(OUT / "lines.json").items()})
assert lines == SUBTITLES, "run henas_kwestie.py first"

speech, music = {}, {}
for f in sys.argv[1:]:
    text = Path(f).read_text(encoding="utf8")
    for m in json.loads(text[text.index("{"):])["media"]:
        if m["generation_id"] in MUSIC:
            music[MUSIC[m["generation_id"]]] = m
        else:
            speech[m["prompt"]] = m
            spoken = max((w["end"] for w in m["words"] if w["text"].endswith("]")), default=0.0)
            assert spoken < 2.0, "the direction is read aloud for %.1f s: %s" % (spoken, m["prompt"])


def grab(m, path):
    data = urllib.request.urlopen(m["url"]).read()
    path.parent.mkdir(exist_ok=True)
    path.write_bytes(data)
    return len(data)


def entries(path):
    return {e["file"]: e for e in load(path)["lines"]} if path.exists() else {}


old, out = entries(OUT / "voice.json"), []
for file, text in lines.items():
    m = speech.get(PROMPTS[file])
    if m is None:
        assert file in old and old[file].get("spoken") == PROMPTS[file] and (OUT / file).exists(), (file, text)
        out.append(old[file])
        continue
    size, words = grab(m, OUT / file), len(text.split())
    out.append({"file": file, "text": text, "spoken": m["prompt"],
                "generation_id": m["generation_id"], "seconds": m["duration_secs"]})
    print("%-22s %7d B  %5.2f s  %2d words  %.2f s/word" % (file, size, m["duration_secs"], words, m["duration_secs"] / words))
(OUT / "voice.json").write_text(json.dumps({
    "character": "Henas", "provider": "ElevenLabs", "voice_id": "xsSg7GkDPDhaGZpbKOLn",
    "voice_name": "Tomasz Z The Fairyland Storyteller (pl)", "model_id": "eleven_v4", "takes": "one per line",
    "flow_id": "VMZIXuUW9UtLaiynbYKu", "lines": out}, ensure_ascii=False, indent=1) + "\n", encoding="utf8")

old, out = entries(OUT / "muzyka.json"), []
for name in MUSIC.values():
    file = "muzyka/%s.mp3" % name
    m = music.get(name)
    if m is None:
        out.append(old[file])
        continue
    size = grab(m, OUT / file)
    out.append({"file": file, "prompt": m["prompt"], "generation_id": m["generation_id"], "seconds": m["duration_secs"]})
    print("%-22s %7d B  %5.2f s" % (file, size, m["duration_secs"]))
(OUT / "muzyka.json").write_text(json.dumps({
    "band": "Czar PRL", "provider": "ElevenLabs", "model_id": "eleven_music_v2_5", "takes": "one per piece",
    "flow_id": "VMZIXuUW9UtLaiynbYKu", "lines": out}, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
