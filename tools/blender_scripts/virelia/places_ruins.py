# The carved gate, the sunken vault (picture 5) and the hidden meditation place (the old concept picture).
import virelia_land as vland
from places_kit import *
from places_city import creeper, lamp_shrine


# ---------------------------------------------------------------- carved stone
def prism(mat, pts, z0, z1, tint, col=False):
    """Flat outline (x, y), counter-clockwise seen from the front, given depth from z0 to z1."""
    n = len(pts)
    v = [(x, y, z1) for x, y in pts] + [(x, y, z0) for x, y in pts]
    bk(mat).add(v, [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)], tint, [(p[0] + p[2], p[1]) for p in v])
    if col:
        COL.add(v, [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)], (1, 1, 1))


def strip(p, q, w, z, tint=PALE_G, thick=0.10):
    """Raised line on a face that looks along z (or, with a negative z, away from it)."""
    d = np.array([q[0] - p[0], q[1] - p[1], 0.0])
    L = np.linalg.norm(d)
    d /= L
    block("stone", ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, z), (L + w, w, thick), [d, (-d[1], d[0], 0), (0, 0, 1)], 0, tint)


KEY = [((0, 0), (0, 1)), ((0, 1), (.74, 1)), ((.74, 1), (.74, .28)), ((.74, .28), (.36, .28)), ((.36, .28), (.36, .66)), ((0, 0), (1, 0))]


def key_frieze(x0, x1, y, h, z, w, up=False, tint=PALE_G):
    """Row of hooked key signs from x0 to x1; up=True lets it climb a pillar (x and y change places)."""
    n = max(1, round(abs(x1 - x0) / (h * 1.12)))
    s = (x1 - x0) / n
    for i in range(n):
        for a, b in KEY:
            p, q = ((x0 + (i + c[0]) * s, y + c[1] * h) for c in (a, b))
            strip(p[::-1] if up else p, q[::-1] if up else q, w, z, tint)


def curl(cx, cy, s, z, w, turn=1, tint=PALE_G):
    """Square spiral in a frame."""
    P = [(-1, -1), (-1, 1), (1, 1), (1, -.55), (-.5, -.55), (-.5, .5), (.5, .5), (.5, -.1), (0, -.1)]
    P = [(cx + p[0] * s * turn, cy + p[1] * s) for p in P]
    for a, b in zip(P, P[1:]):
        strip(a, b, w, z, tint)
    strip(P[0], (cx + s * turn, cy - s), w, z, tint)


def cushion(x, y, z, r, flat=0.32):
    """Moss that has grown over an edge."""
    t = jit((0.40, 0.52, 0.25), 0.12)
    lathe("stone", (x, y - 0.12, z), [(r, 0), (r * 1.02, r * flat * 0.35), (r * 0.72, r * flat * 0.8), (r * 0.25, r * flat), (0.02, r * flat * 1.02)], 9, t, wobble=0.16)


def old_gate(k=1.0, moss=True):
    """Carved gate of the old temples: framed pillars, spiral capitals, a low arch, a lintel with key signs and the great
    keystone. Built round the origin, front is +z; about 12 k wide and 10.6 k high."""
    def b(c, size, tint, bevel=0.10, warp=0.03, col=False, yaw=0.0):
        block("stone", tuple(q * k for q in c), tuple(q * k for q in size), yaw_axes(yaw) if yaw else None, bevel * k, tint, warp * k, col)
    dark, face = (0.475, 0.475, 0.395), (0.64, 0.635, 0.525)
    for q in (-1, 1):
        x = q * 4.2
        b((x, -0.2, 0), (3.3, 1.7, 3.2), moss_jit(GREY_D, 0.06, 0.6), 0.16, 0.06, True)
        b((x, 0.95, 0), (2.8, 0.7, 2.7), moss_jit(GREY, 0.06, 0.35), 0.14, 0.04)
        for i, h in enumerate((1.35, 1.25, 1.35)):
            b((x + rng.uniform(-.04, .04), 1.95 + i * 1.33, 0), (2.3, h, 2.25), moss_jit(GREY, 0.08, 0.12), 0.10, 0.03)
        block(None, (x * k, 3.5 * k, 0), (2.5 * k, 7.6 * k, 2.4 * k), col=True)
        for s in (-1, 1):
            z = s * 1.16 * k
            block("stone", (x * k, 3.3 * k, z), (1.34 * k, 3.5 * k, 0.06), None, 0, dark)
            for p0, p1 in (((-.72, 1.5), (-.72, 5.1)), ((.72, 1.5), (.72, 5.1)), ((-.72, 5.1), (.72, 5.1)), ((-.72, 1.5), (.72, 1.5))):
                strip(((x + p0[0]) * k, p0[1] * k), ((x + p1[0]) * k, p1[1] * k), 0.17 * k, z + s * 0.05, moss_jit(face, 0.05, 0.08), 0.16)
            key_frieze(1.85 * k, 4.85 * k, (x - 0.36) * k, 0.72 * k, z + s * 0.05, 0.12 * k, True, jit(face, 0.05))
            curl(x * k, 6.72 * k, 0.60 * k, s * 1.24 * k, 0.15 * k, q, jit(face, 0.05))
            strip(((x - .95) * k, 7.52 * k), ((x + .95) * k, 7.52 * k), 0.14 * k, s * 1.23 * k, face)
        b((x, 5.75, 0), (2.9, 0.42, 2.8), moss_jit(PALE_G, 0.05, 0.4), 0.09)
        b((x, 6.80, 0), (2.42, 1.66, 2.36), moss_jit(GREY, 0.06, 0.1), 0.10)
    # Arch of wedge stones, the gores above it, then the lintel
    c, rise, y0 = 3.0, 1.75, 5.85
    R = (c * c + rise * rise) / (2 * rise)
    cy, span = y0 + rise - R, math.asin(c / R)
    n = 11
    for i in range(n):
        t0, t1 = (-span + 2 * span * (i + e) / n for e in (0.02, 0.98))
        P = [(R * math.sin(t0), cy + R * math.cos(t0)), (R * math.sin(t1), cy + R * math.cos(t1)), ((R + .75) * math.sin(t1), cy + (R + .75) * math.cos(t1)), ((R + .75) * math.sin(t0), cy + (R + .75) * math.cos(t0))]
        prism("stone", [(p[0] * k, p[1] * k) for p in P], -1.12 * k, 1.12 * k, moss_jit(PALE_G if i % 2 else GREY, 0.07, 0.1))
    for q in (-1, 1):
        P = [(q * 3.05, 6.0), (q * 3.05, 7.7), (q * 0.4, 7.7)] + [(q * (R + .7) * math.sin(t), cy + (R + .7) * math.cos(t)) for t in np.linspace(0.12, span * 0.96, 5)]
        prism("stone", [(p[0] * k, p[1] * k) for p in (P if q < 0 else P[::-1])], -0.98 * k, 0.98 * k, jit(GREY_D))
    for x0, x1, y1, z1 in ((-5.9, -1.25, 9.15, 1.34), (1.25, 5.55, 9.05, 1.30)):
        m, w = (x0 + x1) / 2, x1 - x0
        b((m, 8.38, 0), (w, y1 - 7.62, z1 * 2), moss_jit(GREY, 0.05, 0.06), 0.12, 0.03, True)
        for s in (-1, 1):
            z = s * (z1 + 0.02) * k
            strip(((x0 + .15) * k, 7.80 * k), ((x1 - .1) * k, 7.80 * k), 0.16 * k, z, moss_jit(face, 0.05, 0.1), 0.14)
            strip(((x0 + .15) * k, 8.92 * k), ((x1 - .1) * k, 8.92 * k), 0.16 * k, z, moss_jit(face, 0.05, 0.1), 0.14)
            key_frieze((x0 + .35) * k, (x1 - .2) * k, 8.02 * k, 0.70 * k, z, 0.12 * k, False, jit(face, 0.05))
        b((m + 0.05, y1 + 0.18, 0), (w + 0.35, 0.42, z1 * 2 + 0.5), moss_jit(PALE_G, 0.06, 0.45), 0.11, 0.04)
    b((-3.35, 9.85, 0), (2.9, 0.75, 2.1), moss_jit(GREY, 0.07, 0.4), 0.13, 0.05, yaw=2)
    b((-2.6, 10.45, -0.1), (1.6, 0.5, 1.6), moss_jit(PALE_G, 0.07, 0.6), 0.12, 0.05, yaw=-5)
    b((2.75, 9.75, 0), (2.2, 0.62, 2.1), moss_jit(GREY, 0.07, 0.4), 0.13, 0.05, yaw=-3)
    # Keystone: a shield with the sign of the old order
    S = [(-1.75, 10.65), (-1.5, 8.5), (-0.62, 6.95), (0.62, 6.95), (1.5, 8.5), (1.75, 10.65)]
    prism("stone", [(p[0] * k, p[1] * k) for p in S], -1.62 * k, 1.62 * k, jit(GREY, 0.03), True)
    mid = np.array([0, 9.0])
    inner = [tuple(mid + (np.array(p) - mid) * (0.80, 0.80)) for p in S]
    for s in (-1, 1):
        z = s * 1.66 * k
        for p0, p1 in zip(S, S[1:] + S[:1]):
            e0, e1 = (mid + (np.array(p) - mid) * 0.91 for p in (p0, p1))
            strip(e0 * k, e1 * k, 0.24 * k, z, jit(face, 0.04), 0.22)
        prism("stone", [(p[0] * k, p[1] * k) for p in inner], *sorted((s * 1.55 * k, s * 1.67 * k)), dark)
        for p0, p1, w in (((-.95, 10.0), (-.72, 9.0), .2), ((-.72, 9.0), (0, 7.75), .2), ((0, 7.75), (.72, 9.0), .2), ((.72, 9.0), (.95, 10.0), .2), ((0, 8.35), (0, 10.0), .24), ((-.45, 10.0), (-.4, 9.25), .17), ((-.4, 9.25), (0, 8.75), .17), ((.45, 10.0), (.4, 9.25), .17), ((.4, 9.25), (0, 8.75), .17)):
            strip((p0[0] * k, p0[1] * k), (p1[0] * k, p1[1] * k), w * k, z + s * 0.05, PALE_G, 0.16)
    b((0, 10.78, 0), (3.7, 0.28, 3.5), moss_jit(PALE_G, 0.05, 0.5), 0.08)
    if moss:
        for x, y, z, r in ((-5.2, 9.55, 0.9, .7), (-4.6, 10.2, -.2, .8), (-3.0, 10.7, .3, .6), (3.4, 10.05, .5, .8), (4.7, 9.5, .8, .75), (5.3, 9.45, -.5, .6), (-.9, 10.9, .7, .5), (4.2, 5.95, 1.2, .4), (-4.9, 5.95, 1.2, .45), (-5.3, .6, 1.5, .7), (5.2, .6, 1.4, .8), (-3.3, 1.3, 1.3, .4)):
            cushion(x * k, y * k, z * k, r * k)
        for x, y, z, w, h in ((-5.0, 9.4, 1.55, 1.8, 2.2), (4.9, 9.3, 1.5, 1.5, 1.7), (3.7, 5.9, 1.42, 1.0, 1.6)):
            creeper(x * k, y * k, z * k, 0, w * k, h * k, "vine")


def roots(P, r0, r1, seg=6):
    """Root or limb along points, thinning from r0 to r1, in bark."""
    P = np.array(P, float)
    for _ in range(2):  # soften the corners
        P = np.vstack([P[:1], np.stack([P[:-1] * .75 + P[1:] * .25, P[:-1] * .25 + P[1:] * .75], 1).reshape(-1, 3), P[-1:]])
    t = np.gradient(P, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    v, uv = [], []
    for i, p in enumerate(P):
        u = np.cross(t[i], (0.31, 0.2, 0.93))
        u /= np.linalg.norm(u)
        w = np.cross(t[i], u)
        r = r0 + (r1 - r0) * (L[i] / L[-1]) ** 0.8
        for q in range(seg):
            a = math.tau * q / seg
            v.append(p + (u * math.cos(a) + w * math.sin(a)) * r)
            uv.append((q / seg * 2, L[i] / 3))
    bk("bark").add(v, [(i * seg + q, i * seg + (q + 1) % seg, (i + 1) * seg + (q + 1) % seg, (i + 1) * seg + q) for i in range(len(P) - 1) for q in range(seg)], jit((0.92, 0.86, 0.78), 0.1), uv)


# ---------------------------------------------------------------- Sunken vault (picture 5)
A, B, W, C, D = (vland.VAULT[k] for k in ("ledge", "mid", "water", "sunk", "floor"))


K = vland.VAULT_K


def vr(d, r, c=None):
    """Point in the vault: the radii of its plan are drawn at scale K; round another centre they are metres."""
    return rot(d, r, c) if c else rot(d, r * K)


def arc(r, d0, d1, seg, fn):
    n = max(1, round(abs(d1 - d0) * math.pi / 180 * r * K / seg))
    for i in range(n):
        fn(vr(d0 + (d1 - d0) * i / n, r), vr(d0 + (d1 - d0) * (i + 1) / n, r), d0 + (d1 - d0) * (i + 0.5) / n)


def off(d, c):
    return abs((d - c + 180) % 360 - 180)


def flags(rows, y, d0, d1, skip, share=0.16, tone=PALE_G):
    for r0 in rows:
        def one(a, b, mid, r0=r0):
            if skip(mid % 360, r0) or rng.random() < 0.05:
                return
            q = vr(mid, r0)
            block("stone", (q[0], y + 0.12 + rng.uniform(-.03, .03), q[1]), (2.2, 0.4, math.dist(a, b) - 0.06), yaw_axes(-mid), 0.05, moss_jit(tone, 0.09, share), 0.03)
        arc(r0, d0, d1, 2.6, one)


def drum(R, y0, y1, d0, d1, gap, niches=True, parapet=0.7, lit=()):
    """Round retaining wall with a walk on top, niches between its piers and a parapet with gaps."""
    n = round((d1 - d0) * math.pi / 180 * R * K / 4.0)
    for i in range(n):
        lo, hi = d0 + (d1 - d0) * i / n, d0 + (d1 - d0) * (i + 1) / n
        mid = (lo + hi) / 2 % 360
        if gap(mid):
            continue
        a, b = vr(lo, R), vr(hi, R)
        wall(b, a, y0 - 0.8, y1 + 0.1, 1.5, 1.35, GREY if i % 3 else PALE_G, True, 0.0)
        q = vr(mid, R + 4.0)
        block("flag", (q[0], y1 - 0.12, q[1]), (5.2, 0.5, math.dist(a, b) * 1.2), yaw_axes(-mid), 0, GREY, 0, True)
        h = y1 - y0
        x, z = vr(mid, R - 1.1)
        if niches and i % 2 == 0:
            pointed(x, y0 + 0.1, z, -90 - mid, 2.0, h * 0.66, "teal" if i in lit else "dark", 0.42, False)
        elif niches:
            with at((x, y0 + h * 0.52, z), -90 - mid):
                for s in (-1, 1):
                    strip((s * 0.9, -h * 0.26), (s * 0.9, h * 0.26), 0.16, 0.02, moss_jit(PALE_G, share=0.2), 0.16)
                    strip((-0.9, s * h * 0.26), (0.9, s * h * 0.26), 0.16, 0.02, moss_jit(PALE_G, share=0.2), 0.16)
                curl(0, 0, 0.5, 0.0, 0.13, 1 if i % 4 else -1)
        x, z = vr(lo, R - 1.1)
        block("stone", (x, y0 + h / 2 - 0.2, z), (1.1, h + 0.6, 1.1), yaw_axes(-lo), 0.12, moss_jit(GREY_D, 0.05, 0.12), 0.03)
        block("stone", (x, y1 + 0.35, z), (1.5, 0.42, 1.5), yaw_axes(-lo), 0.09, moss_jit(PALE_G, share=0.4), 0.02)
        if rng.random() < parapet and not any(off(mid, f) < (d1 - d0) / n / 2 for f in vland.VAULT_FALLS):  # open where a fall runs over
            for s in range(2):
                q = vr(lo + (hi - lo) * (s + 0.5) / 2, R + 0.05)
                block("stone", (q[0], y1 + 0.75, q[1]), (0.75, 0.9, math.dist(a, b) / 2 - 0.08), yaw_axes(-mid), 0.09, moss_jit(PALE_G, share=0.32), 0.03, True)
            q = vr(mid, R + 0.05)
            block("stone", (q[0], y1 + 1.3, q[1]), (1.0, 0.24, math.dist(a, b) - 0.04), yaw_axes(-mid), 0.06, moss_jit(GREY, share=0.4), 0.03)


def round_stairs(r, d0, d1, y0, y1, width, wall_side=0):
    """Straight flights along a round wall: foot at d0, top at d1. wall_side: -1 puts a parapet on the inner edge."""
    n = max(1, round(abs(d1 - d0) * math.pi / 180 * r * K / 5.5))
    for i in range(n):
        da, db = d0 + (d1 - d0) * i / n, d0 + (d1 - d0) * (i + 0.84) / n
        a, b = vr(da, r), vr(db, r)
        ya, yb = y0 + (y1 - y0) * i / n, y0 + (y1 - y0) * (i + 1) / n
        steps(a, b, ya, yb, width, False)
        dc = d0 + (d1 - d0) * (i + 0.93) / n
        c = vr(dc, r)
        run = abs(d1 - d0) / n * math.pi / 180 * r * K
        block("stone", (c[0], (yb + y0) / 2 - 0.5, c[1]), (width + 0.3, yb - y0 + 1.0, run * 0.2 + 0.3), yaw_axes(-dc), 0.08, moss_jit(GREY_D, 0.05), 0.02, True)
        for e in (0.3, 0.55, 0.8):  # solid masonry under the flight
            c = vr(da + (db - da) * e, r)
            top = ya + (yb - ya) * e - 1.0
            if top > y0 + 0.3:
                block("stone", (c[0], (top + y0) / 2 - 0.4, c[1]), (width - 0.1, top - y0 + 0.8, run * 0.24), yaw_axes(-(da + (db - da) * e)), 0.05, moss_jit(GREY_D, 0.05, 0.15), 0.02)
        if wall_side:
            a, b = vr(da, r + wall_side * (width / 2 + 0.3) / K), vr(d0 + (d1 - d0) * (i + 1) / n, r + wall_side * (width / 2 + 0.3) / K)
            for e in range(4):
                t = (e + 0.5) / 4
                block("stone", (a[0] + (b[0] - a[0]) * t, ya + (yb - ya) * min(1, t * 1.15) + 0.3, a[1] + (b[1] - a[1]) * t), (0.65, 1.5, math.dist(a, b) / 4 - 0.06), yaw_axes(-(da + (d1 - d0) / n * t)), 0.09, moss_jit(PALE_G, share=0.3), 0.03, True)


def cave_door(d, s=1.15):
    """Carved doorway at the back of a hollow in the rock, with a dark passage behind it."""
    x, z = rot(d, 47.9)
    with at((x, A + 0.2, z), -90 - d):
        w, h = 2.5 * s, 3.5 * s
        for q in (-1, 1):  # the hollow is closed with rough masonry to both sides
            wall((q * (w / 2 + 1.0 * s), -0.9), (q * 7.6, 0.4), -0.8, 6.6, 1.2, 1.15, GREY_D, False, 0.0)
            for k in range(3):
                block("stone", (q * (w / 2 + 0.55 * s), h * (k + 0.5) / 3, 0), (1.1 * s, h / 3 - 0.05, 2.0), None, 0.10, moss_jit(PALE_G, 0.07, 0.15), 0.03, True)
            for e in (-1, 1):
                strip((q * (w / 2 + 0.55 * s) + e * 0.42 * s, 0.4), (q * (w / 2 + 0.55 * s) + e * 0.42 * s, h - 0.3), 0.12, 1.02, moss_jit(PALE_G))
            key_frieze(0.7, h - 0.5, q * (w / 2 + 0.55 * s) - 0.2 * s, 0.42 * s, 1.03, 0.09, True)
            block("stone", (q * (w / 2 + 0.1), h / 2, -3.0), (0.5, h, 4.4), None, 0, jit(GREY_D), 0, True)
            block("stone", (q * (w / 2 + 0.55 * s), 0.1, 0.5), (1.5 * s, 0.7, 1.9), None, 0.1, moss_jit(GREY_D, share=0.6), 0.04, True)
        block("stone", (0, h + 0.55 * s, 0.05), (w + 3.3 * s, 1.1 * s, 2.5), None, 0.12, moss_jit(PALE_G, share=0.2), 0.03, True)
        key_frieze(-w / 2 - 1.2 * s, w / 2 + 1.2 * s, h + 0.25 * s, 0.55 * s, 1.34, 0.10)
        block("stone", (0, h + 1.35 * s, 0), (w + 3.9 * s, 0.45 * s, 2.9), None, 0.10, moss_jit(GREY, share=0.4), 0.04)
        block("stone", (0, h + 0.2, -3.0), (w + 1, 0.5, 4.4), None, 0, jit(GREY_D))
        block("dark", (0, h / 2, -3.3), (w, h, 0.2), None, 0)
        block(None, (0, h / 2, -3.4), (w, h, 0.4), col=True)
        for i in range(3):
            block("stone", (rng.uniform(-.1, .1), 0.02, -2.4 + i * 1.25), (w, 0.3, 1.18), None, 0.05, moss_jit(PALE_G, share=0.1), 0.02)
        for i in range(5):  # rubble before the threshold
            q = rng.choice((-1, 1)) * rng.uniform(w / 2 + 1.2, 6.0)
            e = rng.uniform(0.6, 1.5)
            boulder("cd%d_%d" % (int(d), i), (q, 0.2, rng.uniform(1.4, 3.8)), (e, e * 0.75, e * 0.9), int(d) * 7 + i, 2, True, "ridge")


def great_hall(d):
    """Treasure hall inside the mountain: carved front under the overhang, columns, the chest at the back."""
    x, z = rot(d, 47.5)
    with at((x, A + 0.2, z), -90 - d):
        w, h = 5.4, 5.0
        for q in (-1, 1):
            gridbox("flag", (min(q * w / 2, q * 10.5), -0.8, -1.4), (max(q * w / 2, q * 10.5), 8.2, 0.0), 2.0, GREY, 0, True)
            for x0 in (w / 2 + 0.75, 7.9):
                for k in range(4):
                    block("stone", (q * x0, 0.9 + k * 1.72, 0.35), (1.5, 1.66, 1.2), None, 0.10, moss_jit(PALE_G, 0.07, 0.12), 0.03)
                block("stone", (q * x0, 0.1, 0.5), (2.0, 0.9, 1.9), None, 0.12, moss_jit(GREY_D, share=0.4), 0.03, True)
                key_frieze(1.4, 6.6, q * x0 - 0.3, 0.6, 0.98, 0.11, True)
            curl(q * 5.65, 4.8, 0.85, 0.06, 0.2, q)
            for e in (-1, 1):
                strip((q * 5.65 + e * 1.25, 1.0), (q * 5.65 + e * 1.25, 6.6), 0.2, 0.05, moss_jit(PALE_G), 0.2)
            strip((q * 5.65 - 1.25, 6.6), (q * 5.65 + 1.25, 6.6), 0.2, 0.05, moss_jit(PALE_G), 0.2)
            rune(q * 5.65, 2.6, 0.06, 0, 0.9, 1)
        n = 11  # round arch over the opening
        for i in range(n):
            t0, t1 = math.pi * (i + 0.02) / n, math.pi * (i + 0.98) / n
            P = [(math.cos(t) * rr, h - 1.4 + math.sin(t) * rr * 0.95) for rr, t in ((w / 2, t1), (w / 2, t0), (w / 2 + 0.95, t0), (w / 2 + 0.95, t1))]
            prism("stone", P[::-1], -1.4, 0.5, moss_jit(PALE_G if i % 2 else GREY, 0.07, 0.1))
        P = [(-w / 2 - 0.1, 8.2), (-w / 2 - 0.1, h - 1.4)] + [(math.cos(t) * (w / 2 + 0.5), h - 1.4 + math.sin(t) * (w / 2 + 0.5) * 0.95) for t in np.linspace(math.pi, 0, 9)] + [(w / 2 + 0.1, h - 1.4), (w / 2 + 0.1, 8.2)]
        for (x0, yy0), (x1, yy1) in zip(P[2:-2], P[3:-2]):
            prism("stone", [(x0, yy0), (x1, yy1), (x1, 8.2), (x0, 8.2)], -1.3, 0.0, jit(GREY, 0.04), True)
        block("stone", (0, 8.3, 0.2), (20.6, 0.8, 2.6), None, 0.14, moss_jit(PALE_G, share=0.3), 0.04)
        key_frieze(-9.5, 9.5, 7.15, 0.65, 0.12, 0.13)
        # the hall
        for q in (-1, 1):
            gridbox("flag", (min(q * 7.4, q * 8.4), -0.8, -13.2), (max(q * 7.4, q * 8.4), 8.4, -1.4), 2.4, GREY_D, 0, True)
            for zz in (-4.2, -8.6):
                pillar(q * 4.6, 0, zz, 0.7, 7.2)
                crystals(q * 6.6, zz, 0.7, 0.0, 5, 0.4, False)
        gridbox("flag", (-8.4, -0.8, -13.6), (8.4, 8.4, -11.7), 2.4, GREY_D, 0, True)
        block("flag", (0, -0.15, -6.5), (16.0, 0.5, 14.0), None, 0, GREY, 0, True)
        for zz in (-4.2, -8.6):
            block("stone", (0, 7.7, zz), (15.0, 0.8, 1.1), None, 0.1, moss_jit(GREY, share=0.1), 0.02)
        curl(0, 4.6, 1.3, -11.6, 0.3)
        gridbox("flag", (-8.4, 8.3, -13.6), (8.4, 8.9, -1.2), 2.4, GREY_D, 0)
        block("stone", (0, 0.35, -10.0), (7.4, 0.7, 3.4), None, 0.1, moss_jit(PALE_G, share=0.1), 0.02, True)
        with at((0, 0.65, -10.0), 0):
            treasure()
        for q in (-1, 1):
            crystals(q * 5.8, -10.6, 1.1, 0.0, 5, 0.4, False)
        LANTERNS.append(Vector((0, 5.6, -9.0)))


def pillar(x, y, z, r, h, broken=False, tilt=0):
    n = max(2, round(h / 1.4))
    for i in range(n):
        lathe("stone", (x + rng.uniform(-.04, .04), y + i * h / n, z + rng.uniform(-.04, .04)), [(r * 0.96, 0), (r, 0.06), (r, h / n - 0.10), (r * 0.94, h / n - 0.02)], 10, moss_jit(PALE_G, 0.07, 0.12))
    lathe("stone", (x, y - 0.5, z), [(r * 1.5, 0), (r * 1.5, 0.8), (r * 1.12, 1.0)], 10, moss_jit(GREY_D, 0.05, 0.2))
    if not broken:
        block("stone", (x, y + h + 0.25, z), (r * 3.0, 0.6, r * 3.0), None, 0.1, moss_jit(PALE_G, share=0.3), 0.03)
    lathe(None, (x, y - 0.5, z), [(r * 1.1, 0), (r * 1.1, h + 0.5)], 8, col=True)


def fallen(x, y, z, yaw, L=3.6, r=0.8):
    c, s = math.cos(math.radians(yaw)) * L / 2, math.sin(math.radians(yaw)) * L / 2
    tube("stone", (x - c, y + r * 0.8, z - s), (x + c, y + r * 0.95, z + s), [(r, 0), (r, 0.48), (r * 0.9, 0.5), (r, 0.52), (r, 1)], 10, moss_jit(GREY), True)


def treasure():
    """What the poachers are after: an open chest between coins, jars and small crystals."""
    block("stone", (0, 0.2, 0.6), (4.2, 0.5, 2.4), None, 0.1, moss_jit(PALE_G, share=0.2), 0.02, True)
    block("wood", (0, 0.85, 0.5), (1.7, 0.8, 1.0), None, 0.05, OAK_D, 0, True)
    lid = [(1, 0, 0), Vector((0, 0.5, 0.87)), Vector((0, -0.87, 0.5))]
    block("wood", (0, 1.62, 0.0), (1.7, 0.3, 1.0), lid, 0.1, OAK_D)
    for x in (-0.6, 0, 0.6):
        block("copper", (x, 0.86, 0.5), (0.14, 0.86, 1.06), None, 0.02, (0.95, 0.80, 0.50))
        block("copper", (x, 1.62, 0.0), (0.14, 0.36, 1.06), lid, 0.02, (0.95, 0.80, 0.50))
    for i in range(46):  # coins and bars
        a, q = rng.uniform(0, math.tau), 0.35 + 1.5 * math.sqrt(rng.random())
        inside = i < 16
        x, z = (rng.uniform(-0.65, 0.65), rng.uniform(0.15, 0.85)) if inside else (math.cos(a) * q, 0.9 + abs(math.sin(a)) * q * 0.55)
        lathe("amber", (x, (1.24 if inside else 0.46) + rng.uniform(0, 0.05), z), [(0.11, 0), (0.11, 0.05), (0.02, 0.06)], 6)
    for x, z in ((-1.5, 0.3), (1.55, 0.2), (1.25, -0.4), (-1.2, -0.4)):
        lathe("clay", (x, 0.42, z), [(0.16, 0), (0.32, 0.35), (0.26, 0.7), (0.13, 0.82), (0.18, 0.95)], 9, jit((0.62, 0.42, 0.28), 0.1))


def vault():
    way = 281  # line of the gate and the grand stair
    d0, d1 = 134.0, 410.0  # the terraces reach round the north, from here to there
    side = 187.0  # top of the small stair between the terraces
    caved = lambda d, r: off(d, 246) < 7.5 and r < 51  # noqa: E731  # hole in the upper terrace
    # Upper terrace, middle terrace, the two flooded floors
    flags((45.2, 48.0, 50.8, 53.6), A, d0, d1, caved)
    flags((35.2, 38.0, 40.8), B, d0, d1, lambda d, r: off(d, way) < 5 and r > 40)
    flags((25.6, 28.4, 31.2), C, 0, 360, lambda d, r: False, 0.25, GREY)
    flags((34.0, 36.8, 39.6, 42.4), C, 60, 124, lambda d, r: rng.random() < 0.35, 0.3, GREY)
    flags((3, 6, 9, 12, 15, 18, 21), D, 0, 360, lambda d, r: math.dist(vr(d, r), vr(95, 13)) < 4.6 or (off(d, way) < 25 and r < 8), 0.25, GREY)
    drum(43.0, B, A, d0, d1, lambda d: off(d, way) < 6.0 or off(d, 246) < 7.5 or off(d, side) < 3.2)
    drum(33.0, C, B, d0, d1, lambda d: off(d, way) < 21 or off(d, 163) < 3.6 or off(d, 27) < 3.6, lit=(2, 14, 22, 30))
    drum(24.0, D, C, 0, 360, lambda d: off(d, 207) < 7.5 or off(d, 345) < 7.5 or off(d, way) < 12, parapet=0.25, lit=(4, 12, 20, 28))
    # Broken ends of the terraces
    for d, s in ((d0, -1), (d1, 1)):
        for r0, r1, y0, y1 in ((33, 43, C, B), (43, 54, C, A)):
            for k in range(3):
                e0, e1 = r0 + (r1 - r0) * k / 3, r0 + (r1 - r0) * (k + 1) / 3
                p, q = vr(d, e0), vr(d, e1)
                wall(p, q, y0 - 0.5, y1 - rng.uniform(0, 1.6), 1.6, 1.3, GREY, False, 0.0)
        for i in range(12):
            x, z = vr(d + s * rng.uniform(2, 12), rng.uniform(30, 53))
            e = rng.uniform(0.9, 2.4)
            boulder("ve%d_%d" % (int(d), i), (x, max(gy(x, z), C) + e * 0.2, z), (e * 1.2, e * 0.8, e), int(d) + i, 2, True, "ridge")
            x, z = vr(d + s * rng.uniform(1, 9), rng.uniform(33, 52))
            block("stone", (x, C + rng.uniform(0.3, 1.2), z), (rng.uniform(1.2, 2.4), 1.0, 1.1), yaw_axes(rng.uniform(0, 180)), 0.1, moss_jit(GREY, share=0.3), 0.06, True)
    for i in range(9):  # rubble in the hole of the upper terrace
        x, z = vr(246 + rng.uniform(-6, 6), rng.uniform(41.5, 49.5))
        e = rng.uniform(0.8, 1.9)
        boulder("vh%d" % i, (x, B + e * 0.35, z), (e * 1.1, e * 0.8, e), 40 + i, 2, True, "ridge")
    for x_, r_ in ((240, 44.6), (252, 45.0)):
        q = vr(x_, r_)
        fallen(q[0], B + 0.6, q[1], x_ * 3, 3.0, 0.7)
    # Bastion with the gate, stairs behind it up to the doors and before it down into the water
    x, z = vr(way, 30.2)
    with at((x, 0, z), -90 - way):
        gridbox("flag", (-9.4, D - 0.5, -4.2), (9.4, B + 0.05, 4.2), 2.2, GREY, 0, True)
        for q in (-1, 1):
            for zz in (-3.2, 0.6, 4.1):
                block("stone", (q * 9.3, (D + B) / 2, zz), (1.3, B - D + 0.8, 1.3), None, 0.12, moss_jit(GREY_D, 0.05, 0.2), 0.03)
            pointed(q * 9.42, C + 0.1, -1.2, 90 * q, 1.9, 3.6, "dark", 0.4, False)
        for i in range(7):
            for j in range(3):
                block("stone", (-7.56 + i * 2.52, B + 0.12, -2.8 + j * 2.8), (2.44, 0.4, 2.72), None, 0.05, moss_jit(PALE_G, share=0.14), 0.03)
        with at((0, B + 0.3, 0.6), 0):
            old_gate(1.42)
    steps(vr(way, 7.5), vr(way, 25.4), D + 0.1, B + 0.25, 11.0)
    for i in range(5):
        r_ = 11.5 + i * 3.3
        x, z = vr(way, r_)
        top = D + (B - D) * (r_ - 7.5) / 17.9 - 1.6
        if top > D:
            block("stone", (x, (D + top) / 2 - 0.3, z), (2.65, top - D + 0.6, 11.4), yaw_axes(-way), 0.05, moss_jit(GREY_D, 0.05, 0.2), 0.02, True)
    steps(vr(way, 34.4), vr(way, 43.6), B + 0.25, A + 0.25, 6.4)
    q = vr(way, 44.6)
    block("flag", (q[0], A - 0.05, q[1]), (2.4, 0.6, 8.6), yaw_axes(-way), 0, GREY, 0, True)
    # Small stairs along the walls
    round_stairs(41.2, side - 15.5, side - 1.5, B + 0.2, A + 0.25, 2.8, -1)
    q = vr(side + 0.6, 41.6)
    block("stone", (q[0], (A + B) / 2 - 0.1, q[1]), (3.6, A - B + 0.7, 3.4), yaw_axes(-side), 0.08, moss_jit(PALE_G, share=0.2), 0.02, True)
    for top, s in ((163, -1), (27, 1)):
        round_stairs(31.2, top + s * 18.5, top + s * 1.5, C + 0.2, B + 0.25, 2.8, -1)
        q = vr(top - s * 0.8, 31.7)
        block("stone", (q[0], (B + C) / 2 - 0.1, q[1]), (3.6, B - C + 0.7, 3.6), yaw_axes(-top), 0.08, moss_jit(PALE_G, share=0.2), 0.02, True)
    for d in (207, 345):
        steps(vr(d, 17.0), vr(d, 24.6), D + 0.15, C + 0.25, 5.4)
        q = vr(d, 25.4)
        block("flag", (q[0], C - 0.05, q[1]), (2.6, 0.6, 6.6), yaw_axes(-d), 0, GREY, 0, True)
    # Way in: stairs along the rock from the road in the north-east
    top = gy(*vr(322, 64)) + 0.1
    round_stairs(50.6, 350, 325, A + 0.2, top, 4.0, -1)
    q = [vr(325.5, 48.4), vr(325.5, 53), vr(327, 62), vr(317.5, 62), vr(318.5, 48.4)]
    floor("flag", q if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(q, q[1:] + q[:1])) > 0 else q[::-1], top, 2.0, GREY, 1.4, 2.0)
    for d in (319.5, 324):
        x, z = vr(d, 49.2)
        block("stone", (x, (A + top) / 2 - 0.8, z), (2.0, top - A - 0.6, 2.0), yaw_axes(-d), 0.1, moss_jit(GREY_D, 0.05, 0.2), 0.03)
        pillar(*(vr(d, 48.8)[0], top, vr(d, 48.8)[1]), 0.45, 1.5)
    # Doors in the rock
    for d, hw, _ in vland.VAULT_BAYS:
        great_hall(d) if hw > 6 else cave_door(d)
    # Columns on the terraces: a little frame in the west, broken ones between
    P = [vr(d, r) for d, r in ((221, 36.4), (229, 36.4), (229, 40.4), (221, 40.4))]
    for x, z in P:
        pillar(x, B + 0.3, z, 0.62, 4.6)
    for a, b in ((P[0], P[1]), (P[1], P[2]), (P[3], P[0])):
        m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        yaw = -math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
        with at((m[0], B + 0.3, m[1]), yaw):
            L = math.dist(a, b) + 1.7
            block("stone", (0, 5.6, 0), (L, 0.95, 1.3), None, 0.1, moss_jit(PALE_G, share=0.3), 0.04)
            key_frieze(-L / 2 + 0.2, L / 2 - 0.2, 5.32, 0.55, 0.67, 0.1)
            key_frieze(-L / 2 + 0.2, L / 2 - 0.2, 5.32, 0.55, -0.67, 0.1)
    for d, r, y, h in ((204, 47.5, A, 4.6), (238, 49.5, A, 3.2), (265, 47, A, 2.0), (306, 47, A, 3.4), (310, 38, B, 3.0), (262, 37.5, B, 1.6), (150, 48, A, 2.4), (345, 38, B, 4.2), (20, 47, A, 1.8)):
        x, z = vr(d, r)
        pillar(x, y + 0.25, z, 0.62, h, True)
    for d, r, y, yaw in ((254, 38.5, B, 20), (268, 40, B, 75), (214, 38, B, 130), (320, 37, B, 60), (144, 38, B, 15), (174, 48, A, 100), (38, 47, A, 40)):
        x, z = vr(d, r)
        fallen(x, y + 0.3, z, yaw, rng.uniform(2.6, 4.0), 0.62)
    for d, r in ((20, 30), (68, 32), (118, 33), (140, 28), (185, 28.5), (235, 28.5), (318, 28.5), (95, 38), (50, 28)):  # out of the water
        x, z = vr(d, r)
        pillar(x, C + 0.2, z, 0.95, rng.choice((1.6, 4.2, 5.0, 6.2)), True)
    for d, r in ((60, 14), (150, 15), (240, 17), (10, 17), (180, 10)):
        x, z = vr(d, r)
        pillar(x, D + 0.2, z, 1.0, rng.choice((2.4, 4.0, 8.0)), True)
    for d, r, y, yaw in ((120, 14, D, 30), (30, 13, D, 120), (170, 19, D, 70), (100, 30, C, 10), (80, 36, C, 60)):
        x, z = vr(d, r)
        fallen(x, y + 0.3, z, yaw, 4.2, 0.95)
    # Broken well full of crystals, and crystals on both floors
    wx, wz = vr(95, 13)
    for i in range(13):
        a = 360 * i / 13
        x, z = vr(a, 4.6, (wx, wz))
        block("stone", (x, D + 0.6 + rng.uniform(-.3, .5), z), (1.4, 1.5, 2.2), yaw_axes(-a + rng.uniform(-14, 14)), 0.12, moss_jit(GREY, share=0.3), 0.05, True)
    crystals(wx, wz, 2.3, D, 9)
    LANTERNS.append(Vector((wx, D + 4, wz)))
    for i, (d, r, y, s) in enumerate(((225, 29, C, 1.2), (330, 30, C, 1.4), (8, 28, C, 1.7), (200, 29, C, 1.0), (130, 29, C, 1.2), (70, 30, C, 1.0), (160, 20, D, 1.5), (40, 19, D, 1.3), (260, 14, D, 1.2), (310, 15, D, 1.4), (110, 44, C, 1.3))):
        x, z = vr(d, r)
        crystals(x, z, s, y + 0.1, 6, 0.5, False)
        if i in (0, 2, 4, 6, 8):
            LANTERNS.append(Vector((x, y + 2.4, z)))
    # Roots that hang over the rim, trees above them
    for i, d in enumerate((144, 160, 178, 186, 206, 222, 224, 243, 249, 268, 274, 306, 312, 336, 344, 8, 20, 24, 42, 50, 62, 122)):
        near_bay = min(off(d, b[0]) for b in vland.VAULT_BAYS) < 7
        end = A + rng.uniform(4.2, 6) if near_bay else rng.uniform(A + 0.3, -1)
        for k in range(rng.choice((2, 3))):
            a = d + rng.uniform(-3, 3)
            P = [(*vr(a, 68), 5.0), (*vr(a, 63), 6.2), (*vr(a + rng.uniform(-1, 1), 57.5), 6.1), (*vr(a + rng.uniform(-2, 2), 52.8), 4.0), (*vr(a + rng.uniform(-2, 2), 51.8), 1.4)]
            y = -1.0
            while y > end:
                P.append((*vr(a + rng.uniform(-3, 3), 51.6 + rng.uniform(-.5, .6)), y))
                y -= rng.uniform(1.6, 2.4)
            roots([(p[0], p[2], p[1]) for p in P], rng.uniform(0.28, 0.55), 0.05)
    for d, s in ((144, 1.0), (180, 1.2), (222, 1.2), (246, 1.0), (271, 1.2), (308, 1.2), (340, 1.0), (15, 1.2), (44, 1.0), (62, 0.9), (124, 0.9)):
        x, z = vr(d, 72 + d % 5)
        plant("gianta" if d % 4 else "giantb", x, z, s)
    n = 0
    while n < 46:  # the wood closes round the pit
        d, r_ = rng.uniform(0, 360), rng.uniform(62, 112)
        x, z = rot(d, r_)
        wx_, wz_ = np.array([x + vland.CENTRES["sunken_vault"][0]]), np.array([z + vland.CENTRES["sunken_vault"][1]])
        if off(d, 92) < 34 and r_ < 90 or vland.road_mask(wx_, wz_, 6.0)[0] > 0.02 or vland.vault_bay(wx_, wz_, 5.0)[0] > 0.01 or vland.water_sd(wx_, wz_)[0] > -7 or abs(wx_[0]) > 712:
            n += 0.2
            continue
        if all(math.hypot(x - p[1] + bm.C[0], z - p[2] + bm.C[1]) > 10.5 for p in PLANTS[-140:] if p[0].startswith(("giant", "tree"))):
            plant(rng.choice(("gianta", "giantb", "gianta", "tree", "treeb")), x, z, rng.choice((0.9, 1.0, 1.2)))
        n += 1
    # Camps on the southern rim
    for (x, z, yaw, cloth) in ((-27, 49, 20, "cloth_ochre"), (21, 53, -20, "cloth_ochre"), (41, 42, -45, "cloth_rust")):
        y = gy(x, z)
        with at((x, y, z), yaw):
            awning([(-3, 0.1, -2.6), (3, 0.1, -2.6), (-3, 3.0, 0), (3, 3.0, 0)], cloth, 0.2, 5, 5, 0.01)
            awning([(-3, 3.0, 0), (3, 3.0, 0), (-3.2, 1.9, 2.8), (3.2, 1.9, 2.8)], cloth, 0.2, 5, 4)
            for sx in (-1, 1):
                beam("wood", (sx * 3, 0, 0), (sx * 3, 3.1, 0), 0.13, tint=OAK_D, col=True)
                beam("wood", (sx * 3.2, 0, 2.8), (sx * 3.2, 2.0, 2.8), 0.12, tint=OAK_D, col=True)
            crate(-1.8, 0, -0.6, 0.9, 10)
            crate(1.4, 0, -0.9, 0.7, 30)
            barrel(2.2, 0, 0.6)
    fire(7, 55)
    for x, z in ((-17, 54), (-5, 54)):  # cages
        y = gy(x, z)
        for lv in (0.1, 1.9):
            block("metal", (x, y + lv, z), (1.9, 0.16, 1.9), None, 0.02, kit.IRON)
        for i in range(5):
            for s in (-1, 1):
                beam("metal", (x - 0.85 + i * 0.42, y, z + s * 0.88), (x - 0.85 + i * 0.42, y + 1.9, z + s * 0.88), 0.06, tint=kit.IRON, bevel=0)
                beam("metal", (x + s * 0.88, y, z - 0.85 + i * 0.42), (x + s * 0.88, y + 1.9, z - 0.85 + i * 0.42), 0.06, tint=kit.IRON, bevel=0)
        block(None, (x, y + 1, z), (1.9, 2, 1.9), col=True)
    from places_wild import wood_crane
    wood_crane(-10, gy(-10, 52.0), 52.0, 80)
    for i in range(150):
        d = rng.uniform(0, 360)
        if off(d, 322) > 9 and off(d, 92) > (28 if i < 110 else 0):
            x, z = vr(d, rng.uniform(60, 82) if off(d, 92) > 28 else rng.uniform(59, 65))
            if vland.vault_bay(np.array([x + vland.CENTRES["sunken_vault"][0]]), np.array([z + vland.CENTRES["sunken_vault"][1]]), 4.0)[0] < 0.01:
                plant(rng.choice(("shrub", "shrub", "shrub", "rocks_b")), x, z, rng.uniform(0.6, 1.2))
    for d, r in ((292, 51), (292, 56), (258, 49), (232, 49), (196, 49), (357, 49), (32, 49), (287, 53), (298, 54)):  # on the roofs of the bays
        x, z = rot(d + rng.uniform(-2, 2), r)
        plant("shrub", x, z, rng.uniform(0.7, 1.1), y=6.4 if off(d, 292) < 8 else 5.6)


# ---------------------------------------------------------------- hidden meditation place (old concept picture)
def rail_posts(pts, h=1.0, gap=1.9):
    """Sturdy railing of the walk: square posts with caps, two flat rails."""
    pts = [Vector(p) for p in pts]
    for a, b in zip(pts, pts[1:]):
        n = max(1, round((b - a).length / gap))
        for k in range(n + 1):
            p = a.lerp(b, k / n)
            block("wood", p + UP * (h / 2 - 0.15), (0.26, h + 0.5, 0.26), None, 0.03, jit(OAK, 0.12), 0.01)
            block("wood", p + UP * (h + 0.13), (0.34, 0.09, 0.34), None, 0.02, jit(OAK_D, 0.1))
        for hh in (h * 0.86, h * 0.45):
            beam("wood", a + UP * hh, b + UP * hh, 0.09, 0.17, jit(OAK, 0.14), 0.02)
        d = (b - a).normalized()
        s = d.cross(UP).normalized()
        block(None, (a + b) / 2 + UP * 0.55, ((b - a).length, 1.1, 0.2), [d, s.cross(d), s], col=True)


def plank_deck(pts, y, along, rails=(), posts=()):
    """Deck over a convex outline (x, z): planks across the direction 'along' (degrees), edge beams, legs with braces."""
    P = np.array(pts, float)
    m = P.mean(0)
    d = np.array(rot(along, 1.0))
    s = np.array([-d[1], d[0]])
    q = np.stack([(P - m) @ d, (P - m) @ s], 1)
    n = round((q[:, 0].max() - q[:, 0].min()) / 0.42)
    for i in range(n):
        u = q[:, 0].min() + (i + 0.5) * (q[:, 0].max() - q[:, 0].min()) / n
        cut = []
        for a, b in zip(q, np.roll(q, -1, 0)):
            if (a[0] - u) * (b[0] - u) < 0:
                cut.append(a[1] + (b[1] - a[1]) * (u - a[0]) / (b[0] - a[0]))
        if len(cut) == 2 and abs(cut[0] - cut[1]) > 0.1:
            lo, hi = min(cut) - rng.uniform(0.02, 0.16), max(cut) + rng.uniform(0.02, 0.16)
            c = m + d * u + s * (lo + hi) / 2
            block("wood", (c[0], y - 0.07 + rng.uniform(-.012, .012), c[1]), (hi - lo, 0.13, (q[:, 0].max() - q[:, 0].min()) / n - 0.035), [(s[0], 0, s[1]), (0, 1, 0), (-d[0], 0, -d[1])], 0.015, jit(OAK, 0.18))
    ccw = [tuple(p) for p in pts]
    if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(ccw, ccw[1:] + ccw[:1])) < 0:
        ccw = ccw[::-1]
    n = len(ccw)
    v = [(p[0], y, p[1]) for p in ccw] + [(p[0], y - 0.45, p[1]) for p in ccw]
    COL.add(v, [tuple(reversed(range(n))), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)], (1, 1, 1))
    for a, b in zip(pts, pts[1:] + pts[:1]):
        beam("wood", (a[0], y - 0.30, a[1]), (b[0], y - 0.30, b[1]), 0.24, 0.34, jit(OAK_D, 0.1), 0.02)
    for x, z in posts:
        g = gy(x, z) - 0.6
        beam("wood", (x, g, z), (x, y - 0.12, z), 0.36, tint=jit(OAK_D, 0.12), bevel=0.03, col=True)
        t = Vector((m[0] - x, 0, m[1] - z)).normalized()
        if y - g > 2.0:
            beam("wood", Vector((x, y - 1.7, z)), Vector((x, y - 0.4, z)) + t * 1.3, 0.2, tint=OAK_D, bevel=0.02)
            u = Vector((-t.z, 0, t.x))
            beam("wood", Vector((x, y - 1.5, z)), Vector((x, y - 0.4, z)) + u * 1.0, 0.17, tint=OAK_D, bevel=0.02)
    for run in rails:
        rail_posts([(x, y, z) for x, z in run])


def plank_stairs(a, b, y0, y1, width, rails=(True, True)):
    """Open wooden stairs from a (foot) to b (top): thick treads on two cheeks."""
    d, out = seg_axes(a, b)
    L = math.dist(a, b)
    n = max(3, round(abs(y1 - y0) / 0.29))
    P, Q = Vector((a[0], y0, a[1])), Vector((b[0], y1, b[1]))
    for i in range(n):
        p = P.lerp(Q, (i + 0.5) / n)
        p.y = y0 + (y1 - y0) * (i + 1) / n - 0.07
        block("wood", p, (width, 0.13, L / n + 0.08), [out, (0, 1, 0), -Vector(d)], 0.02, jit(OAK, 0.18))
    sl = Q - P
    sd = sl.normalized()
    up = Vector(out).cross(sd)
    up = up if up.y > 0 else -up
    block(None, (P + Q) / 2 - up * 0.25, (sl.length + 0.15, 0.5, width), [sd, up, out], col=True)
    for s, on in zip((-1, 1), rails):
        o = Vector(out) * s * (width / 2 - 0.02)
        beam("wood", P + o - UP * 0.22, Q + o - UP * 0.22, 0.14, 0.42, jit(OAK_D, 0.1), 0.02)
        if on:
            rail_posts([P + o, Q + o], gap=2.2)


def hanging_lamp(x, y, z, yaw, h=3.6, light=True):
    """Heavy lamp post of the picture: post, arm with two braces, an iron lantern on a chain."""
    d = Vector(tuple(rot(-yaw, 1.0))[:1] + (0,) + tuple(rot(-yaw, 1.0))[1:])
    b = Vector((x, y, z))
    block("wood", b + UP * (h / 2 - 0.3), (0.32, h + 0.6, 0.32), yaw_axes(yaw), 0.04, jit(OAK_D, 0.1), 0.01, True)
    block("wood", b + UP * (h - 0.25) + d * 0.55, (2.0, 0.26, 0.26), yaw_axes(yaw), 0.04, jit(OAK, 0.1), 0.01)
    beam("wood", b + UP * (h - 1.1), b + UP * (h - 0.35) + d * 0.8, 0.15, tint=OAK_D, bevel=0.02)
    p = b + UP * (h - 0.38) + d * 1.25
    beam("metal", p, p - UP * 0.35, 0.05, tint=kit.IRON, bevel=0)
    p = p - UP * 0.35
    lathe("metal", p - UP * 0.42, [(0.40, 0), (0.37, 0.07), (0.12, 0.30), (0.05, 0.42)], 6, kit.IRON)
    lathe("glow", p - UP * 1.05, [(0.20, 0), (0.27, 0.63)], 6)
    lathe("metal", p - UP * 1.15, [(0.16, 0), (0.28, 0.05), (0.26, 0.13)], 6, kit.IRON)
    for i in range(6):
        a = math.tau * i / 6
        o = Vector((math.cos(a), 0, math.sin(a)))
        beam("metal", p + o * 0.24 - UP * 1.05, p + o * 0.31 - UP * 0.40, 0.045, tint=kit.IRON, bevel=0)
    if light:
        LANTERNS.append(p - UP * 0.8)


def trough(x, y, z, yaw, L=1.9):
    """Wooden flower box with soil, a fern and flowers."""
    ax = yaw_axes(yaw)
    c = np.array([x, y, z])
    for s in (-1, 1):
        for k in range(2):
            block("wood", c + np.array([0, 0.14 + k * 0.23, s * 0.27]) @ ax, (L, 0.21, 0.07), ax, 0.015, jit(OAK, 0.15))
        block("wood", c + np.array([s * (L / 2 - 0.04), 0.25, 0]) @ ax, (0.08, 0.5, 0.60), ax, 0.015, jit(OAK_D, 0.12))
    block("clay", c + np.array([0, 0.33, 0]) @ ax, (L - 0.12, 0.16, 0.5), ax, 0.04, (0.30, 0.22, 0.15))
    block(None, c + np.array([0, 0.3, 0]) @ ax, (L, 0.6, 0.62), ax, col=True)
    n = max(3, round(L / 0.42))
    for i in range(n):
        p = c + np.array([(i + 0.5 - n / 2) * (L - 0.3) / n, 0, rng.uniform(-.08, .08)]) @ ax
        plant(("potbells", "potfern", "potbells")[i % 3], p[0], p[2], rng.uniform(0.42, 0.58) if i % 3 == 1 else rng.uniform(0.9, 1.25), y=y + 0.38)
    e = c + np.array([0, 0.40, 0.33]) @ ax
    creeper(e[0], e[1] + 0.06, e[2], yaw, L * 0.7, 0.5)


def overgrown(pts, y, n):
    """Moss and ferns along the edge of a deck: (x, z) points, always outside the way."""
    for a, b in zip(pts, pts[1:]):
        a, b = np.array(a), np.array(b)
        for i in range(n):
            p = a + (b - a) * (i + rng.uniform(0.15, 0.85)) / n
            cushion(p[0], y + 0.10, p[1], rng.uniform(0.18, 0.38), 0.4)
            if i % 2 == 0:
                plant("potfern", p[0], p[1], rng.uniform(0.35, 0.55), y=y + 0.02)
        L = math.dist(a, b)
        yaw = -math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
        m = max(1, round(L / 2.4))
        for i in range(m):
            p = a + (b - a) * (i + rng.uniform(0.3, 0.7)) / m
            creeper(p[0], y - 0.02, p[1], yaw, rng.uniform(0.9, 1.6), rng.uniform(0.6, 1.1), out=0.12)


def vista():
    y = 4.0
    gx, gz, G = -34.0, 0.0, 6.5  # the gate and the level of its shelf
    with at((gx, G, gz), 0):
        old_gate(0.86)
        # Stepped walls: high and long in the west, coming down in steps towards the walk in the east
        x = -5.2
        for w, h in ((2.6, 5.0), (2.4, 4.4), (2.6, 4.8), (3.2, 4.0), (3.4, 3.4)):
            wall((x - w, -0.2), (x, -0.2), -0.8, h, 1.7, 1.05, GREY, False, 0.0)
            block("stone", (x - w / 2, h + 0.12, -0.2), (w - 0.1, 0.5, 2.0), None, 0.12, moss_jit(PALE_G, share=0.6), 0.05)
            cushion(x - w / 2 + rng.uniform(-.6, .6), h + 0.42, rng.uniform(-.5, .4), rng.uniform(0.5, 0.9))
            x -= w
        x = 5.0
        for w, h in ((1.7, 4.3), (1.5, 3.3), (1.5, 2.4), (1.6, 1.5)):
            wall((x, -0.2), (x + w, -0.2), -1.4, h, 1.7, 1.05, GREY, False, 0.0)
            block("stone", (x + w / 2, h + 0.10, -0.2), (w - 0.08, 0.42, 1.95), None, 0.12, moss_jit(PALE_G, share=0.5), 0.05)
            cushion(x + w / 2, h + 0.35, rng.uniform(-.4, .4), rng.uniform(0.4, 0.7))
            x += w
        for i in range(-3, 4):  # paving through the gate
            for j in range(-3, 6):
                if abs(i) < 3 or rng.random() < 0.5:
                    block("stone", (i * 1.32 + (j % 2) * 0.5, -0.02 + rng.uniform(-.03, .03), j * 1.18), (1.26, 0.3, 1.12), yaw_axes(rng.uniform(-3, 3)), 0.06, moss_jit(PALE_G if rng.random() < 0.6 else GREY, 0.09, 0.2), 0.04)
        for x, z, s in ((-6.4, 1.9, 0.9), (-7.8, 2.6, 0.6), (5.0, 2.2, 0.7), (-3.4, -3.0, 0.8)):
            block("stone", (x, s * 0.3, z), (s * 1.5, s, s), yaw_axes(rng.uniform(0, 90)), 0.12, moss_jit(GREY, share=0.4), 0.06, True)
    # Walk: a long deck past the gate, stairs up to the lookout beside the tree, stairs down to the rock
    H = G + 0.45
    deck_ = [(-42.0, 9.8), (-40.6, 13.0), (-33.4, 11.0), (-26.0, 8.4), (-25.2, 4.6), (-33.0, 6.9)]
    plank_deck(deck_, H, 20, rails=[deck_[1:4], [deck_[0], (-36.8, 8.2)]], posts=[deck_[1], deck_[2], deck_[3], deck_[4], (-29.6, 9.8), (-37.0, 12.0), (-29.2, 5.9)])
    plank_stairs((-46.2, 12.8), (-41.4, 11.4), gy(-46.2, 12.8), H, 2.6, (False, False))
    lk = [(-25.6, 0.9), (-20.4, 2.2), (-19.4, -2.4), (-24.6, -3.7)]
    plank_deck(lk, H + 2.5, 14, rails=[[lk[1], lk[2], lk[3], lk[0]], [lk[1], (-22.4, 1.7)]], posts=lk + [(-23.0, 1.5), (-20.0, 0)])
    plank_stairs((-27.4, 5.0), (-24.4, 1.4), H, H + 2.5, 2.4)
    lw = [(-22.6, 6.4), (-23.0, 9.6), (-19.6, 10.4), (-19.2, 7.0)]
    plank_deck(lw, H - 1.5, 10, rails=[[lw[1], lw[2]], [lw[0], lw[3]]], posts=lw)
    plank_stairs((-22.7, 8.0), (-25.7, 6.6), H - 1.5, H, 2.2)
    plank_stairs((-16.2, 9.4), (-19.4, 8.7), y + 0.1, H - 1.5, 2.2)
    for x, z, yy, yaw in ((-41.6, 8.4, G, 0), (-28.2, 3.4, G - 0.8, 25), (-20.0, 1.9, H + 2.5, 200)):
        hanging_lamp(x, yy, z, yaw)
    lamp_shrine(-45.5, G, 4.0, 0.9)
    # Round pool in a paved ring, a low wall round the rock, stairs up to the great crystals
    px, pz = -2.5, 3.0
    face = -28  # the crystals stand in this direction from the pool
    for r0, t in ((6.1, PALE_G), (7.5, GREY), (8.9, PALE_G), (10.4, GREY)):
        n = round(math.tau * r0 / 1.15)
        for i in range(n):
            a = 360 * i / n
            x, z = rot(a, r0, (px, pz))
            if r0 > 10 and (rng.random() < 0.45 or math.hypot(x, z) > 14):
                continue
            block("stone", (x, y + (0.35 if r0 < 7 else 0.05), z), (1.32, 0.9 if r0 < 7 else 0.36, math.tau * r0 / n - 0.05), yaw_axes(-a), 0.07, moss_jit(t, 0.08, 0.2), 0.03)
    lathe(None, (px, y - 0.4, pz), [(6.7, 0), (6.7, 1.2), (5.4, 1.2), (5.4, 0.45)], 24, col=True)
    n = 28
    v = [(px, y + 0.55, pz)] + [(px + math.cos(math.tau * i / n) * r, y + 0.55, pz + math.sin(math.tau * i / n) * r) for r in (2.8, 5.5) for i in range(n)]
    bk("pool").add(v, [(0, 1 + (i + 1) % n, 1 + i) for i in range(n)] + [(1 + i, 1 + (i + 1) % n, 1 + n + (i + 1) % n, 1 + n + i) for i in range(n)], (0.02, 0.5, 0.5))
    pad = Vector((42.0, 7.2, 20.0))
    pd = math.degrees(math.atan2(pad.z, pad.x))
    for i in range(24):
        a = 15 * i
        if off(a, 152) < 14 or off(a, face) < 24 or off(a, pd) < 9:
            continue
        p, q = rot(a - 7.6, 16.6), rot(a + 7.6, 16.6)
        h = 1.2 if i % 3 else 2.0
        wall(p, q, y - 0.8, y + h, 1.1, 0.72, GREY, True, 0.0)
        if i % 3 == 0:
            m = rot(a, 16.6)
            cushion(m[0], y + h + 0.35, m[1], 0.7)
    for a, s in ((282, 1.35), (-5, 1.35), (60, 1.1), (196, 0.95)):  # shrines on small stepped feet
        x, z = rot(a, 12.8)
        ax = yaw_axes(-90 - math.degrees(math.atan2(z - pz, x - px)))
        for k in range(3):
            block("stone", (np.array([x, y + 0.15 + k * 0.28, z]) + np.array([0, 0, 1.9 - k * 0.55]) @ ax), (2.4, 0.32, 0.7), ax, 0.05, moss_jit(PALE_G, share=0.2), 0.02, True)
        block("stone", (x, y + 0.45, z), (2.7, 0.95, 2.5), ax, 0.1, moss_jit(GREY, share=0.3), 0.03, True)
        lamp_shrine(x, y + 0.9, z, s)
    for a in (75, 110):  # carved boundary stones
        x, z = rot(a, 15.0)
        with at((x, y, z), 90 - a + 180):
            for k, (w, h) in enumerate(((2.2, 0.8), (1.8, 1.5), (2.1, 0.5))):
                block("stone", (0, (0.3, 1.45, 2.5)[k], 0), (w, h, w * 0.85), None, 0.12, moss_jit(GREY if k else GREY_D, share=0.4), 0.04, True)
            curl(0, 1.45, 0.45, 0.80, 0.13)
            curl(0, 1.45, 0.45, -0.80, 0.13)
            cushion(0, 2.8, 0, 0.9, 0.6)
    f = Vector((*rot(face, 1.0)[:1], 0, rot(face, 1.0)[1]))
    s_ = Vector((-f.z, 0, f.x))
    o = Vector((px, 0, pz))
    a, b = o + f * 7.4, o + f * 11.6
    steps((a.x, a.z), (b.x, b.z), y + 0.1, y + 2.1, 4.0)
    c = o + f * 15.2
    for i in range(11):
        t = 33 * i
        x, z = rot(t, 3.7, (c.x, c.z))
        if (Vector((x, 0, z)) - c).normalized().dot(f) > -0.75:
            boulder("vi%d" % i, (x, y + 0.9, z), (2.3, 2.2 + (i % 3) * 1.0, 2.1), 500 + i, 2, True, "moss")
    boulder("vi_mid", (c.x, y + 0.6, c.z), (3.6, 2.0, 3.6), 520, 2, True, "moss")
    q = c + s_ * 1.7 + f * 0.6
    tube("crystal", (q.x, y + 0.5, q.z), (q.x + 0.5, y + 18.5, q.z - 0.4), [(1.6, 0), (2.1, 0.25), (1.85, 0.66), (0.03, 1)], 7, (0.62, 1.0, 0.82), True)
    q = c - s_ * 2.3
    tube("crystal", (q.x, y + 0.5, q.z), (q.x - 0.8, y + 12.5, q.z + 0.3), [(1.2, 0), (1.55, 0.25), (1.35, 0.64), (0.03, 1)], 7, (0.70, 1.0, 0.80), True)
    for k, (u, w, s) in enumerate(((-1.5, 4.3, 1.5), (-1.2, -4.8, 1.2), (-2.6, 2.6, 0.8), (-2.4, -3.2, 0.7))):
        q = c + f * u + s_ * w
        crystals(q.x, q.z, s, y + 1.2, 5, 0.4, False)
    LANTERNS.append(Vector((o + f * 9)) + UP * (y + 5))
    # Small landing deck on the far side of the chasm, with a hanging bridge
    cx, dy, cz = pad
    for i in range(16):
        a0, a1 = math.radians(22.5 * i), math.radians(22.5 * (i + 1))
        v = [(cx, dy, cz), (cx + math.cos(a0) * 8, dy, cz + math.sin(a0) * 8), (cx + math.cos(a1) * 8, dy, cz + math.sin(a1) * 8)]
        v += [(p[0], dy - 0.5, p[2]) for p in v]
        bk("wood").add(v, [(0, 2, 1), (3, 4, 5), (1, 2, 5, 4)], jit(OAK, 0.10), [(p[0], p[2]) for p in v])
        COL.add(v, [(0, 2, 1), (3, 4, 5), (1, 2, 5, 4)], (1, 1, 1))
        if i % 2 == 0:
            q = rot(22.5 * i, 7.2, (cx, cz))
            beam("wood", (q[0], gy(*q) - 0.6, q[1]), (q[0], dy - 0.4, q[1]), 0.36, tint=OAK_D, bevel=0, col=True)
            q = rot(22.5 * i, 7.7, (cx, cz))
            lathe("red", (q[0], dy, q[1]), [(0.13, 0), (0.15, 0.2), (0.04, 0.32)], 6)
    e = Vector((54 - cx, 0, -8 - cz)).normalized()
    plank_stairs((cx + e.x * 13.2, cz + e.z * 13.2), (cx + e.x * 7.5, cz + e.z * 7.5), gy(cx + e.x * 13.2, cz + e.z * 13.2), dy, 2.6)
    u = Vector((pad.x, 0, pad.z)).normalized()
    rope_bridge(u * 17.6 + UP * (y + 0.15), pad - u * 7.8, 1.9, 0.8)
    for x, z, k, s in ((-26.6, -7.4, "gianta", 1.45), (-47, -15, "giantb", 1.2), (-60, 4, "gianta", 1.0), (12, -45, "gianta", 1.2), (36, -30, "giantb", 1.2), (58, 34, "gianta", 1.2), (22, 47, "gianta", 1.0), (-12, 46, "giantb", 1.2), (-38, 34, "giantb", 1.0), (-10, -44, "giantb", 1.2), (56, -28, "gianta", 1.0), (50, 44, "giantb", 1.2)):
        plant(k, x, z, s)
    for x, z, s in ((-43.5, 14.6, 0.8), (-38.5, 14.8, 0.7), (-31.5, 13.4, 0.9), (-24.0, 12.6, 0.7), (-44.6, 1.6, 0.7), (-26.4, -1.6, 0.8), (-22.0, -6.5, 1.0), (-37.6, -4.6, 0.9), (-30.0, -5.5, 0.7)):
        plant("shrub", x, z, s)
    for i in range(60):
        a = rng.uniform(0, 360)
        x, z = rot(a, rng.uniform(37, 50))
        if math.hypot(x - cx, z - cz) > 10 and off(a, 180) > 34 and off(a, -8) > 9:
            plant(rng.choice(("shrub", "shrub", "rocks_b")), x, z, rng.uniform(0.6, 1.2))
    for i in range(9):  # roots of the great tree down into the hollow
        a = rng.uniform(-40, 130)
        p = rot(a, 3.0, (-26.6, -7.4))
        q = rot(a, 6.4, (-26.6, -7.4))
        e = rot(a + rng.uniform(-14, 14), 10.5, (-26.6, -7.4))
        roots([(p[0], 9.0, p[1]), (q[0], gy(*q) + 1.6, q[1]), (e[0], gy(*e) - 0.2, e[1]), (e[0] * 1.02, gy(*e) - 1.5, e[1])], 0.8, 0.2, 7)
    # Plants on the walk, at the railings so that the way stays free
    state = rng.getstate()
    rng.seed(41)
    yaw = lambda a, b: -math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))  # noqa: E731
    for a, b, t, d in ((deck_[1], deck_[2], 0.27, 0.62), (deck_[1], deck_[2], 0.78, 0.62), (deck_[2], deck_[3], 0.52, 0.62)):
        g = Vector((b[0] - a[0], 0, b[1] - a[1])).normalized()
        p = Vector((a[0], 0, a[1])).lerp(Vector((b[0], 0, b[1])), t) + Vector((g.z, 0, -g.x)) * d
        trough(p.x, H, p.z, yaw(a, b) + 180)
    trough(-19.95, H + 2.5, -0.4, yaw(lk[1], lk[2]), 1.5)
    overgrown(deck_[1:4], H, 4)
    overgrown([deck_[0], (-36.8, 8.2)], H, 3)
    overgrown([lw[1], lw[2]], H - 1.5, 2)
    overgrown([lk[1], lk[2]], H + 2.5, 2)
    for x, z in ((-25.9, 7.7), (-37.4, 8.9), (-40.3, 12.1)):  # bushes in pots at the corners
        lathe("clay", (x, H, z), [(0.22, 0), (0.34, 0.16), (0.36, 0.40), (0.31, 0.46), (0.0, 0.42)], 10, (0.58, 0.38, 0.28), col=True)
        plant("shrub", x, z, 0.36, y=H + 0.36)
    rng.setstate(state)
