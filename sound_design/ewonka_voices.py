"""Generate missing Ewonka dialogue clips. Use --check for an offline inventory."""
import argparse
import getpass
import json
import os
from pathlib import Path
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1] / "godot/characters/ewonka"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    config = json.loads((ROOT / "voice.json").read_bytes())
    clips = {}
    for path in sorted(ROOT.glob("dialogue*.json")):
        nodes = json.loads(path.read_bytes())["nodes"]
        for node in nodes.values():
            filename, = node["voice"]
            target = (ROOT / filename).resolve()
            if target.parent != ROOT / "voice" or target in clips or target.suffix != ".mp3":
                raise ValueError(filename)
            clips[target] = config["prompt_template"].replace("<line>", node["text"])
    missing = {p: text for p, text in clips.items() if not p.exists()}
    print(f"{len(clips)} clips, {len(missing)} missing, {sum(map(len, missing.values()))} characters to synthesize")
    if args.check or not missing:
        return int(bool(missing))
    key = os.getenv("ELEVENLABS_API_KEY") or getpass.getpass("ElevenLabs API key: ")
    if not key:
        raise SystemExit("Missing API key")
    url = f"https://api.elevenlabs.io/v1/text-to-speech/{config['voice_id']}?output_format=mp3_44100_128"
    for target, text in missing.items():
        print(target.name, flush=True)
        target.parent.mkdir(exist_ok=True)
        data = json.dumps(dict(text=text, model_id=config["model_id"], language_code="pl")).encode()
        request = Request(url, data, {"xi-api-key": key, "Content-Type": "application/json"})
        with urlopen(request, timeout=120) as response:
            audio = response.read()
        if len(audio) < 1024 or not (audio.startswith(b"ID3") or audio[:2] in (b"\xff\xfb", b"\xff\xf3", b"\xff\xfa")):
            raise ValueError(f"Invalid MP3 for {target.name}")
        temp = target.with_suffix(".part")
        temp.write_bytes(audio)
        temp.replace(target)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
