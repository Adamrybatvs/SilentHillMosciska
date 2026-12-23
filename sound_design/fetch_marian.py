"""Download the takes of Marian's scenes (with Jacek, at the window and at the fence) and the sounds of his dog
Granda from saved ElevenLabs run-status JSON files into the game; write marian/voice.json and granda/sounds.json.
    python sound_design/fetch_marian.py <status.json> [...]
LINES is the single list of keys, speakers and texts; the scripts read the texts from voice.json. A line that is
not in the given files keeps the take and the entry it already has."""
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
    # the walk to Jacek's fence, with the rake and with Granda
    ("w_noga", M, "Granda, noga! No, dobra sunia."),
    ("w_cicho", M, "Granda, cicho! To tylko Jacek."),
    ("w_kuleje", M, "Noga dzisiaj nie ta... ale pomalutku się dojdzie."),
    ("w_player", M, "Dzień dobry! Proszę się nie bać, Granda nie gryzie. Tylko tak gada."),
    ("w_hej_1", M, "Cześć, Jacek! Sam przyszedłem, bo przez okno to się tak nie pogada."),
    ("w_hej_2", M, "No, jestem, Jacuś! Z Grandą żeśmy przyszli na pogaduchy."),
    ("j_hej", J, "O, kurwa, Marian! I Granda przyszła! No chodźcie, chodźcie."),
    ("d_j1", J, "A ty z grabkami do mnie? Będziesz mi tu, kurwa, grabił?"),
    ("d_m1", M, "A gdzie tam. To zamiast laski. Laskę mi Granda pogryzła."),
    ("d_j2", J, "I co, lepiej się chodzi?"),
    ("d_m2", M, "Pewnie. A jak się zmęczę, to przynajmniej liście zgrabię."),
    ("d_j3", J, "Marian, ty to masz, kurwa, łeb!"),
    ("e_m1", M, "Granda dzisiaj od rana szczeka. Na listonosza, na kota, na chmury."),
    ("e_j1", J, "Na chmury? To ona, kurwa, pogodynka jest!"),
    ("e_m2", M, "A wiesz, że wczoraj naszczekała i od razu padało?"),
    ("e_j2", J, "To niech na słońce naszczeka, bo mi pranie nie schnie."),
    ("e_m3", M, "Słyszałaś, Granda? Masz robotę."),
    ("f_m1", M, "Ewonka mówi: idź, przewietrz psa. A ja myślę, że to pies mnie wietrzy."),
    ("f_j1", J, "No bo ona idzie pierwsza, a ty za nią. Widziałem, kurwa, z daleka."),
    ("f_m2", M, "Ona wie, gdzie iść. Zawsze do ciebie."),
    ("f_j2", J, "Bo jej raz kiełbasy dałem."),
    ("f_m3", M, "Raz? Ona to liczy inaczej."),
    ("w_end_1", M, "Dobra, Jacek, idziemy pomalutku. Granda, do domu!"),
    ("w_end_2", M, "No, to pogadane. Trzymaj się, Jacuś, bo mi noga zaraz zdrętwieje."),
    ("j_pa", J, "No to nara, Marian! Pa, Granda, piękna jesteś!"),
]
DOG = [   # key, start of the prompt
    ("bark_1", "Single friendly bark"), ("bark_2", "Two quick alert barks"), ("bark_3", "Three excited happy barks"),
    ("woof", "Low soft woof"), ("pant", "Medium-large dog panting"),
]
found = {}
for f in sys.argv[1:]:
    text = Path(f).read_text(encoding="utf8")
    for m in json.loads(text[text.index("{"):])["media"]:
        found[m["prompt"].split("] ", 1)[-1]] = m
(OUT / "voice").mkdir(parents=True, exist_ok=True)
old = {e["name"]: e for e in json.loads((OUT / "voice.json").read_text(encoding="utf8"))["lines"]} if (OUT / "voice.json").exists() else {}
entries = []
for key, who, text in LINES:
    if text not in found:
        assert old[key]["text"] == text and (OUT / "voice" / (key + ".mp3")).exists(), key
        entries.append(old[key])
        continue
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

sounds = []
for key, prompt in DOG:
    m = next((m for t, m in found.items() if t.startswith(prompt)), None)
    if m is None:
        continue
    data = urllib.request.urlopen(m["url"]).read()
    (ROOT / "godot/characters/granda" / (key + ".mp3")).write_bytes(data)
    sounds.append({"name": key, "prompt": m["prompt"], "generation_id": m["generation_id"], "seconds": m["duration_secs"]})
    print(f"{key:9} {len(data):7} B  {m['duration_secs']:.2f} s")
if sounds:
    (ROOT / "godot/characters/granda/sounds.json").write_text(json.dumps({
        "character": "Granda", "provider": "ElevenLabs", "model_id": "eleven_text_to_sound_v3",
        "flow_id": "6Drb3oV4TuVAW0hF2ZUP", "sounds": sounds}, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
