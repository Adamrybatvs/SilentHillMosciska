"""Download the takes of the window scenes (Marian and Jacek) from saved ElevenLabs run-status JSON files
into the game and write godot/characters/marian/voice.json.
    python sound_design/fetch_marian.py <status.json> [...]
LINES is the single list of keys, speakers and texts; marian.gd reads the texts from voice.json."""
import json, sys, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "godot/characters/marian"
M, J = "marian", "jacek"
LINES = [
    ("call_1", M, "Jacek! Jaaacek! No chodź no tu pod okno, pogadamy trochę!"),
    ("call_2", M, "Helikopter! Ląduj no pod oknem, bo mi się nudzi!"),
    ("call_3", M, "Jacuś! Rzuć ten płot na chwilę i chodź na pogaduchy!"),
    ("call_fog", M, "Jacek! Jesteś tam w tej mgle? Chodź bliżej, bo cię nie widzę!"),
    ("nobody", M, "E, nie ma go. Pewnie znowu gdzieś lata."),
    ("player", M, "Dzień dobry, dzień dobry! Ja tu Jacka wołam. Jak go pan spotka, to niech podejdzie pod okno."),
    ("j_ide_1", J, "Idę, Marian, idę, kurwa! Już ląduję!"),
    ("j_ide_2", J, "O, Marian! Czekaj, zaraz podejdę!"),
    ("a_m1", M, "Słuchaj, Jacek... ty wiesz, gdzie ludzie masło w lodówce trzymają?"),
    ("a_j1", J, "No w drzwiczkach, Marian. Wszyscy trzymają w drzwiczkach."),
    ("a_m2", M, "W drzwiczkach! A ja pół godziny na środkową półkę patrzę."),
    ("a_j2", J, "To ty, kurwa, lepiej pani Ewonki zapytaj."),
    ("a_m3", M, "Pytałem. Dlatego teraz stoję w oknie."),
    ("b_m1", M, "Luna znowu kiełbasę ze stołu ściągnęła. A na mnie jest, że to ja ją karmię."),
    ("b_j1", J, "A karmisz?"),
    ("b_m2", M, "No... kawałek dałem. Taki malutki."),
    ("b_j2", J, "Marian, ten pies jest już szerszy niż moja furtka!"),
    ("b_m3", M, "Ciszej, ciszej, bo Ewonka usłyszy!"),
    ("c_m1", M, "Zaśpiewałbyś coś, Jacek. O tej wierzbie, co zawsze."),
    ("c_j1", J, "Teraz? Pod oknem? Jak, kurwa, Romeo jakiś?"),
    ("c_m2", M, "No a co? Tylko cicho, bo Ewonka serial ogląda."),
    ("c_j2", J, "To może lepiej wieczorem, jak pies nie będzie wył."),
    ("c_m3", M, "Słusznie. Luna i tak się zawsze dołącza."),
    ("end_1", M, "Dobra, lecę, bo mnie woła. Potem jeszcze pogadamy!"),
    ("end_2", M, "No to cześć, Jacek! Zamykam, bo ciągnie po nogach."),
    ("j_nara", J, "No trzymaj się, Marian. Wracam pod płot."),
]
found = {}
for f in sys.argv[1:]:
    text = Path(f).read_text(encoding="utf8")
    for m in json.loads(text[text.index("{"):])["media"]:
        found[m["prompt"].split("] ", 1)[1]] = m
(OUT / "voice").mkdir(parents=True, exist_ok=True)
entries = []
for key, who, text in LINES:
    m = found[text]
    start = next(w["start"] for w in m["words"] if w["text"] == text.split()[0])
    data = urllib.request.urlopen(m["url"]).read()
    (OUT / "voice" / (key + ".mp3")).write_bytes(data)
    entries.append({"name": key, "who": who, "text": text, "direction": m["prompt"].split("] ")[0] + "]",
                    "generation_id": m["generation_id"], "seconds": m["duration_secs"]})
    print(f"{key:9} {len(data):7} B  {m['duration_secs']:.2f} s  first word at {start:.2f} s")
(OUT / "voice.json").write_text(json.dumps({
    "character": "Marian", "provider": "ElevenLabs", "voice_id": "a0dqNixIRHh8WNiryxzp", "voice_name": "Cezary (pl, older man)",
    "model_id": "eleven_v4", "jacek": "lines with who = jacek use Jacek's own voice, see characters/jacek/voice.json",
    "takes": "one per line, voice/<name>.mp3", "flow_id": "6Drb3oV4TuVAW0hF2ZUP", "lines": entries},
    ensure_ascii=False, indent=1) + "\n", encoding="utf8")
