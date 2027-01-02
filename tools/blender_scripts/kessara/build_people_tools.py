"""
Things people hold while they work, in the look of Kessara. Each stands upright with the grip at 0: +Y is up the thumb,
-Z is where the knuckles point, so the game turns them like a gun (see scripts/npcs/people_clips.gd).
Run: python3 tools/blender_scripts/kessara/build_people_tools.py      (needs bpy)
"""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
from kit import rng, COLS, LANTERNS

WOOD2, IRON2, STRAW = (0.74, 0.55, 0.36), (0.50, 0.47, 0.46), (0.86, 0.68, 0.40)


def shaft(y0, y1, r=0.016, tint=WOOD2):
    n = 5
    for i in range(n):
        a, b = y0 + (y1 - y0) * i / n, y0 + (y1 - y0) * (i + 1) / n
        beam("wood", (0.004 * math.sin(i * 2.1), a, 0.004 * math.cos(i * 1.7)), (0.004 * math.sin((i + 1) * 2.1), b + 0.002, 0.004 * math.cos((i + 1) * 1.7)), r * 2, tint=jit(tint, 0.06), bevel=r * 0.5)


def wraps(mat, y0, y1, r, tint):
    lathe(mat, (0, y0, 0), [(r, 0), (r * 1.12, (y1 - y0) * 0.2), (r, (y1 - y0) * 0.5), (r * 1.12, (y1 - y0) * 0.8), (r, y1 - y0)], 8, tint)


def hoe():
    shaft(-0.93, 0.56)
    wraps("cloth_rust", 0.28, 0.44, 0.021, (0.9, 0.8, 0.7))
    lathe("metal", (0, -0.98, 0), [(0.016, 0), (0.026, 0.01), (0.024, 0.11), (0.018, 0.12)], 8, IRON2)
    beam("metal", (0, -0.95, 0.0), (0, -1.00, 0.07), 0.022, tint=IRON2, bevel=0.005)
    block("metal", (0, -1.045, 0.12), (0.17, 0.012, 0.15), [(1, 0, 0), (0, 0.84, 0.54), (0, -0.54, 0.84)], 0.004, (0.66, 0.62, 0.60))


def broom():
    shaft(-0.62, 0.62)
    for i in range(22):
        a, r = i * 2.4, 0.010 + 0.05 * ((i * 0.618) % 1)
        beam("cloth_ochre", (math.cos(a) * r * 0.35, -0.60, math.sin(a) * r * 0.35), (math.cos(a) * r * 1.9, -0.90 - 0.03 * (i % 3), math.sin(a) * r * 1.5), 0.020, tint=jit(STRAW, 0.12), bevel=0.0)
    wraps("cloth_rust", -0.66, -0.58, 0.032, (0.9, 0.8, 0.7))


def hammer():
    shaft(-0.10, 0.25, 0.014)
    block("metal", (0, 0.25, 0), (0.045, 0.045, 0.13), None, 0.008, IRON2)
    block("metal", (0, 0.25, -0.075), (0.055, 0.055, 0.03), None, 0.008, (0.66, 0.62, 0.60))


def ladle():
    shaft(-0.38, 0.12, 0.009)
    lathe("metal", (0, -0.45, -0.03), [(0.02, 0), (0.042, 0.015), (0.050, 0.05), (0.044, 0.05), (0.03, 0.02)], 12, (0.62, 0.52, 0.42))


def mug():
    lathe("clay", (0, -0.05, -0.065), [(0.030, 0), (0.038, 0.008), (0.040, 0.05), (0.036, 0.10), (0.031, 0.10), (0.030, 0.03)], 14, (0.72, 0.44, 0.32))
    lathe("cloth_teal", (0, 0.008, -0.065), [(0.0405, 0), (0.0405, 0.012)], 14)
    for a, b in (((0, 0.035, -0.03), (0, 0.030, 0.0)), ((0, 0.030, 0.0), (0, -0.030, 0.0)), ((0, -0.030, 0.0), (0, -0.035, -0.03))):
        beam("clay", a, b, 0.014, tint=(0.72, 0.44, 0.32), bevel=0.004)


def bowl():
    lathe("clay", (0, 0, 0), [(0.030, 0), (0.060, 0.02), (0.082, 0.065), (0.076, 0.066), (0.052, 0.028), (0.0, 0.024)], 16, (0.66, 0.40, 0.30))
    lathe("cloth_ochre", (0, 0.045, 0), [(0.064, 0), (0.0, 0.006)], 12, (0.95, 0.72, 0.45))


def spoon():
    beam("wood", (0, 0.05, 0), (0, -0.10, 0), 0.012, tint=WOOD2, bevel=0.003)
    block("wood", (0, -0.125, 0), (0.034, 0.05, 0.014), None, 0.007, WOOD2)


def can():
    """Watering can: hangs below the fist, which holds the handle; the spout points up the thumb."""
    own = lambda y, z: (0, y, z)
    for a, b in ((own(-0.10, 0), own(0.10, 0)), (own(0.10, 0), own(0.13, -0.09)), (own(-0.10, 0), own(-0.14, -0.09))):
        beam("metal", a, b, 0.020, tint=IRON2, bevel=0.005)
    for i in range(12):  # barrel lying across, built of staves
        t0, t1 = math.tau * i / 12, math.tau * (i + 1) / 12
        m = (t0 + t1) / 2
        block("copper", (math.cos(m) * 0.085, math.sin(m) * 0.115, -0.21), (0.05, 0.062, 0.24), [(math.cos(m), math.sin(m), 0), (-math.sin(m), math.cos(m), 0), (0, 0, 1)], 0.004, jit((0.80, 0.66, 0.55), 0.06))
    block("copper", (0, 0, -0.325), (0.16, 0.21, 0.016), None, 0.006, (0.66, 0.50, 0.42))
    beam("copper", (0, 0.10, -0.28), (0, 0.33, -0.13), 0.030, tint=(0.80, 0.66, 0.55), bevel=0.006)
    lathe("copper", (0, 0.33, -0.13), [(0.018, -0.01), (0.045, 0.03), (0.042, 0.036)], 10, (0.66, 0.50, 0.42))


def basket(full):
    """Stands on the ground, or is carried with both hands."""
    for k in range(7):
        r = 0.150 + 0.012 * k
        lathe("wood", (0, 0.030 * k, 0), [(r, 0), (r + 0.012, 0.015), (r + 0.002, 0.031)], 18, jit(STRAW, 0.08))
    lathe("wood", (0, 0.01, 0), [(0.15, 0), (0.0, 0.002)], 14, (0.55, 0.40, 0.26))
    lathe("wood", (0, 0.206, 0), [(0.222, 0), (0.240, 0.014), (0.222, 0.028), (0.206, 0.014), (0.222, 0)], 18, WOOD2)
    for s in (-1, 1):
        for a, b in (((s * 0.235, 0.21, 0.05), (s * 0.25, 0.27, 0.03)), ((s * 0.25, 0.27, 0.03), (s * 0.25, 0.27, -0.03)), ((s * 0.25, 0.27, -0.03), (s * 0.235, 0.21, -0.05))):
            beam("wood", a, b, 0.018, tint=WOOD2, bevel=0.004)
    if full:
        for i in range(16):
            a, r = i * 2.4, 0.17 * math.sqrt((i + 0.5) / 16)
            lathe("clay", (math.cos(a) * r, 0.15 + 0.05 * (1 - r / 0.18), math.sin(a) * r), [(0.0, 0), (0.042, 0.018), (0.050, 0.045), (0.036, 0.075), (0.0, 0.085)], 8, jit(((0.95, 0.55, 0.25), (0.62, 0.74, 0.30), (0.86, 0.30, 0.22))[i % 3], 0.08))


def box():
    block("wood", (0, 0.13, 0), (0.44, 0.26, 0.32), None, 0.014, (0.70, 0.52, 0.36))
    for x in (-0.17, 0.17):
        block("metal", (x, 0.13, 0), (0.035, 0.27, 0.332), None, 0.004, IRON2)
    block("cloth_teal", (0, 0.265, 0), (0.30, 0.012, 0.34), None, 0.003)


def sack():
    lathe("cloth_ochre", (0, 0, 0), [(0.0, 0.0), (0.16, 0.01), (0.20, 0.10), (0.18, 0.24), (0.10, 0.33), (0.045, 0.36), (0.07, 0.41), (0.03, 0.42)], 14, (0.90, 0.80, 0.66), wobble=0.03)
    wraps("cloth_rust", 0.35, 0.37, 0.050, (0.8, 0.7, 0.6))


reset()
for name, fn in {"hoe": hoe, "broom": broom, "hammer": hammer, "ladle": ladle, "mug": mug, "bowl": bowl, "spoon": spoon, "can": can, "basket": lambda: basket(False), "harvest": lambda: basket(True), "box": box, "sack": sack}.items():
    with group(name):
        fn()
COLS.clear()
LANTERNS.clear()
finish("people_tools.glb", rays=16, alone=True)
