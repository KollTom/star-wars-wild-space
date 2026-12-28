"""
Procedural zero-cost (CC0 original synthesis) Milestone 4 Starship SFX generator.
Creates 7 Star Wars-inspired flight & hyperspace sounds normalized via WAV + FFmpeg Vorbis.
"""
import json
import math
import os
import random
import struct
import subprocess
import wave

SAMPLE_RATE = 44100
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "audio")
MANIFEST_PATH = os.path.join(ROOT, "assets", "art_manifest.json")
FFMPEG = r"C:\StandalonePrograms\ffmpeg-master-latest-win64-gpl-shared\bin\ffmpeg.exe"

os.makedirs(OUT_DIR, exist_ok=True)


def clamp(v, lo=-1.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def write_wav(path, samples, sr=SAMPLE_RATE):
    peak = max((abs(s) for s in samples), default=1.0)
    if peak < 1e-6:
        peak = 1.0
    norm = 0.88 / peak
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        frames = bytearray()
        for s in samples:
            frames += struct.pack("<h", int(clamp(s * norm) * 32767.0))
        wf.writeframes(frames)


def convert_to_ogg(wav_path, ogg_path, quality="5"):
    subprocess.run(
        [FFMPEG, "-y", "-hide_banner", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis", "-q:a", quality, ogg_path],
        check=True,
    )
    os.remove(wav_path)


def make_loop_seamless(samples, fade_len=4410):
    n = len(samples)
    fade_len = min(fade_len, n // 4)
    out = list(samples)
    for i in range(fade_len):
        t = i / float(fade_len)
        out[i] = samples[n - fade_len + i] * math.cos(t * math.pi * 0.5) + samples[i] * math.sin(t * math.pi * 0.5)
    return out[: n - fade_len]


def lowpass_1p(samples, alpha):
    out = [0.0] * len(samples)
    acc = 0.0
    for i, x in enumerate(samples):
        acc += alpha * (x - acc)
        out[i] = acc
    return out


def gen_ship_engine_loop():
    dur = 3.0
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(401)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        sub = math.sin(2 * math.pi * 48.0 * t) * 0.45 + math.sin(2 * math.pi * 96.0 * t) * 0.25
        turbine = math.sin(2 * math.pi * 192.0 * t + 0.35 * math.sin(2 * math.pi * 2.0 * t)) * 0.20
        roar = rng.uniform(-1.0, 1.0) * 0.38
        samples.append(math.tanh((sub + turbine + roar) * 1.1))
    return make_loop_seamless(lowpass_1p(samples, 0.14))


def gen_ship_laser():
    dur = 0.26
    n = int(SAMPLE_RATE * dur)
    samples = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        freq = 1650.0 * math.exp(-u * 3.8) + 180.0
        phase += 2 * math.pi * freq / SAMPLE_RATE
        env = math.exp(-u * 6.5) * (1.0 - math.exp(-t * 450.0))
        sig = math.tanh(math.sin(phase) * 2.1 + math.sin(phase * 2.0) * 0.5) * env
        samples.append(sig)
    return lowpass_1p(samples, 0.42)


def gen_torpedo_lock():
    dur = 0.42
    n = int(SAMPLE_RATE * dur)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # Crisp double chirp beacon
        b1 = math.sin(2 * math.pi * 1180.0 * t) if 0.0 <= t < 0.09 else 0.0
        b2 = math.sin(2 * math.pi * 1560.0 * t) if 0.14 <= t < 0.26 else 0.0
        env = 0.7 if (b1 != 0.0 or b2 != 0.0) else 0.0
        samples.append((b1 + b2) * env)
    return lowpass_1p(samples, 0.55)


def gen_torpedo_fire():
    dur = 0.65
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(402)
    samples = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        freq = 280.0 + 420.0 * (1.0 - u)
        phase += 2 * math.pi * freq / SAMPLE_RATE
        whoosh = rng.uniform(-1.0, 1.0) * (1.0 - u) * 0.85
        thump = math.sin(phase) * math.exp(-u * 5.0) * 0.8
        samples.append(math.tanh((whoosh + thump) * 1.4) * math.sin(min(1.0, u * 12.0) * math.pi * 0.5))
    return lowpass_1p(samples, 0.22)


def gen_ship_explosion():
    dur = 1.45
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(403)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        env = math.exp(-u * 3.1) * (1.0 - math.exp(-t * 140.0))
        boom = math.sin(2 * math.pi * (95.0 * math.exp(-u * 2.2) + 28.0) * t) * 0.9
        debris = rng.uniform(-1.0, 1.0) * 1.1
        samples.append(math.tanh((boom + debris) * 1.5) * env)
    return lowpass_1p(samples, 0.16)


def gen_sfoil_actuate():
    dur = 0.58
    n = int(SAMPLE_RATE * dur)
    samples = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        freq = 140.0 + 180.0 * math.sin(u * math.pi)
        phase += 2 * math.pi * freq / SAMPLE_RATE
        env = math.sin(u * math.pi)
        servo = (math.sin(phase) * 0.6 + math.sin(phase * 3.0) * 0.3) * env
        clunk = math.sin(2 * math.pi * 95.0 * t) * math.exp(-abs(t - 0.52) * 55.0) * 0.9
        samples.append(math.tanh((servo + clunk) * 1.3))
    return lowpass_1p(samples, 0.34)


def gen_hyperspace_jump():
    dur = 2.4
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(404)
    samples = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        u = t / dur
        if u < 0.55:
            # Charging turbine whine
            k = u / 0.55
            freq = 120.0 + k * k * 920.0
            phase += 2 * math.pi * freq / SAMPLE_RATE
            sig = math.sin(phase) * 0.55 * (0.3 + 0.7 * k) + rng.uniform(-1.0, 1.0) * 0.18 * k
        else:
            # Massive bass snap into smooth blue slipstream roar
            k = (u - 0.55) / 0.45
            snap = math.sin(2 * math.pi * (140.0 * math.exp(-k * 5.0) + 36.0) * t) * math.exp(-k * 3.2) * 1.1
            whoosh = rng.uniform(-1.0, 1.0) * (1.0 - 0.55 * k) * 0.65
            shimmer = math.sin(2 * math.pi * (620.0 - k * 280.0) * t) * 0.18 * (1.0 - k)
            sig = math.tanh((snap + whoosh + shimmer) * 1.2)
        samples.append(sig)
    return lowpass_1p(samples, 0.28)


def main():
    wav_specs = {
        "ship_laser.wav": gen_ship_laser,
        "torpedo_lock.wav": gen_torpedo_lock,
        "torpedo_fire.wav": gen_torpedo_fire,
        "ship_explosion.wav": gen_ship_explosion,
        "sfoil_actuate.wav": gen_sfoil_actuate,
    }
    ogg_specs = {
        "ship_engine_loop.ogg": gen_ship_engine_loop,
        "hyperspace_jump.ogg": gen_hyperspace_jump,
    }

    added = {}
    for fname, fn in wav_specs.items():
        path = os.path.join(OUT_DIR, fname)
        write_wav(path, fn())
        added[f"assets/audio/{fname}"] = {"source": "procedural_synthesis", "license": "CC0-1.0", "type": "sfx"}
        print("Wrote", fname)

    for fname, fn in ogg_specs.items():
        wav_tmp = os.path.join(OUT_DIR, fname + ".tmp.wav")
        ogg_path = os.path.join(OUT_DIR, fname)
        write_wav(wav_tmp, fn())
        convert_to_ogg(wav_tmp, ogg_path)
        added[f"assets/audio/{fname}"] = {
            "source": "procedural_synthesis",
            "license": "CC0-1.0",
            "type": "loop" if "loop" in fname else "sfx",
        }
        print("Wrote", fname)

    if os.path.exists(MANIFEST_PATH):
        with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
            manifest = json.load(f)
        manifest.setdefault("assets", {}).update(added)
        with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
            json.dump(manifest, f, indent=2)
        print("Updated art_manifest.json with", len(added), "M4 audio assets")


if __name__ == "__main__":
    main()
