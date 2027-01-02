# Landmarks of the outer regions. Every group is modelled around its region's centre (x, z local, y = world height).
# Things a player uses there are placed by scripts/worlds/kessara_terrain_builder.gd; keep their spots clear.
# Run: blender --background --factory-startup --python build_marks.py [-- draft]
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from city_core import *
import land

HM = land.height_grid()
CENTRES = dict(land.CENTRES, ne_bridge=(79, -137), gorge_wreck_mid=(584, 345))
PALE = (0.86, 0.69, 0.51)
HULL = (0.62, 0.56, 0.52)
RUSTY = (0.66, 0.42, 0.31)
DARKWOOD = (0.5, 0.42, 0.38)
C = (0, 0)


def gy(x, z):
    return float(land.sample(HM, C[0] + x, C[1] + z))


class region(group):
    def __init__(self, key):
        super().__init__("mark_" + key)
        self.key = key

    def __enter__(self):
        global C
        C = CENTRES[self.key]
        super().__enter__()

    def __exit__(self, *a):
        for i, p in enumerate(LANTERNS):  # lights travel with their region
            e = bpy.data.objects.new("mark_%s__light_%d" % (self.key, i), None)
            e.location = (p.x, -p.z, p.y)
            bpy.context.scene.collection.objects.link(e)
        LANTERNS.clear()
        super().__exit__(*a)


def tube(mat, a, b, prof, segs=12, tint=(1, 1, 1), col=False, miss=None):
    """Turned shape along any axis. prof: (radius, 0..1 along a-b). miss(i, j): leave that panel out."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = d.cross(Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))).normalized()
    w = d.cross(u)
    vs, uv, fs = [], [], []
    for r, t in prof:
        for i in range(segs):
            q = math.tau * i / segs
            vs.append(a.lerp(b, t) + (u * math.cos(q) + w * math.sin(q)) * r)
            uv.append((q * prof[0][0], t * (b - a).length))
    for j in range(len(prof) - 1):
        for i in range(segs):
            if not (miss and miss(i, j)):
                k = (i + 1) % segs
                fs.append((j * segs + i, (j + 1) * segs + i, (j + 1) * segs + k, j * segs + k))
    n = (len(prof) - 1) * segs
    fs.append(tuple(range(segs)))
    fs.append(tuple(n + i for i in reversed(range(segs))))
    bk(mat).add(vs, fs, tint, uv)
    if col:
        COL.add(vs, fs, (1, 1, 1))


def crystal(x, z, s, y=None, n=5):
    y = gy(x, z) if y is None else y
    lathe("stone", (x, y - 0.2, z), [(0.9 * s, 0), (0.8 * s, 0.3 * s), (0.4 * s, 0.5 * s)], 7, STONE_D)
    for i in range(n):
        a = math.tau * i / n + rng.uniform(-.3, .3)
        lean = 0.0 if i == 0 else rng.uniform(0.25, 0.6)
        h = s * (2.4 if i == 0 else rng.uniform(0.9, 1.7))
        p = Vector((x + math.cos(a) * 0.35 * s * (i > 0), y + 0.1, z + math.sin(a) * 0.35 * s * (i > 0)))
        q = p + Vector((math.cos(a) * lean * h, h, math.sin(a) * lean * h))
        tube("crystal", p, q, [(0.10 * s, 0), (0.20 * s, 0.3), (0.16 * s, 0.75), (0.01, 1)], 6)


def column(x, z, r, h, broken=False, base=None):
    y = gy(x, z) if base is None else base
    n = max(2, int(h / 1.3))
    lathe("stone", (x, y - 0.5, z), [(r * 1.5, 0), (r * 1.45, 0.8), (r * 1.1, 0.95)], 12, STONE_D)
    for i in range(n):
        if broken and i == n - 1:
            break
        lathe("stone", (x + rng.uniform(-.05, .05), y + 0.4 + i * (h - 0.4) / n, z + rng.uniform(-.05, .05)), [(r * 0.97, 0), (r, 0.08), (r, (h - 0.4) / n - 0.1), (r * 0.97, (h - 0.4) / n - 0.02)], 12, jit(STONE, 0.08))
    if not broken:
        block("stone", (x, y + h + 0.2, z), (r * 3, 0.45, r * 3), yaw_axes(rng.uniform(-8, 8)), 0.08, jit(PALE), 0.03)
    lathe(None, (x, y, z), [(r * 1.1, -0.5), (r * 1.1, h)], 8, col=True)


def fence(pts):
    for a, b in zip(pts, pts[1:]):
        railing([a, b], [gy(*a), gy(*b)])


def fire(x, z):
    y = gy(x, z)
    for i in range(8):
        a = math.tau * i / 8
        block("stone", (x + math.cos(a) * 0.75, y + 0.12, z + math.sin(a) * 0.75), (0.5, 0.3, 0.34), yaw_axes(math.degrees(-a) + 90), 0.08, jit(STONE_D, 0.15), 0.03)
    lathe("glow", (x, y, z), [(0.4, 0.02), (0.3, 0.12), (0.05, 0.45)], 7)
    LANTERNS.append(Vector((x, y + 0.9, z)))


# ---------------------------------------------------------------- Whispering Sanctuary
def sanctuary():
    # Stepped stone seats on every rise of the bowl; open to the west where the road comes in.
    gaps = [(162, 13), (90, 10)]
    for k in range(5):
        r0, y0 = 21 + 7 * k - 1.2, -1.0 + 3 * k
        prof = [(r0, y0 - 1), (r0, y0 + 1.0), (r0 + 0.9, y0 + 1.0), (r0 + 0.9, y0 + 2.0), (r0 + 1.8, y0 + 2.0), (r0 + 1.8, y0 + 3.05), (r0 + 3.4, y0 + 3.05), (r0 + 3.6, y0 + 2.2)]
        n = 44 + 8 * k
        for i in range(n):
            deg = 360 * (i + 0.5) / n
            gap = any(abs((deg - g + 180) % 360 - 180) < w * 28 / (21 + 7 * k) + 1 for g, w in gaps) or (k > 1 and rng.random() < 0.10)
            t0, t1 = math.radians(360 * i / n + 0.12), math.radians(360 * (i + 1) / n - 0.12)
            tread = [(r0 + 3.3, y0 + 2.2), (r0 + 3.3, y0 + 3.0), (r0 + 7.1, y0 + 3.0), (r0 + 7.1, y0 + 2.2)]
            vs = [(r * math.cos(t), y, r * math.sin(t)) for r, y in tread for t in (t0 - 0.002, t1 + 0.002)]
            bk("stone").add(vs, [(2, 3, 5, 4), (0, 1, 3, 2)], jit((0.74, 0.55, 0.42), 0.05), [(v[0], v[2]) for v in vs])
            COL.add(vs, [(0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6), (0, 2, 4, 6), (1, 7, 5, 3)], (1, 1, 1))
            if gap:
                continue
            dr, dy = rng.uniform(-.12, .12), rng.uniform(-.06, .06)
            vs = [((r + dr) * math.cos(t), y + dy, (r + dr) * math.sin(t)) for r, y in prof for t in (t0, t1)]
            m = len(prof)
            fs = [(j * 2, j * 2 + 1, j * 2 + 3, j * 2 + 2) for j in range(m - 1)] + [tuple(j * 2 for j in range(m)), tuple(j * 2 + 1 for j in reversed(range(m))), (0, 2 * m - 2, 2 * m - 1, 1)]
            bk("stone").add(vs, fs, jit(PALE if rng.random() < 0.6 else STONE, 0.10), [(t, y) for r, y in prof for t in (t0 * r0, t1 * r0)])
            COL.add(vs, fs, (1, 1, 1))
    for g, w in gaps:  # processional stairs through the seats
        a = math.radians(g)
        d = (math.cos(a), math.sin(a))
        for k in range(5):
            r0 = 21 + 7 * k
            stairs((d[0] * (r0 - 2.6), d[1] * (r0 - 2.6)), (d[0] * (r0 + 2.4), d[1] * (r0 + 2.4)), -1.0 + 3 * k, 2.02 + 3 * k, 5.0, 14)
    # Stage
    for r, y, t in ((8.5, 0.0, STONE), (6.4, 0.32, PALE)):
        lathe("stone", (0, -1.3 + y, -10), [(r, 0), (r, 0.42), (r - 0.15, 0.5)], 28, t, True)
    for i in range(10):
        a = math.tau * i / 10 + 0.2
        x, z = math.cos(a) * 18.2, math.sin(a) * 18.2
        if math.hypot(x + 12, z - 6) < 7 or math.hypot(x - 14, z - 6) < 3.2:
            continue
        deg = math.degrees(a) % 360
        if any(abs((deg - g + 180) % 360 - 180) < 14 for g, _ in gaps):
            continue
        column(x, z, 0.75, rng.uniform(6.5, 8.5), i % 4 == 1, -1.0)
        if i % 2:
            crystal(x * 0.92 + 1.2, z * 0.92, 0.8, -1.0)
    for x, z, s in ((-7.2, -14.5, 1.5), (7.4, -14.0, 1.7), (0, -19.5, 2.4), (-4.4, -18.8, 1.2), (4.6, -18.9, 1.3)):
        crystal(x, z, s, -1.0)
    # Two still pools beside the stage
    for sx in (-1, 1):
        lathe("water", (sx * 13.2, -1.02, -9.5), [(3.4, 0), (3.4, 0.16)], 18)
        for i in range(16):
            a = math.tau * i / 16
            block("stone", (sx * 13.2 + math.cos(a) * 3.6, -0.85, -9.5 + math.sin(a) * 3.6), (1.42, 0.5, 0.6), yaw_axes(math.degrees(-a) + 90), 0.08, jit(PALE), 0.04)
    # Gate of the western stairs, on the top row
    with at((math.cos(math.radians(162)) * 57, 14.0, math.sin(math.radians(162)) * 57), 162 + 90 - 162 * 2):
        for s in (-1, 1):
            block("stone", (s * 4.2, 2.6, 0), (2.0, 6.4, 2.2), None, 0.18, jit(STONE), 0.05, True)
            block("stone", (s * 4.2, 6.0, 0), (2.4, 0.5, 2.6), None, 0.1, PALE, 0.03)
            block("cyan", (s * 4.2, 3.4, 1.12), (0.18, 2.2, 0.06), None, 0)
            block("cyan", (s * 4.2, 3.4, -1.12), (0.18, 2.2, 0.06), None, 0)
        block("stone", (0, 6.9, 0), (11.4, 1.3, 1.9), None, 0.2, jit(PALE), 0.06, True)
        block("stone", (0, 7.9, 0), (5.0, 0.8, 1.6), None, 0.2, jit(STONE), 0.05)


# ---------------------------------------------------------------- bridge over the canyon
def bridge():
    y, L = 5.0, 25.5
    gridbox("stone", (-L - 3, y - 0.9, -3.4), (L + 3, y + 0.02, 3.4), 1.7, (0.74, 0.58, 0.44), 0, True)
    for i in range(34):  # paving slabs
        x = -L - 2.6 + i * (2 * L + 5.4) / 34
        for z, w in ((-1.55, 2.9), (1.5, 2.8)):
            block("stone", (x + 0.8, y + 0.02, z), (1.5, 0.08, w), None, 0.02, jit((0.85, 0.67, 0.50), 0.09), 0.01)
    R, rise = L + 0.5, 17.0
    for z in (-2.4, 2.4):  # two ribs of wedge stones
        n = 22
        for i in range(n):
            t0, t1 = math.pi * i / n, math.pi * (i + 1) / n
            p = Vector((-math.cos((t0 + t1) / 2) * R, y - 1.9 - rise + math.sin((t0 + t1) / 2) * rise, z))
            q = Vector((-math.cos(t1) * R, y - 1.9 - rise + math.sin(t1) * rise, z)) - Vector((-math.cos(t0) * R, y - 1.9 - rise + math.sin(t0) * rise, z))
            d = q.normalized()
            s = Vector((0, 0, 1))
            block("stone", p, (q.length - 0.05, 1.7, 1.6), [d, s.cross(d), s], 0.1, jit(STONE if i % 2 else PALE, 0.08), 0.04)
        for i in range(2, 11):  # posts from the ribs to the deck
            for sx in (-1, 1):
                x = sx * (i + 0.5) * R / 11.5
                yy = y - 1.9 - rise + rise * math.sqrt(max(0, 1 - (x / R) ** 2))
                if y - 1.0 - yy > 1.2:
                    block("stone", (x, (y - 0.9 + yy) / 2, z), (0.9, y - 0.9 - yy + 0.4, 1.2), None, 0.06, jit(STONE_D, 0.08), 0.03)
    parapet([(-L - 3, 3.25), (-L / 3, 3.25), (L / 3, 3.25), (L + 3, 3.25)], y, 0.7)
    parapet([(L + 3, -3.25), (L / 3, -3.25), (-L / 3, -3.25), (-L - 3, -3.25)], y, 0.7)
    for sx in (-1, 1):
        for z in (-4.5, 4.5):  # end towers
            x = sx * (L + 2.6)
            block("stone", (x, y + 1.6, z), (2.4, 7.4, 2.4), yaw_axes(0), 0.16, jit(STONE), 0.05, True)
            block("stone", (x, y + 5.5, z), (2.8, 0.45, 2.8), None, 0.1, PALE, 0.03)
            lathe("copper", (x, y + 5.7, z), [(1.35, 0), (1.15, 0.6), (0.7, 1.05), (0.1, 1.3)], 14)
            banner(x + sx * 1.25, y + 4.6, z, 90, 2.4, 0.9, "cloth_teal")
            lantern((x, y + 3.6, z - math.copysign(1.5, z)), 1.4, z > 0)
            beam("metal", (x, y + 3.6, z - math.copysign(1.2, z)), (x, y + 3.6, z - math.copysign(1.55, z)), 0.08, tint=IRON)


# ---------------------------------------------------------------- Twin-Spire Oasis
def oasis():
    for nm, x, z, r, h, seed in (("spire_a", 34, -44, 7.5, 44, 71), ("spire_b", 50, -37, 6.0, 33, 73)):
        k = np.random.default_rng(seed)
        loop = [(x + math.cos(a) * r * q, z + math.sin(a) * r * q) for a, q in zip(np.arange(9) * math.tau / 9, k.uniform(0.75, 1.2, 9))]
        mesa(nm, loop, -3, h, seed, 1.0, 1.9, 0.9, (3, 8), 1.2, 0.10, 4, 0.30, group=20, round_top=3)
    for i, (x, z, s) in enumerate(((27, -40, 3.2), (44, -47, 2.6), (43, -30, 2.4), (57, -44, 2.0), (6, -36, 2.2), (-3, -22, 1.4), (39, 2, 1.9))):
        boulder("ob%d" % i, (x, gy(x, z) + s * 0.2, z), (s, s * 0.8, s * 1.1), 800 + i)
    # Jetty, reeds, water tank and an awning beside the waystation
    for i in range(9):
        block("wood", (1.0 + i * 0.95, 0.72, -10.4 - i * 0.3), (0.9, 0.09, 2.0), yaw_axes(17), 0.02, jit(WOOD, 0.1))
    block(None, (4.8, 0.55, -11.6), (8.8, 0.42, 2.0), yaw_axes(17), col=True)
    for i in range(0, 9, 4):
        for s in (-1, 1):
            beam("wood", (1.0 + i * 0.95 + s * 0.28, -2.0, -10.4 - i * 0.3 + s * 0.95), (1.0 + i * 0.95 + s * 0.28, 1.5, -10.4 - i * 0.3 + s * 0.95), 0.16, tint=DARKWOOD)
    for i in range(46):
        a = i / 46 * math.tau + rng.uniform(-.05, .05)
        r = rng.uniform(22.5, 26.5)
        x, z = 22 + math.cos(a) * r, -18 + math.sin(a) * r
        if math.hypot(x - 3, z + 11) > 5:
            tuft(x, gy(x, z), z, rng.uniform(1.4, 2.6)) if i % 3 else agave(x, gy(x, z), z, rng.uniform(0.7, 1.2))
    y = gy(-22, -2)
    lathe("copper", (-22, y, -2), [(1.6, 0), (1.7, 0.2), (1.7, 3.2), (1.2, 3.9), (0.3, 4.2)], 16, (0.9, 0.86, 0.8), True)
    beam("metal", (-20.4, y + 0.5, -2), (-16, y + 0.4, -3.0), 0.2, tint=IRON)
    awning([(-3.0, y + 3.0, 1.6), (-9.0, y + 3.0, 1.2), (-2.6, y + 2.4, 5.0), (-9.2, y + 2.4, 4.8)], "cloth_teal", 0.3, 10, 6)
    for x, z in ((-3.0, 1.6), (-9.0, 1.2), (-2.6, 5.0), (-9.2, 4.8)):
        beam("wood", (x, y - 0.2, z), (x, y + 3.05, z), 0.14, tint=WOOD, warp=0.02, col=True)
    for x, k in ((-7.8, 0), (-7.0, 2), (-8.4, 1)):
        pot(x, y, 2.2, 1.1, kind=k)
    fire(1.5, 3.0)


# ---------------------------------------------------------------- crashed ships
def wreck_freighter(yaw, x, z, lean=0.10):
    """Broad freighter, belly in the sand, side plates torn off so its ribs show."""
    with at((x, gy(x, z) - 1.0, z), yaw):
        L, seg = 30.0, 10
        rx, ry = 7.0, 3.6
        def ring(t):  # hull half-width along its length
            return min(1.0, 0.42 + 1.5 * t) * (1.0 if t < 0.75 else 1.0 - (t - 0.75) * 0.9)
        n = 16
        for j in range(seg):
            t0, t1 = j / seg, (j + 1) / seg
            for i in range(n):
                a = math.tau * (i + 0.5) / n
                up = math.sin(a)
                if up < -0.55 or rng.random() < (0.45 if math.cos(a) > 0.2 and 2 < j < 8 else 0.07):
                    continue
                k = ring((t0 + t1) / 2)
                c = Vector((math.cos(a) * rx * k, up * ry * k + 1.6, (t0 + t1) / 2 * L - L / 2))
                tan = Vector((-math.sin(a) * rx, math.cos(a) * ry, 0)) * k
                w = tan.length * math.tau / n
                ax0, ax2 = tan.normalized(), Vector((0, (ring(t1) - ring(t0)) * up * ry, L / seg)).normalized()
                nn = ax2.cross(ax0).normalized()
                block("metal", c + nn * rng.uniform(-0.05, 0.12), (w * 1.02, 0.22, L / seg * 0.98), [ax0, nn, ax2], 0.04, jit(rng.choice((HULL, HULL, RUSTY, (0.74, 0.68, 0.60), (0.58, 0.32, 0.24))), 0.12), 0.05, up > -0.4)
            if j:
                k = ring(t0) * 0.95
                for i in range(n):
                    a0, a1 = math.tau * i / n, math.tau * (i + 1) / n
                    if math.sin(a0) > -0.6:
                        beam("metal", (math.cos(a0) * rx * k, math.sin(a0) * ry * k + 1.6, t0 * L - L / 2), (math.cos(a1) * rx * k, math.sin(a1) * ry * k + 1.6, t0 * L - L / 2), 0.28, tint=(0.40, 0.34, 0.32))
        gridbox("metal", (-5.0, 0.4, -11), (5.0, 0.7, 11), 2.0, (0.42, 0.36, 0.34), 0, True)
        for i in range(5):
            crate(rng.uniform(-3, 3), 0.7, -8 + i * 3.6, rng.uniform(0.7, 1.2), rng.uniform(0, 90), "metal" if i % 2 else "wood")
        for sx in (-1, 1):  # engines
            tube("metal", (sx * 4.4, 2.2, 11.5), (sx * 4.6, 2.0, 18.5), [(1.5, 0), (1.9, 0.15), (1.9, 0.7), (1.5, 0.95), (1.6, 1)], 14, (0.52, 0.46, 0.44), True)
            tube("dark", (sx * 4.6, 2.0, 18.4), (sx * 4.6, 2.0, 18.56), [(1.3, 0), (1.3, 1)], 14)
        # cockpit block and a snapped fin
        block("metal", (3.6, 4.8, -9.5), (3.6, 2.2, 4.6), yaw_axes(6), 0.35, HULL, 0.08, True)
        block("dark", (3.4, 5.1, -11.85), (2.6, 0.9, 0.1), yaw_axes(6), 0)
        block("metal", (-9.5, 0.9, 4), (6.5, 0.5, 9.0), [(0.96, 0.28, 0), (-0.28, 0.96, 0), (0, 0, 1)], 0.1, RUSTY, 0.08, True)
        for i in range(12):  # plates thrown about
            px, pz = rng.uniform(-14, 14), rng.uniform(-22, 20)
            if abs(px) > 7.5:
                block("metal", (px, 1.1, pz), (rng.uniform(0.8, 2.4), 0.15, rng.uniform(0.8, 2.2)), [Vector((1, rng.uniform(-.4, .4), 0)).normalized(), (0, 1, 0), (0, 0, 1)], 0.03, jit(RUSTY, 0.15), 0.06)


def wreck_runner(yaw, x, z):
    """Long blockade-runner bow standing half upright out of the gorge floor, its engine block fallen beside it."""
    with at((x, gy(x, z) - 2.0, z), yaw):
        a, b = Vector((0, 0, -11)), Vector((0, 13, 15))
        d = (b - a).normalized()
        tube("metal", a, b, [(2.9, 0), (3.1, 0.12), (3.0, 0.42), (2.4, 0.5), (2.4, 0.68), (4.4, 0.72), (5.4, 0.84), (3.6, 1.0)], 14, HULL, True,
             lambda i, j: (i * 7 + j * 5) % 23 < 3)
        for t in np.linspace(0.04, 0.66, 11):
            tube("metal", a.lerp(b, t), a.lerp(b, t + 0.012), [(3.25, 0), (3.25, 1)], 14, RUSTY if int(t * 90) % 3 else (0.72, 0.64, 0.56))
        for t in (0.2, 0.34, 0.56):
            for s in (-1, 1):
                p = a.lerp(b, t) + Vector((s * 3.1, 0.6, 0))
                block("metal", p, (0.7, 1.3, 3.0), [(1, 0, 0), Vector((1, 0, 0)).cross(d) * -1, d], 0.1, jit((0.50, 0.30, 0.24)), 0.04)
        for i in range(3):  # engine block, broken off
            for k in range(3):
                p = Vector((9.5 + i * 2.7, 1.4 + k * 2.4, -9.0 - k * 0.8))
                tube("metal", p, p + Vector((0.8, 0.5, 5.5)), [(0.9, 0), (1.25, 0.1), (1.25, 0.75), (0.85, 1)], 10, (0.5, 0.44, 0.42), True)
                tube("dark", p - Vector((0.02, 0.01, 0.14)), p, [(0.8, 0), (0.8, 1)], 10)
        block("metal", (12.2, 3.6, -3.4), (9.0, 7.6, 3.4), [Vector((1, 0.1, 0)).normalized(), Vector((-0.1, 1, 0)).normalized(), (0, 0, 1)], 0.3, RUSTY, 0.12, True)


def gorge():
    wreck_freighter(35, 26, 28)
    for x, z, s in ((-16, 14, 0.9), (4, -16, 0.8), (18, -12, 0.9)):
        crate(x, gy(x, z), z, s, rng.uniform(0, 90), "metal")
        barrel(x + 1.4, gy(x + 1.4, z + 0.5), z + 0.5)
    fire(-13, 5)
    for k in range(4):  # cut-up plating stacked for sale
        block("metal", (-17.5, gy(-17.5, -4) + 0.1 + k * 0.16, -4), (2.6, 0.13, 1.7), yaw_axes(rng.uniform(-8, 8)), 0.02, jit(RUSTY, 0.15), 0.02, k == 3)


# ---------------------------------------------------------------- Bone Dunes
def skeleton(x, z, yaw, s, ribs=8, skull=True):
    BONE = (0.90, 0.82, 0.68)
    y = gy(x, z)
    with at((x, y, z), yaw):
        for i in range(ribs + 3):  # spine
            zz = (i - ribs / 2) * 3.0 * s
            block("bone", (0, 0.35 * s, zz), (1.3 * s, 1.0 * s, 2.0 * s), yaw_axes(rng.uniform(-6, 6)), 0.25 * s, jit(BONE, 0.06), 0.08 * s, True)
            block("bone", (0, 1.25 * s, zz - 0.3 * s), (0.3 * s, 1.3 * s, 0.8 * s), None, 0.1 * s, jit(BONE, 0.06), 0.05)
        for i in range(ribs):
            zz = (i - ribs / 2 + 0.5) * 3.0 * s
            k = math.sin(math.pi * (i + 1.2) / (ribs + 1.4)) * s
            for sx in (-1, 1):
                n = 5 if rng.random() < 0.18 else 8
                pts = [Vector((sx * (0.5 * s + math.sin(t) * 5.6 * k), 0.3 * s + (1 - math.cos(t)) * 5.0 * k, zz - 1.6 * s * (t / 2.6) ** 2)) for t in np.linspace(0, 2.6, 9)][:n + 1]
                for j, (p, q) in enumerate(zip(pts, pts[1:])):
                    w = (0.85 - 0.075 * j) * s
                    beam("bone", p, q + (q - p) * 0.08, w, w * 0.8, jit(BONE, 0.04), 0.18 * s, j < 7)
        if skull:
            zz = -(ribs / 2 + 1.8) * 3.0 * s
            block("bone", (0, 1.5 * s, zz), (4.2 * s, 2.8 * s, 4.6 * s), yaw_axes(5), 0.9 * s, BONE, 0.2 * s, True)
            block("bone", (0.2 * s, 0.9 * s, zz - 3.6 * s), (2.7 * s, 1.6 * s, 4.4 * s), yaw_axes(5), 0.5 * s, jit(BONE), 0.2 * s, True)
            for sx in (-1, 1):
                block("dark", (sx * 1.75 * s, 2.0 * s, zz - 1.5 * s), (0.8 * s, 0.9 * s, 1.3 * s), yaw_axes(5), 0.25 * s)
                beam("bone", (sx * 1.6 * s, 2.6 * s, zz + 1.2 * s), (sx * 3.6 * s, 4.6 * s, zz + 3.0 * s), 0.6 * s, tint=BONE, bevel=0.2 * s)
            for i in range(6):
                beam("bone", ((i - 2.5) * 0.45 * s, 0.4 * s, zz - 5.6 * s), ((i - 2.5) * 0.45 * s, -0.5 * s, zz - 5.8 * s), 0.25 * s, tint=BONE)


def bone_dunes():
    skeleton(34, -22, 28, 1.35)
    skeleton(-38, -30, -52, 0.95, 7)
    skeleton(-30, 40, 110, 0.7, 6, False)
    y = gy(-1, 12)
    awning([(-5, y + 2.9, 9), (1.0, y + 2.9, 9.4), (-5.2, y + 2.2, 13), (1.2, y + 2.2, 13.2)], "cloth_plum", 0.3, 9, 5)
    for x, z in ((-5, 9), (1.0, 9.4), (-5.2, 13), (1.2, 13.2)):
        beam("wood", (x, y - 0.3, z), (x, y + 2.95, z), 0.13, tint=DARKWOOD, warp=0.02, col=True)
    crate(-3.8, y, 12.0, 0.9, 12)
    crate(-3.6, y + 0.9, 12.0, 0.6, 40, "metal")
    barrel(-2.4, y, 12.4)
    fire(7.5, 7.0)


# ---------------------------------------------------------------- Windsteppes
def rock_arch(tag, x, z, yaw, R, s, seed):
    """Wind-worn arch: one body of rock swept along a half circle, thick and flared at both feet."""
    a0 = math.radians(yaw)
    ax = Vector((math.cos(a0), 0, -math.sin(a0)))
    side = Vector((ax.z, 0, -ax.x))
    rr = np.random.default_rng(seed)
    n, m = 40, 18
    vs, fs = [], []
    lump = rr.uniform(0, math.tau, 6)
    for i in range(n + 1):
        t = math.pi * (1 + 0.16) * i / n - math.pi * 0.08
        c = Vector((x, gy(x, z), z)) + ax * (R * math.cos(t)) * (1 + 0.10 * math.sin(2 * t + lump[0])) + Vector((0, R * 1.1 * math.sin(t), 0))
        out = (ax * math.cos(t) + Vector((0, math.sin(t), 0))).normalized()
        k = s * (0.85 + 0.75 * (1 - max(0.0, math.sin(t))) ** 2 + 0.13 * math.sin(5 * t + lump[1]) + 0.08 * math.sin(11 * t + lump[2]))
        for j in range(m):
            q = math.tau * j / m
            w = k * (1 + 0.10 * math.sin(3 * q + lump[3] + t * 2) + 0.06 * math.sin(5 * q + lump[4] - t * 5))
            sq = 1 / max(abs(math.cos(q)), abs(math.sin(q))) ** 0.55  # squarish section, like bedded sandstone
            p = c + out * (math.cos(q) * w * sq) + side * (math.sin(q) * w * sq * 1.15)
            layer = 0.10 * s * (1 if (p.y / (0.38 * s)) % 1.0 < 0.5 else -1)  # hard and soft beds
            vs.append(p + side * math.sin(q) * layer + out * math.cos(q) * layer * 0.5)
    for i in range(n):
        for j in range(m):
            j1 = (j + 1) % m
            fs.append((i * m + j, i * m + j1, (i + 1) * m + j1, (i + 1) * m + j))
    fs += [tuple(range(m)), tuple(n * m + j for j in range(m))]
    me = bpy.data.meshes.new(tag)
    me.from_pydata([(p.x, -p.z, p.y) for p in vs], [], fs)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(tag, me)
    bpy.context.scene.collection.objects.link(ob)
    ob["col"], ob["paint"], ob["grp"] = True, "sand", GROUP[-1]
    ROCKS.append(ob)


def watchtower():
    rock_arch("arch_a", 30, 26, 62, 8.5, 3.0, 850)
    rock_arch("arch_b", 88, -78, -42, 13.0, 4.4, 870)  # straddles the road from the city
    rock_arch("arch_c", -22, -62, 20, 10.0, 3.4, 890)
    y = 9.0
    fence([(-8, 9), (-1.5, 11), (6, 12.5), (12, 11.5)])
    lamp_post(5.5, y, 4.0, 200)
    crate(-5.2, y, 4.2, 0.9, 15)
    crate(-5.0, y + 0.9, 4.2, 0.6, 50)
    barrel(-4.0, y, 5.2)
    fire(9.5, 2.0)
    for i in range(3):  # wind harps: tall poles with turning cups and streamers
        x, z = (-14, -12, 15)[i], (-9, 13, -10)[i]
        yy = gy(x, z)
        beam("wood", (x, yy - 0.4, z), (x, yy + 7.0, z), 0.2, tint=DARKWOOD, warp=0.03, col=True)
        for k in range(3):
            a = math.tau * k / 3 + i
            beam("metal", (x, yy + 7.0, z), (x + math.cos(a) * 1.3, yy + 7.1, z + math.sin(a) * 1.3), 0.06, tint=IRON)
            lathe("copper", (x + math.cos(a) * 1.4, yy + 6.9, z + math.sin(a) * 1.4), [(0.05, 0), (0.24, 0.18), (0.26, 0.36)], 8)
        banner(x + 0.6, yy + 6.2, z, 0, 1.6, 0.8, ("cloth_teal", "cloth_ochre", "cloth_rust")[i])


# ---------------------------------------------------------------- Imperial Ridge
def bunker():
    G = (0.44, 0.43, 0.47)
    DK = (0.30, 0.30, 0.34)
    for a, b in (((-26, 14), (-15, 21)), ((-9, 23), (6, 24)), ((16, 22), (26, 14)), ((28, 6), (28, -10)), ((24, -18), (10, -24)), ((-2, -25), (-14, -23)), ((-28, 4), (-28, -8))):
        d, out = seg_axes(a, b)
        L = math.dist(a, b)
        n = max(2, int(L / 3.6))
        for i in range(n):
            p = Vector((a[0], 0, a[1])) + d * (L * (i + 0.5) / n)
            y = gy(p.x, p.z)
            block("metal", p + Vector((0, y + 1.4, 0)), (L / n - 0.15, 4.0, 0.5), [d, (0, 1, 0), out], 0.08, jit(G, 0.06), 0.01, True)
            block("metal", p + Vector((0, y + 1.0, 0)) + out * 0.45, (0.8, 3.4, 1.0), [d, Vector((0, 1, 0)) * 0.97 - Vector(out) * 0.24, Vector(out) * 0.97 + Vector((0, 0.24, 0))], 0.08, DK, 0.01)
            if i % 2 == 0:
                block("red", p + Vector((0, y + 3.1, 0)) + out * 0.28, (L / n * 0.6, 0.07, 0.04), [d, (0, 1, 0), out], 0)
    for x, z in ((-24, -16), (24, 18)):  # guard towers
        y = gy(x, z)
        for sx in (-1, 1):
            for sz in (-1, 1):
                beam("metal", (x + sx * 1.7, y - 0.5, z + sz * 1.7), (x + sx * 1.1, y + 7.2, z + sz * 1.1), 0.3, tint=DK, col=True)
        block("metal", (x, y + 7.4, z), (4.2, 0.35, 4.2), None, 0.1, G, 0, True)
        for sx, sz, w, dd in ((0, 2.0, 4.2, 0.2), (0, -2.0, 4.2, 0.2), (2.0, 0, 0.2, 4.2), (-2.0, 0, 0.2, 4.2)):
            block("metal", (x + sx, y + 8.1, z + sz), (w, 1.1, dd), None, 0.05, jit(G))
        block("metal", (x, y + 10.4, z), (4.6, 0.3, 4.6), None, 0.12, DK)
        for sx in (-1, 1):
            beam("metal", (x + sx * 1.9, y + 8.4, z - sx * 1.9), (x + sx * 1.9, y + 10.4, z - sx * 1.9), 0.18, tint=DK)
        tube("metal", (x, y + 9.0, z + 1.2), (x, y + 8.7, z + 2.6), [(0.35, 0), (0.55, 0.7), (0.6, 1)], 12, DK)
        tube("amber", (x, y + 8.7, z + 2.6), (x, y + 8.69, z + 2.64), [(0.52, 0), (0.52, 1)], 12)
    x, z = 17, -13  # relay dish
    y = gy(x, z)
    lathe("metal", (x, y - 0.4, z), [(2.2, 0), (2.0, 1.2), (0.7, 1.6), (0.5, 5.6)], 12, G, True)
    tube("metal", (x, y + 6.4, z), (x - 2.0, y + 8.6, z + 1.4), [(0.4, 0), (1.4, 0.12), (3.2, 0.62), (3.9, 1.0), (3.75, 0.98), (0.3, 0.3)], 20, (0.58, 0.58, 0.62))
    beam("metal", (x, y + 6.4, z), (x - 3.2, y + 9.9, z + 2.2), 0.14, tint=DK)
    lathe("red", (x - 3.2, y + 9.8, z + 2.2), [(0.1, 0), (0.18, 0.15), (0.05, 0.35)], 8)
    for x, z, s in ((-3, 15, 1.1), (-1.6, 15.6, 0.9), (13, 2, 1.1), (13.2, 3.4, 0.8)):
        crate(x, gy(x, z), z, s, rng.uniform(-10, 10), "metal")


# ---------------------------------------------------------------- Crimson Mesa farm
def homestead():
    for row in range(3):  # beds of desert crop under low arches
        z = 14 + row * 5.0
        x0, x1 = -26, -8
        y = gy(-17, z)
        for a, b in (((x0, z - 0.9), (x1, z - 0.9)), ((x1, z + 0.9), (x0, z + 0.9))):
            stone_wall(a, b, y - 0.5, y + 0.45, 0.35, 0.45)
        block("clay", ((x0 + x1) / 2, y + 0.15, z), (x1 - x0, 0.4, 1.6), None, 0.03, (0.46, 0.30, 0.24))
        for i in range(11):
            x = x0 + 1 + i * 1.65
            (agave if row % 2 else tuft)(x, y + 0.34, z + rng.uniform(-.25, .25), rng.uniform(0.8, 1.2) if row % 2 else rng.uniform(1.5, 2.2))
        for i in range(4):
            x = x0 + 2.5 + i * 4.4
            pts = [Vector((x, y + 0.2 + math.sin(t) * 1.7, z + math.cos(t) * 1.2)) for t in np.linspace(0, math.pi, 6)]
            for p, q in zip(pts, pts[1:]):
                beam("metal", p, q, 0.07, tint=IRON, bevel=0)
    fence([(-29, 11), (-29, 28), (-5, 28), (-5, 12)])
    for x, z in ((-22, -10), (-26, -18), (-14, -20)):  # tall vaporators, only to look at
        y = gy(x, z)
        lathe("metal", (x, y - 0.3, z), [(0.9, 0), (0.8, 0.6), (0.35, 0.9), (0.3, 4.6), (0.5, 4.8), (0.5, 5.5), (0.12, 5.9), (0.08, 7.4)], 10, (0.76, 0.68, 0.60), True)
        for k in range(4):
            a = math.tau * k / 4 + 0.4
            for h in (2.0, 3.2):
                block("metal", (x + math.cos(a) * 0.75, y + h, z + math.sin(a) * 0.75), (0.8, 0.8, 0.07), yaw_axes(math.degrees(-a)), 0.02, jit((0.70, 0.50, 0.38)))
    y = gy(4, -20)  # wind pump
    for sx in (-1, 1):
        for sz in (-1, 1):
            beam("wood", (4 + sx * 1.8, y - 0.4, -20 + sz * 1.8), (4 + sx * 0.4, y + 9.0, -20 + sz * 0.4), 0.2, tint=DARKWOOD, col=True)
    for h in (2.6, 5.2, 7.6):
        k = 1.8 - 1.4 * h / 9
        for a, b in (((-k, -k), (k, k)), ((k, -k), (-k, k))):
            beam("wood", (4 + a[0], y + h, -20 + a[1]), (4 + b[0], y + h, -20 + b[1]), 0.12, tint=DARKWOOD)
    for i in range(12):
        a = math.tau * i / 12
        d = Vector((math.cos(a), math.sin(a), 0))
        block("metal", Vector((4, y + 9.4, -18.9)) + d * 1.7, (0.55, 2.1, 0.05), [Vector((-d.y, d.x, 0.35)).normalized(), d, (0, 0, 1)], 0.01, jit((0.80, 0.62, 0.46), 0.1))
    tube("metal", (4, y + 9.4, -20.8), (4, y + 9.4, -18.7), [(0.2, 0), (0.24, 1)], 8, IRON)
    block("metal", (4, y + 9.6, -22.2), (0.06, 1.4, 2.2), None, 0.02, (0.70, 0.40, 0.30))
    lathe("wood", (7.6, y - 0.2, -17.5), [(1.5, 0), (1.55, 1.2), (1.45, 1.25)], 16, WOOD, True)
    lathe("water", (7.6, y + 1.0, -17.5), [(1.35, 0), (1.35, 0.03)], 16)
    fire(3.5, -2.5)
    bench(5.6, gy(5.6, -3.4), -3.4, 60, 1.8)


# ---------------------------------------------------------------- Capital Drydock; y 0 = deck
def drydock():
    X, Z = 110.0, 70.0
    gridbox("metal", (-X, -1.8, -Z), (X, -0.01, Z), 10.0, (0.62, 0.56, 0.52))
    for i in range(22):  # deck plates, no two quite alike
        for k in range(14):
            x0, z0 = -X + i * 10 + 0.06, -Z + k * 10 + 0.06
            t = jit(rng.choice(((0.82, 0.77, 0.72), (0.76, 0.71, 0.67), (0.86, 0.80, 0.73), (0.72, 0.62, 0.56))), 0.05)
            vs = [(x0, 0.0, z0), (x0, 0.0, z0 + 9.88), (x0 + 9.88, 0.0, z0 + 9.88), (x0 + 9.88, 0.0, z0)]
            bk("metal").add(vs, [(0, 1, 2, 3)], t, [(v[0], v[2]) if (i + k) % 2 else (v[2], v[0]) for v in vs])
    for a, b in (((-X, -Z), (X, -Z)), ((X, -Z), (X, Z)), ((X, Z), (-X, Z)), ((-X, Z), (-X, -8)), ((-X, -20), (-X, -Z))):
        n = max(1, int(math.dist(a, b) / 10))
        for i in range(n):
            p, q = Vector((a[0], 0.05, a[1])).lerp(Vector((b[0], 0.05, b[1])), i / n + 0.002), Vector((a[0], 0.05, a[1])).lerp(Vector((b[0], 0.05, b[1])), (i + 1) / n - 0.002)
            beam("metal", p, q, 1.6, 0.34, jit((0.70, 0.62, 0.56), 0.08), 0.06)
            m = (p + q) / 2
            block("metal", m - Vector((0, 1.6, 0)), (1.4, 3.6, 1.4), None, 0.1, (0.5, 0.42, 0.38))
    for i in range(22):  # hazard stripes along the ship berth
        for z in (-54, 54):
            block("metal", (-84 + i * 8, 0.03, z), (5.0, 0.05, 0.9), None, 0, (0.98, 0.66, 0.28))
    for x in (-98, 98):  # gantry towers with crane arms over the deck edge
        for z in (-60, 60):
            s = 1.5
            for k in range(8):
                y0, y1 = k * 2.75, (k + 1) * 2.75
                for i in range(4):
                    c = [(-s, -s), (s, -s), (s, s), (-s, s)]
                    a, b = c[i], c[(i + 1) % 4]
                    beam("metal", (x + a[0], y0, z + a[1]), (x + a[0], y1, z + a[1]), 0.42, tint=(0.80, 0.56, 0.34))
                    beam("metal", (x + a[0], y0, z + a[1]), (x + b[0], y1, z + b[1]), 0.2, tint=(0.72, 0.50, 0.32))
                    beam("metal", (x + a[0], y1, z + a[1]), (x + b[0], y1, z + b[1]), 0.2, tint=(0.72, 0.50, 0.32))
            sx, sz = -math.copysign(1, x), -math.copysign(1, z)
            sx = -sx  # arms are parked outwards, clear of the biggest hulls
            tip = Vector((x + sx * 30, 25.0, z))
            for o in (-1.0, 1.0):
                beam("metal", (x - sx * 6, 23.0, z + o), tip + Vector((0, -1.4, o * 0.4)), 0.4, tint=(0.80, 0.56, 0.34))
            beam("metal", (x, 26.4, z), tip, 0.3, tint=(0.80, 0.56, 0.34))
            for k in range(9):
                p = Vector((x, 23.0, z)).lerp(tip - Vector((0, 1.4, 0)), k / 9)
                q = Vector((x, 26.4, z)).lerp(tip, (k + 0.5) / 9)
                beam("metal", p, q, 0.16, tint=(0.72, 0.50, 0.32))
            block("metal", (x - sx * 4.6, 22.0, z), (3.6, 3.0, 3.2), None, 0.15, (0.46, 0.42, 0.42))
            block("metal", (x + sx * 2.6, 21.0, z), (2.2, 2.2, 2.4), None, 0.15, (0.72, 0.46, 0.34))
            beam("metal", (x + sx * 24, 24.0, z), (x + sx * 24, 13.0, z), 0.1, tint=IRON, bevel=0)
            block("metal", (x + sx * 24, 12.4, z), (1.2, 1.1, 0.7), None, 0.1, (0.9, 0.66, 0.3))
    paints = ((0.70, 0.36, 0.26), (0.36, 0.48, 0.50), (0.84, 0.62, 0.34), (0.55, 0.52, 0.50), (0.44, 0.50, 0.38))
    for x, z, yaw, stack in ((-104, 40, 0, 2), (-104, 46, 0, 1), (-97, 43, 4, 1), (58, -65, 90, 2), (66, -65, 90, 2), (74, -64, 85, 1), (-103, -50, 90, 1), (56, 64, 93, 1), (65, 65, 90, 2)):
        with at((x, 0, z), yaw):  # cargo containers
            for k in range(stack):
                t = jit(rng.choice(paints), 0.08)
                block("metal", (0, 1.35 + k * 2.75, 0), (2.8, 2.6, 7.0), None, 0.08, t, 0, True)
                for i in range(9):
                    for s in (-1, 1):
                        block("metal", (s * 1.42, 1.35 + k * 2.75, -3.2 + i * 0.8), (0.1, 2.3, 0.35), None, 0.02, jit(t, 0.05))
                for zz in (-3.45, 3.45):
                    for yy in (0.15, 2.55):
                        block("metal", (0, yy + k * 2.75, zz), (2.95, 0.25, 0.25), None, 0.03, (0.4, 0.36, 0.35))
    for z0, c in ((-30, (0.70, 0.20, 0.16)), (30, (0.25, 0.36, 0.58)), (34, (0.80, 0.56, 0.24))):  # fuel hoses
        pts = [Vector((-106 + i * 1.0, 0.16, z0 + math.sin(i * 0.3 + z0) * 2.2)) for i in range(24)]
        for p, q in zip(pts, pts[1:]):
            tube("clay", p, q + (q - p) * 0.05, [(0.16, 0), (0.16, 1)], 7, c)
    lathe("metal", (-104, 0, 25), [(2.6, 0), (2.7, 0.3), (2.7, 6.0), (1.9, 7.2), (0.4, 7.7)], 18, (0.80, 0.72, 0.64), True)
    lathe("metal", (-104, 0, 18.5), [(2.2, 0), (2.3, 0.3), (2.3, 4.6), (1.5, 5.6), (0.4, 6.0)], 18, (0.72, 0.46, 0.34), True)
    beam("metal", (-104, 4.0, 18.5), (-104, 4.0, 25), 0.35, tint=(0.5, 0.44, 0.42))
    # Terminal hut and light masts at the west edge
    awning([(-84.5, 4.0, -41.5), (-75.5, 4.0, -41.5), (-85.8, 3.2, -34.5), (-75.2, 3.2, -34.5)], "cloth_ochre", 0.35, 10, 6)
    for x, z in ((-84.5, -41.5), (-75.5, -41.5), (-85.8, -34.5), (-75.2, -34.5)):
        beam("metal", (x, 0, z), (x, 4.05 if z < -40 else 3.25, z), 0.2, tint=IRON, col=True)
    crate(-76.6, 0, -40.0, 1.0, 10, "metal")
    crate(-76.8, 1.0, -40.0, 0.7, 40)
    for x, z in ((-108, -26), (-108, -4), (-108, 60), (0, -68), (0, 68), (108, 62)):  # none ahead of the bow: ships leave straight to the east
        beam("metal", (x, 0, z), (x, 9.0, z), 0.32, tint=(0.46, 0.42, 0.42), col=True)
        block("metal", (x, 9.1, z), (2.0, 0.35, 0.8), None, 0.06, (0.46, 0.42, 0.42))
        block("amber", (x, 8.88, z), (1.7, 0.1, 0.55), None, 0)


# ---------------------------------------------------------------- pieces used in several places
def console():
    """Terminal: screen side is +z, 1.85 m tall."""
    block("metal", (0, 0.10, 0), (1.3, 0.2, 0.95), None, 0.05, (0.42, 0.38, 0.38))
    block("metal", (0, 0.75, -0.05), (0.95, 1.2, 0.55), None, 0.10, (0.62, 0.52, 0.46))
    for s in (-1, 1):
        block("copper", (s * 0.52, 0.8, -0.02), (0.12, 1.35, 0.66), None, 0.03, (0.9, 0.8, 0.7))
    tilt = [(1, 0, 0), Vector((0, 0.92, -0.39)).normalized(), Vector((0, 0.39, 0.92)).normalized()]
    block("metal", (0, 1.52, 0.02), (1.15, 0.72, 0.30), tilt, 0.07, (0.46, 0.40, 0.40))
    block("cyan", (0, 1.55, 0.18), (0.88, 0.46, 0.03), tilt, 0)
    block("metal", (0, 1.06, 0.32), (0.95, 0.10, 0.36), [(1, 0, 0), Vector((0, 0.95, -0.3)).normalized(), Vector((0, 0.3, 0.95)).normalized()], 0.03, (0.5, 0.44, 0.42))
    for i in range(5):
        block(("amber", "red", "cyan", "amber", "amber")[i], (-0.32 + i * 0.16, 1.13, 0.32), (0.09, 0.03, 0.09), None, 0)
    beam("metal", (0.45, 1.8, -0.1), (0.45, 2.35, -0.1), 0.04, tint=IRON, bevel=0)
    lathe("red", (0.45, 2.33, -0.1), [(0.03, 0), (0.05, 0.05), (0.02, 0.1)], 6)
    beam("clay", (-0.4, 0.3, -0.3), (-0.55, 0.05, -0.75), 0.09, tint=(0.4, 0.2, 0.16), bevel=0)


def pad():
    """Landing pad 22 x 22 m, top at y 0.25; the beacon pole stands in the +x +z corner."""
    gridbox("stone", (-11, -1.6, -11), (11, -0.02, 11), 2.4, (0.70, 0.54, 0.42), -0.5)
    for i in range(6):
        for k in range(6):
            block("metal", (-9.0 + i * 3.6, 0.1, -9.0 + k * 3.6), (3.52, 0.3, 3.52), None, 0.05, jit((0.74, 0.66, 0.60), 0.07), 0.01)
    for r, w in ((7.6, 0.35), (4.2, 0.22)):
        n = 40
        for i in range(n):
            if i % 10 != 4 or r < 5:
                a = math.tau * (i + 0.5) / n
                block("metal", (math.cos(a) * r, 0.255, math.sin(a) * r), (r * math.tau / n + 0.03, 0.02, w), yaw_axes(math.degrees(-a) + 90), 0, (0.98, 0.72, 0.34))
    for i in range(12):
        a, b = divmod(i, 3)
        q = [(-7.3 + b * 7.3, -10.6), (10.6, -7.3 + b * 7.3), (7.3 - b * 7.3, 10.6), (-10.6, 7.3 - b * 7.3)][a]
        lathe("amber", (q[0], 0.24, q[1]), [(0.16, 0), (0.14, 0.08), (0.05, 0.12)], 8)
    block("stone", (10, 0.5, 10), (1.1, 0.9, 1.1), None, 0.1, STONE, 0.02)
    beam("metal", (10, 0.6, 10), (10, 8.4, 10), 0.24, tint=(0.46, 0.40, 0.40))
    for k in range(3):
        block("copper", (10, 3 + k * 2, 10), (0.42, 0.16, 0.42), None, 0.04)
    COL.add([(x, y, z) for x in (-11, 11) for y in (-1.6, 0.25) for z in (-11, 11)], BOX_F, (1, 1, 1))


def speeder_stop():
    """Parking plate of a small place; its rim reaches down so it sits on uneven ground."""
    bay(0, 0, 0)
    gridbox("stone", (-2.8, -1.2, -2.7), (2.8, -0.02, 2.7), 1.4, (0.70, 0.54, 0.42), -0.25, True)
    beam("metal", (2.4, 0, 2.3), (2.4, 2.6, 2.3), 0.12, tint=IRON, col=True)
    lathe("amber", (2.4, 2.6, 2.3), [(0.10, 0), (0.16, 0.12), (0.05, 0.3)], 8)


def main():
    reset()
    for key, fn in (("console", console), ("pad", pad), ("speeder_stop", speeder_stop)):
        with group("mark_" + key):
            fn()
    for key, fn in (("shrine_north", sanctuary), ("ne_bridge", bridge), ("dune_oasis", oasis), ("great_gorge", gorge), ("gorge_wreck_mid", lambda: wreck_runner(-28, 0, 0)),
                    ("bone_dunes", bone_dunes), ("watchtower", watchtower), ("imp_bunker", bunker), ("crimson_mesa", homestead), ("capital_drydock", drydock)):
        with region(key):
            fn()
    finish("kessara_marks.glb", rays=6 if "draft" in sys.argv else 20, alone=True)


if __name__ == "__main__":
    main()
