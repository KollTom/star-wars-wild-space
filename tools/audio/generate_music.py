"""
Original Hytale-inspired orchestral / frontier soundtrack composer (CC0 procedural synthesis).
Generates 5 lush seamless-loop stereo OGG tracks into assets/audio/:
  - music_main_menu.ogg   (warm adventure overture: harp arpeggios, flute/horn melody, lush strings)
  - music_kessara.ogg     (sunlit desert frontier: plucked oud/harp, breathy flute, frame drum)
  - music_ignis.ogg       (volcanic foundry: deep cello ostinato, brass fifths, distant forge bell)
  - music_virelia.ogg     (misty sanctuary moon: celesta/harp chimes, airy flute, shimmer pad)
  - music_space.ogg       (wild space orbit: soaring harmonic strings, warm horn fifths)
"""
import math
import os
import subprocess
import wave
import numpy as np

SR = 44100
OUT_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio"))
FFMPEG = r"C:\StandalonePrograms\ffmpeg-master-latest-win64-gpl-shared\bin\ffmpeg.exe"
os.makedirs(OUT_DIR, exist_ok=True)


def midi_to_hz(m):
    return 440.0 * (2.0 ** ((m - 69.0) / 12.0))


def add_stereo(mix_l, mix_r, start_s, mono, pan=0.0, gain=1.0):
    i0 = int(start_s * SR)
    n = len(mono)
    if i0 >= len(mix_l) or n == 0:
        return
    # Wrap cleanly so loop tails bleed seamlessly into the start!
    angle = (pan * 0.5 + 0.5) * (math.pi * 0.5)
    gl = math.cos(angle) * gain
    gr = math.sin(angle) * gain
    idx = (np.arange(n) + i0) % len(mix_l)
    np.add.at(mix_l, idx, mono * gl)
    np.add.at(mix_r, idx, mono * gr)


def synth_harp(freq, dur, vel=0.55):
    t = np.linspace(0, dur, int(SR * dur), endpoint=False, dtype=np.float32)
    env = np.minimum(1.0, t / 0.008) * np.exp(-t * (2.2 + freq / 700.0))
    sig = (
        0.58 * np.sin(2 * math.pi * freq * t)
        + 0.25 * np.sin(4 * math.pi * freq * t) * np.exp(-t * 4.5)
        + 0.11 * np.sin(6 * math.pi * freq * t) * np.exp(-t * 7.0)
        + 0.05 * np.sin(8 * math.pi * freq * t) * np.exp(-t * 9.5)
    )
    return sig * env * vel


def synth_flute(freq, dur, vel=0.42):
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False, dtype=np.float32)
    att = np.minimum(1.0, t / 0.11)
    rel = np.minimum(1.0, (dur - t) / 0.18)
    env = np.clip(att * rel, 0.0, 1.0)
    vib = 1.0 + 0.006 * np.sin(2 * math.pi * 5.1 * t) * np.clip((t - 0.15) / 0.35, 0.0, 1.0)
    phase = 2 * math.pi * np.cumsum(freq * vib) / SR
    rng = np.random.default_rng(int(freq * 13))
    breath = rng.normal(0.0, 0.028, n).astype(np.float32)
    # Soften breath noise with quick moving average
    k = np.ones(12, dtype=np.float32) / 12.0
    breath = np.convolve(breath, k, mode="same")
    sig = 0.72 * np.sin(phase) + 0.18 * np.sin(2 * phase) + 0.06 * np.sin(3 * phase) + breath
    return sig * env * vel


def synth_pad_note(freq, dur, vel=0.22, brightness=0.35):
    t = np.linspace(0, dur, int(SR * dur), endpoint=False, dtype=np.float32)
    att = np.minimum(1.0, t / 0.65)
    rel = np.minimum(1.0, (dur - t) / 0.90)
    env = np.clip(att * rel, 0.0, 1.0)
    # Slight stereo chorus detune for warm orchestral string ensemble feel
    s1 = np.sin(2 * math.pi * freq * 0.998 * t) + brightness * 0.35 * np.sin(4 * math.pi * freq * 0.999 * t)
    s2 = np.sin(2 * math.pi * freq * 1.002 * t) + brightness * 0.25 * np.sin(6 * math.pi * freq * 1.001 * t)
    return 0.5 * (s1 + s2) * env * vel


def synth_horn(freq, dur, vel=0.32):
    t = np.linspace(0, dur, int(SR * dur), endpoint=False, dtype=np.float32)
    att = np.minimum(1.0, t / 0.18)
    rel = np.minimum(1.0, (dur - t) / 0.25)
    env = np.clip(att * rel, 0.0, 1.0)
    bloom = 0.4 + 0.6 * np.minimum(1.0, t / 0.45)
    sig = (
        0.52 * np.sin(2 * math.pi * freq * t)
        + 0.30 * bloom * np.sin(4 * math.pi * freq * t)
        + 0.15 * bloom * np.sin(6 * math.pi * freq * t)
        + 0.06 * bloom * np.sin(8 * math.pi * freq * t)
    )
    return sig * env * vel


def synth_frame_drum(dur=0.35, base_hz=88.0, vel=0.32):
    t = np.linspace(0, dur, int(SR * dur), endpoint=False, dtype=np.float32)
    f = base_hz * (1.0 + 0.9 * np.exp(-t * 28.0))
    phase = 2 * math.pi * np.cumsum(f) / SR
    body = np.sin(phase) * np.exp(-t * 11.5)
    return body * vel


def synth_bell(freq, dur=3.8, vel=0.22):
    t = np.linspace(0, dur, int(SR * dur), endpoint=False, dtype=np.float32)
    sig = (
        0.55 * np.sin(2 * math.pi * freq * t) * np.exp(-t * 1.1)
        + 0.26 * np.sin(2 * math.pi * freq * 2.01 * t) * np.exp(-t * 2.0)
        + 0.14 * np.sin(2 * math.pi * freq * 2.98 * t) * np.exp(-t * 3.2)
    )
    return sig * vel


def apply_schroeder_reverb(left, right, wet=0.28):
    # Lightweight multi-tap stereo comb reverb wrapped circularly for seamless loops!
    delays_l = [1553, 2111, 2803, 3517]
    delays_r = [1667, 2239, 2909, 3671]
    gains = [0.42, 0.36, 0.30, 0.24]
    rl = np.zeros_like(left)
    rr = np.zeros_like(right)
    for d, g in zip(delays_l, gains):
        rl += np.roll(left, d) * g + np.roll(left, d * 2) * (g * 0.45)
    for d, g in zip(delays_r, gains):
        rr += np.roll(right, d) * g + np.roll(right, d * 2) * (g * 0.45)
    # Cross-feed lightly for wide concert hall image
    out_l = left * (1.0 - wet * 0.5) + (rl * 0.72 + rr * 0.28) * wet
    out_r = right * (1.0 - wet * 0.5) + (rr * 0.72 + rl * 0.28) * wet
    return out_l, out_r


def save_ogg(name, left, right):
    # Gentle warm soft-limiter + normalize to -2.5 dBFS peak
    stereo = np.stack([left, right], axis=1)
    peak = float(np.max(np.abs(stereo))) + 1e-6
    stereo = np.tanh(stereo / peak * 1.18) * 0.72
    pcm = np.clip(stereo * 32767.0, -32768, 32767).astype(np.int16)
    wav_path = os.path.join(OUT_DIR, name + ".tmp.wav")
    ogg_path = os.path.join(OUT_DIR, name + ".ogg")
    with wave.open(wav_path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())
    subprocess.run(
        [FFMPEG, "-y", "-i", wav_path, "-c:a", "libvorbis", "-q:a", "4", ogg_path],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    os.remove(wav_path)
    print(f"wrote {ogg_path} ({os.path.getsize(ogg_path) // 1024} KB)")


def build_main_menu():
    # D major / B minor Hytale-style wonder & adventure overture (32s, 8 chords x 4s)
    dur = 32.0
    n = int(SR * dur)
    ml = np.zeros(n, dtype=np.float32)
    mr = np.zeros(n, dtype=np.float32)
    chords = [
        [50, 57, 62, 66],  # Dmaj
        [47, 54, 59, 62],  # Bm
        [43, 50, 55, 59],  # Gmaj
        [45, 52, 57, 61],  # Amaj
        [50, 57, 62, 69],  # Dmaj add
        [42, 49, 54, 57],  # F#m
        [43, 50, 55, 62],  # Gmaj
        [45, 52, 57, 64],  # Asus->A
    ]
    for ci, ch in enumerate(chords):
        t0 = ci * 4.0
        for j, m in enumerate(ch):
            pan = (j - 1.5) * 0.35
            add_stereo(ml, mr, t0, synth_pad_note(midi_to_hz(m), 4.6, 0.14, 0.32), pan)
        # Flowing harp arpeggios
        pat = [0, 1, 2, 3, 2, 1, 2, 3]
        for s_i, idx in enumerate(pat):
            m = ch[idx] + (12 if s_i >= 4 else 0)
            add_stereo(ml, mr, t0 + s_i * 0.5, synth_harp(midi_to_hz(m), 2.1, 0.28), (s_i % 2 * 2 - 1) * 0.38)
    # Noble soaring flute/horn melody
    melody = [
        (0.5, 74, 1.8), (2.5, 76, 1.3), (4.0, 78, 2.2), (6.5, 74, 1.4),
        (8.0, 71, 2.0), (10.0, 74, 1.8), (12.0, 73, 2.4), (14.5, 69, 1.4),
        (16.0, 74, 1.8), (18.0, 78, 1.9), (20.0, 81, 2.3), (22.5, 78, 1.4),
        (24.0, 79, 1.8), (26.0, 76, 1.8), (28.0, 74, 2.2), (30.5, 73, 1.4),
    ]
    for t0, m, d in melody:
        add_stereo(ml, mr, t0, synth_flute(midi_to_hz(m), d, 0.28), 0.14)
        add_stereo(ml, mr, t0, synth_horn(midi_to_hz(m - 12), d, 0.13), -0.22)
    ml, mr = apply_schroeder_reverb(ml, mr, 0.34)
    save_ogg("music_main_menu", ml, mr)


def build_kessara():
    # D Hijaz / Dorian desert frontier — warm sunlit canyon vibe
    dur = 32.0
    n = int(SR * dur)
    ml = np.zeros(n, dtype=np.float32)
    mr = np.zeros(n, dtype=np.float32)
    chords = [
        [50, 57, 62], [48, 55, 60], [46, 53, 58], [45, 52, 57],
        [50, 57, 62], [53, 60, 65], [48, 55, 60], [45, 52, 57],
    ]
    for ci, ch in enumerate(chords):
        t0 = ci * 4.0
        for j, m in enumerate(ch):
            add_stereo(ml, mr, t0, synth_pad_note(midi_to_hz(m), 4.5, 0.13, 0.22), (j - 1) * 0.45)
        for s_i in range(8):
            m = ch[s_i % len(ch)] + (12 if s_i % 3 == 0 else 0)
            add_stereo(ml, mr, t0 + s_i * 0.5, synth_harp(midi_to_hz(m), 1.6, 0.24), -0.35 if s_i % 2 == 0 else 0.35)
        # Soft hand drum pulse
        add_stereo(ml, mr, t0, synth_frame_drum(0.42, 76.0, 0.20), -0.1)
        add_stereo(ml, mr, t0 + 1.5, synth_frame_drum(0.28, 122.0, 0.11), 0.18)
        add_stereo(ml, mr, t0 + 2.5, synth_frame_drum(0.32, 82.0, 0.16), -0.12)
    mel = [
        (1.0, 74, 1.5), (2.6, 75, 1.2), (4.0, 79, 2.2), (6.5, 77, 1.2),
        (9.0, 74, 1.8), (11.0, 72, 1.2), (12.5, 74, 2.8),
        (17.0, 74, 1.6), (19.0, 77, 1.8), (21.0, 81, 2.1), (23.5, 79, 1.4),
        (25.5, 77, 1.6), (27.5, 74, 2.0), (29.8, 72, 1.6),
    ]
    for t0, m, d in mel:
        add_stereo(ml, mr, t0, synth_flute(midi_to_hz(m), d, 0.25), 0.2)
    ml, mr = apply_schroeder_reverb(ml, mr, 0.30)
    save_ogg("music_kessara", ml, mr)


def build_ignis():
    # C minor brooding volcanic forge — cello ostinato & brass fifths
    dur = 32.0
    n = int(SR * dur)
    ml = np.zeros(n, dtype=np.float32)
    mr = np.zeros(n, dtype=np.float32)
    chords = [
        [36, 43, 48], [39, 46, 51], [32, 39, 44], [34, 41, 46],
        [36, 43, 48], [37, 44, 49], [32, 39, 44], [31, 38, 43],
    ]
    for ci, ch in enumerate(chords):
        t0 = ci * 4.0
        for j, m in enumerate(ch):
            add_stereo(ml, mr, t0, synth_pad_note(midi_to_hz(m), 4.6, 0.16, 0.42), (j - 1) * 0.4)
        add_stereo(ml, mr, t0, synth_horn(midi_to_hz(ch[0] + 12), 3.2, 0.20), -0.25)
        add_stereo(ml, mr, t0 + 0.5, synth_horn(midi_to_hz(ch[1] + 12), 2.8, 0.15), 0.25)
        for s_i in range(4):
            add_stereo(ml, mr, t0 + s_i * 1.0, synth_frame_drum(0.45, 58.0, 0.24 if s_i % 2 == 0 else 0.14), 0.0)
        if ci % 2 == 0:
            add_stereo(ml, mr, t0 + 1.0, synth_bell(midi_to_hz(ch[2] + 24), 4.2, 0.14), 0.42)
    ml, mr = apply_schroeder_reverb(ml, mr, 0.36)
    save_ogg("music_ignis", ml, mr)


def build_virelia():
    # A minor / F lydian misty sanctuary moon — celesta chimes & airy flute
    dur = 32.0
    n = int(SR * dur)
    ml = np.zeros(n, dtype=np.float32)
    mr = np.zeros(n, dtype=np.float32)
    chords = [
        [57, 64, 69, 72], [53, 60, 65, 69], [55, 62, 67, 71], [52, 59, 64, 67],
        [57, 64, 69, 76], [53, 60, 65, 72], [50, 57, 62, 65], [52, 59, 64, 71],
    ]
    for ci, ch in enumerate(chords):
        t0 = ci * 4.0
        for j, m in enumerate(ch):
            add_stereo(ml, mr, t0, synth_pad_note(midi_to_hz(m - 12), 4.8, 0.13, 0.20), (j - 1.5) * 0.35)
        for s_i in range(6):
            m = ch[s_i % len(ch)] + (12 if s_i % 2 == 1 else 0)
            add_stereo(ml, mr, t0 + s_i * 0.66, synth_harp(midi_to_hz(m), 2.8, 0.21), (s_i % 2 * 2 - 1) * 0.48)
        if ci % 2 == 1:
            add_stereo(ml, mr, t0 + 0.5, synth_bell(midi_to_hz(ch[3] + 12), 4.2, 0.11), -0.35)
    mel = [
        (0.5, 76, 2.2), (3.0, 79, 1.5), (4.8, 81, 2.4), (8.0, 76, 2.2),
        (12.0, 74, 2.6), (16.5, 76, 2.0), (19.0, 81, 2.2), (21.8, 83, 2.0),
        (24.5, 79, 2.2), (27.5, 76, 2.8),
    ]
    for t0, m, d in mel:
        add_stereo(ml, mr, t0, synth_flute(midi_to_hz(m), d, 0.24), 0.18)
    ml, mr = apply_schroeder_reverb(ml, mr, 0.40)
    save_ogg("music_virelia", ml, mr)


def build_space():
    # Deep ambient celestial Wild Space orbit
    dur = 32.0
    n = int(SR * dur)
    ml = np.zeros(n, dtype=np.float32)
    mr = np.zeros(n, dtype=np.float32)
    chords = [
        [45, 52, 57, 64], [41, 48, 53, 60], [43, 50, 55, 62], [48, 55, 60, 67],
    ]
    for ci, ch in enumerate(chords):
        t0 = ci * 8.0
        for j, m in enumerate(ch):
            add_stereo(ml, mr, t0, synth_pad_note(midi_to_hz(m), 8.6, 0.14, 0.26), (j - 1.5) * 0.48)
        add_stereo(ml, mr, t0 + 1.0, synth_horn(midi_to_hz(ch[0] + 12), 5.5, 0.14), -0.2)
        add_stereo(ml, mr, t0 + 3.5, synth_bell(midi_to_hz(ch[3] + 12), 5.0, 0.10), 0.42)
        add_stereo(ml, mr, t0 + 5.5, synth_bell(midi_to_hz(ch[2] + 24), 4.5, 0.08), -0.38)
    ml, mr = apply_schroeder_reverb(ml, mr, 0.44)
    save_ogg("music_space", ml, mr)


if __name__ == "__main__":
    build_main_menu()
    build_kessara()
    build_ignis()
    build_virelia()
    build_space()
