"""Generate a realistic horror dictaphone recording for godot/story/telefon.wav.

Uses ElevenLabs (eleven_v4 for real protagonist/Jacek voices, eleven_text_to_sound_v3 for glass
shatter, bus air horn & phone handling) mixed with the repo's wierzba.wav, wind.wav and siren.wav.
Prints exact cue timestamps for godot/story/phone.gd.

Usage:
    python sound_design/generate_phone_recording.py [--overwrite]
"""
import argparse
import json
import os
import wave
from pathlib import Path

import numpy as np
from dotenv import load_dotenv
from elevenlabs import ElevenLabs, VoiceSettings

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "out/phone_raw"
OUT_WAV = ROOT / "godot/story/telefon.wav"
SR = 22050
FMT = "pcm_22050"

PLAYER_VOICE = "fLZhk4WU3IP6iEe0HEPQ"  # Jakub - Laid-back and Charismatic
JACEK_VOICE = "4sTkAZ73VySRfc1SEE97"   # Warsaw Raw - Polish Narrator

TTS_JOBS = [
    ("line_1.pcm", PLAYER_VOICE, (0.52, 0.78),
     "[panicked, shouting urgently] Ej! Odstaw tę flaszkę! Co ty odpierdalasz?!"),
    ("jacek_yell.pcm", JACEK_VOICE, (0.52, 0.8),
     "[drunk, startled angry yell] Kurwa, nie szarp!"),
    ("line_2.pcm", PLAYER_VOICE, (0.55, 0.78),
     "[tense, angry hushed shout] Zamknij się! Obudzisz całą wieś!"),
    ("line_3.pcm", PLAYER_VOICE, (0.60, 0.78),
     "[whispering, scared, urgent] Jacek, chodź do płotu. Popatrz na drogę."),
    ("line_4.pcm", PLAYER_VOICE, (0.62, 0.78),
     "[shocked, quiet whisper] To ten sam autobus."),
    ("line_5.pcm", PLAYER_VOICE, (0.60, 0.78),
     "[trembling, terrified whisper] Trzeci raz jedzie. I za każdym razem z tej samej strony."),
]

SFX_JOBS = [
    ("phone_rustle.pcm", 1.1, 0.5,
     "Short subtle sound of a smartphone microphone being grabbed in a jacket pocket outdoors at night, light cloth rustle, dry close recording"),
    ("glass_shatter.pcm", 1.9, 0.65,
     "Heavy glass vodka bottle violently shattering on asphalt pavement outdoors at night, crisp loud smash and scattering glass shards, realistic dry recording"),
    ("bus_horn.pcm", 2.4, 0.6,
     "Deep eerie echoing air horn of an old intercity coach bus honking once in thick night fog outdoors in a quiet village, ominous low tone"),
]


def load_pcm(path: Path) -> np.ndarray:
    data = path.read_bytes()
    return np.frombuffer(data, dtype="<i2").astype(np.float32) / 32768.0


def load_sfx_pcm(path: Path, expected_dur: float) -> np.ndarray:
    # ElevenLabs SFX v3 returns pcm_44100 even when pcm_22050 is requested; detect by ratio and downsample.
    arr = load_pcm(path)
    if len(arr) / SR > expected_dur * 1.6:
        arr = arr[::2].copy()
    return arr


def load_wav_mono(path: Path, target_sr: int = SR) -> np.ndarray:
    with wave.open(str(path), "rb") as w:
        ch = w.getnchannels()
        sr = w.getframerate()
        sw = w.getsampwidth()
        raw = w.readframes(w.getnframes())
    if sw != 2:
        raise ValueError(f"Unsupported sample width {sw} in {path}")
    arr = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    if ch > 1:
        arr = arr.reshape(-1, ch).mean(axis=1)
    if sr != target_sr:
        new_len = int(round(len(arr) * target_sr / sr))
        x_old = np.linspace(0.0, 1.0, len(arr), endpoint=False)
        x_new = np.linspace(0.0, 1.0, new_len, endpoint=False)
        arr = np.interp(x_new, x_old, arr).astype(np.float32)
    return arr


def trim_silence(x: np.ndarray, thr: float = 0.012, pad_s: float = 0.05) -> np.ndarray:
    idx = np.where(np.abs(x) > thr)[0]
    if len(idx) == 0:
        return x
    pad = int(pad_s * SR)
    a = max(0, int(idx[0]) - pad)
    b = min(len(x), int(idx[-1]) + pad)
    out = x[a:b].copy()
    fade = min(len(out) // 4, int(0.02 * SR))
    if fade > 0:
        out[:fade] *= np.linspace(0.0, 1.0, fade)
        out[-fade:] *= np.linspace(1.0, 0.0, fade)
    return out


def normalize(x: np.ndarray, target_peak: float = 0.9) -> np.ndarray:
    peak = float(np.max(np.abs(x)))
    return x * (target_peak / peak) if peak > 1e-6 else x


def fft_bandpass(x: np.ndarray, lo_hz: float, hi_hz: float) -> np.ndarray:
    n = len(x)
    spec = np.fft.rfft(x)
    freqs = np.fft.rfftfreq(n, d=1.0 / SR)
    # Smooth cosine roll-offs to avoid ringing
    mask = np.ones_like(freqs)
    lo_t = lo_hz * 0.65
    hi_t = hi_hz * 1.35
    lo_mask = freqs < lo_hz
    mask[lo_mask] = 0.5 * (1.0 - np.cos(np.pi * np.clip((freqs[lo_mask] - lo_t) / (lo_hz - lo_t), 0.0, 1.0)))
    hi_mask = freqs > hi_hz
    mask[hi_mask] = 0.5 * (1.0 + np.cos(np.pi * np.clip((freqs[hi_mask] - hi_hz) / (hi_t - hi_hz), 0.0, 1.0)))
    return np.fft.irfft(spec * mask, n=n).astype(np.float32)


def add_at(buf: np.ndarray, clip: np.ndarray, t_s: float, gain: float = 1.0):
    i = max(0, int(round(t_s * SR)))
    end = min(len(buf), i + len(clip))
    if end > i:
        buf[i:end] += clip[:end - i] * gain


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--overwrite", action="store_true")
    args = parser.parse_args()

    RAW.mkdir(parents=True, exist_ok=True)
    load_dotenv(ROOT / ".env")
    key = os.getenv("ELEVENLABS_API_KEY")
    if not key:
        raise SystemExit("ELEVENLABS_API_KEY missing")
    client = ElevenLabs(api_key=key)

    for fname, vid, (stab, sim), text in TTS_JOBS:
        target = RAW / fname
        if target.exists() and not args.overwrite:
            print("skip", fname)
            continue
        data = b"".join(client.text_to_speech.convert(
            voice_id=vid,
            text=text,
            model_id="eleven_v4",
            language_code="pl",
            output_format=FMT,
            voice_settings=VoiceSettings(stability=stab, similarity_boost=sim),
        ))
        target.write_bytes(data)
        print(f"TTS ok {fname} ({len(data)/2/SR:.2f}s)", flush=True)

    for fname, dur, infl, prompt in SFX_JOBS:
        target = RAW / fname
        if target.exists() and not args.overwrite:
            print("skip", fname)
            continue
        data = b"".join(client.text_to_sound_effects.convert(
            text=prompt,
            model_id="eleven_text_to_sound_v3",
            duration_seconds=dur,
            prompt_influence=infl,
            output_format=FMT,
        ))
        target.write_bytes(data)
        print(f"SFX ok {fname} ({len(data)/2/SR:.2f}s)", flush=True)

    # Load and trim stems
    rustle = normalize(load_sfx_pcm(RAW / "phone_rustle.pcm", 1.1), 0.38)
    line1 = normalize(trim_silence(load_pcm(RAW / "line_1.pcm")), 0.92)
    jacek_yell = normalize(trim_silence(load_pcm(RAW / "jacek_yell.pcm")), 0.80)
    glass = normalize(trim_silence(load_sfx_pcm(RAW / "glass_shatter.pcm", 1.9), thr=0.008), 0.96)
    line2 = normalize(trim_silence(load_pcm(RAW / "line_2.pcm")), 0.90)
    line3 = normalize(trim_silence(load_pcm(RAW / "line_3.pcm")), 0.82)
    horn = normalize(trim_silence(load_sfx_pcm(RAW / "bus_horn.pcm", 2.4), thr=0.006), 0.86)
    line4 = normalize(trim_silence(load_pcm(RAW / "line_4.pcm")), 0.82)
    line5 = normalize(trim_silence(load_pcm(RAW / "line_5.pcm")), 0.88)

    wierzba = normalize(load_wav_mono(ROOT / "godot/audio/wierzba.wav"), 0.8)
    siren = normalize(load_wav_mono(ROOT / "godot/audio/siren.wav"), 0.8)
    wind = normalize(load_wav_mono(ROOT / "godot/audio/wind.wav"), 0.8)

    # Compute exact timeline
    t_line1 = 0.55
    t_crash = t_line1 + len(line1) / SR + 0.12
    t_glass = t_crash + 0.55
    t_line2 = t_glass + 1.25
    t_siren = t_line2 + len(line2) / SR + 0.30
    t_line3 = t_siren + 1.25
    t_horn1 = t_line3 + len(line3) / SR + 0.45
    t_line4 = t_horn1 + min(len(horn) / SR, 2.2) + 0.45
    t_line5 = t_line4 + len(line4) / SR + 0.65
    t_horn2 = t_line5 + len(line5) / SR + 0.45
    total_dur = round(t_horn2 + 1.70, 2)
    n = int(round(total_dur * SR))

    mix = np.zeros(n, dtype=np.float32)

    # Ambient night wind & subtle handheld mic hiss
    mix += wind[:n] * 0.055
    rng = np.random.default_rng(2359)
    mix += rng.normal(0.0, 0.0045, size=n).astype(np.float32)

    # Phone handling rustle at start
    add_at(mix, rustle, 0.0, 0.55)

    # Faint humming/singing of wierzba cut abruptly by the smash
    w_len = min(int(round((t_crash + 0.25) * SR)), len(wierzba))
    w_seg = wierzba[:w_len].copy()
    w_fade = min(len(w_seg), int(0.18 * SR))
    w_seg[-w_fade:] *= np.linspace(1.0, 0.0, w_fade)
    add_at(mix, fft_bandpass(w_seg, 280.0, 2600.0), 0.0, 0.24)

    # Foreground events
    add_at(mix, line1, t_line1, 0.95)
    add_at(mix, jacek_yell, t_crash, 0.78)  # slightly farther from mic
    add_at(mix, glass, t_glass, 1.0)
    add_at(mix, line2, t_line2, 0.92)

    # Distant eerie air-raid siren rising underneath from t_siren to the end
    s_len = min(n - int(round(t_siren * SR)), len(siren))
    # Skip initial quiet 2.2s of siren so it enters audibly right at the cue
    s_start = int(2.2 * SR)
    s_seg = siren[s_start:s_start + s_len].copy()
    s_env = np.linspace(0.0, 1.0, min(len(s_seg), int(2.2 * SR)))
    s_seg[:len(s_env)] *= s_env
    add_at(mix, fft_bandpass(s_seg, 180.0, 2400.0), t_siren, 0.42)

    # Distant horn #1, dialogue, louder horn #2 cut off abruptly
    horn_dist = fft_bandpass(horn, 130.0, 2000.0)
    add_at(mix, line3, t_line3, 0.90)
    add_at(mix, horn_dist, t_horn1, 0.65)
    add_at(mix, line4, t_line4, 0.90)
    add_at(mix, line5, t_line5, 0.92)
    add_at(mix, horn_dist, t_horn2, 0.90)

    # Smartphone dictaphone mic character: bandpass + gentle AGC soft-clip
    mix = fft_bandpass(mix, 160.0, 6800.0)
    mix = np.tanh(mix * 1.45) / np.tanh(1.45)
    mix = normalize(mix, 0.89)

    # Abrupt stop-click cut at the end ("Nagranie się urywa.")
    tail_cut = int(0.025 * SR)
    mix[-tail_cut:] *= np.linspace(1.0, 0.0, tail_cut)

    pcm16 = np.clip(mix * 32767.0, -32768, 32767).astype("<i2")
    with wave.open(str(OUT_WAV), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm16.tobytes())

    cues = [
        [0.0, "♪ Cicho szumi stara wierzba…"],
        [round(t_line1, 2), "Ej! Odstaw tę flaszkę! Co ty odpierdalasz?!"],
        [round(t_crash, 2), "[Krzyk. Trzask tłuczonego szkła.]"],
        [round(t_line2, 2), "Zamknij się! Obudzisz całą wieś!"],
        [round(t_siren, 2), "[W oddali zaczyna wyć syrena.]"],
        [round(t_line3, 2), "Jacek, chodź do płotu. Popatrz na drogę."],
        [round(t_horn1, 2), "[Klakson]"],
        [round(t_line4, 2), "To ten sam autobus."],
        [round(t_line5, 2), "Trzeci raz jedzie. I za każdym razem z tej samej strony."],
        [round(t_horn2, 2), "[Ten sam klakson. Nagranie się urywa.]"],
    ]
    print(f"Wrote {OUT_WAV} ({total_dur:.2f}s)")
    print("CUES =", json.dumps(cues, ensure_ascii=False, indent=2))
    (RAW / "cues.json").write_text(json.dumps({"duration": total_dur, "cues": cues}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    raise SystemExit(main())
