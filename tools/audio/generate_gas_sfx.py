"""Breathing through a gas mask and the hiss of an air post, made from filtered noise.
python tools/audio/generate_gas_sfx.py  ->  assets/audio/filter_breath.wav, valve_hiss.wav (22 kHz mono)"""
import numpy as np

from generate_fire_sfx import SR, noise, save, slow


def main():
    # One breath: air drawn in through the canisters, the valve clacks, out through the snout, a pause
    n = int(SR * 4.2)
    t = np.arange(n) / SR
    drawn = np.interp(t, [0, 0.15, 0.7, 1.35, 1.5, 4.2], [0, 0.45, 0.8, 0.55, 0, 0])
    out = np.interp(t, [0, 1.75, 1.9, 2.3, 3.3, 3.7, 4.2], [0, 0, 1.0, 0.75, 0.3, 0, 0])
    x = noise(n, 750, 2100, 0.5) * drawn + (0.9 * noise(n, 170, 700, 0.8) + 0.25 * noise(n, 1200, 2600, 0.3)) * out
    for at, hz in ((1.5, 310), (1.72, 240)):
        k = np.maximum(t - at, 0)
        x += 0.5 * np.sin(2 * np.pi * hz * k) * np.exp(-k * 70) * (t >= at)
    save("filter_breath", x, 0.7)
    n = int(SR * 2.5)
    t = np.arange(n) / SR
    edge = np.interp(t, [0, 0.04, 2.46, 2.5], [0, 1, 1, 0])
    save("valve_hiss", (noise(n, 1500, 5200, 0.25) * slow(n, 7, 0.7, 1.0) + 0.5 * noise(n, 120, 420, 0.8)) * edge, 0.6)


main()
