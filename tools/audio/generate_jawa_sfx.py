"""Jawa chatter and the sounds of their sandcrawler, made from scratch like the animal voices.
python tools/audio/generate_jawa_sfx.py  ->  assets/audio/creatures/jawa_*.wav, sandcrawler_*.wav (22 kHz mono)"""
import numpy as np

import generate_creature_sfx as g
from generate_creature_sfx import SR, band, curve, room, save, seq, voice

g.rng = np.random.default_rng(1138)
VOWELS = {"u": (420, 1050, 2900), "i": (380, 2900, 3800), "a": (1000, 1750, 3400), "o": (620, 1150, 3000), "e": (640, 2350, 3500)}


def say(text, pitch, each=0.085, last=2.4):
    """Syllables like 'u-ti-ni': an optional consonant and a vowel. Nasal, fast, with a squeak on the way up."""
    parts, t = [], 0.0
    syl = text.split("-")
    for k, s in enumerate(syl):
        v, c = s[-1], s[:-1]
        p = pitch[k % len(pitch)]
        sec = each * (last if k == len(syl) - 1 else 1.0)
        f = VOWELS[v]
        mouth = [(f[0], 120, 1.0), (f[1], 220, 0.75), (f[2], 380, 0.35), (1250, 160, 0.25)]
        x = voice(sec, [(0, p * 0.88), (.3, p * 1.08), (1, p * (0.80 if k == len(syl) - 1 else 0.97))], [(0, 0), (.12, 1), (.7, .8), (1, 0)], mouth, .12, .02, .12, 62)
        if c in ("t", "k", "p", "ch"):
            n = int(.028 * SR)
            click = band(g.rng.normal(0, 1, n), [(3600 if c in ("t", "ch") else 1700, 900, 1)]) * np.exp(-np.linspace(0, 6, n))
            parts.append((t, .5 * click / np.abs(click).max()))
            t += .034
        elif c in ("n", "m", "w", "b", "g", "l", "y"):
            x[:int(.022 * SR)] *= np.linspace(.15, 1, int(.022 * SR))
            t += .012
        parts.append((t, x))
        t += sec
    return seq([(a, x * (1 if len(x) > 800 else .5)) for a, x in parts])


def main():
    save("jawa_utinni", room(say("u-ti-ni", [420, 610, 690], .13, 3.2), .5, .22))
    save("jawa_chatter", room(say("o-ga-ta-bi-ku", [380, 430, 470, 410, 360], .075, 1.5), .2, .1))
    save("jawa_chatter2", room(say("ni-bu-ta-ya-me-ke", [470, 420, 500, 440, 400, 450], .07, 1.7), .2, .1))
    save("jawa_talk", room(seq([(0, say("m-bu-tu-ki-ba".replace("m-", ""), [340, 390, 430, 360], .08, 1.4)), (.55, say("o-mu-ti-ni", [400, 380, 520, 470], .08, 2.0))]), .2, .1))
    save("jawa_yelp", room(voice(.42, [(0, 520), (.18, 1150), (.6, 800), (1, 430)], [(0, 0), (.07, 1), (.5, .7), (1, 0)], [(900, 220, 1), (2300, 420, .7), (3600, 700, .3)], .22, .03, .15, 60), .25, .12))
    save("jawa_ya", room(say("yi-ya-ya", [560, 640, 600], .11, 1.8), .3, .15))
    # Ion blaster: a falling buzz with a crackle
    n = int(.42 * SR)
    f = curve(n, [(0, 1900), (.15, 900), (1, 130)])
    buzz = np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * np.cumsum(f * 0.071) / SR)))
    save("jawa_ion", room(band(buzz + .5 * g.rng.normal(0, 1, n), [(700, 400, 1), (2400, 900, .6)]) * curve(n, [(0, 0), (.02, 1), (.3, .6), (1, 0)]), .25, .15))

    # Engine: 4 s that close into a loop: every part has a whole number of beats in it
    n = 4 * SR
    t = np.arange(n) / SR
    beat = (t * 6.5) % 1
    thump = np.exp(-beat * 7) * np.sin(2 * np.pi * 46 * (beat / 6.5))
    hum = sum(a * np.sin(2 * np.pi * hz * t + p) for hz, a, p in ((39, .5, 0), (52, .35, 1), (78, .30, 2), (117.25, .16, .5), (156, .10, 1.5), (234.5, .05, 2.5)))
    hum *= 1 + .25 * np.sin(2 * np.pi * 3.25 * t)
    noise = np.fft.irfft(np.fft.rfft(g.rng.normal(0, 1, n)) * (1 / (1 + (np.fft.rfftfreq(n, 1 / SR) / 420) ** 2)), n)
    clank = np.zeros(n)
    for i in range(16):         # the treads
        at = int(i * n / 16)
        m = int(.16 * SR)
        k = np.exp(-np.linspace(0, 9, m)) * sum(np.sin(2 * np.pi * hz * np.arange(m) / SR) for hz in (310 + 40 * (i % 3), 740 - 30 * (i % 2), 1290))
        clank[np.arange(at, at + m) % n] += k
    x = 1.5 * thump + .9 * hum + .30 * noise / noise.std() * (0.8 + 0.2 * np.sin(2 * np.pi * 6.5 * t)) + .10 * clank
    with_end = x / np.abs(x).max() * .85
    import wave, os
    with wave.open(os.path.join(g.OUT, "sandcrawler_engine.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((with_end * 32767).astype("<i2").tobytes())

    horn = lambda hz, s: voice(s, [(0, hz * .94), (.08, hz), (.92, hz), (1, hz * .9)], [(0, 0), (.06, 1), (.9, .95), (1, 0)], [(240, 90, 1), (520, 140, .8), (1100, 300, .35)], .12, .006)
    two = lambda s: horn(92, s) + horn(116, s)
    save("sandcrawler_horn", room(seq([(0, two(.5)), (.68, two(1.5))]), 1.4, .4))
    # Ramp: hydraulics, chain, and the thud at the end
    n = int(2.2 * SR)
    whine = np.sin(2 * np.pi * np.cumsum(curve(n, [(0, 120), (.1, 290), (.85, 250), (1, 90)])) / SR) * .5 + band(g.rng.normal(0, 1, n), [(900, 500, 1), (3000, 1200, .5)]) * .12
    whine *= curve(n, [(0, 0), (.05, 1), (.9, .9), (1, 0)])
    out = np.zeros(int(2.9 * SR))
    out[:n] += whine / np.abs(whine).max() * .5
    for i in range(20):
        m = int(.05 * SR)
        at = int((.06 + i * .105) * SR)
        out[at:at + m] += .30 * np.exp(-np.linspace(0, 8, m)) * band(g.rng.normal(0, 1, m), [(1800, 600, 1), (3900, 900, .6)]) * 2
    m = int(.5 * SR)
    at = int(2.15 * SR)
    out[at:at + m] += np.exp(-np.linspace(0, 9, m)) * (np.sin(2 * np.pi * 55 * np.arange(m) / SR) + .25 * g.rng.normal(0, 1, m))
    save("sandcrawler_ramp", room(out, .5, .2))
    save("sandcrawler_rummage", sum_rummage())


def sum_rummage():
    """Somebody digging in a bin of metal parts."""
    out = np.zeros(int(1.5 * SR))
    for i in range(26):
        m = int(g.rng.uniform(.03, .14) * SR)
        at = int(g.rng.uniform(0, 1.3) * SR)
        m = min(m, len(out) - at)
        hz = g.rng.uniform(700, 3600)
        tt = np.arange(m) / SR
        out[at:at + m] += g.rng.uniform(.2, 1) * np.exp(-np.linspace(0, 7, m)) * (np.sin(2 * np.pi * hz * tt) + .6 * np.sin(2 * np.pi * hz * 1.47 * tt) + .5 * g.rng.normal(0, 1, m))
    return room(out, .15, .1)


main()
