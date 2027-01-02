# Builds the ground, cliffs, stone bridges, arches, lava surfaces and painted ground textures of Ignis Prime.
# Run: python build_land.py [notex | texonly | rocktex | bits]   (needs the bpy module; bits = only the scattered small models)
import importlib.util
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ignis_land as land
import ignis_mountains as mountains
import kit
from kit import band, boulder, mesa

spec = importlib.util.spec_from_file_location("kessara_build_land", os.path.join(HERE, "..", "kessara", "build_land.py"))
kland = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = kland  # its worker processes look it up by name
spec.loader.exec_module(kland)
kland.land = land  # its ground_mesh and split work on any land module

kit.OUT = os.path.join(kit.ROOT, "assets", "models", "worlds", "ignis")
kit.TEX = os.path.join(kit.ROOT, "assets", "textures", "ignis")
kit.SUN = Vector((-0.60, 0.52, 0.52)).normalized()  # same as IgnisLook.TO_SUN
kit.PAINTS.update({"basalt": ((0.29, 0.26, 0.275), (0.19, 0.165, 0.18), (0.33, 0.29, 0.29)), "rust": ((0.40, 0.29, 0.255), (0.28, 0.195, 0.18), (0.42, 0.34, 0.31)),
                   "sulfur": ((0.40, 0.34, 0.25), (0.28, 0.225, 0.19), (0.70, 0.64, 0.24)), "scoria": ((0.185, 0.165, 0.185), (0.105, 0.09, 0.11), (0.23, 0.20, 0.215)),
                   "obsidian": ((0.22, 0.20, 0.27), (0.13, 0.12, 0.17), (0.34, 0.31, 0.37))})
LIP = [(1.6, 0.10), (3.4, -0.25), (6.0, -1.6)]


def save_rgba(path, rgba):
    h, w = rgba.shape[:2]
    img = bpy.data.images.new("t", w, h, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.alpha_mode = "CHANNEL_PACKED"
    img.pixels.foreach_set(np.clip(rgba, 0, 1).astype("f")[::-1].ravel())
    img.filepath_raw, img.file_format = path, "PNG"
    img.save()


# ---------------------------------------------------------------- rock
def level(x, z):
    return land.height(x, z, False)


def rims():
    lava = land.LAVA - 2
    line = land.river_line()
    cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    s = np.arange(0, cum[-1], 4.0)
    p = np.stack([np.interp(s, cum, line[:, k]) for k in (0, 1)], 1)
    t = np.gradient(p, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    for side, sg in (("south", 1), ("north", -1)):
        n = np.stack([-t[:, 1], t[:, 0]], 1) * sg
        q = []
        for a, b in zip(p, n):  # walk from the middle to the bank, bays included
            d = np.arange(2.0, 90.0, 0.5)
            sd = land.lava_sd(a[0] + b[0] * d, a[1] + b[1] * d)
            q.append(a + b * d[np.argmax(sd < 0.3)])
        q = np.array(q)
        open_ = np.array([max(land.sdf(np.array([v[0]]), np.array([v[1]]), b)[0] for b in [*land.BAYS, land.GORGE]) > -3 for v in q])
        cuts = np.flatnonzero(np.diff(open_.astype(int))) + 1
        for i, run in enumerate(np.split(np.arange(len(q)), cuts)):
            if open_[run[0]] or len(run) < 4:
                continue
            r = q[run] if sg > 0 else q[run][::-1]
            band("river_%s_%d" % (side, i), r, lava, level, 40 + i + (sg > 0) * 10, 1.5, 2.6, 1.1, (3, 7), 1.2, 0.0, 4, 0.30, smooth=0, lip=LIP, push=0.8, paint="basalt", closed=False)
    for i, b in enumerate(land.BAYS):  # no rim where a bay opens into the river: it would stand across the lava
        b = np.array(b)
        if np.sum(b[:, 0] * np.roll(b[:, 1], -1) - np.roll(b[:, 0], -1) * b[:, 1]) > 0:
            b = b[::-1]
        wet = land.river_sd(b[:, 0], b[:, 1]) > -1.0
        k = int(np.argmax(wet))
        b, wet = np.roll(b, -k, 0), np.roll(wet, -k)
        for j, run in enumerate(np.split(np.arange(len(b)), np.flatnonzero(np.diff(wet.astype(int))) + 1)):
            if not wet[run[0]] and len(run) > 3:
                band("bay_%d_%d" % (i, j), b[run], lava, level, 60 + i + j * 7, 1.5, 2.6, 1.1, (3, 7), 1.2, 0.0, 4, 0.30, smooth=0, lip=LIP, push=0.8, paint="basalt", closed=False)
    # Walls of the city basin; low where the river falls in
    def basin_rim(x, z):
        gx, gz = (land.sdf(x + a, z + b, land.GORGE) - land.sdf(x - a, z - b, land.GORGE) for a, b in ((0.5, 0), (0, 0.5)))
        k = np.maximum(np.hypot(gx, gz), 1e-6)
        out = np.minimum(land.height(x - gx / k * 5, z - gz / k * 5), land.CITY_TOP)
        return np.where(land.river_sd(x - gx / k * 5, z - gz / k * 5) > -2.0, land.LAVA - 0.5, np.maximum(out, land.LAVA - 0.5))
    band("basin", land.GORGE, land.DEEP - 2, basin_rim, 91, 1.2, 2.2, 1.1, (3, 7), 1.2, 0.0, 4, 0.34, smooth=0, inward=True, lip=LIP, push=0.8, paint="scoria")
    a = np.arange(56) * math.tau / 56
    r = np.arange(8, 32, 0.1)
    loop = []
    for q in a:
        px, pz = land.ISLE[0] + np.cos(q) * r, land.ISLE[1] + np.sin(q) * r
        k = int(np.argmax(land.isle_sd(px, pz) < 0))
        loop.append((px[k], pz[k]))
    band("isle", np.array(loop), land.DEEP - 2, lambda x, z: np.full(x.shape, land.CITY_TOP), 93, 1.1, 2.6, 1.2, (3, 7), 1.3, 0.0, 5, 0.34, smooth=0, lip=LIP, push=0.8, paint="scoria")
    band("volcano_mouth", land.VOLCANO, land.VOLCANO_LAVA - 3, lambda x, z: level(x, z) - 0.4, 71, 1.6, 2.4, 1.2, (3, 6), 1.2, 0.0, 3, 0.30, smooth=0, inward=True, lip=LIP, push=0.6, paint="basalt")

    def edge(name, loop, seed, paint, butt, slope=0.0):
        s = np.array(loop)
        t = np.roll(s, -1, 0) - np.roll(s, 1, 0)
        t /= np.linalg.norm(t, axis=1, keepdims=True)
        n = np.stack([t[:, 1], -t[:, 0]], 1)
        n *= 1 if np.sum(s[:, 0] * np.roll(s[:, 1], -1) - np.roll(s[:, 0], -1) * s[:, 1]) > 0 else -1
        hi = land.height(s[:, 0] - n[:, 0] * 7, s[:, 1] - n[:, 1] * 7)
        lo = land.height(s[:, 0] + n[:, 0] * 9, s[:, 1] + n[:, 1] * 9)
        mid = land.height(s[:, 0], s[:, 1])
        ramp = hi - lo < 4.0
        for q in (-1, 1):
            ramp |= np.roll(ramp, q)
        hi, lo = np.where(ramp, np.minimum(mid, np.minimum(hi, lo)) - 2.5, hi + 0.2), np.where(ramp, np.minimum(mid, np.minimum(hi, lo)) - 5, lo - 2)

        def pick(vals):
            return lambda x, z: vals[np.argmin((x[:, None] - s[None, :, 0]) ** 2 + (z[:, None] - s[None, :, 1]) ** 2, 1)]
        band(name, loop, pick(lo), pick(hi), seed, 1.3, butt, 1.4 if slope else 1.0, (3, 7), 0.75 if slope else 1.3, 0.02, 4, 0.30, smooth=0, lip=LIP, push=1.0, paint=paint,
             batter=lambda x, z: slope * land.sample(land.open_land.cache, x, z))

    land.open_land.cache = land.open_land(*land.grid(land.N))
    for i, (loop, _, paint) in enumerate(land.PLATEAUS):
        edge("plateau%d" % i, loop, 11 + i * 2, paint, 3.0, 0.30)
    for i, (loop, _, paint) in enumerate(land.STEPS):
        edge("step%d" % i, loop, 31 + i * 2, paint, 2.2)
    a = np.arange(48) * math.tau / 48  # broken lip of the Cinder Rift, open where the roads come in
    r = land.RIFT_RIM - 5 - 5 * np.sin(a * 5) - 3 * np.sin(a * 9 + 1)
    rift(a, r)


def rift(a, r):
    p = np.stack([-340 + np.cos(a) * r, 320 + np.sin(a) * r], 1)
    way = np.minimum(*(land.seg_dist(p[:, 0], p[:, 1], land.chaikin(land.ROADS[k], 3, False), False)[0] for k in (7, 14))) < 17
    k = int(np.argmax(way))
    p, way = np.roll(p, -k, 0), np.roll(way, -k)
    for i, run in enumerate(np.split(np.arange(len(p)), np.flatnonzero(np.diff(way.astype(int))) + 1)):
        if not way[run[0]] and len(run) > 3:
            loop = np.vstack([land.chaikin(p[run], 2, False)])
            band("rift_%d" % i, loop[::-1], land.RIFT_FLOOR - 2, lambda x, z: land.height(-340 + (x + 340) * 1.16, 320 + (z - 320) * 1.16, True) - 0.2, 81 + i, 1.3, 2.4, 1.0, (3, 6), 1.2, 0.0, 3, 0.3,
                 smooth=0, lip=LIP, push=0.8, paint="basalt", closed=False)


def tube(name, path, wide, thick, seed, paint="basalt", flat=False, ring=14):
    """Rock along a path: natural arches and, with flat=True, bridges with a level top."""
    p = land_path(path)
    t = np.gradient(p, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    side = np.cross(t, (0.0, 1.0, 0.0)) if flat else np.tile(np.cross(p[-1] - p[0], (0, 1.0, 0)), (len(p), 1))
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    up = np.cross(side, t)
    u = np.linspace(0, 1, len(p))
    v = []
    for i in range(len(p)):
        swell = 1 + 0.55 * abs(2 * u[i] - 1) ** 2.2
        for a in np.arange(ring) * math.tau / ring:
            c, s = math.cos(a), math.sin(a)
            c, s = math.copysign(abs(c) ** 0.7, c), math.copysign(abs(s) ** 0.7, s)
            v.append(p[i] + side[i] * c * wide / 2 * swell + up[i] * s * thick / 2 * swell)
    v = np.array(v)
    nz = np.stack([kit.value_noise3(v / 5.5, seed + k) for k in range(3)], 1) + 0.45 * np.stack([kit.value_noise3(v / 1.9, seed + 9 + k) for k in range(3)], 1)
    top = np.tile(np.sin(np.arange(ring) * math.tau / ring) > 0.05, len(p))
    v = v + nz * thick * 0.24 * np.where(flat & top, 0.0, 1.0)[:, None]
    if flat:
        lid = np.repeat(p[:, 1], ring) + thick / 2
        v[:, 1] = np.where(top, np.minimum(lid, np.maximum(v[:, 1], lid - 0.35)), np.minimum(v[:, 1], lid - 0.3))
    f = [(i * ring + k, i * ring + (k + 1) % ring, (i + 1) * ring + (k + 1) % ring, (i + 1) * ring + k) for i in range(len(p) - 1) for k in range(ring)]
    f += [tuple(range(ring))[::-1], tuple((len(p) - 1) * ring + k for k in range(ring))]
    me = bpy.data.meshes.new(name)
    me.from_pydata([(a, -c, b) for a, b, c in v], [], f)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob["col"], ob["paint"], ob["grp"] = True, paint, "land"
    kit.ROCKS.append(ob)


def land_path(path, step=1.3):
    p = np.array(path, float)
    cum = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    s = np.linspace(0, cum[-1], max(8, int(cum[-1] / step)))
    return np.stack([np.interp(s, cum, p[:, k]) for k in range(3)], 1)


def arches(h):
    for i, (a, b, w) in enumerate(land.BRIDGES):
        a, b = np.array(a, float), np.array(b, float)
        d = (b - a) / np.linalg.norm(b - a)
        a, b = a - d * 7, b + d * 7
        ya, yb = (float(land.sample(h, *q)) for q in (a, b))
        pts = [(a[0] + (b[0] - a[0]) * t, ya + (yb - ya) * t + 1.2 * math.sin(math.pi * t) - 2.45, a[1] + (b[1] - a[1]) * t) for t in np.linspace(0, 1, 14)]
        tube("bridge%d" % i, pts, w, 5.0, 400 + i * 20, flat=True)
    for i, (a, b, up) in enumerate(land.ARCHES):
        a, b = np.array(a, float), np.array(b, float)
        ya, yb = (float(land.sample(h, *q)) - 3 for q in (a, b))
        lean = np.array([-(b - a)[1], (b - a)[0]]) * 0.10 * (1 if i % 2 else -1)
        pts = []
        for t in np.linspace(0, math.pi, 22):
            k = 0.5 - 0.5 * math.cos(t)
            q = a + (b - a) * k + lean * math.sin(t)
            pts.append((q[0], ya + (yb - ya) * k + (up + 3) * math.sin(t) ** 0.8, q[1]))
        tag = "rust" if land.ash(np.array(a[0]), np.array(a[1])) > 0.5 else "basalt"
        tube("arch%d" % i, pts, up * 0.30, up * 0.26, 500 + i * 20, paint=tag)


def outcrops(h):
    gx, gz = land.grid(land.N)
    wild = land.wild(gx, gz)

    def WILD(x, z):
        return float(land.sample(wild, np.array([x]), np.array([z]))[0])
    kland.mountain_mesh(mountains.field(h), mountains.PAINTS, 0.32)
    # Crags round the mouth of the volcano, open where the path and the lava come through
    r = np.random.default_rng(76)
    trail, _ = land._TRAIL
    line = np.array(land.VOLCANO)
    mid = line.mean(0)
    cum = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    for i, s in enumerate(np.arange(0, cum[-1], 15.0)):
        q = np.array([np.interp(s, cum, line[:, k]) for k in (0, 1)])
        q = q + (q - mid) / np.linalg.norm(q - mid) * r.uniform(10, 22)
        rad = r.uniform(4.5, 8.5)
        if np.hypot(*(trail - q).T).min() < rad + 9 or min(np.hypot(*(p - q).T).min() for p, _, _ in land.flows()) < rad + 7:
            continue
        x, z = land.wrap(*q)
        y = float(land.sample(h, x, z))
        mesa("crag%02d" % i, kland.rough_loop(float(x), float(z), rad, 700 + i), y - 9, y + r.uniform(6, 15), 720 + i, 1.2, 1.6, 1.0, (3, 6), 1.2, 0.34, 4, 0.28, round_top=2.0, paint="obsidian", jag=0.35)
    for i, (x, z, rad, up, *paint) in enumerate(land.CRAGS):  # jagged peaks round Cinderforge
        y = float(land.sample(h, x, z))
        mesa("peak%02d" % i, kland.rough_loop(x, z, rad, 780 + i), y - 8, y + up, 800 + i, 1.0, 1.7, 1.2, (3, 6), 1.5, 0.30, 5, 0.30, round_top=1.6, paint=paint[0] if paint else "scoria", jag=0.36)
    r = np.random.default_rng(78)
    n = 0
    while n < 95:  # low broken ledges in the open land
        x, z = r.uniform(-690, 690, 2)
        a, b = np.array([x]), np.array([z])
        rad = r.uniform(3.5, 9.0)
        if WILD(x, z) < 0.95 or any(math.hypot(x - q[0], z - q[1]) < q[2] * 1.4 + rad for q in land.BUTTES):
            continue
        y = float(land.sample(h, x, z))
        tag = "sulfur" if land.sulfur_mask(a, b)[0] > 0.5 else ("rust" if land.ash(a, b)[0] > 0.55 else "basalt")
        mesa("ledge%03d" % n, kland.rough_loop(x, z, rad, 1300 + n), y - 3.5, y + r.uniform(1.4, 4.2), 1500 + n, 1.3, 1.5, 0.8, (2, 4), 0.9, 0.12, 3, 0.26, round_top=0.8, paint=tag, jag=0.30)
        n += 1
    r = np.random.default_rng(77)
    n = 0
    while n < 380:
        x, z = r.uniform(-700, 700, 2)
        a, b = np.array([x]), np.array([z])
        if land.road_mask(a, b, 7)[0] > 0 or land.city_zone(a, b)[0] > 0.02 or land.lava_sd(a, b)[0] > -7 or land.pool_sd(a, b)[0] > -4 or land.volcano_sd(a, b)[0] > -20:
            continue
        if any(land.near(a, b, c)[0] < c[2] + 8 for c in land.RESERVED.values()) or any(land.near(a, b, c)[0] < 48 for c in land.CENTRES.values()) or land.near(a, b, (-40, -490))[0] < 72:
            continue
        if abs(x - land.DOCK[0]) < 125 and abs(z - land.DOCK[1]) < 95:
            continue
        y = float(land.sample(h, x, z))
        tag = "sulfur" if land.sulfur_mask(a, b)[0] > 0.5 else ("rust" if land.ash(a, b)[0] > 0.6 else "basalt")
        for k in range(r.integers(1, 4)):
            s = r.uniform(0.8, 3.6) / (1 + k * 0.7)
            o = r.uniform(-4, 4, 2) * (k > 0)
            boulder("b%03d_%d" % (n, k), (x + o[0], y + s * 0.15, z + o[1]), (s * r.uniform(0.9, 1.4), s * r.uniform(0.6, 1.2), s * r.uniform(0.8, 1.2)), 900 + n * 4 + k, 2, paint=tag)
        n += 1


def lava_glow(x, y, z):
    """How much a point is lit by nearby lava, 0..1."""
    gs = land.gorge_sd(x, z)
    g = np.exp(-np.maximum(-np.where(gs > -8, land.river_sd(x, z), land.lava_sd(x, z)), 0) / 9) * np.exp(-np.maximum(y - land.LAVA, 0) / 11)
    g = np.maximum(g, np.exp(-np.maximum(-gs, 0) / 10) * np.exp(-np.maximum(y - land.DEEP - 4, 0) / 12))
    for (fx, fz), _, half, top, reach, low in land.falls():  # rock beside a lavafall
        g = np.maximum(g, 0.8 * np.exp(-np.maximum(np.hypot(x - fx, z - fz) - half, 0) / 5) * (y < top + 4) * (y > low - 2))
    vs = land.volcano_sd(x, z)
    g = np.maximum(g, np.exp(-np.maximum(-vs, 0) / 9) * np.exp(-np.abs(y - land.VOLCANO_LAVA) / 9))
    ps = np.maximum(land.pool_sd(x, z), land.RIFT_POOL[2] - land.near(x, z, land.RIFT_POOL))
    return np.maximum(g, 0.8 * np.exp(-np.maximum(-ps, 0) / 4))


# ---------------------------------------------------------------- lava
def lava_mesh():
    """Flat sheets under every bank. Vertex colour: r = towards the middle, gb = flow direction."""
    step = 6.0
    n = int(land.W / step)
    ax = np.arange(n + 1) * step - land.W / 2
    x, z = np.meshgrid(ax, ax)
    line = land.river_line()
    v, f, col = [], [], []

    def sheet(sd, y, flow):
        near = sd > -1.5 if y == land.DEEP else sd > -5
        cell = near[:-1, :-1] | near[1:, :-1] | near[:-1, 1:] | near[1:, 1:]
        j, i = np.nonzero(cell)
        idx = -np.ones(x.shape, int)
        q = np.stack([np.stack([j, i], 1), np.stack([j + 1, i], 1), np.stack([j + 1, i + 1], 1), np.stack([j, i + 1], 1)], 1)
        for a, b in q.reshape(-1, 2):
            if idx[a, b] < 0:
                idx[a, b] = len(v)
                v.append((x[a, b], -z[a, b], y))
                fx, fz = flow(x[a, b], z[a, b])
                col.append((np.clip(sd[a, b] / 14, 0, 1), fx * 0.5 + 0.5, fz * 0.5 + 0.5, 1))
        f.extend([tuple(int(idx[a, b]) for a, b in c) for c in q])

    def river_flow(px, pz):
        k = int(np.argmin(np.hypot(line[:, 0] - px, line[:, 1] - pz)))
        k = min(max(k, 1), len(line) - 2)
        d = line[k + 1] - line[k - 1]
        d = d / np.linalg.norm(d)
        far = 1 - float(land.smooth(18, 50, np.hypot(line[k][0] - px, line[k][1] - pz)))
        return d[0] * far, d[1] * far
    gs = land.gorge_sd(x, z)
    sheet(np.where(gs > 3, -99, np.where((land.isle_sd(x, z) > -8) | (gs > -8), land.river_sd(x, z), land.lava_sd(x, z))), land.LAVA, river_flow)
    sheet(gs * 0.3, land.DEEP, lambda a, b: (0.25 * math.sin(b / 17.0), 0.25 * math.cos(a / 17.0)))
    r = np.random.default_rng(5)
    for (fx, fz), d, half, top, reach, low in land.falls():
        d = np.array(d) / np.linalg.norm(d)
        o, across = len(v), 9
        prof = [(-4.0, top - 0.05), (-1.5, top)] + [(reach * math.sin(t * math.pi / 2) ** 0.55, top + 0.02 + (low - 1.5 - top) * (1 - math.cos(t * math.pi / 2)) ** 1.0) for t in np.linspace(0, 1, 14)]
        wob = r.uniform(-1, 1, (len(prof), across))
        for i, (out, y) in enumerate(prof):
            wide = half * (1.0 + 0.18 * max(0, i - 2) / 13) * (0.86 if i > 5 else 1.0)
            for k in range(across):
                w = 2 * k / (across - 1) - 1
                bulge = (1 - w * w) * 1.2 * (i > 2) + (wob[2, k] * 0.7 + wob[i, k] * 0.25) * (2 < i)
                e = (abs(w) == 1) * wob[i, k] * 0.12 * half * (i > 2)
                v.append((fx + d[0] * (out + bulge) - d[1] * (w * wide + e), -(fz + d[1] * (out + bulge) + d[0] * (w * wide + e)), y))
                col.append((0.02 if abs(w) == 1 else (0.10 if (k + i // 5) % 3 else 0.30), d[0] * 0.5 + 0.5, d[1] * 0.5 + 0.5, 1))
        f.extend((o + i * across + k, o + (i + 1) * across + k, o + (i + 1) * across + k + 1, o + i * across + k + 1) for i in range(len(prof) - 1) for k in range(across - 1))
    sheet(land.volcano_sd(x, z), land.VOLCANO_LAVA, lambda a, b: (0.0, 0.35))
    for p, y, half in land.flows():
        t = np.gradient(p, axis=0)
        t /= np.linalg.norm(t, axis=1, keepdims=True)
        o = len(v)
        for q, d, lev in zip(p, t, y):
            for w, mid in ((-1.4, 0.05), (-0.5, 0.45), (0.5, 0.45), (1.4, 0.05)):
                v.append((q[0] - d[1] * half * w, -(q[1] + d[0] * half * w), lev))
                col.append((mid, d[0] * 0.5 + 0.5, d[1] * 0.5 + 0.5, 1))
        f.extend((o + i * 4 + k, o + i * 4 + 4 + k, o + i * 4 + 5 + k, o + i * 4 + 1 + k) for i in range(len(p) - 1) for k in range(3))
    H = land.height_grid.cache
    for k, (cx, cz, r, y) in enumerate([(*p, land.pool_level(H, i)) for i, p in enumerate(land.POOLS)] + [(land.RIFT_POOL[0], land.RIFT_POOL[1], land.RIFT_POOL[2], land.RIFT_FLOOR - 1.1)]):
        o = len(v)
        for ring in (0, 0.5, 1.0, 1.45):
            for a in np.arange(16 if ring else 1) * math.tau / 16:
                v.append((cx + math.cos(a) * r * ring, -(cz + math.sin(a) * r * ring), y))
                col.append((np.clip(1 - ring * 0.9, 0, 1), 0.5 + 0.1 * math.cos(a), 0.5 + 0.1 * math.sin(a), 1))
        for q in range(16):
            w = (q + 1) % 16
            f.append((o, o + 1 + q, o + 1 + w))
            f.extend((o + 1 + g * 16 + q, o + 17 + g * 16 + q, o + 17 + g * 16 + w, o + 1 + g * 16 + w) for g in (0, 1))
    me = bpy.data.meshes.new("lava")
    me.from_pydata(v, [], f)
    me.update()
    up = np.zeros(len(me.polygons) * 3)
    me.polygons.foreach_get("normal", up)
    if up.reshape(-1, 3)[:, 2].mean() < 0:
        me.flip_normals()
    ob = bpy.data.objects.new("lava", me)
    bpy.context.scene.collection.objects.link(ob)
    c = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    c.data.foreach_set("color", np.array(col, "f").ravel())
    me.color_attributes.active_color = c
    me.uv_layers.new(name="UVMap")
    print("PART lava", len(f), "faces")
    return ob, np.array([(a, -b, y) for a, b, y in v])


# ---------------------------------------------------------------- paint
def paint_ground(h, bvh):
    n, m = 2048, 1024
    x, z = land.grid(m)
    up = kland.up
    y = up(h, m)
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * land.STEP)
    gz = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * land.STEP)
    slope = up(np.hypot(gx, gz), m)
    n1, n2 = kit.fft_noise(m, 1.9, seed=61), kit.fft_noise(m, 1.5, seed=62)
    am = np.clip(land.ash(x, z) + (n1 - 0.5) * 0.7, 0, 1)
    dm = land.dune_mask(x, z)
    col = np.zeros((m, m, 3))
    col[:] = (0.27, 0.245, 0.255)

    def mix(c, w):
        nonlocal col
        col = col * (1 - w[..., None]) + np.array(c) * w[..., None]
    mix((0.21, 0.185, 0.215), np.clip((n1 - 0.42) * 2.6, 0, 1) * 0.8)
    mix((0.33, 0.28, 0.275), np.clip((n2 - 0.55) * 2.4, 0, 1) * 0.5)
    mix((0.40, 0.335, 0.315), am * 0.92)
    mix((0.35, 0.26, 0.24), am * np.clip((n2 - 0.45) * 2.5, 0, 1) * 0.6)
    mix((0.44, 0.385, 0.365), dm * 0.85)
    for loop, _, tag in land.STEPS + land.PLATEAUS:
        w = land.smooth(-8, 8, land.sdf(x, z, loop) + (n1 - 0.5) * 10)
        mix({"rust": (0.41, 0.30, 0.265), "basalt": (0.26, 0.235, 0.25), "scoria": (0.17, 0.15, 0.165), "obsidian": (0.22, 0.20, 0.24), "sulfur": (0.42, 0.375, 0.28)}[tag], w * 0.8)
    su = np.clip(land.sulfur_mask(x, z) + (n1 - 0.5) * 0.9, 0, 1)
    mix((0.42, 0.375, 0.275), su * 0.5)
    mix((0.66, 0.60, 0.26), su * np.clip((n2 - 0.60) * 5, 0, 1) * 0.75)
    ob = 1 - land.smooth(60, 100, land.near(x, z, (-40, -490)) + (n1 - 0.5) * 30)
    mix((0.235, 0.21, 0.25), np.maximum(ob, 1 - land.smooth(30, 80, land.near(x, z, (-150, -600)) + (n1 - 0.5) * 40)) * 0.9)
    vs = land.volcano_sd(x, z)
    mix((0.20, 0.17, 0.19), (1 - land.smooth(30, 130, -vs + (n1 - 0.5) * 60)) * 0.9)
    lav = np.maximum.reduce([land.lava_sd(x, z), vs, land.pool_sd(x, z), land.RIFT_POOL[2] - land.near(x, z, land.RIFT_POOL)])
    mix((0.17, 0.13, 0.145), (1 - land.smooth(2, 26, -lav + (n2 - 0.5) * 14)) * 0.85)  # scorched banks
    rift = 1 - land.smooth(50, 100, land.near(x, z, (-340, 320)))
    mix((0.22, 0.17, 0.18), rift * 0.7)
    rock = np.clip((slope - 0.42) / 0.5, 0, 1) * (1 - dm)
    col *= (1 - 0.30 * rock)[..., None]
    road = land.road_mask(x, z) * (1 - land.smooth(-4, 0, lav))
    mix((0.50, 0.42, 0.385), road * 0.55)
    k = 512
    gx_, gz_ = land.grid(k)
    p = np.stack([gx_, -gz_, kland.on_top(bvh, gx_, gz_) + 0.85], -1).reshape(-1, 3)
    ao, lit = kland.rays(p, np.tile((0.0, 0.0, 1.0), (len(p), 1)), bvh, 8, 34)
    ao, lit = up(ao.reshape(k, k), m), up(lit.reshape(k, k), m)
    col *= (0.62 + 0.38 * np.clip(ao * 1.15, 0, 1))[..., None]
    big = np.dstack([up(col[..., c], n) for c in range(3)])
    big *= (0.95 + 0.10 * kit.fft_noise(n, 1.1, seed=63))[..., None]
    kit.save_png(os.path.join(kit.TEX, "ignis_ground_paint.png"), big)
    # Fresh crust glows in its cracks: near lava, in patches of the grey plains, on the volcano and in the rift
    heat = np.clip((n1 - 0.68) * 7, 0, 1) * (1 - am) * 0.7
    heat = np.maximum.reduce([heat, (1 - land.smooth(2, 14, -lav + (n1 - 0.5) * 24)), rift * np.clip(n2 * 2.4 - 1.0, 0, 1), (1 - land.smooth(8, 90, -vs)) * np.clip(n1 * 3 - 1.3, 0, 1)])
    heat *= (1 - su * 0.7) * (1 - rock * 0.5) * (1 - ob) * (1 - land.city_zone(x, z)) * (1 - road)
    d = np.hypot(np.maximum(np.abs(x - land.DOCK[0]) - 92, 0), np.maximum(np.abs(z - land.DOCK[1]) - 62, 0))
    heat *= land.smooth(6, 40, d)
    for cx, cz, r in list(land.RESERVED.values()) + [(*c, 30) for c in land.CENTRES.values()]:
        heat *= land.smooth(r, r + 24, land.near(x, z, (cx, cz)))
    save_rgba(os.path.join(kit.TEX, "ignis_ground_mask.png"), np.dstack([0.5 + 0.5 * np.clip(heat, 0, 1) - 0.5 * dm * (1 - heat), road, lit, lava_glow(x, y, z)]))


def facets(n, nx, ny, seed, wx, wy):
    """Broken faces: every cell is a plane that leans its own way. Tileable, heights about -1..1."""
    r = np.random.default_rng(seed)
    jx, jy, up, gx, gy = r.uniform(0, 1, (ny, nx)), r.uniform(0, 1, (ny, nx)), r.uniform(-0.5, 0.5, (ny, nx)), r.uniform(-1, 1, (ny, nx)), r.uniform(-1, 1, (ny, nx))
    y, x = np.meshgrid(np.arange(n) / n, np.arange(n) / n, indexing="ij")
    x, y = (x + wx) * nx, (y + wy) * ny
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    best, out = np.full(x.shape, 1e9), np.zeros(x.shape)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            j, i = (iy + a) % ny, (ix + b) % nx
            dx, dy = x - (ix + b + jx[j, i]), y - (iy + a + jy[j, i])
            d = np.abs(dx) * 0.6 + np.hypot(dx, dy)
            k = d < best
            best, out = np.where(k, d, best), np.where(k, up[j, i] + gx[j, i] * dx + gy[j, i] * dy, out)
    return out


def rock_texture():
    """Face of a cliff, 12 m a tile: worn beds, broken blocks and splinters. r tone, g open rock against hollows; and its normal map."""
    n = 1024
    y = np.arange(n)[:, None] / n + np.zeros((1, n))
    w = [kit.fft_noise(n, b, seed=q) - 0.5 for b, q in ((2.4, 42), (2.4, 43), (1.6, 44), (1.6, 45))]
    wx, wy = w[0] * 0.16 + w[2] * 0.035, w[1] * 0.10 + w[3] * 0.030
    r = np.random.default_rng(41)
    beds = np.convolve(np.tile(r.uniform(-1, 1, 23), 3).repeat(48), np.ones(9) / 9, "same")  # beds stand out or lie back
    bed = np.interp(((y + wy * 1.3) % 1.0) * 23 * 48 + 23 * 48, np.arange(len(beds)), beds)
    grain = kit.fft_noise(n, 1.0, seed=46) - 0.5
    mass = kit.fft_noise(n, 2.0, (1.0, 1.0), seed=47) - 0.5
    high = bed * 0.22 + facets(n, 5, 4, 51, wx, wy) * 0.62 + facets(n, 13, 9, 52, wx, wy) * 0.30 + facets(n, 34, 22, 53, wx * 1.5, wy * 1.5) * 0.14 + mass * 0.9 + grain * 0.16

    def blur(q, k0):
        k = np.hypot(np.fft.fftfreq(n)[:, None], np.fft.fftfreq(n)[None, :]) * n
        return np.fft.ifft2(np.fft.fft2(q) * np.exp(-(k / k0) ** 2)).real
    hollow = np.clip((high - blur(high, 28)) * 1.6 + (high - blur(high, 7)) * 0.6 + 0.62, 0, 1)
    tone = 0.64 + 0.10 * (bed * 0.5) + 0.22 * mass + 0.28 * grain
    kit.save_png(os.path.join(kit.TEX, "ignis_rock.png"), np.dstack([tone * (0.55 + 0.62 * hollow), hollow, hollow]))
    kit.save_png(os.path.join(kit.TEX, "ignis_rock_normal.png"), kit.height_to_normal(high, 9.0))


def crust_texture():
    """Broken lava crust: r tone, g glowing cracks, b plate height; and its normal map. One tile is 18 m."""
    n = 1024
    idx, edge, cnt = kit.worley(n, 8, 5, warp=0.10)
    idx2, edge2, cnt2 = kit.worley(n, 21, 9, warp=0.05)
    tone = np.random.default_rng(3).uniform(0.72, 1.0, cnt)[idx] * np.random.default_rng(4).uniform(0.9, 1.0, cnt2)[idx2]
    rough = kit.fft_noise(n, 1.3, seed=8)
    crack = np.maximum(1 - np.clip(edge / 0.012, 0, 1), 0.55 * (1 - np.clip(edge2 / 0.004, 0, 1)) * (kit.fft_noise(n, 2.0, seed=10) > 0.5))
    plate = np.clip(edge / 0.035, 0, 1) ** 0.5 * (0.75 + 0.25 * np.clip(edge2 / 0.012, 0, 1)) + rough * 0.35
    kit.save_png(os.path.join(kit.TEX, "ignis_crust.png"), np.dstack([tone * (0.8 + 0.2 * rough), crack, plate / 1.35]))
    kit.save_png(os.path.join(kit.TEX, "ignis_crust_normal.png"), kit.height_to_normal(plate, 5.0))


# ---------------------------------------------------------------- small things that are placed many times
def bits():
    kit.reset()
    kit.ROCKS.clear()
    r = np.random.default_rng(5)
    for tag, count, tall, spread in (("cols_a", 34, 5.2, 4.6), ("cols_b", 24, 3.0, 3.6), ("cols_c", 46, 9.0, 5.6)):  # clusters of six-sided basalt columns
        w = 0.78
        cells = [(q * w * 1.74 + (p % 2) * w * 0.87, p * w * 1.51) for q in range(-6, 7) for p in range(-7, 8)]
        cells = sorted(cells, key=lambda c: math.hypot(*c) + r.uniform(0, 1.5))[:count]
        for x, z in cells:
            k = 1 - math.hypot(x, z) / spread
            y = max(0.3, tall * (0.25 + 0.75 * max(k, 0)) * r.uniform(0.75, 1.1))
            tone = r.uniform(0.78, 1.08)
            kit.GROUP.append(tag)
            kit.lathe("stone", (x, 0, z), [(w * 0.985, -1.5), (w * 0.985, y - 0.08), (w * 0.88, y)], 6, (0.35 * tone, 0.31 * tone, 0.34 * tone))
            kit.GROUP.pop()
    for tag, seed in (("shard_a", 1), ("shard_b", 2)):  # obsidian blades
        kit.GROUP.append(tag)
        q = np.random.default_rng(seed)
        for _ in range(7):
            a, d, y, lean = q.uniform(0, math.tau), q.uniform(0, 1.3), q.uniform(1.0, 3.4), q.uniform(0.1, 0.5)
            x, z = math.cos(a) * d, math.sin(a) * d
            kit.beam("stone", (x, -0.4, z), (x + math.cos(a) * lean * y, y, z + math.sin(a) * lean * y), 0.55 * q.uniform(0.6, 1.2), 0.3, (0.17, 0.15, 0.22), 0.14)
        kit.GROUP.pop()
    kit.GROUP.append("vent")  # sulfur chimney
    kit.lathe("stone", (0, 0, 0), [(2.2, -0.5), (1.7, 0.15), (1.15, 0.6), (0.8, 1.2), (0.62, 1.7), (0.45, 1.75), (0.3, 0.9)], 11, (0.80, 0.70, 0.32), wobble=0.12)
    kit.GROUP.pop()
    kit.GROUP.append("cone")  # three sulfur cones that grew together
    for x, z, s in ((0, 0, 1.0), (3.4, 1.2, 0.62), (-2.6, 2.4, 0.48)):
        prof = [(4.2, -0.8), (3.2, 0.1), (2.3, 1.1), (1.5, 2.4), (1.0, 3.5), (0.78, 3.7), (0.55, 3.3), (0.35, 1.8)]
        kit.lathe("stone", (x, 0, z), [(a * s, b * s) for a, b in prof], 15, (0.86, 0.76, 0.26) if s == 1 else (0.72, 0.64, 0.27), wobble=0.16)
    for i in range(11):
        a, d = r.uniform(0, math.tau), r.uniform(3.2, 6.0)
        s = r.uniform(0.3, 0.9)
        kit.block("stone", (math.cos(a) * d, s * 0.15, math.sin(a) * d), (s * 1.5, s * 0.7, s), kit.yaw_axes(r.uniform(0, 90)), s * 0.2, (0.70, 0.62, 0.28), s * 0.1)
    kit.GROUP.pop()
    kit.GROUP.append("tumulus")  # swollen crust, split open, still hot inside
    for i in range(9):
        a0 = i * math.tau / 9 + r.uniform(-.1, .1)
        o, side = np.array([math.cos(a0), 0, math.sin(a0)]), np.array([-math.sin(a0), 0, math.cos(a0)])
        t = r.uniform(0.38, 0.55)
        d = o * math.cos(t) - np.array([0, 1.0, 0]) * math.sin(t)
        kit.block("stone", o * 1.9 + np.array([0, 0.95, 0]), (3.0, 0.5, 1.45 + r.uniform(0, .25)), [d, np.cross(side, d), side], 0.1, (0.30, 0.265, 0.27), 0.14)
    kit.lathe("glow", (0, 0, 0), [(3.0, 0.1), (2.0, 0.75), (0.9, 1.25), (0.05, 1.35)], 12)
    kit.GROUP.pop()
    q = np.random.default_rng(12)
    dirs = lambda: kit.yaw_axes(q.uniform(0, 360))  # noqa: E731
    # Near the player only (GroundDetail): origin on the ground, a few metres across, very few triangles
    shade = lambda tone, lo, hi: (lambda k: tuple(c * k for c in tone))(q.uniform(lo, hi))  # noqa: E731
    for tag, tone in (("near_pebbles_a", (0.30, 0.255, 0.25)), ("near_pebbles_b", (0.47, 0.35, 0.29)), ("near_pebbles_c", (0.60, 0.53, 0.27))):
        kit.GROUP.append(tag)
        for i in range(9):
            a, d, s = q.uniform(0, math.tau), 1.6 * q.uniform(0, 1), 0.06 + 0.24 * q.uniform(0, 1) ** 2.2
            kit.lathe("stone", (math.cos(a) * d, 0, math.sin(a) * d), [(s * 1.1, -s * 0.5), (s * q.uniform(0.9, 1.25), s * 0.2), (s * 0.5, s * q.uniform(0.45, 0.8))], int(q.integers(4, 7)), shade(tone, 0.7, 1.15), wobble=0.4)
        kit.GROUP.pop()
    for tag, tone in (("near_rock_a", (0.29, 0.25, 0.25)), ("near_rock_b", (0.45, 0.33, 0.28))):  # one broken rock with its splinters, low enough to step on
        kit.GROUP.append(tag)
        for i, (dx, dz, s) in enumerate(((0, 0, 0.72), (0.75, 0.25, 0.40), (-0.35, 0.66, 0.34), (0.35, -0.72, 0.24), (-0.85, -0.30, 0.20), (1.15, -0.45, 0.15))):
            ax = np.linalg.qr(q.normal(size=(3, 3)) * 0.30 + np.eye(3))[0]
            ax = ax * np.sign(np.diag(ax))[:, None]
            kit.block("stone", (dx, s * 0.18, dz), (s * 1.6, s * 0.75, s * 1.15), ax if np.linalg.det(ax) > 0 else np.eye(3), s * 0.22, shade(tone, 0.8, 1.1), s * 0.14)
        kit.GROUP.pop()
    kit.GROUP.append("near_plates")  # thin crust that broke and tilted, its low edge in the ground
    for i in range(6):
        a, s, t = i * 1.05 + q.uniform(-.2, .2), q.uniform(0.4, 0.85), q.uniform(0.10, 0.34)
        o, side = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)])
        u = -o * math.cos(t) + np.array([0, 1.0, 0]) * math.sin(t)
        kit.block("stone", o * (0.55 + s * 0.4) + np.array([0, s * 0.7 * math.sin(t) - 0.12, 0]), (s * 1.5, 0.26, s * 1.1), [u, np.cross(side, u), side], 0, shade((0.30, 0.255, 0.255), 0.8, 1.15), 0.08)
    kit.GROUP.pop()
    for tag, n, tall, tone, tip in (("near_brush_a", 16, 0.62, (0.15, 0.11, 0.11), (0.36, 0.13, 0.08)), ("near_brush_b", 20, 0.42, (0.27, 0.20, 0.15), (0.50, 0.36, 0.22))):  # scorched grass with ember tips
        kit.GROUP.append(tag)
        for i in range(n):
            a, d, y, lean = q.uniform(0, math.tau), q.uniform(0, 0.28), tall * q.uniform(0.6, 1.2), q.uniform(0.15, 0.8)
            c, s = math.cos(a), math.sin(a)
            p0, p1 = np.array([c * d, -0.05, s * d]), np.array([c * (d + lean * y), y, s * (d + lean * y)])
            m = p0 * 0.45 + p1 * 0.55 + np.array([0, y * 0.14, 0])
            w = np.array([-s, 0, c]) * 0.028
            v = [p0 - w, p0 + w, m + w * 0.8, m - w * 0.8, p1]
            t = np.array([tone, tone, tip, tip, tip], float)
            for flip in (False, True):
                f = [(0, 1, 2, 3), (3, 2, 4)]
                kit.bk("leaf").add(v, [g[::-1] if flip else g for g in f], t)
        kit.GROUP.pop()
    kit.GROUP.append("snag")  # burnt tree
    kit.beam("stone", (0, -0.4, 0), (0.2, 2.6, 0.1), 0.5, 0.5, (0.17, 0.14, 0.14), 0.12)
    for a, b in (((0.2, 2.4, 0.1), (1.0, 4.2, 0.5)), ((0.15, 1.9, 0.1), (-0.9, 3.3, -0.2)), ((0.8, 3.7, 0.4), (0.6, 4.9, 1.1)), ((0.2, 2.5, 0.1), (-0.2, 4.4, -0.6)), ((-0.6, 2.9, -0.1), (-1.5, 3.6, 0.5))):
        kit.beam("stone", a, b, 0.2, 0.2, (0.17, 0.14, 0.14), 0.05)
    kit.GROUP.pop()
    kit.GROUP.append("cairn")  # road mark with a small forge lantern
    for y, s in ((0.2, 0.75), (0.62, 0.6), (0.98, 0.45)):
        kit.block("stone", (0, y, 0), (s * 1.5, 0.42, s * 1.3), kit.yaw_axes(r.uniform(0, 90)), 0.1, (0.36, 0.31, 0.33), 0.06)
    kit.block("glow", (0, 1.34, 0), (0.22, 0.3, 0.22), None, 0.03)
    kit.GROUP.pop()
    q = np.random.default_rng(11)
    for tag, tone, n in (("rubble_a", (0.33, 0.295, 0.30), 9), ("rubble_b", (0.44, 0.34, 0.30), 8)):  # broken rock
        kit.GROUP.append(tag)
        for i in range(n):
            a, d, s = q.uniform(0, math.tau), q.uniform(0.2, 2.6), q.uniform(0.25, 0.95) * (1.5 if i == 0 else 1)
            ax = np.linalg.qr(q.normal(size=(3, 3)) * 0.35 + np.eye(3))[0]
            kit.block("stone", (math.cos(a) * d, s * 0.22, math.sin(a) * d), (s * q.uniform(1, 1.7), s * q.uniform(0.6, 1.1), s), ax if np.linalg.det(ax) > 0 else -ax, s * 0.24, (lambda k: tuple(c * k for c in tone))(q.uniform(0.8, 1.15)), s * 0.10)
        kit.GROUP.pop()
    kit.GROUP.append("slabs")  # plates of an old crust pushed up on edge
    for i in range(6):
        a, t = i * 1.05 + q.uniform(-.2, .2), q.uniform(0.35, 0.8)
        o, up = np.array([math.cos(a), 0, math.sin(a)]), np.array([0, 1.0, 0])
        d = o * math.cos(t) + up * math.sin(t)
        side = np.cross(o, up)
        kit.block("stone", o * 1.3 + up * 0.35, (q.uniform(1.8, 2.8), 0.32, q.uniform(1.3, 2.3)), [d, np.cross(side, d), side], 0.07, (0.30, 0.265, 0.275), 0.12)
    kit.GROUP.pop()
    kit.GROUP.append("wreck")  # hull piece of some old ship, half buried
    for i in range(4):
        a = -0.5 + i * 0.5
        d = np.array([math.cos(a), math.sin(a), 0])
        kit.block("metal", (math.sin(a) * -2.6, math.cos(a) * 2.6 - 1.0, 0), (1.35, 0.16, 3.4 - (i % 2) * 0.7), [d, [-d[1], d[0], 0], [0, 0, 1]], 0.04, (0.50, 0.42, 0.39) if i % 2 else (0.46, 0.30, 0.25), 0.04)
        for z in (-1.2, 0.2, 1.4):
            kit.block("metal", (math.sin(a) * -2.4, math.cos(a) * 2.4 - 1.0, z), (1.4, 0.2, 0.16), [d, [-d[1], d[0], 0], [0, 0, 1]], 0, (0.26, 0.24, 0.25))
    kit.beam("metal", (1.6, -0.4, 1.9), (2.3, 1.9, 2.4), 0.16, tint=(0.27, 0.25, 0.26), bevel=0)
    kit.beam("metal", (-1.9, -0.4, -1.4), (-2.9, 1.3, -1.0), 0.13, tint=(0.27, 0.25, 0.26), bevel=0)
    kit.GROUP.pop()
    kit.finish("ignis_bits.glb", alone=True, rays=16)


def save_map(h, name):
    kland.save_height(h)
    os.replace(os.path.join(kit.OUT, "kessara_height.exr"), os.path.join(kit.OUT, name))


def main():
    if "bits" in sys.argv:
        return bits()
    if "rocktex" in sys.argv:
        return rock_texture()
    kit.reset()
    os.makedirs(kit.OUT, exist_ok=True)
    os.makedirs(kit.TEX, exist_ok=True)
    h = land.height_grid()
    land.height_grid.cache = h
    ground = kland.ground_mesh(h, 0.2)
    ray = kit.bvh_of([ground])  # the game reads the height of the finished mesh, so small stones lie on it
    ax = np.arange(land.N) * land.STEP - land.W / 2
    for j, z in enumerate(ax):
        for i, x in enumerate(ax):
            hit = ray.ray_cast(Vector((x, -z, 200.0)), Vector((0, 0, -1)))[0]
            if hit is not None:
                h[j, i] = hit.z
    save_map(h, "ignis_height.exr")
    rims()
    arches(h)
    outcrops(h)
    top = h.copy()  # with the mountains, for the loose stones on their slopes
    ray = kit.bvh_of([o for o in kit.ROCKS if o.name.startswith("mountains")])
    for j, z in enumerate(ax):
        for i, x in enumerate(ax):
            hit = ray.ray_cast(Vector((x, -z, 200.0)), Vector((0, 0, -1)))[0]
            if hit is not None:
                top[j, i] = max(top[j, i], hit.z)
    save_map(top, "ignis_slopes.exr")
    for o in list(kit.ROCKS):
        v, _ = kit.mesh_arrays(o)
        if not np.isfinite(v).all() or np.abs(v).max() > 900:
            print("BAD ROCK left out:", o.name, np.abs(v).max(), flush=True)
            kit.ROCKS.remove(o)
            bpy.data.objects.remove(o)
    bvh = kit.bvh_of(kit.ROCKS + [ground])
    print("STAGE shapes done", flush=True)
    if "notex" not in sys.argv:
        paint_ground(h, bvh)
        crust_texture()
        rock_texture()
    if "texonly" in sys.argv:
        return
    rock = kland.join_rocks(kit.ROCKS, "rock")
    kland.bake_rock(rock, bvh, glow=lava_glow)
    rock.data.shade_smooth()
    rock.data.set_sharp_from_angle(angle=math.radians(38))
    print("PART cliffs", sum(len(p.vertices) - 2 for p in rock.data.polygons), "tris")
    kland.split(rock, "Cliff")
    v = np.array([tuple(q.co) for q in ground.data.vertices])
    gx = (land.sample(h, v[:, 0] + 2, -v[:, 1]) - land.sample(h, v[:, 0] - 2, -v[:, 1])) / 4
    gz = (land.sample(h, v[:, 0], -v[:, 1] + 2) - land.sample(h, v[:, 0], -v[:, 1] - 2)) / 4
    nrm = np.stack([-gx, gz, np.ones(len(v))], 1)
    kland.split(ground, "Ground", nrm / np.linalg.norm(nrm, axis=1, keepdims=True))
    lava, lv = lava_mesh()
    kland.split(lava, "Lava", np.tile((0.0, 0.0, 1.0), (len(lv), 1)))
    kit.export("ignis_land.glb")


if __name__ == "__main__":
    main()
