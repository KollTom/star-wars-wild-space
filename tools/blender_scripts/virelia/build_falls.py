# Waterfalls of Virelia: virelia_falls.glb (curtains, runs over the terraces, rings of foam) and virelia_falls.json (where
# they land, for the spray). Every curtain is laid over the finished rock: rays find what stands out of the wall, and the
# water runs over it, so no stone can stick through. Run with Blender's Python after build_land.py and build_places.py.
# UV: metres across, seconds since the lip. Vertex colour: r how solid (0 at the edges), g 1 on flat water, b foam.
import json
import math
import os
import struct

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import build_land as bl  # noqa: F401  (sets the kits up for Virelia)
import virelia_land as land
from build_land import kit, kland

G = 9.0
V, F, COL, UV, SPRAY = [], [], [], [], []


def triangles(name, want):
    """World triangles (x, y, z as in the game) of all nodes of a GLB whose name passes want."""
    raw = open(os.path.join(kit.OUT, name), "rb").read()
    n = struct.unpack_from("<I", raw, 12)[0]
    g, base = json.loads(raw[20:20 + n]), 28 + n

    def read(i):
        a = g["accessors"][i]
        b = g["bufferViews"][a["bufferView"]]
        t = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]]
        k = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        assert b.get("byteStride", 0) in (0, k * np.dtype(t).itemsize)
        return np.frombuffer(raw, t, a["count"] * k, base + b.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    out = []
    for o in g["nodes"]:
        if "mesh" not in o or not want(o["name"]):
            continue
        assert "rotation" not in o and "matrix" not in o
        for p in g["meshes"][o["mesh"]]["primitives"]:
            v = read(p["attributes"]["POSITION"]) * np.array(o.get("scale", (1, 1, 1))) + np.array(o.get("translation", (0, 0, 0)))
            out.append((o["name"], v[read(p["indices"])[:, 0]].reshape(-1, 3, 3)))
    return out


def scene():
    size = land.W / kland.CELLS  # the pieces of the land stand round the middle of their cell
    parts = [t + ((int(n.split("_")[1]) + 0.5) * size - land.W / 2, 0, (int(n.split("_")[2]) + 0.5) * size - land.W / 2) for n, t in triangles("virelia_land.glb", lambda s: s.startswith(("Ground", "Cliff")))]
    for name, t in triangles("virelia_places.glb", lambda s: s.split("__")[-1].startswith(("stone", "flag", "rock", "bark"))):
        for k, c in land.CENTRES.items():
            if k in name:
                parts.append(t + (c[0], 0, c[1]))
    return np.concatenate(parts)


def near(tri, x, z, r):
    c = tri.mean(1)
    t = tri[np.hypot(c[:, 0] - x, c[:, 2] - z) < r]
    return BVHTree.FromPolygons([tuple(p) for p in t.reshape(-1, 3)], [(i * 3, i * 3 + 1, i * 3 + 2) for i in range(len(t))])


def grid(P, solid, flat, foam, uv):
    """P[row][column] of points, with the values of each vertex."""
    o, (n, m) = len(V), P.shape[:2]
    for i in range(n):
        for j in range(m):
            V.append((P[i, j, 0], -P[i, j, 2], P[i, j, 1]))
            COL.append((solid[i, j], flat, foam[i, j], 1.0))
            UV.append((uv[i, j, 0], 1 - uv[i, j, 1]))
    F.extend((o + i * m + j, o + (i + 1) * m + j, o + (i + 1) * m + j + 1, o + i * m + j + 1) for i in range(n - 1) for j in range(m - 1))


def ring(x, y, z, rx, rz, yaw):
    """Foam that spreads on the pool where a fall lands."""
    k, c, s = 20, math.cos(yaw), math.sin(yaw)
    r = np.array((0.0, 0.35, 0.7, 1.0))
    a = np.arange(k + 1) * math.tau / k
    u, w = r[:, None] * np.cos(a) * rx, r[:, None] * np.sin(a) * rz
    P = np.stack([x + c * u - s * w, np.full(u.shape, y), z + s * u + c * w], -1)
    fade = np.repeat((1 - r ** 2)[:, None], k + 1, 1)
    grid(P, fade, 1.0, fade, np.stack([np.repeat((a * 1.6)[None], 4, 0), np.repeat((r * max(rx, rz) / 1.4)[:, None], k + 1, 1)], -1))


def run(path, half, speed=1.8):
    """Shallow water between two falls: path of (x, y, z)."""
    p = np.array(path, float)
    cum = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    at = np.linspace(0, cum[-1], max(4, round(cum[-1] / 0.8)))
    p = np.stack([np.interp(at, cum, p[:, k]) for k in range(3)], 1)
    t = np.gradient(p[:, (0, 2)], axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    e = np.linspace(-1, 1, 7)
    w = half * (1 + 0.16 * np.sin(at * 1.7)[:, None] + 0.08 * np.sin(at * 3.1 + 1)[:, None]) * e
    P = np.stack([p[:, :1] - t[:, 1:] * w, np.repeat(p[:, 1:2], 7, 1), p[:, 2:] + t[:, :1] * w], -1)
    solid = np.repeat(np.clip((1 - np.abs(e)) * 2.2, 0, 1)[None], len(at), 0)
    solid[0] *= 0.3
    grid(P, solid, 1.0, np.full(solid.shape, 0.35), np.stack([w, np.repeat((at / speed)[:, None], 7, 1)], -1))


def fall(tri, x, z, ux, uz, half, low, top=None, back=5.0, cap=4.0, spread=1.12, v0=1.5, pool=True, name=""):
    """A curtain from about (x, z), flowing along (ux, uz) down to the height low. top: level of the water, or found on the ground."""
    bvh = near(tri, x, z, 26)
    m = max(7, round(half * 2 / 0.45) | 1)
    e = np.linspace(-1, 1, m)
    side = np.array((-uz, ux))
    at = lambda d, w: (x + ux * d + side[0] * w, z + uz * d + side[1] * w)  # noqa: E731

    def floor(d, w, y=60.0):
        q = bvh.ray_cast(Vector((at(d, w)[0], y, at(d, w)[1])), Vector((0, -1, 0)), 120)
        return q[0].y if q[0] else -99.0

    def front(y, w, start):
        """How far the rock stands out at this height, -9 where there is none."""
        q = at(start, w)
        h, n, _, _ = bvh.ray_cast(Vector((q[0], y, q[1])), Vector((-ux, 0, -uz)), start + 1.2)
        return start - (h - Vector((q[0], y, q[1]))).length if h and (n.x * ux + n.z * uz) > 0.02 else -9.0
    ds = np.arange(-back, 0.01, 0.6)
    bed = np.array([[floor(d, w * half) for w in e] for d in ds])
    if top is None:
        mid = np.median(bed[:, m // 2 - 1:m // 2 + 2], axis=1)
        line = np.maximum.accumulate(mid[::-1])[::-1] + 0.16
    else:
        line = np.full(len(ds), top)
    lip = line[-1]
    # Where the rock just below the lip ends, per column; then what sticks out further down
    ys = np.concatenate([np.linspace(lip, lip - 0.5, 4)[:-1], np.linspace(lip - 0.5, low - 0.12, max(8, round((lip - low) / 0.35)))])
    rock = np.array([[max(front(y - 0.05, w * half + q, cap) for q in (-0.17, -0.06, 0.06, 0.17)) for w in e] for y in ys])
    edge = np.clip(np.max(np.where((ys[:, None] > lip - 1.0) & (rock < cap - 0.3), rock, -9), 0), 0, cap)
    rock = np.where(rock > cap - 0.3, -9, rock)  # a bank in the way, not a ledge
    wider = np.pad(rock, 1, constant_values=-9)  # an edge between two rays counts for both
    rock = np.max([wider[1 + i:len(rock) + 1 + i, 1 + j:m + 1 + j] for i in (-1, 0, 1) for j in (-1, 0, 1)], 0)
    soft = lambda a: np.convolve(np.pad(a, 2, "edge"), (.1, .2, .4, .2, .1), "valid")  # noqa: E731
    edge = soft(np.maximum(edge, 0))
    wob = 0.10 * np.sin(e * half * 2.3 + x) + 0.06 * np.sin(e * half * 5.1 + z)
    sec = np.sqrt(2 * np.maximum(lip - ys, 0) / G)
    d = edge + sec[:, None] * v0 * (1 + 0.5 * (1 - e ** 2)) + wob * np.minimum(sec[:, None] * 2, 1)
    for _ in range(3):  # round the steps, never into the rock
        d = np.maximum.accumulate(np.maximum(d, rock + 0.30), 0)
        d = np.stack([np.convolve(np.pad(c, 1, "edge"), (.25, .5, .25), "valid") for c in d.T], 1)
        d = np.stack([soft(r) for r in d])
    d = np.maximum(d, rock + 0.24)
    wide = half * (1 + (spread - 1) * (sec / max(sec[-1], .01)))[:, None] * e
    P = np.stack([x + ux * d + side[0] * wide, np.repeat(ys[:, None], m, 1), z + uz * d + side[1] * wide], -1)
    # The water before the lip: down to the rock at the sides
    a = np.repeat(ds[:, None], m, 1) + edge * ((ds + back) / back)[:, None]
    y = np.minimum(line[:, None], np.maximum(bed + 0.12, line[:, None] - 0.5))
    y[0] -= 0.6
    w = np.repeat((half * e)[None], len(ds), 0)
    Q = np.stack([x + ux * a + side[0] * w, y, z + uz * a + side[1] * w], -1)
    P = np.concatenate([Q[:-1], P])
    t = np.concatenate([ds[:-1] / 1.8, sec])
    solid = np.repeat(np.clip((1 - np.abs(e)) * 3.2, 0, 1)[None], len(P), 0)
    solid[0] = 0
    f = np.repeat(np.concatenate([np.full(len(ds) - 1, 0.1), np.clip(0.15 + 0.85 * (lip - ys) / max(lip - low, 0.1), 0, 1)])[:, None], m, 1)
    grid(P, solid, 0.0, f, np.stack([np.repeat((e * half)[None], len(P), 0), np.repeat(t[:, None], m, 1)], -1))
    k = float(np.mean(d[-1]))
    fx, fz = at(k, 0)
    if pool:
        ring(fx + ux * 0.5, low + 0.05, fz + uz * 0.5, 1.5 + (lip - low) * 0.16, half * 1.5 + 0.5, math.atan2(uz, ux))
    SPRAY.append([round(float(q), 2) for q in (fx, low, fz, ux, uz, half * spread, lip - low)])
    print("FALL %-10s lip %.2f low %.2f reach %.2f rock %.2f" % (name, lip, low, k, rock.max()), flush=True)
    return fx, fz


def main():
    kit.reset()
    tri = scene()
    print("triangles", len(tri), flush=True)
    vx, vz = land.CENTRES["sunken_vault"]
    WATER, MID, LEDGE = (land.VAULT[k] for k in ("water", "mid", "ledge"))
    K = land.VAULT_K

    def bay(R, deg):
        n = round(276 * math.pi / 180 * R * K / 4.0)  # bays of drum() in places_ruins.py, between 134 and 410 degrees
        return math.radians(134 + 276 / n * (int(((deg - 134) % 360) / (276 / n)) + 0.5))
    for deg, half in ((214, 2.3), (270, 0.9), (14, 2.3)):
        a = math.radians(deg)
        c, s = math.cos(a), math.sin(a)
        lip = K * (57.6 - float(land.vault_wob(a))) - 1.6
        down = deg in land.VAULT_FALLS
        x, z = fall(tri, vx + c * lip, vz + s * lip, -c, -s, half, LEDGE + 0.40, back=13.0, cap=7.5, name="rim%d" % deg)
        if not down:
            continue
        for R, y0, y1 in ((43.0, LEDGE, MID + 0.40), (33.0, MID, WATER)):
            b = bay(R, deg)
            c, s = math.cos(b), math.sin(b)
            r = R * K - 0.5
            q = (vx + c * (r + 0.8), vz + s * (r + 0.8))
            run([(x, y0 + 0.42, z), ((x + q[0]) / 2 + s * 0.3, y0 + 0.42, (z + q[1]) / 2 - c * 0.3), (q[0], y0 + 0.42, q[1]), (vx + c * (r - 0.1), y0 + 0.42, vz + s * (r - 0.1))], 1.5)
            x, z = fall(tri, vx + c * r, vz + s * r, -c, -s, 1.45, y1, top=y0 + 0.43, back=1.2, cap=3.0, spread=1.2, name="drum%d" % R)
    for k, (p, y, s) in land._ARMS.items():
        for at, drop in land.DROPS[k]:
            i = int(np.argmin(np.abs(s - at + 0.6)))
            t = p[i + 2] - p[i - 2]
            t /= np.linalg.norm(t)
            n = np.array((-t[1], t[0]))
            # as wide as the water stands free between its banks
            far = []
            for g in (-1, 1):
                w = 0.5
                while w < land.HALF[k] + 3 and land.water_sd(*[np.array([q]) for q in p[i] + n * g * w])[0] > -1.2:
                    w += 0.5
                far.append(w * g)
            o = p[i] + n * (far[0] + far[1]) / 2
            x0 = float(land.wrap(o[0], 0)[0])
            level = y[int(np.argmin(np.abs(s - at + 3)))]
            fall(tri, x0, float(o[1]), float(t[0]), float(t[1]), (far[1] - far[0]) / 2, level - drop, top=level + 0.07, back=3.0, cap={7.5: 6.5, 10.0: 9.0}.get(drop, 4.5), v0=2.0 if drop > 5 else 1.2, name="%s%d" % (k, at))
    me = bpy.data.meshes.new("falls")
    me.from_pydata(V, [], F)
    me.update()
    ob = bpy.data.objects.new("falls", me)
    bpy.context.scene.collection.objects.link(ob)
    c = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    c.data.foreach_set("color", np.array(COL, "f").ravel())
    me.color_attributes.active_color = c
    u = me.uv_layers.new(name="UVMap")
    ix = np.zeros(len(me.loops), int)
    me.loops.foreach_get("vertex_index", ix)
    u.data.foreach_set("uv", np.array(UV, "f")[ix].ravel())
    me.shade_smooth()
    kland.split(ob, "Fall")
    kit.export("virelia_falls.glb")
    with open(os.path.join(kit.OUT, "virelia_falls.json"), "w") as f:
        json.dump(SPRAY, f)
    print("faces", len(F))


if __name__ == "__main__":
    main()
