"""
Procedural zero-cost (CC0 original synthesis) Star Wars: Wild Space audio generator.
Produces normalized WAV SFX and seamless OGG loops using stdlib + math + FFmpeg.
"""
import json
import math
import os
import random
import struct
import subprocess
import wave

SAMPLE_RATE = 44100
OUT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio"))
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
            val = int(clamp(s * norm) * 32767.0)
            frames += struct.pack("<h", val)
        wf.writeframes(frames)


def convert_to_ogg(wav_path, ogg_path, quality="5"):
    subprocess.run(
        [FFMPEG, "-y", "-hide_banner", "-loglevel", "error", "-i", wav_path, "-c:a", "libvorbis", "-q:a", quality, ogg_path],
        check=True,
    )
    os.remove(wav_path)


def make_loop_seamless(samples, fade_len=4096):
    n = len(samples)
    fade_len = min(fade_len, n // 4)
    out = list(samples)
    for i in range(fade_len):
        t = i / float(fade_len)
        # Equal-power crossfade tail into head
        a = math.cos(t * math.pi * 0.5)
        b = math.sin(t * math.pi * 0.5)
        out[i] = samples[n - fade_len + i] * a + samples[i] * b
    return out[: n - fade_len]


def lowpass_1p(samples, alpha):
    out = [0.0] * len(samples)
    acc = 0.0
    for i, x in enumerate(samples):
        acc += alpha * (x - acc)
        out[i] = acc
    return out


def gen_saber_hum_loop():
    dur = 3.2
    n = int(SAMPLE_RATE * dur)
    samples = []
    # Base integer cycle frequencies for seamless harmonic beating
    f1 = 100.0
    f2 = 101.25  # beats at 1.25 Hz -> 4 beats per 3.2s
    f3 = 50.0
    for i in range(n):
        t = i / SAMPLE_RATE
        w1 = math.sin(2 * math.pi * f1 * t) * 0.5 + math.sin(2 * math.pi * f1 * 2 * t) * 0.25 + math.sin(2 * math.pi * f1 * 3 * t) * 0.14
        w2 = math.sin(2 * math.pi * f2 * t) * 0.48 + math.sin(2 * math.pi * f2 * 2 * t) * 0.24 + math.sin(2 * math.pi * f2 * 3 * t) * 0.10
        sub = math.sin(2 * math.pi * f3 * t) * 0.38
        buzz = math.tanh((w1 + w2) * 1.45) * 0.55 + sub * 0.55
        samples.append(buzz)
    return lowpass_1p(samples, 0.22)


def gen_saber_ignite():
    dur = 0.68
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(101)
    samples = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        # Classic snap-hiss burst
        env_snap = math.exp(-t * 16.0) * (1.0 - math.exp(-t * 500.0))
        noise = (rng.random() * 2 - 1) * env_snap * 1.25
        # Pitch sweep upward settling into saber hum
        freq = 72.0 + 185.0 * math.exp(-t * 7.0) + 32.0 * math.sin(t * 9.0) * math.exp(-t * 3.0)
        phase += 2 * math.pi * freq / SAMPLE_RATE
        hum_env = min(1.0, t / 0.08) * math.exp(-max(0.0, t - 0.32) * 3.2)
        hum = math.tanh((math.sin(phase) + 0.5 * math.sin(phase * 2.01) + 0.28 * math.sin(phase * 3.03)) * 1.8)
        samples.append(noise * 0.8 + hum * hum_env * 0.75)
    return lowpass_1p(samples, 0.42)


def gen_saber_retract():
    dur = 0.52
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(102)
    samples = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        p = t / dur
        freq = 128.0 * (1.0 - 0.68 * p * p)
        phase += 2 * math.pi * freq / SAMPLE_RATE
        env = (1.0 - p) ** 1.4
        hiss = (rng.random() * 2 - 1) * math.exp(-t * 12.0) * 0.35
        hum = math.tanh((math.sin(phase) + 0.45 * math.sin(phase * 2.0) + 0.2 * math.sin(phase * 3.0)) * 1.6)
        samples.append(hum * env * 0.8 + hiss)
    return lowpass_1p(samples, 0.35)


def gen_saber_swing(dur, f_lo, f_hi, seed):
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(seed)
    samples = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        p = t / dur
        bell = math.sin(math.pi * p) ** 1.45
        freq = f_lo + (f_hi - f_lo) * bell
        phase += 2 * math.pi * freq / SAMPLE_RATE
        # Doppler harmonic swell + airy plasma whoosh
        body = math.tanh((math.sin(phase) + 0.55 * math.sin(phase * 2.01) + 0.3 * math.sin(phase * 3.05)) * 1.9)
        whoosh = (rng.random() * 2 - 1) * bell * 0.18
        samples.append((body * 0.85 + whoosh) * bell)
    return lowpass_1p(samples, 0.28)


def gen_saber_clash_hit():
    dur = 0.42
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(201)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        crack = (rng.random() * 2 - 1) * math.exp(-t * 36.0) * 1.15
        fizz = (rng.random() * 2 - 1) * math.exp(-t * 9.5) * 0.45
        sizzle = (math.sin(2 * math.pi * 112.0 * t) + 0.6 * math.sin(2 * math.pi * 149.0 * t)) * math.exp(-t * 7.5)
        ring = math.sin(2 * math.pi * 880.0 * t) * math.exp(-t * 22.0) * 0.25
        samples.append(math.tanh((crack + fizz + sizzle * 0.7 + ring) * 1.8))
    return lowpass_1p(samples, 0.62)


def gen_saber_deflect(perfect=True):
    dur = 0.46 if perfect else 0.34
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(205 if perfect else 206)
    samples = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        # Iconic ricochet ping + electric plasma crack
        f_start = 2400.0 if perfect else 1450.0
        f_end = 420.0 if perfect else 260.0
        freq = f_end + (f_start - f_end) * math.exp(-t * 14.0)
        phase += 2 * math.pi * freq / SAMPLE_RATE
        ping = math.sin(phase) * math.exp(-t * 8.5) * (0.95 if perfect else 0.65)
        shimmer = math.sin(phase * 1.5) * math.exp(-t * 11.0) * (0.45 if perfect else 0.15)
        crack = (rng.random() * 2 - 1) * math.exp(-t * 28.0) * 0.9
        hum_kick = math.sin(2 * math.pi * 120.0 * t) * math.exp(-t * 10.0) * 0.4
        samples.append(math.tanh((ping + shimmer + crack + hum_kick) * 1.6))
    return lowpass_1p(samples, 0.72)


def gen_blaster(is_enemy=False):
    dur = 0.32 if not is_enemy else 0.28
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(301 if not is_enemy else 302)
    samples = []
    phase = 0.0
    f_hi = 1850.0 if not is_enemy else 1420.0
    f_lo = 135.0 if not is_enemy else 175.0
    for i in range(n):
        t = i / SAMPLE_RATE
        freq = f_lo + (f_hi - f_lo) * math.exp(-t * 24.0)
        phase += 2 * math.pi * freq / SAMPLE_RATE
        zap = math.sin(phase) * math.exp(-t * 10.5)
        twang = math.sin(phase * 2.02) * math.exp(-t * 18.0) * 0.45
        punch = (rng.random() * 2 - 1) * math.exp(-t * 48.0) * 0.65
        samples.append(math.tanh((zap + twang + punch) * 1.55))
    return lowpass_1p(samples, 0.68)


def gen_repeater_fire():
    """One shot of the machine gun: short and deep, so fifteen a second stay a rhythm and not a hiss."""
    n = int(SAMPLE_RATE * 0.19)
    rng = random.Random(305)
    samples, phase, low = [], 0.0, 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        phase += 2 * math.pi * (105.0 + 1150.0 * math.exp(-t * 46.0)) / SAMPLE_RATE
        zap = math.sin(phase) * math.exp(-t * 21.0)
        edge = math.copysign(1.0, math.sin(phase * 1.5)) * math.exp(-t * 62.0) * 0.30
        thump = math.sin(2 * math.pi * 74.0 * t) * math.exp(-t * 26.0) * 0.95
        low += 0.35 * ((rng.random() * 2 - 1) - low)
        crack = low * math.exp(-t * 75.0) * 1.5
        fade = min(1.0, (n - i) / 900.0)
        samples.append(math.tanh((zap + edge + thump + crack) * 1.7) * fade)
    return lowpass_1p(samples, 0.50)


def gen_repeater_spin_loop():
    """Motor and turning barrels at full speed; the game lowers the pitch while they spin up and down."""
    n = SAMPLE_RATE * 2
    rng = random.Random(306)
    samples, low = [], 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        tick = math.exp(-((t * 30.0) % 1.0) * 9.0)
        low += 0.12 * ((rng.random() * 2 - 1) - low)
        whine = math.sin(2 * math.pi * 320.0 * t + 0.6 * math.sin(2 * math.pi * 30.0 * t)) * 0.30 + math.sin(2 * math.pi * 640.0 * t) * 0.12 + math.sin(2 * math.pi * 960.0 * t) * 0.05
        samples.append(whine + math.sin(2 * math.pi * 60.0 * t) * 0.28 + low * (0.5 + tick * 1.1))
    return lowpass_1p(make_loop_seamless(samples, SAMPLE_RATE // 2), 0.42)


def gen_repeater_overheat():
    """Pressure valve: a clunk, then steam that dies away."""
    n = int(SAMPLE_RATE * 1.5)
    rng = random.Random(307)
    samples, low = [], 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        noise = rng.random() * 2 - 1
        low += 0.25 * (noise - low)
        steam = (noise - low) * min(1.0, t * 18.0) * math.exp(-t * 2.9) * (0.8 + 0.2 * math.sin(2 * math.pi * 17.0 * t))
        clunk = math.sin(2 * math.pi * 165.0 * t) * math.exp(-t * 32.0) + math.sin(2 * math.pi * 410.0 * t) * math.exp(-t * 45.0) * 0.5
        samples.append(math.tanh(steam * 0.9 + clunk * 1.1) * min(1.0, (n - i) / 4000.0))
    return lowpass_1p(samples, 0.62)


def gen_blaster_impact():
    dur = 0.26
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(310)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        boom = math.sin(2 * math.pi * (140.0 * math.exp(-t * 12.0) + 45.0) * t) * math.exp(-t * 14.0)
        spark = (rng.random() * 2 - 1) * math.exp(-t * 26.0)
        samples.append(math.tanh((boom * 0.9 + spark * 0.65) * 1.4))
    return lowpass_1p(samples, 0.48)


def gen_force_push():
    dur = 0.62
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(401)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        p = t / dur
        env = math.sin(math.pi * min(1.0, p * 1.3)) * math.exp(-t * 3.8)
        sub = math.sin(2 * math.pi * (115.0 * math.exp(-t * 5.0) + 36.0) * t) * 0.9
        air = (rng.random() * 2 - 1) * env * 0.85
        chord = (math.sin(2 * math.pi * 220.0 * t) + math.sin(2 * math.pi * 330.0 * t)) * env * 0.16
        samples.append(math.tanh((sub * env + air + chord) * 1.35))
    return lowpass_1p(samples, 0.26)


def gen_footstep_sand():
    dur = 0.16
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(501)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 24.0) * (1.0 - math.exp(-t * 180.0))
        grit = (rng.random() * 2 - 1) * env
        thud = math.sin(2 * math.pi * 88.0 * t) * math.exp(-t * 30.0) * 0.45
        samples.append(grit * 0.7 + thud)
    return lowpass_1p(samples, 0.30)


def gen_whoosh(dur, f_base, seed, harmonic=False):
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(seed)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        p = t / dur
        env = math.sin(math.pi * p) ** 1.35
        n_s = (rng.random() * 2 - 1) * env * 0.6
        tone = math.sin(2 * math.pi * (f_base + 140.0 * env) * t) * env * (0.42 if harmonic else 0.22)
        if harmonic:
            tone += math.sin(2 * math.pi * (f_base * 1.5 + 90.0 * env) * t) * env * 0.24
        samples.append(n_s + tone)
    return lowpass_1p(samples, 0.24)


def gen_jetpack_loop():
    dur = 2.0
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(601)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        roar = (rng.random() * 2 - 1) * 0.85
        rumble = math.sin(2 * math.pi * 62.0 * t) * 0.45 + math.sin(2 * math.pi * 93.0 * t) * 0.22
        flick = 0.88 + 0.12 * math.sin(2 * math.pi * 11.0 * t)
        samples.append(math.tanh((roar + rumble) * flick * 1.25))
    return lowpass_1p(make_loop_seamless(samples, 4096), 0.18)


def gen_grapple_fire():
    dur = 0.36
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(610)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        clank = math.sin(2 * math.pi * 680.0 * t) * math.exp(-t * 32.0) * 0.55
        zip_s = math.sin(2 * math.pi * (280.0 + 720.0 * (t / dur)) * t) * (1.0 - math.exp(-t * 35.0)) * math.exp(-t * 6.0) * 0.5
        noise = (rng.random() * 2 - 1) * math.exp(-t * 14.0) * 0.45
        samples.append(clank + zip_s + noise)
    return lowpass_1p(samples, 0.55)


def gen_mos_vespera_ambience():
    dur = 6.5
    n = int(SAMPLE_RATE * dur)
    rng = random.Random(701)
    samples = []
    for i in range(n):
        t = i / SAMPLE_RATE
        swell = 0.58 + 0.42 * math.sin(2 * math.pi * 0.3077 * t)
        wind = (rng.random() * 2 - 1) * swell * 0.6
        # Warm distant twin-sun canyon drone
        drone = math.sin(2 * math.pi * 73.4 * t) * 0.10 + math.sin(2 * math.pi * 110.0 * t) * 0.06
        samples.append(wind + drone)
    return lowpass_1p(make_loop_seamless(samples, 8192), 0.045)


def gen_cantina_groove():
    # Subtle modal desert-frontier cantina synth-oud groove (original melody, zero copyright)
    bpm = 112.0
    beat = 60.0 / bpm
    bars = 4
    dur = beat * 4 * bars
    n = int(SAMPLE_RATE * dur)
    samples = [0.0] * n
    # D Phrygian dominant notes (Hz)
    scale = [146.83, 155.56, 185.00, 196.00, 220.00, 233.08, 293.66]
    pattern = [0, 3, 2, 1, 0, 4, 3, 2, 5, 4, 3, 1, 0, 2, 3, 0]
    bass_pat = [0, 0, 4, 3, 0, 0, 1, 2]
    for step, note_idx in enumerate(pattern):
        start = int(step * beat * SAMPLE_RATE)
        freq = scale[note_idx]
        ln = int(beat * 0.72 * SAMPLE_RATE)
        for j in range(ln):
            idx = start + j
            if idx >= n:
                break
            lt = j / SAMPLE_RATE
            env = math.exp(-lt * 6.5) * (1.0 - math.exp(-lt * 120.0))
            tone = math.sin(2 * math.pi * freq * lt) + 0.35 * math.sin(2 * math.pi * freq * 2.0 * lt)
            samples[idx] += tone * env * 0.28
    for step, note_idx in enumerate(bass_pat):
        start = int(step * beat * 2.0 * SAMPLE_RATE)
        freq = scale[note_idx] * 0.5
        ln = int(beat * 1.6 * SAMPLE_RATE)
        for j in range(ln):
            idx = start + j
            if idx >= n:
                break
            lt = j / SAMPLE_RATE
            env = math.exp(-lt * 3.0) * (1.0 - math.exp(-lt * 80.0))
            samples[idx] += math.sin(2 * math.pi * freq * lt) * env * 0.32
    return lowpass_1p(make_loop_seamless(samples, 4096), 0.32)


def main():
    assets = {}
    wav_specs = {
        "saber_ignite.wav": gen_saber_ignite(),
        "saber_retract.wav": gen_saber_retract(),
        "saber_swing_1.wav": gen_saber_swing(0.42, 86.0, 152.0, 111),
        "saber_swing_2.wav": gen_saber_swing(0.44, 92.0, 166.0, 112),
        "saber_swing_heavy.wav": gen_saber_swing(0.62, 70.0, 148.0, 113),
        "saber_clash_hit.wav": gen_saber_clash_hit(),
        "saber_deflect_perfect.wav": gen_saber_deflect(True),
        "saber_deflect_block.wav": gen_saber_deflect(False),
        "blaster_fire.wav": gen_blaster(False),
        "blaster_enemy_fire.wav": gen_blaster(True),
        "repeater_fire.wav": gen_repeater_fire(),
        "repeater_overheat.wav": gen_repeater_overheat(),
        "blaster_impact.wav": gen_blaster_impact(),
        "force_push.wav": gen_force_push(),
        "footstep_sand.wav": gen_footstep_sand(),
        "jump_whoosh.wav": gen_whoosh(0.28, 120.0, 511, False),
        "force_double_jump.wav": gen_whoosh(0.42, 185.0, 512, True),
        "dodge_roll.wav": gen_whoosh(0.32, 95.0, 513, False),
        "grapple_fire.wav": gen_grapple_fire(),
    }
    ogg_specs = {
        "saber_hum_loop.ogg": gen_saber_hum_loop(),
        "repeater_spin_loop.ogg": gen_repeater_spin_loop(),
        "jetpack_loop.ogg": gen_jetpack_loop(),
        "mos_vespera_ambience.ogg": gen_mos_vespera_ambience(),
        "cantina_groove.ogg": gen_cantina_groove(),
    }

    for fname, samples in wav_specs.items():
        p = os.path.join(OUT_DIR, fname)
        write_wav(p, samples)
        assets[f"assets/audio/{fname}"] = {"source": "procedural_synthesis", "license": "CC0-1.0", "type": "sfx"}

    for fname, samples in ogg_specs.items():
        tmp = os.path.join(OUT_DIR, fname.replace(".ogg", "_tmp.wav"))
        out = os.path.join(OUT_DIR, fname)
        write_wav(tmp, samples)
        convert_to_ogg(tmp, out)
        assets[f"assets/audio/{fname}"] = {"source": "procedural_synthesis", "license": "CC0-1.0", "type": "loop"}

    manifest_path = os.path.abspath(os.path.join(OUT_DIR, "..", "art_manifest.json"))
    manifest = {"version": 1, "pipeline": "zero-cost-blender-5.3-mcp + procedural-cc0-audio", "assets": assets}
    with open(manifest_path, "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    print(f"Generated {len(wav_specs)} WAV + {len(ogg_specs)} OGG files into {OUT_DIR}")


if __name__ == "__main__":
    main()
