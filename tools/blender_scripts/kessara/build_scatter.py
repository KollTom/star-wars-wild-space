# Chooses where every plant and road cairn of Kessara stands: kessara_plants.json, {kind: [x, z, yaw, scale, ...]}.
# Heights are read from the height map in the game. Run with any Python that has numpy.
import json
import math
import os

import numpy as np

import kessara_mountains
import land

r = np.random.default_rng(4)
H = land.height_grid()
OUT = {k: [] for k in ("palm_a", "palm_b", "palm_c", "agave", "scrub", "cairn")}
PLACES = [(cx, cz, 30) for cx, cz in land.CENTRES.values()] + list(land.RESERVED.values()) + [(-190, 220, 128), (90, -530, 62), (79, -137, 32)]


def slope(x, z):
    return max(abs(float(land.sample(H, x + a, z + b) - land.sample(H, x, z))) for a, b in ((3, 0), (-3, 0), (0, 3), (0, -3)))


def free(x, z, road=6.0, steep=1.6):
    a, b = np.array([x]), np.array([z])
    return (all(math.hypot(land.d_wrap(x, cx), land.d_wrap(z, cz)) > q for cx, cz, q in PLACES) and land.road_mask(a, b, road)[0] <= 0
            and all(math.hypot(x - cx, z - cz) > q * 1.25 + 4 for cx, cz, q, _, _ in land.BUTTES) and land.city_zone(a, b)[0] < 0.4
            and land.sdf(a, b, land.CANYON)[0] < -5 and abs(land.sdf(a, b, land.GORGE)[0]) > 9 and slope(x, z) < steep)


def put(kind, x, z, s):
    OUT[kind] += [round(float(x), 2), round(float(z), 2), round(float(r.uniform(0, math.tau)), 2), round(float(s), 2)]


# Palms round the oasis pool (392, -348), in loose groups; the jetty side stays open.
n = 0
while n < 46:
    a, d = r.uniform(0, math.tau), r.uniform(24.5, 27) + abs(r.normal(0, 12))
    x, z = 392 + math.cos(a) * d, -348 + math.sin(a) * d
    lx, lz = x - 370, z + 330
    if (math.hypot(lx + 10, lz - 12) < 18 or math.hypot(lx + 12, lz + 6) < 11 or math.hypot(lx - 34, lz + 44) < 13 or math.hypot(lx - 50, lz + 37) < 11 or math.hypot(lx + 22, lz + 2) < 5
            or math.hypot(lx + 4, lz + 1) < 9 or math.hypot(lx - 8, lz - 12) < 4 or land.road_mask(np.array([x]), np.array([z]), 4)[0] > 0):
        continue
    put("palm_" + "abc"[n % 3], x, z, r.uniform(0.85, 1.35))
    if n % 2:
        put("agave", x + r.uniform(-3, 3), z + r.uniform(-3, 3), r.uniform(0.9, 1.6))
    n += 1
# Small groves where a road traveller would rest, and by the town
for cx, cz, k in ((-62, 74, 4), (-86, 34, 3), (-250, 12, 3), (300, 200, 4), (24, -92, 2), (-150, 432, 4), (250, -230, 4), (-30, 330, 4), (-410, -128, 3), (110, 400, 3)):
    for i in range(k):
        for _ in range(60):
            x, z = cx + r.normal(0, 7), cz + r.normal(0, 7)
            a, b = np.array([x]), np.array([z])
            if land.road_mask(a, b, 4)[0] <= 0 and land.sdf(a, b, land.CANYON)[0] < -7 and slope(x, z) < 1.6 and all(math.hypot(x - q[0], z - q[1]) > q[2] for q in land.RESERVED.values()):
                put("palm_" + "abc"[r.integers(3)], x, z, r.uniform(0.75, 1.15))
                put("scrub", x + 1.5, z + 1.0, r.uniform(1.0, 1.7))
                break
# Scrub and agave grow in patches, thin out on open dunes and basalt
patch = [(r.uniform(-700, 700), r.uniform(-700, 700)) for _ in range(210)]
for cx, cz in patch:
    dry = land.dune_mask(np.array([cx]), np.array([cz]))[0] > 0.5 or land.sdf(np.array([cx]), np.array([cz]), land.BASALT)[0] > -20
    for i in range(2 if dry else int(r.integers(4, 10))):
        x, z = cx + r.normal(0, 9), cz + r.normal(0, 9)
        if abs(x) < 716 and abs(z) < 716 and free(x, z):
            put("agave" if r.random() < 0.3 else "scrub", x, z, r.uniform(0.7, 1.7))
# Cairns on alternating sides of every trade road
for road in land.ROADS:
    p = land.chaikin(road, 3, False)
    cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
    for i, s in enumerate(np.arange(24, cum[-1] - 10, 48)):
        a, b = (np.array([np.interp(s + o, cum, p[:, k]) for k in (0, 1)]) for o in (-1, 1))
        t = (b - a) / np.linalg.norm(b - a)
        q = (a + b) / 2 + np.array([-t[1], t[0]]) * 5.4 * (1 if i % 2 else -1)
        inside_town = land.city_zone(q[:1], q[1:])[0] > 0.5
        if not inside_town and land.sdf(q[:1], q[1:], land.CANYON)[0] < -4 and slope(*q) < 2.2 and all(math.hypot(q[0] - c[0], q[1] - c[1]) > 24 for c in land.CENTRES.values()) and math.hypot(q[0] + 190, q[1] - 220) > 126:
            put("cairn", q[0], q[1], r.uniform(0.9, 1.25))
# The mountains spread wider than their old outlines: what they bury is left out
ROCK, _, _, GROUND = kessara_mountains.field(H)
SIZE = len(ROCK)
for k, v in OUT.items():
    p = np.array(v).reshape(-1, 4)
    j, i = (np.round((p[:, c] + land.W / 2) * SIZE / land.W).astype(int) % SIZE for c in (1, 0))
    OUT[k] = [float(q) for q in p[ROCK[j, i] < GROUND[j, i] + 0.1].ravel()]
print({k: len(v) // 4 for k, v in OUT.items()})
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/models/worlds/kessara/kessara_plants.json"), "w") as f:
    json.dump(OUT, f)
