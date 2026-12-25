"""What is recorded for Wednesday to Sunday: who says it, with what mood, and where the take goes. The texts stay in
godot/story/fog.json, godot/story/days.json and godot/characters/halinka/dialogue.json; SPOKEN holds the few lines that are
said otherwise than they are written. One take per line, ElevenLabs eleven_v4, voices and directions as in the voice.json
of each character.
    python sound_design/kwestie_dni.py            how many lines and signs, by voice and by day
    python sound_design/kwestie_dni.py --review   writes out/kwestie_krok4.md, all the lines to read and approve
    python sound_design/kwestie_dni.py --print    the prompts for ElevenLabs, as JSON"""
import json, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GODOT = ROOT / "godot"
# who: (voice, direction, folder below godot/, name for the reader)
CAST = {
    "Krzychu": ("emx2zGfwHEge0NfDgmgA", "[drunk, slurring, hoarse rural voice, %s]", "characters/krzychu", "Krzychu"),
    "Stasiu": ("GYIFzZqrrlcE48raxPZg", "[tipsy, hoarse old village man, %s]", "characters/stasiu/voice", "Stasiu"),
    "Walker": ("4sTkAZ73VySRfc1SEE97", "[hoarse, gravelly rural drinker's voice, %s]", "characters/jacek", "Jacek"),
    "Mlody": ("D8ErlhVOf4GjkEycIO7I", "[energetic, confident young Polish village gym bro, %s]", "characters/mlody/voice", "Młody"),
    "Halinka": ("lqJpYZ185uAhVny7fXot", "[%s, village shop assistant]", "characters/halinka/voice", "Halinka"),
    "Ty": ("fLZhk4WU3IP6iEe0HEPQ", "[natural everyday Polish guy in his late 20s, %s]", "characters/player/voice", "Ty"),
    "Mikus": ("SAz9YHcvj6GT2YYXdXww", "[creepy eight-year-old boy, hoarse quiet whisper, %s]", "characters/mikus", "Mikuś"),
    "Kierowca": ("relIjtcZUm59LCnmL7vw", "[tired middle-aged Polish bus driver, %s]", "story", "Kierowca"),
}
DAYS = {"sr": "Środa", "cz": "Czwartek", "pt": "Piątek", "so": "Sobota", "nd": "Niedziela"}

# file name: (who, mood, where the text is)
F, D = "story/fog.json", "story/days.json"
LINES = {
    "sr_brzeczy": ("Ty", "groggy, puzzled, quiet", F, "Ty", "brzeczy"),
    "sr_tasma": ("Krzychu", "furious, shouting a solemn curse into the night, breaking off", F, "Krzychu", "nodes", "tasma", "text"),
    "sr_chiny": ("Ty", "dismissive, annoyed, uneasy underneath", F, "Ty", "chiny"),
    "sr_petla": ("Ty", "quoting slowly, then realizing, dread", F, "Ty", "petla"),
    "sr_start": ("Krzychu", "hungover, grumpy", F, "Krzychu", "nodes", "start", "text"),
    "sr_wyjsc": ("Krzychu", "lecturing, amused", F, "Krzychu", "nodes", "wyjsc", "text"),
    "sr_wtorek": ("Krzychu", "innocent, offended", F, "Krzychu", "nodes", "wtorek", "text"),
    "sr_nagranie": ("Krzychu", "outraged, pompous", F, "Krzychu", "nodes", "nagranie", "text"),
    "sr_zdechl": ("Krzychu", "smug, relieved", F, "Krzychu", "nodes", "zdechl", "text"),
    "sr_czeka": ("Krzychu", "smug, shrugging", F, "Krzychu", "nodes", "czeka", "text"),
    "sr_idziesz": ("Krzychu", "warm, solemn, blessing", F, "Krzychu", "nodes", "idziesz", "text"),
    "sr_ladowanie": ("Ty", "bored, impatient", F, "Ty", "ladowanie"),
    "sr_bez_znicza": ("Ty", "reading out flatly, then resigned", F, "Ty", "bez_znicza"),
    "sr_naladowany": ("Ty", "determined, sarcastic", F, "Ty", "naladowany"),
    "sr_wrociles": ("Krzychu", "suspicious, hungover", F, "Krzychu", "nodes", "wrociles", "text"),
    "sr_podobny": ("Krzychu", "evasive, then flattered", F, "Krzychu", "nodes", "podobny", "text"),
    "sr_klatwa": ("Krzychu", "scoffing, quoting loudly, then faltering", F, "Krzychu", "nodes", "klatwa", "text"),
    "sr_o_kurwa": ("Krzychu", "quiet, horrified", F, "Krzychu", "nodes", "o_kurwa", "text"),

    "cz_start": ("Stasiu", "hushed, conspiratorial, impressed", D, "Czwartek", "Stasiu", "nodes", "start", "text"),
    "cz_noc": ("Stasiu", "matter-of-fact, curious", D, "Czwartek", "Stasiu", "nodes", "noc", "text"),
    "cz_brat": ("Stasiu", "confiding, ashamed, then dry", D, "Czwartek", "Stasiu", "nodes", "brat", "text"),
    "cz_warunki": ("Stasiu", "grave, counting them off", D, "Czwartek", "Stasiu", "nodes", "warunki", "text"),
    "cz_winny": ("Stasiu", "indignant, then sheepish, then fatherly", D, "Czwartek", "Stasiu", "nodes", "winny", "text"),
    "cz_flaszka": ("Stasiu", "practical, warning", D, "Czwartek", "Stasiu", "nodes", "flaszka", "text"),
    "cz_przypomnij": ("Stasiu", "impatient, washing his hands of it", D, "Czwartek", "Stasiu", "nodes", "przypomnij", "text"),
    "kup_mgla": ("Halinka", "flat, reproachful, bored", "characters/halinka/dialogue.json", "nodes", "kup_mgla", "text"),
    "cz_suszy": ("Krzychu", "shaky, suffering, irritated", D, "Czwartek", "Krzychu", "nodes", "suszy", "text"),
    "cz_po_trzezwemu": ("Krzychu", "miserable, warning", D, "Czwartek", "Krzychu", "nodes", "po_trzezwemu", "text"),
    "cz_flaszka_k": ("Krzychu", "tense, tempted, trembling", D, "Czwartek", "Krzychu", "nodes", "flaszka", "text"),
    "cz_swiety": ("Krzychu", "desperate, proud, shouting", D, "Czwartek", "Krzychu", "nodes", "swiety", "text"),
    "cz_klatwa": ("Krzychu", "furious, roaring a curse", D, "Czwartek", "Krzychu", "nodes", "klatwa", "text"),
    "cz_cofam": ("Krzychu", "panicking, calling up to the sky, then small", D, "Czwartek", "po", 0, 1),
    "cz_robactwo": ("Ty", "slow, resigned dread", D, "Czwartek", "po", 1, 1),

    "pt_start_s": ("Stasiu", "businesslike, conspiratorial", D, "Piątek", "Stasiu", "nodes", "start", "text"),
    "pt_krzychu_s": ("Stasiu", "knowing, then uneasy", D, "Piątek", "Stasiu", "nodes", "krzychu", "text"),
    "pt_ide": ("Stasiu", "grumbling", D, "Piątek", "Stasiu", "nodes", "ide", "text"),
    "pt_start_j": ("Walker", "loud, jovial, then sour", D, "Piątek", "Walker", "nodes", "start", "text"),
    "pt_ekipa": ("Walker", "shrugging, then amused, sly", D, "Piątek", "Walker", "nodes", "ekipa", "text"),
    "pt_czekam": ("Walker", "proud, deadpan", D, "Piątek", "Walker", "nodes", "czekam", "text"),
    "pt_start_m": ("Mlody", "firm, deadly serious about muscles", D, "Piątek", "Mlody", "nodes", "start", "text"),
    "pt_siedziec": ("Mlody", "lecturing, serious", D, "Piątek", "Mlody", "nodes", "siedziec", "text"),
    "pt_prosi": ("Mlody", "flat, unimpressed", D, "Piątek", "Mlody", "nodes", "prosi", "text"),
    "pt_reka": ("Mlody", "exploding with outrage, shouting", D, "Piątek", "Mlody", "nodes", "reka", "text"),
    "pt_lece": ("Mlody", "out of breath, solemn at the end", D, "Piątek", "Mlody", "nodes", "lece", "text"),
    "pt_obrazony": ("Krzychu", "traumatized, sulking", D, "Piątek", "Krzychu", "nodes", "obrazony", "text"),
    "pt_flaszka_gdzie": ("Walker", "content, then impatient", D, "Piątek", "Stół", "nodes", "start", "text"),
    "pt_korek": ("Krzychu", "bursting in, shouting, then pleading", D, "Piątek", "Stół", "nodes", "korek", "text"),
    "pt_jacek": ("Walker", "accusing, shouting", D, "Piątek", "Stół", "nodes", "jacek", "text"),
    "pt_mlody": ("Mlody", "outraged, passing the blame", D, "Piątek", "Stół", "nodes", "mlody", "text"),
    "pt_stasiu": ("Stasiu", "outraged, shouting", D, "Piątek", "Stół", "nodes", "stasiu", "text"),
    "pt_krzychu": ("Krzychu", "scandalized, theatrical", D, "Piątek", "Stół", "nodes", "krzychu", "text"),
    "pt_dzieciak": ("Mlody", "remembering, creeped out", D, "Piątek", "Stół", "nodes", "dzieciak", "text"),
    "pt_bociek": ("Stasiu", "mocking his brother, cackling, shouting", D, "Piątek", "Stół", "nodes", "bociek", "text"),
    "pt_bocian": ("Krzychu", "deeply insulted, roaring a curse", D, "Piątek", "Stół", "nodes", "bocian", "text"),
    "pt_mowie": ("Stasiu", "small, defensive", D, "Piątek", "po", 0, 1),
    "pt_bociany": ("Ty", "bitter, sarcastic", D, "Piątek", "po", 1, 1),
    "ty": ("Mikus", "eerie, deadpan, accusing", D, "Piątek", "ty"),
    "pt_szklanka": ("Ty", "stunned, slowly realizing", D, "Piątek", "szklanka"),

    "so_start_s": ("Stasiu", "tired, dry", D, "Sobota", "Stasiu", "nodes", "start", "text"),
    "so_start_k": ("Krzychu", "stern like a judge, nervous", D, "Sobota", "Krzychu", "nodes", "start", "text"),
    "so_jacek": ("Krzychu", "dismissive, stern", D, "Sobota", "Krzychu", "nodes", "jacek", "text"),
    "so_stasiu": ("Stasiu", "outraged, proud", D, "Sobota", "Krzychu", "nodes", "stasiu", "text"),
    "so_mlody": ("Krzychu", "dismissive, stern", D, "Sobota", "Krzychu", "nodes", "mlody", "text"),
    "so_ja": ("Krzychu", "quiet, astonished", D, "Sobota", "Krzychu", "nodes", "ja", "text"),
    "so_cisza": ("Krzychu", "moved to tears, voice breaking", D, "Sobota", "Krzychu", "nodes", "cisza", "text"),
    "so_stol": ("Stasiu", "interrupting, urgent, solemn", D, "Sobota", "Krzychu", "nodes", "stol", "text"),
    "so_wybacza": ("Krzychu", "ecstatic, sentimental, shouting a blessing", D, "Sobota", "Krzychu", "nodes", "wybacza", "text"),
    "so_wszystko": ("Stasiu", "quiet, horrified", D, "Sobota", "po", 0, 1),
    "so_naraz": ("Ty", "counting, bitterly sarcastic", D, "Sobota", "po", 1, 1),
    "so_polewaj": ("Krzychu", "solemn, commanding", D, "Sobota", "przy stole", 0, 2),
    "so_dach": ("Walker", "nervous, trying to sound casual", D, "Sobota", "przy stole", 1, 2),
    "so_barki": ("Mlody", "pumped up, shouting", D, "Sobota", "przy stole", 2, 2),
    "so_dwoch": ("Stasiu", "hushed, encouraging", D, "Sobota", "przy stole", 3, 2),
    "so_cicho": ("Krzychu", "very drunk, straining, urgent", D, "Sobota", "przy stole", 4, 2),
    "so_leziesz": ("Krzychu", "shouting after somebody, offended", D, "Sobota", "odszedl"),
    "so_2359": ("Stasiu", "hushed, solemn like in church", D, "Sobota", "Północ", "nodes", "start", "text"),
    "so_odwolanie": ("Krzychu", "roaring triumphantly at the sky, solemn, very drunk", D, "Sobota", "Północ", "nodes", "odwolanie", "text"),

    "nd_stasiu": ("Stasiu", "warm, proud, then dry", D, "Niedziela", "Stasiu", "nodes", "start", "text"),
    "nd_jacek": ("Walker", "triumphant, jovial", D, "Niedziela", "Walker", "nodes", "start", "text"),
    "nd_mlody": ("Mlody", "warm goodbye, giving advice", D, "Niedziela", "Mlody", "nodes", "start", "text"),
    "nd_krzychu": ("Krzychu", "gruff, holding back tears", D, "Niedziela", "Krzychu", "nodes", "start", "text"),
    "nd_piechota": ("Ty", "amused, tired", D, "Niedziela", "na piechote"),
    "nd_bilet": ("Kierowca", "bored, flat", D, "Niedziela", "odjazd", "bilet"),
    "nd_drobne": ("Ty", "relieved, handing over coins", D, "Niedziela", "odjazd", "drobne"),
    "nd_kierowca": ("Kierowca", "mildly surprised, then shrugging", D, "Niedziela", "odjazd", "kierowca"),
}
# The tape is one take for the phone (story/phone.gd) and for the talk with Krzychu, which joins it at „świata”.
SPOKEN = {
    "sr_tasma": "Ostatnia była! Ostatnia, kurwa! Żebyście, kurwa, świata nie widzieli! Żeby wam pająk w nocy w mordę zajrzał! "
                "I nikt stąd nie wyjedzie, nawet do Chin! Dopóki ten, co rozlał…",
    "sr_ladowanie": "Ładuje się jak Marian do roboty.",
}
_files = {}


def written(name):
    file, *path = LINES[name][2:]
    text = _files.setdefault(file, json.loads((GODOT / file).read_text(encoding="utf8")))
    for step in path:
        text = text[step]
    return text


def spoken(name):
    """Without the quotation marks round names and the driver's name before his words; Grabówno as in henas_kwestie.py."""
    return SPOKEN.get(name, written(name).removeprefix("Kierowca: ")).replace("„", "").replace("”", "").replace("\n", " ").replace("Grabówn", "Grabuwn")


def prompt(name):
    who, mood = LINES[name][:2]
    return CAST[who][1] % mood + " " + spoken(name)


def target(name):
    return GODOT / CAST[LINES[name][0]][2] / (name + ".mp3")


def day(name):
    return DAYS.get(name[:3].rstrip("_"), "Czwartek" if name == "kup_mgla" else "Piątek")


if __name__ == "__main__":
    if "--print" in sys.argv:
        print(json.dumps([{"name": n, "voice_id": CAST[LINES[n][0]][0], "prompt": prompt(n)} for n in LINES], ensure_ascii=False, indent=1))
    elif "--review" in sys.argv:
        out = ["# Kwestie do nagrania (krok 4)", "", "Szkice do zatwierdzenia. Każda będzie nagrana raz.", ""]
        last = ""
        for n in LINES:
            if day(n) != last:
                last = day(n)
                out += ["## " + last, "", "| Plik | Kto | Co mówi |", "|---|---|---|"]
            out.append("| `%s` | %s | %s |" % (n, CAST[LINES[n][0]][3], SPOKEN.get(n, written(n).removeprefix("Kierowca: ").replace("\n", " "))))
            following = list(LINES)[list(LINES).index(n) + 1:][:1]
            if not following or day(following[0]) != last:
                out.append("")
        (ROOT / "out/kwestie_krok4.md").write_text("\n".join(out), encoding="utf8")
        print("out/kwestie_krok4.md")
    for label, key in [("voice", lambda n: LINES[n][0]), ("day", day)] if len(sys.argv) == 1 else []:
        for k in dict.fromkeys(map(key, LINES)):
            names = [n for n in LINES if key(n) == k]
            print("%-6s %-10s %3d lines %6d signs with directions, %5d without" % (label, k, len(names), sum(len(prompt(n)) for n in names), sum(len(spoken(n)) for n in names)))
    if len(sys.argv) == 1:
        print("all", len(LINES), "lines,", sum(len(prompt(n)) for n in LINES), "signs with directions,", sum(len(spoken(n)) for n in LINES), "without; already there:", [n for n in LINES if target(n).exists()])
