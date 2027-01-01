"""Generate horror sound effects for Pyramid Head (godot/characters/pyramid_head/) via ElevenLabs.

Usage:
    python sound_design/generate_pyramid_head_sounds.py [--overwrite] [--only name1,name2]

Reads ELEVENLABS_API_KEY from .env / environment. Never prints the key.
Existing MP3 files are skipped unless --overwrite is passed.
"""
import argparse
import json
import os
from pathlib import Path

from dotenv import load_dotenv
from elevenlabs import ElevenLabs

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "godot/characters/pyramid_head"

SFX_MODEL = "eleven_text_to_sound_v3"
FMT = "mp3_44100_128"

# (filename, duration_seconds, prompt_influence, loop, trigger_note, prompt)
JOBS = [
    (
        "spawn_horn.mp3", 5.5, 0.55, False,
        "played once when Pyramid Head spawns into the night fog",
        "Terrifying Silent Hill industrial horror boss entrance: a deep corroded iron foghorn and resonant metallic groan swelling out of dark sub-bass rumble with long hollow rusted steel reverberation and a distant scrape of heavy metal, ominous dread, no music, no melody, no drums",
    ),
    (
        "blade_drag.mp3", 8.0, 0.65, True,
        "seamless loop while walking/pursuing, modulated by walk_weight, stride, and enrage",
        "Continuous close recording of a massive heavy rusted steel butcher blade being dragged steadily across rough concrete and asphalt, raw grinding iron friction, harsh screeching steel harmonics, gritty scraping sparks and heavy industrial weight, relentless steady drag, dry horror game SFX, no music, no voices",
    ),
    (
        "step_1.mp3", 0.75, 0.65, False,
        "synced to heavy iron-shod boot plant during pursuit (variant 1)",
        "Single massive heavy iron-soled leather boot stomping hard onto wet asphalt street, deep weighty thud with metallic sole clank and a crisp short rattle of thick rusted iron chains, close dry horror game recording, no music",
    ),
    (
        "step_2.mp3", 0.75, 0.65, False,
        "synced to heavy iron-shod boot plant during pursuit (variant 2)",
        "One colossal slow heavy boot footstep landing solidly on rough gravel and concrete pavement, dark bass thump, heavy steel sole grit and a brief jangle of dangling rusted chains, close dry recording, no music",
    ),
    (
        "step_3.mp3", 0.75, 0.65, False,
        "synced to heavy iron-shod boot plant during pursuit (variant 3)",
        "Single giant monstrous man's heavy steel-shod boot slamming onto hard night pavement, forceful low stomp paired with rusted metal armor creak and short clinking iron chain links, close dry recording, no music",
    ),
    (
        "breath_loop.mp3", 10.0, 0.60, True,
        "close-range ambient presence loop while alive",
        "Terrifying slow heavy ragged wet breathing of a giant monstrous man muffled and echoing inside a thick hollow rusted iron pyramid helmet, suffocated guttural inhales and exhales with faint metallic creaking and tiny chain clinks, close intimate horror presence, steady continuous loop, no music",
    ),
    (
        "groan_1.mp3", 2.4, 0.60, False,
        "periodic stalking vocalization / head twitch / blocked by candle",
        "Deep distorted inhuman monstrous groan resonating and muffled inside a heavy hollow rusted iron helmet, low guttural rasping throat vibration with dark metallic chamber echo, terrifying Silent Hill creature vocalization, close recording, no music",
    ),
    (
        "groan_2.mp3", 2.4, 0.60, False,
        "periodic stalking vocalization / agitated snarl",
        "Frightening low gravelly monstrous snarl and wet choking growl reverberating inside a thick hollow rusted steel helmet, metallic rattle of chains as the head twitches violently, horror game monster voice, close dry recording, no music",
    ),
    (
        "windup_1.mp3", 0.9, 0.65, False,
        "attack telegraph at start of 0.9s windup (variant 1)",
        "Heavy rusted giant steel blade violently scraping and heaving upward off concrete, sharp metallic screech, iron chains snapping taut and a brief strained muffled monstrous grunt inside a metal helmet, tense fast horror attack windup, close dry recording, no music",
    ),
    (
        "windup_2.mp3", 0.9, 0.65, False,
        "attack telegraph at start of 0.9s windup (variant 2)",
        "Massive rusted iron cleaver lifting off asphalt with a jagged screeching metal grind, creaking heavy leather and rattling chains plus a low menacing muffled hiss inside an iron helmet, fast sharp attack telegraph, close recording, no music",
    ),
    (
        "cleave_1.mp3", 0.9, 0.70, False,
        "played as blade sweeps forward at end of windup (variant 1)",
        "Giant heavy hundred-pound slab of rusted iron sword swinging brutally through the air, deep thunderous low-pitched wind roar and heavy vibrating steel groan, colossal slow massive weapon cleave, dark horror game SFX, no music, no light swish",
    ),
    (
        "cleave_2.mp3", 0.85, 0.65, False,
        "played as blade sweeps forward at end of windup (variant 2)",
        "Enormous thick steel butcher blade whipping savagely in a deadly horizontal slash, heavy roaring wind cut with harsh metallic scream of vibrating iron, raw deadly horror boss swing, close dry recording, no music",
    ),
    (
        "ground_slam.mp3", 1.7, 0.65, False,
        "played on missed attack when the blade gouges the street",
        "Colossal heavy rusted steel cleaver slamming brutally into concrete asphalt, deafening metallic iron clang, crushing stone impact, gritty sparks scraping pavement and heavy iron chains jangling to a stop, weighty resonant horror impact, no music",
    ),
    (
        "hit_player.mp3", 1.4, 0.65, False,
        "played when Pyramid Head's blade strikes the player",
        "Devastating brutal slash and crushing impact of a massive heavy rusted butcher blade hitting a body, visceral wet flesh rend, deep bone-shattering thud, harsh ringing steel resonance and dark sub-bass horror blow, terrifying impact, no music",
    ),
    (
        "hurt_metal_1.mp3", 0.9, 0.65, False,
        "plank strikes Pyramid Head during normal state (1 dmg, variant 1)",
        "Heavy wooden plank slamming hard against thick rusted welded iron plate and wet leather armor, loud hollow metallic clang, sharp rattling chains and a brief angry muffled guttural grunt inside an iron helmet, crisp close impact, no music",
    ),
    (
        "hurt_metal_2.mp3", 0.9, 0.65, False,
        "plank strikes Pyramid Head during normal state (1 dmg, variant 2)",
        "Solid wooden board smacking violently against rusted heavy iron armor and steel chains, resonant dull metallic ring, leather thud and short annoyed muffled monster growl inside a hollow metal helmet, close dry impact, no music",
    ),
    (
        "hurt_crit.mp3", 1.3, 0.65, False,
        "plank punishes Pyramid Head during recovery (2 dmg critical hit)",
        "Heavy wooden plank smashing brutally into a massive rusted hollow iron helmet, harsh dented iron plate crunch, chains snapping violently, immediately followed by a loud enraged pained distorted monster roar muffled inside metal, brutal horror boss critical hit, no music",
    ),
    (
        "enrage.mp3", 2.8, 0.60, False,
        "Phase 2 transition when HP drops to half or below",
        "Bone-chilling monstrous enraged bellow roaring and distorting wildly inside a hollow rusted iron pyramid helmet, layered with violent screeching metal scraping steel and furiously thrashing heavy iron chains, terrifying horror boss enrage roar, no music",
    ),
    (
        "death_groan.mp3", 2.2, 0.60, False,
        "lethal blow drops HP to 0 as he begins toppling",
        "Long agonizing dying monstrous groan sinking in pitch and choking out inside a hollow rusted iron helmet, rattling breath failing with creaking leather and iron armor buckling downward, eerie horror boss defeat, no music",
    ),
    (
        "death_collapse.mp3", 2.8, 0.65, False,
        "synced to the frame his giant helmet and blade slam into the street",
        "Colossal iron-armored monster collapsing heavily onto concrete asphalt, thunderous crash of a massive rusted hollow iron helmet and giant heavy steel blade slamming and bouncing on pavement, spilling iron chains clattering into silence, heavy impact tail, no music",
    ),
]


def valid_mp3(data: bytes) -> bool:
    return len(data) >= 1024 and (
        data.startswith(b"ID3")
        or data[:2] in (b"\xff\xfb", b"\xff\xf3", b"\xff\xfa", b"\xff\xf2")
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--overwrite", action="store_true")
    parser.add_argument("--only", default="", help="Comma-separated filenames (with or without .mp3)")
    args = parser.parse_args()

    only = {
        (s.strip() if s.strip().endswith(".mp3") else s.strip() + ".mp3")
        for s in args.only.split(",")
        if s.strip()
    }

    load_dotenv(ROOT / ".env")
    key = os.getenv("ELEVENLABS_API_KEY")
    if not key:
        raise SystemExit("ELEVENLABS_API_KEY missing in .env or environment")
    client = ElevenLabs(api_key=key)

    OUT_DIR.mkdir(parents=True, exist_ok=True)

    for name, dur, influence, loop, _trigger, prompt in JOBS:
        if only and name not in only:
            continue
        target = OUT_DIR / name
        if target.exists() and not args.overwrite:
            print("skip", target.relative_to(ROOT))
            continue
        audio = b"".join(
            client.text_to_sound_effects.convert(
                text=prompt,
                model_id=SFX_MODEL,
                duration_seconds=dur,
                prompt_influence=influence,
                loop=loop,
                output_format=FMT,
            )
        )
        if not valid_mp3(audio):
            raise ValueError(f"Invalid MP3 for {name} ({len(audio)} B)")
        tmp = target.with_suffix(".part")
        tmp.write_bytes(audio)
        tmp.replace(target)
        print(f"SFX ok {target.relative_to(ROOT)} ({len(audio)} B, ~{len(audio) / 16000:.2f}s)", flush=True)

    (OUT_DIR / "sounds.json").write_text(
        json.dumps(
            {
                "character": "Pyramid Head (night boss — characters/pyramid_head.gd)",
                "provider": "ElevenLabs sound effects",
                "model_id": SFX_MODEL,
                "output_format": FMT,
                "sounds": [
                    {
                        "file": name,
                        "duration_s": dur,
                        "prompt_influence": influence,
                        "loop": loop,
                        "trigger": trigger,
                        "prompt": prompt,
                    }
                    for name, dur, influence, loop, trigger, prompt in JOBS
                ],
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    print("Done.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
