"""Fire on a hero and lava fountains, made from filtered noise.
python tools/audio/generate_fire_sfx.py  ->  assets/audio/fire_burning.wav (loops), lava_fountain.wav, lava_rumble.wav (22 kHz mono)"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")
rng = np.random.default_rng(31)


def noise(n, lo, hi, tilt=1.0):
    """Looping noise between lo and hi Hz, louder towards the low end with a higher tilt."""
    f = np.fft.rfftfreq(n, 1 / SR)
    s = np.fft.rfft(rng.normal(0, 1, n)) * (f > lo) * np.exp(-np.maximum(f - hi, 0) / (hi * 0.35)) / np.maximum(f, lo) ** tilt
    x = np.fft.irfft(s, n)
    return x / np.abs(x).max()


def slow(n, hz, lo, hi):
    x = noise(n, 0.2, hz, 0.3)
    return lo + (hi - lo) * (0.5 + 0.5 * x)


def pops(n, count, lo_hz, hi_hz, ms):
    """Crackle: short ringing clicks, wrapped round the end so that the sound loops."""
    out = np.zeros(n)
    for _ in range(count):
        m = int(SR * ms / 1000 * rng.uniform(0.4, 1.6))
        t = np.arange(m) / SR
        x = np.sin(2 * np.pi * rng.uniform(lo_hz, hi_hz) * t + rng.uniform(0, 6)) * rng.normal(0, 1, m) * np.exp(-t * 7000 / ms)
        out[(int(rng.uniform(0, n)) + np.arange(m)) % n] += x * rng.uniform(0.15, 1) ** 2
    return out / np.abs(out).max()


def save(name, x, peak=0.85):
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def main():
    n = SR * 3
    save("fire_burning", noise(n, 60, 420, 0.9) * slow(n, 9, 0.35, 1.0) + 0.25 * noise(n, 900, 3800, 0.4) * slow(n, 14, 0.1, 1.0) + 0.55 * pops(n, 120, 700, 3600, 9), 0.7)
    n = int(SR * 9.0)  # burst, roar, and the last clots falling back
    t = np.arange(n) / SR
    roar = np.interp(t, [0, 0.10, 0.7, 5.8, 7.6, 9.0], [0, 1, 0.72, 0.62, 0.16, 0])
    boom = np.sin(2 * np.pi * np.cumsum(30 + 46 * np.exp(-t * 6)) / SR) * np.exp(-t * 2.6)
    body = noise(n, 32, 190, 1.0) * slow(n, 3.5, 0.45, 1.0) + 0.5 * noise(n, 260, 1500, 0.7) * slow(n, 6, 0.25, 1.0)
    save("lava_fountain", body * roar + 0.8 * boom + 0.34 * pops(n, 150, 110, 480, 60) * np.interp(t, [0, 0.8, 3, 8, 9], [0, 0.5, 1, 1, 0]))
    n = int(SR * 3.4)  # the ground before it: bubbling that swells
    t = np.arange(n) / SR
    save("lava_rumble", (noise(n, 26, 90, 0.8) + 0.7 * pops(n, 46, 70, 190, 110)) * np.interp(t, [0, 2.6, 3.2, 3.4], [0.05, 0.8, 1, 0]), 0.75)


if __name__ == "__main__":
    main()
