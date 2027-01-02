# The camps where people live out on the sand -> kessara_camps.glb. Every camp is modelled around its centre (x, z local,
# y = world height). Where people stand, sit and sleep there is written in scripts/worlds/kessara_camps.gd; keep those spots
# clear. meat_rack and meat_spit are groups of their own, the game shows them when the hunters have brought something home.
# Run: blender --background --factory-startup --python build_camps.py [-- draft]
import contextlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
import build_marks
from build_marks import *

CENTRES.update(camp_ridgefire=(-320, -110), camp_longsled=(194, -234), camp_herder=(-150, -125))
POLE = (0.58, 0.45, 0.36)
HIDE = (0.66, 0.44, 0.31)
FUR = [(0.50, 0.33, 0.24), (0.70, 0.52, 0.38), (0.40, 0.29, 0.25), (0.78, 0.66, 0.52)]
BONE = (0.88, 0.80, 0.66)
STRAW = (0.86, 0.68, 0.36)

# ---------------------------------------------------------------- everything that stands here is solid
SOFT = [False]


class Solid:
    """A bucket whose pieces also become collision, except soft ones and what lies flat on the ground."""
    def __init__(self, real, mat):
        self.real, self.mat, self.f, self.sheets = real, mat, real.f, real.sheets

    def add(self, verts, faces, tint, uv=None):
        self.real.add(verts, faces, tint, uv)
        v = np.asarray(verts, float).reshape(-1, 3)
        if not SOFT[0] and self.mat not in ("glow", "water", "grass") and v[:, 1].max() > 0.24 and v[:, 1].min() < 3.2:
            COLS.setdefault(GROUP[-1], Bucket()).add(v, [tuple(f) for f in faces], (1, 1, 1))


kit.bk = bk = build_marks.bk = lambda mat: Solid(B.setdefault((GROUP[-1], mat), Bucket()), mat)


@contextlib.contextmanager
def soft():
    """Ropes, flags and small loose things: nothing to bump into."""
    SOFT[0], old = True, SOFT[0]
    yield
    SOFT[0] = old


class draped(at):
    """A camp is built on flat ground at height 0. Afterwards everything follows the land under it, so that on a slope
    no carpet vanishes in the sand and no tent hangs in the air."""
    def __init__(self):
        super().__init__((0, 0, 0))

    def __exit__(self, *_):
        c = build_marks.C
        lift = lambda v: land.sample(HM, c[0] + v[:, 0], c[1] + v[:, 2])
        for b in self._all():
            for i in range(self.old.get(id(b), 0), len(b.v)):
                v = np.array(b.v[i], float)
                v[:, 1] += lift(v)
                b.v[i] = v
        for p in LANTERNS[self.lights:]:
            p.y += float(lift(np.array([p]))[0])


def gy(x, z):
    return 0.0  # see draped


build_marks.gy = gy


def put(x, z, yaw=0.0):
    """Build in local space on the ground at x, z; the front is +z."""
    return at((x, gy(x, z), z), yaw)


# ---------------------------------------------------------------- shapes
def sheet(mat, fn, nu, nv, su=1.0, tint=(1, 1, 1), skip=None, wind=0.14, plain=None):
    """Cloth: fn(u, v) -> point. su: metres across. plain: 0 or 1 shows only the first or second colour of the cloth."""
    stripe = {"cloth_rust": 0.95, "cloth_ochre": 1.2, "cloth_teal": 1.3, "cloth_plum": 1.1}[mat]
    vs, uv, fs = [], [], []
    for j in range(nv + 1):
        for i in range(nu + 1):
            u, v = i / nu, j / nv
            vs.append(fn(u, v))
            uv.append((u * su if plain is None else stripe * (0.5 if plain == 0 else 1.0), v * wind))
    for j in range(nv):
        for i in range(nu):
            if not (skip and skip((i + 0.5) / nu, (j + 0.5) / nv)):
                k = j * (nu + 1) + i
                fs.append((k, k + 1, k + nu + 2, k + nu + 1))
    bk(mat).add(vs, fs, tint, uv)


def sweep(mat, pts, radii, segs=8, tint=(1, 1, 1), flat=1.0):
    """Round bar along a curve, radii at every point."""
    pts = [Vector(p) for p in pts]
    vs, uv, fs, run = [], [], [], 0.0
    u = None
    for i, (p, r) in enumerate(zip(pts, radii)):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if u is None:
            u = d.cross(Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0)))
        u = (u - d * u.dot(d)).normalized()
        w = d.cross(u)
        run += (p - pts[i - 1]).length if i else 0
        for k in range(segs):
            a = math.tau * k / segs
            vs.append(p + (u * math.cos(a) + w * math.sin(a) * flat) * r)
            uv.append((a * 0.2, run))
    for i in range(len(pts) - 1):
        for k in range(segs):
            q = (k + 1) % segs
            fs.append((i * segs + k, (i + 1) * segs + k, (i + 1) * segs + q, i * segs + q))
    n = (len(pts) - 1) * segs
    fs += [tuple(range(segs)), tuple(n + k for k in reversed(range(segs)))]
    bk(mat).add(vs, fs, tint, uv)


def rod(a, b, r=0.05, tint=POLE, mat="wood", segs=7, r2=None):
    sweep(mat, [a, Vector(a).lerp(Vector(b), 0.5) + Vector((rng.uniform(-.02, .02), 0, rng.uniform(-.02, .02))), b], [r, (r + (r2 or r)) / 2, r2 or r], segs, jit(tint, 0.10))


def rope(a, b, sag=0.0, r=0.014):
    with soft():
        a, b = Vector(a), Vector(b)
        sweep("clay", [a.lerp(b, t) - Vector((0, 4 * sag * t * (1 - t), 0)) for t in np.linspace(0, 1, 7 if sag else 2)], [r] * (7 if sag else 2), 4, (0.72, 0.58, 0.42))


def guy(a, b):
    """Tent rope with its peg."""
    rope(a, b)
    with soft():
        rod((b[0], b[1] - 0.15, b[2]), (b[0] * 1.02, b[1] + 0.16, b[2] * 1.02), 0.03, mat="wood", segs=5)


def skin(fn, w, h, tint, mat="clay", thick=0.025):
    """A stretched hide with legs: fn(x, y) places a point of the flat shape. Both sides are modelled."""
    n = 30
    rim = []
    for i in range(n):
        a = math.tau * i / n
        r = 0.72 + 0.28 * abs(math.cos(2 * a)) ** 3 + 0.05 * math.sin(5 * a) + (0.16 if abs(a - math.pi / 2) < 0.2 else 0)
        rim.append((math.cos(a) * w / 2 * r, math.sin(a) * h / 2 * r))
    vs, tn, fs = [], [], []
    for side in (0, 1):
        for k, f in enumerate((1.0, 0.93, 0.5)):
            for x, y in rim:
                p = np.asarray(fn(x * f, y * f), float)
                q = np.asarray(fn(x * f + 0.01, y * f), float) - p
                s = np.asarray(fn(x * f, y * f + 0.01), float) - p
                nrm = np.cross(q, s)
                nrm /= max(np.linalg.norm(nrm), 1e-9)
                vs.append(p + nrm * ((thick if k else thick * 0.3) * (1 if side else -1)))
                tn.append(tuple(c * (1.22 if k == 0 else 1.0 if k == 1 else 0.86) for c in tint))
        vs.append(np.asarray(fn(0, 0), float))
        tn.append(tuple(c * 0.8 for c in tint))
    m = 3 * n + 1
    for side in (0, 1):
        for i in range(n):
            j = (i + 1) % n
            for k in (0, 1):
                f = (side * m + k * n + i, side * m + k * n + j, side * m + (k + 1) * n + j, side * m + (k + 1) * n + i)
                fs.append(f if side else f[::-1])
            f = (side * m + 2 * n + i, side * m + 2 * n + j, side * m + 3 * n)
            fs.append(f if side else f[::-1])
    for i in range(n):
        j = (i + 1) % n
        fs.append((i, j, m + j, m + i))
    bk(mat).add(vs, fs, np.clip(tn, 0, 1))


# ---------------------------------------------------------------- things of a household
def carpet(x, z, yaw, w, d, mat, edge="cloth_ochre"):
    with put(x, z, yaw), soft():
        for k, (m, g, y, p) in enumerate(((edge, 0.0, 0.055, 1), (mat, 0.14, 0.085, None))):
            sheet(m, lambda u, v: ((u - 0.5) * (w - g), y + 0.010 * math.sin(u * 17 + v * 9), (v - 0.5) * (d - g)), 10, 8, w, plain=p)


def pelt(x, z, yaw, s=1.0, tint=None):
    with put(x, z, yaw), soft():
        skin(lambda a, b: (a, 0.05 + 0.02 * math.sin(a * 7 + b * 5), b), 1.3 * s, 1.9 * s, tint or rng.choice(FUR))


def bedroll(x, z, yaw, mat="cloth_rust", fur=0):
    """Somebody sleeps on it with the feet towards +z."""
    with put(x, z, yaw), soft():
        block("clay", (0, 0.07, 0.0), (0.86, 0.12, 2.0), None, 0.05, jit(FUR[fur], 0.08), 0.012)
        px = (-0.50, -0.485, -0.41, -0.2, 0.0, 0.2, 0.41, 0.485, 0.50)
        py = (0.04, 0.155, 0.195, 0.215, 0.205, 0.215, 0.195, 0.155, 0.04)
        pz = (-0.30, -0.12, 0.08, 0.30, 0.52, 0.74, 0.94, 1.02, 1.045)

        def cover(u, v):
            i, k = round(u * 8), round(v * 8)
            return (px[i], min(py[i], (0.13, 0.04)[k - 7]) if k > 6 else py[i] + 0.012 * math.sin(k * 2.1 + i), pz[k])
        sheet(mat, cover, 8, 8, 1.0, (1.25, 1.2, 1.15), plain=0)
        sheet(mat, lambda u, v: (lambda q: (q[0] * 1.02, q[1] + 0.016, -0.32 + v * 0.26))(cover(u, 0.25)), 8, 2, 1.0, plain=1)
        sweep("clay", [(-0.34, 0.19, -0.80), (0, 0.20, -0.82), (0.34, 0.19, -0.80)], [0.09, 0.11, 0.09], 8, FUR[3])


def chest(x, z, yaw, s=1.0, tint=(0.66, 0.46, 0.34)):
    with put(x, z, yaw):
        block("wood", (0, 0.25 * s, 0), (0.95 * s, 0.46 * s, 0.56 * s), None, 0.03, jit(tint, 0.06))
        prof = [(math.cos(a) * 0.29 * s, 0.48 * s + math.sin(a) * 0.17 * s) for a in np.linspace(0, math.pi, 7)]
        vs = [(sx * 0.485 * s, y, zz) for zz, y in prof for sx in (-1, 1)]
        fs = [(k * 2, k * 2 + 1, k * 2 + 3, k * 2 + 2) for k in range(6)] + [tuple(k * 2 for k in range(7)), tuple(k * 2 + 1 for k in reversed(range(7)))]
        bk("wood").add(vs, fs, jit(tint, 0.06), [(v[0], v[2]) for v in vs])
        with soft():
            for sx in (-0.33, 0.33):
                sweep("metal", [(sx * s, 0.03, 0.295 * s)] + [(sx * s, y + 0.008, zz * 1.03) for zz, y in prof] + [(sx * s, 0.03, -0.295 * s)], [0.022 * s] * 9, 4, IRON)
            block("copper", (0, 0.45 * s, 0.30 * s), (0.14 * s, 0.16 * s, 0.04), None, 0.01)


def log_seat(x, z, yaw, w=2.1):
    """Half a trunk; the sitting side is 0.47 m above the ground."""
    with put(x, z, yaw):
        for s in (-1, 1):
            block("stone", (s * w * 0.34, 0.08, 0), (0.34, 0.3, 0.44), None, 0.08, jit(STONE_D, 0.12), 0.03)
        n, r = 10, 0.235
        ring = [(math.cos(a) * r, 0.44 + min(0.03, math.sin(a) * r)) for a in np.linspace(math.pi, math.tau, n)]
        vs, tn = [], []
        for sx in (-1, 1):
            for zz, y in ring:
                vs.append((sx * (w / 2 + rng.uniform(-.02, .02)), y, zz))
        fs = [(k, k + 1, n + k + 1, n + k) for k in range(n - 1)] + [(n - 1, 0, n, 2 * n - 1), tuple(range(n)), tuple(reversed(range(n, 2 * n)))]
        bk("wood").add(vs, fs, jit((0.56, 0.42, 0.33), 0.1), [(v[0], v[2] + v[1]) for v in vs])
        with soft():
            pel = jit(rng.choice(FUR), 0.1)
            skin(lambda a, b: (a, 0.475 - max(0, abs(b) - 0.2) * 0.9, max(-0.25, min(0.25, b))), w * 0.62, 0.78, pel, thick=0.012)


def stone_seat(x, z, yaw):
    with put(x, z, yaw):
        block("stone", (0, 0.20, 0), (0.62, 0.54, 0.50), yaw_axes(rng.uniform(-10, 10)), 0.10, jit(STONE_D, 0.12), 0.02)


def cushion_bench(x, z, yaw, mat="cloth_plum", w=2.1):
    with put(x, z, yaw):
        block("wood", (0, 0.335, 0), (w, 0.07, 0.48), None, 0.02, jit(WOOD, 0.1))
        for s in (-1, 1):
            block("wood", (s * (w / 2 - 0.16), 0.15, 0), (0.09, 0.32, 0.42), None, 0.02, jit(POLE, 0.1))
        beam("wood", (-w / 2 + 0.2, 0.15, 0), (w / 2 - 0.2, 0.15, 0), 0.07, tint=POLE)
        for s in (-1, 1):
            with soft():
                sheet(mat, lambda u, v: (s * w * 0.25 + (u - 0.5) * (w * 0.47), 0.37 + 0.105 * min(1, 7 * min(u, 1 - u, v, 1 - v) + 0.02) ** 0.5, (v - 0.5) * 0.50), 10, 8, 1.0)


def fire(x, z, r=0.85, s=1.0):
    with put(x, z):
        for i in range(11):
            a = math.tau * i / 11 + rng.uniform(-.06, .06)
            block("stone", (math.cos(a) * r, 0.11, math.sin(a) * r), (0.46, rng.uniform(0.28, 0.38), 0.30), yaw_axes(math.degrees(-a) + 90 + rng.uniform(-8, 8)), 0.08, jit(STONE_D, 0.16), 0.035)
        with soft():
            lathe("clay", (0, 0, 0), [(r * 0.86, 0.01), (r * 0.5, 0.08), (0.05, 0.12)], 12, (0.24, 0.20, 0.20), wobble=0.05)
            for i in range(6):
                a = i * 1.05 + 0.3
                rod((math.cos(a) * 0.52 * s, 0.08, math.sin(a) * 0.52 * s), (-math.cos(a) * 0.05, 0.40 * s, -math.sin(a) * 0.05), 0.065 * s, (0.30, 0.23, 0.21))
            for i, (h, rr, lx, lz) in enumerate(((0.85, 0.17, 0, 0), (0.62, 0.13, 0.17, 0.08), (0.55, 0.12, -0.15, 0.12), (0.50, 0.12, 0.02, -0.18))):
                ph = i * 1.9
                pts = [(lx * s + 0.05 * math.sin(ph + t * 5) * t, 0.10 + h * s * t, lz * s + 0.05 * math.cos(ph + t * 4) * t) for t in np.linspace(0, 1, 7)]
                sweep("glow", pts, [rr * s * f for f in (0.75, 1.0, 0.92, 0.68, 0.42, 0.2, 0.03)], 7)
        LANTERNS.append(Vector((0, 1.0, 0)))


def spit_frame(w=1.15):
    for s in (-1, 1):
        rod((s * w, -0.3, 0), (s * w, 1.06, 0), 0.055)
        for k in (-1, 1):
            rod((s * w, 1.02, 0), (s * w + 0.01, 1.30, k * 0.13), 0.035)
        rod((s * (w + 0.35), -0.1, 0.0), (s * w, 0.72, 0), 0.04)
    sweep("metal", [(-w - 0.35, 1.13, 0), (w + 0.2, 1.13, 0)], [0.022, 0.022], 6, IRON)
    sweep("metal", [(w + 0.2, 1.13, 0), (w + 0.2, 0.93, 0), (w + 0.42, 0.93, 0)], [0.022] * 3, 6, IRON)


def roast():
    """On the spit: a scurrier, brown and crisp."""
    with soft():
        n = 11
        body = [(x, 1.13 + 0.03 * math.sin(x * 5), 0) for x in np.linspace(-0.50, 0.46, n)]
        sweep("clay", body, [0.05, 0.12, 0.17, 0.185, 0.17, 0.15, 0.16, 0.175, 0.15, 0.09, 0.05], 10, (0.60, 0.30, 0.17), 1.12)
        for x, s in ((-0.30, 1.25), (0.28, 1.0)):
            for k in (-1, 1):
                sweep("clay", [(x, 1.10, k * 0.11), (x + 0.10, 0.96, k * 0.20), (x - 0.02, 0.90, k * 0.21), (x - 0.05, 0.86, k * 0.21)],
                      [0.075 * s, 0.07 * s, 0.035, 0.028], 7, (0.66, 0.35, 0.19))
        for x in (-0.14, 0.02, 0.15):
            sweep("clay", [(x, 1.13 + math.sin(a) * 0.19, math.cos(a) * 0.19) for a in np.linspace(0, math.tau, 11)], [0.011] * 11, 4, (0.86, 0.70, 0.44))


def cauldron(x, z, yaw=0):
    with put(x, z, yaw):
        top = Vector((0, 2.05, 0))
        for i in range(3):
            a = math.tau * i / 3 + 0.75
            d = Vector((math.cos(a), 0, math.sin(a)))
            rod(d * 0.95 - Vector((0, 0.15, 0)), top + Vector((0, 0.22, 0)) - d * 0.12, 0.045)
        rope(top - Vector((0, 0.02, 0)), (0, 1.22, 0))
        with soft():
            for k in (-1, 1):
                sweep("metal", [(k * 0.38, 0.86, 0), (k * 0.24, 1.10, 0), (0, 1.22, 0)], [0.016] * 3, 5, IRON)
        lathe("metal", (0, 0, 0), [(0.14, 0.34), (0.36, 0.42), (0.455, 0.60), (0.44, 0.76), (0.39, 0.84), (0.445, 0.90), (0.40, 0.90), (0.37, 0.84)], 18, (0.38, 0.33, 0.34))
        with soft():
            lathe("clay", (0, 0, 0), [(0.37, 0.79), (0.05, 0.81)], 14, (0.70, 0.40, 0.20))
            for i in range(7):
                a = i * 2.4
                lathe("clay", (math.cos(a) * 0.05 * i, 0.80, math.sin(a) * 0.05 * i), [(0.02, -0.01), (0.045, 0.01), (0.02, 0.03)], 6, rng.choice([(0.88, 0.55, 0.22), (0.50, 0.55, 0.26), (0.55, 0.30, 0.20)]))
            for i in range(6):
                a = math.tau * i / 6
                rod((math.cos(a) * 0.55, 0.06, math.sin(a) * 0.55), (math.cos(a) * 0.06, 0.16, math.sin(a) * 0.06), 0.05, (0.30, 0.23, 0.21))
                sweep("glow", [(math.cos(a) * 0.20, 0.05, math.sin(a) * 0.20), (math.cos(a + .3) * 0.19, 0.20, math.sin(a + .3) * 0.19), (math.cos(a) * 0.16, 0.34, math.sin(a) * 0.16)], [0.09, 0.07, 0.01], 6)
        for i in range(8):
            a = math.tau * (i + 0.5) / 8
            block("stone", (math.cos(a) * 0.68, 0.08, math.sin(a) * 0.68), (0.36, 0.26, 0.24), yaw_axes(math.degrees(-a) + 90), 0.06, jit(STONE_D, 0.15), 0.03)


def rack(w=3.0):
    """Drying rack: two trestles and three bars with hooks. People reach it from the front."""
    for s in (-1, 1):
        for k in (-1, 1):
            rod((s * w / 2, -0.25, k * 0.62), (s * w / 2, 2.35, -k * 0.10), 0.055)
        rod((s * w / 2, 0.95, 0.42), (s * w / 2, 0.95, -0.42), 0.04)
    for y, z in ((2.18, 0.0), (1.62, 0.34), (1.62, -0.34)):
        rod((-w / 2 - 0.25, y, z), (w / 2 + 0.25, y, z), 0.045)
    with soft():
        for x in np.arange(-w / 2 + 0.3, w / 2 - 0.1, 0.34):
            for y, z in ((2.14, 0.0), (1.58, 0.34)):
                sweep("metal", [(x, y + 0.06, z + 0.05), (x, y - 0.06, z + 0.03), (x, y - 0.14, z + 0.05), (x, y - 0.12, z + 0.10)], [0.012] * 4, 4, IRON)


def rack_meat(w=3.0):
    """What hangs there after a good day: strips, a haunch or two and a skin."""
    with soft():
        for i, x in enumerate(np.arange(-w / 2 + 0.3, w / 2 - 0.1, 0.34)):
            for (y, z), k in (((2.00, 0.03), 0), ((1.44, 0.38), 1)):
                if (i + k * 3) % 7 == 5 or (k == 1 and i > 5):
                    continue
                L = rng.uniform(0.42, 0.66)
                t = jit(rng.choice([(0.58, 0.22, 0.17), (0.66, 0.30, 0.21), (0.46, 0.20, 0.17)]), 0.1)
                if (i + k) % 4 == 0:  # haunch with its bone
                    sweep("clay", [(x, y + 0.02, z), (x, y - 0.16, z), (x, y - 0.36, z), (x, y - 0.52, z)], [0.03, 0.06, 0.125, 0.05], 8, t)
                    sweep("bone", [(x, y + 0.06, z), (x, y - 0.08, z)], [0.022, 0.018], 6, BONE)
                else:
                    sweep("clay", [(x, y + 0.02, z), (x + 0.02, y - L * 0.35, z + 0.01), (x - 0.02, y - L * 0.7, z), (x + 0.01, y - L, z)], [0.03, 0.062, 0.07, 0.02], 6, t, 0.35)
        skin(lambda a, b: (w * 0.28 + a, 1.62 + (-abs(b) * 0.97 + 0.03), -0.34 + (0.06 if b > 0 else -0.06) * min(1, abs(b) * 8)), 0.95, 1.9, FUR[1])


def hide_frame(tint=HIDE, lean=0.16):
    """A hide laced into a frame of poles to dry and be scraped; its worker stands in front."""
    def p(x, y, o=0.0):
        return (x, y, -0.12 - y * lean + o)
    for s in (-1, 1):
        rod(p(s * 0.98, -0.25), p(s * 0.98, 2.35), 0.055)
    for y in (0.38, 2.16):
        rod(p(-1.18, y, 0.05), p(1.18, y, 0.05), 0.05)
    for s in (-1, 1):
        rod((s * 0.7, -0.2, -1.25), p(s * 0.94, 1.9), 0.045)
    skin(lambda a, b: p(a, 1.27 + b, 0.03 * math.cos(a * 2) * math.cos(b * 2)), 1.72, 1.66, tint)
    with soft():
        for i in range(18):
            a = math.tau * i / 18
            r = 0.72 + 0.28 * abs(math.cos(2 * a)) ** 3
            q = (math.cos(a) * 0.84 * r, math.sin(a) * 0.81 * r)
            k = min(0.97 / max(abs(math.cos(a)), 1e-3), 0.88 / max(abs(math.sin(a)), 1e-3))
            rope(p(q[0], 1.27 + q[1]), p(math.cos(a) * k, 1.27 + math.sin(a) * k))


def wood_pile(w=1.7, rows=4):
    for j in range(rows):
        for i in range(int(w / 0.2) - j):
            x = -w / 2 + 0.1 + i * 0.2 + j * 0.1
            r = rng.uniform(0.085, 0.105)
            rod((x, 0.09 + j * 0.17, -0.42 + rng.uniform(-.05, .05)), (x, 0.09 + j * 0.17, 0.42 + rng.uniform(-.05, .05)), r, rng.choice([(0.60, 0.44, 0.34), (0.48, 0.36, 0.29), (0.70, 0.54, 0.40)]))
    for s in (-1, 1):
        rod((s * (w / 2 + 0.06), -0.2, 0), (s * (w / 2 + 0.06), 0.85, 0), 0.045)


def work_bench():
    """Strikes land at 0.98 m, the worker stands at 0.9 m in front."""
    block("wood", (0, 0.86, 0.02), (1.9, 0.10, 0.78), None, 0.025, jit((0.78, 0.60, 0.45)), 0.01)
    for sx in (-1, 1):
        for sz in (-1, 1):
            beam("wood", (sx * 0.84, -0.1, sz * 0.30), (sx * 0.80, 0.82, sz * 0.28), 0.10, tint=POLE)
    beam("wood", (-0.8, 0.28, 0), (0.8, 0.28, 0), 0.34, 0.05, tint=jit(WOOD))
    block("metal", (-0.05, 0.945, 0.28), (0.34, 0.07, 0.24), None, 0.015, IRON)
    with soft():
        skin(lambda a, b: (-0.05 + a, 0.99, 0.28 + b), 0.5, 0.34, FUR[1], thick=0.008)
        for i, x in enumerate((-0.78, -0.62, -0.47)):  # knives
            block("metal", (x, 0.925, -0.04), (0.035, 0.012, 0.26), None, 0, (0.9, 0.86, 0.84))
            block("wood", (x, 0.93, -0.23), (0.04, 0.03, 0.14), None, 0.008, (0.4, 0.28, 0.24))
        lathe("clay", (0.55, 0.91, -0.12), [(0.06, 0), (0.10, 0.09), (0.07, 0.17), (0.08, 0.20)], 9, (0.50, 0.44, 0.44))
        lathe("clay", (0.76, 0.91, 0.02), [(0.05, 0), (0.07, 0.07), (0.055, 0.13)], 8, (0.72, 0.36, 0.24))
        block("clay", (0.50, 0.34, 0), (0.5, 0.10, 0.30), None, 0.03, FUR[2], 0.01)
        block("clay", (-0.35, 0.33, 0), (0.6, 0.07, 0.28), yaw_axes(6), 0.03, FUR[3], 0.01)


def gun_rack():
    for s in (-1, 1):
        rod((s * 0.7, -0.2, 0.25), (s * 0.7, 1.25, 0), 0.045)
        rod((s * 0.7, -0.2, -0.3), (s * 0.7, 1.15, 0), 0.04)
    for y, z in ((1.12, 0.03), (0.35, 0.20)):
        rod((-0.82, y, z), (0.82, y, z), 0.04)
    for i, x in enumerate((-0.48, -0.16, 0.18, 0.50)):
        a, b = Vector((x, 0.08, 0.40)), Vector((x + 0.03, 1.55, 0.10))
        d = b - a
        if i == 2:  # a spear between the rifles
            rod(a, a + d * 1.45, 0.022, (0.52, 0.38, 0.30))
            sweep("metal", [a + d * 1.42, a + d * 1.50, a + d * 1.66], [0.02, 0.05, 0.003], 5, (0.85, 0.80, 0.78), 0.3)
            continue
        beam("wood", a, a + d * 0.24, 0.05, 0.13, (0.50, 0.34, 0.27))
        beam("metal", a + d * 0.22, a + d * 0.52, 0.055, 0.085, IRON)
        sweep("metal", [a + d * 0.5, b], [0.02, 0.016], 6, (0.50, 0.45, 0.46))
        sweep("metal", [a + d * 0.30 + Vector((0, 0.03, 0.08)), a + d * 0.50 + Vector((0, 0.03, 0.08))], [0.028, 0.032], 7, (0.35, 0.31, 0.33))


def scope():
    """Long glass on three legs, looking along +z, eyepiece at 1.5 m."""
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        rod((math.cos(a) * 0.5, -0.1, math.sin(a) * 0.5), (0, 1.36, 0), 0.032)
    sweep("copper", [(0, 1.46, -0.42), (0, 1.48, 0.05), (0, 1.52, 0.55)], [0.05, 0.065, 0.085], 9)
    sweep("metal", [(0, 1.52, 0.52), (0, 1.53, 0.64)], [0.10, 0.10], 9, IRON)


def windbreak(pts, mat="cloth_rust", h=1.9):
    """Cloth between poles along a line of points, sagging between them."""
    for x, z in pts:
        with put(x, z):
            rod((0, -0.4, 0), (rng.uniform(-.06, .06), h + 0.3, rng.uniform(-.06, .06)), 0.06)
            with soft():
                lathe("bone", (0, h + 0.28, 0), [(0.07, 0), (0.09, 0.07), (0.03, 0.17)], 7, BONE)
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        L = math.dist(a, b)
        d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
        belly = 0.20 * (1 if k % 2 else -1)

        def fn(u, v):
            x, z = a[0] + d[0] * L * u, a[1] + d[1] * L * u
            s = math.sin(math.pi * u)
            o = belly * s * math.sin(math.pi * min(1, 0.2 + v * 0.8))
            return (x - d[1] * o, (h - 0.18 * s) * (1 - v) + 0.10 * v * (0.3 + 0.7 * abs(math.sin(u * 9))), z + d[0] * o)
        sheet(mat, fn, 12, 6, L, wind=0.5)


def pennant(x, z, h=7.5, yaw=0.0, mat="cloth_rust", L=3.4):
    """Tall pole with a long split flag that one sees from far away."""
    with put(x, z, yaw):
        rod((0, -0.6, 0), (0.06, h, 0), 0.085, r2=0.05)
        for i in range(5):
            a = math.tau * i / 5
            block("stone", (math.cos(a) * 0.26, 0.08, math.sin(a) * 0.26), (0.34, 0.30, 0.26), yaw_axes(math.degrees(-a)), 0.07, jit(STONE_D, 0.15), 0.03)
        with soft():
            lathe("copper", (0.06, h, 0), [(0.06, 0), (0.12, 0.08), (0.04, 0.24), (0.01, 0.42)], 8)
            for s in (0, 1):  # two tails
                sheet(mat, lambda u, v: (0.1 + v * L * (1 - 0.18 * s), h - 0.15 - (0.55 * (s + u)) * (1 - 0.55 * v) - 0.55 * v * v - 0.30 * v * s, 0.16 * math.sin(v * 7 + s) * v), 3, 14, 1.0, wind=1.0, plain=s)


def jars(items):
    for x, z, s, kind, tint in items:
        with put(x, z):
            pot(0, 0, 0, s, tint, kind)


def barrels(items):
    for x, z, s in items:
        with put(x, z):
            barrel(0, 0, 0, s)


def sack(x, y, z, s=1.0, tint=(0.80, 0.64, 0.46)):
    lathe("clay", (x, y, z), [(0.20 * s, 0), (0.29 * s, 0.10 * s), (0.30 * s, 0.26 * s), (0.20 * s, 0.42 * s), (0.07 * s, 0.50 * s), (0.12 * s, 0.60 * s)], 9, jit(tint, 0.1), wobble=0.08)


# ---------------------------------------------------------------- tents
def tall_tent(x, z, yaw, r, h, inside, lodge=False, flag="cloth_ochre"):
    """Round tent of hide and cloth over crossing poles; one can walk in. Its door faces +z."""
    with put(x, z, yaw):
        n = 12
        slope = lambda y: max(0.02, 1 - y / h)
        door_h, door_w = min(3.0, h * 0.52), 0.98

        def half(y):  # half the door's width in metres at height y
            return door_w * (1 - min(1, y / door_h) ** 2.6) if y < door_h else 0.0

        def rad(y):
            t = y / h
            return r * (1 - t) * (1 - 0.10 * math.sin(math.pi * t))

        def wall(y, a, out=0.0):
            bow = 1 - 0.035 * abs(math.sin((a) * n / 2))  # cloth is drawn in between the poles
            q = rad(y) * bow + out
            return (math.sin(a) * q, y, math.cos(a) * q)

        def ring_cloth(mat, y0, y1, nu, nv, plain, out=0.0, zig=None, wind=0.14):
            def fn(u, v):
                y = y0 + (y1 - y0) * v
                if zig:
                    y += zig * (abs((u * n) % 1 - 0.5) * 2 - 0.5) * (1 if v > 0.5 else -1)
                y = max(y, -0.18)
                a0 = math.asin(min(0.95, half(max(0, y)) / max(rad(y), 0.1)))
                a = a0 + (math.tau - 2 * a0) * u
                return wall(y, a, out)
            sheet(mat, fn, nu, nv, r * math.tau * 0.8, plain=plain, wind=wind)

        top = h * 0.90
        ring_cloth("cloth_rust", -0.18, top, 48, 16, 0)
        with soft():
            ring_cloth("cloth_ochre", -0.16, 0.42, 48, 2, 0, 0.035)
            ring_cloth("cloth_ochre", h * 0.40, h * 0.52, 48, 2, 0, 0.03, 0.34)
            ring_cloth("cloth_rust", h * 0.435, h * 0.485, 48, 1, 1, 0.055, 0.34)
            ring_cloth("cloth_plum", h * 0.80, top + 0.02, 24, 2, 0, 0.03)
        for i in range(n):  # the poles run on past the crossing
            a = math.tau * (i + 0.5) / n if i not in (0, n - 1) else (0.30 if i == 0 else -0.30) * (3.4 / r)
            p0 = Vector(wall(-0.25, a, -0.10))
            up = Vector((math.sin(a) * rad(h * 0.93) - math.sin(a) * 0.16, h * 0.93, math.cos(a) * rad(h * 0.93) - math.cos(a) * 0.16))
            d = (up - p0).normalized()
            end = up + d * rng.uniform(0.9, 1.7) * (1.25 if lodge else 1.0)
            rod(p0, end, 0.065 if lodge else 0.05, r2=0.035)
        rope((0.3, h * 0.94, 0), (-0.3, h * 0.95, 0.05), r=0.05)
        for s in (-1, 1):  # door cloths, tied back
            a = math.asin(min(0.95, door_w / r)) * s

            def flap(u, v):
                y = v * door_h * 0.86
                w0 = half(y) * s
                base = Vector((w0, y, math.sqrt(max(0.01, rad(y) ** 2 - w0 ** 2)) + 0.05))
                wid = (0.95 - 0.5 * v) * (1 - 0.35 * math.sin(math.pi * v))
                return base + Vector((s * u * wid * 0.85, 0, -u * wid * 0.10 + 0.16 * math.sin(u * 7) * (1 - v) + 0.10 * u))
            with soft():
                sheet("cloth_ochre", flap, 7, 8, 0.9, plain=None)
        # the lacing above the door, and a horned skull for the lodge
        with soft():
            for k in range(6):
                y = door_h + 0.15 + k * 0.26
                if y < h * 0.8:
                    sweep("bone", [(-0.11, y, rad(y) + 0.045), (0.11, y + 0.03, rad(y) + 0.045)], [0.018, 0.018], 5, BONE)
        if lodge:
            y = door_h + 0.55
            zz = rad(y) + 0.20
            with soft():
                lathe("bone", (0, y - 0.28, zz), [(0.06, -0.20), (0.11, 0.0), (0.19, 0.22), (0.20, 0.38), (0.10, 0.50)], 9, BONE)
                for s in (-1, 1):
                    sweep("bone", [(s * 0.15, y + 0.06, zz), (s * 0.55, y + 0.10, zz + 0.05), (s * 0.85, y + 0.42, zz + 0.04), (s * 0.80, y + 0.85, zz)], [0.085, 0.075, 0.05, 0.008], 8, BONE)
                    lathe("dark", (s * 0.10, y - 0.02, zz + 0.145), [(0.01, -0.05), (0.05, 0), (0.01, 0.05)], 6)
        for i in range(7):  # ropes outside
            a = math.tau * (i + 1) / 8
            guy(wall(h * 0.42, a, 0.03), (math.sin(a) * (r + 1.0), 0, math.cos(a) * (r + 1.0)))
        with soft():
            lantern((0, min(3.3, h * 0.55), -0.1), 1.2, True)
            rope((0, min(3.3, h * 0.55), -0.1), (0, h * 0.95, 0), r=0.012)
            rings = [(math.sin(a) * r * k, 0.06, math.cos(a) * r * k) for k in (0.97, 0.66, 0.33) for a in np.linspace(0, math.tau, 25)[:-1]] + [(0, 0.06, 0)]
            fs = [(k * 24 + i, k * 24 + (i + 1) % 24, k * 24 + 24 + (i + 1) % 24, k * 24 + 24 + i) for k in (0, 1) for i in range(24)] + [(48 + i, 48 + (i + 1) % 24, 72) for i in range(24)]
            bk("clay").add(rings, fs, (0.60, 0.43, 0.32))
    a = math.radians(yaw)
    inside(lambda lx, lz: (x + lx * math.cos(a) + lz * math.sin(a), z - lx * math.sin(a) + lz * math.cos(a)), yaw)


def long_tent(x, z, yaw, w, d, peaks, body, trim, inside, hf=2.5, hb=1.45, hp=3.7):
    """Low wide tent of the dune people: cloth over a row of poles, open towards +z, closed on the other sides."""
    with put(x, z, yaw):
        nx = max(2, round(w / 3.4))
        px = [(i / (peaks - 1) - 0.5) * (w - 3.2) if peaks > 1 else 0.0 for i in range(peaks)]
        fx = [(i / nx - 0.5) * (w - 0.3) for i in range(nx + 1)]

        def roof(u, v):
            X, Z = (u - 0.5) * w, (v - 0.5) * d
            base = hb + (hf - hb) * v ** 0.8
            near = max(math.exp(-math.hypot(X - p, Z * 1.15) / 1.35) for p in px)
            near_f = max(math.exp(-abs(X - f) / 0.55) for f in fx)
            sag = 0.26 * (1 - near_f) * (v ** 4 + (1 - v) ** 6)
            return Vector((X, base + (hp - base) * near - sag, Z + (0.35 * v ** 6)))
        sheet(body, roof, int(w * 4), 20, w, wind=0.14)
        with soft():
            # scalloped edge along the front
            sheet(trim, lambda u, v: roof(u, 1.0) + Vector((0, 0.03 - v * (0.24 + 0.16 * abs(math.sin(u * w * 2.2))), 0.05 + 0.03 * v)), int(w * 8), 3, w, wind=1.0)
        for side in (-1, 1):
            sheet(body, lambda u, v: (lambda p: (p.x + side * 0.22 * v, p.y * (1 - v) - 0.15 * v, p.z))(roof(0.0 if side < 0 else 1.0, u * 0.97)), 14, 6, d)
        sheet(body, lambda u, v: (lambda p: (p.x, p.y * (1 - v) - 0.15 * v, p.z - 0.25 * v))(roof(u, 0.0)), int(w * 4), 6, w)
        for p in px:
            rod((p, -0.3, 0), (p, hp + 0.55, 0), 0.075)
            with soft():
                lathe("copper", (p, hp + 0.5, 0), [(0.05, 0), (0.11, 0.08), (0.03, 0.26)], 8)
        for f in fx:
            y = roof(f / w + 0.5, 1.0).y
            rod((f, -0.3, d / 2 + 0.34), (f, y + 0.08, d / 2 + 0.34), 0.06)
            guy((f, y, d / 2 + 0.36), (f * 1.04, 0, d / 2 + 1.9) if abs(f) > w * 0.3 else (f, 0, d / 2 + 1.9))
        for f in fx:
            y = roof(f / w + 0.5, 0.0).y
            rod((f, -0.3, -d / 2 + 0.08), (f, y, -d / 2 + 0.08), 0.05)
            guy((f, y, -d / 2), (f * 1.05, 0, -d / 2 - 1.7))
        with soft():
            for p in px:
                lantern((p + 0.55, hp * 0.80, 0.25), 1.1, p == px[len(px) // 2])
    a = math.radians(yaw)
    inside(lambda lx, lz: (x + lx * math.cos(a) + lz * math.sin(a), z - lx * math.sin(a) + lz * math.cos(a)), yaw)


# ---------------------------------------------------------------- sleds
def sled(L=5.6, W=1.9, cargo=True, mast=True, sail="cloth_ochre"):
    """Long sand sled on two runners with a small engine at the back (-x)."""
    for s in (-1, 1):
        z = s * W / 2
        pts = [(-L / 2 - 0.1, 0.10, z)] + [(t * L / 2, 0.06, z) for t in (-0.8, -0.3, 0.3, 0.7)] + [(L / 2 + 0.35, 0.22, z), (L / 2 + 0.95, 0.70, z), (L / 2 + 1.05, 1.18, z), (L / 2 + 0.80, 1.42, z)]
        sweep("wood", pts, [0.085] * 6 + [0.08, 0.07, 0.05], 7, (0.62, 0.44, 0.33), 1.5)
        for x in (-L * 0.40, -L * 0.13, L * 0.14, L * 0.40):
            rod((x, 0.10, z), (x + 0.03, 0.60, z * 0.90), 0.05)
        beam("wood", (-L / 2, 0.60, z * 0.90), (L / 2 + 0.2, 0.60, z * 0.90), 0.11, tint=POLE)
        rod((L / 2 + 0.2, 0.60, z * 0.90), (L / 2 + 0.98, 0.82, z), 0.045)
        for x in (-L * 0.46, -L * 0.1, L * 0.3):
            rod((x, 0.6, z * 0.95), (x, 1.12, z * 1.0), 0.04)
        rod((-L * 0.48, 1.10, z), (L * 0.32, 1.10, z), 0.035)
    for i in range(int(L / 0.30)):
        x = -L / 2 + 0.15 + i * 0.30
        block("wood", (x, 0.685, 0), (0.27, 0.06, W * 0.96 + rng.uniform(-.05, .05)), None, 0.015, jit((0.72, 0.56, 0.43), 0.12), 0.006)
    for s in (-0.36, 0.36):  # engine
        sweep("copper", [(-L / 2 - 0.55, 0.98, s), (-L / 2 - 0.25, 0.98, s), (-L / 2 + 0.25, 0.98, s), (-L / 2 + 0.5, 0.96, s)], [0.20, 0.27, 0.25, 0.14], 12)
        with soft():
            sweep("dark", [(-L / 2 - 0.565, 0.98, s), (-L / 2 - 0.55, 0.98, s)], [0.16, 0.16], 10)
        sweep("metal", [(-L / 2 - 0.1, 0.98, s), (-L / 2 + 0.02, 0.98, s)], [0.29, 0.29], 12, IRON)
    beam("metal", (-L / 2 - 0.05, 0.80, -0.6), (-L / 2 - 0.05, 0.80, 0.6), 0.16, tint=IRON)
    if cargo:
        def tarp(u, v):
            X, Z = -L * 0.20 + (u - 0.5) * L * 0.46, (v - 0.5) * W * 1.02
            e = min(1, 5 * min(u, 1 - u)) * min(1, 4 * min(v, 1 - v))
            lump = 0.92 + 0.22 * math.sin(u * 9 + 1) * math.cos(v * 5) + 0.16 * math.sin(u * 4 + v * 8)
            return (X, 0.74 + max(0.0, e) ** 0.55 * lump * 0.95, Z)
        sheet("cloth_plum" if sail == "cloth_ochre" else "cloth_teal", tarp, 24, 14, L * 0.46, wind=0.12)
        with soft():
            for k in (0.18, 0.42, 0.66, 0.86):
                sweep("clay", [tuple(np.array(tarp(k, t)) + (0, 0.02, 0)) for t in np.linspace(0, 1, 11)], [0.018] * 11, 4, (0.80, 0.66, 0.46))
    if mast:
        m = Vector((L * 0.16, 0.7, 0))
        rod(m, m + Vector((0, 7.6, 0)), 0.095, r2=0.055)
        lathe("metal", (m.x, 0.7, 0), [(0.2, 0), (0.17, 0.16), (0.11, 0.22)], 9, IRON)
        a, b = m + Vector((1.9, 1.35, 0.1)), m + Vector((-1.9, 8.4, 0.1))  # the slanting yard
        rod(a, b, 0.065, r2=0.045)
        c = m + Vector((-2.6, 1.9, 0.55))
        with soft():
            def cloth(u, v):
                p = a.lerp(b, u)
                q = p.lerp(c, v)
                return q + Vector((0, 0, 0.95 * math.sin(math.pi * v) * math.sin(math.pi * u) * 1.0))
            sheet(sail, cloth, 20, 12, 7.0, wind=0.3)
            for q in ((L / 2, 0.7, 0), (-L / 2, 0.7, W * 0.45), (-L / 2, 0.7, -W * 0.45)):
                rope(m + Vector((0, 7.3, 0)), q)
            sheet("cloth_plum", lambda u, v: m + Vector((-0.1 - v * 1.7, 7.75 - 0.36 * u * (1 - v) - 0.35 * v * v, 0.12 * math.sin(v * 8) * v)), 2, 10, 0.6, wind=1.0, plain=0)


def stall(mat, trim, sled_behind=False):
    """Trader's counter: the trader stands at z -0.55, customers in front of z 1."""
    for s in (-1, 1):
        rod((s * 1.85, -0.3, 1.25), (s * 1.85, 2.42, 1.25), 0.06)
        rod((s * 1.85, -0.3, -1.45), (s * 1.85, 2.95, -1.45), 0.06)
    awning([(-2.0, 2.95, -1.5), (2.0, 2.95, -1.5), (-2.05, 2.42, 1.45), (2.05, 2.42, 1.45)], mat, 0.16, 8, 7, 0.3)
    block("wood", (0, 0.46, 0.55), (3.3, 0.90, 0.62), None, 0.03, jit((0.66, 0.50, 0.39)), 0.008)
    block("wood", (0, 0.95, 0.56), (3.55, 0.08, 0.84), None, 0.02, jit((0.82, 0.64, 0.48)))
    with soft():
        sheet(trim, lambda u, v: ((u - 0.5) * 1.7, 1.012 - max(0, v - 0.375) * 1.05, 0.47 + min(0.54, v * 1.44)), 10, 16, 1.7, wind=0.2)
        lathe("clay", (-1.35, 0.99, 0.5), [(0.10, 0), (0.17, 0.12), (0.16, 0.26), (0.08, 0.36), (0.10, 0.40)], 10, (0.44, 0.52, 0.52))
        lathe("clay", (-1.02, 0.99, 0.62), [(0.07, 0), (0.12, 0.09), (0.11, 0.18), (0.06, 0.26)], 9, (0.74, 0.40, 0.27))
        sack(1.35, 0.99, 0.55, 0.62, (0.84, 0.70, 0.50))
        for i in range(5):  # a pile of dried strips
            block("clay", (0.72 + 0.03 * (i % 2), 1.02 + i * 0.035, 0.55), (0.34, 0.03, 0.16), yaw_axes(rng.uniform(-22, 22)), 0.008, jit((0.52, 0.22, 0.17), 0.14), 0.006)
        # scales
        sweep("copper", [(0.05, 1.0, 0.5), (0.05, 1.42, 0.5)], [0.03, 0.018], 6)
        sweep("copper", [(-0.24, 1.40, 0.5), (0.34, 1.36, 0.5)], [0.014, 0.014], 5)
        for q, y in ((-0.24, 1.18), (0.34, 1.13)):
            lathe("copper", (q, y, 0.5), [(0.04, 0), (0.12, 0.035), (0.13, 0.05)], 10)
            rope((q, y + 0.04, 0.5), (q, y + 0.23, 0.5), r=0.007)
        rod((-1.85, 2.28, 0.9), (1.85, 2.28, 0.9), 0.03)
        for i, x in enumerate(np.arange(-1.5, 1.6, 0.30)):  # hangs over the counter
            if i % 4 == 3:
                skin(lambda a, b: (x + a, 1.95 + b, 0.9 + 0.03), 0.34, 0.5, rng.choice(FUR))
            elif i % 4 == 1:
                lathe("clay", (x, 1.90, 0.9), [(0.02, -0.16), (0.07, -0.08), (0.05, 0.08), (0.02, 0.14)], 7, rng.choice(FRUIT))
                rope((x, 2.02, 0.9), (x, 2.28, 0.9), r=0.008)
            else:
                sweep("clay", [(x, 2.28, 0.9), (x + .02, 2.05, 0.9), (x, 1.80, 0.9)], [0.02, 0.05, 0.012], 6, jit((0.52, 0.22, 0.17), 0.12), 0.35)
        lantern((-1.85, 2.38, 1.42), 1.05, True)
    for q, zz, s in ((2.35, -0.6, 0.85), (2.45, 0.35, 0.6)):
        crate(q, 0, zz, s * 0.8, rng.uniform(-12, 12))
    sack(-2.35, 0, 0.2, 1.1)
    sack(-2.25, 0, -0.45, 1.0, (0.70, 0.54, 0.40))
    sack(-2.72, 0, -0.2, 0.9, (0.86, 0.72, 0.52))
    if not sled_behind:
        with soft():
            sheet(trim, lambda u, v: ((u - 0.5) * 3.7, 2.9 - v * 2.75, -1.46 - 0.10 * math.sin(u * 14) * v), 24, 6, 3.7, wind=0.3)


def string_of_lights(a, b, sag=0.5, n=6):
    with soft():
        a, b = Vector(a), Vector(b)
        pts = [a.lerp(b, t) - Vector((0, 4 * sag * t * (1 - t), 0)) for t in np.linspace(0, 1, 2 * n + 1)]
        sweep("clay", pts, [0.012] * len(pts), 4, (0.4, 0.32, 0.28))
        for k, p in enumerate(pts[1:-1]):
            if k % 2 == 0:
                lathe("glow", p - Vector((0, 0.24, 0)), [(0.04, 0), (0.085, 0.07), (0.07, 0.17)], 6)
                lathe("metal", p - Vector((0, 0.075, 0)), [(0.09, 0), (0.02, 0.07)], 6, IRON)
            else:
                t = rng.uniform(0.26, 0.34)
                sheet(("cloth_rust", "cloth_ochre", "cloth_plum")[k % 3] if GROUP[-1].endswith("ridgefire") else ("cloth_teal", "cloth_ochre", "cloth_plum")[k % 3],
                      lambda u, v: p + Vector(((u - 0.5) * 0.30 * (1 - v), -v * t, 0.0)), 2, 2, 0.3, wind=0.1, plain=0)


def growth(spots):
    """Dry grass, agaves and stones: (x, z, size, kind)."""
    with soft():
        for x, z, s, kind in spots:
            if kind == "agave":
                agave(x, 0, z, s)
                continue
            for i in range(3):
                q = (x + rng.uniform(-.7, .7) * s, z + rng.uniform(-.7, .7) * s)
                if kind == "grass":
                    tuft(q[0], 0, q[1], s * rng.uniform(0.9, 1.5))
                else:
                    k = s * rng.uniform(0.3, 0.75)
                    block("stone", (q[0], k * 0.18, q[1]), (k * 1.3, k * 0.9, k), yaw_axes(rng.uniform(0, 180)), k * 0.22, jit(STONE_D, 0.16), k * 0.08)


def target():
    """Three bales with a hide on them that has rings painted on it; the hunters keep their eye in here."""
    for x, y in ((-0.55, 0.32), (0.55, 0.32), (0.0, 0.94)):
        block("clay", (x, y, 0), (1.05, 0.60, 0.66), None, 0.06, jit(STRAW, 0.10), 0.03)
    for s in (-1, 1):
        rod((s * 1.2, -0.3, 0.0), (s * 1.2, 1.9, 0.0), 0.05)
    rod((-1.35, 1.78, 0), (1.35, 1.78, 0), 0.04)
    with soft():
        skin(lambda a, b: (a, 1.02 + b, 0.40), 1.5, 1.45, FUR[3])
        for r, t, z in ((0.44, (0.72, 0.25, 0.17), 0.45), (0.30, (0.92, 0.82, 0.64), 0.46), (0.16, (0.72, 0.25, 0.17), 0.47)):
            bk("clay").add([(math.cos(a) * r, 1.02 + math.sin(a) * r, z) for a in np.linspace(0, math.tau, 19)[:-1]], [tuple(range(18))], t)
        for x, y in ((0.06, 1.10), (-0.12, 0.93), (0.25, 0.82), (-0.31, 1.24)):
            block("dark", (x, y, 0.48), (0.05, 0.05, 0.02))


def hide_bundles():
    """Rolled hides, tied up for the trader."""
    for x, y, t in ((-0.34, 0.20, 1), (0.10, 0.20, 0), (0.54, 0.20, 2), (-0.12, 0.54, 3), (0.33, 0.54, 1)):
        L = rng.uniform(1.2, 1.5)
        sweep("clay", [(x, y, -L / 2), (x, y + 0.01, 0), (x, y, L / 2)], [0.19, 0.21, 0.19], 10, jit(FUR[t], 0.08))
        with soft():
            for z in (-0.35, 0.35):
                sweep("clay", [(x + math.cos(a) * 0.215, y + math.sin(a) * 0.215, z) for a in np.linspace(0, math.tau, 11)], [0.014] * 11, 4, (0.86, 0.70, 0.44))


def dye_line(pts, h=3.3):
    """Long cloths, freshly dyed, in the wind between high poles."""
    mats = ("cloth_teal", "cloth_plum", "cloth_ochre", "cloth_rust")
    for x, z in pts:
        with put(x, z):
            rod((0, -0.5, 0), (0, h + 0.25, 0), 0.07)
    k = 0
    for a, b in zip(pts, pts[1:]):
        rope((a[0], h, a[1]), (b[0], h, b[1]), 0.12, 0.018)
        L = math.dist(a, b)
        d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
        for i in range(int(L / 1.25)):
            t0 = (i + 0.5) * 1.25 / L
            long = rng.uniform(2.1, 2.7)
            with soft():
                def cloth(u, v):
                    t = t0 + (u - 0.5) * 1.0 / L
                    blow = (0.10 + 0.55 * v * v) * (0.8 + 0.25 * math.sin(u * 3 + k))
                    return (a[0] + d[0] * L * t - d[1] * blow, h - 0.48 * t * (1 - t) + 0.02 - v * long + 0.12 * v * v, a[1] + d[1] * L * t + d[0] * blow + 0.07 * math.sin(v * 7 + k))
                sheet(mats[k % 4], cloth, 5, 10, 1.0, wind=0.7, plain=k // 4 % 2 if k % 3 else None)
            k += 1


def wind_wheel(h=6.2):
    """The dune people wait for the wind to turn; this tells them. It faces +z."""
    rod((0, -0.6, 0), (0, h, 0), 0.11, r2=0.07)
    for i in range(3):
        a = math.tau * i / 3 + 0.4
        rod((math.cos(a) * 1.1, -0.2, math.sin(a) * 1.1), (0, 1.9, 0), 0.06)
    sweep("metal", [(0, h, -0.5), (0, h, 0.42)], [0.06, 0.06], 7, IRON)
    with soft():
        lathe("copper", (0, h - 0.14, 0.42), [(0.05, 0), (0.16, 0.06), (0.16, 0.22), (0.05, 0.28)], 10)
        for i in range(8):
            a = math.tau * i / 8
            d, e = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            c = Vector((0, h, 0.42))
            rod(c + d * 0.1, c + d * 1.75, 0.025)
            sheet(("cloth_ochre", "cloth_plum")[i % 2], lambda u, v: c + d * (0.45 + 1.25 * v) + e * (u * (0.30 + 0.42 * v)) + Vector((0, 0, 0.20 * u)), 3, 5, 0.6, plain=0)
        rod((0, h, -0.4), (0, h, -1.9), 0.03)
        sheet("cloth_teal", lambda u, v: (0.05 * math.sin(v * 6), h - 0.42 + u * 0.84 * (0.55 + 0.45 * v), -1.1 - v * 1.25), 3, 6, 0.8, wind=0.8, plain=0)


def pen(x, z, r, gap):
    """Round pen for calves, sick animals and whoever bites. gap: where it is open, in degrees from +z."""
    n = 13
    at_ = [(x + math.sin(math.radians(gap + 20 + 320 * i / n)) * r, z + math.cos(math.radians(gap + 20 + 320 * i / n)) * r) for i in range(n + 1)]
    for i, p in enumerate(at_):
        with put(*p):
            rod((0, -0.5, 0), (rng.uniform(-.05, .05), 1.45 + (0.5 if i in (0, n) else rng.uniform(-.1, .1)), rng.uniform(-.05, .05)), 0.085)
    for a, b in zip(at_, at_[1:]):
        for y in (0.45, 0.85, 1.22):
            rod((a[0], y + rng.uniform(-.06, .06), a[1]), (b[0], y + rng.uniform(-.06, .06), b[1]), 0.05)


# ---------------------------------------------------------------- the camps
def seats(x, z, r, sides, log):
    for s in sides:
        q = {"W": (-r, 0, 90), "N": (0, -r, 0), "E": (r, 0, 90)}.get(s)
        if q:
            log(x + q[0], z + q[1], q[2])
        else:
            stone_seat(x + (-1.95 if s == "SW" else 1.95), z + 2.05, 40 if s == "SW" else -40)


def ridgefire():
    """Hunters under the western cliffs: tall rust-red tents, a gate of bones, hides and rifles."""
    key = GROUP[-1]
    fire(0, 0)
    seats(0, 0, 2.6, ("W", "N", "E", "SW", "SE"), log_seat)
    with put(0, 0):
        spit_frame()
    with group(key + "_meat_spit"), put(0, 0):
        roast()
    cauldron(-5.2, 3.0, -45)  # no leg where the cook stands
    with put(-6.35, 2.2, 70):
        block("wood", (0, 0.62, 0), (1.3, 0.07, 0.6), None, 0.02, jit(WOOD))
        for s in (-1, 1):
            block("wood", (s * 0.5, 0.28, 0), (0.08, 0.62, 0.5), None, 0.02, jit(POLE))
        with soft():
            for i in range(4):
                lathe("clay", (-0.45 + i * 0.28, 0.655, rng.uniform(-.1, .1)), [(0.06, 0), (0.10, 0.05), (0.11, 0.07), (0.07, 0.03)], 9, rng.choice([(0.70, 0.40, 0.28), (0.50, 0.44, 0.42)]))

    def lodge(f, yaw):
        carpet(*f(0, 0.5), yaw, 2.3, 3.4, "cloth_plum")
        pelt(*f(-2.0, 1.55), yaw + 70, 0.75, FUR[1])
        pelt(*f(2.0, 2.0), yaw - 60, 0.70, FUR[2])
        jars([(*f(-2.0, -2.75), 1.0, 2, (0.74, 0.44, 0.30)), (*f(-2.55, -2.3), 0.8, 0, (0.46, 0.52, 0.54)), (*f(1.75, -2.85), 0.9, 1, (0.60, 0.42, 0.34)), (*f(2.35, -2.55), 1.1, 2, (0.78, 0.50, 0.34))])
        with put(*f(0, 0), yaw):  # hides and the horns of old hunts on the walls
            wall = lambda ang, y, o: (math.sin(ang) * (4.1 * (1 - y / 7.4) * 0.90 - o), y, math.cos(ang) * (4.1 * (1 - y / 7.4) * 0.90 - o))
            for ang, y, w, t in ((2.35, 1.75, 1.5, 0), (-2.35, 1.75, 1.5, 1), (math.pi, 2.15, 1.3, 2), (1.45, 1.8, 1.4, 1), (-1.45, 1.8, 1.4, 2)):
                with soft():
                    skin(lambda a, b: wall(ang - a / 3.0, y + b, 0.16), w, 1.5, FUR[t], thick=0.015)
            for ang in (1.9, -1.9):
                with soft():
                    q = Vector(wall(ang, 2.1, 0.22))
                    side = Vector((math.cos(ang), 0, -math.sin(ang)))
                    for k in (-1, 1):
                        sweep("bone", [q, q + side * k * 0.28 + Vector((0, 0.08, 0)), q + side * k * 0.42 + Vector((0, 0.40, 0))], [0.06, 0.05, 0.008], 7, BONE)
        bedroll(*f(-1.9, -0.95), yaw, "cloth_ochre", 0)
        bedroll(*f(1.9, -0.95), yaw, "cloth_plum", 2)
        pelt(*f(0, -2.2), yaw, 0.85, FUR[1])
        chest(*f(-0.75, -2.95), yaw, 0.95)
        chest(*f(0.55, -3.0), yaw + 6, 0.8, (0.56, 0.36, 0.28))
        chest(*f(2.75, 0.75), yaw - 75, 0.85)
        with put(*f(-2.75, 0.9)):
            sack(0, 0, 0, 1.0)
            sack(0.45, 0, 0.35, 0.8, (0.66, 0.48, 0.36))
        with put(*f(0, -1.15)):
            lathe("wood", (0, 0, 0), [(0.22, 0), (0.14, 0.06), (0.14, 0.28), (0.44, 0.31), (0.44, 0.36)], 14, jit(WOOD))
            with soft():
                lathe("clay", (0.1, 0.36, 0.05), [(0.05, 0), (0.09, 0.06), (0.05, 0.14), (0.06, 0.17)], 8, (0.44, 0.52, 0.52))
                lathe("clay", (-0.16, 0.36, -0.08), [(0.03, 0), (0.05, 0.06), (0.045, 0.06)], 7, (0.72, 0.40, 0.28))
    tall_tent(0, -9.5, 0, 4.1, 7.4, lodge, True)

    def two_beds(blankets):
        def inside(f, yaw):
            for s, b, fur in ((-1, blankets[0], 1), (1, blankets[1], 0)):
                bedroll(*f(s * 0.95, -0.60), yaw, b, fur)
            chest(*f(0, -2.0), yaw, 0.75)
            pelt(*f(0, 1.1), yaw + 90, 0.72)
            with put(*f(1.75, 0.55)):
                sack(0, 0, 0, 0.75)
        return inside
    tall_tent(-9, -5, 61, 2.95, 5.7, two_beds(("cloth_plum", "cloth_ochre")))
    tall_tent(9, -5, -61, 2.95, 5.9, two_beds(("cloth_ochre", "cloth_rust")))

    def trader(f, yaw):
        bedroll(*f(0, -0.55), yaw, "cloth_plum", 3)
        chest(*f(-1.25, -0.4), yaw + 80, 0.75)
        with put(*f(1.3, -0.3)):
            sack(0, 0, 0, 0.8)
    tall_tent(10.4, 4.0, -112, 2.4, 4.7, trader)

    with put(-9.8, 4.2, 113):
        rack()
    with group(key + "_meat_rack"), put(-9.8, 4.2, 113):
        rack_meat()
    with put(-6.5, 9.2, 145):
        hide_frame()
    with put(-8.9, 8.4, 128):
        hide_frame((0.52, 0.35, 0.27), 0.2)
    with put(4.4, 6.9, 180):
        work_bench()
    with put(2.35, 7.5, 200):
        gun_rack()
    with put(-4.3, -5.9, 20):
        wood_pile()
    with put(7.5, 10.8, -45):
        stall("cloth_rust", "cloth_ochre")
    barrels(((4.55, -5.0, 1.15), (5.4, -5.3, 1.1), (5.0, -4.35, 0.95)))
    jars(((6.0, -4.4, 0.85, 2, (0.74, 0.44, 0.30)), (4.0, -5.7, 0.9, 0, (0.60, 0.42, 0.34))))
    with put(-11.9, -10.9, 225):
        scope()
    windbreak([(-13.2, -8.0), (-14.1, -5.0), (-14.5, -1.8), (-14.3, 1.5), (-13.6, 4.6), (-12.3, 7.4)])
    windbreak([(5.6, -13.0), (8.6, -11.6), (11.4, -9.6), (13.4, -7.0)], "cloth_ochre")
    # gate of two great ribs; the sand all around is full of them
    for s in (-1, 1):
        x = s * 2.9
        with put(x, 14.6):
            sweep("bone", [(s * 0.1, -0.9, 0), (s * 0.55, 1.2, 0), (s * 0.55, 2.8, 0.05), (-s * 0.15, 4.4, 0.05), (-s * 1.5, 5.6, 0), (-s * 2.5, 6.0, 0)], [0.36, 0.33, 0.28, 0.22, 0.14, 0.04], 10, BONE)
            for i in range(6):
                a = i * 1.05
                block("stone", (s * 0.2 + math.cos(a) * 0.45, 0.10, math.sin(a) * 0.45), (0.5, 0.42, 0.4), yaw_axes(math.degrees(-a)), 0.1, jit(STONE_D, 0.15), 0.04)
            with soft():
                lantern((-s * 0.05, 4.0, 0.35), 1.3, s > 0)
                rope((-s * 0.05, 4.0, 0.35), (-s * 0.12, 4.35, 0.05), r=0.02)
                sheet("cloth_rust", lambda u, v: (s * 0.45 + (u - 0.5) * 0.8, 3.2 - v * 1.9 - 0.25 * (1 - abs(u - 0.5) * 2) * v, 0.42 + 0.06 * math.sin(v * 6)), 4, 8, 0.8, wind=0.9, plain=None)
    pennant(-4.9, 12.9, 8.0, 20, "cloth_rust")
    pennant(-12.6, -9.0, 9.0, 35, "cloth_ochre")
    pennant(6.0, -7.6, 8.2, 10, "cloth_rust")
    with put(0, 0):
        string_of_lights((6.7, 2.75, 9.0), (8.6, 3.0, -2.9), 0.55, 7)
    with put(-3.2, 9.4):  # skulls on a pole
        rod((0, -0.3, 0), (0, 2.3, 0), 0.05)
        with soft():
            for y, s in ((2.25, 1.0), (1.75, 0.8)):
                lathe("bone", (0, y - 0.1, 0.07), [(0.05 * s, -0.16 * s), (0.09 * s, 0), (0.14 * s, 0.16 * s), (0.08 * s, 0.28 * s)], 8, BONE)
                for k in (-1, 1):
                    sweep("bone", [(k * 0.1 * s, y + 0.06, 0.05), (k * 0.32 * s, y + 0.10, 0.05), (k * 0.40 * s, y + 0.34 * s, 0.05)], [0.045 * s, 0.035 * s, 0.006], 6, BONE)


    with put(-10.6, 14.2, 150):
        target()
    with put(-11.0, 6.6, 25):
        hide_bundles()
    # the beast whose ribs became the gate
    build_marks.skeleton(-20.5, -3.0, 8, 0.44, 7)
    with soft():  # stones along the way in, and a light at its end
        for z in (13.0, 11.6, 10.2, 8.8):
            for s in (-1, 1):
                k = rng.uniform(0.30, 0.42)
                block("stone", (s * 2.05 + rng.uniform(-.1, .1), k * 0.2, z), (k * 1.2, k, k), yaw_axes(rng.uniform(0, 90)), 0.07, jit(STONE_D, 0.14), 0.03)
    growth([(-15.2, 3.0, 1.1, "grass"), (-15.6, -2.4, 0.9, "agave"), (-14.2, 8.8, 1.0, "stone"), (-5.2, -13.8, 1.2, "stone"), (3.9, -14.3, 1.1, "grass"), (13.0, -9.6, 1.0, "agave"),
            (13.9, 1.4, 1.0, "stone"), (14.5, 6.9, 1.1, "grass"), (11.6, 13.6, 0.9, "grass"), (5.4, 16.2, 0.9, "stone"), (-6.9, 16.3, 1.1, "grass"), (-12.8, 11.4, 0.8, "agave"),
            (-17.4, 6.6, 1.3, "stone"), (-17.0, -10.8, 1.2, "grass"), (-8.0, -9.4, 0.8, "grass"), (4.6, 17.8, 0.8, "agave")])


def longsled():
    """Dune people on the edge of the sand sea: low striped tents, and the sleds that brought them."""
    key = GROUP[-1]
    fire(0, 0)
    seats(0, 0, 2.6, ("W", "N", "E", "SW", "SE"), cushion_bench)
    with put(0, 0):
        spit_frame()
    with group(key + "_meat_spit"), put(0, 0):
        roast()
    for x, z, yaw, w, d, m in ((-3.9, 1.9, 35, 1.6, 2.3, "cloth_plum"), (4.0, -2.2, 40, 1.5, 2.1, "cloth_teal")):
        carpet(x, z, yaw, w, d, m)

    def hall(f, yaw):
        for lx, m in ((-1.5, "cloth_plum"), (1.5, "cloth_rust"), (0.0, "cloth_teal")):
            carpet(*f(lx, 0.9 if lx else -1.4), yaw, 2.6, 2.3 if lx else 1.7, m)
        bedroll(*f(-3.9, -0.65), yaw, "cloth_ochre", 3)
        bedroll(*f(3.9, -0.65), yaw, "cloth_plum", 1)
        chest(*f(-2.55, -2.05), yaw, 0.95)
        chest(*f(2.4, -2.05), yaw, 0.95, (0.50, 0.34, 0.30))
        chest(*f(5.0, 1.1), yaw - 90, 0.85)
        with put(*f(0, 0.2)):
            lathe("copper", (0, 0, 0), [(0.30, 0), (0.20, 0.05), (0.10, 0.12), (0.10, 0.26), (0.48, 0.32), (0.50, 0.37), (0.45, 0.35)], 18)
            with soft():
                lathe("copper", (0.08, 0.36, 0), [(0.07, 0), (0.12, 0.08), (0.09, 0.18), (0.04, 0.24), (0.05, 0.28)], 10)
                for a in (1.5, 3.1, 4.6):
                    lathe("clay", (math.cos(a) * 0.3, 0.36, math.sin(a) * 0.3), [(0.025, 0), (0.045, 0.06), (0.04, 0.06)], 7, (0.44, 0.56, 0.54))
        for s in (-1, 1):  # two low seats where one sits on the carpet's edge
            with put(*f(s * 1.2, 1.3), yaw):
                block("wood", (0, 0.18, 0), (0.62, 0.36, 0.46), None, 0.03, jit(POLE))
                with soft():
                    sheet("cloth_plum", lambda u, v: ((u - 0.5) * 0.66, 0.37 + 0.105 * min(1, 7 * min(u, 1 - u, v, 1 - v) + 0.02) ** 0.5, (v - 0.5) * 0.50), 8, 8, 0.7)
        with put(*f(-4.95, 0.8)):
            sack(0, 0, 0, 1.0)
            sack(0.1, 0, 0.55, 0.85, (0.66, 0.50, 0.38))
        jars([(*f(1.1, -2.2), 0.9, 2, (0.46, 0.56, 0.54)), (*f(-1.1, -2.25), 0.9, 2, (0.74, 0.44, 0.30))])
    long_tent(0, -9.2, 0, 11.2, 5.6, 3, "cloth_teal", "cloth_plum", hall)

    def sleepers(f, yaw):
        for lx, m, fur in ((-1.7, "cloth_teal", 0), (0, "cloth_plum", 3), (1.7, "cloth_ochre", 1)):
            bedroll(*f(lx, -0.25), yaw, m, fur)
        for lx in (-0.85, 0.85):
            chest(*f(lx, -1.35), yaw, 0.62)
    long_tent(-10.5, -2.5, 90, 6.0, 4.0, 2, "cloth_ochre", "cloth_plum", sleepers, 2.35, 1.3, 3.2)

    def kitchen(f, yaw):
        with put(*f(-1.5, -1.1), yaw):
            block("wood", (0, 0.45, 0), (2.2, 0.88, 0.6), None, 0.03, jit((0.66, 0.50, 0.39)))
            block("wood", (0, 0.92, 0), (2.4, 0.07, 0.75), None, 0.02, jit((0.82, 0.64, 0.48)))
            with soft():
                for i, x in enumerate((-0.95, -0.6, -0.2, 0.35, 0.8)):
                    lathe("clay", (x, 0.955, rng.uniform(-.12, .12)), [(0.09, 0), (0.14, 0.10), (0.10, 0.24), (0.05, 0.30), (0.07, 0.33)] if i % 2 else [(0.07, 0), (0.15, 0.07), (0.16, 0.09), (0.09, 0.04)], 10, rng.choice([(0.74, 0.44, 0.30), (0.46, 0.56, 0.54), (0.60, 0.42, 0.34)]))
        with put(*f(1.4, -1.0)):
            sack(0, 0, 0, 1.05)
            sack(0.6, 0, 0.1, 0.95, (0.70, 0.54, 0.40))
            sack(0.3, 0, 0.55, 0.85, (0.88, 0.74, 0.54))
        carpet(*f(0.2, 0.9), yaw, 3.0, 1.6, "cloth_rust")
        chest(*f(2.45, 0.6), yaw - 90, 0.8)
    long_tent(10.4, -1.5, -90, 6.0, 4.0, 2, "cloth_teal", "cloth_ochre", kitchen, 2.35, 1.3, 3.2)
    cauldron(6.3, 3.5)
    with put(9.2, 4.4, -120):  # clay oven
        lathe("clay", (0, 0, 0), [(0.85, -0.2), (0.86, 0.30), (0.78, 0.65), (0.55, 0.98), (0.25, 1.14), (0.16, 1.18), (0.15, 1.55), (0.20, 1.60)], 18, (0.78, 0.52, 0.38), wobble=0.015)
        with soft():
            lathe("glow", (0, 0.34, 0.62), [(0.18, 0), (0.22, 0.12), (0.10, 0.28)], 9)
            for a in np.linspace(0, math.pi, 7):
                block("stone", (math.cos(a) * 0.34, 0.34 + math.sin(a) * 0.36, 0.84 - 0.13 * math.sin(a)), (0.20, 0.17, 0.20), None, 0.04, jit(STONE_D, 0.12))
    with put(-9.3, 4.2, 114):
        rack()
    with group(key + "_meat_rack"), put(-9.3, 4.2, 114):
        rack_meat()
    with put(-4.8, 7.6, 148):
        hide_frame((0.74, 0.54, 0.38))
    with put(-11.6, 9.0, 118):
        sled()
    with put(-5.2, 13.4, 170):
        sled(mast=False, sail="cloth_plum")
    with put(6.5, 11.5, -30):
        stall("cloth_teal", "cloth_plum", True)
        with at((0.2, 0, -2.85)):
            sled(5.0, 1.8, False, True, "cloth_ochre")
            crate(-1.4, 0.72, 0, 0.7, 8)
            crate(-0.5, 0.72, 0.1, 0.6, -14)
            barrel(1.9, 0.72, 0.1, 0.8)
            sack(1.3, 0.72, -0.4, 0.8)
    barrels(((5.2, -5.35, 1.0),))
    jars(((5.95, -5.0, 1.05, 2, (0.46, 0.56, 0.54)), (4.6, -5.95, 1.0, 2, (0.74, 0.44, 0.30)), (5.5, -6.0, 1.1, 0, (0.60, 0.42, 0.34)), (6.5, -5.6, 0.9, 1, (0.78, 0.50, 0.34))))
    with put(11.9, -9.9, 135):
        scope()
    windbreak([(13.9, 3.6), (14.6, 6.4), (14.4, 9.4), (13.2, 12.0)], "cloth_ochre", 1.8)
    windbreak([(-13.9, -7.2), (-12.4, -9.8), (-10.2, -11.6)], "cloth_ochre", 1.8)
    pennant(-7.2, -5.8, 8.0, 15, "cloth_plum", 3.0)
    pennant(1.0, 14.6, 8.4, 25, "cloth_ochre", 3.6)
    pennant(7.6, -6.0, 7.6, 10, "cloth_teal", 3.0)
    with put(0, 0):
        string_of_lights((-5.5, 2.45, -6.1), (-8.1, 2.3, -0.3), 0.45, 5)
        string_of_lights((5.5, 2.45, -6.1), (8.1, 2.3, -4.3), 0.3, 4)


    dye_line([(-15.7, -5.4), (-16.0, -1.2), (-15.8, 3.0), (-15.0, 7.0)])
    with put(8.8, -14.4, 25):
        wind_wheel()
    growth([(-14.2, -8.6, 1.1, "grass"), (-7.6, -13.4, 1.0, "stone"), (3.2, -14.0, 1.2, "grass"), (15.0, 1.6, 0.9, "agave"), (15.8, 8.2, 1.2, "grass"), (12.2, 14.2, 1.0, "stone"),
            (-0.6, 17.6, 1.0, "grass"), (-9.6, 15.6, 1.0, "stone"), (-15.8, 11.6, 0.9, "agave"), (14.2, -6.4, 1.0, "stone"), (11.2, -15.2, 1.0, "grass"), (-16.8, 9.2, 1.0, "grass")])


def herder():
    """Beside Jorru's tent: his two helpers, a fire, and what a herd needs."""
    fire(5.2, 5.0, 0.72, 0.85)
    for x, z, yaw in ((5.2, 2.9, 0), (7.3, 5.0, 90)):
        log_seat(x, z, yaw)
    stone_seat(5.2 - 1.95, 5.0 + 2.05, 40)
    with put(5.2, 5.0):  # kettle over the fire
        for s in (-1, 1):
            rod((0, -0.2, s * 0.95), (0, 1.45, s * 0.95), 0.045)
        rod((0, 1.42, -1.1), (0, 1.42, 1.1), 0.035)
        with soft():
            rope((0, 1.42, 0), (0, 1.16, 0))
            lathe("metal", (0, 0.78, 0), [(0.10, 0), (0.22, 0.08), (0.22, 0.24), (0.10, 0.33), (0.03, 0.38)], 12, (0.40, 0.35, 0.36))

    def inside(f, yaw):
        for s, b, fur in ((-1, "cloth_plum", 3), (1, "cloth_ochre", 0)):
            bedroll(*f(s * 0.95, -0.60), yaw, b, fur)
        chest(*f(0, -1.55), yaw, 0.7)
    long_tent(8.2, -4.0, -45, 4.6, 3.8, 2, "cloth_ochre", "cloth_plum", inside, 2.3, 1.2, 3.0)
    with put(-6.9, 3.9, 75):  # trough with a hand pump
        block("wood", (0, 0.10, 0), (2.5, 0.12, 0.72), None, 0.02, jit(WOOD))
        for s in (-1, 1):
            block("wood", (0, 0.33, s * 0.36), (2.6, 0.46, 0.08), None, 0.02, jit(WOOD))
            block("wood", (s * 1.25, 0.33, 0), (0.08, 0.46, 0.72), None, 0.02, jit(WOOD))
        bk("clay").add([(-1.2, 0.47, -0.32), (1.2, 0.47, -0.32), (1.2, 0.47, 0.32), (-1.2, 0.47, 0.32)], [(3, 2, 1, 0)], (0.30, 0.44, 0.46))
        lathe("metal", (1.62, 0, 0), [(0.16, -0.1), (0.14, 0.9), (0.18, 0.95), (0.16, 1.12), (0.05, 1.2)], 10, IRON)
        sweep("metal", [(1.62, 0.92, 0), (1.35, 0.92, 0), (1.18, 0.74, 0)], [0.05, 0.05, 0.045], 7, IRON)
        sweep("metal", [(1.62, 1.12, 0), (1.9, 1.3, 0), (2.25, 1.02, 0)], [0.025] * 3, 6, IRON)
    with put(-7.4, -3.6, 100):  # combed wool on a line
        for s in (-1, 1):
            rod((s * 1.5, -0.3, 0), (s * 1.5, 1.95, 0), 0.06)
        rod((-1.7, 1.80, 0), (1.7, 1.80, 0), 0.04)
        for i, x in enumerate(np.arange(-1.2, 1.3, 0.40)):
            t = jit((FUR[3], FUR[1], FUR[0])[i % 3], 0.08)
            L = rng.uniform(0.85, 1.15)
            sweep("clay", [(x, 1.86, 0.0), (x, 1.70, 0.09), (x, 1.78 - L * 0.5, 0.08), (x + .02, 1.78 - L, 0.07)], [0.06, 0.13, 0.17, 0.09], 9, t, 0.45)
    for i, (x, z, y, yaw) in enumerate(((-4.3, 7.9, 0, 12), (-5.5, 7.5, 0, 20), (-4.9, 8.7, 0, 5), (-4.8, 7.9, 0.62, 30))):  # fodder
        with put(x, z, yaw):
            block("clay", (0, y + 0.31, 0), (1.05, 0.60, 0.66), None, 0.06, jit(STRAW, 0.10), 0.03)
            with soft():
                for k in (-0.3, 0.3):
                    sweep("clay", [(k, y + 0.02, 0.345), (k, y + 0.61, 0.345), (k, y + 0.625, 0), (k, y + 0.61, -0.345), (k, y + 0.02, -0.345)], [0.014] * 5, 4, (0.5, 0.36, 0.28))
    with put(-3.3, 8.9, -30):
        sack(0, 0, 0, 1.0)
        sack(0.55, 0, 0.1, 0.9, (0.66, 0.48, 0.36))
    pennant(-2.6, -8.6, 7.0, 20, "cloth_ochre", 2.6)
    pen(-5.5, -17.0, 4.4, 20)
    with put(-7.4, -18.2, 40):
        block("clay", (0, 0.31, 0), (1.05, 0.60, 0.66), None, 0.06, jit(STRAW, 0.10), 0.03)
    with put(-3.4, -18.6, -30):
        block("wood", (0, 0.24, 0), (1.5, 0.48, 0.6), None, 0.03, jit(WOOD))
        bk("clay").add([(-0.68, 0.49, -0.23), (0.68, 0.49, -0.23), (0.68, 0.49, 0.23), (-0.68, 0.49, 0.23)], [(3, 2, 1, 0)], (0.30, 0.44, 0.46))
    with soft():  # loose straw where the animals eat
        for cx, cz, n in ((-7.0, -17.0, 26), (-4.9, 6.9, 22), (-6.4, 5.4, 12)):
            for i in range(n):
                block("clay", (cx + rng.gauss(0, 0.9), 0.035, cz + rng.gauss(0, 0.9)), (rng.uniform(0.25, 0.5), 0.02, 0.03), yaw_axes(rng.uniform(0, 180)), 0, jit(STRAW, 0.15))
    growth([(-9.6, -7.4, 1.1, "grass"), (1.4, -12.0, 1.0, "grass"), (12.4, -7.6, 1.0, "stone"), (11.6, 2.4, 1.0, "grass"), (9.4, 9.2, 0.9, "agave"), (1.2, 11.0, 1.0, "grass"),
            (-8.6, 9.6, 1.0, "stone"), (-11.4, 4.0, 1.1, "grass"), (-0.4, -15.6, 0.9, "agave"), (-11.2, -14.6, 1.0, "stone")])


def main():
    reset()
    for key, fn in (("camp_ridgefire", ridgefire), ("camp_longsled", longsled), ("camp_herder", herder)):
        with region(key), draped():
            fn()
    finish("kessara_camps.glb", rays=6 if "draft" in sys.argv else 20, alone=True)


if __name__ == "__main__":
    main()
