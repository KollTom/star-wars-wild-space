# Chooses where the trees and the bigger things of the open land stand: virelia_bits.json, {kind: [x, z, yaw, scale, ...]}.
# The woods follow the painted map. Heights are read from the height map in the game. Run with any Python with numpy.
import json
import math
import os

import numpy as np
from scipy.spatial import cKDTree

import virelia_land as land

r = np.random.default_rng(6)
H = land.height_grid()
OUT = {k: [] for k in ("gianta", "giantb", "tree", "treeb", "pine", "log_a", "log_b", "arch", "stump", "rocks_a", "rocks_b", "ruin_a", "ruin_b", "ruin_c", "shrooms", "crystals", "reeds", "waystone")}
_taken = {}  # kind of spacing -> points


def slope(x, z):
    a = np.stack([land.sample(H, x + p, z + q) for p, q in ((2.5, 0), (-2.5, 0), (0, 2.5), (0, -2.5))])
    return (a.max(0) - a.min(0)) / 5


def cloud(step):
    """Jittered points over the whole world, none nearer than 0.62 step to another."""
    n = int(land.W / step)
    g = (np.arange(n) + 0.5) * land.W / n - land.W / 2
    x, z = np.meshgrid(g, g)
    x, z = (q.ravel() + r.uniform(-0.46, 0.46, n * n) * step for q in (x, z))
    k = np.random.default_rng(int(step * 10)).permutation(n * n)
    x, z = x[k], z[k]
    pairs = cKDTree(np.stack([x, z], 1)).query_pairs(step * 0.62, output_type="ndarray")
    out = np.ones(len(x), bool)
    out[pairs.max(1)] = False
    return x[out], z[out]


def keep_off(x, z, pts, dist):
    if not len(pts):
        return np.ones(len(x), bool)
    d, _ = cKDTree(np.array(pts), boxsize=None).query(np.stack([x, z], 1))
    return d > dist


def put(kind, x, z, s, yaw=None):
    keep = land.vault_bay(np.asarray(x), np.asarray(z), 7.0) < 0.01  # nothing grows into the rooms of the vault
    x, z, s = np.asarray(x)[keep], np.asarray(z)[keep], np.broadcast_to(s, keep.shape)[keep]
    for i in range(len(x)):
        OUT[kind] += [round(float(x[i]), 2), round(float(z[i]), 2), round(float(r.uniform(0, math.tau) if yaw is None else yaw[i]), 2), round(float(s[i]), 2)]


south = lambda x, z: land.sdf(x, z, land._POLY["p2"])  # noqa: E731

# Giants: the roof of the woods
x, z = cloud(15.5)
f = land.forest(x, z)
ok = (f > 0.55) & (land.open_ground(x, z) > 0.9) & (land.water_sd(x, z) < -8) & (slope(x, z) < 0.55) & (land.road_mask(x, z, 5.5) < 0.05) & (south(x, z) < -6)
x, z = x[ok], z[ok]
big = np.stack([x, z], 1)
a = r.random(len(x)) < 0.45
s = r.choice((0.8, 1.0, 1.2), len(x), p=(0.35, 0.45, 0.2))
put("gianta", x[a], z[a], s[a])
put("giantb", x[~a], z[~a], s[~a])
# Ordinary trees between them, thicker at the edge, single ones in the meadows
x, z = cloud(9.5)
f = land.forest(x, z)
chance = np.where(f > 0.6, 0.62, np.where(f > 0.25, 0.85, 0.07))
base = (land.open_ground(x, z) > 0.9) & (land.water_sd(x, z) < -4) & (slope(x, z) < 0.7) & (land.road_mask(x, z, 4.2) < 0.05)
ok = base & (r.random(len(x)) < chance) & keep_off(x, z, big, 7.5) & (south(x, z) < -2)
x1, z1 = x[ok], z[ok]
a = r.random(len(x1)) < np.where(land.forest(x1, z1) > 0.6, 0.7, 0.3)
s = r.choice((0.75, 1.0, 1.25), len(x1), p=(0.3, 0.45, 0.25))
put("tree", x1[a], z1[a], s[a])
put("treeb", x1[~a], z1[~a], s[~a])
# Conifers and wind-bent trees on the southern heights and round their foot
ok = base & (((south(x, z) > -2) & (r.random(len(x)) < 0.42)) | ((south(x, z) > -60) & (south(x, z) <= -2) & (r.random(len(x)) < 0.22))) & keep_off(x, z, np.concatenate([big, np.stack([x1, z1], 1)]), 6)
x2, z2 = x[ok], z[ok]
a = r.random(len(x2)) < 0.72
s = r.choice((0.7, 0.95, 1.25), len(x2))
put("pine", x2[a], z2[a], s[a])
put("treeb", x2[~a], z2[~a], np.full((~a).sum(), 0.75))
trees = np.concatenate([big, np.stack([x1, z1], 1), np.stack([x2, z2], 1)])


def strew(kinds, step, chance, woods, size, room, water=(-1e9, -3.5), steep=0.5):
    """Things on their own grid; woods: how likely in the open and in deep forest."""
    x, z = cloud(step)
    f = land.forest(x, z)
    w = land.water_sd(x, z)
    ok = (land.open_ground(x, z) > 0.95) & (w > water[0]) & (w < water[1]) & (slope(x, z) < steep) & (r.random(len(x)) < chance * (woods[0] * (1 - f) + woods[1] * f)) & keep_off(x, z, trees, room) & keep_off(x, z, _taken.get("things", np.zeros((0, 2))), room)
    x, z = x[ok], z[ok]
    k = r.integers(len(kinds), size=len(x))
    s = r.choice(np.linspace(*size, 4), len(x))
    for i, name in enumerate(kinds):
        put(name, x[k == i], z[k == i], s[k == i])
    _taken["things"] = np.concatenate([_taken.get("things", np.zeros((0, 2))), np.stack([x, z], 1)])


strew(("ruin_a", "ruin_b", "ruin_c"), 74, 0.62, (0.8, 1.0), (0.85, 1.15), 9, steep=0.35)
strew(("arch",), 88, 0.55, (0.25, 1.0), (0.85, 1.25), 7, steep=0.30)
strew(("log_a", "log_b"), 34, 0.62, (0.5, 1.0), (0.75, 1.25), 5.5, steep=0.35)
strew(("crystals",), 96, 0.5, (0.6, 1.0), (0.6, 1.2), 5)
strew(("shrooms",), 40, 0.62, (0.15, 1.0), (0.6, 1.5), 4.5)
strew(("stump",), 46, 0.5, (0.8, 0.8), (0.8, 1.3), 5)
strew(("rocks_a", "rocks_b"), 31, 0.6, (1.0, 0.7), (0.6, 1.6), 4.5, steep=1.0)
x, z = cloud(5.0)  # reeds along quiet water
w = np.maximum.reduce([land.lake_sd(k, x, z) for k in land.LAKES])
rv = land.river(x, z)[0]
ok = ((np.abs(w - 0.5) < 2.0) & (r.random(len(x)) < 0.45)) | ((np.abs(rv + 0.2) < 1.5) & (r.random(len(x)) < 0.22))
ok &= (land.near(x, z, land.CENTRES["crystal_lagoon"]) > 52) & (land.town_r(x, z)[0] > 135) & (land.city_r(x, z) < -6) & (land.near(x, z, land.CENTRES["sunken_vault"]) > 60) & (slope(x, z) < 1.2)
for k, (p, _, s) in land._ARMS.items():  # not under the falls
    for at, _ in land.DROPS[k]:
        for q in p[np.abs(s - at - 2) < 5]:
            ok &= np.hypot(x - q[0], z - q[1]) > land.HALF[k] + 2.5
put("reeds", x[ok], z[ok], r.uniform(0.8, 1.5, ok.sum()))
for i, road in enumerate(land.ROADS):  # old way stones with a small lamp; every lamp of the lantern path
    p = land.chaikin(road, 3, False)
    cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
    step = 17 if i == land.LANTERN_ROAD else 62
    for j, s in enumerate(np.arange(14, cum[-1] - 8, step)):
        a, b = (np.array([np.interp(s + o, cum, p[:, k]) for k in (0, 1)]) for o in (-1, 1))
        t = (b - a) / np.linalg.norm(b - a)
        q = (a + b) / 2 + np.array([-t[1], t[0]]) * 4.4 * (1 if j % 2 else -1)
        if land.water_sd(*[np.array([v]) for v in q])[0] < -4 and land.city_r(*q) < -9 and slope(*[np.array([v]) for v in q])[0] < 0.6 and all(math.hypot(q[0] - c[0], q[1] - c[1]) > 34 for k, c in land.CENTRES.items() if k != "sylvan_spire") and math.hypot(q[0] - land.TOWN[0], q[1] - land.TOWN[1]) > 100:
            OUT["waystone"] += [round(float(q[0]), 2), round(float(q[1]), 2), round(math.atan2(-t[1], t[0]), 2), 1.0]
print({k: len(v) // 4 for k, v in OUT.items()})
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/models/worlds/virelia/virelia_bits.json"), "w") as f:
    json.dump({"spots": OUT}, f)
