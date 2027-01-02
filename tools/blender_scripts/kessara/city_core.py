# The heart of Mos Vespera, taken over from the approved city sample: domed tower, gatehouse, gate arch, landing pad.
import math

import numpy as np

from kit import *  # first: loads bpy, which provides mathutils
from mathutils import Vector

kit_beam = beam

PLASTER = (1.0, 0.95, 0.90)


def tower(T):
    c = (-14.6, T, -12.0)
    n = 11
    prof = [(5.25 - 0.55 * (j / n) ** 0.8, 8.6 * j / n) for j in range(n + 1)]
    lathe("plaster", c, prof, 40, PLASTER, True, 0.006)
    lathe("stone", c, [(5.6, -0.3), (5.55, 0.55), (5.42, 0.75), (5.1, 0.8)], 40, STONE_D)
    lathe("stone", c, [(4.6, 5.02), (5.02, 5.06), (5.05, 5.30), (4.7, 5.36)], 40, (0.86, 0.66, 0.50))
    # Cornice, dark lantern storey with ribs, copper dome.
    lathe("stone", c, [(4.6, 8.3), (5.0, 8.5), (5.35, 8.75), (5.35, 9.0), (4.9, 9.1)], 40, (0.90, 0.73, 0.57))
    lathe("dark", c, [(4.55, 9.0), (4.55, 10.2)], 40)
    for i in range(20):
        a = math.tau * i / 20
        o = Vector((math.cos(a), 0, math.sin(a)))
        p = Vector(c)
        beam("metal", p + o * 4.72 + Vector((0, 9.0, 0)), p + o * 4.92 + Vector((0, 10.1, 0)), 0.30, 0.22, (0.66, 0.46, 0.36))
    lathe("copper", c, [(4.9, 9.95), (5.75, 10.02), (5.85, 10.18), (5.55, 10.42), (5.2, 10.5)], 40, (0.80, 0.70, 0.66))
    R, H, m = 5.25, 3.7, 9
    dome = [(R * math.cos(t), 10.45 + H * math.sin(t)) for t in np.linspace(0, math.pi / 2 * 0.95, m)]
    lathe("copper", c, dome, 40, (1, 1, 1), True)
    for i in range(10):
        a = math.tau * (i + 0.5) / 10
        for (r0, y0), (r1, y1) in zip(dome, dome[1:]):
            q = lambda r, y: (c[0] + (r + 0.03) * math.cos(a), c[1] + y + 0.03, c[2] + (r + 0.03) * math.sin(a))
            beam("copper", q(r0, y0), q(r1, y1), 0.24, 0.14, (0.74, 0.62, 0.58), 0.03)
    lathe("copper", c, [(0.9, 14.0), (0.95, 14.2), (0.6, 14.45), (0.25, 14.7), (0.12, 15.1)], 16, (0.8, 0.7, 0.66))
    beam("metal", (c[0], c[1] + 15, c[2]), (c[0], c[1] + 17.6, c[2]), 0.08, tint=IRON)
    beam("metal", (c[0] - 0.5, c[1] + 16.6, c[2]), (c[0] + 0.5, c[1] + 16.6, c[2]), 0.05, tint=IRON)

    def on_wall(ang, y):
        a = math.radians(ang)
        r = 5.25 - 0.55 * (y / 8.6) ** 0.8
        return (c[0] + r * math.cos(a), c[1] + y, c[2] + r * math.sin(a)), 90 - ang
    for ang in (18, 52, 86, 120):
        p, w = on_wall(ang, 5.9)
        arched_opening(p, w, 0.75, 1.6, "window")
    p, w = on_wall(38, 0.05)
    arched_opening(p, w, 1.7, 3.0, "door", 0.34, 0.22)
    # Awning over the tower door.
    a = math.radians(38)
    o, s = Vector((math.cos(a), 0, math.sin(a))), Vector((math.sin(a), 0, -math.cos(a)))
    b = Vector(c) + o * 5.0 + Vector((0, 4.4, 0))
    f = Vector(c) + o * 7.6 + Vector((0, 3.2, 0))
    awning([b - s * 1.8, b + s * 1.8, f - s * 2.1, f + s * 2.1], "cloth_ochre", 0.22)
    for k in (-1, 1):
        beam("wood", Vector(c) + o * 7.55 + s * 2.05 * k, f + s * 2.05 * k + Vector((0, 0.25, 0)), 0.12, tint=WOOD, col=True)
    lantern(Vector(c) + o * 5.5 + s * 1.5 + Vector((0, 3.3, 0)), 1.0, True)
    pot(*(Vector(c) + o * 6.0 - s * 1.7), 1.1)
    pot(*(Vector(c) + o * 5.9 - s * 2.4), 0.9, (0.62, 0.40, 0.32), 2)
    barrel(*(Vector(c) + o * 5.95 + s * 2.5), 1.0)


def gatehouse(T):
    x0, x1, z0, z1 = 0.4, 6.2, -20.4, -14.6
    gridbox("plaster", (x0, T - 0.2, z0), (x1, T + 8.4, z1), 0.9, PLASTER, 0.28, True)
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    block("stone", (cx, T + 0.25, cz), (x1 - x0 + 0.45, 0.9, z1 - z0 + 0.45), None, 0.12, STONE_D, col=True)
    for y, w, h in ((8.4, 0.0, 0.34), (8.72, 0.35, 0.30)):
        block("stone", (cx, T + y, cz), (x1 - x0 + w, h, z1 - z0 + w), None, 0.08, (0.85, 0.67, 0.50))
    # Quoins on the two visible corners.
    for i in range(9):
        k = 0.28 * (i + 0.5) / 9.4
        for x in (x0 + k, x1 - k):
            w = 0.95 if i % 2 else 0.62
            block("stone", (x + (0.22 if x < cx else -0.22) * (i % 2), T + 0.98 + i * 0.82, z1 - k - 0.14), (w, 0.72, 0.42), None, 0.05, jit((0.86, 0.69, 0.54), 0.07), 0.012)
    lathe("dark", (cx, T, cz), [(2.35, 8.8), (2.35, 9.7)], 8)
    for i in range(12):
        a = math.tau * i / 12
        o = Vector((math.cos(a), 0, math.sin(a)))
        beam("metal", Vector((cx, T + 8.8, cz)) + o * 2.45, Vector((cx, T + 9.65, cz)) + o * 2.55, 0.24, 0.18, (0.66, 0.46, 0.36))
    lathe("copper", (cx, T, cz), [(2.4, 9.55), (3.15, 9.62), (3.2, 9.76), (2.9, 9.95)], 28, (0.8, 0.7, 0.66))
    dome = [(2.85 * math.cos(t), 9.9 + 2.1 * math.sin(t)) for t in np.linspace(0, math.pi / 2 * 0.94, 7)]
    lathe("copper", (cx, T, cz), dome, 28, (1, 1, 1), True)
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        for (r0, y0), (r1, y1) in zip(dome, dome[1:]):
            q = lambda r, y: (cx + (r + 0.02) * math.cos(a), T + y + 0.02, cz + (r + 0.02) * math.sin(a))
            beam("copper", q(r0, y0), q(r1, y1), 0.17, 0.10, (0.74, 0.62, 0.58), 0.02)
    beam("metal", (cx, T + 11.9, cz), (cx, T + 14.2, cz), 0.07, tint=IRON)
    beam("metal", (cx + 0.45, T + 11.8, cz), (cx + 0.45, T + 13.1, cz), 0.05, tint=IRON)
    front = z1 - 0.2
    for x in (1.75, 3.3, 4.85):
        arched_opening((x, T + 5.9, front), 0, 0.62, 1.35, "window", 0.2)
    arched_opening((2.0, T, z1 - 0.02), 0, 1.35, 2.6, "door", 0.28, 0.2)
    for z in (-16.2, -18.6):
        arched_opening((x1 - 0.2, T + 5.9, z), 90, 0.62, 1.35, "window", 0.2)
    arched_opening((x1 - 0.1, T + 2.4, -17.4), 90, 0.8, 1.5, "window", 0.22)


def gate_arch(T, z0=-18.4, z1=-16.5, xl=-12.4, xr=0.7, cx=-4.4, r=2.7, spring=2.7, top=7.0):
    """Wall with a wide arched passage between tower and gatehouse."""
    gridbox("plaster", (xl, T - 0.2, z0), (cx - r, T + top, z1), 0.9, PLASTER, 0, True)
    gridbox("plaster", (cx + r, T - 0.2, z0), (xr, T + top, z1), 0.9, PLASTER, 0, True)
    N, K = 16, 5
    vs, fs = [], []
    for z in (z0, z1):
        for i in range(N + 1):
            t = math.pi - math.pi * i / N
            x, y = cx + (r + 0.06) * math.cos(t), T + spring + (r + 0.06) * math.sin(t)  # behind the arch stones, or it shows through as stripes
            vs += [(x, y + (T + top - y) * k / K, z) for k in range(K + 1)]
    q = lambda s, i, k: s * (N + 1) * (K + 1) + i * (K + 1) + k
    for i in range(N):
        for k in range(K):
            fs += [(q(0, i, k), q(0, i, k + 1), q(0, i + 1, k + 1), q(0, i + 1, k)), (q(1, i, k), q(1, i + 1, k), q(1, i + 1, k + 1), q(1, i, k + 1))]
        fs += [(q(0, i, 0), q(0, i + 1, 0), q(1, i + 1, 0), q(1, i, 0)), (q(0, i, K), q(1, i, K), q(1, i + 1, K), q(0, i + 1, K))]
    for k in range(K):
        fs += [(q(0, 0, k), q(1, 0, k), q(1, 0, k + 1), q(0, 0, k + 1)), (q(0, N, k), q(0, N, k + 1), q(1, N, k + 1), q(1, N, k))]
    bk("plaster").add(vs, fs, PLASTER)
    for i in range(N):
        t0, t1 = math.pi - math.pi * i / N, math.pi - math.pi * (i + 1) / N
        a, b = (cx + r * math.cos(t0), T + spring + r * math.sin(t0)), (cx + r * math.cos(t1), T + spring + r * math.sin(t1))
        v = [(a[0], a[1], z0), (b[0], b[1], z0), (b[0], T + top, z0), (a[0], T + top, z0),
             (a[0], a[1], z1), (b[0], b[1], z1), (b[0], T + top, z1), (a[0], T + top, z1)]
        f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (3, 7, 6, 2), (0, 4, 7, 3), (1, 2, 6, 5)]
        COL.add(v, f, (1, 1, 1))
    for i in range(15):
        t = math.pi * (i + 0.5) / 15
        rad, tan = (math.cos(t), math.sin(t), 0), (-math.sin(t), math.cos(t), 0)
        block("stone", (cx + (r + 0.28) * rad[0], T + spring + (r + 0.28) * rad[1], (z0 + z1) / 2), (0.72 if i == 7 else 0.6, math.pi * (r + 0.28) / 15 - 0.02, z1 - z0 + 0.28),
              [rad, tan, (0, 0, 1)], 0.05, jit((0.86, 0.68, 0.52), 0.09), 0.01)
    for sx in (-1, 1):
        for i in range(4):
            block("stone", (cx + sx * (r + 0.26), T + 0.34 + i * 0.68, (z0 + z1) / 2), (0.66 + 0.2 * (i % 2), 0.66, z1 - z0 + 0.28), None, 0.05, jit((0.84, 0.66, 0.50), 0.08), 0.012)
    coping((xr, (z0 + z1) / 2), (xl, (z0 + z1) / 2), T + top, 2.3, 0.3)
    lantern((cx, T + spring + r - 0.05, z1 - 0.7), 1.5, True)


def bay(x, y, z):
    """Parking plate for speeders: riveted steel with a painted edge, open towards the road (-x)."""
    block("metal", (x, y + 0.02, z), (5.4, 0.08, 5.2), None, 0.03, (0.62, 0.56, 0.52), 0, True)
    for px, pz, w, d in ((x, z - 2.3, 5.0, 0.22), (x, z + 2.3, 5.0, 0.22), (x + 2.4, z, 0.22, 4.4)):
        block("metal", (px, y + 0.055, pz), (w, 0.03, d), None, 0, (0.98, 0.66, 0.28))
    for k in range(3):  # arrow heads
        for s in (-1, 1):
            beam("metal", (x + 1.4 - k * 1.3, y + 0.06, z), (x + 0.6 - k * 1.3, y + 0.06, z + s * 1.0), 0.18, 0.03, (0.98, 0.66, 0.28), 0)


def pad():
    cx, cz, R = 31.5, 1.5, 13.5

    def beam(mat, a, b, w=0.2, *q, **k):  # every girder and crane arm one could touch is solid
        k.setdefault("col", w >= 0.14)
        kit_beam(mat, a, b, w, *q, **k)

    # Deck: octagon with a raised worn rim, plus the grating ring and lights.
    def ring(r, y, k=8, ph=0.5):
        return [(cx + r * math.cos(math.tau * (i + ph) / k), y, cz + r * math.sin(math.tau * (i + ph) / k)) for i in range(k)]

    floor("metal", [(p[0], p[2]) for p in ring(R, 0)], 0.0, 1.6, (0.92, 0.88, 0.84), 1.0)
    lathe("metal", (cx, 0, cz), [(R - 0.1, -0.95), (R - 0.1, -0.05)], 8, (0.52, 0.44, 0.40))
    lathe("metal", (cx, 0, cz), [(7.0, 0.0), (7.0, 0.035), (6.6, 0.035)], 40, (0.95, 0.62, 0.30))
    lathe("metal", (cx, 0, cz), [(6.4, 0.0), (6.4, 0.04)], 40, (0.86, 0.83, 0.80))
    lathe("metal", (cx, 0, cz), [(1.4, 0.0), (1.4, 0.05), (1.2, 0.07)], 24, (0.6, 0.55, 0.52))
    pts, inner = ring(R + 0.15, 0), ring(R - 1.0, 0)
    for i in range(8):
        a, b = Vector(pts[i]), Vector(pts[(i + 1) % 8])
        west = (a.x + b.x) / 2 < cx - R * 0.8
        beam("metal", a - Vector((0, 0.55, 0)), b - Vector((0, 0.55, 0)), 0.55, 1.05, (0.60, 0.50, 0.44), 0.06)
        beam("metal", a - Vector((0, 1.35, 0)), b - Vector((0, 1.35, 0)), 0.30, 0.30, (0.44, 0.36, 0.33), 0.03)
        for k in range(5):  # plated rim
            p, q = a.lerp(b, k / 5 + 0.01), a.lerp(b, (k + 1) / 5 - 0.01)
            if not (west and k in (1, 2, 3)):
                beam("metal", p + Vector((0, 0.10, 0)), q + Vector((0, 0.10, 0)), 0.75, 0.22, jit((0.78, 0.72, 0.68), 0.09), 0.05)
            beam("metal", p.lerp(q, 0.5) - Vector((0, 0.1, 0)) + (p.lerp(q, 0.5) - Vector((cx, 0, cz))).normalized() * 0.32,
                 p.lerp(q, 0.5) - Vector((0, 1.4, 0)) + (p.lerp(q, 0.5) - Vector((cx, 0, cz))).normalized() * 0.12, 0.16, tint=(0.42, 0.34, 0.32))
        lathe("glow", a + (Vector((cx, 0, cz)) - a).normalized() * 0.35 + Vector((0, 0.2, 0)), [(0.13, 0), (0.13, 0.09), (0.06, 0.13)], 8)
        # Radial girders under the deck.
        c0 = Vector((cx, -1.0, cz))
        beam("metal", c0, Vector((pts[i][0], -1.0, pts[i][2])), 0.34, 0.75, (0.48, 0.40, 0.36), 0.03)
        beam("metal", c0 - Vector((0, 2.3, 0)), Vector((pts[i][0], -1.3, pts[i][2])).lerp(c0, 0.12), 0.24, tint=(0.44, 0.36, 0.33))
    lathe("metal", (cx, 0, cz), [(1.0, -4.0), (1.7, -3.4), (1.9, -1.0)], 12, (0.5, 0.42, 0.38), True)
    for a, b in zip(ring(R * 0.62, -1.05), ring(R * 0.62, -1.05)[1:] + ring(R * 0.62, -1.05)[:1]):
        beam("metal", a, b, 0.26, 0.5, (0.46, 0.38, 0.35))

    # Two trusses carry the deck back to anchors in the cliff.
    for z in (cz - 5.6, cz + 5.6):
        root_hi, root_lo = Vector((10.5, -3.2, z)), Vector((10.8, -15.0, z))
        tip = Vector((cx + 5.0, -1.5, z))
        beam("metal", root_lo, tip, 0.62, 0.72, (0.50, 0.41, 0.37), 0.05)
        beam("metal", root_hi, Vector((cx - 4, -1.7, z)), 0.46, 0.5, (0.50, 0.41, 0.37), 0.04)
        for k in range(1, 6):
            t = k / 6.5
            lo = root_lo.lerp(tip, t)
            up = Vector((lo.x, -1.5, z))
            beam("metal", lo, up, 0.24, tint=(0.44, 0.36, 0.33))
            beam("metal", lo, Vector((root_lo.lerp(tip, (k + 1) / 6.5).x, -1.5, z)), 0.18, tint=(0.44, 0.36, 0.33))
        for r, s in ((root_lo, 2.6), (root_hi, 1.7)):
            block("stone", r - Vector((0.6, 0, 0)), (s, s, s), yaw_axes(4), 0.18, (0.66, 0.54, 0.46), 0.05)
        beam("metal", (root_lo.x + 5, -11.0, cz - 5.6), (root_lo.x + 5, -11.0, cz + 5.6), 0.22, tint=(0.44, 0.36, 0.33))
    beam("metal", (15.8, -11.0, cz - 5.6), (20.6, -7.6, cz + 5.6), 0.16, tint=(0.44, 0.36, 0.33))
    beam("metal", (15.8, -11.0, cz + 5.6), (20.6, -7.6, cz - 5.6), 0.16, tint=(0.44, 0.36, 0.33))

    # Bridge from the plaza.
    x0, x1 = 10.9, 19.1
    n = 20
    for i in range(n):
        x = x0 + (x1 - x0) * (i + 0.5) / n
        block("wood" if i % 6 else "metal", (x, 0.0 + rng.uniform(-0.008, 0.008), cz), (4.0, 0.12, (x1 - x0) / n - 0.03), yaw_axes(90), 0.02, jit((0.86, 0.72, 0.60) if i % 6 else (0.7, 0.62, 0.58), 0.1))
    block(None, ((x0 + x1) / 2, -0.20, cz), (x1 - x0 + 0.6, 0.5, 4.0), col=True)
    for s in (-1, 1):
        z = cz + s * 2.0
        beam("metal", (x0 - 0.6, -0.36, z), (x1 + 0.4, -0.36, z), 0.26, 0.6, (0.52, 0.43, 0.39), 0.04)
        beam("metal", (x0 - 0.2, -4.4, z), (x0 + 4.6, -0.6, z), 0.24, tint=(0.46, 0.38, 0.35))
        for k in range(5):
            x = x0 + 0.1 + (x1 - x0 - 0.4) * k / 4
            beam("metal", (x, -0.3, z), (x, 1.12, z), 0.11, tint=IRON)
        for h in (1.08, 0.6):
            beam("metal", (x0, h, z), (x1 - 0.2, h, z), 0.08, tint=(0.62, 0.5, 0.44))
        block(None, ((x0 + x1) / 2, 0.55, z), (x1 - x0, 1.2, 0.14), col=True)

    # Guard rail on the deck, open to the west for the bridge.
    pr = ring(R - 0.35, 0)
    for i in range(8):
        a, b = Vector(pr[i]), Vector(pr[(i + 1) % 8])
        if (a.x + b.x) / 2 < cx - R * 0.8 or (a.x + b.x) / 2 > cx + R * 0.8:
            continue
        if (a.z + b.z) / 2 < cz - R * 0.6 or (a.z + b.z) / 2 > cz + R * 0.6:
            for k in range(4):
                p = a.lerp(b, k / 3)
                beam("metal", p, p + Vector((0, 1.0, 0)), 0.09, tint=IRON)
            beam("metal", a + Vector((0, 0.98, 0)), b + Vector((0, 0.98, 0)), 0.07, tint=(0.62, 0.5, 0.44))
            kit_beam(None, a + Vector((0, 0.5, 0)), b + Vector((0, 0.5, 0)), 0.1, 1.0, col=True)

    # Crane on its own outrigger behind the bridge.
    bx, bz, h = 17.6, -7.2, 8.6
    block("metal", (bx, -0.35, bz), (4.4, 0.7, 4.0), None, 0.08, (0.62, 0.54, 0.49), col=True)
    beam("metal", (bx, -0.6, bz), (10.6, -7.2, bz), 0.4, tint=(0.48, 0.40, 0.36))
    beam("metal", (bx - 2, -0.5, bz), (9.6, -0.6, bz), 0.4, tint=(0.48, 0.40, 0.36))
    s = 0.72
    legs = [(-s, -s), (s, -s), (s, s), (-s, s)]
    yel = (0.80, 0.56, 0.34)
    for lx, lz in legs:
        beam("metal", (bx + lx, 0, bz + lz), (bx + lx * 0.8, h, bz + lz * 0.8), 0.17, tint=yel)
    seg = 6
    for k in range(seg):
        y0, y1 = h * k / seg, h * (k + 1) / seg
        f0, f1 = 1 - 0.2 * k / seg, 1 - 0.2 * (k + 1) / seg
        for i in range(4):
            a, b = legs[i], legs[(i + 1) % 4]
            beam("metal", (bx + a[0] * f0, y0, bz + a[1] * f0), (bx + b[0] * f1, y1, bz + b[1] * f1), 0.09, tint=jit(yel))
            beam("metal", (bx + a[0] * f1, y1, bz + a[1] * f1), (bx + b[0] * f1, y1, bz + b[1] * f1), 0.09, tint=jit(yel))
    block("metal", (bx, h + 0.35, bz), (2.0, 0.8, 1.8), None, 0.08, (0.55, 0.45, 0.40), col=True)
    block("metal", (bx - 1.9, h + 0.55, bz), (1.4, 1.0, 1.2), None, 0.08, (0.48, 0.42, 0.40), col=True)
    tip = Vector((bx + 6.4, h + 4.2, bz + 2.4))
    base = Vector((bx + 0.6, h + 0.6, bz))
    for o in (Vector((0, 0, 0.32)), Vector((0, 0, -0.32)), Vector((0, 0.6, 0))):
        beam("metal", base + o, tip + o * 0.35, 0.15, tint=yel)
    for k in range(8):
        a, b = base.lerp(tip, k / 8), base.lerp(tip, (k + 1) / 8)
        q = 1 - 0.65 * k / 8
        beam("metal", a + Vector((0, 0, 0.32 * q)), b + Vector((0, 0.6 * q, 0)), 0.07, tint=yel)
        beam("metal", a + Vector((0, 0, -0.32 * q)), b + Vector((0, 0.6 * q, 0)), 0.07, tint=yel)
    beam("metal", Vector((bx - 0.4, h + 0.7, bz)), Vector((bx - 0.2, h + 3.4, bz)), 0.14, tint=yel)
    beam("metal", Vector((bx - 0.2, h + 3.4, bz)), tip, 0.045, tint=IRON, bevel=0)
    beam("metal", Vector((bx - 0.2, h + 3.4, bz)), Vector((bx - 2.4, h + 1.0, bz)), 0.045, tint=IRON, bevel=0)
    beam("metal", tip, tip - Vector((0, 3.6, 0)), 0.045, tint=IRON, bevel=0)
    block("metal", tip - Vector((0, 3.8, 0)), (0.42, 0.5, 0.3), None, 0.06, yel)
    lathe("metal", tip - Vector((0, 4.45, 0)), [(0.05, 0), (0.17, 0.12), (0.17, 0.25), (0.05, 0.4)], 8, IRON)
    block(None, (bx, h / 2, bz), (1.5, h, 1.5), col=True)
    crate(bx + 1.5, 0, bz + 1.4, 0.8, 20, "metal")
