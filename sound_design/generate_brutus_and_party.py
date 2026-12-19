"""Generate Brutus's realistic dog barks/panting and cheerful Melina party audio via ElevenLabs.

Usage:
    python sound_design/generate_brutus_and_party.py [--overwrite]
"""
import argparse
import json
import os
from pathlib import Path

from dotenv import load_dotenv
from elevenlabs import ElevenLabs, VoiceSettings

ROOT = Path(__file__).resolve().parents[1]
BRUTUS_DIR = ROOT / "godot/characters/brutus"
MELINA_DIR = ROOT / "godot/story/melina_voice"

SFX_MODEL = "eleven_text_to_sound_v3"
TTS_MODEL = "eleven_v4"
FMT = "mp3_44100_128"

SFX_JOBS = [
    # Brutus: realistic large black shaggy mutt ("burek") barks & panting
    (BRUTUS_DIR / "bark_1.mp3", 1.0, 0.65, False,
     "Single loud realistic deep chesty bark of a large black Labrador-sized mutt dog outdoors in a quiet rural yard, dry natural close recording, no reverb, no background noise, no music"),
    (BRUTUS_DIR / "bark_2.mp3", 1.4, 0.65, False,
     "Energetic double woof bark of a friendly large shaggy farm dog outdoors, two crisp loud barks, dry natural close recording, no background noise, no music"),
    (BRUTUS_DIR / "bark_3.mp3", 1.1, 0.65, False,
     "Deep gruff protective single bark of a large outdoor yard guard dog, resonant chesty woof, dry close recording, no background noise, no music"),
    (BRUTUS_DIR / "bark_4.mp3", 1.6, 0.65, False,
     "Playful excited large mixed-breed dog barking twice rapidly with happy energy, bright chesty barks outdoors, dry natural recording, no background noise, no music"),
    (BRUTUS_DIR / "bark_5.mp3", 1.3, 0.65, False,
     "Happy loud bark of a large rural mixed-breed dog greeting someone at a wooden fence gate, natural outdoor dry recording, no music"),
    (BRUTUS_DIR / "pant.mp3", 2.4, 0.65, False,
     "Realistic close natural happy panting of a large Labrador dog, rhythmic soft breathy panting, dry recording, no background noise, no music"),
    # Melina: cheerful Polish village house-party ambiance, group chanting, laughs & glass clinks
    (MELINA_DIR / "party_bed.mp3", 18.0, 0.45, True,
     "Lively cheerful Polish village house drinking party ambiance: upbeat festive folk accordion polka playing warmly in the background, happy men laughing heartily, friendly rowdy chatter, occasional clinking vodka shot glasses and bottles on a wooden table, joyful tipsy biesiada celebration, warm fun mood"),
    (MELINA_DIR / "party_chant_sfx_1.mp3", 6.5, 0.45, False,
     "Cheerful rowdy Polish men singing a joyful tipsy folk drinking party chant with upbeat accordion accompaniment, rhythmic hand clapping and loud hearty laughter, warm village feast biesiada atmosphere"),
    (MELINA_DIR / "party_laugh_1.mp3", 3.4, 0.5, False,
     "Small group of happy tipsy men bursting into loud hearty belly laughter and cheering around a wooden kitchen table, clinking glasses, joyful party mood, dry close recording"),
    (MELINA_DIR / "party_laugh_2.mp3", 3.0, 0.5, False,
     "Hearty contagious male laughter, a friendly slap on a wooden table, and clinking vodka shot glasses at a cheerful house party, warm lively sound"),
    (MELINA_DIR / "party_clink_1.mp3", 1.5, 0.6, False,
     "Crisp clinking of several glass vodka shot glasses together in a cheerful toast followed by glasses tapping a wooden table, realistic dry recording"),
]

# Real character drunken chants, toasts & laughs (NOT Jacek singing!)
TTS_JOBS = [
    (MELINA_DIR / "party_krzychu_1.mp3", "emx2zGfwHEge0NfDgmgA", (0.5, 0.8),
     "[drunk, laughing loudly, singing happily] Oj dana, dana, jeszcze jedna szklana! [laughs heartily] Zdrowie, kurwa!"),
    (MELINA_DIR / "party_krzychu_2.mp3", "emx2zGfwHEge0NfDgmgA", (0.5, 0.8),
     "[tipsy, roaring with laughter, cheering] Wypijmy jeszcze, bo się rozleje! [laughs] Do dna, panowie!"),
    (MELINA_DIR / "party_stasiu_1.mp3", "GYIFzZqrrlcE48raxPZg", (0.5, 0.8),
     "[tipsy, jolly singing chant] Sto lat, sto lat, niech żyje, żyje nam! [chuckles happily] Polej, bo sucho!"),
    (MELINA_DIR / "party_stasiu_2.mp3", "GYIFzZqrrlcE48raxPZg", (0.5, 0.8),
     "[cheerful, tipsy, singing] Hej, sokoły! [laughs warmly] Za zdrowie całej wsi!"),
    (MELINA_DIR / "party_mlody_1.mp3", "D8ErlhVOf4GjkEycIO7I", (0.55, 0.8),
     "[hyped, laughing loudly, cheering] Łooo! Polewaj, mordo, dziś masa nie ucieknie! [laughs]"),
    (MELINA_DIR / "party_mlody_2.mp3", "D8ErlhVOf4GjkEycIO7I", (0.55, 0.8),
     "[cheerful, tipsy, laughing] Na zdrowie, byki! Jeszcze po jednym i do domu! [laughs]"),
]


def valid_mp3(data: bytes) -> bool:
    return len(data) >= 1024 and (data.startswith(b"ID3") or data[:2] in (b"\xff\xfb", b"\xff\xf3", b"\xff\xfa", b"\xff\xf2"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    load_dotenv(ROOT / ".env")
    key = os.getenv("ELEVENLABS_API_KEY")
    if not key:
        raise SystemExit("ELEVENLABS_API_KEY missing")
    client = ElevenLabs(api_key=key)

    BRUTUS_DIR.mkdir(parents=True, exist_ok=True)
    MELINA_DIR.mkdir(parents=True, exist_ok=True)

    for target, dur, influence, loop, prompt in SFX_JOBS:
        if target.exists() and not args.overwrite:
            print("skip", target.relative_to(ROOT))
            continue
        audio = b"".join(client.text_to_sound_effects.convert(
            text=prompt,
            model_id=SFX_MODEL,
            duration_seconds=dur,
            prompt_influence=influence,
            loop=loop,
            output_format=FMT,
        ))
        if not valid_mp3(audio):
            raise ValueError(f"Invalid MP3 for {target.name} ({len(audio)} B)")
        tmp = target.with_suffix(".part")
        tmp.write_bytes(audio)
        tmp.replace(target)
        print(f"SFX ok {target.relative_to(ROOT)} ({len(audio)} B, ~{len(audio)/16000:.2f}s)", flush=True)

    for target, voice_id, (stab, sim), text in TTS_JOBS:
        if target.exists() and not args.overwrite:
            print("skip", target.relative_to(ROOT))
            continue
        audio = b"".join(client.text_to_speech.convert(
            voice_id=voice_id,
            text=text,
            model_id=TTS_MODEL,
            language_code="pl",
            output_format=FMT,
            voice_settings=VoiceSettings(stability=stab, similarity_boost=sim),
        ))
        if not valid_mp3(audio):
            raise ValueError(f"Invalid MP3 for {target.name} ({len(audio)} B)")
        tmp = target.with_suffix(".part")
        tmp.write_bytes(audio)
        tmp.replace(target)
        print(f"TTS ok {target.relative_to(ROOT)} ({len(audio)} B, ~{len(audio)/16000:.2f}s)", flush=True)

    # Save metadata
    (BRUTUS_DIR / "sounds.json").write_text(json.dumps({
        "character": "Brutus (Młody's shaggy black mutt)",
        "provider": "ElevenLabs sound effects",
        "model_id": SFX_MODEL,
        "files": [p.name for p, *_ in SFX_JOBS if p.parent == BRUTUS_DIR],
        "note": "Replaces procedural NumPy barks from sound_design/brutus_bark.py",
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    (MELINA_DIR / "sounds.json").write_text(json.dumps({
        "scene": "story/melina.gd — cheerful party ambiance, chants, toasts & laughter (no Jacek singing)",
        "sfx_model_id": SFX_MODEL,
        "tts_model_id": TTS_MODEL,
        "sfx_files": [p.name for p, *_ in SFX_JOBS if p.parent == MELINA_DIR],
        "chant_files": [p.name for p, *_ in TTS_JOBS],
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("Done.")


if __name__ == "__main__":
    raise SystemExit(main())
