"""Download Pan Awokado's lines, and Młody's line about him, from saved ElevenLabs run-status JSON files into the
game and write awokado/voice.json.
    python sound_design/fetch_awokado.py <status.json> [...]
The texts are read where the game reads them: TALK in awokado.gd (day), fog.json, lines.json (night) and
mlody/dialogue.json. A line that is not in the given files keeps the take and the entry it already has."""
import json, re, sys, urllib.request
from pathlib import Path

CHARS = Path(__file__).resolve().parents[1] / "godot/characters"
OUT = CHARS / "awokado"


def load(path):
    return json.loads(path.read_text(encoding="utf8"))


lines = {}      # file under characters/ -> (who, text)
day = re.findall(r'"text": "([^"]+)",\s+"choices": \[.*?\],\s+"voice": \["voice/(\w+)\.mp3"\]',
                 (OUT / "awokado.gd").read_text(encoding="utf8"), re.S)
for text, key in day:
    lines["awokado/voice/%s.mp3" % key] = ("Pan Awokado", text)
for node in load(OUT / "fog.json")["nodes"].values():
    lines["awokado/" + node["voice"][0]] = ("Pan Awokado", node["text"])
for key, text in load(OUT / "lines.json").items():
    lines["awokado/voice/%s.mp3" % key] = ("Pan Awokado", text)
node = load(CHARS / "mlody/dialogue.json")["nodes"]["awokado"]
lines["mlody/" + node["voice"][0]] = ("Młody", node["text"])
assert len(lines) == 24, len(lines)

found = {}
for f in sys.argv[1:]:
    text = Path(f).read_text(encoding="utf8")
    for m in json.loads(text[text.index("{"):])["media"]:
        found[m["prompt"].split("] ", 1)[-1]] = m
(OUT / "voice").mkdir(exist_ok=True)
old = {e["file"]: e for e in load(OUT / "voice.json")["lines"]} if (OUT / "voice.json").exists() else {}
entries = []
for file, (who, text) in lines.items():
    m = found.get(text.replace("»", "„").replace("«", "”"))
    if m is None:
        assert file in old and old[file]["text"] == text and (CHARS / file).exists(), (file, text)
        entries.append(old[file])
        continue
    data = urllib.request.urlopen(m["url"]).read()
    (CHARS / file).write_bytes(data)
    entries.append({"file": file, "who": who, "text": text, "direction": m["prompt"].split("] ")[0] + "]",
                    "generation_id": m["generation_id"], "seconds": m["duration_secs"]})
    print("%-32s %7d B  %5.2f s  %2d words" % (file, len(data), m["duration_secs"], len(text.split())))
(OUT / "voice.json").write_text(json.dumps({
    "character": "Pan Awokado", "provider": "ElevenLabs", "voice_id": "0Wf1qAPYadufJQRrU48G", "voice_name": "Thomas Martin (pl, young)",
    "model_id": "eleven_v4", "mlody": "the line with who = Młody uses his own voice, see characters/mlody/voice.json",
    "takes": "one per line", "flow_id": "34Wl3H564b6c7UPxsZ65", "lines": entries},
    ensure_ascii=False, indent=1) + "\n", encoding="utf8")
