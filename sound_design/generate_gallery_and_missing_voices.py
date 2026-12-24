"""Generate missing character voice clips for the gallery museum, Mikuś in melina, and outbreak notes.

Usage:
    python sound_design/generate_gallery_and_missing_voices.py --check
    python sound_design/generate_gallery_and_missing_voices.py [--only gallery,mikus,notes] [--takes 2]

Reads ELEVENLABS_API_KEY from the environment or .env (via python-dotenv). Never prints the key.
Existing MP3 files are skipped unless --overwrite is passed.
Gallery texts are read directly from godot/gallery/comments.json.
"""
import argparse
import json
import os
import time
from pathlib import Path

from dotenv import load_dotenv
from elevenlabs import ElevenLabs, VoiceSettings

ROOT = Path(__file__).resolve().parents[1]
GALLERY_DIR = ROOT / "godot/gallery"
GALLERY_VOICE_DIR = GALLERY_DIR / "voice"
COMMENTS_JSON = GALLERY_DIR / "comments.json"
MELINA_VOICE_DIR = ROOT / "godot/story/melina_voice"
PLAYER_VOICE_DIR = ROOT / "godot/characters/player/voice"

MODEL_ID = "eleven_v4"
OUTPUT_FORMAT = "mp3_44100_128"

# Approved character voices from godot/characters/*/voice.json and generate_*.py.
# River (neutral premade voice in account) is used for Mikuś's single whispered line in melina.gd.
VOICES = {
    "Krzychu": {
        "voice_id": "emx2zGfwHEge0NfDgmgA",
        "base_dir": "drunk, slurring, hoarse",
        "settings": (0.50, 0.80),
        "language_code": "pl",
    },
    "Stasiu": {
        "voice_id": "GYIFzZqrrlcE48raxPZg",
        "base_dir": "tipsy, hoarse old man",
        "settings": (0.55, 0.80),
        "language_code": "pl",
    },
    "Walker": {
        "voice_id": "4sTkAZ73VySRfc1SEE97",
        "base_dir": "hoarse, gravelly rural voice",
        "settings": (0.55, 0.80),
        "language_code": "pl",
    },
    "Ewonka": {
        "voice_id": "6qkrzTbAj75WW5U8X5mB",
        "base_dir": "hoarse smoker's voice, casual",
        "settings": (0.55, 0.80),
        "language_code": "pl",
    },
    "Halinka": {
        "voice_id": "lqJpYZ185uAhVny7fXot",
        "base_dir": "impatient, husky shopkeeper",
        "settings": (0.58, 0.80),
        "language_code": "pl",
    },
    "Marysia": {
        "voice_id": "n2a9VtkZLl8j1FSXHsL7",
        "base_dir": "strong Brazilian Portuguese accent, broken Polish",
        "settings": (0.50, 0.80),
        "language_code": None,
    },
    "Mlody": {
        "voice_id": "D8ErlhVOf4GjkEycIO7I",
        "base_dir": "energetic young gym bro",
        "settings": (0.55, 0.78),
        "language_code": "pl",
    },
    "player": {
        "voice_id": "fLZhk4WU3IP6iEe0HEPQ",
        "base_dir": "casual, natural",
        "settings": (0.58, 0.78),
        "language_code": "pl",
    },
    "mikus": {
        "voice_id": "SAz9YHcvj6GT2YYXdXww",
        "base_dir": "creepy eight-year-old boy, hoarse quiet whisper, eerie, deadpan",
        "settings": (0.60, 0.75),
        "language_code": "pl",
    },
}

GALLERY_MOODS = {
    "Krzychu": {
        "01": "indignant, boastful, amused",
        "02": "smug, chuckling, lecturing",
        "03": "laughing, proud, disbelieving",
        "04": "grumbling, defensive, wry",
        "05": "triumphant, shouting proudly",
        "06": "boastful, mocking, raising voice",
        "07": "admiring, then annoyed",
        "08": "scoffing, amused, blunt",
    },
    "Stasiu": {
        "01": "grumbling, jealous, wistful",
        "02": "sly, dry, complaining",
        "03": "reminiscing, amused, chuckling",
        "04": "weary, amused, annoyed",
        "05": "dry, sarcastic, reminiscing",
        "06": "matter-of-fact, amused, blunt",
        "07": "tired, rueful, sighing",
        "08": "bitter, weary, resigned",
    },
    "Walker": {
        "01": "amused, dry, casual",
        "02": "chuckling, storytelling, dry",
        "03": "amused, wry, recounting",
        "04": "nostalgic, dry, laughing",
        "05": "fond, amused, storytelling",
        "06": "grinning, amused, casual",
        "07": "dry, relieved, chuckling",
        "08": "wistful, then amused, sighing",
    },
    "Ewonka": {
        "01": "deadpan, sarcastic, realizing",
        "02": "exasperated, mocking, loud",
        "03": "pleased, dry, knowing",
        "04": "threatening, dry, darkly amused",
        "05": "warning, dry, exasperated",
        "06": "knowing, dry, amused",
        "07": "pleased, deadpan, matter-of-fact",
        "08": "weary, sarcastic, sighing",
    },
    "Halinka": {
        "01": "scoffing, curt, annoyed",
        "02": "sharp, suspicious, annoyed",
        "03": "outraged, exasperated, blunt",
        "04": "flat, sarcastic, irritated",
        "05": "bossy, scolding, firm",
        "06": "knowing, weary, sarcastic",
        "07": "outraged, snapping, threatening",
        "08": "blunt, grimly amused, curt",
    },
    "Marysia": {
        "01": "amazed, cheerful, laughing",
        "02": "surprised, knowing, giggling",
        "03": "shocked, sympathetic, laughing",
        "04": "cheerful, playful, romantic",
        "05": "amused, impressed, cheeky",
        "06": "cheerful, rhythmic, then wistful",
        "07": "curious, delighted, teasing",
        "08": "amused, ironic, rolling eyes",
    },
    "Mlody": {
        "01": "impressed, then embarrassed, laughing",
        "02": "coaching, challenging, cocky",
        "03": "excited, amazed, respectful",
        "04": "approving, then baffled, joking",
        "05": "awed, envious, stunned",
        "06": "coaching, exasperated, amused",
        "07": "disappointed, judging, sarcastic",
        "08": "amused, smug, gym-bro joking",
    },
}

MIKUS_LINES = [
    ("melina_5b", "mikus", "in the dark, haunting, slow", "Pięć."),
]

OUTBREAK_NOTES = [
    ("note_walk", "player", "muttering to himself, weary, sensible", "Do Warszawy na piechotę? Lepiej spytam kogoś o autobus."),
    ("note_loop", "player", "confused, unsettled, quiet", "Zaraz… Znowu ten przystanek?"),
    ("note_escape", "player", "dismayed, quiet dread, realizing", "Ten sam przystanek. Tak jak na nagraniu. Z Mościsk nie da się wyjechać."),
]


def build_prompt(actor: str, mood: str, text: str) -> str:
    base = VOICES[actor]["base_dir"]
    if actor == "Marysia":
        return f"[{mood}, {base}] {text}"
    return f"[{base}, {mood}] {text}"


def collect_jobs(takes: int):
    jobs = []

    def add_takes(group: str, actor: str, folder: Path, stem: str, mood: str, text: str, work: str = ""):
        for i in range(1, takes + 1):
            jobs.append({
                "group": group,
                "actor": actor,
                "work": work,
                "target": folder / f"{stem}_{i}.mp3",
                "mood": mood,
                "raw_text": text,
                "text": build_prompt(actor, mood, text),
            })

    comments = json.loads(COMMENTS_JSON.read_text(encoding="utf-8"))
    for actor, works in comments.items():
        if actor not in GALLERY_MOODS:
            raise KeyError(f"Missing moods for gallery actor {actor}")
        folder = GALLERY_VOICE_DIR / actor.lower()
        for work_id, text in works.items():
            if work_id == "Bonus":                    # one take each, see fetch_friday.py
                continue
            add_takes("gallery", actor, folder, work_id, GALLERY_MOODS[actor][work_id], text, work=work_id)

    for stem, actor, mood, text in MIKUS_LINES:
        add_takes("mikus", actor, MELINA_VOICE_DIR, stem, mood, text)

    for stem, actor, mood, text in OUTBREAK_NOTES:
        add_takes("notes", actor, PLAYER_VOICE_DIR, stem, mood, text)

    return jobs


def valid_mp3(data: bytes) -> bool:
    return len(data) >= 1024 and (
        data.startswith(b"ID3")
        or data[:2] in (b"\xff\xfb", b"\xff\xf3", b"\xff\xfa", b"\xff\xf2")
    )


def estimate_mp3_duration(data: bytes) -> float:
    """Estimate MP3 duration for CBR 128 kbps streams, skipping ID3v2 header."""
    pos = 0
    if len(data) >= 10 and data[:3] == b"ID3":
        size = (
            ((data[6] & 0x7F) << 21)
            | ((data[7] & 0x7F) << 14)
            | ((data[8] & 0x7F) << 7)
            | (data[9] & 0x7F)
        )
        pos = 10 + size
    return max(0.0, (len(data) - pos) / 16000.0)


def write_gallery_metadata(comments: dict, takes: int) -> None:
    meta = {
        "scene": "Galeria Sztuki Mościska (godot/gallery/visits.gd + comments.json)",
        "provider": "ElevenLabs",
        "model_id": MODEL_ID,
        "output_format": OUTPUT_FORMAT,
        "takes_per_line": takes,
        "path_template": "voice/<actor_lower>/<exhibit_id>_<take>.mp3",
        "voices": {
            actor: {
                "voice_id": VOICES[actor]["voice_id"],
                "direction": VOICES[actor]["base_dir"],
                "language_code": VOICES[actor]["language_code"],
                "stability": VOICES[actor]["settings"][0],
                "similarity_boost": VOICES[actor]["settings"][1],
            }
            for actor in comments
        },
        "count": sum(len(v) for v in comments.values()),
    }
    (GALLERY_DIR / "voice.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Print inventory without calling the API")
    parser.add_argument("--only", help="Comma-separated groups: gallery,mikus,notes")
    parser.add_argument("--actor", help="Comma-separated actors (e.g. Krzychu,Marysia)")
    parser.add_argument("--takes", type=int, default=2, help="Number of takes per line (default: 2)")
    parser.add_argument("--overwrite", action="store_true", help="Regenerate files that already exist")
    args = parser.parse_args()

    jobs = collect_jobs(args.takes)
    if args.only:
        allowed = {x.strip() for x in args.only.split(",") if x.strip()}
        jobs = [j for j in jobs if j["group"] in allowed]
    if args.actor:
        actors = {x.strip().lower() for x in args.actor.split(",") if x.strip()}
        jobs = [j for j in jobs if j["actor"].lower() in actors]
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

    client = ElevenLabs(api_key=key)
    total_billed = 0
    flagged = []

    for idx, job in enumerate(todo, 1):
        actor = job["actor"]
        cfg = VOICES[actor]
        stab, sim = cfg["settings"]
        target: Path = job["target"]
        target.parent.mkdir(parents=True, exist_ok=True)
        rel = target.relative_to(ROOT)

        if actor == "mikus":
            max_dur = 2.6
        elif actor == "Marysia":
            max_dur = max(3.5, len(job["raw_text"]) / 6.5 + 2.8)
        else:
            max_dur = max(3.0, len(job["raw_text"]) / 8.0 + 2.2)

        best_audio = None
        best_dur = 1e9
        for attempt in range(3):
            try:
                use_stab = min(0.85, stab + 0.10 * attempt)
                kwargs = dict(
                    voice_id=cfg["voice_id"],
                    text=job["text"],
                    model_id=MODEL_ID,
                    output_format=OUTPUT_FORMAT,
                    voice_settings=VoiceSettings(stability=use_stab, similarity_boost=sim),
                )
                if cfg["language_code"]:
                    kwargs["language_code"] = cfg["language_code"]
                with client.text_to_speech.with_raw_response.convert(**kwargs) as raw_resp:
                    audio = b"".join(raw_resp.data)
                    hdrs = {k.lower(): v for k, v in raw_resp.headers.items()}
                    billed = int(hdrs.get("x-character-count") or hdrs.get("character-cost") or 0)
                if not valid_mp3(audio):
                    raise ValueError(f"Invalid MP3 ({len(audio)} bytes)")
                dur = estimate_mp3_duration(audio)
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

    comments = json.loads(COMMENTS_JSON.read_text(encoding="utf-8"))
    if any(j["group"] == "gallery" for j in jobs):
        write_gallery_metadata(comments, args.takes)

    print(f"Done. Generated {len(todo)} files, total billed header: {total_billed}")
    if flagged:
        print("Flagged long files:", flagged)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
