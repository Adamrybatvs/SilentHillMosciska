"""Generate Marysia's ElevenLabs voice clips via the Python SDK.

Usage:
    python sound_design/generate_marysia_voices.py --check
    python sound_design/generate_marysia_voices.py [--only dialogue,fog,night,barks] [--takes 2]

Reads ELEVENLABS_API_KEY from the environment or .env (via python-dotenv). Never prints the key.
Existing MP3 files are skipped unless --overwrite is passed.
Uses Marysia's approved voice from godot/characters/marysia/voice.json.
"""
import argparse
import json
import os
import time
from pathlib import Path

from dotenv import load_dotenv
from elevenlabs import ElevenLabs, VoiceSettings

ROOT = Path(__file__).resolve().parents[1]
MARYSIA_DIR = ROOT / "godot/characters/marysia"
VOICE_DIR = MARYSIA_DIR / "voice"
VOICE_ID = "n2a9VtkZLl8j1FSXHsL7"  # Sofia - Natural & Expressiva (pt-BR, young female)
MODEL_ID = "eleven_v4"
OUTPUT_FORMAT = "mp3_44100_128"
STABILITY = 0.50
SIMILARITY = 0.80

DAY_MOODS = {
    "start": "cheerful, friendly, slightly rushed",
    "start_jar": "proud, happy, slightly worried about dropping jar",
    "majonez": "playful, confident, ironic",
    "majonez_po_co": "confused, amused, shrugging",
    "halinka": "dramatic, admiring, laughing nervously",
    "drobne": "exasperated, amused, ironic",
    "kura": "theatrical, proud, then mock-sad",
    "marian": "incredulous, amused, sarcastic",
    "polski": "cheerful, cheeky, proud",
    "na_zdrowie": "deadpan, ironic, amused",
    "menu": "friendly, playful, impatient",
    "bye": "warm, cheerful, laughing",
    "bye_jar": "happy, hurried, cheerful",
}

FOG_MOODS = {
    "start": "panicked, breathless, dramatic",
    "loki": "outraged, dramatic, rushing",
    "bye": "panicked, hurried, shouting back",
}

NIGHT_MOODS = {
    "start": "terrified, hushed, dramatic, ironic",
    "bieg": "rushed, breathless, joking",
    "bye": "panicked, rushing away, breathless",
}

BARKS = [
    ("mutter_ewonka", "muttering to herself while walking, puzzled and amused",
     "Ewonka mówi zagepardzić... ja nie widziałam żaden gepard. Tylko dym i Marian."),
    ("mutter_drobne", "counting quietly to herself, puzzled",
     "Sto złotych... nie, drobne! Baby money. Jak ja mam to policzyć?"),
    ("mutter_jar", "carrying a heavy jar, amused, sarcastic",
     "Ten słoik jest ciężki... jak mój ex! Ale przynajmniej nie pyta gdzie jest masło."),
    ("greet_polski", "surprised, warm, cheerful",
     "Oi! Ty mówisz po polsku? Super, ja... pół na pół! Chcesz pogadać?"),
    ("greet_port", "friendly, hopeful, chuckling",
     "Przepraszam, nie masz trochę portugalski? Nie? Tá bom, próbujemy polski!"),
    ("hurry_fog", "panicked, hurrying through fog, dramatic",
     "Do domu, szybko!"),
    ("hurry_night", "scared, hurrying in the dark, breathless",
     "Nie dziś, obrigada!"),
    ("pingo_szukaj", "excited, shouting a command to her dog outdoors",
     "Pingo! Szukaj kreta!"),
]


def build_prompt(mood: str, text: str) -> str:
    return f"[{mood}, strong Brazilian Portuguese accent, broken Polish] {text}"


def collect_jobs(takes: int):
    jobs = []

    def add_takes(group: str, stem: str, mood: str, text: str):
        for i in range(1, takes + 1):
            jobs.append({
                "group": group,
                "target": VOICE_DIR / f"{stem}_{i}.mp3",
                "mood": mood,
                "raw_text": text,
                "text": build_prompt(mood, text),
            })

    specs = [
        ("dialogue", MARYSIA_DIR / "dialogue.json", "day", DAY_MOODS),
        ("fog", MARYSIA_DIR / "dialogue_fog.json", "fog", FOG_MOODS),
        ("night", MARYSIA_DIR / "dialogue_night.json", "night", NIGHT_MOODS),
    ]
    for group, json_path, prefix, moods in specs:
        nodes = json.loads(json_path.read_text(encoding="utf-8"))["nodes"]
        for node_id, node in nodes.items():
            if node_id not in moods:
                raise KeyError(f"Missing mood for {group}:{node_id}")
            add_takes(group, f"{prefix}_{node_id}", moods[node_id], node["text"])

    for stem, mood, text in BARKS:
        add_takes("barks", stem, mood, text)

    return jobs


def valid_mp3(data: bytes) -> bool:
    return len(data) >= 1024 and (
        data.startswith(b"ID3")
        or data[:2] in (b"\xff\xfb", b"\xff\xf3", b"\xff\xfa", b"\xff\xf2")
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Print inventory without calling the API")
    parser.add_argument("--only", help="Comma-separated groups: dialogue,fog,night,barks")
    parser.add_argument("--stem", help="Comma-separated filename prefixes (without _1.mp3)")
    parser.add_argument("--takes", type=int, default=2, help="Number of takes per line (default: 2)")
    parser.add_argument("--overwrite", action="store_true", help="Regenerate files that already exist")
    parser.add_argument("--language-code", default=None, help="Optional ElevenLabs language_code (default: auto)")
    parser.add_argument("--stability", type=float, default=STABILITY, help="Base ElevenLabs stability (default: 0.50)")
    args = parser.parse_args()

    jobs = collect_jobs(args.takes)
    if args.only:
        allowed = {x.strip() for x in args.only.split(",") if x.strip()}
        jobs = [j for j in jobs if j["group"] in allowed]
    if args.stem:
        stems = {x.strip() for x in args.stem.split(",") if x.strip()}
        jobs = [j for j in jobs if any(j["target"].name.startswith(s + "_") for s in stems)]
    todo = jobs if args.overwrite else [j for j in jobs if not j["target"].exists()]

    chars_raw = sum(len(j["raw_text"]) for j in todo)
    chars_prompt = sum(len(j["text"]) for j in todo)
    print(f"Total jobs: {len(jobs)}, to generate: {len(todo)}, raw chars: {chars_raw}, prompted chars: {chars_prompt}")
    if args.check or not todo:
        return 0

    load_dotenv(ROOT / ".env")
    key = os.getenv("ELEVENLABS_API_KEY")
    if not key:
        raise SystemExit("ELEVENLABS_API_KEY missing")

    VOICE_DIR.mkdir(parents=True, exist_ok=True)
    client = ElevenLabs(api_key=key)

    total_billed = 0
    flagged = []
    for idx, job in enumerate(todo, 1):
        target: Path = job["target"]
        rel = target.relative_to(ROOT)
        max_dur = max(3.2, len(job["raw_text"]) / 6.5 + 2.5)
        best_audio = None
        best_dur = 1e9
        for attempt in range(3):
            try:
                use_stab = min(0.85, args.stability + 0.10 * attempt)
                kwargs = dict(
                    voice_id=VOICE_ID,
                    text=job["text"],
                    model_id=MODEL_ID,
                    output_format=OUTPUT_FORMAT,
                    voice_settings=VoiceSettings(stability=use_stab, similarity_boost=SIMILARITY),
                )
                if args.language_code:
                    kwargs["language_code"] = args.language_code
                with client.text_to_speech.with_raw_response.convert(**kwargs) as raw_resp:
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
