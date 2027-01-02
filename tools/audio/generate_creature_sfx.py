"""Animal voices, made from scratch: a buzzing throat (sawtooth with jitter) through mouth resonances, plus breath.
python tools/audio/generate_creature_sfx.py  ->  assets/audio/creatures/*.wav (22 kHz mono)"""
import os
import wave

import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "creatures")
rng = np.random.default_rng(7)


def curve(n, pts):
    x = np.linspace(0, 1, n)
    return np.interp(x, [p[0] for p in pts], [p[1] for p in pts])


def band(x, freqs):
    """Sum of resonances [(hz, width, gain)] applied in the frequency domain."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    shape = sum(g / (1 + ((f - c) / w) ** 2) for c, w, g in freqs)
    return np.fft.irfft(np.fft.rfft(x) * shape, len(x))


def voice(sec, pitch, loud, mouth, breath=0.15, jitter=0.02, rasp=0.0, rasp_hz=28.0):
    n = int(sec * SR)
    wob = np.convolve(rng.normal(0, 1, n + 400), np.ones(400) / 20.0, "same")[:n] * jitter
    f0 = curve(n, pitch) * (1 + wob)
    ph = np.cumsum(f0) / SR
    saw = 2 * (ph % 1) - 1
    if rasp:
        saw *= 1 - rasp * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(rasp_hz * (1 + 4 * wob)) / SR)))
    x = band(saw + breath * rng.normal(0, 1, n), mouth)
    return x * curve(n, loud)


def room(x, sec=0.35, amount=0.18):
    """A little open-air tail."""
    tail = rng.normal(0, 1, int(sec * SR)) * np.exp(-np.linspace(0, 7, int(sec * SR)))
    n = len(x) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(tail, n), n)
    dry = np.pad(x, (0, len(tail)))
    return dry / np.abs(dry).max() + amount * wet / np.abs(wet).max()


def save(name, x):
    x = x / np.abs(x).max() * 0.85
    x[-300:] *= np.linspace(1, 0, 300)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def seq(parts):
    n = max(int(t * SR) + len(x) for t, x in parts)
    out = np.zeros(n)
    for t, x in parts:
        out[int(t * SR):int(t * SR) + len(x)] += x / np.abs(x).max()
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    chest = [(150, 60, 1.0), (330, 80, 0.7), (700, 150, 0.28), (1500, 400, 0.08)]
    save("bantha_call", room(voice(2.3, [(0, 62), (.25, 84), (.6, 78), (1, 52)], [(0, 0), (.15, 1), (.6, .8), (1, 0)], chest, .2, .03, .35, 24)))
    save("bantha_bellow", room(voice(1.5, [(0, 85), (.2, 150), (.6, 128), (1, 70)], [(0, 0), (.08, 1), (.6, .9), (1, 0)],
                                     [(260, 90, 1), (620, 140, .8), (1300, 300, .35)], .35, .04, .4, 34)))
    small = [(2400, 500, 1), (3900, 800, .7), (6000, 1200, .3)]
    chirp = lambda a, b, s: voice(s, [(0, a), (.4, b), (1, a * .8)], [(0, 0), (.15, 1), (1, 0)], small, .06, .01)
    save("scurrier_chatter", seq([(0, chirp(900, 1300, .07)), (.10, chirp(1000, 1500, .06)), (.19, chirp(850, 1200, .08)), (.36, chirp(1100, 1700, .06)), (.45, chirp(950, 1300, .07))]))
    save("scurrier_alarm", room(seq([(0, chirp(1500, 2700, .16)), (.22, chirp(1500, 2600, .14))]), .15, .1))
    throat = [(210, 80, 1), (520, 130, .8), (1100, 260, .4), (2300, 600, .15)]
    save("massiff_growl", voice(1.9, [(0, 58), (.4, 70), (.8, 64), (1, 50)], [(0, 0), (.2, .8), (.7, 1), (1, 0)], throat, .5, .06, .75, 26))
    bark = lambda s, p: voice(s, [(0, p * .8), (.15, p * 1.5), (1, p * .6)], [(0, 0), (.06, 1), (.4, .6), (1, 0)], [(480, 140, 1), (1000, 260, .9), (2200, 500, .4)], .6, .05, .5, 60)
    save("massiff_bark", room(seq([(0, bark(.24, 150)), (.30, bark(.28, 135))]), .25, .12))
    save("massiff_yelp", room(voice(.5, [(0, 420), (.2, 900), (.6, 640), (1, 330)], [(0, 0), (.07, 1), (.5, .6), (1, 0)], [(900, 250, 1), (1900, 400, .7), (3300, 700, .3)], .2, .02), .2, .1))

    deep = [(95, 40, 1), (210, 70, .9), (480, 130, .45), (1100, 300, .18)]
    save("cindermaw_call", room(voice(2.4, [(0, 38), (.3, 52), (.7, 46), (1, 32)], [(0, 0), (.2, .8), (.65, 1), (1, 0)], deep, .45, .05, .6, 19), .5, .22))
    save("cindermaw_roar", room(voice(1.7, [(0, 60), (.18, 118), (.55, 96), (1, 44)], [(0, 0), (.06, 1), (.6, .9), (1, 0)], [(190, 80, 1), (520, 140, .9), (1250, 320, .5), (2600, 700, .15)], .7, .05, .6, 30), .5, .22))
    n = int(.62 * SR)  # two fingers in the mouth: up, a gap, up and down
    note = curve(n, [(0, 1500), (.3, 2350), (.42, 1700), (.7, 2700), (1, 1900)])
    save("animal_whistle", room(np.sin(2 * np.pi * np.cumsum(note) / SR) * curve(n, [(0, 0), (.05, 1), (.3, .8), (.36, 0), (.42, 0), (.48, 1), (.85, .8), (1, 0)]) + .04 * band(rng.normal(0, 1, n), [(2400, 900, 1)]), .4, .15))
    n = int(.75 * SR)  # lava leaving the throat: a wet hiss that falls
    hiss = band(rng.normal(0, 1, n), [(420, 200, 1), (1500, 700, .6), (4200, 1500, .25)]) * curve(n, [(0, 0), (.05, 1), (.35, .5), (1, 0)])
    save("cindermaw_spit", room(hiss + .5 * np.abs(hiss).max() * np.sin(2 * np.pi * np.cumsum(curve(n, [(0, 190), (.3, 80), (1, 45)])) / SR) * curve(n, [(0, 0), (.04, 1), (.4, .3), (1, 0)]), .3, .15))
    # New voices go to the end, so that the random breath of the old ones stays the same
    reed = [(880, 180, 1), (1750, 320, .7), (3100, 700, .3)]
    save("ashwing_call", room(seq([(0, voice(.9, [(0, 520), (.25, 830), (.7, 700), (1, 410)], [(0, 0), (.12, 1), (.6, .7), (1, 0)], reed, .16, .015, .2, 40)), (.95, voice(.5, [(0, 600), (.3, 760), (1, 430)], [(0, 0), (.2, .6), (1, 0)], reed, .16, .015, .2, 40))]), .8, .4))
    save("ashwing_screech", room(voice(.85, [(0, 700), (.12, 1500), (.5, 1320), (1, 760)], [(0, 0), (.05, 1), (.6, .85), (1, 0)], [(1500, 350, 1), (2900, 600, .8), (4600, 900, .4)], .5, .03, .5, 55), .6, .3))
    snuff = lambda a, s: voice(s, [(0, a), (.3, a * 1.35), (1, a * .7)], [(0, 0), (.2, 1), (1, 0)], [(1100, 300, 1), (2100, 500, .7), (3800, 900, .3)], .55, .03, .4, 70)
    save("slagback_chitter", seq([(0, snuff(420, .09)), (.13, snuff(470, .07)), (.23, snuff(400, .10)), (.44, snuff(520, .08)), (.55, snuff(450, .12))]))
    save("slagback_squeak", room(voice(.32, [(0, 620), (.3, 1150), (1, 540)], [(0, 0), (.1, 1), (.5, .7), (1, 0)], [(1300, 300, 1), (2600, 500, .7)], .35, .03, .3, 80), .15, .1))
    n = int(1.9 * SR)  # a crystal of Virelia that somebody touched: glass partials, each dying at its own speed
    t = np.arange(n) / SR
    chime = sum(a * np.exp(-t * d) * np.sin(2 * np.pi * f * t) for f, a, d in [(523.3, 1, 2.2), (525.1, .5, 2.0), (1046.5, .45, 3.4), (1444, .22, 5), (2826, .16, 8), (4673, .06, 14)])
    save("../crystal_chime", room(chime * curve(n, [(0, 0), (.004, 1), (1, 1)]), .7, .3))

    # --- Virelia ---
    hollow = [(430, 110, 1), (860, 160, .5), (1700, 350, .22), (3000, 700, .08)]
    n = int(2.1 * SR)  # the stag: a throat sound that climbs into a flute-like whistle
    note = curve(n, [(0, 210), (.18, 330), (.34, 620), (.62, 690), (.8, 560), (1, 260)])
    flute = np.sin(2 * np.pi * np.cumsum(note * 2) / SR) * curve(n, [(0, 0), (.25, .1), (.4, 1), (.7, .8), (1, 0)])
    low = voice(2.1, [(0, 105), (.18, 165), (.34, 205), (.8, 180), (1, 90)], [(0, 0), (.12, 1), (.4, .6), (1, 0)], hollow, .25, .012, .1, 30)
    save("lanternhart_call", room(low / np.abs(low).max() + .55 * flute, .9, .4))
    cough = lambda s, p: voice(s, [(0, p), (.2, p * 1.7), (1, p * .7)], [(0, 0), (.05, 1), (.3, .6), (1, 0)], [(620, 180, 1), (1300, 300, .8), (2600, 600, .3)], .7, .03, .35, 60)
    save("lanternhart_alarm", room(seq([(0, cough(.26, 210)), (.42, cough(.22, 190))]), .5, .3))
    save("lanternhart_hurt", room(voice(1.0, [(0, 260), (.15, 540), (.6, 430), (1, 190)], [(0, 0), (.06, 1), (.6, .8), (1, 0)], hollow, .4, .03, .3, 40), .5, .25))
    n = int(.5 * SR)  # two antlers: dry wood on wood, and the rattle when they slide apart
    knock = lambda hz, g: g * np.exp(-np.linspace(0, 26, n)) * (np.sin(2 * np.pi * hz * np.arange(n) / SR) + .6 * np.sin(2 * np.pi * hz * 2.7 * np.arange(n) / SR))
    save("antler_clash", room(seq([(.30, knock(520, 1)), (.36, knock(760, 1)), (.47, knock(610, 1)), (.56, knock(900, 1)), (.63, knock(700, 1))]), .25, .15))
    n = int(2.4 * SR)  # the mistwing: glass and whale; the game plays it at the notes of the crystals
    t = np.arange(n) / SR
    bend = curve(n, [(0, .94), (.12, 1.0), (.7, 1.0), (1, 1.06)]) * (1 + .004 * np.sin(2 * np.pi * 5.2 * t) * curve(n, [(0, 0), (.3, 1), (1, 1)]))
    ph = 2 * np.pi * np.cumsum(523.3 * bend) / SR
    tone = np.sin(ph) + .38 * np.sin(2.004 * ph) * curve(n, [(0, .3), (.3, 1), (1, .2)]) + .16 * np.sin(3.01 * ph) + .10 * np.sin(.5 * ph)
    save("mistwing_song", room(tone * curve(n, [(0, 0), (.16, 1), (.55, .75), (1, 0)]), 1.2, .5))
    n = int(.7 * SR)
    ph = 2 * np.pi * np.cumsum(curve(n, [(0, 1250), (.2, 1500), (1, 620)])) / SR
    save("mistwing_cry", room((np.sin(ph) + .5 * np.sin(2.01 * ph) + .25 * np.sin(3.3 * ph)) * curve(n, [(0, 0), (.05, 1), (.4, .7), (1, 0)]), .8, .4))
    cat = [(170, 60, 1), (430, 120, .9), (950, 240, .5), (2600, 700, .22)]
    save("hushcat_growl", voice(2.2, [(0, 44), (.3, 52), (.7, 49), (1, 38)], [(0, 0), (.25, .7), (.7, 1), (1, 0)], cat, .6, .05, .85, 21))
    n = int(.9 * SR)
    hiss = band(rng.normal(0, 1, n), [(3200, 1100, 1), (5600, 1600, .6)]) * curve(n, [(0, 0), (.06, 1), (.5, .5), (1, 0)])
    snarl = voice(.9, [(0, 120), (.15, 310), (.5, 240), (1, 110)], [(0, 0), (.05, 1), (.5, .8), (1, 0)], [(520, 150, 1), (1250, 300, .9), (2700, 600, .5)], .8, .05, .6, 44)
    save("hushcat_snarl", room(snarl / np.abs(snarl).max() + .5 * hiss / np.abs(hiss).max(), .35, .18))
    save("hushcat_yowl", room(voice(.7, [(0, 330), (.25, 720), (.6, 600), (1, 260)], [(0, 0), (.06, 1), (.6, .7), (1, 0)], [(800, 220, 1), (1700, 380, .8), (3200, 700, .3)], .35, .03, .3, 50), .35, .2))
    peep = lambda a, b, s: voice(s, [(0, a), (.35, b), (1, a * .85)], [(0, 0), (.12, 1), (1, 0)], [(1700, 400, 1), (3100, 700, .6), (5200, 1100, .25)], .10, .01)
    save("brookling_chatter", seq([(0, peep(620, 980, .08)), (.11, peep(680, 1120, .07)), (.21, peep(590, 900, .10)), (.40, peep(760, 1260, .07)), (.49, peep(700, 1150, .07)), (.58, peep(600, 880, .12))]))
    save("brookling_whistle", room(seq([(0, peep(1100, 2100, .22)), (.30, peep(1150, 2250, .26))]), .3, .2))
    save("brookling_squeal", room(voice(.4, [(0, 800), (.2, 1700), (.6, 1350), (1, 700)], [(0, 0), (.07, 1), (.5, .7), (1, 0)], [(1700, 400, 1), (3300, 700, .6)], .25, .03, .25, 70), .2, .12))
    n = int(.8 * SR)  # a small body going into the water, and the drops that come after it
    wet = band(rng.normal(0, 1, n), [(380, 180, 1), (1100, 500, .7), (3400, 1500, .35)]) * curve(n, [(0, 0), (.03, 1), (.18, .35), (.5, .12), (1, 0)])
    drops = np.zeros(n)
    for at, hz in ((.20, 900), (.27, 1250), (.36, 760), (.44, 1400), (.57, 1000)):
        k = int(.06 * SR); i = int(at * SR)
        drops[i:i + k] += np.sin(2 * np.pi * np.cumsum(np.linspace(hz, hz * 1.6, k)) / SR) * np.exp(-np.linspace(0, 6, k))
    save("splash", room(wet / np.abs(wet).max() + .16 * drops, .2, .1))


if __name__ == "__main__":
    main()
