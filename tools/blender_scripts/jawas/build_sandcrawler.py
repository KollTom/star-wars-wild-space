"""
The Jawas' sandcrawler, 25 m long: armoured hull, tracks, front ramp, and the rooms inside (hold with droid pen,
workshop, stairs, the chief's den and the bridge).
Run: python3 tools/blender_scripts/jawas/build_sandcrawler.py      (needs bpy)  ->  assets/models/worlds/kessara/sandcrawler.glb

Godot space: front is -z, x to the right, y up, 0 = the ground under the tracks.
Groups: hull (outside), inside (rooms), ramp (its hinge is the origin), track (one unit, its middle on the ground is the
origin), loot_<n> (containers) and full_<n> (what lies in them). scripts/jawas/sandcrawler.gd puts them together.
"""
import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "kessara"))
import kit
from kit import beam, block, group, gridbox, jit, lathe, yaw_axes, bk, COL

R = random.Random(11)
RUST, RUST_D, RUST_L, IRON, PATCH = (0.50, 0.30, 0.205), (0.38, 0.215, 0.15), (0.60, 0.385, 0.27), (0.25, 0.225, 0.22), (0.43, 0.375, 0.32)
TEAL, OCHRE, BONE = (0.27, 0.36, 0.34), (0.62, 0.44, 0.20), (0.80, 0.74, 0.62)

# Side view of the hull as (z, y), front undercut first
PROFILE = [(-7.5, 2.4), (-12.6, 7.4), (-10.3, 13.3), (-8.3, 13.7), (1.0, 12.2), (9.0, 10.4), (11.7, 8.8), (12.5, 4.4), (11.0, 2.4)]
DECK, UPPER = 2.7, 8.6
HINGE = (0.0, 2.55, -7.6)
RAMP_L, RAMP_W = 6.3, 4.6


def wide(y):
    return 5.05 + min(0.0, (y - 5.0) * 0.10) - max(0.0, y - 6.0) * 0.135


def span(y):
    """Where the hull begins and ends at this height."""
    zs = []
    n = len(PROFILE)
    for i in range(n):
        (z0, y0), (z1, y1) = PROFILE[i], PROFILE[(i + 1) % n]
        if (y0 - y) * (y1 - y) <= 0 and y0 != y1:
            zs.append(z0 + (z1 - z0) * (y - y0) / (y1 - y0))
    return min(zs), max(zs)


def plate(mat, q, out, lift, tint, cham=0.05):
    """Armour plate on the quad q (counted around), raised by lift along out, with sloped edges."""
    q = [np.asarray(p, float) for p in q]
    mid = sum(q) / 4
    out = np.asarray(out, float) / np.linalg.norm(out)
    top = []
    for p in q:
        d = mid - p
        top.append(p + d / np.linalg.norm(d) * min(cham * 1.4, np.linalg.norm(d) * 0.3) + out * lift)
    vs, fs, uv = [], [], []
    u = (q[1] - q[0]) / np.linalg.norm(q[1] - q[0])
    v = np.cross(out, u)
    off = R.uniform(0, 9)
    for f in ([top[0], top[1], top[2], top[3]], *([q[i], q[(i + 1) % 4], top[(i + 1) % 4], top[i]] for i in range(4))):
        fs.append(tuple(range(len(vs), len(vs) + 4)))
        vs += f
        uv += [(p @ u + off, p @ v + off) for p in f]
    nrm = np.cross(vs[1] - vs[0], vs[2] - vs[0])
    if nrm @ out < 0:
        fs = [f[::-1] for f in fs]
    b = bk(mat)
    b.sheets.update(range(len(b.f), len(b.f) + len(fs)))
    b.add(vs, fs, tint, uv)


def sheet(mat, q, step, tint, flip=False, col=False, uvs=1.0):
    """Plain quad with a fine grid, so that it can carry baked shade."""
    a, b, c, d = (np.asarray(p, float) for p in q)
    nu = max(1, int(round(max(np.linalg.norm(b - a), np.linalg.norm(c - d)) / step)))
    nv = max(1, int(round(max(np.linalg.norm(d - a), np.linalg.norm(c - b)) / step)))
    vs, uv, fs = [], [], []
    lu, lv = np.linalg.norm(b - a), np.linalg.norm(d - a)
    for j in range(nv + 1):
        for i in range(nu + 1):
            s, t = i / nu, j / nv
            vs.append((a * (1 - s) + b * s) * (1 - t) + (d * (1 - s) + c * s) * t)
            uv.append((s * lu * uvs, t * lv * uvs))
    for j in range(nv):
        for i in range(nu):
            k = j * (nu + 1) + i
            f = (k, k + 1, k + nu + 2, k + nu + 1)
            fs.append(f[::-1] if flip else f)
    if mat:
        bb = bk(mat)
        bb.sheets.update(range(len(bb.f), len(bb.f) + len(fs)))
        bb.add(vs, fs, tint, uv)
    if col:
        COL.add([a, b, c, d], [(0, 1, 2, 3)], (1, 1, 1))


def rust(k=0.10):
    c = R.choice([RUST] * 6 + [RUST_D] * 3 + [RUST_L] * 3 + [PATCH])
    return jit(c, k)


# ------------------------------------------------------------------ outside

def hull_sides():
    rows = [2.4, 3.7, 4.9, 6.2, 7.4, 8.7, 10.0, 11.2, 12.2, 13.3]
    for s in (-1, 1):
        # dark skin under the plates
        for y0, y1 in zip(rows, rows[1:]):
            (a0, b0), (a1, b1) = span(y0 + 0.001), span(y1 - 0.001)
            sheet("iron", [(s * (wide(y0) - 0.06), y0, a0), (s * (wide(y0) - 0.06), y0, b0), (s * (wide(y1) - 0.06), y1, b1), (s * (wide(y1) - 0.06), y1, a1)], 1.6, IRON, s > 0)
            n = max(1, int((b0 - a0) / R.uniform(1.9, 2.6)))
            cuts = [0.0] + sorted(min(0.95, max(0.05, (i + R.uniform(-0.28, 0.28)) / n)) for i in range(1, n)) + [1.0]
            slope = math.atan2(wide(y0) - wide(y1), y1 - y0)
            out = (s * math.cos(slope), math.sin(slope), 0)
            for i, (t0, t1) in enumerate(zip(cuts, cuts[1:])):
                if t1 - t0 < 0.02:
                    continue
                g = 0.025 / (b0 - a0)
                q = [(s * wide(y0 + 0.03), y0 + 0.03, a0 + (b0 - a0) * (t0 + g)), (s * wide(y0 + 0.03), y0 + 0.03, a0 + (b0 - a0) * (t1 - g)),
                     (s * wide(y1 - 0.03), y1 - 0.03, a1 + (b1 - a1) * (t1 - g)), (s * wide(y1 - 0.03), y1 - 0.03, a1 + (b1 - a1) * (t0 + g))]
                plate("rust", q, out, R.choice((0.05, 0.08, 0.08, 0.12, 0.17)), rust())
                # bolts along the lower edge of some plates
                if R.random() < 0.4:
                    for t in np.linspace(0.12, 0.88, 5):
                        p = np.array(q[0]) * (1 - t) + np.array(q[1]) * t
                        block("iron", p + np.array([s * 0.14, 0.16, 0]), (0.10, 0.08, 0.08), bevel=0.02, tint=IRON)


def face_rows(p0, p1, cuts, hole=None, seed=0, mat="rust"):
    """A hull face across the whole width between two profile points, as rows of plates; hole = (from, to, half width)."""
    (z0, y0), (z1, y1) = p0, p1
    at = lambda t: (z0 + (z1 - z0) * t, y0 + (y1 - y0) * t)
    out = np.array([0, -(z1 - z0), (y1 - y0)], float)
    if out @ np.array([0, (y0 + y1) / 2 - 7.5, (z0 + z1) / 2]) < 0:
        out = -out
    rows = sorted(set(cuts) | ({hole[0], hole[1]} if hole else set()))
    for t0, t1 in zip(rows, rows[1:]):
        (za, ya), (zb, yb) = at(t0), at(t1)
        wa, wb = wide(ya), wide(yb)
        holed = hole and t0 >= hole[0] - 1e-6 and t1 <= hole[1] + 1e-6
        parts = [(-1.0, -hole[2] / wa), (hole[2] / wa, 1.0)] if holed else [(-1.0, 1.0)]
        for u0, u1 in parts:
            o = -out / np.linalg.norm(out) * 0.06
            q = [np.array((wa * u0, ya, za)) + o, np.array((wa * u1, ya, za)) + o, np.array((wb * u1, yb, zb)) + o, np.array((wb * u0, yb, zb)) + o]
            if holed:
                q[3 if u0 < 0 else 2][0] = wb * (u0 if u0 < 0 else u1)
                q[2 if u0 < 0 else 3][0] = math.copysign(hole[2], u0)
            nrm = np.cross(q[1] - q[0], q[2] - q[0])
            sheet("iron", q, 1.6, IRON, nrm @ out < 0)
            n = max(1, int(round((u1 - u0) * wa / R.uniform(1.6, 2.2))))
            cs = [0.0] + [(i + R.uniform(-0.22, 0.22)) / n for i in range(1, n)] + [1.0]
            for c0, c1 in zip(cs, cs[1:]):
                e = 0.03 / max(0.5, (u1 - u0) * wa)
                lerp = lambda a, b, t: a * (1 - t) + b * t
                pq = [lerp(q[0], q[1], c0 + e), lerp(q[0], q[1], c1 - e), lerp(q[3], q[2], c1 - e), lerp(q[3], q[2], c0 + e)]
                k = 0.03 / max(0.3, np.linalg.norm(pq[3] - pq[0]))
                pq = [lerp(pq[0], pq[3], k), lerp(pq[1], pq[2], k), lerp(pq[1], pq[2], 1 - k), lerp(pq[0], pq[3], 1 - k)]
                plate(mat, [p - o for p in pq], out, R.choice((0.05, 0.08, 0.12)), rust())


def outside():
    hull_sides()
    P = PROFILE
    L = math.hypot(P[1][0] - P[0][0], P[1][1] - P[0][1])
    face_rows(P[0], P[1], [0.0, 0.3, 0.6, RAMP_L / L, 1.0], (0.0, RAMP_L / L, RAMP_W / 2 + 0.1))
    H = P[2][1] - P[1][1]
    w0, w1 = (9.75 - P[1][1]) / H, (10.95 - P[1][1]) / H
    face_rows(P[1], P[2], [0.0, 0.2, w0, w1, 0.78, 1.0], (w0, w1, 3.0))
    face_rows(P[2], P[3], [0.0, 1.0])
    face_rows(P[3], P[4], [0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
    face_rows(P[4], P[5], [0.0, 0.25, 0.5, 0.75, 1.0])
    face_rows(P[5], P[6], [0.0, 0.5, 1.0])
    face_rows(P[6], P[7], [0.0, 0.33, 0.66, 1.0])
    face_rows(P[7], P[8], [0.0, 1.0])
    sheet("iron", [(-4.8, 2.4, -7.5), (4.8, 2.4, -7.5), (4.8, 2.4, 11.0), (-4.8, 2.4, 11.0)], 2.0, IRON)
    at_front = lambda y: P[1][0] + (P[2][0] - P[1][0]) * (y - P[1][1]) / H
    # Bridge windows: heavy frame, hood, mullions
    lean = (P[2][0] - P[1][0]) / H
    fx = [(1, 0, 0), np.array([0, 1, lean]) / math.hypot(1, lean), np.array([0, -lean, 1]) / math.hypot(1, lean)]
    for y, h in ((9.66, 0.24), (11.04, 0.24)):
        block("iron", (0, y, at_front(y) - 0.10), (6.6, h, 0.5), fx, 0.05, IRON)
    block("rust", (0, 11.28, at_front(11.2) - 0.45), (6.9, 0.14, 1.1), fx, 0.04, RUST_D)
    for x in (-3.12, -1.55, 0.0, 1.55, 3.12):
        block("iron", (x, 10.35, at_front(10.35) - 0.06), (0.26, 1.4, 0.42), fx, 0.04, IRON)
    # Nose beam and floodlights
    beam("rust", (-4.9, 7.4, -12.62), (4.9, 7.4, -12.62), 0.55, 0.5, RUST_D, 0.08)
    for s in (-1, 1):
        for x in (3.3, 4.25):
            lathe_z("iron", (s * x, 8.15, at_front(8.15) - 0.05), [(0.20, 0.25), (0.34, 0.05), (0.38, -0.30), (0.33, -0.31)], 14, IRON)
            lathe_z("glow", (s * x, 8.15, at_front(8.15) - 0.33), [(0.31, 0.02), (0.20, -0.05)], 14, (1, 1, 1))
        # Small amber slits, the lights of the cabins
    for s, z, y, w in ((1, -6.5, 10.4, 0.7), (1, -4.2, 10.4, 0.7), (-1, -6.0, 10.5, 0.7), (-1, 5.5, 8.0, 0.9), (1, 7.0, 7.2, 0.6), (-1, -1.0, 9.8, 0.5), (1, 0.8, 9.4, 0.5)):
        x = s * (wide(y) + 0.10)
        block("iron", (x, y, z), (0.22, 0.52, w + 0.28), bevel=0.05, tint=IRON)
        block("amber", (x + s * 0.09, y, z), (0.08, 0.26, w), bevel=0.0)
    sides()
    roof()
    back()
    # Skirts that hide the upper run of the tracks, dented and patched
    for s in (-1, 1):
        z = -8.9
        while z < 10.9:
            w = R.uniform(1.5, 2.3)
            if not -0.6 < z + w / 2 < 2.0:
                h = R.uniform(0.9, 1.3)
                plate("rust", [(s * 4.86, 2.55, z), (s * 4.86, 2.55, z + w - 0.06), (s * 4.99, 2.55 - h, z + w - 0.12), (s * 4.99, 2.55 - h, z + 0.05)], (s, 0.1, 0), 0.10, rust(0.14))
            z += w
        beam("iron", (s * 4.95, 2.56, -8.8), (s * 4.95, 2.56, 10.9), 0.20, 0.20, IRON, 0.04)
    # Axles and the belly
    for z in (-4.5, 6.5):
        beam("iron", (-4.4, 1.35, z), (4.4, 1.35, z), 0.5, 0.5, IRON, 0.1)
        for s in (-1, 1):
            beam("iron", (s * 1.7, 2.4, z - 1.6), (s * 2.0, 1.2, z), 0.32, 0.32, RUST_D, 0.05)
            beam("iron", (s * 1.7, 2.4, z + 1.6), (s * 2.0, 1.2, z), 0.32, 0.32, RUST_D, 0.05)
    hull_walls()


def lathe_z(mat, c, prof, segs, tint):
    """A lathe lying along z: prof is (radius, z)."""
    old = {k: len(b.v) for k, b in kit.B.items()}
    lathe(mat, (0, 0, 0), prof, segs, tint)
    b = bk(mat)
    for i in range(old.get((kit.GROUP[-1], mat), 0), len(b.v)):
        v = b.v[i]
        b.v[i] = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1) + np.asarray(c, float)


def pipe(mat, pts, r, tint, segs=10):
    """Round pipe through the points, with a joint at every bend."""
    for a, b in zip(pts, pts[1:]):
        a, b = np.asarray(a, float), np.asarray(b, float)
        d = (b - a) / np.linalg.norm(b - a)
        up = np.array([0, 1, 0]) if abs(d[1]) < 0.9 else np.array([1, 0, 0])
        s = np.cross(d, up)
        s /= np.linalg.norm(s)
        t = np.cross(s, d)
        vs, uv, fs = [], [], []
        for j, p in enumerate((a, b)):
            for i in range(segs):
                k = math.tau * i / segs
                vs.append(p + (s * math.cos(k) + t * math.sin(k)) * r)
                uv.append((i * r * 0.6, j * np.linalg.norm(b - a)))
        for i in range(segs):
            k = (i + 1) % segs
            fs.append((i, k, segs + k, segs + i))
        bk(mat).add(vs, fs, tint, uv)
    for p in pts:
        lathe(mat, np.asarray(p, float), [(r * 0.5, -r * 1.25), (r * 1.25, -r * 0.55), (r * 1.25, r * 0.55), (r * 0.5, r * 1.25)], segs, tuple(c * 0.85 for c in tint))


def sides():
    for s in (-1, 1):
        X = lambda y, o=0.0: s * (wide(y) + 0.10 + o)
        # Vent blocks with slats
        for z, y, w, h in ((3.4, 5.6, 2.2, 1.7), (8.7, 6.8, 1.7, 1.3)) if s > 0 else ((1.2, 5.5, 2.4, 1.6), (9.0, 6.6, 1.6, 1.5)):
            block("iron", (X(y, 0.06), y, z), (0.30, h, w), bevel=0.06, tint=IRON)
            for i in range(6):
                block("rust", (X(y, 0.22), y - h / 2 + 0.2 + i * (h - 0.35) / 5, z), (0.16, 0.09, w - 0.25), yaw_axes(0), 0.02, RUST_D)
        # Ribs
        for z in (-8.9, -2.9, 5.9) if s > 0 else (-7.7, -3.6, 4.0, 7.3):
            y1 = min(11.0, 12.9 - max(0, z + 4) * 0.28)
            beam("rust", (X(2.5, 0.02), 2.5, z), (X(y1, 0.02), y1, z), 0.42, 0.42, jit(RUST_D), 0.07)
        # Pipes
        pipe("iron", [(X(7.0, 0.22), 7.0, -8.3), (X(7.0, 0.22), 7.0, 2.0), (X(8.6, 0.22), 8.6, 3.2), (X(8.6, 0.22), 8.6, 9.6)], 0.14, PATCH)
        pipe("copper", [(X(6.55, 0.20), 6.55, -6.0), (X(6.55, 0.20), 6.55, 6.6), (X(3.2, 0.24), 3.2, 6.9)], 0.10, (0.8, 0.6, 0.5))
        # Hatch with a wheel
        z, y = (-5.3, 4.2) if s > 0 else (-5.8, 4.3)
        block("rust", (X(y, 0.10), y, z), (0.26, 2.1, 1.5), bevel=0.10, tint=PATCH)
        for a in range(8):
            k = math.tau * a / 8
            beam("iron", (X(y, 0.30), y + math.sin(k) * 0.3, z + math.cos(k) * 0.3), (X(y, 0.30), y + math.sin(k + 0.79) * 0.3, z + math.cos(k + 0.79) * 0.3), 0.07, 0.07, IRON)
        beam("iron", (X(y, 0.28), y, z - 0.3), (X(y, 0.28), y, z + 0.3), 0.06, 0.06, IRON)
        # Ladder to the roof
        z = 0.6 if s > 0 else -0.9
        for dz in (-0.28, 0.28):
            beam("iron", (X(3.0, 0.25), 3.0, z + dz), (X(11.9, 0.25), 11.9, z + dz), 0.07, 0.07, IRON)
        for i in range(21):
            yy = 3.2 + i * 0.42
            beam("iron", (X(yy, 0.25), yy, z - 0.28), (X(yy, 0.25), yy, z + 0.28), 0.05, 0.05, IRON)
        # Junk tied to the hull: spare wheel, sheets, a cargo net of barrels
        if s > 0:
            ring_x((X(8.9, 0.24), 9.1, -2.0), 0.75, 0.42, 0.34, "iron", IRON)
            plate("rust", [(X(4.1, 0.1), 4.1, 8.3), (X(4.1, 0.1), 4.0, 9.9), (X(5.5, 0.1), 5.6, 9.7), (X(5.5, 0.1), 5.4, 8.1)], (1, 0, 0), 0.14, jit(TEAL))
        else:
            for i, z in enumerate((-2.4, -1.75)):
                lathe("rust", (X(3.9, 0.42), 3.2, z), [(0.27, 0), (0.31, 0.05), (0.31, 0.95), (0.27, 1.0)], 12, jit((OCHRE, TEAL)[i]))
                lathe("iron", (X(3.9, 0.42), 3.5, z), [(0.325, 0), (0.335, 0.05), (0.325, 0.1)], 12, IRON)
            block("iron", (X(3.1, 0.42), 3.12, -2.1), (0.75, 0.12, 1.6), bevel=0.02, tint=IRON)
            plate("rust", [(X(7.9, 0.1), 7.8, 5.0), (X(7.9, 0.1), 7.9, 6.9), (X(9.2, 0.1), 9.3, 6.8), (X(9.2, 0.1), 9.1, 5.1)], (-1, 0, 0), 0.13, jit(OCHRE, 0.05))


def ring_x(c, r1, r0, w, mat, tint, segs=16):
    c = np.asarray(c, float)
    vs, fs, uv = [], [], []
    for i in range(segs):
        k = math.tau * i / segs
        for r, x in ((r0, -w / 2), (r1, -w / 2), (r1, w / 2), (r0, w / 2)):
            vs.append(c + np.array([x, math.sin(k) * r, math.cos(k) * r]))
            uv.append((k * r1, x + r))
    for i in range(segs):
        j = (i + 1) % segs
        for a in range(4):
            b = (a + 1) % 4
            fs.append((i * 4 + a, i * 4 + b, j * 4 + b, j * 4 + a))
    bk(mat).add(vs, fs, tint, uv)


def roof_y(z):
    for (z0, y0), (z1, y1) in zip(PROFILE[3:], PROFILE[4:6]):
        if z0 <= z <= z1:
            return y0 + (y1 - y0) * (z - z0) / (z1 - z0)
    return 10.4


def roof():
    # Exhaust stacks
    for x, z, h, r in ((-2.6, 7.6, 3.1, 0.36), (-1.5, 8.1, 2.5, 0.30), (2.4, 7.9, 2.0, 0.42)):
        y = roof_y(z)
        lathe("iron", (x, y - 0.3, z), [(r * 1.5, 0), (r * 1.5, 0.5), (r, 0.7), (r, h), (r * 1.25, h + 0.02), (r * 1.25, h + 0.3), (r * 0.85, h + 0.3), (r * 0.8, h - 0.4)], 14, IRON)
        for k in (0.35, 0.7):
            lathe("rust", (x, y - 0.3 + h * k, z), [(r * 1.02, 0), (r * 1.12, 0.06), (r * 1.02, 0.14)], 14, RUST_D)
    # Cabin on the roof, railing, crates under a net, crane, antennas
    y = roof_y(-4.4)
    block("rust", (0.9, y + 0.5, -4.6), (3.0, 1.5, 3.4), bevel=0.16, tint=RUST)
    block("rust", (0.9, y + 1.36, -4.6), (2.4, 0.3, 2.8), bevel=0.10, tint=RUST_D)
    for z in (-5.4, -4.4):
        block("amber", (-0.62, y + 0.65, z), (0.06, 0.24, 0.55), bevel=0.0)
    lathe("iron", (1.5, y + 1.5, -5.2), [(0.45, 0), (0.45, 0.25), (0.62, 0.35), (0.3, 0.75), (0.05, 0.85)], 16, PATCH)
    for x, z, h in ((-2.9, -7.2, 3.6), (-2.5, -6.9, 2.5), (2.9, -1.4, 2.9)):
        beam("iron", (x, roof_y(z) - 0.1, z), (x, roof_y(z) + h, z), 0.07, 0.07, IRON)
        beam("iron", (x - 0.3, roof_y(z) + h * 0.8, z), (x + 0.3, roof_y(z) + h * 0.8, z), 0.04, 0.04, IRON)
    block("red", (-2.9, roof_y(-7.2) + 3.65, -7.2), (0.14, 0.14, 0.14), bevel=0.03)
    # Crane for heavy finds
    b = np.array((-2.3, roof_y(1.5), 1.5))
    lathe("iron", b - (0, 0.1, 0), [(0.75, 0), (0.75, 0.3), (0.5, 0.45), (0.5, 0.9), (0.2, 1.0)], 16, IRON)
    tip = b + np.array([-1.0, 2.4, -5.0])
    for dx in (-0.22, 0.22):
        beam("rust", b + (dx, 0.9, 0), tip + (dx * 0.5, 0, 0), 0.14, 0.18, OCHRE)
    for t in np.linspace(0.1, 0.9, 7):
        p, q = b + (0, 0.9, 0) + (tip - b - (0, 0.9, 0)) * t, b + (0, 0.9, 0) + (tip - b - (0, 0.9, 0)) * (t + 0.08)
        beam("iron", p + np.array((-0.2, 0, 0)), q + np.array((0.2, 0, 0)), 0.06, 0.06, IRON)
    beam("iron", tip, tip - (0, 1.4, 0), 0.04, 0.04, IRON)
    lathe("iron", tip - (0, 1.8, 0), [(0.5, 0), (0.55, 0.1), (0.5, 0.3), (0.15, 0.42)], 16, PATCH)   # magnet
    for i, (x, z, sx, sy, sz, t) in enumerate(((1.6, 2.2, 1.5, 0.9, 1.2, OCHRE), (2.6, 3.6, 1.0, 0.8, 1.5, TEAL), (1.3, 4.0, 1.2, 1.2, 1.1, PATCH), (-0.2, 4.6, 1.0, 0.7, 0.9, RUST_L))):
        block("rust", (x, roof_y(z) + sy / 2 + 0.02, z), (sx, sy, sz), yaw_axes(R.uniform(-14, 14)), 0.06, jit(t))
    pipe("iron", [(3.1, roof_y(-2) + 0.2, -2.0), (3.1, roof_y(6.0) + 0.25, 6.0), (1.0, roof_y(6.6) + 0.25, 6.6)], 0.16, PATCH)


def back():
    # Engine grille and two big exhausts at the rear
    z_at = lambda y: 11.7 + 0.8 * (8.8 - y) / 4.4
    block("iron", (0, 6.6, z_at(6.6) + 0.06), (5.4, 2.7, 0.5), bevel=0.10, tint=IRON)
    for i in range(8):
        block("rust", (0, 5.55 + i * 0.30, z_at(5.55 + i * 0.3) + 0.34), (5.0, 0.11, 0.18), bevel=0.02, tint=RUST_D)
    block("glow", (0, 6.6, z_at(6.6) + 0.20), (4.9, 2.2, 0.06), bevel=0.0)
    for s in (-1, 1):
        lathe_z("iron", (s * 3.7, 5.2, 12.0), [(0.62, -0.4), (0.62, 0.9), (0.72, 0.92), (0.72, 1.15), (0.5, 1.15), (0.45, 0.5)], 16, IRON)
        beam("rust", (s * 4.2, 9.0, 11.3), (s * 4.6, 3.0, 12.0), 0.4, 0.4, RUST_D, 0.06)


def hull_walls():
    """What a hero bumps into from outside and stands on top of."""
    def face(q):
        COL.add([np.asarray(p, float) for p in q], [tuple(range(len(q)))], (1, 1, 1))
    for s in (-1, 1):
        prev = None
        for y in (2.4, 7.4, 13.3):
            a, b = span(y + (0.001 if y < 13 else -0.001))
            cur = [(s * (wide(y) + 0.1), y, a), (s * (wide(y) + 0.1), y, b)]
            if prev:
                # the long outline: follow the profile between the two heights
                pts = [(z, yy) for z, yy in PROFILE if prev[0][1] < yy < y and z > 0]
                pts.sort(key=lambda p: p[1])
                face([prev[0], prev[1]] + [(s * (wide(yy) + 0.1), yy, z) for z, yy in pts] + [cur[1], cur[0]])
            prev = cur
    P = PROFILE
    for i in range(1, 8):
        (z0, y0), (z1, y1) = P[i], P[i + 1]
        if i == 1:  # front, open behind the bridge windows only for bolts: glassless slits are too narrow to climb through
            pass
        face([(-wide(y0), y0, z0), (wide(y0), y0, z0), (wide(y1), y1, z1), (-wide(y1), y1, z1)])
    # undercut beside and above the ramp
    d = np.array([0, P[1][1] - P[0][1], P[1][0] - P[0][0]], float)
    d /= np.linalg.norm(d)
    lo, hi = np.array([0, P[0][1], P[0][0]]), np.array([0, P[1][1], P[1][0]])
    cut = lo + d * (RAMP_L + 0.1)
    for s in (-1, 1):
        face([lo + (s * RAMP_W / 2, 0, 0), lo + (s * 5.0, 0, 0), cut + (s * 5.0, 0, 0), cut + (s * RAMP_W / 2, 0, 0)])
    face([cut + (-5, 0, 0), cut + (5, 0, 0), hi + (5, 0, 0), hi + (-5, 0, 0)])
    face([(-4.8, 2.4, -7.5), (4.8, 2.4, -7.5), (4.8, 2.4, 11.0), (-4.8, 2.4, 11.0)])
    for s in (-1, 1):  # tracks, a plain box each
        for z in (-4.5, 6.5):
            block(None, (s * 3.55, 1.2, z), (2.4, 2.3, 7.4), col=True)


# ------------------------------------------------------------------ inside

def inner():
    return jit(R.choice((RUST_D, RUST, PATCH, (0.34, 0.33, 0.29), (0.40, 0.33, 0.27), (0.30, 0.34, 0.31))), 0.08)


def rooms():
    W = 4.35
    wall = lambda q, t=RUST_D, f=False, m="rust": sheet(m, q, 0.9, t, f, True)
    # Floors
    sheet("deck", [(-W, DECK, 10.4), (W, DECK, 10.4), (W, DECK, -7.55), (-W, DECK, -7.55)], 0.8, (0.50, 0.415, 0.365), False, True)
    sheet("deck", [(-W, UPPER, 1.9), (W, UPPER, 1.9), (W, UPPER, -11.75), (-W, UPPER, -11.75)], 0.8, (0.47, 0.39, 0.345), False, True)
    sheet("rust", [(-W, UPPER - 0.3, 1.9), (W, UPPER - 0.3, 1.9), (W, UPPER - 0.3, -12.0), (-W, UPPER - 0.3, -12.0)], 0.9, RUST_D, True, True)
    block("rust", (0, UPPER - 0.15, 1.95), (2 * W, 0.34, 0.14), bevel=0.03, tint=RUST_D)
    # Side walls: lower deck, workshop, upper deck
    for s in (-1, 1):
        # one panel between two ribs at a time, each with a past of its own
        fore = lambda y: -7.55 - (min(y, 7.0) - DECK) / 4.3 * 4.4
        for y0, y1 in ((DECK, 4.9), (4.9, 7.0), (7.0, UPPER - 0.3)):
            for z0, z1 in ((None, -6.8), (-6.8, -4.0), (-4.0, -1.1), (-1.1, 2.0)):
                wall([(s * W, y0, fore(y0) if z0 is None else z0), (s * W, y0, z1), (s * W, y1, z1), (s * W, y1, fore(y1) if z0 is None else z0)], inner(), s < 0)
        top = lambda z: 11.6 - (z - 2.0) / 8.4 * 1.9
        for z0, z1 in ((2.0, 4.6), (4.6, 7.4), (7.4, 10.4)):
            for a, b in ((0.0, 0.33), (0.33, 0.66), (0.66, 1.0)):
                y = lambda z, k: DECK + (top(z) - DECK) * k
                wall([(s * W * (1 - 0.06 * a), y(z0, a), z0), (s * W * (1 - 0.06 * a), y(z1, a), z1), (s * W * (1 - 0.06 * b), y(z1, b), z1), (s * W * (1 - 0.06 * b), y(z0, b), z0)], inner(), s < 0)
        wall([(s * W, UPPER, -11.75), (s * W, UPPER, 2.0), (s * W * 0.90, 11.8, 2.0), (s * W * 0.90, 12.6, -10.35)], jit(RUST), s < 0)
    # Front slope of the hold above the ramp opening, nose ceiling
    wall([(-W, DECK, -7.55), (-RAMP_W / 2 - 0.05, DECK, -7.55), (-RAMP_W / 2 - 0.05, 7.0, -11.95), (-W, 7.0, -11.95)], RUST_D, False)
    wall([(RAMP_W / 2 + 0.05, DECK, -7.55), (W, DECK, -7.55), (W, 7.0, -11.95), (RAMP_W / 2 + 0.05, 7.0, -11.95)], RUST_D, False)
    for s in (-1, 1):
        beam("iron", (s * (RAMP_W / 2 + 0.16), DECK - 0.1, -7.62), (s * (RAMP_W / 2 + 0.16), 7.05, -12.07), 0.30, 0.42, IRON, 0.05)
    beam("iron", (-RAMP_W / 2 - 0.3, 7.02, -12.05), (RAMP_W / 2 + 0.3, 7.02, -12.05), 0.42, 0.36, IRON, 0.05)
    wall([(-W, 7.0, -11.95), (W, 7.0, -11.95), (W, UPPER - 0.3, -11.95), (-W, UPPER - 0.3, -11.95)], RUST_D, False)
    # Ceilings
    wall([(-W * 0.94, 11.6, 2.0), (W * 0.94, 11.6, 2.0), (W * 0.94, 9.7, 10.4), (-W * 0.94, 9.7, 10.4)], RUST_D, False)
    wall([(-W * 0.9, 12.6, -10.35), (W * 0.9, 12.6, -10.35), (W * 0.9, 11.8, 2.0), (-W * 0.9, 11.8, 2.0)], RUST_D, False)
    # Back wall of the workshop
    wall([(-W, DECK, 10.4), (W, DECK, 10.4), (W * 0.94, 9.7, 10.4), (-W * 0.94, 9.7, 10.4)], RUST_D, True)
    # Bridge front with the window slit; its frame is on the hull
    f = lambda y: -11.75 + (y - UPPER) * 0.35
    for y0, y1, x0, x1 in ((UPPER, 9.75, -W, W), (10.95, 12.6, -W, W), (9.75, 10.95, -W, -3.0), (9.75, 10.95, 3.0, W)):
        wall([(x0, y0, f(y0)), (x1, y0, f(y0)), (x1, y1, f(y1)), (x0, y1, f(y1))], RUST_D, False)
    sheet("iron", [(-3.0, 9.75, f(9.75)), (3.0, 9.75, f(9.75)), (3.0, 9.72, f(9.75) - 0.35), (-3.0, 9.72, f(9.75) - 0.35)], 1, IRON, False)
    # Bulkhead hold / workshop with a door, and the wall between den and stairwell
    for z, flip in ((2.0, True), (2.16, False)):
        for x0, x1, y0, y1 in ((-W, -1.15, DECK, UPPER - 0.3), (1.15, W, DECK, UPPER - 0.3), (-1.15, 1.15, 5.5, UPPER - 0.3)):
            wall([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], RUST, flip)
    for x in (-1.2, 1.2):
        block("iron", (x, 4.1, 2.08), (0.20, 2.85, 0.42), bevel=0.04, tint=IRON, col=True)
    block("iron", (0, 5.55, 2.08), (2.6, 0.22, 0.42), bevel=0.04, tint=IRON)
    block("amber", (0, 5.82, 1.94), (0.7, 0.10, 0.06), bevel=0.0)
    for z, flip in ((1.9, True), (2.05, False)):
        for x0, x1, y0, y1 in ((-W * 0.97, 2.3, UPPER - 0.3, 11.9), (2.3, W * 0.97, 11.2, 11.9)):
            wall([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], RUST, flip)
    stairs()
    frames()
    hold()
    workshop()
    den()
    bridge()


def stairs():
    # Steep steps along the right wall, with a smooth slope to walk on
    x0, x1, z0, z1 = 2.45, 4.25, 9.2, 1.95
    n = 20
    for i in range(n):
        t = (i + 0.5) / n
        block("iron", ((x0 + x1) / 2, DECK + (UPPER - DECK) * (i + 1) / n - 0.05, z0 + (z1 - z0) * t), (x1 - x0, 0.09, 0.46), bevel=0.02, tint=(0.36, 0.30, 0.26))
    for x in (x0, x1 - 0.04):
        beam("rust", (x, DECK - 0.1, z0), (x, UPPER - 0.1, z1), 0.10, 0.42, RUST_D, 0.02)
    COL.add([(x0, DECK, z0 + 0.15), (x1, DECK, z0 + 0.15), (x1, UPPER, z1 - 0.1), (x0, UPPER, z1 - 0.1)], [(0, 1, 2, 3)], (1, 1, 1))
    # Hand rail on the open side
    for t in np.linspace(0.04, 0.96, 7):
        y, z = DECK + (UPPER - DECK) * t, z0 + (z1 - z0) * t
        beam("iron", (x0, y, z), (x0, y + 1.0, z), 0.06, 0.06, IRON)
    beam("iron", (x0, DECK + 1.0, z0), (x0, UPPER + 1.0, z1), 0.08, 0.08, OCHRE)
    COL.add([(x0, DECK, z0), (x0, UPPER, z1), (x0, UPPER + 1.0, z1), (x0, DECK + 1.0, z0)], [(0, 1, 2, 3)], (1, 1, 1))


def frames():
    """Ribs, pipes and cables that break up the walls."""
    W = 4.35
    for s in (-1, 1):
        for z in (-6.8, -4.0, -1.1):
            beam("iron", (s * (W - 0.10), DECK, z), (s * (W - 0.10), UPPER - 0.3, z), 0.28, 0.24, IRON, 0.04)
        for z in (4.6, 7.4):
            beam("iron", (s * (W - 0.10), DECK, z), (s * (W * 0.94 - 0.10), 11.4 - (z - 2) * 0.23, z), 0.28, 0.24, IRON, 0.04)
        for z in (-8.9, -5.6, -2.2):
            beam("iron", (s * (W - 0.08), UPPER, z), (s * (W * 0.90 - 0.06), 12.3, z), 0.24, 0.20, IRON, 0.04)
        pipe("copper", [(s * (W - 0.28), 7.2, -10.6), (s * (W - 0.28), 7.2, 1.9)], 0.11, (0.85, 0.62, 0.5))
        pipe("iron", [(s * (W - 0.26), 6.85, -10.0), (s * (W - 0.26), 6.85, 1.9)], 0.08, PATCH)
        pipe("iron", [(s * (W - 0.45), 11.6, -9.8), (s * (W - 0.45), 11.25, 1.8)], 0.10, PATCH)
    for z in (-9.6, -6.8, -4.0, -1.1):
        beam("iron", (-W, UPPER - 0.42, z), (W, UPPER - 0.42, z), 0.24, 0.26, IRON, 0.04)
    for z in (-8.9, -5.6, -2.2):
        beam("iron", (-3.9, 12.35 - (z + 10) * 0.05, z), (3.9, 12.35 - (z + 10) * 0.05, z), 0.2, 0.2, IRON, 0.04)
    for z in (4.6, 7.4):
        beam("iron", (-4.0, 11.3 - (z - 2) * 0.226, z), (4.0, 11.3 - (z - 2) * 0.226, z), 0.24, 0.24, IRON, 0.04)
    # Sagging cables under the ceiling of the hold
    for x, z0, z1, d in ((-2.2, -9.6, -4.0, 0.7), (-1.9, -4.0, 1.9, 0.9), (1.6, -6.8, -1.1, 0.6), (2.3, -9.6, 1.9, 1.1)):
        pts = [(x + math.sin(t * 3) * 0.2, UPPER - 0.45 - d * 4 * t * (1 - t), z0 + (z1 - z0) * t) for t in np.linspace(0, 1, 9)]
        for a, b in zip(pts, pts[1:]):
            beam("dark", a, b, 0.05, 0.05, bevel=0.01)
    # Hooks and chains
    for x, z, l, thing in ((1.3, -5.2, 1.5, 0), (-0.9, -2.3, 1.1, 1), (0.9, -0.4, 1.3, 2)):
        for i in range(int(l / 0.16)):
            block("iron", (x, UPPER - 0.6 - i * 0.16, z), (0.05, 0.14, 0.09) if i % 2 else (0.09, 0.14, 0.05), bevel=0.02, tint=IRON)
        y = UPPER - 0.6 - l
        if thing == 0:      # an engine part
            lathe("rust", (x, y - 0.8, z), [(0.12, 0), (0.34, 0.12), (0.34, 0.5), (0.2, 0.62), (0.2, 0.8)], 12, TEAL)
        elif thing == 1:    # a droid arm
            beam("rust", (x, y, z), (x + 0.1, y - 0.5, z), 0.10, 0.10, BONE)
            beam("rust", (x + 0.1, y - 0.5, z), (x - 0.1, y - 0.95, z + 0.1), 0.08, 0.08, BONE)
            block("iron", (x - 0.1, y - 1.05, z + 0.1), (0.16, 0.18, 0.06), bevel=0.02, tint=IRON)
        else:
            ring_x((x, y - 0.35, z), 0.36, 0.20, 0.16, "iron", IRON, 12)


def lamp(x, y, z, drop=0.5, c="amber"):
    beam("iron", (x, y, z), (x, y - drop, z), 0.03, 0.03, IRON)
    lathe("iron", (x, y - drop - 0.14, z), [(0.24, 0), (0.20, 0.10), (0.06, 0.16)], 12, IRON)
    lathe(c, (x, y - drop - 0.24, z), [(0.05, 0), (0.12, 0.04), (0.12, 0.10), (0.05, 0.13)], 10)
    kit.LANTERNS.append(kit.Vector((x, y - drop - 0.35, z)))


def scrap(x, y, z, sx, sz, n, seed, h=0.35):
    """A heap of parts."""
    r = random.Random(seed)
    for i in range(n):
        px, pz = x + r.uniform(-sx, sx) * 0.5, z + r.uniform(-sz, sz) * 0.5
        k = 1 - max(abs(px - x) / sx, abs(pz - z) / sz) * 1.6
        py = y + r.uniform(0.0, h) * max(0.15, k)
        t = jit(r.choice((IRON, IRON, RUST_L, TEAL, OCHRE, BONE, PATCH)), 0.15)
        kind = r.randrange(5)
        if kind == 0:
            lathe("rust", (px, py, pz), [(0.05, 0), (0.13, 0.02), (0.13, 0.09), (0.05, 0.11)], 10, t)
        elif kind == 1:
            a, e = r.uniform(0, 6.28), r.uniform(-0.3, 0.5)
            l = r.uniform(0.25, 0.6)
            d = np.array([math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e)]) * l / 2
            beam("rust", np.array([px, py + 0.08, pz]) - d, np.array([px, py + 0.08, pz]) + d, 0.06, 0.06, t)
        else:
            s = r.uniform(0.10, 0.30)
            block("rust", (px, py + s * 0.3, pz), (s, s * r.uniform(0.3, 0.9), s * r.uniform(0.5, 1.4)), yaw_axes(r.uniform(0, 180)), 0.02, t)


def shelf(x, z, w, d=0.7, levels=(0.35, 1.25, 2.15), yaw=90.0, seed=1):
    with kit.at((x, DECK, z), yaw):
        for sx in (-1, 1):
            for sz in (-1, 1):
                beam("iron", (sx * w / 2, 0, sz * d / 2), (sx * w / 2, levels[-1] + 0.7, sz * d / 2), 0.07, 0.07, IRON)
        for i, y in enumerate(levels):
            block("rust", (0, y, 0), (w + 0.1, 0.06, d + 0.05), bevel=0.01, tint=jit(RUST_L))
            scrap(0, y + 0.04, 0, w * 0.95, d * 0.9, 13, seed * 10 + i, 0.3)
        block(None, (0, levels[-1] / 2 + 0.3, 0), (w + 0.1, levels[-1] + 0.6, d + 0.05), col=True)


def hold():
    # Lever for the ramp
    block("iron", (2.62, DECK + 1.15, -7.12), (0.34, 0.60, 0.20), bevel=0.04, tint=PATCH)
    beam("iron", (2.62, DECK, -7.12), (2.62, DECK + 0.9, -7.12), 0.12, 0.12, IRON)
    beam("rust", (2.62, DECK + 1.15, -7.00), (2.62, DECK + 1.62, -6.74), 0.06, 0.06, OCHRE)
    lathe("red", (2.62, DECK + 1.58, -6.72), [(0.02, 0), (0.06, 0.03), (0.06, 0.09), (0.02, 0.12)], 10)
    block("amber", (2.62, DECK + 1.36, -7.01), (0.20, 0.04, 0.02), bevel=0.0)
    # Droid pen on the left: bars, a gate, two dead lamps, oil on the floor. The droids are put in by the game.
    x1 = -1.95
    for z in np.linspace(-5.9, 0.9, 20):
        if not -2.1 < z < -1.2:
            beam("iron", (x1, DECK, z), (x1, DECK + 2.7, z), 0.06, 0.06, IRON, 0.01)
    for x in np.linspace(x1, -4.3, 7)[1:]:
        for z in (-5.9, 0.9):
            beam("iron", (x, DECK, z), (x, DECK + 2.7, z), 0.06, 0.06, IRON, 0.01)
    for y in (0.08, 1.4, 2.7):
        beam("rust", (x1, DECK + y, -5.95), (x1, DECK + y, 0.95), 0.12, 0.12, RUST_L)
        for z in (-5.9, 0.9):
            beam("rust", (x1, DECK + y, z), (-4.3, DECK + y, z), 0.12, 0.12, RUST_L)
    block("iron", (x1 + 0.04, DECK + 1.35, -1.65), (0.16, 0.5, 0.42), bevel=0.04, tint=PATCH)
    block("red", (x1 + 0.14, DECK + 1.45, -1.65), (0.04, 0.10, 0.10), bevel=0.0)
    block(None, (x1, DECK + 1.4, -2.5), (0.16, 2.8, 6.9), col=True)
    for z in (-5.9, 0.9):
        block(None, ((x1 - 4.3) / 2, DECK + 1.4, z), (2.4, 2.8, 0.16), col=True)
    # Shelves on the right, barrels, a conveyor under the suction tube
    shelf(3.85, -5.4, 2.3, seed=1)
    shelf(3.85, -2.55, 2.3, seed=2)
    for x, z, t in ((3.8, -7.0, OCHRE), (3.75, -0.9, TEAL), (3.75, -0.05, RUST_L)):
        lathe("rust", (x, DECK, z), [(0.34, 0), (0.38, 0.06), (0.36, 0.45), (0.38, 0.5), (0.36, 0.55), (0.38, 1.05), (0.33, 1.1)], 14, jit(t))
        block(None, (x, DECK + 0.55, z), (0.66, 1.1, 0.66), col=True)
    # Crates and loose finds; a heap in the corner of the pen
    for x, y, z, sx, sy, sz, t, a in ((3.7, 0.4, 1.3, 1.0, 0.8, 0.9, OCHRE, 6), (3.6, 1.1, 1.25, 0.8, 0.6, 0.7, TEAL, -14), (2.75, 0.3, 1.35, 0.7, 0.6, 0.7, PATCH, 20)):
        block("rust", (x, DECK + y, z), (sx, sy, sz), yaw_axes(a), 0.05, jit(t), True)
        for k in (-0.3, 0.3):
            block("iron", (x, DECK + y, z + k * sz), (sx + 0.03, sy + 0.03, 0.07), yaw_axes(a), 0.01, IRON)
    scrap(-3.6, DECK, 0.1, 1.2, 1.2, 34, 31, 0.5)
    scrap(3.5, DECK, -7.1, 1.0, 0.7, 10, 32, 0.2)
    scrap(3.0, DECK, -3.95, 0.7, 0.5, 9, 33, 0.25)
    # Suction tube that pulls finds up from the ground
    pts = [(3.5, 8.1, -8.6), (3.5, 6.6, -8.6), (3.2, 5.4, -8.9)]
    pipe("copper", pts, 0.42, (0.75, 0.58, 0.48), 16)
    for z in (-7.0, -3.1, 0.3):
        lamp(0.2, UPPER - 0.45, z, 0.9)


def workshop():
    W = 4.35
    # Long bench on the left wall with a vice, tools and a half built droid
    block("wood", (-3.75, DECK + 0.95, 4.9), (1.05, 0.12, 4.2), bevel=0.02, tint=(0.62, 0.48, 0.38))
    for z in (3.0, 4.9, 6.8):
        block("iron", (-3.75, DECK + 0.45, z), (0.9, 0.9, 0.14), bevel=0.02, tint=IRON)
    block(None, (-3.75, DECK + 0.5, 4.9), (1.05, 1.02, 4.2), col=True)
    scrap(-3.8, DECK + 1.02, 5.9, 0.9, 1.6, 16, 51, 0.22)
    lathe("rust", (-3.7, DECK + 1.01, 3.6), [(0.30, 0), (0.32, 0.06), (0.31, 0.30), (0.26, 0.42), (0.14, 0.50), (0.02, 0.53)], 18, BONE)   # astromech head
    block("red", (-3.42, DECK + 1.24, 3.66), (0.06, 0.08, 0.10), bevel=0.0)
    # Tool board
    block("wood", (-4.24, DECK + 2.3, 4.9), (0.08, 1.4, 3.6), bevel=0.02, tint=(0.5, 0.38, 0.30))
    r = random.Random(4)
    for i in range(15):
        z, y = 3.35 + (i % 8) * 0.45, DECK + 2.0 + (i // 8) * 0.62
        beam("iron", (-4.16, y, z), (-4.16, y + r.uniform(0.2, 0.42), z + r.uniform(-0.04, 0.04)), 0.05, 0.05, IRON if i % 3 else OCHRE)
        block("iron", (-4.16, y + 0.4, z), (0.06, 0.10, r.uniform(0.08, 0.2)), bevel=0.02, tint=PATCH)
    # Smelter in the back: a drum with a burning mouth and a chimney
    c = np.array((-1.6, DECK, 9.1))
    lathe("rust", c, [(1.05, 0), (1.15, 0.15), (1.15, 2.1), (0.9, 2.6), (0.42, 2.9), (0.38, 5.9)], 20, RUST_D)
    for y in (0.4, 1.9):
        lathe("iron", c + (0, y, 0), [(1.16, 0), (1.22, 0.06), (1.16, 0.14)], 20, IRON)
    block("iron", c + (0, 1.15, -1.06), (1.1, 0.95, 0.35), bevel=0.06, tint=IRON)
    block("glow", c + (0, 1.15, -1.22), (0.78, 0.62, 0.08), bevel=0.0)
    for i in range(4):
        beam("iron", c + (-0.3 + i * 0.2, 0.8, -1.28), c + (-0.3 + i * 0.2, 1.5, -1.28), 0.04, 0.04, IRON)
    block(None, c + (0, 1.5, 0), (2.1, 3.0, 2.1), col=True)
    kit.LANTERNS.append(kit.Vector(c + (0, 1.5, -2.0)))
    # Engine: flywheel housing and pistons beside the smelter
    for i in range(2):
        x = 0.12 + i * 0.62
        lathe("iron", (x, DECK, 9.7), [(0.28, 0), (0.28, 1.5), (0.22, 1.6), (0.10, 1.65), (0.10, 2.4 + i * 0.14), (0.2, 2.45 + i * 0.14), (0.2, 2.7 + i * 0.14)], 12, PATCH)
    block("rust", (0.43, DECK + 0.35, 9.7), (1.3, 0.7, 0.9), bevel=0.08, tint=TEAL, col=True)
    # Hammocks high on the left wall, where small people sleep
    for k, (z, y, m) in enumerate(((3.9, 6.2, "cloth_rust"), (6.2, 6.6, "cloth_ochre"), (5.0, 8.0, "cloth_teal"))):
        vs, fs, uv = [], [], []
        for i in range(9):
            for j in range(5):
                t, u = i / 8, j / 4
                vs.append((-4.1 + 2.0 * u, y - 0.55 * math.sin(math.pi * t) - 0.18 * math.sin(math.pi * u) * math.sin(math.pi * t), z - 0.9 + 1.8 * t))
                uv.append((u * 1.6, t * 1.8))
        for i in range(8):
            for j in range(4):
                a = i * 5 + j
                fs.append((a, a + 1, a + 6, a + 5))
        bk(m).add(vs, fs, (1, 1, 1), uv)
        bk(m).add([(p[0], p[1] - 0.012, p[2]) for p in vs], [f[::-1] for f in fs], (0.8, 0.8, 0.8), uv)
        for z1 in (z - 0.9, z + 0.9):
            beam("wood", (-4.15, y, z1), (-2.05, y, z1), 0.06, 0.06, (0.6, 0.46, 0.36))
    for s in (3.0, 7.1):
        beam("iron", (-2.1, DECK, s), (-2.1, 8.6, s), 0.07, 0.07, IRON)
    lamp(0.0, 9.9, 5.2, 2.9)


def den():
    """The chief's room: carpets, cushions, trophies of a long life of collecting."""
    Y = UPPER
    for (x, z, sx, sz, m, a) in ((-0.4, -3.6, 3.6, 2.6, "cloth_rust", 4), (1.2, -5.2, 2.4, 1.8, "cloth_plum", -12)):
        ax = yaw_axes(a)
        block(m, (x, Y + 0.02 + 0.012 * (m == "cloth_plum"), z), (sx, 0.03, sz), ax, 0.0, (1, 1, 1))
    for x, z, s, m in ((-3.3, -3.0, 1.0, "cloth_plum"), (-3.2, -4.1, 0.9, "cloth_ochre"), (-2.4, -3.5, 0.8, "cloth_rust"), (-3.5, -3.6, 0.7, "cloth_teal")):
        lathe(m, (x, Y + 0.04, z), [(s * 0.30, 0), (s * 0.5, 0.10), (s * 0.5, 0.18), (s * 0.28, 0.30), (0.02, 0.32)], 14, wobble=0.06)
    # Throne made of a speeder seat
    block("iron", (-3.75, Y + 0.35, -3.5), (0.8, 0.5, 1.1), bevel=0.06, tint=IRON, col=True)
    block("rust", (-4.0, Y + 1.0, -3.5), (0.22, 1.2, 1.0), bevel=0.08, tint=(0.45, 0.20, 0.14), col=True)
    block("rust", (-3.65, Y + 0.66, -3.5), (0.75, 0.16, 0.95), bevel=0.06, tint=(0.50, 0.23, 0.16))
    # Trophy wall on the right: helmets on a shelf
    block("wood", (3.75, Y + 1.25, -3.9), (0.5, 0.08, 3.2), bevel=0.02, tint=(0.55, 0.42, 0.33))
    for i, z in enumerate((-5.1, -4.3, -3.5, -2.7)):
        c = (3.72, Y + 1.29, z)
        if i == 0:     # white trooper helmet
            lathe("rust", c, [(0.17, 0), (0.19, 0.10), (0.17, 0.22), (0.19, 0.28), (0.17, 0.40), (0.10, 0.48), (0.01, 0.50)], 14, (0.90, 0.88, 0.84))
            block("dark", (3.54, Y + 1.56, z), (0.06, 0.06, 0.24), bevel=0.0)
        elif i == 1:   # droid eye
            lathe("iron", c, [(0.10, 0), (0.14, 0.04), (0.05, 0.10), (0.16, 0.20), (0.18, 0.32), (0.10, 0.42), (0.01, 0.43)], 14, IRON)
            block("cyan", (3.55, Y + 1.57, z), (0.04, 0.08, 0.08), bevel=0.0)
        elif i == 2:   # skull with horns
            lathe("rust", c, [(0.08, 0), (0.14, 0.08), (0.17, 0.20), (0.13, 0.32), (0.01, 0.36)], 12, BONE)
            for s in (-1, 1):
                beam("rust", (3.72, Y + 1.55, z + s * 0.12), (3.66, Y + 1.78, z + s * 0.32), 0.05, 0.05, BONE)
        else:          # pilot helmet
            lathe("rust", c, [(0.17, 0), (0.20, 0.12), (0.20, 0.26), (0.14, 0.38), (0.01, 0.42)], 14, OCHRE)
            block("amber", (3.54, Y + 1.48, z), (0.05, 0.10, 0.22), bevel=0.0)
    block("iron", (3.9, Y + 0.45, -0.7), (0.6, 0.9, 1.3), bevel=0.05, tint=PATCH, col=True)
    scrap(3.85, Y + 0.9, -0.7, 0.5, 1.1, 10, 77, 0.2)
    # Curtain between den and bridge
    for s in (-1, 1):
        for i in range(5):
            x = s * (1.6 + i * 0.5)
            block("cloth_teal" if s < 0 else "cloth_rust", (x, Y + 1.5, -6.9 + 0.07 * (i % 2)), (0.52, 2.7, 0.06), yaw_axes(18 if i % 2 else -18), 0.0)
    beam("wood", (-4.1, Y + 2.9, -6.9), (4.1, Y + 2.9, -6.9), 0.09, 0.09, (0.55, 0.42, 0.33))
    lamp(-0.3, 12.0, -3.8, 1.2)


def bridge():
    Y = UPPER
    f = lambda y: -11.75 + (y - Y) * 0.35
    # Console along the window
    for x0, x1, a in ((-2.9, -1.0, 0.0), (-0.95, 0.95, 0.0), (1.0, 2.9, 0.0)):
        block("iron", ((x0 + x1) / 2, Y + 0.45, -11.05), (x1 - x0, 0.9, 0.65), bevel=0.05, tint=IRON, col=True)
        lean = np.array([[1, 0, 0], [0, 0.94, 0.34], [0, -0.34, 0.94]])
        block("rust", ((x0 + x1) / 2, Y + 0.98, -10.95), (x1 - x0 - 0.06, 0.10, 0.72), lean, 0.03, RUST_D)
    r = random.Random(9)
    for i in range(44):
        x, v = r.uniform(-2.75, 2.75), r.uniform(-0.26, 0.26)
        if abs(x) < 0.5:
            continue
        block(r.choice(("amber", "red", "cyan", "teal", "iron", "iron")), (x, Y + 1.05 - v * 0.34, -10.95 + v * 0.94), (r.uniform(0.04, 0.14), 0.04, r.uniform(0.04, 0.08)), bevel=0.0, tint=PATCH)
    # Steering wheel, built for somebody one metre tall: a step in front of it
    for a in range(12):
        k0, k1 = math.tau * a / 12, math.tau * (a + 1) / 12
        p = lambda k: (math.cos(k) * 0.34, Y + 1.18 + math.sin(k) * 0.20, -10.62 + math.sin(k) * -0.27)
        beam("rust", p(k0), p(k1), 0.05, 0.05, OCHRE)
    beam("iron", (0, Y + 1.18, -10.62), (0, Y + 0.9, -10.9), 0.07, 0.07, IRON)
    block("wood", (0, Y + 0.18, -10.15), (1.5, 0.36, 0.7), bevel=0.03, tint=(0.6, 0.46, 0.36), col=True)
    # Periscope
    beam("iron", (2.1, 12.3, -9.4), (2.1, Y + 1.5, -9.4), 0.16, 0.16, PATCH)
    block("iron", (2.1, Y + 1.45, -9.4), (0.5, 0.26, 0.26), bevel=0.05, tint=IRON)
    block("dark", (-3.6, Y + 1.5, -9.3), (0.06, 0.8, 1.1), bevel=0.0)
    rr = random.Random(2)
    for i in range(5):       # map of the route
        block("teal", (-3.56, Y + 1.2 + i * 0.15, -9.3), (0.02, 0.012, 1.0), bevel=0.0)
    for i in range(9):
        block("cyan" if i % 3 else "amber", (-3.55, Y + 1.5 + rr.uniform(-0.3, 0.3), -9.3 + rr.uniform(-0.45, 0.45)), (0.03, 0.03, rr.uniform(0.03, 0.14)), bevel=0.0)
    block("iron", (-3.75, Y + 1.5, -9.3), (0.24, 1.1, 1.4), bevel=0.05, tint=IRON)
    lamp(0.0, 12.4, -9.2, 1.2)


# ------------------------------------------------------------------ moving parts

def ramp():
    """Lies flat from the hinge towards -z; the game turns it."""
    L, W = RAMP_L, RAMP_W
    sheet("deck", [(-W / 2, 0.10, 0), (W / 2, 0.10, 0), (W / 2, 0.10, -L), (-W / 2, 0.10, -L)], 0.9, (0.52, 0.43, 0.37))
    for i, (z0, z1) in enumerate(((0, -2.0), (-2.05, -4.2), (-4.25, -L))):
        for x0, x1 in ((-W / 2, -0.05), (0.05, W / 2)):
            plate("rust", [(x0, -0.05, z0), (x1, -0.05, z0), (x1, -0.05, z1), (x0, -0.05, z1)], (0, -1, 0), 0.10, rust())
    for s in (-1, 1):
        beam("rust", (s * W / 2, 0.03, 0), (s * W / 2, 0.03, -L), 0.14, 0.34, RUST_D, 0.03)
    beam("iron", (-W / 2, 0.0, -L), (W / 2, 0.0, -L), 0.22, 0.22, IRON, 0.05)
    beam("iron", (-W / 2 - 0.1, 0.0, 0), (W / 2 + 0.1, 0.0, 0), 0.30, 0.30, IRON, 0.08)
    for i in range(11):
        beam("iron", (-W / 2 + 0.25, 0.13, -0.5 - i * 0.55), (W / 2 - 0.25, 0.13, -0.5 - i * 0.55), 0.09, 0.07, (0.40, 0.33, 0.28))
    COL.add([(-W / 2, 0.12, 0.05), (W / 2, 0.12, 0.05), (W / 2, 0.12, -L), (-W / 2, 0.12, -L)], [(0, 1, 2, 3)], (1, 1, 1))


def track():
    """One of the four track units. The belt has its length in UV.x, so that the shader can move it."""
    L, H, W = 7.3, 2.25, 2.05
    r0, r1 = 0.72, 0.62      # rollers at the ends, the front edge climbs
    path = []
    front, rear = (-L / 2 + r0, H - r0 - 0.25), (L / 2 - r1, H - r1 - 0.3)
    low = [(-L / 2 + 1.55, 0.0), (L / 2 - 1.45, 0.0)]
    for z in np.linspace(low[0][0], low[1][0], 9):
        path.append((z, 0.0))
    for a in np.linspace(-62, 90, 9):
        k = math.radians(a)
        path.append((rear[0] + math.cos(k) * r1, rear[1] + math.sin(k) * r1))
    for z in np.linspace(rear[0], front[0], 7)[1:-1]:
        path.append((z, (rear[1] + r1) + (front[1] + r0 - rear[1] - r1) * (rear[0] - z) / (rear[0] - front[0]) - 0.07 * math.sin((rear[0] - z) / (rear[0] - front[0]) * math.pi)))
    for a in np.linspace(90, 242, 9):
        k = math.radians(a)
        path.append((front[0] + math.cos(k) * r0, front[1] + math.sin(k) * r0))
    n = len(path)
    p = np.array(path)
    d = np.linalg.norm(np.roll(p, -1, 0) - p, axis=1)
    total = d.sum()
    scale = round(total / 0.5) * 0.5 / total   # a whole number of treads
    nrm = np.zeros_like(p)
    for i in range(n):
        t = p[(i + 1) % n] - p[i - 1]
        nrm[i] = np.array([t[1], -t[0]]) / np.linalg.norm(t)
    vs, uv, fs = [], [], []
    u = 0.0
    for i in range(n + 1):
        j = i % n
        for x, o in ((-W / 2, 0.0), (W / 2, 0.0), (W / 2, -0.20), (-W / 2, -0.20)):
            vs.append((x, p[j][1] + nrm[j][1] * o, p[j][0] + nrm[j][0] * o))
            uv.append((u * scale, x + o * 2))
        u += d[j] if i < n else 0
    for i in range(n):
        for a in range(4):
            b = (a + 1) % 4
            fs.append((i * 4 + a, i * 4 + b, (i + 1) * 4 + b, (i + 1) * 4 + a))
    bk("belt").add(vs, fs, (0.27, 0.235, 0.22), uv)
    # Cleats that stick out: fixed shape in the silhouette, the moving pattern is painted by the shader
    for s in (-1, 1):
        x = s * (W / 2 - 0.16)
        for (z, y), r in ((front, r0 - 0.24), (rear, r1 - 0.24)):
            ring_x((x, y, z), r, 0.16, 0.34, "iron", IRON, 18)
            for a in range(6):
                k = math.tau * a / 6
                beam("rust", (x, y, z), (x, y + math.sin(k) * (r - 0.06), z + math.cos(k) * (r - 0.06)), 0.12, 0.10, RUST_D)
            lathe_x("iron", (x + s * 0.18, y, z), [(0.20, 0), (0.16, 0.12 * s), (0.02, 0.14 * s)], 12, PATCH)
        for z in np.linspace(low[0][0] + 0.15, low[1][0] - 0.15, 5):
            ring_x((x, 0.62, z), 0.40, 0.12, 0.32, "iron", IRON, 16)
            lathe_x("rust", (x + s * 0.15, 0.62, z), [(0.24, 0), (0.20, 0.10 * s), (0.02, 0.12 * s)], 12, RUST_D)
        beam("rust", (s * (W / 2 - 0.02), 1.05, -L / 2 + 1.0), (s * (W / 2 - 0.02), 1.05, L / 2 - 0.9), 0.14, 0.36, RUST, 0.04)
        for z in (-1.9, 0.0, 1.9):
            beam("rust", (s * (W / 2 - 0.02), 1.05, z), (s * (W / 2 - 0.02), 1.85, z), 0.16, 0.30, RUST_D, 0.03)
    block("iron", (0, 1.15, 0), (W - 0.7, 0.9, L - 2.6), bevel=0.05, tint=IRON)
    for i in range(6):   # sand caught on the frame
        block("rust", (R.uniform(-0.6, 0.6), 1.62, R.uniform(-2, 2)), (0.5, 0.08, 0.5), yaw_axes(R.uniform(0, 90)), 0.03, (0.74, 0.55, 0.40))


def lathe_x(mat, c, prof, segs, tint):
    b = bk(mat)
    n = len(b.v)
    lathe(mat, (0, 0, 0), prof, segs, tint)
    for i in range(n, len(b.v)):
        v = b.v[i]
        b.v[i] = np.stack([v[:, 1], v[:, 0], v[:, 2]], 1) + np.asarray(c, float)


def loot():
    """Containers, each around its own origin with the front to +z; full_<n> disappears once it has been searched."""
    def both(n, body, full):
        with group("loot_%d" % n):
            body()
        with group("full_%d" % n):
            full()

    def bin_():
        for x, z, sx, sz in ((0, -0.42, 1.3, 0.06), (0, 0.42, 1.3, 0.06), (-0.63, 0, 0.06, 0.84), (0.63, 0, 0.06, 0.84)):
            block("rust", (x, 0.36, z), (sx, 0.72, sz), bevel=0.02, tint=jit(OCHRE))
        block("rust", (0, 0.08, 0), (1.24, 0.06, 0.8), bevel=0.0, tint=RUST_D)
        block("iron", (0, 0.72, 0.44), (1.36, 0.10, 0.10), bevel=0.02, tint=IRON)
        block(None, (0, 0.36, 0), (1.3, 0.72, 0.9), col=True)
    both(0, bin_, lambda: scrap(0, 0.42, 0, 1.05, 0.62, 22, 5, 0.40))

    def rack():     # droid parts on a cart
        block("iron", (0, 0.32, 0), (1.3, 0.10, 0.75), bevel=0.03, tint=IRON)
        for x in (-0.5, 0.5):
            for z in (-0.3, 0.3):
                ring_x((x, 0.14, z), 0.14, 0.04, 0.08, "iron", IRON, 10)
        beam("rust", (-0.66, 0.3, 0), (-0.78, 1.0, 0), 0.06, 0.5, RUST_L)
        block(None, (0, 0.35, 0), (1.3, 0.7, 0.75), col=True)

    def parts():
        lathe("rust", (0.25, 0.37, 0.0), [(0.26, 0), (0.28, 0.05), (0.27, 0.24), (0.22, 0.34), (0.12, 0.41), (0.02, 0.43)], 16, (0.32, 0.40, 0.62))
        block("cyan", (0.25, 0.60, 0.26), (0.09, 0.07, 0.05), bevel=0.0)
        scrap(-0.3, 0.37, 0, 0.55, 0.5, 12, 15, 0.28)
    both(1, rack, parts)

    def locker():
        block("rust", (0, 0.95, -0.06), (1.0, 1.9, 0.55), bevel=0.04, tint=TEAL, col=True)
        block("iron", (0, 0.95, 0.20), (0.86, 1.72, 0.06), bevel=0.0, tint=RUST_D)
        for y in (0.55, 1.1, 1.62):
            block("iron", (0, y, 0.20), (0.86, 0.05, 0.18), bevel=0.01, tint=IRON)
    def cells():
        for i, y in enumerate((0.13, 0.58, 1.13)):
            for k in range(4):
                lathe("iron" if (i + k) % 3 else "copper", (-0.31 + k * 0.205, y, 0.26), [(0.07, 0), (0.08, 0.03), (0.08, 0.28), (0.05, 0.32)], 10, PATCH)
                if (i + k) % 3:
                    block("amber" if i else "cyan", (-0.31 + k * 0.205, y + 0.17, 0.345), (0.04, 0.10, 0.02), bevel=0.0)
    both(2, locker, cells)

    def tray():
        block("rust", (0, 0.03, 0), (0.95, 0.05, 0.62), bevel=0.01, tint=PATCH)
        for z in (-0.30, 0.30):
            block("rust", (0, 0.09, z), (0.95, 0.12, 0.04), bevel=0.01, tint=PATCH)
    def chips():
        r = random.Random(3)
        for i in range(12):
            x, z = -0.36 + (i % 4) * 0.24, -0.18 + (i // 4) * 0.18
            block("rust", (x, 0.085, z), (0.18, 0.04, 0.12), yaw_axes(r.uniform(-12, 12)), 0.01, (0.12, 0.34, 0.22))
            block("amber" if i % 3 else "cyan", (x + 0.03, 0.115, z), (0.05, 0.02, 0.04), bevel=0.0)
    both(3, tray, chips)

    def strongbox():
        block("iron", (0, 0.33, 0), (1.05, 0.62, 0.66), bevel=0.06, tint=IRON, col=True)
        for x in (-0.38, 0.38):
            block("copper", (x, 0.34, 0), (0.12, 0.68, 0.72), bevel=0.02, tint=(0.95, 0.75, 0.5))
        lid = np.array([[1, 0, 0], [0, 0.34, -0.94], [0, 0.94, 0.34]])
        block("iron", (0, 0.92, -0.40), (1.05, 0.12, 0.64), lid, 0.04, IRON)
        block("dark", (0, 0.645, 0), (0.86, 0.02, 0.48), bevel=0.0)
    def treasure():
        r = random.Random(8)
        for i in range(34):
            x, z = r.uniform(-0.38, 0.38), r.uniform(-0.2, 0.2)
            block("copper", (x, 0.66 + r.uniform(0, 0.08), z), (0.11, 0.025, 0.06), yaw_axes(r.uniform(0, 180)), 0.008, (1.0, 0.86, 0.5))
        lathe("crystal", (0.18, 0.68, 0.05), [(0.03, 0), (0.06, 0.06), (0.05, 0.16), (0.0, 0.24)], 6)
        lathe("rust", (-0.2, 0.66, 0.0), [(0.07, 0), (0.03, 0.05), (0.03, 0.12), (0.09, 0.22), (0.08, 0.22)], 12, (0.85, 0.70, 0.32))
    both(4, strongbox, treasure)


def sled():
    """Small repulsor sled the thieves flee on: a cargo skid with an engine nobody would call safe."""
    block("rust", (0, 0.20, 0.1), (1.7, 0.16, 3.2), bevel=0.05, tint=RUST)
    for s in (-1, 1):
        beam("iron", (s * 0.85, 0.10, -1.6), (s * 0.85, 0.10, 1.6), 0.16, 0.22, IRON, 0.05)
        beam("iron", (s * 0.85, 0.10, -1.6), (s * 0.55, 0.45, -2.3), 0.14, 0.16, IRON, 0.04)
        beam("iron", (s * 0.8, 0.25, 0.2), (s * 0.8, 0.95, 0.2), 0.06, 0.06, IRON)
        beam("iron", (s * 0.8, 0.25, 1.6), (s * 0.8, 0.95, 1.6), 0.06, 0.06, IRON)
        beam("rust", (s * 0.8, 0.95, 0.15), (s * 0.8, 0.95, 1.65), 0.07, 0.07, OCHRE)
        for z in (-1.1, 0.9):
            lathe("iron", (s * 0.55, -0.02, z), [(0.24, 0), (0.28, 0.05), (0.22, 0.14)], 14, IRON)
            lathe("cyan", (s * 0.55, -0.045, z), [(0.19, 0), (0.19, 0.03)], 14)
    block("rust", (0, 0.50, -1.55), (1.2, 0.45, 0.6), bevel=0.10, tint=TEAL)
    beam("iron", (0, 0.6, -1.35), (0, 1.0, -0.95), 0.06, 0.06, IRON)
    beam("rust", (-0.28, 1.0, -0.95), (0.28, 1.0, -0.95), 0.06, 0.06, OCHRE)
    lathe_z("iron", (0, 0.62, 1.75), [(0.26, -0.6), (0.34, -0.4), (0.34, 0.2), (0.24, 0.4), (0.18, 0.35)], 16, PATCH)
    lathe_z("glow", (0, 0.62, 1.75), [(0.17, 0.30), (0.15, 0.36)], 16, (1, 1, 1))
    scrap(0, 0.28, 0.75, 1.2, 1.0, 10, 21, 0.3)


if __name__ == "__main__":
    kit.reset()
    for name, build in (("hull", outside), ("inside", rooms), ("ramp", ramp), ("track", track), ("sled", sled)):
        with group(name):
            build()
    loot()
    kit.finish("sandcrawler.glb", rays=20, alone=True)
    print("SANDCRAWLER_OK")
