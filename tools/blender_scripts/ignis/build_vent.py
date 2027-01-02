# Builds lava_vent.glb: a low, broken rampart of cooled spatter round a throat where a lava fountain comes up through the
# open ground (scripts/worlds/lava_fountains.gd). Flat enough to walk on. Run: python build_vent.py (needs the bpy module)
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "kessara"))
import kit

kit.OUT = os.path.join(kit.ROOT, "assets", "models", "worlds", "ignis")
kit.SUN = Vector((-0.60, 0.52, 0.52)).normalized()  # same as IgnisLook.TO_SUN
UP = np.array([0, 1.0, 0])


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    q = np.random.default_rng(23)
    kit.GROUP.append("lava_vent")
    # Rings of crust plates: distance, how many, length outwards, thickness, tilt towards the throat, height of the middle, tone
    for dist, n, long, thick, tilt, y, tone in (
            (1.75, 9, 1.25, 0.34, 0.50, 0.20, (0.17, 0.125, 0.125)),
            (2.75, 13, 1.35, 0.32, 0.24, 0.05, (0.23, 0.185, 0.185)),
            (3.95, 17, 1.45, 0.30, 0.10, -0.06, (0.29, 0.245, 0.245)),
            (5.15, 15, 1.20, 0.28, 0.05, -0.10, (0.33, 0.28, 0.275))):
        for i in range(n):
            if dist > 5 and q.uniform() < 0.4:
                continue
            a = (i + q.uniform(-0.22, 0.22)) * math.tau / n + dist
            o, side = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)])
            t = tilt + q.uniform(-0.09, 0.09)
            inward = -o * math.cos(t) + UP * math.sin(t)
            turn = q.uniform(-0.25, 0.25)
            inward = inward * math.cos(turn) + side * math.sin(turn)
            across = np.cross(inward, UP)
            across /= np.linalg.norm(across)
            k = q.uniform(0.82, 1.15)
            wide = math.tau * dist / n * q.uniform(0.86, 1.04)
            kit.block("stone", o * (dist + q.uniform(-0.12, 0.12)) + UP * (y + q.uniform(-0.04, 0.05)), (long * q.uniform(0.85, 1.15), thick, wide),
                      [inward, np.cross(across, inward), across], 0.07, tuple(c * k for c in tone), 0.13)
    for i in range(46):  # clots that fell back and froze
        a, d = q.uniform(0, math.tau), 1.3 + 4.9 * q.uniform() ** 1.3
        s = q.uniform(0.10, 0.26) * (1.35 if d < 2.4 else 1.0)
        y = 0.42 if d < 2.1 else (0.22 if d < 3.2 else 0.06)
        kit.lathe("stone", (math.cos(a) * d, y, math.sin(a) * d), [(s * 1.3, -s * 0.6), (s * 1.1, s * 0.25), (s * 0.5, s * 0.75)], 6,
                  tuple(c * q.uniform(0.8, 1.2) for c in (0.16, 0.12, 0.12)), wobble=0.35)
    kit.GROUP.pop()
    kit.finish("lava_vent.glb", alone=True, rays=24)


main()
