"""Download the takes of Wednesday to Sunday (what is said, by whom and with what direction: kwestie_dni.py) from saved
ElevenLabs run-status JSON files into the game, one take per line, and list them in godot/story/days_voices.json.
    python sound_design/fetch_dni.py <status.json> [...]
Untouched copies go to out/dni_raw. A line that is not in the given files keeps the take and the entry it has.
In many takes something stands before the line: its own first words, said twice, or an old man's smacking of lips. CUTS says
where the line itself begins. ElevenLabs' word timestamps are no use for that here: in "No stał za szybą" they are 0.6 s
late. The places come from the spectrograms, and lie in the silence at least 0.06 s before the first sound.
The tape (sr_tasma) is not an mp3 in the game; tasma.py makes it."""
import json, sys, urllib.request
from pathlib import Path
from fetch_mp3 import cut_start, louder
import kwestie_dni as k

RAW = k.ROOT / "out/dni_raw"
LISTING = k.GODOT / "story/days_voices.json"
CUTS = {
    # the first words twice
    "sr_wtorek": 1.48, "sr_zdechl": 1.13, "sr_podobny": 1.22, "sr_klatwa": 1.38, "sr_o_kurwa": 2.36, "pt_start_m": 1.38,
    "pt_dzieciak": .52, "pt_szklanka": 1.50, "so_start_k": .82, "so_ja": 1.40, "nd_drobne": 2.10, "ty": 1.24,
    # a click or a smack, then silence
    "cz_brat": .46, "cz_warunki": .30, "cz_flaszka": .34, "cz_przypomnij": .36, "pt_ide": .34, "pt_bociek": .48,
    "pt_mowie": .52, "pt_stasiu": .32, "so_stasiu": .32, "so_2359": .54, "so_start_s": .12, "so_naraz": .10, "pt_korek": .10,
    # nothing but silence
    "nd_bilet": .24,
}
# Whispered so low that nobody would hear it out of doors: raised by this many steps of 1.5 dB.
LOUDER = {"sr_o_kurwa": 5, "so_2359": 4, "so_wszystko": 4, "so_dwoch": 4, "pt_mowie": 2, "so_ja": 2, "ty": 4}


def main():
    found = {}
    for f in sys.argv[1:]:
        text = Path(f).read_text(encoding="utf8")
        for m in json.loads(text[text.index("{"):])["media"]:
            found[m["voice"]["voice_id"], m["prompt"]] = m
    old = {e["name"]: e for e in json.loads(LISTING.read_text(encoding="utf8"))["lines"]} if LISTING.exists() else {}
    RAW.mkdir(parents=True, exist_ok=True)
    entries = []
    for name, (who, *_) in k.LINES.items():
        raw = RAW / (name + ".mp3")
        target = k.target(name)
        m = found.get((k.CAST[who][0], k.prompt(name)))
        if m is None:
            if name in old and old[name]["prompt"] == k.prompt(name) and (name == "sr_tasma" or target.exists()):
                entries.append(old[name])
            else:
                print("MISSING", name)
            continue
        if not raw.exists():
            raw.write_bytes(urllib.request.urlopen(m["url"], timeout=60).read())
        cut = CUTS.get(name, 0)
        if name != "sr_tasma":
            data = raw.read_bytes()
            data = cut_start(data, cut) if cut else data
            target.write_bytes(louder(data, LOUDER[name]) if name in LOUDER else data)
        entries.append({"name": name, "file": "story/klatwa.wav" if name == "sr_tasma" else target.relative_to(k.GODOT).as_posix(),
                        "who": who, "prompt": m["prompt"], "generation_id": m["generation_id"], "seconds": m["duration_secs"],
                        "cut_start": cut, "louder_db": 1.5 * LOUDER.get(name, 0)})
    LISTING.write_text(json.dumps({
        "scene": "Wednesday to Sunday, texts in fog.json, days.json and characters/halinka/dialogue.json",
        "provider": "ElevenLabs", "model_id": "eleven_v4", "takes": "one per line", "flow_id": "Vyvm393gvBwufNw5fn28",
        "voices": {who: cast[0] for who, cast in k.CAST.items()}, "lines": entries}, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
    print(LISTING.name, len(entries), "of", len(k.LINES), "lines")


if __name__ == "__main__":
    main()
