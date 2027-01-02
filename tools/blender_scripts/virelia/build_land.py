# Builds the ground, cliffs, water and painted ground textures of Virelia.
# Run: python build_land.py [notex | texonly | water]   (needs the modules bpy, scipy and pillow)
import importlib.util
import math
import os
import sys
from functools import partial

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import virelia_land as land

spec = importlib.util.spec_from_file_location("ignis_build_land", os.path.join(HERE, "..", "ignis", "build_land.py"))
sys.path.insert(0, os.path.join(HERE, "..", "ignis"))
ib = importlib.util.module_from_spec(spec)
sys.modules["ignis_build_land"] = ib  # so its worker processes can find it
spec.loader.exec_module(ib)
kit, kland = ib.kit, ib.kland
ib.land = kland.land = land  # their rock, light and mesh tools work on any land module
ib.lava_glow = lambda x, y, z: np.zeros(len(x))
from kit import band, boulder, mesa

kit.OUT = os.path.join(kit.ROOT, "assets", "models", "worlds", "virelia")
kit.TEX = os.path.join(kit.ROOT, "assets", "textures", "virelia")
kit.SUN = Vector((-0.52, 0.66, 0.38)).normalized()  # same as VireliaLook.TO_SUN
kit.PAINTS.update({"moss": ((0.52, 0.49, 0.42), (0.36, 0.35, 0.30), (0.43, 0.50, 0.25)), "ridge": ((0.60, 0.52, 0.42), (0.42, 0.355, 0.29), (0.50, 0.50, 0.30)),
                   "wet": ((0.38, 0.40, 0.36), (0.25, 0.28, 0.26), (0.33, 0.43, 0.22))})
LIP = [(1.6, 0.10), (3.4, -0.25), (6.0, -1.6)]


def edge(name, loop, seed, paint, butt, inward=False, res=1.3, layer=(3, 7)):
    """Cliff along an outline, top and foot read from the ground on both sides; where a road runs through it dives under."""
    s = np.array(loop)
    t = np.roll(s, -1, 0) - np.roll(s, 1, 0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    n = np.stack([t[:, 1], -t[:, 0]], 1)
    n *= 1 if (np.sum(s[:, 0] * np.roll(s[:, 1], -1) - np.roll(s[:, 0], -1) * s[:, 1]) > 0) != inward else -1
    hi = land.height(s[:, 0] - n[:, 0] * 7, s[:, 1] - n[:, 1] * 7)
    lo = land.height(s[:, 0] + n[:, 0] * 9, s[:, 1] + n[:, 1] * 9)
    mid = land.height(s[:, 0], s[:, 1])
    ramp = hi - lo < 3.0
    for q in (-1, 1):
        ramp |= np.roll(ramp, q)
    foot = np.minimum(mid, np.minimum(hi, lo))
    hi, lo = np.where(ramp, foot - 2.5, hi + 0.45), np.where(ramp, foot - 5, lo - 2)

    def pick(vals):
        return lambda x, z: vals[np.argmin((x[:, None] - s[None, :, 0]) ** 2 + (z[:, None] - s[None, :, 1]) ** 2, 1)]
    band(name, loop, pick(lo), pick(hi), seed, res, butt, 1.0, layer, 1.3, 0.02, 4, 0.30, smooth=0, inward=inward, lip=LIP, push=1.0, paint=paint, jag=0.13)


def bench(name, loop, seed, paint, butt, inward=False):
    """Broken lower step before a cliff: its top climbs and falls along the way, so that no wall is one even face."""
    p = kit.smooth_loop(loop, 0) if len(loop) > 90 else kit.smooth_loop(loop, 1)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
    t = np.roll(p, -2, 0) - np.roll(p, 2, 0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    n = np.stack([t[:, 1], -t[:, 0]], 1)
    n *= 1 if (np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1]) > 0) != inward else -1
    k = s / s[-1] * math.tau
    m = max(3, round(s[-1] / 52))
    f = 0.36 + 0.30 * np.sin(k * m + seed) + 0.20 * np.sin(k * (m * 2 + 1) + seed * 2.3) + 0.10 * np.sin(k * (m * 5 + 2) + seed)
    out = 3.2 + 1.6 * np.sin(k * (m + 2) + seed * 1.7) + 0.9 * np.sin(k * (m * 4 + 1))
    hi = land.height(p[:, 0] - n[:, 0] * 7, p[:, 1] - n[:, 1] * 7)
    q = p + n * out[:, None]
    lo = np.minimum(land.height(q[:, 0] + n[:, 0] * 3, q[:, 1] + n[:, 1] * 3), land.height(q[:, 0], q[:, 1]))
    top = lo + (hi - lo) * np.minimum(f, 0.72)
    dive = (hi - lo < 4.5) | (f < 0.12) | (land.road_mask(q[:, 0], q[:, 1], 7.0) > 0.02) | (land.water_sd(q[:, 0], q[:, 1]) > -1)
    top = np.where(dive, lo - 3.0, top)

    def pick(vals):
        return lambda x, z: vals[np.argmin((x[:, None] - q[None, :, 0]) ** 2 + (z[:, None] - q[None, :, 1]) ** 2, 1)]
    band(name, q, pick(np.where(dive, lo - 5, lo - 2)), pick(top), seed + 200, 1.3, butt, 1.2, (2, 4.5), 1.2, 0.05, 4, 0.30, smooth=0, inward=inward, lip=[(1.4, 0.15), (3.2, 0.1), (5.0, -0.5)], push=0.3, paint=paint)


def vault_rock():
    """Rock wall of the sunken vault in two storeys. The lower one runs back into the bays of the doors, the upper one hangs over them."""
    cx, cz = land.CENTRES["sunken_vault"]
    V = land.VAULT
    rim = lambda x, z: land.height(cx + (x - cx) * 1.0, cz + (z - cz) * 1.0, False)  # noqa: E731
    wall = lambda a: land.VAULT_K * (57.6 - land.vault_wob(a))  # noqa: E731
    loop = []
    d = 0.0
    bays = sorted(land.VAULT_BAYS)
    while d < 360:
        for deg, hw, back in bays:
            r = float(wall(math.radians(deg)))
            w = math.degrees((hw + 1.6) / r)
            if deg - w <= d < deg + w:
                a = math.radians(deg)
                u, v = np.array([math.cos(a), math.sin(a)]), np.array([-math.sin(a), math.cos(a)])
                for side in (-1, 1):
                    q = [u * k + v * side * (hw + 1.6) for k in np.arange(r - 1, back + 0.5, 2.4)]
                    loop += q[::-side]
                d = deg + w + 1.0
                break
        else:
            a = math.radians(d)
            loop.append(np.array([math.cos(a), math.sin(a)]) * wall(a))
            d += 3.0
    loop = np.array(loop) + (cx, cz)

    def hall(x, z):
        a = land.vault_polar(x, z)[1]
        return 1 - land.smooth(9, 13, np.abs((np.degrees(a) - bays[-2 if bays[-1][0] > 300 else -1][0] + 180) % 360 - 180))

    def foot(x, z):
        return np.where(land.vault_open(land.vault_polar(x, z)[1]) > 0.02, V["sunk"], V["ledge"]) - 2.0
    band("vault", loop, foot, lambda x, z: 0.8 + 1.6 * hall(x, z), 61, 1.0, 1.4, 0.8, (2, 4), 0.7, -0.03, 3, 0.34, smooth=0, inward=True, lip=[(1.5, 0.0), (3.0, -0.4)], push=0.3, paint="ridge")
    a = np.arange(96) * math.tau / 96
    r = wall(a) - 1.2
    under = lambda x, z: -0.5 + 1.8 * hall(x, z)  # noqa: E731
    band("vault_top", np.stack([cx + np.cos(a) * r, cz + np.sin(a) * r], 1), under, lambda x, z: rim(x, z) + 0.25, 62, 0.9, 1.9, 1.0, (1.3, 2.6), 0.8, 0.02, 3, 0.40, smooth=0, inward=True, lip=[(1.0, 0.0), (2.0, -0.9), (3.0, -3.0), (3.6, -5.5)], push=1.0, paint="ridge")
    # Underside of the overhang, and the roofs of the bays with their own mossy tops
    da, dr = 1.1, 1.2
    A, R = np.meshgrid(np.radians(np.arange(0, 360, da)), np.arange(40.6, 71.0, dr), indexing="ij")
    X, Z = cx + np.cos(A) * R, cz + np.sin(A) * R
    n = kit.value_noise3(np.stack([X.ravel() / 4, np.zeros(X.size), Z.ravel() / 4], 1), 5).reshape(X.shape)
    low = under(X, Z) + 0.25 + 0.9 * np.abs(n)
    low += 3.0 * (1 - land.smooth(-2.6, -0.6, R - wall(A)))  # its front edge runs up into the rock above
    cover = land.vault_bay(X, Z, 1.5, 5.0)
    top = rim(X, Z) - 1.6 + 2.2 * land.smooth(0.0, 0.7, cover) + 1.5 * hall(X, Z) * np.exp(-((R - 53) / 8) ** 2) * cover + 0.5 * n
    na, nr = X.shape
    for name, Y, on, flip in (("vault_ceiling", low, (cover > 0.02) | (R < 48.4), True), ("vault_roof", top, (cover > 0.02) & (R > 45.0), False)):
        f = []
        for i in range(na):
            for j in range(nr - 1):
                k = (i + 1) % na
                if on[i, j] or on[k, j] or on[i, j + 1] or on[k, j + 1]:
                    q = (i * nr + j, k * nr + j, k * nr + j + 1, i * nr + j + 1)
                    f.append(q[::-1] if flip else q)
        me = bpy.data.meshes.new(name)
        me.from_pydata(list(zip(X.ravel(), -Z.ravel(), Y.ravel())), [], f)
        import bmesh
        m = bmesh.new()
        m.from_mesh(me)
        bmesh.ops.delete(m, geom=[v for v in m.verts if not v.link_faces], context="VERTS")
        m.normal_update()
        if (sum(q.normal.z for q in m.faces) > 0) == flip:
            bmesh.ops.reverse_faces(m, faces=m.faces)
        m.to_mesh(me)
        m.free()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob["col"], ob["paint"], ob["grp"] = True, "ridge" if flip else "moss", "land"
        kit.ROCKS.append(ob)


def rims():
    for i, paint in enumerate(("moss", "moss", "ridge", "moss")):
        edge("plateau%d" % i, land._POLY["p%d" % i], 11 + i * 2, paint, 3.6 if i == 2 else 2.8)
        bench("bench%d" % i, land._POLY["p%d" % i], 5 + i * 3, paint, 2.6)
    for i, paint in enumerate(("moss", "ridge", "ridge", "moss", "moss")):
        edge("step%d" % i, land._POLY["s%d" % i], 31 + i * 2, paint, 3.2 if i in (1, 2) else 2.0)
        if i != 3:
            bench("stepbench%d" % i, land._POLY["s%d" % i], 25 + i * 3, paint, 1.9 if i < 2 else 2.6)
    for i, k in enumerate(("nw", "north")):  # rocky ring round the crater lakes
        p = land._POLY[k]
        edge("crater%d" % i, land.ring(lambda a, b: land.lake_sd(k, a, b), p.mean(0), -13.0), 51 + i, "ridge", 1.8, inward=True)
    vault_rock()
    # Chasm of the meditation place: rock in the middle, walls round it; the causeway of the gate stays
    v = land.VISTA
    a = np.arange(60) * math.tau / 60
    for name, r, inward, seed in (("vista_rock", 19 - 1.2 * np.sin(a * 5), False, 63), ("vista_wall", 35 - 2.0 * np.sin(a * 4 + 1), True, 64)):
        edge(name, np.stack([v[0] + np.cos(a) * r, v[1] + np.sin(a) * r], 1), seed, "moss", 1.8, inward, 1.0, (2.5, 5))
    for x0, x1, zz, inside in ((-16.5, -38.0, 21.6, -5), (-38.0, -16.5, -15.6, 5)):  # sides of the shelf with the old gate
        x = np.linspace(x0, x1, 12)
        line = np.stack([v[0] + x, v[1] + zz + 1.3 * np.sin(x * 0.7)], 1)
        band("vista_side%d" % (zz > 0), line, -15.0, lambda a, b, inside=inside: land.height(a, b + inside) + 0.3, 66, 1.0, 1.8, 0.9, (2, 4), 1.0, 0.03, 3, 0.34, smooth=0, lip=LIP, push=0.6, paint="moss", closed=False)
    # Banks of the river that stand high over the water
    for k, (p, y, _) in land._ARMS.items():
        t = np.gradient(p, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        for sg in (1, -1):
            n = np.stack([-t[:, 1], t[:, 0]], 1) * sg
            d = np.arange(1.0, 16.0, 0.4)
            q = []
            for o, b in zip(p, n):
                w = land.water_sd(o[0] + b[0] * d, o[1] + b[1] * d)
                q.append(o + b * d[int(np.argmax(w < 0.4))])
            q = np.array(q)
            far = 10.5 if k == "source" else 4.5
            up = land.height(q[:, 0] + n[:, 0] * far, q[:, 1] + n[:, 1] * far)
            high = up - y > 3.2
            high = np.convolve(high, np.ones(5), "same") > 1
            for j, run in enumerate(np.split(np.arange(len(q)), np.flatnonzero(np.diff(high.astype(int))) + 1)):
                if not high[run[0]] or len(run) < 7:
                    continue
                run = run[::3]
                line, yy, lv = q[run] + n[run] * ({"source": 2.6, "east": 1.0, "west": 0.6}[k] + {"source": 0.45, "east": 0.12, "west": 0.1}[k] * (up - y)[run, None]), up[run], y[run]  # the rock bulges out: leave the water open
                if sg < 0:
                    line, yy, lv = line[::-1], yy[::-1], lv[::-1]

                def pick(vals, line=line):
                    return lambda x, z: vals[np.argmin((x[:, None] - line[None, :, 0]) ** 2 + (z[:, None] - line[None, :, 1]) ** 2, 1)]
                band("bank_%s_%d_%d" % (k, sg, j), line, pick(lv - 2.0), pick(yy + 0.1), 70 + j + (sg > 0) * 20, 1.2, 2.2, 1.0, (3, 6), 1.1, 0.0, 4, 0.32, smooth=0, lip=LIP, push=0.5, paint="wet", closed=False)


def rocks(h):
    """Crags on the broken cliffs, boulders in the river, on the shores and in the open land."""
    r = np.random.default_rng(9)
    big = []
    p2 = land._POLY["p2"]
    for i in range(0, len(p2), 5):  # ragged teeth along the southern cliffs, as on the map
        x, z = p2[i] + r.uniform(-4, 4, 2)
        c = p2.mean(0)
        d = (c - (x, z)) / np.linalg.norm(c - (x, z))
        x, z = (x, z) + d * r.uniform(5, 12)
        if land.road_mask(np.array([x]), np.array([z]), 9)[0] > 0 or math.hypot(x - 270, z - 370) < 44 or math.hypot(x - 217, z - 328) < 24 or abs(x) > 700:
            continue
        big.append((x, z, r.uniform(6, 13), r.uniform(5, 17)))
    for i in range(26):
        x, z = r.uniform(110, 640), r.uniform(420, 660)
        if land.sdf(np.array([x]), np.array([z]), p2)[0] > 14 and math.hypot(x - 270, z - 370) > 52:
            big.append((x, z, r.uniform(7, 16), r.uniform(8, 24)))
    for x, z, q, up in ((105, -324, 8, 14), (56, -336, 8, 12), (112, -352, 7, 11), (300, 362, 6, 7), (262, 402, 7, 9), (294, 394, 6, 10)):
        big.append((x, z, q, up))
    for i, (x, z, q, up) in enumerate(big):
        y = float(land.sample(h, x, z))
        ridge = land.sdf(np.array([x]), np.array([z]), p2)[0] > -20
        mesa("crag%02d" % i, kland.rough_loop(float(x), float(z), q, 700 + i), y - 6, y + up, 720 + i, 1.2, 1.9, 1.0, (3, 6), 1.3, 0.24, 4, 0.28, round_top=1.8, paint="ridge" if ridge else "moss", jag=0.30)
    n = 0

    def stone(x, z, s, sink=0.15, paint="moss"):
        nonlocal n
        y = float(land.sample(h, x, z))
        boulder("b%03d" % n, (x, y + s * sink, z), (s * r.uniform(0.9, 1.4), s * r.uniform(0.6, 1.1), s * r.uniform(0.8, 1.2)), 900 + n, 2, paint=paint)
        n += 1
    for k, (p, y, s) in land._ARMS.items():  # river stones, thick at the cascades
        drops = [at for at, _ in land.DROPS[k]]
        for i in range(0, len(p), 2):
            near_drop = min(abs(s[i] - at - 1) for at in drops)
            if r.random() < (0.9 if near_drop < 7 else 0.20):
                side = r.choice((-1, 1)) * (r.uniform(0.25, 1.15) if near_drop < 7 else r.uniform(0.75, 1.25)) * land.HALF[k]
                t = p[min(i + 1, len(p) - 1)] - p[i - 1 if i else 0]
                t = t / max(np.linalg.norm(t), 1e-9)
                x, z = p[i] + np.array([-t[1], t[0]]) * side
                if land.road_mask(np.array([x]), np.array([z]), 4)[0] <= 0 and abs(x) < 716:
                    stone(x, z, r.uniform(0.5, 1.7) * (0.6 if k == "source" else 1.0), 0.25, "wet")
    for k in [k for k in land.LAKES if k != "fall"]:  # shores
        p = land._POLY[k]
        for i in range(0, len(p), 3):
            if r.random() < 0.55:
                x, z = p[i] + r.uniform(-3, 3, 2)
                x = float(land.wrap(x, 0)[0])
                if abs(x) < 712 and math.hypot(x - 470, z - 120) > 42 and math.hypot(x - 262, z + 226) > 13:
                    stone(x, z, r.uniform(0.5, 2.0), 0.2, "wet")
    for name, step in [("p0", 9), ("p1", 9), ("p2", 7), ("p3", 9), ("s2", 9), ("s4", 6), ("s0", 7), ("s1", 7)]:  # fallen blocks under the cliffs
        p = kit.smooth_loop(land._POLY[name], 1)
        cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
        for at in np.arange(0, cum[-1], step):
            if r.random() < 0.35:
                continue
            c = np.array([np.interp(at + e, cum, p[:, k]) for e in (-1, 1) for k in (0, 1)]).reshape(2, 2)
            t = c[1] - c[0]
            out = np.array([t[1], -t[0]]) / max(np.linalg.norm(t), 1e-9)
            c = c.mean(0)
            if land.sdf(np.array([c[0] + out[0]]), np.array([c[1] + out[1]]), land._POLY[name])[0] > 0:
                out = -out
            for k in range(r.integers(2, 5)):
                x, z = c + out * r.uniform(4.5, 13) + r.uniform(-4, 4, 2)
                s = r.uniform(0.5, 2.8) * (1.25 if k == 0 else 0.7)
                if land.road_mask(np.array([x]), np.array([z]), 6)[0] <= 0 and land.water_sd(np.array([x]), np.array([z]))[0] < -1 and max(abs(x), abs(z)) < 712 and math.hypot(x - 270, z - 370) > 34 and land.city_r(x, z) < -8:
                    stone(x, z, s, 0.1, "ridge" if name in ("p2", "s2") else "moss")
    n0 = n
    tries = 0
    while tries < 1500 and n < n0 + 420:
        tries += 1
        x, z = r.uniform(-712, 712, 2)
        if land.open_ground(x, z)[0] < 1:
            continue
        for k in range(r.integers(1, 4)):
            o = r.uniform(-3, 3, 2) * (k > 0)
            stone(x + o[0], z + o[1], r.uniform(0.5, 2.6) / (1 + k * 0.7))


# ---------------------------------------------------------------- water
def clipped(v, col, faces, p, n):
    """The part of a flat mesh on the side of p that n = (x, z) points to. Cut edges keep their values."""
    d = [(q[0] - p[0]) * n[0] + (-q[1] - p[1]) * n[1] for q in v]
    made, out = {}, []

    def cut(a, b):
        k = (min(a, b), max(a, b))
        if k not in made:
            t = d[k[0]] / (d[k[0]] - d[k[1]])
            made[k] = len(v)
            v.append(tuple(np.array(v[k[0]]) * (1 - t) + np.array(v[k[1]]) * t))
            col.append(tuple(np.array(col[k[0]]) * (1 - t) + np.array(col[k[1]]) * t))
        return made[k]
    for f in faces:
        g = []
        for a, b in zip(f, f[1:] + f[:1]):
            if d[a] >= 0:
                g.append(a)
            if (d[a] >= 0) != (d[b] >= 0) and abs(d[a] - d[b]) > 1e-9:
                g.append(cut(a, b))
        if len(g) > 2:
            out.append(tuple(g))
    return out


def current(x, z):
    """Direction and strength of the river at points near it. Where the arms part, and where both ends meet at the edge of the map, it is calm."""
    f, all_ = np.zeros((len(x), 2)), np.full(len(x), 1e-9)
    for k, (p, y, s) in land._ARMS.items():
        t = np.gradient(p, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        d, i = land._TREE[k].query(np.stack([x, z], 1))
        w = np.exp(-(d / 7.0) ** 2) + 1e-7
        force = land.smooth(2, 20, s[i]) if k != "source" else 1 - 0.6 * land.smooth(s[-1] - 22, s[-1], s[i])
        f += (w * force * (1 - land.smooth(670, 716, np.abs(x))))[:, None] * t[i]
        all_ += w
    return f / all_[:, None]


def water_mesh():
    """Lakes and river; the falls are made by build_falls.py. Vertex colour: r foam, gb flow direction, a distance from the bank.
    No two sheets of water may lie over each other: both would show, with the edge of the upper one."""
    v, f, col = [], [], []

    def sheet(x, z, sd, y, flow, deep=14.0, bright=1.0):
        on = sd > -5
        j, i = np.nonzero(on[:-1, :-1] | on[1:, :-1] | on[:-1, 1:] | on[1:, 1:])
        idx, made = {}, []
        for a, b in zip(j, i):
            q = []
            for c in ((a, b), (a + 1, b), (a + 1, b + 1), (a, b + 1)):
                if c not in idx:
                    idx[c] = len(v)
                    v.append((x[c], -z[c], y))
                    t = flow(x[c], z[c])
                    col.append((0.0, 0.5 + 0.5 * t[0], 0.5 + 0.5 * t[1], float(np.clip(sd[c] / deep, 0, bright))))
                q.append(idx[c])
            made.append(tuple(q))
        return made
    step = 5.0
    ax = np.arange(int(land.W / step) + 1) * step - land.W / 2
    x, z = np.meshgrid(ax, ax)
    drift = lambda a, b: (0.2 * math.sin(b / 23), 0.2 * math.cos(a / 19))  # noqa: E731
    for k, (_, y) in land.LAKES.items():
        if k != "fall":  # the river fills that one, see below
            f += sheet(x, z, land.spread(partial(land.lake_sd, k), x, z) + 2.0, y, drift)
    f += sheet(x, z, land.vault_sd(x, z) + 3.0, land.VAULT["water"], drift, bright=0.30)
    # The river parts behind the city: one sheet there, and each arm begins where that one ends
    fork = land.WEST[0]
    gx, gz = np.meshgrid(np.arange(-34, 34.1, 2.0) + fork[0], np.arange(-34, 34.1, 2.0) + fork[1])
    flows = current(gx.ravel(), gz.ravel()).reshape(gx.shape + (2,))
    look = {(a, b): flows[j, i] for j, (r, q) in enumerate(zip(gx, gz)) for i, (a, b) in enumerate(zip(r, q))}
    middle = sheet(gx, gz, land.river(gx, gz)[0] + 0.8, land.POND, lambda a, b: look[(a, b)], deep=7.0)
    for k, (p, y, s) in land._ARMS.items():
        t = np.gradient(p, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        half = land.HALF[k] + (2.6 if k == "source" else 4.5)
        drops = land.DROPS[k]
        o, across = len(v), 13
        if k == "source":  # from the spring in the notch of the crater to the fork
            first, last = int(np.argmin(np.abs(s - 37))), int(np.argmin(np.abs(s - s[-1] + 25)))
            middle = clipped(v, col, middle, p[last], t[last])
        else:
            first, last = int(np.argmin(np.abs(s - 25))), len(p) - 1
            middle = clipped(v, col, middle, p[first], -t[first])
        o = len(v)
        rows = [i for i in range(first, last + 1) if i in (first, last) or i % 3 == 0 or min(abs(s[i] - at - 1) for at, _ in drops) < 6]
        # At a fall the upper water ends at the lip and the lower water begins under it; the curtain hangs between them
        level = []
        for i in rows:
            over = [at for at, d in drops if at - 1.0 < s[i] < at + 1.5 + d * 0.22]
            level.append(y[i] if not over else y[int(np.argmin(np.abs(s - over[0] + 3)))] if s[i] < over[0] - 0.1 else y[int(np.argmin(np.abs(s - over[0] - 6)))])
        for j in range(len(rows) - 1, 0, -1):
            if level[j - 1] - level[j] > 0.5:
                rows.insert(j, rows[j - 1])  # the same row again, at the lower level
                level.insert(j, level[j])
        steps = {j for j in range(1, len(rows)) if rows[j] == rows[j - 1]}
        w = np.linspace(-1, 1, across)
        for n, (i, high) in enumerate(zip(rows, level)):
            foam = max(math.exp(-max(0.0, abs(s[i] - at - 1.0 - d * 0.1) - 0.8) / (1.6 + d * 0.5)) for at, d in drops)
            wide = half + 9.0 * math.exp(-(math.dist(p[i], (77, -323.5)) / 7.5) ** 2) * (y[i] < 5)  # pool of the great waterfall
            c = p[i] + np.array([-t[i][1], t[i][0]]) * (wide * w)[:, None]
            if n + 1 in steps:  # right up to the curtain
                c += t[i] * (min(at for at, _ in drops if at > s[i]) + 0.5 - s[i])
            sd = np.maximum(land.river(c[:, 0], c[:, 1])[0], land.lake_sd("fall", c[:, 0], c[:, 1])) + 0.8
            go = current(c[:, 0], c[:, 1])
            rise = float(land.smooth(37, 50, s[i])) if k == "source" else 1.0  # the spring comes out of the ground
            for q in range(across):
                v.append((c[q, 0], -c[q, 1], high - 1.3 * (1 - rise) + 0.06 * math.sin(i * 1.7 + q * 2.1) * foam))
                col.append((foam, go[q, 0] * 0.5 + 0.5, go[q, 1] * 0.5 + 0.5, float(np.clip(sd[q] / 7, 0, 1)) * rise))
        made = [(o + i * across + q, o + (i + 1) * across + q, o + (i + 1) * across + q + 1, o + i * across + q + 1) for i in range(len(rows) - 1) if i + 1 not in steps for q in range(across - 1)]
        if k != "source":  # both ends meet at the edge of the map
            g = -1 if k == "west" else 1
            made = clipped(v, col, made, (g * land.W / 2, 0), (-g, 0))
        f += made
    f += middle
    used = sorted({i for q in f for i in q})
    at = {i: n for n, i in enumerate(used)}
    v, col, f = [v[i] for i in used], [col[i] for i in used], [tuple(at[i] for i in q) for q in f]
    me = bpy.data.meshes.new("water")
    me.from_pydata(v, [], f)
    me.update()
    up = np.zeros(len(me.polygons) * 3)
    me.polygons.foreach_get("normal", up)
    flip = [i for i, q in enumerate(up.reshape(-1, 3)[:, 2]) if q < 0]
    for i in flip:
        me.polygons[i].flip()
    ob = bpy.data.objects.new("water", me)
    bpy.context.scene.collection.objects.link(ob)
    c = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    c.data.foreach_set("color", np.array(col, "f").ravel())
    me.color_attributes.active_color = c
    me.uv_layers.new(name="UVMap")
    print("PART water", len(f), "faces")
    return ob


def water():
    kit.reset()
    kland.split(water_mesh(), "Water")
    kit.export("virelia_water.glb")


# ---------------------------------------------------------------- paint
def paint_ground(h, bvh):
    n, m = 2048, 1024
    x, z = land.grid(m)
    up = kland.up
    y = up(h, m)
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * land.STEP)
    gz = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * land.STEP)
    slope = up(np.hypot(gx, gz), m)
    n1, n2, n3 = (kit.fft_noise(m, b, seed=s) for b, s in ((1.9, 71), (1.5, 72), (1.2, 73)))
    wood = land.forest(x, z) * land.spread(land.open_ground, x, z)
    wood = np.clip(np.clip(land.ndimage.gaussian_filter(wood, 3, mode="wrap"), 0, 1) * 1.15 + (n2 - 0.5) * 0.35, 0, 1)
    col = np.zeros((m, m, 3))
    col[:] = (0.50, 0.55, 0.29)  # meadow

    def mix(c, w):
        nonlocal col
        col = col * (1 - w[..., None]) + np.array(c) * w[..., None]
    mix((0.60, 0.60, 0.33), np.clip((n1 - 0.5) * 2.4, 0, 1) * 0.75)
    mix((0.38, 0.49, 0.25), np.clip((0.48 - n1) * 2.6, 0, 1) * 0.75)
    mix((0.235, 0.33, 0.165), wood * 0.92)  # moss of the woods, with brown leaves between
    mix((0.33, 0.275, 0.17), wood * np.clip((n3 - 0.52) * 4, 0, 1) * 0.75)
    wet = land.spread(land.water_sd, x, z)
    shore = 1 - land.smooth(2, 13, -wet + (n2 - 0.5) * 9)
    mix((0.36, 0.42, 0.24), (1 - land.smooth(6, 34, -wet + (n1 - 0.5) * 22)) * 0.6)
    beach = np.zeros((m, m))
    for k, reach in (("nw", 26), ("north", 26), ("east", 34), ("sw", 30)):
        beach = np.maximum(beach, 1 - land.smooth(reach * 0.45, reach, -land.lake_sd(k, x, z) + (n2 - 0.5) * 14))
    mix((0.66, 0.58, 0.41), beach * 0.92)
    mix((0.40, 0.37, 0.28), shore * (1 - beach) * 0.8)
    mix((0.44, 0.40, 0.28), land.smooth(0, 4, wet) * 0.9)
    south = land.smooth(-14, 10, land.sdf(x, z, land._POLY["p2"]) + (n1 - 0.5) * 26)
    mix((0.55, 0.49, 0.35), south * np.clip(0.25 + (n1 - 0.4) * 2.2, 0, 1) * 0.8)
    rock = np.clip((slope - 0.45) / 0.5, 0, 1)
    mix((0.40, 0.375, 0.30), rock * 0.7)
    road = land.spread(land.road_mask, x, z)
    trail = np.clip(road * 1.25 + (n3 - 0.5) * 0.6 * (road > 0.02), 0, 1) * (1 - land.smooth(-3, 0, wet))
    mix((0.60, 0.485, 0.33), trail * 0.88)
    town = land.smooth(120, 108, land.town_r(x, z)[0]) * land.town_side(land.town_r(x, z)[1])
    mix((0.47, 0.50, 0.28), town * 0.4)
    k = 512
    gx_, gz_ = land.grid(k)
    p = np.stack([gx_, -gz_, land.sample(h, gx_, gz_) + 0.85], -1).reshape(-1, 3)
    ao, lit = kland.rays(p, np.tile((0.0, 0.0, 1.0), (len(p), 1)), bvh, 8, 34)
    ao, lit = up(ao.reshape(k, k), m), up(lit.reshape(k, k), m)
    lit = lit * (1 - 0.62 * np.clip(wood * 1.3 - 0.2, 0, 1) * (0.6 + 0.8 * n3))  # shade of the crowns, seen from afar
    col *= (0.66 + 0.34 * np.clip(ao * 1.15, 0, 1))[..., None]
    big = np.dstack([up(col[..., c], n) for c in range(3)])
    big *= (0.94 + 0.12 * kit.fft_noise(n, 1.1, seed=74))[..., None]
    kit.save_png(os.path.join(kit.TEX, "virelia_ground_paint.png"), big)
    vis0 = land.near(x, z, land.VISTA)
    grass = np.clip(1.15 - rock * 1.6 - trail * 1.6 - beach * 1.1 - land.smooth(-3, 0, land.water_sd(x, z)) * 2 * (vis0 > 20) - land.city_zone(x, z) * 2 * (z > -24) * (land.city_r(x, z) > 7.5) - south * 0.45, 0, 1)
    vault = land.near(x, z, land.CENTRES["sunken_vault"])
    vis = land.near(x, z, land.VISTA)
    grass *= (vault > 60.5 * land.VAULT_K) * (land.vault_bay(x, z, 3.0) < 0.05) * ((vis > 36) | (y > 1.0) & (vis > 20) | (vis < 18) & (np.hypot(x - land.VISTA[0], z - land.VISTA[1] - 5) > 10))
    grass *= 1 - (np.abs(x - 275) < 4.5) * (np.abs(z + 235) < 11)  # pier of the lagoon
    r, a = land.town_r(x, z)
    grass *= 1 - (land.smooth(114, 108, r) * land.town_side(a)) * 0.75
    ib.save_rgba(os.path.join(kit.TEX, "virelia_ground_mask.png"), np.dstack([grass, trail, lit, np.clip(wood, 0, 1) * (vault > 50) * (land.vault_bay(x, z, 3.0) < 0.05) * (1 - land.smooth(-3, 0, land.water_sd(x, z)))]))


def detail_texture():
    """Close-up paint, one tile is 8 m: r grass strokes, g leaf litter and soil, b trodden stones."""
    from PIL import Image, ImageDraw, ImageFilter
    n = 1024
    r = np.random.default_rng(4)

    def strokes(count, base, draw):
        im = Image.new("L", (n, n), base)
        d = ImageDraw.Draw(im)
        for i in range(count):
            px, pz = r.uniform(0, n, 2)
            shape = draw(i / count)
            for ox in (-n, 0, n):
                for oz in (-n, 0, n):
                    if -90 < px + ox < n + 90 and -90 < pz + oz < n + 90:
                        d.polygon([(px + ox + a, pz + oz + b) for a, b in shape[0]], fill=shape[1])
        return np.asarray(im.filter(ImageFilter.GaussianBlur(0.7)), float) / 255

    def blade(t):
        a, L, w = r.uniform(0, math.tau), r.uniform(18, 52), r.uniform(1.5, 3.6)
        c, s = math.cos(a), math.sin(a)
        b = r.uniform(-9, 9)
        return [(-s * w, c * w), (c * L * .5 - s * (w + b), s * L * .5 + c * (w + b)), (c * L, s * L), (c * L * .5 + s * (w - b), s * L * .5 - c * (w - b)), (s * w, -c * w)], int(np.clip(118 + t * 80 + r.normal(0, 22), 60, 245))

    def leaf(t):
        a, L, w = r.uniform(0, math.tau), r.uniform(9, 24), r.uniform(4, 9)
        c, s = math.cos(a), math.sin(a)
        return [(-c * L, -s * L), (-s * w - c * L * .2, c * w - s * L * .2), (c * L, s * L), (s * w - c * L * .2, -c * w - s * L * .2)], int(np.clip(130 + t * 50 + r.normal(0, 34), 50, 250))
    _, e, cnt = kit.worley(n, 13, 5, warp=0.05)
    idx = kit.worley(n, 13, 5, warp=0.05)[0]
    stones = np.random.default_rng(6).uniform(0.62, 1.0, cnt)[idx] * np.clip(e / 0.010, 0.45, 1)
    grass, litter = strokes(9000, 96, blade), strokes(5200, 90, leaf)
    kit.save_png(os.path.join(kit.TEX, "virelia_detail.png"), np.dstack([grass, litter, stones * (0.85 + 0.15 * kit.fft_noise(n, 1.4, seed=7))]))
    kit.save_png(os.path.join(kit.TEX, "virelia_detail_normal.png"), kit.height_to_normal(np.clip(e / 0.03, 0, 1) ** 0.5 * 0.6 + litter * 0.5 + grass * 0.4, 3.0))


def main():
    kit.reset()
    os.makedirs(kit.TEX, exist_ok=True)
    if "water" in sys.argv:
        return water()
    if "detail" in sys.argv:
        return detail_texture()
    h = land.height_grid()
    kland.save_height(h)
    os.replace(os.path.join(kit.OUT, "kessara_height.exr"), os.path.join(kit.OUT, "virelia_height.exr"))
    if "height" in sys.argv:
        return
    ground = kland.ground_mesh(h, 0.26)
    rims()
    rocks(h)
    for o in list(kit.ROCKS):
        v, _ = kit.mesh_arrays(o)
        if not len(v) or not np.isfinite(v).all() or np.abs(v).max() > 900:
            print("BAD ROCK left out:", o.name, flush=True)
            kit.ROCKS.remove(o)
            bpy.data.objects.remove(o)
    bvh = kit.bvh_of(kit.ROCKS + [ground])
    print("STAGE shapes done", len(kit.ROCKS), flush=True)
    if "notex" not in sys.argv:
        paint_ground(h, bvh)
        print("STAGE paint done", flush=True)
    if "texonly" in sys.argv:
        return
    rock = kland.join_rocks(kit.ROCKS, "rock")
    rock.data.attributes.new("rubble", "FLOAT", "POINT")  # none here, but the baker asks for it
    kland.bake_rock(rock, bvh)
    rock.data.shade_smooth()
    rock.data.set_sharp_from_angle(angle=math.radians(38))
    print("PART cliffs", sum(len(p.vertices) - 2 for p in rock.data.polygons), "tris")
    kland.split(rock, "Cliff")
    v = np.array([tuple(q.co) for q in ground.data.vertices])
    gx = (land.sample(h, v[:, 0] + 2, -v[:, 1]) - land.sample(h, v[:, 0] - 2, -v[:, 1])) / 4
    gz = (land.sample(h, v[:, 0], -v[:, 1] + 2) - land.sample(h, v[:, 0], -v[:, 1] - 2)) / 4
    nrm = np.stack([-gx, gz, np.ones(len(v))], 1)
    kland.split(ground, "Ground", nrm / np.linalg.norm(nrm, axis=1, keepdims=True))
    kit.export("virelia_land.glb")
    water()


if __name__ == "__main__":
    main()
