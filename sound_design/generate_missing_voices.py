"""Generate missing NPC and protagonist voice clips via the ElevenLabs Python SDK.

Usage:
    python sound_design/generate_missing_voices.py --check
    python sound_design/generate_missing_voices.py [--only GROUP] [--takes 2]

Reads ELEVENLABS_API_KEY from the environment or .env (via python-dotenv). Never prints the key.
Existing MP3 files are skipped unless --overwrite is passed.
"""
import argparse
import json
import os
import time
import urllib.request
from pathlib import Path

from dotenv import load_dotenv
from elevenlabs import ElevenLabs, VoiceSettings

ROOT = Path(__file__).resolve().parents[1]
CHARS = ROOT / "godot/characters"
MODEL_ID = "eleven_v4"
OUTPUT_FORMAT = "mp3_44100_128"

# Existing approved voices + newly chosen voices for Młody and the protagonist.
VOICES = {
    "mlody": {
        "voice_id": "D8ErlhVOf4GjkEycIO7I",
        "public_owner_id": "51745c080c6f0de375d1388aba3903bf6027f982d6ad02644a0b72b42a8fba54",
        "add_name": "Casper - Energetic & Natural",
        "base_dir": "[energetic young gym bro",
        "settings": (0.55, 0.78),
    },
    "player": {
        "voice_id": "fLZhk4WU3IP6iEe0HEPQ",
        "public_owner_id": "64cbc624eb5aab4e95a968e1f41d75402277cca6e549036ed17e56ea33bbbc9e",
        "add_name": "Jakub - Laid-back and Charismatic",
        "base_dir": "[casual, natural",
        "settings": (0.58, 0.78),
    },
    "ewonka": {
        "voice_id": "6qkrzTbAj75WW5U8X5mB",
        "base_dir": "[hoarse smoker's voice, casual",
        "settings": (0.55, 0.8),
    },
    "jacek": {
        "voice_id": "4sTkAZ73VySRfc1SEE97",
        "base_dir": "[hoarse, gravelly rural voice",
        "settings": (0.55, 0.8),
    },
    "stasiu": {
        "voice_id": "GYIFzZqrrlcE48raxPZg",
        "base_dir": "[tipsy, hoarse old man",
        "settings": (0.55, 0.8),
    },
    "krzychu": {
        "voice_id": "emx2zGfwHEge0NfDgmgA",
        "base_dir": "[drunk, slurring, hoarse",
        "settings": (0.5, 0.8),
    },
    "halinka": {
        "voice_id": "lqJpYZ185uAhVny7fXot",
        "base_dir": "[impatient, husky shopkeeper",
        "settings": (0.58, 0.8),
    },
    "marysia": {
        "voice_id": "n2a9VtkZLl8j1FSXHsL7",
        "base_dir": "[strong Brazilian Portuguese accent, broken Polish",
        "settings": (0.55, 0.8),
    },
    "marian": {
        "voice_id": "a0dqNixIRHh8WNiryxzp",
        "base_dir": "[warm older village man",
        "settings": (0.55, 0.8),
    },
}

MLODY_DIALOGUE_MOODS = {
    "start": "boastful, cheerful",
    "kopanie": "enthusiastic, proud",
    "szpadel": "passionate, lecturing",
    "barki": "excited, joking",
    "bicek": "proud, flexing",
    "plecy": "proud, booming",
    "brzoza": "laughing, proud",
    "nogi": "sheepish, dismissive",
    "dieta": "enthusiastic, amused",
    "alkohol": "indignant, serious",
    "sasiedzi": "amused, respectful",
    "stasiu": "amused, casual",
    "noc": "cocky, fearless",
    "menu": "impatient, pumped",
    "bye": "cheerful, energetic",
}

MLODY_FOG_MOODS = {
    "start": "surprised, unbothered",
    "potwory": "slightly uneasy, then tough",
    "wiekszy": "cocky, joking",
    "trening": "intense, determined",
    "klatwa": "dismissive, boastful",
    "bye": "encouraging, upbeat",
}

MLODY_BARKS = [
    ("curl_0", "straining, pumped", "Raz... dwa... trzy... Bicek aż krzyczy! Czterdzieści osiem na pompie, byku!"),
    ("curl_1", "confident, hyped", "Szpadel czy gryf — dla mięśnia to bez różnicy, liczy się napięcie!"),
    ("curl_2", "coaching, proud", "Łokcie przy żebrach i ciągniesz w górę! Bez bicka nie ma szacunku na wsi!"),
    ("curl_3", "excited, amazed", "O kurde, ale żyła na przedramieniu wyszła... Pompa siedzi jak złoto!"),
    ("row_0", "shouting coach energy, straining", "Łopatki ściągnięte! Plecy mają być szerokie jak wrota od stodoły!"),
    ("row_1", "proud, straining", "Wiosło szpadlem w opadzie — wchodzi w najszerszy grzbietu lepiej niż na siłce!"),
    ("row_2", "cocky, cheerful", "Najpierw plecy, potem bicek — klasyk, mordo! W furtce się zaraz bokiem nie zmieszczę!"),
    ("row_3", "intense, coaching", "Ciągnij do brzucha, plecy prosto! Kaptury same się nie zbudują!"),
    ("press_0", "straining, hyped", "Wyciskanie żołnierskie szpadlem! Barki jak kule armatnie, byku!"),
    ("press_1", "effortful, encouraging", "Z błotem na łopacie jest lepsza progresja ciężaru! Dawaj, jeszcze dwa powtórzenia!"),
    ("press_2", "steady effort, satisfied", "Góra... kontrola w dół... Nic tak nie pompuje barków jak porządny szpadel!"),
    ("flex_0", "proud, showing off", "Spójrz na tego bicka... Rękawki zaraz pękną!"),
    ("flex_1", "boastful, grinning", "Szerokie plecy to podstawa, mordo. Jak drzwi od Żuka!"),
    ("flex_2", "cheerful, proud", "Forma na lato gotowa! Twaróg i piętnaście jajek robią robotę!"),
    ("dig_0", "casual, upbeat", "Kopanie to najlepsze cardio. I jeszcze przedramię pali!"),
    ("dig_1", "effortful, satisfied", "Ziemia ciężka dzisiaj — idealnie na masę!"),
    ("dig_2", "casual, eager", "Dwa ruchy szpadlem i zaraz lecę dobić serię na bica!"),
    ("greet_0", "friendly, loud", "Siema, byku! Ile bierzesz na klatę?"),
    ("greet_1", "grinning, welcoming", "O, mordo! Wpadłeś pooglądać pompę?"),
    ("greet_2", "cheerful, boastful", "Elo! Widzisz te plecy? Z boku już w furtkę nie wchodzę!"),
    ("fog_0", "determined, unbothered", "Mgła czy nie mgła, trening sam się nie zrobi, mordo!"),
    ("fog_1", "tough, skeptical", "Coś tam łazi za żywopłotem? Jak nie ma czterdziestu w łapie, niech nawet nie podchodzi!"),
    ("fog_2", "amused, confident", "W wilgotnym powietrzu żyły lepiej wychodzą! Nie odpuszczam bicka przez pogodę!"),
    ("fog_3", "serious coach energy", "Stres podnosi kortyzol, byku — trzeba dobić serię na plecy, żeby masa nie spadła!"),
    ("brutus_0", "annoyed, shouting", "Brutus, spierdalaj!"),
]

EWONKA_OPENING_MOODS = {
    "start": "dry, knowing, tired",
    "smoke": "matter-of-fact, irritated",
    "hand": "tired, frank",
    "friday": "dry, annoyed, amused",
    "weekend": "weary, recounting",
    "tuesday": "serious, lowered voice",
    "count": "uneasy, quiet",
    "five": "deadpan, eerie",
    "jacek": "tired, practical",
}

EWONKA_MUTTERS = [
    ("mutter_problem", "cynical, sighing", "Jeden problem to nie problem... dwa problemy to jest problem."),
    ("mutter_1", "annoyed, exasperated", "Marian, kurwa, znowu pyta gdzie co leży, jak ma przed nosem..."),
    ("mutter_2", "irritated, warning", "Luna, przestań drapać w te drzwi, bo wyjdę z siebie i stanę obok..."),
    ("mutter_3", "bitter, sarcastic", "Tusk, kurwa, następny podatek niech wymyśli — od szluga na własnym ganku..."),
    ("mutter_4", "fed up, blunt", "Wszystko mnie dzisiaj wkurwia. Absolutnie wszystko."),
    ("mutter_5", "exhausted, sighing", "Jeszcze jeden taki dzień z Marianem i Luną i osiwieję do reszty..."),
]

ARRIVAL_LINES = [
    ("arrival_1", "jolted out of sleep, groggy, then panicking, speaking up", "Mościska?! O kurwa, tak szybko? Muszę wysiadać!"),
    ("arrival_2", "confused, muttering to himself", "Czekaj… Co mi przysłali?"),
    ("arrival_3", "dismayed, sighing, realizing his mistake", "Mościska pod Warszawą… Ja pierdolę. To nie te Mościska."),
]

HANGOVER_LINES = [
    ("hangover_0", "groggy, hungover, whispering hoarsely", "O kurwa…"),
    ("hangover_1", "wincing, disoriented, quiet", "Co tak wyje?"),
    ("hangover_2", "confused, tired inner monologue", "Przystanek… Przecież miałem stąd odjechać w piątek."),
    ("hangover_3", "anxious, bewildered, raspy", "Gdzie mój telefon? I czemu na zegarku jest środa?!"),
    ("hangover_4", "surprised, quiet inner thought", "Czekaj. Ktoś mi coś napisał na ręce."),
    ("hangover_5", "reading slowly, confused", "„Iwona. Za drogą w prawo. Dom z czerwonej cegły.”"),
    ("hangover_6", "unsettled, quiet dread", "To moje pismo. Co ja robiłem przez pięć dni?"),
]

# Comic panels (story/melina.gd): (key, actor, mood, text)
MELINA_LINES = [
    ("melina_0a", "player", "stressed, laughing nervously", "Jacek, za kwadrans mam autobus. Umawialiśmy się na jednego!"),
    ("melina_0b", "jacek", "grinning, tipsy, casual", "No i jest jeden. A że litrowy, to co ja poradzę?"),
    ("melina_1a", "player", "disbelieving, half-laughing", "Stasiu, kurwa, na czczo?"),
    ("melina_1b", "stasiu", "indignant, tipsy, matter-of-fact", "Jak na czczo? A ten ogórek to co?"),
    ("melina_2a", "krzychu", "belligerent, drunk, challenging", "Młody, ze mną się, kurwa, nie napijesz?!"),
    ("melina_2b", "mlody", "reluctant, casual bro", "Ja mam jutro trening. Lej po małym."),
    ("melina_3a", "jacek", "deadly serious, drunk, hushed", "Ty mi powiedz… ale tak szczerze. Jak brat bratu."),
    ("melina_3b", "jacek", "baffled, drunk, accusing", "Tyś mi, kurwa, popielniczkę do lodówki wsadził?"),
    ("melina_4a", "player", "whispering, nervous, uneasy", "Czekaj, nagrywam… Jacek, ten mały dalej stoi pod oknem."),
    ("melina_4b", "jacek", "whispering, tense, frightened", "Cicho. Jak się odezwiesz, to znowu zacznie liczyć."),
    ("melina_5a", "player", "whispering, scared", "Co liczyć?"),
]

# Friday's errands (godot/story/friday.json). Only the lines whose file starts with "zad_" are generated,
# one take each; the others reuse older recordings.
FRIDAY_MOODS = {
    ("Halinka", "bilet"): "flat, rude, bored",
    ("Halinka", "robota"): "brisk, annoyed, resigned about the mayonnaise",
    ("Halinka", "autobus"): "curt, matter-of-fact, snapping at the end",
    ("Marysia", "start"): "cheerful, proud, Brazilian accent, mixing up two words",
    ("Mlody", "sklep"): "helpful, distracted, losing count",
    ("Mlody", "twarog"): "overjoyed, touched, tender",
    ("Mlody", "policz"): "straining mid-set, chummy",
    ("Mlody", "dzieciak"): "puzzled, laughing it off",
    ("Krzychu", "sklep"): "shouting casually, offended about the credit",
    ("Krzychu", "kontrola"): "shouting, pompous like a border guard",
    ("Krzychu", "clo"): "triumphant, solemn, self-pitying at the end",
    ("Krzychu", "klucze"): "wounded dignity, whining, then a loud curse",
    ("Krzychu", "stasiu"): "dry, tired, exposing his brother",
    ("Krzychu", "kluczyki"): "ecstatic, sentimental, then sly",
    ("Krzychu", "galeria"): "boastful, grand",
    ("Stasiu", "sklep"): "helpful, grumpy, tipsy",
    ("Ewonka", "sklep"): "dry, sarcastic, conspiratorial at the end",
    ("Ewonka", "czeka"): "irritated, impatient for a smoke",
    ("Ewonka", "gmina"): "suspicious, sharp",
    ("Ewonka", "szlug"): "dry, then suddenly outraged",
    ("Ewonka", "problem"): "furious, then deadpan",
    ("Ewonka", "droga"): "matter-of-fact, resigned sigh at the end",
    ("Ewonka", "kielbasa"): "shouting into the house",
    ("Marian", "maslo"): "helpless, grumbling, calling out of the window",
    ("Marian", "jest"): "delighted, then grumbling fondly",
    ("Walker", "start"): "jovial, dismissive",
    ("Walker", "echo"): "hushed, indignant, like an artist interrupted",
    ("Walker", "flaszka"): "shrugging, cheerful",
    ("Walker", "kultura"): "solemn, lofty",
    ("Walker", "zbroja"): "quizmaster, sly",
    ("Walker", "bukiety"): "quizmaster, amused",
    ("Walker", "anna"): "quizmaster, solemn",
    ("Walker", "zle"): "outraged, theatrical",
    ("Walker", "dyplom"): "delighted, then tempting",
    ("Walker", "party"): "innocent, jovial",
    ("Ty", "raz"): "bored, counting",
    ("Ty", "dwa"): "bored, counting",
    ("Ty", "trzy"): "bored, counting",
    ("Ty", "cztery"): "bored, counting",
    ("Ty", "slyszales"): "uneasy, quiet",
    ("Ty", "kapsel"): "flat, resigned",
    ("Ty", "lyzka"): "baffled, under his breath",
    ("Ty", "klucze"): "relieved, disgusted by the smell",
    ("Ty", "pismo"): "whispering, frozen with dread",
}
FRIDAY_ACTORS = {
    "Walker": "jacek", "Ewonka": "ewonka", "Stasiu": "stasiu", "Krzychu": "krzychu", "Mlody": "mlody",
    "Halinka": "halinka", "Marysia": "marysia", "Marian": "marian", "Ty": "player",
}


def build_prompt(actor: str, mood: str, text: str) -> str:
    base = VOICES[actor]["base_dir"]
    return f"{base}, {mood}] {text}"


def make_job(group: str, actor: str, target: Path, mood: str, text: str):
    return {"group": group, "actor": actor, "target": target, "text": build_prompt(actor, mood, text), "raw_text": text}


def collect_jobs(takes: int):
    jobs = []

    def add_takes(group: str, actor: str, folder: Path, stem: str, mood: str, text: str, jacek_naming: bool = False):
        for i in range(1, takes + 1):
            if jacek_naming:
                name = f"{stem}.mp3" if i == 1 else f"{stem}_b.mp3"
            else:
                name = f"{stem}_{i}.mp3"
            jobs.append(make_job(group, actor, folder / name, mood, text))

    # 1. Młody: dialogue.json, dialogue_fog.json, BARKS
    mlody_dir = CHARS / "mlody/voice"
    for node_id, node in json.loads((CHARS / "mlody/dialogue.json").read_text(encoding="utf-8"))["nodes"].items():
        add_takes("mlody", "mlody", mlody_dir, f"day_{node_id}", MLODY_DIALOGUE_MOODS[node_id], node["text"])
    for node_id, node in json.loads((CHARS / "mlody/dialogue_fog.json").read_text(encoding="utf-8"))["nodes"].items():
        add_takes("mlody", "mlody", mlody_dir, f"fog_{node_id}", MLODY_FOG_MOODS[node_id], node["text"])
    for stem, mood, text in MLODY_BARKS:
        add_takes("mlody", "mlody", mlody_dir, stem, mood, text)

    # 2. Ewonka: dialogue_opening.json + MUTTER_LINES + PROBLEM_LINE
    ewonka_dir = CHARS / "ewonka/voice"
    for node_id, node in json.loads((CHARS / "ewonka/dialogue_opening.json").read_text(encoding="utf-8"))["nodes"].items():
        add_takes("ewonka", "ewonka", ewonka_dir, f"opening_{node_id}", EWONKA_OPENING_MOODS[node_id], node["text"])
    for stem, mood, text in EWONKA_MUTTERS:
        add_takes("ewonka", "ewonka", ewonka_dir, stem, mood, text)

    # 3. Friday's errands (godot/story/errands.gd)
    friday = json.loads((ROOT / "godot/story/friday.json").read_text(encoding="utf-8"))
    for speaker, data in friday.items():
        folder = ROOT / "godot" / data["folder"].removeprefix("res://")
        for node_id, node in data["nodes"].items():
            for name in node["voice"]:
                if Path(name).name.startswith("zad_"):
                    actor = "stasiu" if node.get("speaker") == "Stasiu" else FRIDAY_ACTORS[speaker]
                    jobs.append(make_job("friday", actor, (folder / name).resolve(), FRIDAY_MOODS[(speaker, node_id)], node["text"]))

    # 4. Protagonist: arrival.gd + hangover.gd
    player_dir = CHARS / "player/voice"
    for stem, mood, text in ARRIVAL_LINES:
        add_takes("player", "player", player_dir, stem, mood, text)
    for stem, mood, text in HANGOVER_LINES:
        add_takes("player", "player", player_dir, stem, mood, text)

    # 5. Melina comic panels (godot/story/melina.gd)
    melina_dir = ROOT / "godot/story/melina_voice"
    for stem, actor, mood, text in MELINA_LINES:
        add_takes("melina", actor, melina_dir, stem, mood, text)

    return jobs


def ensure_account_voices(key: str):
    req = urllib.request.Request("https://api.elevenlabs.io/v1/voices", headers={"xi-api-key": key})
    with urllib.request.urlopen(req, timeout=15) as r:
        existing = {v["voice_id"] for v in json.loads(r.read()).get("voices", [])}
    for name, cfg in VOICES.items():
        vid = cfg["voice_id"]
        if vid in existing:
            continue
        owner = cfg.get("public_owner_id")
        if not owner:
            raise RuntimeError(f"Voice {vid} ({name}) not found in account and has no public_owner_id")
        url = f"https://api.elevenlabs.io/v1/voices/add/{owner}/{vid}"
        body = json.dumps({"new_name": cfg["add_name"]}).encode("utf-8")
        add_req = urllib.request.Request(
            url,
            data=body,
            headers={"xi-api-key": key, "Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(add_req, timeout=15) as r:
            res = json.loads(r.read())
        print(f"Added voice to account: {cfg['add_name']} ({res.get('voice_id', vid)})", flush=True)


def valid_mp3(data: bytes) -> bool:
    return len(data) >= 1024 and (data.startswith(b"ID3") or data[:2] in (b"\xff\xfb", b"\xff\xf3", b"\xff\xfa", b"\xff\xf2"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Print inventory without calling the API")
    parser.add_argument("--only", help="Comma-separated groups: mlody,ewonka,friday,player,melina")
    parser.add_argument("--takes", type=int, default=2, help="Number of takes per line (default: 2)")
    parser.add_argument("--overwrite", action="store_true", help="Regenerate files that already exist")
    parser.add_argument("--add-voices", action="store_true", help="Add Voice Library voices to account (requires voices_write)")
    args = parser.parse_args()

    jobs = collect_jobs(args.takes)
    if args.only:
        allowed = {x.strip() for x in args.only.split(",") if x.strip()}
        jobs = [j for j in jobs if j["group"] in allowed]
    todo = jobs if args.overwrite else [j for j in jobs if not j["target"].exists()]

    chars_raw = sum(len(j["raw_text"]) for j in todo)
    chars_prompt = sum(len(j["text"]) for j in todo)
    print(f"Total jobs: {len(jobs)}, to generate: {len(todo)}, raw chars: {chars_raw}, prompted chars: {chars_prompt}")
    if args.check or not todo:
        return 0

    load_dotenv(ROOT / ".env")
    key = os.getenv("ELEVENLABS_API_KEY")
    if not key:
        raise SystemExit("ELEVENLABS_API_KEY missing (run ElevenLabs onboarding first)")

    if args.add_voices:
        ensure_account_voices(key)
    client = ElevenLabs(api_key=key)

    total_billed = 0
    flagged = []
    for idx, job in enumerate(todo, 1):
        cfg = VOICES[job["actor"]]
        stab, sim = cfg["settings"]
        target: Path = job["target"]
        target.parent.mkdir(parents=True, exist_ok=True)
        rel = target.relative_to(ROOT)
        max_dur = max(2.2, len(job["raw_text"]) / 8.5 + 1.5)
        best_audio = None
        best_dur = 1e9
        for attempt in range(3):
            try:
                use_stab = min(0.85, stab + 0.12 * attempt)
                with client.text_to_speech.with_raw_response.convert(
                    voice_id=cfg["voice_id"],
                    text=job["text"],
                    model_id=MODEL_ID,
                    language_code="pl",
                    output_format=OUTPUT_FORMAT,
                    voice_settings=VoiceSettings(stability=use_stab, similarity_boost=sim),
                ) as raw_resp:
                    audio = b"".join(raw_resp.data)
                    hdrs = {k.lower(): v for k, v in raw_resp.headers.items()}
                    billed = int(hdrs.get("x-character-count") or hdrs.get("character-cost") or 0)
                if not valid_mp3(audio):
                    raise ValueError(f"Invalid MP3 ({len(audio)} bytes)")
                dur = len(audio) / 16000.0
                total_billed += billed
                if dur < best_dur:
                    best_audio = audio
                    best_dur = dur
                if dur <= max_dur:
                    break
                print(f"  Too long ({dur:.2f}s > {max_dur:.2f}s) for {rel}, retrying ({attempt + 1}/3)", flush=True)
            except Exception as exc:
                if attempt == 2 and best_audio is None:
                    raise
                print(f"  Retry {attempt + 1} for {rel}: {exc}", flush=True)
                time.sleep(2 * (attempt + 1))
        tmp = target.with_suffix(".part")
        tmp.write_bytes(best_audio)
        tmp.replace(target)
        warn = " [LONG!]" if best_dur > max_dur else ""
        if warn:
            flagged.append((str(rel), round(best_dur, 2), round(max_dur, 2)))
        print(f"[{idx}/{len(todo)}] {rel} ({len(best_audio)} B, ~{best_dur:.2f}s){warn}", flush=True)

    print(f"Done. Generated {len(todo)} files, total billed header: {total_billed}")
    if flagged:
        print("Flagged long files:", flagged)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
