# Chooses where the small things of Ignis Prime stand: ignis_bits.json, {kind: [x, z, yaw, scale, ...]}, and where
# smoke rises. Heights are read from the height map in the game. Run with any Python that has numpy.
import base64
import json
import math
import os

import numpy as np

import ignis_land as land

r = np.random.default_rng(6)
H = land.height_grid()
OUT = {k: [] for k in ("cols_a", "cols_b", "cols_c", "shard_a", "shard_b", "vent", "snag", "cairn", "rubble_a", "rubble_b", "slabs", "wreck", "cone", "tumulus")}
# Kept open: mine yard, prison pier, smelters and ramps of the shipyard, nests and grazing grounds
OPEN = [(356, -198, 34), (-430, -50, 36), (-106, 264, 16), (128, 298, 16), (70, 196, 16), (2, 205, 14), (10, 376, 14), (-413, 192, 24), (505, -273, 26), (384, 528, 26), (-425, 130, 30)]
ONE = lambda v: np.array([float(v)])  # noqa: E731


def slope(x, z):
    return max(abs(float(land.sample(H, x + a, z + b) - land.sample(H, x, z))) for a, b in ((3, 0), (-3, 0), (0, 3), (0, -3)))


def free(x, z, room=3.0, steep=1.8):
    a, b = ONE(x), ONE(z)
    return (abs(x) < 714 and abs(z) < 714 and land.road_mask(a, b, 3.2 + room)[0] <= 0 and land.lava_sd(a, b)[0] < -room - 2 and land.pool_sd(a, b)[0] < -room - 1 and land.volcano_sd(a, b)[0] < -14
            and all(land.near(a, b, c)[0] > c[2] + room for c in land.RESERVED.values()) and all(land.near(a, b, c)[0] > 46 + room for c in land.CENTRES.values()) and land.near(a, b, (-40, -490))[0] > 68 + room
            and all(math.hypot(x - q[0], z - q[1]) > q[2] + room for q in OPEN)
            and not (abs(x - land.DOCK[0]) < 100 + room and abs(z - land.DOCK[1]) < 70 + room) and land.city_zone(a, b)[0] < 0.05
            and all(math.hypot(x - q[0], z - q[1]) > q[2] * 1.2 + room for q in land.BUTTES) and all(abs(land.sdf(a, b, l)[0]) > 5 + room for l, _, _ in land.PLATEAUS + land.STEPS) and slope(x, z) < steep)


def put(kind, x, z, s):
    OUT[kind] += [round(float(x), 2), round(float(z), 2), round(float(r.uniform(0, math.tau)), 2), round(float(s), 2)]


def patches(n, spread, count, room, pick, where):
    """n groups of things on ground where where(x, z) is true."""
    while n > 0:
        cx, cz = r.uniform(-705, 705, 2)
        if not where(ONE(cx), ONE(cz)):
            continue
        n -= 1
        for _ in range(int(r.integers(*count))):
            x, z = cx + r.normal(0, spread), cz + r.normal(0, spread)
            if free(x, z, room):
                pick(x, z)


grey = lambda a, b: land.ash(a, b)[0] < 0.4  # noqa: E731
pale = lambda a, b: land.ash(a, b)[0] > 0.6 and land.dune_mask(a, b)[0] < 0.5  # noqa: E731
patches(190, 9, (2, 6), 4.5, lambda x, z: put("cols_" + "abc"[int(r.choice(3, p=[0.45, 0.35, 0.2]))], x, z, r.uniform(0.75, 1.35)), grey)
patches(150, 7, (2, 6), 1.0, lambda x, z: put("shard_" + "ab"[r.integers(2)], x, z, r.uniform(0.5, 1.5)), grey)
patches(110, 12, (2, 6), 1.2, lambda x, z: put("snag", x, z, r.uniform(0.7, 1.4)), pale)
patches(26, 12, (1, 3), 6.0, lambda x, z: put("cone", x, z, r.uniform(0.6, 1.5)), lambda a, b: land.sulfur_mask(a, b)[0] > 0.45)
patches(80, 10, (1, 3), 3.0, lambda x, z: put("tumulus", x, z, r.uniform(0.6, 1.5)), grey)
patches(34, 9, (3, 7), 1.5, lambda x, z: put("vent", x, z, r.uniform(0.6, 1.7)), lambda a, b: land.sulfur_mask(a, b)[0] > 0.5)
rust = lambda a, b: land.ash(a, b)[0] >= 0.5  # noqa: E731
patches(420, 8, (2, 6), 0.4, lambda x, z: put("rubble_a", x, z, r.uniform(0.5, 1.5)), lambda a, b: not rust(a, b))
patches(400, 9, (2, 6), 0.4, lambda x, z: put("rubble_b", x, z, r.uniform(0.5, 1.5)), rust)
patches(190, 9, (1, 5), 1.5, lambda x, z: put("slabs", x, z, r.uniform(0.7, 1.7)), grey)
patches(26, 5, (1, 3), 2.5, lambda x, z: put("wreck", x, z, r.uniform(0.8, 1.7)), lambda a, b: True)
for a in np.arange(14) * math.tau / 14 + 0.2:  # dark blades round the sanctum
    x, z = -150 + math.cos(a) * 53, -600 + math.sin(a) * 53
    if land.road_mask(ONE(x), ONE(z), 7)[0] <= 0:
        put("shard_a", x, z, r.uniform(1.6, 2.8))
for road in land.ROADS:
    p = land.chaikin(road, 3, False)
    cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
    for i, s in enumerate(np.arange(24, cum[-1] - 10, 48)):
        a, b = (np.array([np.interp(s + o, cum, p[:, k]) for k in (0, 1)]) for o in (-1, 1))
        t = (b - a) / np.linalg.norm(b - a)
        q = (a + b) / 2 + np.array([-t[1], t[0]]) * 5.2 * (1 if i % 2 else -1)
        if land.lava_sd(q[:1], q[1:])[0] < -5 and slope(*q) < 2.0 and land.city_zone(q[:1], q[1:])[0] < 0.4 and all(math.hypot(q[0] - c[0], q[1] - c[1]) > 40 for c in land.CENTRES.values()):
            put("cairn", q[0], q[1], r.uniform(0.9, 1.25))
smoke = [[round(p[0], 1), round(p[1], 1), 2.2] for p in land.POOLS] + [[215.0, -640.0, 9.0], [190.0, -690.0, 9.0], [-305.0, 338.0, 4.0]]
# Chimneys: x, z, size, height
smoke += [[-9.5, -61.5, 2.6, 41.0], [11.5, -61.5, 2.8, 45.0], [-49.0, -33.0, 1.8, 21.0], [-326.0, -251.0, 2.8, 33.0], [438.0, 117.0, 2.8, 35.0], [438.5, 123.0, 2.2, 30.0], [-60.7, -48.6, 1.8, 26.0], [62.9, -41.8, 1.8, 26.0]]
for i in range(0, len(OUT["vent"]), 4 * 4):
    smoke.append([OUT["vent"][i], OUT["vent"][i + 1], 1.0])
for kind, size in (("cone", 1.6), ("tumulus", 0.8)):
    for i in range(0, len(OUT[kind]), 4 * (1 if kind == "cone" else 3)):
        smoke.append([OUT[kind][i], OUT[kind][i + 1], size])
# Where GroundDetail puts stones and scorched grass round the player: one byte per 3 m, ground kind * 64 + density 0..63
x, z = land.grid(land.N)
d = land.smooth(3.4, 7.0, np.min([land.seg_dist(x, z, land.chaikin(q, 3, False), False)[0] for q in land.ROADS], 0)) * 0.9 + 0.1
d = d * (land.lava_sd(x, z) < -2.5) * (land.pool_sd(x, z) < -1.5) * (land.volcano_sd(x, z) < -6) * (1 - land.city_zone(x, z))
for c in land.CENTRES.values():
    d = d * land.smooth(28, 58, land.near(x, z, c))
for cx, cz, q in [(-40, -490, 66), (-150, -600, 30), (150, -390, 16), (-430, -50, 22), (356, -198, 14)]:
    d = d * land.smooth(q, q + 6, land.near(x, z, (cx, cz)))
d = d * ~((np.abs(x - land.DOCK[0]) < 98) & (np.abs(z - land.DOCK[1]) < 68))
steep = np.max([np.abs(np.roll(H, s, a) - H) for s in (-1, 1) for a in (0, 1)], 0)
d = d * (1 - land.smooth(1.6, 3.0, steep)) * (0.34 + 0.66 * land.smooth(-0.9, 1.0, land.noise(51, 34) + 0.6 * land.noise(52, 12)))
kind = np.where(land.sulfur_mask(x, z) > 0.5, 2, np.where(land.ash(x, z) > 0.5, 1, 0))
detail = (kind * 64 + np.round(np.clip(d, 0, 1) * 63).astype(int)).astype(np.uint8)
print({k: len(v) // 4 for k, v in OUT.items()}, len(smoke), "smoke")
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/models/worlds/ignis/ignis_bits.json"), "w") as f:
    json.dump({"spots": OUT, "smoke": smoke, "detail": base64.b64encode(detail.tobytes()).decode()}, f)
