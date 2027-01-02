# Sylvan Spire: temple city behind a ring wall, with sacred pool, market, houses under four giant trees and a landing
# platform over the gorge (reference picture 1). Centre is the world's centre, plaza height 0.
from places_kit import *

CX, CZ, RX, RZ = vland.CITY
GATE = 119.4  # angle of the gate on the ellipse, south-west
BRIDGE = 31.0


def on_ring(deg, k=1.0):
    a = math.radians(deg)
    return CX + math.cos(a) * RX * k, CZ + math.sin(a) * RZ * k


def ring_wall():
    gate, bridge = on_ring(GATE), on_ring(BRIDGE)
    towers = [BRIDGE - 13, BRIDGE + 13, 62, 88, GATE + 24, 176, 208, 262, 318, 352]
    marks = sorted([(t % 360, 3.0) for t in towers] + [(GATE, 6.2), (BRIDGE, 3.4)])
    n = 96
    for i in range(n):
        a0, a1 = 360 * i / n, 360 * (i + 1) / n
        mid = (a0 + a1) / 2
        p = on_ring(mid)
        if math.dist(p, gate) < 7.0 or math.dist(p, bridge) < 4.0:
            continue
        a, b = on_ring(a0 - 0.15), on_ring(a1 + 0.15)
        low = min(gy(*on_ring(mid, k)) for k in (0.97, 1.0, 1.06))
        north = -math.sin(math.radians(mid))
        top = 5.4 + 0.7 * max(0, north) * 2
        wall(a, b, low - 1.2, top, 1.7, 1.25)
        if i % 5 == 0:  # panels with signs, on the outside
            o = on_ring(mid, 1.022)
            yaw = 90 - math.degrees(math.atan2(math.sin(math.radians(mid)) / RZ, math.cos(math.radians(mid)) / RX))
            rune(o[0], 3.2, o[1], yaw, 0.85, i)
        if rng.random() < 0.45:
            k = 1.028 if rng.random() < 0.6 else 0.972
            q = on_ring(mid, k)
            yaw = 90 - math.degrees(math.atan2(math.sin(math.radians(mid)) / RZ, math.cos(math.radians(mid)) / RX)) + (180 if k < 1 else 0)
            creeper(q[0], top + 0.3, q[1], yaw, rng.uniform(2.6, 4.0), rng.uniform(2.5, 4.6))
    for t, _ in marks:
        if any(abs(t - q) < 0.01 for q in (GATE, BRIDGE)):
            continue
        x, z = on_ring(t)
        round_tower(x, z, 3.0, min(gy(x + a, z + b) for a in (-3, 3) for b in (-3, 3)) - 1.5, 8.2 + rng.uniform(-.3, .5))
        ax = yaw_axes(90 - t)
        for h in (3.4, 6.2):
            block("dark", (x + math.cos(math.radians(t)) * 2.98, h, z + math.sin(math.radians(t)) * 2.98), (0.45, 1.5, 0.3), ax, 0)
    # Gate house
    x, z = gate
    yaw = 90 - GATE - 4
    with at((x, 0, z), yaw):
        for s in (-1, 1):
            gridbox("flag", (s * 5.0 - 1.9, -3, -2.1), (s * 5.0 + 1.9, 8.2, 2.1), 2.0, GREY, -0.12, True)
            for k in range(8):
                for q in (-1, 1):
                    block("stone", (s * 5.0 + q * 1.8, -0.2 + k * 1.05, 2.0), (0.9 if k % 2 else 0.6, 0.98, 0.7), None, 0.08, moss_jit(PALE_G), 0.02)
            block("stone", (s * 5.0, 8.5, 0), (4.6, 0.7, 5.0), None, 0.12, moss_jit(PALE_G, share=0.5), 0.03)
            block("stone", (s * 5.0, 9.1, 0), (3.6, 0.6, 4.0), None, 0.10, moss_jit(GREY), 0.03)
            rune(s * 5.0, 4.6, 2.24, 0, 1.0, 0)
            for q in (2.55,):  # torches
                beam("metal", (s * 5.0, 2.4, 2.2), (s * 5.0, 2.9, q + 0.2), 0.12, tint=kit.IRON, bevel=0)
                lathe("glow", (s * 5.0, 2.95, q + 0.2), [(0.16, 0), (0.22, 0.2), (0.04, 0.75)], 7)
                LANTERNS.append(Vector((s * 5.0, 3.4, q + 0.6)))
        block("stone", (0, 7.4, 0), (6.6, 1.9, 3.4), None, 0.12, GREY, 0.03, True)
        block("stone", (0, 8.6, 0), (7.4, 0.6, 4.2), None, 0.12, moss_jit(PALE_G, share=0.4), 0.03)
        for k in range(9):  # arch
            t = math.pi * (k + 0.5) / 9
            block("stone", (math.cos(t) * 3.1, 3.4 + math.sin(t) * 3.1, 0), (0.85, 1.15, 3.7), [(math.cos(t), math.sin(t), 0), (-math.sin(t), math.cos(t), 0), (0, 0, 1)], 0.08, moss_jit(PALE_G), 0.02)
        block("stone", (0, 7.7, 1.95), (2.6, 2.6, 0.5), None, 0.12, jit(PALE_G), 0.02)
        rune(0, 7.7, 2.24, 0, 0.9, 1)
        for s in (-1, 1):  # open wings of the gate
            ax = yaw_axes(s * 78)
            c = np.array([s * 2.75, 0, -1.6])
            for k in range(5):
                block("wood", c + np.array([-s * (0.28 + k * 0.52), 2.6, 0]) @ ax, (0.50, 5.2 - k * 0.0, 0.18), ax, 0.02, jit(OAK_D, 0.12))
            for yy in (0.9, 2.6, 4.3):
                block("metal", c + np.array([-s * 1.3, yy, 0.02]) @ ax, (2.6, 0.2, 0.26), ax, 0.02, kit.IRON)
            block(None, c + np.array([-s * 1.3, 2.6, 0]) @ ax, (2.6, 5.2, 0.2), ax, col=True)
        floor("flag", [(-3.1, -4), (3.1, -4), (3.1, 6.5), (-3.1, 6.5)], 0.02, 2.0, GREY, 0.8, 0.6)
        steps((0, 9.2), (0, 6.4), min(gy(x, z + 10), -0.1) + 0.0, 0.02, 6.0, False)


def creeper(x, y, z, yaw, w, h, tile="vine", out=0.10):
    """Hanging leaves on a wall; y is the upper edge."""
    ax = yaw_axes(yaw)
    c = np.array([x, y, z], float)
    u0, v0 = (0.5, 0.5) if tile == "vine" else (0.75, 0.5)
    vs = [c + np.array([sx * w / 2, sy, o]) @ ax for sx, sy, o in ((-1, -h, out * 0.5), (1, -h, out * 0.5), (1, 0, out * 2), (-1, 0, out * 2))]
    e = 0.004
    bk("leaf").add(vs, [(0, 1, 2, 3)], jit((0.86, 0.95, 0.82), 0.08), [(u0 + e, 1 - v0 - 0.25 + e), (u0 + 0.25 - e, 1 - v0 - 0.25 + e), (u0 + 0.25 - e, 1 - v0 - e), (u0 + e, 1 - v0 - e)])


def tier(w, d, y, h, bays, wx, arch_h, front_door=False, z0=0.0, inner=None, above=None, gate=False):
    """One storey of the spire: walls, buttresses with pinnacles, pointed windows, cornice. It is hollow: inner is half the
    size of its room, above that of the room on top; gate opens the middle bay of the front."""
    import places_rooms  # builds on places_ruins, which needs this file
    hw, hd = w / 2, d / 2
    arch = (wx * 1.35, arch_h * 1.2, y + 0.6 if front_door else y + h * 0.14) if gate else None
    with stations.apart(700, 25):  # 25: what the one block of the old foot drew
        places_rooms.shell(w, d, y, h, inner, above, arch)
    for lv, over, hh, t in ((h * 0.62, 0.5, 0.35, GREY), (h - 0.55, 0.9, 0.5, PALE_G), (h - 0.05, 1.5, 0.45, GREY)):
        for (L, side) in ((w, 0), (d, 1)):
            n = max(3, round(L / 2.0))
            for s in (-1, 1):
                for i in range(n):
                    q = -L / 2 + (i + 0.5) * L / n
                    p = (q, y + lv, z0 + s * (hd + over * 0.10)) if side == 0 else (s * (hw + over * 0.10), y + lv, z0 + q)
                    block("stone", p, (L / n - 0.05, hh, over) if side == 0 else (over, hh, L / n - 0.05), None, 0.05, moss_jit(t, 0.07, 0.25), 0.01)
    for sx in (-1, 1):
        for sz in (-1, 1):  # corner buttresses
            for k in range(round(h / 1.1)):
                kk = k / round(h / 1.1)
                s = 1.7 - 0.5 * kk
                block("stone", (sx * hw, y + (k + 0.5) * h / round(h / 1.1), z0 + sz * hd), (s, h / round(h / 1.1) - 0.05, s), None, 0.12, moss_jit(GREY, 0.08, 0.12), 0.02)
            lathe("stone", (sx * hw, y + h, z0 + sz * hd), [(0.95, 0), (0.95, 0.5), (0.62, 0.6), (0.62, 1.4), (0.8, 1.5), (0.8, 1.75), (0.05, 3.6)], 8, moss_jit(PALE_G, 0.06, 0.1))
    for (L, side, m) in ((w, 0, bays[0]), (d, 1, bays[1])):
        for s in (-1, 1):
            yaw = (0 if s > 0 else 180) if side == 0 else 90 * s
            for i in range(m):
                q = (i - (m - 1) / 2) * L / m
                out = (hd if side == 0 else hw) + 0.02
                p = (q, z0 + s * out) if side == 0 else (s * out, z0 + q)
                big = i == (m - 1) / 2
                ww, hh = (wx * 1.35, arch_h * 1.2) if big else (wx, arch_h)
                yy = y + 0.6 if (big and front_door) else y + h * 0.14 + (0 if big else 0.5)
                pointed(p[0], yy, p[1], yaw, ww, hh)
                if big and gate and side == 0 and s > 0:
                    places_rooms.take_back("dark")
                if big:  # stepped gable over the middle bay
                    ax = yaw_axes(yaw)
                    for g in (-1, 1):
                        a, b = np.array([g * (ww / 2 + 1.0), hh * 0.80, 0.35]) @ ax, np.array([0, hh + 1.9, 0.35]) @ ax
                        beam("stone", np.array([p[0], yy, p[1]]) + a, np.array([p[0], yy, p[1]]) + b, 0.7, 0.5, moss_jit(PALE_G, 0.05, 0.25), 0.08)
                    block("stone", np.array([p[0], yy + hh + 2.0, p[1]]) + np.array([0, 0, 0.35]) @ ax, (0.9, 1.1, 0.8), ax, 0.12, PALE_G)
            for i in range(m + 1):  # pilasters between the bays
                q = -L / 2 + i * L / m
                if 0 < i < m:
                    out = (hd if side == 0 else hw) + 0.16
                    p = (q, z0 + s * out) if side == 0 else (s * out, z0 + q)
                    block("stone", (p[0], y + h * 0.45, p[1]), (0.75, h * 0.9, 0.55) if side == 0 else (0.55, h * 0.9, 0.75), None, 0.07, jit(GREY, 0.06), 0.01)
            for i in range(2 if L > 9 else 1):
                q = rng.uniform(-0.42, 0.42) * L
                out = (hd if side == 0 else hw) + 0.35
                p = (q, z0 + s * out) if side == 0 else (s * out, z0 + q)
                creeper(p[0], y + h * rng.uniform(0.75, 1.0), p[1], yaw, rng.uniform(2.2, 3.4), rng.uniform(3, h * 0.7), rng.choice(("vine", "moss")), 0.3)


def temple():
    top = vland.TOP
    T = [(-20.5, -49.5), (22.5, -49.5), (22.5, -15), (-20.5, -15)]
    for a, b in zip(T, T[1:] + T[:1]):  # terrace walls; stairs lean against them
        low = min(gy(*a), gy(*b), 0) - 0.8 if a[1] > -20 and b[1] > -20 else -0.8
        wall(b, a, low, top - 0.18, 1.3, 1.2)
        n = max(3, round(math.dist(a, b) / 5.5))
        for i in range(n + 1):
            p = (a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n)
            block("stone", (p[0], top * 0.42, p[1]), (1.9, top + 1.6, 1.9), None, 0.14, moss_jit(GREY_D, 0.06, 0.1), 0.03)
        for i in range(n):
            if rng.random() < 0.6:
                t = (i + 0.5) / n
                yaw = 90 - math.degrees(math.atan2(b[0] - a[0], -(b[1] - a[1]))) if False else {0: 180, 1: 90, 2: 0, 3: -90}[T.index(a)]
                creeper(a[0] + (b[0] - a[0]) * t, top + 0.1, a[1] + (b[1] - a[1]) * t, yaw, 3.4, 3.6, "vine", 0.75)
    floor("flag", T, top, 3.0, (0.92, 0.95, 0.88), 0.6)
    # Balustrade of the terrace, open at the stairs
    for a, b in (((-20.5, -15), (-19.5, -15)), ((-13.5, -15), (-6.6, -15)), ((8.6, -15), (15, -15)), ((21, -15), (22.5, -15)), ((22.5, -15), (22.5, -31)), ((22.5, -37), (22.5, -49.5)), ((22.5, -49.5), (-20.5, -49.5)), ((-20.5, -49.5), (-20.5, -37)), ((-20.5, -31), (-20.5, -15))):
        balustrade(a, b, top)
    # Grand stair into the pool, side stairs to the plaza and to the gardens
    steps((1, -2.2), (1, -15), -1.6, top, 11.0)
    for x in (-16.5, 18.0):
        steps((x, -5.0), (x, -15), 0, top, 5.0)
    for s, x in ((-1, -20.5), (1, 22.5)):
        steps((x + s * 6.0, -34), (x, -34), gy(x + s * 6, -34), top, 5.0)
    for x, z, y0 in ((-6.2, -8.8, 1.2), (8.2, -8.8, 1.2), (-6.2, -3.2, -0.4), (8.2, -3.2, -0.4), (-6.2, -15.4, top), (8.2, -15.4, top)):
        lamp_shrine(x, y0, z)
    # Spire
    with at((1, 0, -36), 0):
        tier(23, 18, top, 11.5, (5, 3), 1.9, 4.6, True, inner=(10.2, 7.7), above=(6.8, 5.05), gate=True)
        tier(16, 12.5, top + 11.5, 10.0, (3, 1), 2.0, 4.8, inner=(6.8, 5.05), above=(4.1, 3.1))
        tier(10.5, 8.5, top + 21.5, 9.5, (1, 1), 2.4, 5.2, inner=(4.1, 3.1), gate=True)
        y, w, d = top + 31.0, 9.4, 7.6
        for k in range(11):  # stepped top
            h = 1.55 if k < 9 else 2.1
            gridbox("stone", (-w / 2, y, -d / 2), (w / 2, y + h - 0.25, d / 2), 1.6, jit(GREY, 0.06), 0.12)
            block("stone", (0, y + h - 0.16, 0), (w + 0.35, 0.32, d + 0.35), None, 0.08, moss_jit(PALE_G, 0.05, 0.3), 0.01)
            if k < 7:
                for s in (-1, 1):
                    m = max(1, int(w / 1.9))
                    for i in range(m):
                        block("dark", ((i - (m - 1) / 2) * w / m, y + h * 0.42, s * (d / 2 + 0.02)), (0.55, 0.75, 0.1), None, 0)
                    m = max(1, int(d / 1.9))
                    for i in range(m):
                        block("dark", (s * (w / 2 + 0.02), y + h * 0.42, (i - (m - 1) / 2) * d / m), (0.1, 0.75, 0.55), None, 0)
            y += h
            w *= 0.855
            d *= 0.862
        lathe("stone", (0, y - 0.1, 0), [(0.9, 0), (0.6, 0.6), (0.25, 1.6), (0.03, 3.2)], 8, PALE_G)
    for x in (-15, 17):  # incense stands and planters on the terrace
        for z in (-20, -45):
            lathe("stone", (x, top, z), [(0.9, 0), (0.7, 0.3), (0.45, 0.6), (0.5, 1.0), (1.1, 1.5), (1.15, 1.7), (0.9, 1.65)], 12, moss_jit(PALE_G), True)
            plant("shrub", x, z, 0.75, y=top + 1.3)
    import places_rooms
    with stations.apart(701), at((1, top, -36), 0):
        places_rooms.temple()


def balustrade(a, b, y):
    """Low stone rail on small pillars."""
    L = math.dist(a, b)
    d, out = seg_axes(a, b)
    n = max(1, round(L / 1.0))
    ax = [d, (0, 1, 0), out]
    for i in range(n):
        p = Vector((a[0], y, a[1])) + d * (L * (i + 0.5) / n)
        lathe("stone", p, [(0.2, 0), (0.12, 0.15), (0.20, 0.42), (0.12, 0.68), (0.2, 0.82)], 6, jit(PALE_G, 0.08))
    m = Vector((a[0], y, a[1])) + d * L / 2
    block("stone", m + UP * 0.92, (L, 0.22, 0.52), ax, 0.05, moss_jit(PALE_G, share=0.35))
    block("stone", m + UP * 0.05, (L, 0.16, 0.5), ax, 0.03, GREY)
    block(None, m + UP * 0.5, (L, 1.05, 0.45), ax, col=True)
    for p in (a, b):
        block("stone", (p[0], y + 0.62, p[1]), (0.75, 1.35, 0.75), ax, 0.09, moss_jit(PALE_G, share=0.2), 0.02, True)


def lamp_shrine(x, y, z, s=1.0):
    """Stone lantern with a teal light inside."""
    lathe("stone", (x, y - 0.6, z), [(1.05 * s, 0), (1.05 * s, 0.9 * s), (0.8 * s, 1.05 * s), (0.62 * s, 1.2 * s), (0.62 * s, 1.7 * s), (0.85 * s, 1.85 * s), (0.85 * s, 2.0 * s)], 4, moss_jit(GREY, 0.05, 0.1), True)
    lathe("teal", (x, y - 0.6 + 2.0 * s, z), [(0.46 * s, 0), (0.46 * s, 1.0 * s)], 4)
    for i in range(4):
        a = math.tau * i / 4
        beam("stone", (x + math.cos(a) * 0.62 * s, y - 0.6 + 2.0 * s, z + math.sin(a) * 0.62 * s), (x + math.cos(a) * 0.62 * s, y - 0.6 + 3.05 * s, z + math.sin(a) * 0.62 * s), 0.2 * s, tint=PALE_G, bevel=0.03)
    lathe("stone", (x, y - 0.6 + 3.0 * s, z), [(1.0 * s, 0), (1.0 * s, 0.18 * s), (0.1 * s, 1.1 * s)], 4, moss_jit(PALE_G, 0.05, 0.3))


def plaza():
    """Flagstones round the pool; a planted strip stays along the wall."""
    def edge(deg):
        return on_ring(deg, 0.86)
    south = [edge(a) for a in range(6, 175, 8)]
    # split at the pool so the floor leaves it open
    P = (-16.2, 16.2, -5.2, 9.6)
    west = [p for p in south if p[0] <= P[0]]
    east = [p for p in south if p[0] >= P[1]]
    mid = [p for p in south if P[0] < p[0] < P[1]]
    tint = (0.98, 0.98, 0.86)
    zc = lambda q: min(p[1] for p in q)  # noqa: E731
    floor("flag", [(P[1], -14.4)] + [(e[0], max(e[1], -14.4)) for e in east] + [(P[1], mid[0][1])], 0.0, 3.0, tint, 0.8, 0.6)
    floor("flag", [(P[0], mid[-1][1])] + [(e[0], max(e[1], -14.4)) for e in west] + [(P[0], -14.4)], 0.0, 3.0, tint, 0.8, 0.6)
    floor("flag", [(P[1], P[3]), (P[1], mid[0][1])] + mid + [(P[0], mid[-1][1]), (P[0], P[3])], 0.0, 3.0, tint, 0.8, 0.6)
    for a, b in ((-16.2, -5.6), (7.6, 16.2)):
        floor("flag", [(a, -14.4), (b, -14.4), (b, P[2]), (a, P[2])], 0.0, 3.0, tint, 0.8, 0.4)
    # Pool: stepped rim, water, a spout
    R = [(-15, -3.6), (-11, -4.6), (-6.2, -4.6), (8.2, -4.6), (12, -4.6), (15.6, -3.0), (15.6, 4), (12.5, 8.6), (4, 9.2), (-5, 9.0), (-12.5, 8.4), (-15.4, 4.6)]
    for a, b in zip(R, R[1:] + R[:1]):
        if a == (-6.2, -4.6):
            continue
        d, out = seg_axes(a, b)
        L = math.dist(a, b)
        n = max(1, round(L / 1.5))
        for i in range(n):
            p = Vector((a[0], -0.75, a[1])) + d * (L * (i + 0.5) / n)
            block("stone", p, (L / n - 0.04, 2.1, 1.3), [d, (0, 1, 0), out], 0.10, moss_jit(PALE_G, 0.07, 0.22), 0.02)
            block("stone", p - UP * 1.0, (L / n - 0.04, 1.6, 1.9), [d, (0, 1, 0), out], 0.10, moss_jit(GREY_D, 0.07, 0.3), 0.02)
        block(None, Vector((a[0], -0.75, a[1])) + d * L / 2, (L, 2.1, 1.3), [d, (0, 1, 0), out], col=True)
    # fill between the round rim and the square opening
    for poly in ([(-16.2, 4.6), (-15.4, 4.6), (-12.5, 8.4), (-12.5, 9.6), (-16.2, 9.6)], [(15.6, 4), (16.2, 4), (16.2, 9.6), (12.5, 9.6), (12.5, 8.6)]):
        floor("flag", poly, 0.0, 2.0, tint, 0.8)
    for x, z in ((-15.6, 6.8), (15.2, 6.6), (4, 9.6), (-13.6, -4.6)):
        block("stone", (x, 0.6, z), (1.5, 1.9, 1.5), None, 0.14, moss_jit(PALE_G, share=0.2), 0.03, True)
        lathe("stone", (x, 1.5, z), [(1.0, 0), (1.0, 0.16), (0.15, 0.8)], 4, PALE_G)
    n = 26
    v, c = [], []
    for i in range(n + 1):
        for k in range(12):
            v.append((-15.4 + 31 * i / n, -0.62, -4.6 + 14 * k / 11))
    bk("pool").add(v, [(i * 12 + k, i * 12 + k + 1, (i + 1) * 12 + k + 1, (i + 1) * 12 + k) for i in range(n) for k in range(11)], (0.02, 0.5, 0.5))


def pad():
    """Octagonal landing platform on pillars, with a timber bridge from the wall."""
    px, pz = vland.PAD
    r = 14.4
    O = [(px + math.cos(math.radians(22.5 + 45 * i)) * r, pz + math.sin(math.radians(22.5 + 45 * i)) * r) for i in range(8)]
    floor("flag", O, 0.0, 2.6, (0.95, 0.97, 0.92), 0.9)
    bx, bz = on_ring(BRIDGE)
    d = Vector((px - bx, 0, pz - bz)).normalized()
    way = math.degrees(math.atan2(-d.z, -d.x))
    for i in range(8):
        a, b = O[i], O[(i + 1) % 8]
        da, out = seg_axes(a, b)
        L = math.dist(a, b)
        m = Vector(((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2))
        o = (m - Vector((px, 0, pz))).normalized()
        block("stone", m - UP * 0.55 - o * 0.3, (L + 0.5, 1.1, 1.8), [da, (0, 1, 0), out], 0.12, moss_jit(PALE_G, 0.04, 0.0), 0.02)
        block("stone", m - UP * 1.7 - o * 0.7, (L, 1.3, 1.6), [da, (0, 1, 0), out], 0.10, moss_jit(GREY, 0.04, 0.0), 0.02)
        for q in (-0.3, 0, 0.3):
            rune(*(m - UP * 0.55 + o * 0.62 + da * (q * L)), 90 - math.degrees(math.atan2(o.z, o.x)), 0.34, i)
        # pillars with arches between them
        y0 = gy(a[0] - o.x, a[1] - o.z)
        P = Vector((px + (a[0] - px) * 0.90, 0, pz + (a[1] - pz) * 0.90))
        lo = min(gy(P.x + u, P.z + w) for u in (-1.5, 1.5) for w in (-1.5, 1.5)) - 1.5
        gridbox("flag", (P.x - 1.2, lo, P.z - 1.2), (P.x + 1.2, -1.2, P.z + 1.2), 2.0, GREY, 0.0, True)
        block("stone", (P.x, -2.0, P.z), (3.1, 0.8, 3.1), yaw_axes(-22.5 - 45 * i), 0.1, PALE_G)
        ang = math.degrees(math.atan2(o.z, o.x))
        gap = abs((ang - way + 180) % 360 - 180) < 23
        if not gap:
            timber_rail([Vector((a[0], 0.0, a[1])) - o * 0.3, Vector((b[0], 0.0, b[1])) - o * 0.3], gap=2.8)
        for s in (0.0,) if i % 2 else ():
            pass
        q = Vector((a[0], 0, a[1]))
        block("stone", q + UP * 0.6, (0.9, 1.3, 0.9), yaw_axes(-22.5 - 45 * i), 0.1, PALE_G, 0, True)
        lathe("glow", q + UP * 1.25, [(0.16, 0), (0.22, 0.2), (0.05, 0.5)], 7)
        if i % 2 == 0:
            LANTERNS.append(q + UP * 1.7)
    lo = min(gy(px + u, pz + w) for u in (-6, 6) for w in (-6, 6)) - 2
    lathe("flag", (px, lo, pz), [(6.4, 0), (5.6, 1.0), (5.2, -1.0 - lo)], 16, GREY, True)
    for rr, w in ((8.6, 0.35), (4.6, 0.22)):  # landing marks
        n = 40
        v = [(px + math.cos(math.tau * i / n) * q, 0.035, pz + math.sin(math.tau * i / n) * q) for i in range(n) for q in (rr, rr + w)]
        bk("clay").add(v, [(2 * i, 2 * i + 1, (2 * i + 3) % (2 * n), (2 * i + 2) % (2 * n)) for i in range(n) if i % 5], (0.82, 0.60, 0.26))
    A = Vector((bx, 0.05, bz)) - d * 1.5
    B_ = Vector((px, 0.05, pz)) - d * (r * 0.93)
    L = (B_ - A).length
    s = d.cross(UP)
    n = round(L / 0.5)
    for i in range(n):
        block("wood", A + d * (L * (i + 0.5) / n) - UP * 0.06, (L / n - 0.03, 0.12, 4.6 + rng.uniform(-.1, .1)), [d, UP, s], 0, jit(OAK, 0.15))
    block(None, (A + B_) / 2 - UP * 0.25, (L, 0.5, 4.6), [d, UP, s], col=True)
    for sg in (-1, 1):
        o = s * sg * 2.2
        beam("wood", A + o - UP * 0.4, B_ + o - UP * 0.4, 0.3, 0.5, OAK_D, 0)
        timber_rail([A + o + d * 2.4, B_ + o])
        for t in (0.28, 0.5, 0.72):
            p = A.lerp(B_, t) + o
            g = min(gy(p.x, p.z), -2) - 1
            if g > -14:
                beam("wood", (p.x, g, p.z), p - UP * 0.3, 0.34, tint=OAK_D, bevel=0)
                beam("wood", p - UP * 2.4, p + d * 2.4 - UP * 0.5, 0.2, tint=OAK_D, bevel=0)
                beam("wood", p - UP * 2.4, p - d * 2.4 - UP * 0.5, 0.2, tint=OAK_D, bevel=0)


def city():
    ring_wall()
    temple()
    plaza()
    pad()
    # Houses
    cottage(-32, gy(-32, -31) + 0.5, -31, 35, 10, 7, 1, chimney=-1, room="canopy_inn")
    cottage(-41, 0.0, 14, 62, 9.5, 7, 1, room="childrens_house")
    cottage(41, 0.0, -8, -72, 9, 7, 1)
    cottage(24, 0.0, 33, 196, 11, 7, 1, room="lantern_workshop")
    cottage(-13, gy(-13, -53) + 0.4, -53.5, 0, 6, 4.6, 1, porch=False, chimney=False)
    with at((41, 0, 23), -120):  # low stone lodge with a roof garden
        gridbox("flag", (-4, -0.8, -3), (4, 3.4, 3), 1.8, GREY, 0.05, True)
        for s in (-1, 1):
            block("stone", (0, 3.6, s * 2.9), (8.6, 0.6, 0.6), None, 0.08, PALE_G)
            block("stone", (s * 3.9, 3.6, 0), (0.6, 0.6, 6.4), None, 0.08, PALE_G)
        pointed(0, 0, 3.02, 0, 1.6, 2.6, "door", 0.3)
        pointed(-2.6, 1.0, 3.02, 0, 0.8, 1.6, "lit", 0.25)
        pointed(2.6, 1.0, 3.02, 0, 0.8, 1.6, "lit", 0.25)
    for a in range(3):
        plant("shrub", 41 + rng.uniform(-2, 2), 23 + rng.uniform(-2, 2), 0.7, y=3.5)
    # Market
    P = {"vendor": (-15.0, 19.5, -155, "cloth_ochre"), "food": (-8.0, 23.5, -165, "cloth_teal"), "munitions": (0.5, 26.0, 180, "cloth_rust")}
    for x, z, yaw, cloth in P.values():
        stall(x, 0, z, yaw, cloth, 4.0)
    for x, z, yaw, cloth in ((-19.5, 25.5, -150, "cloth_rust"), (-12.0, 30.0, -165, "cloth_ochre"), (-3.5, 32.5, 180, "cloth_plum"), (7.0, 31.0, 170, "cloth_teal"), (-26.0, 21.0, -140, "cloth_plum")):
        stall(x, 0, z, yaw, cloth, 3.8)
    for x, z in ((-22, 17), (-4.3, 27), (4.5, 27.5), (11, 27), (-16, 33), (33, 27), (30, -3), (-34, 6)):
        for k in range(3):
            (barrel if k % 2 else crate)(x + rng.uniform(-.9, .9), 0, z + rng.uniform(-.9, .9), rng.uniform(0.6, 1.0))
    # Tables: sabacc under an awning, mission table by the pool
    x, _, z = 27.0, 0, 24.0
    awning([(x - 2.4, 3.0, z - 2), (x + 2.4, 3.0, z - 2), (x - 2.4, 2.6, z + 2), (x + 2.4, 2.6, z + 2)], "cloth_plum", 0.2, 5, 4)
    for sx in (-1, 1):
        for sz in (-1, 1):
            beam("wood", (x + sx * 2.3, 0, z + sz * 1.9), (x + sx * 2.3, 2.9, z + sz * 1.9), 0.13, tint=OAK_D, col=True)
    with stations.apart(51, 303), at((x, 0, z)):
        stations.sabacc_table(1.15, 0.80, OAK, kit.IRON, 5, 0.48)
    # Broker's desk, bounty board; the mirror and the mission table come from scripts/worlds/town_stations.gd
    with stations.apart(52), at((43, 0, 8), -90):
        stations.broker_desk(OAK, OAK_D, kit.IRON)
    with stations.apart(53), at((24, 0, 1.4)):
        stations.bounty_board(OAK_D, OAK, kit.IRON)
        ip.gable(-1.5, 1.5, -0.5, 0.5, 2.68, 0.34, 0.18, SHINGLE, "wood")
    # Gardens on the north side, tree deck in the west
    for x, z, yaw in ((-21, -25, 0), (-13.5, -23.5 + 90, 0), (33, -30, 25), (38, -24, 25), (31, -20, 25)):
        if z < 0:
            bed(x + (-5 if x < 0 else 3), z - 1, 5, 2.6, yaw)
    for x, z, yaw in ((33, -1.5, 15), (47, 2, 15), (-30, 24, 30)):
        bed(x, z, 3.8, 1.8, yaw, 2, y=0.0)
    deck(-42, -9, 3.4, 2.4, 7.5, [(38, 18), (-60, 14)], 16)
    a = rot(38, 7.6, (-42, -9))
    b = rot(38, 14.0, (-42, -9))
    steps(b, a, 0.0, 3.4, 2.6, True, wood=True)
    q = rot(-60, 7.3, (-42, -9))
    rope_bridge((q[0], 3.4, q[1]), (-34.5, gy(-34, -25) + 0.55, -24.5), 2.0, 0.5)
    # Lamps and garlands
    L = [(-20, 12), (20, 12), (-9, 14.5), (11, 20), (-24, -8), (28, -8), (34, 8), (-31, 32), (14, 36), (-18.5, 35), (48, 18.5), (-36, 24)]
    for i, (x, z) in enumerate(L):
        lamp(x, z, rng.uniform(0, 360), 0.0, i % 2 == 0)
    for a, b in (((-20, 3.6, 12), (-24, 3.6, -8)), ((-36, 3.6, 24), (-31, 3.6, 32)), ((-24, 3.6, -8), (-35.5, 5.6, -13)), ((20, 3.6, 12), (28, 3.6, -8)), ((-18.5, 3.6, 35), (-9, 3.6, 14.5)), ((28, 3.6, -8), (36, 4.2, -13))):
        garland(a, b)
    for x, z in ((-22, 1), (22, 6), (-6, 17), (9, 18)):
        bench(x, 0.0, z, rng.choice((0, 90, 30, 120)))
    for i in range(46):  # green strip along the wall
        a = 360 * i / 46
        if abs(a - GATE) < 12 or abs(a - BRIDGE) < 9:
            continue
        x, z = on_ring(a, rng.uniform(0.89, 0.93))
        plant("shrub", x, z, rng.uniform(0.5, 1.0))
    for x, z, s, k in ((-42, -9, 0.8, "giantb"), (-24, -47, 1.0, "gianta"), (31, -46, 0.8, "gianta"), (49, -21, 0.8, "giantb")):
        plant(k, x, z, s, y=gy(x, z) - 0.1)
