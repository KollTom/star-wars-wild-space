# Shared modelling kit for the Kessara overhaul: mesh buckets, masonry, props, cliffs, baking, export.
# All coordinates are Godot space: x east, y up, z south.
import math
import os
import random
import sys

import bpy  # before bmesh and mathutils, which it provides
import bmesh
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "models", "worlds", "kessara")
TEX = os.path.join(ROOT, "assets", "textures", "kessara")
SUN = Vector((0.74, 0.44, 0.50)).normalized()  # direction to the sun, same as KessaraLook.TO_SUN
rng = random.Random(7)
nrng = np.random.default_rng(7)


def save_png(path, rgb):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new("t", w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    px = np.ones((h, w, 4), "f")
    px[..., :3] = np.clip(rgb, 0, 1)
    img.pixels.foreach_set(px[::-1].ravel())  # row 0 is the top of the picture (north)
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def fft_noise(n, beta, stretch=(1.0, 1.0), seed=0):
    """Tileable noise, 0..1. Higher beta is smoother."""
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(n) * n
    k = np.hypot(f[:, None] * stretch[0], f[None, :] * stretch[1])
    k[0, 0] = 1.0
    spec = np.fft.fft2(r.standard_normal((n, n))) / k ** beta
    spec[0, 0] = 0
    v = np.fft.ifft2(spec).real
    lo, hi = np.percentile(v, [1, 99])
    return np.clip((v - lo) / (hi - lo), 0, 1)


def worley(n, cells, seed, warp=0.0, aspect=1.0):
    """Tileable cell id and edge distance (in tile units)."""
    r = np.random.default_rng(seed)
    cy = max(1, int(cells * aspect))
    gx, gy = np.meshgrid(np.arange(cells), np.arange(cy))
    px = ((gx + 0.5 + r.uniform(-0.42, 0.42, gx.shape)) / cells).ravel()
    py = ((gy + 0.5 + r.uniform(-0.42, 0.42, gy.shape)) / cy).ravel()
    ax = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(ax, ax)
    x = x + (fft_noise(n, 1.9, seed=seed + 1) - 0.5) * warp
    y = y + (fft_noise(n, 1.9, seed=seed + 2) - 0.5) * warp
    d1 = np.full((n, n), 9.0, "f")
    d2 = d1.copy()
    idx = np.zeros((n, n), int)
    for i in range(len(px)):
        dx = np.abs(x - px[i]) % 1.0
        dy = np.abs(y - py[i]) % 1.0
        dx = np.minimum(dx, 1 - dx)
        dy = np.minimum(dy, 1 - dy)
        d = np.hypot(dx, dy)
        near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d))
        d1 = np.where(near, d, d1)
        idx[near] = i
    return idx, d2 - d1, len(px)


def height_to_normal(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-dx, -dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


# ---------------------------------------------------------------- mesh buckets
class Bucket:
    def __init__(self):
        self.v, self.f, self.uv, self.tint, self.n = [], [], [], [], 0
        self.sheets = set()  # faces that already face outwards

    def add(self, verts, faces, tint, uv=None):
        verts = np.asarray(verts, float).reshape(-1, 3)
        self.v.append(verts)
        self.f += [tuple(i + self.n for i in f) for f in faces]
        self.uv.append(np.zeros((len(verts), 2)) if uv is None else np.asarray(uv, float))
        t = np.asarray(tint, float)
        self.tint.append(np.broadcast_to(t, (len(verts), 3)).copy())
        self.n += len(verts)


B = {}          # (group, material) -> Bucket; groups become separate objects "<group>__<material>"
COLS = {}       # group -> collision Bucket
GROUP = ["city"]


class group:
    """with group("booth_vendor"): everything built inside becomes its own object."""
    def __init__(self, name):
        self.name = name

    def __enter__(self):
        GROUP.append(self.name)

    def __exit__(self, *_):
        GROUP.pop()


def bk(mat):
    return B.setdefault((GROUP[-1], mat), Bucket())


class at:
    """with at((x, y, z), yaw): build in local space (front is +z), then everything new is turned and moved there."""
    def __init__(self, pos, yaw=0.0):
        self.pos, self.ax = np.asarray(pos, float), yaw_axes(yaw)

    def _all(self):
        return list(B.values()) + list(COLS.values())

    def __enter__(self):
        self.old = {id(b): len(b.v) for b in self._all()}
        self.lights = len(LANTERNS)

    def __exit__(self, *_):
        for b in self._all():
            for i in range(self.old.get(id(b), 0), len(b.v)):
                b.v[i] = b.v[i] @ self.ax + self.pos
        for i in range(self.lights, len(LANTERNS)):
            LANTERNS[i] = Vector(np.array(LANTERNS[i]) @ self.ax + self.pos)


class _Col:
    into = None  # lamp posts and loose props collect their collision in bodies of their own

    def add(self, *a):
        COLS.setdefault(self.into if self.into and not GROUP[-1].startswith(("booth", "mark")) else GROUP[-1], Bucket()).add(*a)


COL = _Col()


def jit(tint, amt=0.05):
    k = 1 + rng.uniform(-amt, amt)
    return tuple(c * k * (1 + rng.uniform(-amt, amt) * 0.35) for c in tint)


def _chamfer_topology():
    signs = [(a, b, c) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    vid = {(s, i): k * 3 + i for k, s in enumerate(signs) for i in range(3)}
    pos = {}
    for s in signs:
        for i in range(3):
            p = [x * 0.8 for x in s]
            p[i] = s[i]
            pos[vid[(s, i)]] = Vector(p)
    faces = []
    for i in range(3):
        j, k = (i + 1) % 3, (i + 2) % 3
        for sg in (-1, 1):
            q = []
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                s = [0, 0, 0]
                s[i], s[j], s[k] = sg, a, b
                q.append(vid[(tuple(s), i)])
            faces.append(q)
        for a in (-1, 1):
            for b in (-1, 1):
                s0, s1 = [0, 0, 0], [0, 0, 0]
                s0[i], s0[j], s0[k] = -1, a, b
                s1[i], s1[j], s1[k] = 1, a, b
                s0, s1 = tuple(s0), tuple(s1)
                faces.append([vid[(s0, j)], vid[(s1, j)], vid[(s1, k)], vid[(s0, k)]])
    for s in signs:
        faces.append([vid[(s, 0)], vid[(s, 1)], vid[(s, 2)]])
    out = []
    for f in faces:
        a, b, c = (pos[x] for x in f[:3])
        mid = sum((pos[x] for x in f), Vector()) / len(f)
        out.append(f if (b - a).cross(c - a).dot(mid) > 0 else f[::-1])
    return signs, out


CH_SIGNS, CH_FACES = _chamfer_topology()
BOX_F = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]


def yaw_axes(deg):
    a = math.radians(deg)
    return np.array([[math.cos(a), 0, -math.sin(a)], [0, 1, 0], [math.sin(a), 0, math.cos(a)]])


def block(mat, center, size, axes=None, bevel=0.05, tint=(1, 1, 1), warp=0.0, col=False):
    """Chamfered box. axes rows are the local x/y/z directions; texture runs along local x."""
    axes = np.eye(3) if axes is None else np.asarray(axes, float)
    h = np.asarray(size, float) / 2
    b = min(bevel, h.min() * 0.6)
    c = np.asarray(center, float)
    if mat and b <= 0:  # no chamfer: six plain faces
        co = np.array([np.array(s) * h for s in CH_SIGNS])
        ids = [i for f in BOX_F for i in f]
        off = rng.uniform(0, 7)
        uv = np.array([np.delete(co[i], (0, 0, 1, 1, 2, 2)[k // 4]) for k, i in enumerate(ids)]) + off
        w = co @ axes
        faces = []
        for k, f in enumerate(BOX_F):  # six loose faces: nothing later could tell their outside, so turn them here
            out = np.cross(w[f[1]] - w[f[0]], w[f[2]] - w[f[0]]) @ w[list(f)].mean(0) > 0
            faces.append(tuple(range(k * 4, k * 4 + 4))[::1 if out else -1])
        b = bk(mat)
        b.sheets.update(range(len(b.f), len(b.f) + 6))
        b.add(c + w[ids], faces, tint, uv)
    elif mat:
        vs, uv = [], []
        off = rng.uniform(0, 7)
        for s in CH_SIGNS:
            w = np.array([rng.uniform(-warp, warp) for _ in range(3)])
            for i in range(3):
                p = np.array(s) * (h - b)
                p[i] = s[i] * h[i]
                p = p + w
                vs.append(c + p @ axes)
                uv.append([(p[1], p[2]), (p[0], p[2]), (p[0], p[1])][i])
        bk(mat).add(vs, CH_FACES, tint, np.array(uv) + off)
    if col:
        COL.add([c + (np.array(s) * h) @ axes for s in CH_SIGNS], BOX_F, (1, 1, 1))


def beam(mat, a, b, w=0.2, h=None, tint=(1, 1, 1), bevel=0.02, col=False, warp=0.0):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    up = Vector((0, 1, 0)) if abs(d.y) < 0.95 else Vector((0, 0, 1))
    side = d.cross(up).normalized()
    up = side.cross(d)
    block(mat, (a + b) / 2, ((b - a).length, h or w, w), [d, up, side], bevel, tint, warp, col)


def lathe(mat, center, prof, segs=16, tint=(1, 1, 1), col=False, wobble=0.0, tint_fn=None):
    """prof: (radius, y) from bottom to top."""
    c = np.asarray(center, float)
    vs, uv, tn, fs = [], [], [], []
    ph = rng.uniform(0, 6)
    for j, (r, y) in enumerate(prof):
        for i in range(segs):
            a = math.tau * i / segs
            rr = r * (1 + wobble * math.sin(3 * a + ph + y * 0.4))
            vs.append(c + np.array([rr * math.cos(a), y, rr * math.sin(a)]))
            uv.append((a * max(p[0] for p in prof), y))
            tn.append(tint_fn(a, y) if tint_fn else tint)
    for j in range(len(prof) - 1):
        for i in range(segs):
            k = (i + 1) % segs
            fs.append((j * segs + i, (j + 1) * segs + i, (j + 1) * segs + k, j * segs + k))
    n = (len(prof) - 1) * segs
    fs.append(tuple(range(segs)))
    fs.append(tuple(n + i for i in reversed(range(segs))))
    if mat:
        bk(mat).add(vs, fs, tn, uv)
    if col:
        COL.add(vs, fs, (1, 1, 1))


def gridbox(mat, lo, hi, step=1.0, tint=(1, 1, 1), taper=0.0, col=False):
    """Box with subdivided faces so baked occlusion has vertices to live on. taper insets the top."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    mid = (lo + hi) / 2

    def shape(p):
        k = (p[1] - lo[1]) / (hi[1] - lo[1]) * taper
        return np.array([p[0] - np.sign(p[0] - mid[0]) * k, p[1], p[2] - np.sign(p[2] - mid[2]) * k])

    for i in range(3):
        j, k = (i + 1) % 3, (i + 2) % 3
        nj, nk = (max(1, int(round((hi[q] - lo[q]) / step))) for q in (j, k))
        for side in (0, 1):
            vs, fs = [], []
            for a in range(nj + 1):
                for b in range(nk + 1):
                    p = np.zeros(3)
                    p[i] = (lo, hi)[side][i]
                    p[j] = lo[j] + (hi[j] - lo[j]) * a / nj
                    p[k] = lo[k] + (hi[k] - lo[k]) * b / nk
                    vs.append(shape(p))
            for a in range(nj):
                for b in range(nk):
                    q = [a * (nk + 1) + b, (a + 1) * (nk + 1) + b, (a + 1) * (nk + 1) + b + 1, a * (nk + 1) + b + 1]
                    fs.append(q if side else q[::-1])
            b = bk(mat)
            b.sheets.update(range(len(b.f), len(b.f) + len(fs)))
            b.add(vs, fs, tint, np.array(vs)[:, [j, k]])
    if col:
        COL.add([shape((lo, hi)[x][0:1].tolist() + (lo, hi)[y][1:2].tolist() + (lo, hi)[z][2:3].tolist())
                 for x in (0, 1) for y in (0, 1) for z in (0, 1)], BOX_F, (1, 1, 1))


def floor(mat, poly, y, step=1.2, tint=(1, 1, 1), thick=1.0, skirt=0.0):
    """Paved polygon with interior vertices; also adds a collision slab. skirt: depth of the retaining wall that closes its edge."""
    pts = []
    n = len(poly)
    for i in range(n):
        a, b = Vector(poly[i]), Vector(poly[(i + 1) % n])
        m = max(1, int((b - a).length / step))
        pts += [a.lerp(b, k / m) for k in range(m)]
    nb = len(pts)

    def inside(x, z):
        c = False
        for i in range(n):
            (x0, z0), (x1, z1) = poly[i], poly[(i + 1) % n]
            if (z0 > z) != (z1 > z) and x < (x1 - x0) * (z - z0) / (z1 - z0) + x0:
                c = not c
        return c

    xs, zs = [p[0] for p in poly], [p[1] for p in poly]
    x = min(xs) + step * 0.5
    while x < max(xs):
        z = min(zs) + step * 0.5
        while z < max(zs):
            if inside(x, z):
                pts.append(Vector((x, z)))
            z += step
        x += step
    res = delaunay_2d_cdt(pts, [(i, (i + 1) % nb) for i in range(nb)], [], 1, 1e-5)
    vs = [(p.x, y, p.y) for p in res[0]]
    fs = []
    for f in res[2]:
        a, b, c = (res[0][i] for i in f[:3])
        up = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        fs.append(tuple(f) if up < 0 else tuple(reversed(f)))
    bk(mat).add(vs, fs, tint, [(v[0], v[2]) for v in vs])
    COL.add(vs, fs, (1, 1, 1))
    low = [(v[0], y - thick, v[2]) for v in vs]
    COL.add(low, [tuple(reversed(f)) for f in fs], (1, 1, 1))
    if skirt:
        rows = max(1, round(skirt / 1.5))
        vs = [(p.x, y - 0.02 - skirt * k / rows, p.y) for k in range(rows + 1) for p in pts[:nb]]
        fs = [(k * nb + i, (k + 1) * nb + i, (k + 1) * nb + (i + 1) % nb, k * nb + (i + 1) % nb) for k in range(rows) for i in range(nb)]
        bk("stone").add(vs, fs, STONE_D)
        COL.add(vs, fs, (1, 1, 1))


# ---------------------------------------------------------------- masonry
STONE = (0.79, 0.61, 0.43)
STONE_D = (0.70, 0.51, 0.38)
WOOD = (0.72, 0.58, 0.46)
IRON = (0.42, 0.36, 0.36)


def seg_axes(a, b):
    d = Vector((b[0] - a[0], 0, b[1] - a[1])).normalized()
    out = Vector((-d.z, 0, d.x))  # left of travel seen from above is inside; this points to the right-hand side
    return d, out


def stone_wall(a, b, y0, y1, thick=0.9, course=0.72, tint=STONE):
    """Coursed blocks along a->b with the visible face on the +out side, in front of a solid core."""
    d, out = seg_axes(a, b)
    L = math.dist(a, b)
    ax = [d, (0, 1, 0), out]
    y, k = y0, 0
    while y < y1 - 0.05:
        h = min(course * rng.choice((0.7, 0.9, 1.0, 1.0, 1.25)) * rng.uniform(0.92, 1.08), y1 - y)
        if y1 - (y + h) < 0.25:
            h = y1 - y
        x = -rng.uniform(0, 0.6)
        while x < L:
            w = rng.choice((0.6, 0.9, 1.2, 1.5, 2.3)) * rng.uniform(0.85, 1.15) * (1.15 if y < y0 + 1 else 1.0)
            x0, x1 = max(x, 0), min(x + w, L)
            if L - x1 < 0.35:
                x1, w = L, L - x
            if x1 - x0 > 0.12:
                p = Vector((a[0], y + h / 2, a[1])) + d * ((x0 + x1) / 2) + out * (rng.uniform(-0.05, 0.05) - (0.10 if rng.random() < 0.08 else 0))
                t = jit(tint if rng.random() > 0.22 else rng.choice((STONE_D, STONE_D, (0.86, 0.72, 0.56), (0.74, 0.47, 0.35))), 0.09)
                block("stone", p, (x1 - x0 - 0.03, h - 0.03, thick), ax, 0.07, t, 0.018)
            x += w
        y += h
        k += 1
    m = Vector((a[0], (y0 + y1) / 2, a[1])) + d * (L / 2)
    block("stone", m, (L, y1 - y0 - 0.04, thick - 0.2), ax, 0.02, (0.42, 0.29, 0.23))
    block(None, m, (L, y1 - y0, thick), ax, col=True)


def coping(a, b, y, w=1.15, h=0.26):
    d, out = seg_axes(a, b)
    L = math.dist(a, b)
    n = max(1, int(L / 1.25))
    for i in range(n):
        p = Vector((a[0], y + h / 2, a[1])) + d * (L * (i + 0.5) / n)
        block("stone", p, (L / n - 0.03, h, w), [d, (0, 1, 0), out], 0.07, jit((0.86, 0.69, 0.51), 0.06), 0.02, True)


def parapet(pts, y, h=0.85, posts=True):
    for a, b in zip(pts, pts[1:]):
        stone_wall(a, b, y - 0.5, y + h, 0.5, 0.46, (0.82, 0.64, 0.46))
        coping(a, b, y + h, 0.72, 0.18)
    if posts:
        for p in pts:
            block("stone", (p[0], y + 0.35, p[1]), (0.95, 1.9, 0.95), yaw_axes(rng.uniform(0, 40)), 0.10, jit(STONE), 0.03, True)
            block("stone", (p[0], y + 1.38, p[1]), (1.12, 0.22, 1.12), yaw_axes(rng.uniform(0, 40)), 0.08, jit((0.86, 0.69, 0.51)), 0.02)


def railing(pts, y, post=1.05):
    """Timber rail; y may be a number or one height per point."""
    ys = y if isinstance(y, (list, tuple)) else [y] * len(pts)
    for i in range(len(pts) - 1):
        a = Vector((pts[i][0], ys[i], pts[i][1]))
        b = Vector((pts[i + 1][0], ys[i + 1], pts[i + 1][1]))
        n = max(1, round((b - a).length / 2.1))
        for k in range(n + 1):
            p = a.lerp(b, k / n)
            beam("wood", p - Vector((0, 0.2, 0)), p + Vector((rng.uniform(-.03, .03), post + 0.08, 0)), 0.17, tint=jit(WOOD), bevel=0.03)
        for hh, w in ((post - 0.06, 0.14), (post * 0.52, 0.11)):
            up = Vector((0, hh, 0))
            beam("wood", a + up, b + up, w, tint=jit(WOOD), warp=0.015)
        m, up = (a + b) / 2, Vector((0, 1, 0))
        d = (b - a).normalized()
        s = d.cross(up).normalized()
        block(None, m + up * 0.55, ((b - a).length, 1.1, 0.16), [d, s.cross(d), s], col=True)


def stairs(a, b, y0, y1, width, steps):
    """From bottom centre a to top centre b. Real slabs to look at, a smooth ramp to walk on."""
    d, out = seg_axes(a, b)
    run, rise = math.dist(a, b) / steps, (y1 - y0) / steps
    for i in range(steps):
        x = -width / 2
        while x < width / 2 - 0.05:
            w = min(rng.uniform(1.0, 2.3), width / 2 - x)
            if width / 2 - (x + w) < 0.5:
                w = width / 2 - x
            p = Vector((a[0], y0 + rise * (i + 1) - 0.14, a[1])) + d * (run * (i + 0.5) + 0.02) + out * (x + w / 2)
            block("stone", p, (w - 0.02, 0.28, run + 0.10), [out, (0, 1, 0), -d], 0.035, jit((0.85, 0.67, 0.50), 0.08), 0.008)
            x += w
    m = Vector((a[0], y0, a[1])).lerp(Vector((b[0], y1, b[1])), 0.5)
    sl = (Vector((b[0], y1, b[1])) - Vector((a[0], y0, a[1])))
    sd = sl.normalized()
    up = Vector(out).cross(sd)
    up = up if up.y > 0 else -up
    block("stone", m - up * 0.42, (sl.length, 0.5, width - 0.05), [sd, up, out], 0.02, (0.45, 0.32, 0.25))
    block(None, m - up * 0.30, (sl.length + 0.1, 0.6, width), [sd, up, out], col=True)


def arched_opening(center, yaw, w, h, kind, frame=0.24, depth=0.16):
    """Window or door applied to a wall: dark or plank panel in a proud stone surround."""
    ax = yaw_axes(yaw)
    c = np.asarray(center, float)
    r = w / 2
    pts = [(-r, 0), (r, 0)] + [(r * math.cos(t), h - r + r * math.sin(t)) for t in np.linspace(0, math.pi, 11)]
    off = 0.03
    v = [c + np.array([x, y, off]) @ ax for x, y in pts] + [c + np.array([x, y, -0.4]) @ ax for x, y in pts]
    n = len(pts)
    fs = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    bk({"door": "wood", "lit": "amber"}.get(kind, "dark")).add(v, fs, (0.62, 0.46, 0.36) if kind == "door" else (1, 1, 1),
                                                [(y, x) for x, y in pts] * 2)
    if kind == "door":
        for yy in (0.45, h * 0.62):
            block("metal", c + np.array([0, yy, 0.05]) @ ax, (w * 0.9, 0.09, 0.05), ax, 0.01, IRON)
        block("metal", c + np.array([r * 0.55, h * 0.42, 0.10]) @ ax, (0.09, 0.22, 0.09), ax, 0.02, (0.9, 0.7, 0.4))
    st = jit((0.86, 0.70, 0.55), 0.04)
    m = max(2, int((h - r) / 0.42))
    for sx in (-1, 1):
        for i in range(m):
            block("stone", c + np.array([sx * (r + frame / 2 - 0.02), (h - r) * (i + 0.5) / m, depth / 2 - 0.05]) @ ax,
                  (frame * rng.uniform(0.95, 1.25), (h - r) / m - 0.015, depth + 0.1), ax, 0.03, jit(st, 0.07))
    k = 7 if w < 1.6 else 11
    for i in range(k):
        t = math.pi * (i + 0.5) / k
        rad = np.array([math.cos(t), math.sin(t), 0])
        tan = np.array([-math.sin(t), math.cos(t), 0])
        p = rad * (r + frame / 2 - 0.02) + np.array([0, h - r, depth / 2 - 0.05])
        block("stone", c + p @ ax, (frame * 1.15, math.pi * (r + frame / 2) / k - 0.012, depth + 0.1),
              [rad @ ax, tan @ ax, np.array([0, 0, 1.0]) @ ax], 0.03, jit(st, 0.07))
    if kind != "door":
        block("stone", c + np.array([0, -0.08, depth / 2]) @ ax, (w + frame * 2.4, 0.16, depth + 0.24), ax, 0.04, jit(st))


# ---------------------------------------------------------------- props
LANTERNS = []


def lantern(p, s=1.0, light=False):
    """Hanging lantern, p is the hook."""
    p = Vector(p)
    beam("metal", p, p - Vector((0, 0.16 * s, 0)), 0.03 * s, tint=IRON, bevel=0)
    lathe("metal", p - Vector((0, 0.32 * s, 0)), [(0.19 * s, 0), (0.17 * s, 0.05 * s), (0.05 * s, 0.17 * s)], 6, IRON)
    lathe("glow", p - Vector((0, 0.64 * s, 0)), [(0.09 * s, 0), (0.125 * s, 0.32 * s)], 6)
    lathe("metal", p - Vector((0, 0.70 * s, 0)), [(0.09 * s, 0), (0.14 * s, 0.03 * s), (0.12 * s, 0.07 * s)], 6, IRON)
    for i in range(3):
        a = math.tau * i / 3
        o = Vector((math.cos(a), 0, math.sin(a)))
        beam("metal", p + o * 0.10 * s - Vector((0, 0.64 * s, 0)), p + o * 0.135 * s - Vector((0, 0.31 * s, 0)), 0.018 * s, tint=IRON, bevel=0)
    if light:
        LANTERNS.append(p - Vector((0, 0.5 * s, 0)))


def palm(x, y, z, h=7.0, lean=0.9):
    a = rng.uniform(0, math.tau)
    o = Vector((math.cos(a), 0, math.sin(a))) * lean
    n = 9
    pts = [Vector((x, y - 0.2, z)) + Vector((0, h * k / n, 0)) + o * (k / n) ** 2 for k in range(n + 1)]
    for k, (p, q) in enumerate(zip(pts, pts[1:])):  # ringed trunk
        r = 0.26 - 0.12 * k / n
        lathe("wood", p, [(r * 0.86, 0), (r * 1.12, (q - p).y * 0.92), (r * 0.8, (q - p).y)], 7, jit((0.62, 0.46, 0.36), 0.08))
        q.y = p.y + h / n
    block(None, (x, y + h * 0.3, z), (0.45, h * 0.6, 0.45), col=True)
    top = pts[-1]
    for i in range(19):
        b = math.tau * i / 19 * 2 + rng.uniform(-0.15, 0.15)
        d = Vector((math.cos(b), 0, math.sin(b)))
        side = Vector((-d.z, 0, d.x))
        up, L = 0.1 + 1.1 * (i / 19) + rng.uniform(-0.1, 0.1), rng.uniform(2.3, 3.1)
        m = 9
        vs, fs = [], []
        for k in range(m + 1):  # notched edges read as leaflets
            t = k / m
            c = top + d * (L * t * (1 - 0.12 * t)) + Vector((0, up * t * 1.6 - (1.5 + 0.7 * up) * t * t, 0))
            w = (0.34 * math.sin(math.pi * min(1, 0.10 + t * 0.9)) + 0.02) * (0.55 if k % 2 and k < m else 1.0)
            drop = Vector((0, -0.7 * w, 0)) + d * (0.16 if k % 2 == 0 else 0)
            vs += [c - side * w + drop, c, c + side * w + drop]
        for k in range(m):
            for q in (0, 1):
                fs.append((k * 3 + q, k * 3 + q + 1, k * 3 + q + 4, k * 3 + q + 3))
        bk("leaf").add(vs, fs, jit((0.40, 0.50, 0.26) if i % 5 else (0.60, 0.52, 0.28), 0.14))
    for i in range(5):
        b = math.tau * i / 5
        lathe("clay", top + Vector((math.cos(b) * 0.2, -0.35, math.sin(b) * 0.2)), [(0.05, -0.12), (0.13, 0), (0.05, 0.12)], 6, (0.62, 0.38, 0.22))


def agave(x, y, z, s=1.0):
    vs, fs = [], []
    for i in range(14):
        a = i * 2.4
        el = 0.25 + 0.95 * i / 14
        d = np.array([math.cos(a) * math.cos(el), math.sin(el), math.sin(a) * math.cos(el)])
        side = np.array([-math.sin(a), 0, math.cos(a)]) * 0.07 * s
        base = np.array([x, y, z]) + d * 0.05
        L = s * (0.85 - 0.25 * i / 14)
        n = len(vs)
        vs += [base - side, base + side, base + d * L * 0.5 + side * 1.2 - np.array([0, 0.02, 0]), base + d * L * 0.5 - side * 1.2, base + d * L]
        fs += [(n, n + 1, n + 2, n + 3), (n + 3, n + 2, n + 4)]
    bk("leaf").add(vs, fs, jit((0.42, 0.55, 0.42), 0.1))


def bench(x, y, z, yaw, w=1.8):
    ax = yaw_axes(yaw)
    c = np.array([x, y, z])
    block("wood", c + np.array([0, 0.45, 0]) @ ax, (w, 0.09, 0.42), ax, 0.02, jit(WOOD, 0.1), 0.01)
    for s in (-1, 1):
        block("stone", c + np.array([s * w * 0.36, 0.2, 0]) @ ax, (0.22, 0.42, 0.36), ax, 0.04, jit(STONE_D, 0.1), 0.01)
    block(None, c + np.array([0, 0.25, 0]) @ ax, (w, 0.5, 0.42), ax, col=True)


def table(x, y, z, r=0.55, stools=3):
    lathe("wood", (x, y, z), [(0.25, 0), (0.08, 0.1), (0.08, 0.66), (0.2, 0.70), (r, 0.72), (r, 0.79)], 12, jit(WOOD, 0.1))
    block(None, (x, y + 0.4, z), (r * 1.5, 0.8, r * 1.5), col=True)
    for i in range(stools):
        a = math.tau * i / stools + rng.uniform(-0.3, 0.3)
        q = (x + math.cos(a) * (r + 0.42), y, z + math.sin(a) * (r + 0.42))
        lathe("wood", q, [(0.17, 0), (0.12, 0.2), (0.12, 0.40), (0.20, 0.42), (0.20, 0.48)], 8, jit((0.60, 0.46, 0.37), 0.1))
    lathe("clay", (x + 0.1, y + 0.79, z - 0.1), [(0.05, 0), (0.07, 0.1), (0.06, 0.16)], 6, (0.42, 0.46, 0.46))


def banner(x, y, z, yaw, h=2.2, w=0.7, mat="cloth_rust"):
    """Hanging cloth, y is its upper edge."""
    ax = yaw_axes(yaw)
    c = np.array([x, y, z])
    vs, uv, fs, m = [], [], [], 6
    for k in range(m + 1):
        t = k / m
        for s in (-1, 1):
            vs.append(c + np.array([s * w / 2, -h * t - (0.25 if k == m and s < 0 else 0), 0.05 * math.sin(t * 5)]) @ ax)
            uv.append(((s + 1) * w / 2, t * 0.95))
    for k in range(m):
        fs.append((k * 2, k * 2 + 1, k * 2 + 3, k * 2 + 2))
    bk(mat).add(vs, fs, (1, 1, 1), uv)
    beam("wood", c + np.array([-w * 0.62, 0.02, 0]) @ ax, c + np.array([w * 0.62, 0.02, 0]) @ ax, 0.06, tint=WOOD)


def own_col(name):
    def wrap(fn):
        def run(*a, **k):
            old, COL.into = COL.into, name
            fn(*a, **k)
            COL.into = old
        return run
    return wrap


@own_col("lamps")
def lamp_post(x, y, z, yaw, light=True, h=3.7):
    d = Vector((math.cos(math.radians(yaw)), 0, -math.sin(math.radians(yaw))))
    b = Vector((x, y, z))
    lathe("stone", b, [(0.34, -0.1), (0.32, 0.18), (0.20, 0.26)], 8, STONE_D)
    beam("wood", b, b + Vector((0, h, 0)), 0.15, tint=(0.5, 0.42, 0.38), bevel=0.04)
    top = b + Vector((0, h - 0.18, 0))
    beam("wood", top - d * 0.2, top + d * 0.95, 0.11, tint=(0.5, 0.42, 0.38))
    beam("wood", top - Vector((0, 0.6, 0)), top + d * 0.6, 0.08, tint=(0.5, 0.42, 0.38))
    lantern(top + d * 0.85, 1.15, light)
    block(None, b + Vector((0, h / 2, 0)), (0.3, h, 0.3), col=True)


def pot(x, y, z, s=1.0, tint=(0.78, 0.45, 0.30), kind=0):
    prof = [[(0.16, 0), (0.33, 0.24), (0.35, 0.42), (0.22, 0.66), (0.15, 0.74), (0.21, 0.82), (0.14, 0.80)],
            [(0.22, 0), (0.38, 0.18), (0.40, 0.34), (0.33, 0.48), (0.37, 0.54), (0.28, 0.50)],
            [(0.14, 0), (0.22, 0.30), (0.24, 0.62), (0.13, 0.92), (0.10, 1.05), (0.16, 1.12), (0.09, 1.10)]][kind]
    lathe("clay", (x, y, z), [(r * s, h * s) for r, h in prof], 12, jit(tint, 0.10))
    if s >= 0.8:
        block(None, (x, y + prof[-1][1] * s / 2, z), (0.5 * s, prof[-1][1] * s, 0.5 * s), col=True)


@own_col("props")
def barrel(x, y, z, s=1.0):
    lathe("wood", (x, y, z), [(0.28 * s, 0), (0.35 * s, 0.25 * s), (0.37 * s, 0.48 * s), (0.35 * s, 0.70 * s), (0.28 * s, 0.95 * s), (0.25 * s, 0.90 * s)], 12, jit(WOOD, 0.1))
    for h, r in ((0.17, 0.345), (0.78, 0.345)):
        lathe("metal", (x, y + h * s, z), [(r * s, -0.03 * s), (r * s + 0.012, 0), (r * s, 0.05 * s)], 12, IRON)
    block(None, (x, y + 0.45 * s, z), (0.6 * s, 0.9 * s, 0.6 * s), col=True)


@own_col("props")
def crate(x, y, z, s=0.8, yaw=0.0, mat="wood"):
    ax = yaw_axes(yaw)
    block(mat, (x, y + s / 2, z), (s * 1.15, s, s), ax, 0.03, jit((0.80, 0.63, 0.48) if mat == "wood" else (0.62, 0.58, 0.55), 0.1), col=True)
    for sy in (0.08, 0.92):
        block(mat, (x, y + s * sy, z), (s * 1.22, s * 0.13, s * 1.07), ax, 0.02, jit((0.6, 0.46, 0.36), 0.1))


def goods(x0, x1, y, z, ax, o, palette, r=0.09):
    """Heaped round goods in a shallow tray in local stall space."""
    c = np.array([(x0 + x1) / 2, y, z])
    block("wood", o + c @ ax, (x1 - x0, 0.14, 0.62), ax, 0.02, jit((0.85, 0.66, 0.48)))
    tint = rng.choice(palette)
    x = x0 + r * 1.3
    while x < x1 - r:
        for zz in (-0.18, 0.02, 0.2):
            p = np.array([x + rng.uniform(-.03, .03), y + 0.10 + rng.uniform(0, 0.09), z + zz])
            lathe("clay", o + p @ ax, [(r * 0.55, -r * 0.8), (r, 0), (r * 0.55, r * 0.8)], 6, jit(tint, 0.18))
        x += r * 1.9


def awning(corners, mat, sag=0.35, nx=10, nz=7, valance=0.28, tint=(1, 1, 1)):
    """Sagging cloth over four corners (back-left, back-right, front-left, front-right) with a scalloped front."""
    bl, br, fl, fr = (Vector(c) for c in corners)
    vs, uv, fs = [], [], []
    wid = (br - bl).length
    for j in range(nz + 2):
        t = min(j / nz, 1.0)
        for i in range(nx * 2 + 1):
            s = i / (nx * 2)
            p = bl.lerp(br, s).lerp(fl.lerp(fr, s), t)
            p.y -= sag * 4 * s * (1 - s) * (0.35 + 0.65 * t) + sag * 1.4 * t * (1 - t)
            if j > nz:
                p.y -= valance * (0.65 + 0.35 * abs(math.sin(s * nx * math.pi)))
            vs.append(p)
            uv.append((s * wid, t + (0.14 if j > nz else 0)))
    w = nx * 2 + 1
    for j in range(nz + 1):
        for i in range(nx * 2):
            fs.append((j * w + i, (j + 1) * w + i, (j + 1) * w + i + 1, j * w + i + 1))
    bk(mat).add(vs, fs, tint, uv)
    COL.add(vs, fs[:nx * 2 * nz], (1, 1, 1))  # the hanging edge stays soft


FRUIT = [(0.86, 0.42, 0.18), (0.70, 0.22, 0.16), (0.55, 0.60, 0.26), (0.88, 0.68, 0.28), (0.50, 0.30, 0.42)]


def tuft(x, y, z, s=1.0):
    vs, fs = [], []
    for i in range(9):
        a = rng.uniform(0, math.tau)
        o = np.array([math.cos(a), 0, math.sin(a)])
        side = np.array([-o[2], 0, o[0]]) * 0.035 * s
        base = np.array([x, y, z]) + o * 0.05 * s
        tip = base + o * rng.uniform(0.12, 0.34) * s + np.array([0, rng.uniform(0.25, 0.55) * s, 0])
        n = len(vs)
        vs += [base - side, base + side, tip]
        fs.append((n, n + 1, n + 2))
    bk("grass").add(vs, fs, jit((0.72, 0.62, 0.32), 0.12))


# ---------------------------------------------------------------- rock
ROCKS = []  # (name, object)


def smooth_loop(pts, it=2):
    p = np.array(pts, float)
    for _ in range(it):
        q = np.roll(p, -1, 0)
        p = np.stack([p * 0.75 + q * 0.25, p * 0.25 + q * 0.75], 1).reshape(-1, 2)
    return p


def crack_cols(s, L, width, seed):
    """Split 0..L in uneven columns. Returns bulge 0..1 (0 in the crack) and a random value per column."""
    r = np.random.default_rng(seed)
    n = max(3, int(L / width))
    w = r.uniform(0.45, 1.75, n)
    e = np.concatenate([[0], np.cumsum(w)]) / w.sum() * L
    i = np.clip(np.searchsorted(e, s, "right") - 1, 0, n - 1)
    t = (s - e[i]) / (e[i + 1] - e[i])
    return 1 - np.abs(2 * t - 1) ** 4.5, r.uniform(-1, 1, n)[i], i


def value_noise3(p, seed):
    o = Vector((seed * 13.7, seed * 3.1, seed * 7.9))
    return np.array([noise.fractal(Vector(q) + o, 0.9, 2.1, 4) for q in p])


def _at(f, P):
    return f(P[:, 0], P[:, 1]) if callable(f) else np.full(len(P), float(f))


def band(name, loop, y0, y1, seed, res=0.8, butt=2.2, blk=0.7, layer=(2.0, 5.5), ledge=0.9, taper=0.10, flare=0.0,
         ratio=0.25, col=True, jag=0.0, smooth=2, group=18.0, round_top=1.6, inward=False, lip=None, push=0.0, paint="sand",
         closed=True, batter=0.0):
    """A cliff along a loop: stacked strata, big fractured columns, smaller blocks, rounded top edge.
    The rock bulges to the low side (outside, or inside with inward=True). y0/y1: number or f(x, z) arrays.
    lip: [(metres back from the edge, height offset)] rows that sink into the ground; None closes the top instead.
    batter: metres the foot stands out per metre of height, number or f(x, z)."""
    r = np.random.default_rng(seed)
    if closed:
        p = smooth_loop(loop, smooth)
        area = np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])
        if (area < 0) != inward:
            p = p[::-1]
        cl = np.vstack([p, p[:1]])
    else:  # open run: travelling south, the low side is east
        cl = np.array(loop, float)
        for _ in range(smooth):
            q = np.stack([cl[:-1] * 0.75 + cl[1:] * 0.25, cl[:-1] * 0.25 + cl[1:] * 0.75], 1).reshape(-1, 2)
            cl = np.vstack([cl[:1], q, cl[-1:]])
    cum = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(cl, axis=0), axis=1))])
    L = cum[-1]
    M = max(12, int(L / res))
    s = np.arange(M) * L / M if closed else np.linspace(0, L, M)
    P = np.stack([np.interp(s, cum, cl[:, k]) for k in (0, 1)], 1)
    if closed:
        tg = np.roll(P, -2, 0) - np.roll(P, 2, 0)
    else:
        tg = np.gradient(P, axis=0)
    tg /= np.maximum(np.linalg.norm(tg, axis=1, keepdims=True), 1e-9)
    N = np.stack([tg[:, 1], -tg[:, 0]], 1)
    lo, hi = _at(y0, P), _at(y1, P)
    if jag:
        _, vj, _ = crack_cols(s, L, butt * 4.2, seed * 97 + 3)
        hi = hi + (hi - lo) * jag * vj * 0.6
    H = hi - lo
    R = max(3, int(np.max(H) / res))
    t = np.linspace(0, 1, R + 1)[:, None]
    Y = lo + H * t
    bounds, off = [float(lo.min())], []
    while bounds[-1] < hi.max():
        bounds.append(bounds[-1] + r.uniform(*layer))
        off.append(r.uniform(-1, 1))
    bounds, off = np.array(bounds), np.array(off + [0.0])
    k = np.clip(np.searchsorted(bounds, Y, "right") - 1, 0, len(off) - 1)
    ii = np.arange(M)[None, :].repeat(R + 1, 0)
    fine = np.array([(lambda c: c[0] * 0.8 + c[1] * 0.6)(crack_cols(s, L, butt * 1.7, seed * 131 + j)) for j in range(len(off))])
    gi = ((Y - lo.min() + r.uniform(0, group)) // group).astype(int)
    big = np.array([(lambda c: c[0] * 0.9 + c[1] * 0.55)(crack_cols(s, L, butt * 4.2, seed * 97 + j)) for j in range(gi.max() + 1)])
    soft = 1 - np.exp(-(Y - bounds[k]) / 0.35)  # undercut at the foot of every layer
    D = push + butt * big[gi, ii] + blk * fine[k, ii] + ledge * (off[k] + soft * 0.7)
    D += _at(batter, P) * (hi - Y) - taper * (Y - lo) + flare * np.exp(-(Y - lo) / np.maximum(H * 0.25, 0.1))
    rt = np.minimum(round_top, np.maximum(H * 0.5, 0.05))
    q = np.clip((Y - (hi - rt)) / rt, 0, 1)
    D -= rt * 1.3 * (1 - np.sqrt(np.maximum(0.0, 1 - q * q)))
    if lip is not None:
        D = np.maximum(D, 0.4)
    elif closed:  # never lean in past the middle of the rock, or its top folds inside out
        room = np.zeros(M)
        for inset in np.arange(0.5, 60, 0.5):
            q = P - N * inset
            room[(room >= inset - 0.6) & (np.min(np.linalg.norm(q[:, None] - P[None], axis=2), 1) > 0.93 * inset)] = inset
        room = np.min([np.roll(room, k) for k in range(-3, 4)], 0)
        D = np.maximum(D, -0.62 * room)
    V = np.stack([P[:, 0] + N[:, 0] * D, Y, P[:, 1] + N[:, 1] * D], -1)
    if lip is not None:
        rows = [np.stack([P[:, 0] - N[:, 0] * d, hi + dy, P[:, 1] - N[:, 1] * d], -1)[None] for d, dy in lip]
        V = np.concatenate([V] + rows)
    n_rows = len(V)
    V = V.reshape(-1, 3)
    amp = np.repeat(np.concatenate([np.ones(R + 1), np.zeros(n_rows - R - 1)]), M)
    nz = value_noise3(V / (butt * 2.4), seed) * amp
    nm = np.tile(N, (n_rows, 1))
    V[:, 0] += nm[:, 0] * nz * butt * 0.30
    V[:, 2] += nm[:, 1] * nz * butt * 0.30
    top_free = (np.repeat(np.arange(n_rows), M) > 0) * (1.0 if lip is None else 0.0)
    V[:, 1] += value_noise3(V / (butt * 3.0), seed + 5) * ledge * 0.45 * top_free
    F = []
    for j in range(n_rows - 1):
        for i in range(M if closed else M - 1):
            q = (i + 1) % M
            F.append((j * M + i, (j + 1) * M + i, (j + 1) * M + q, j * M + q))
    if lip is None and closed:
        F.append(tuple((n_rows - 1) * M + i for i in range(M)))
    me = bpy.data.meshes.new(name)
    me.from_pydata([(a, -c, b) for a, b, c in V], [], F)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    if lip is None and closed:
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
    if ratio < 1:
        md = ob.modifiers.new("d", "DECIMATE")
        md.ratio = ratio
        me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        ob.modifiers.clear()
        ob.data = me2
    # Sheets with a lip are open, so orientation is checked against the known low side.
    if lip is not None or not closed:
        v, n = mesh_arrays(ob)
        w = np.flatnonzero(np.hypot(n[:, 0], n[:, 1]) > 0.5)[::37]
        idx = np.argmin((v[w, 0][:, None] - P[None, :, 0]) ** 2 + (-v[w, 1][:, None] - P[None, :, 1]) ** 2, 1)
        if np.sum(n[w, 0] * N[idx, 0] - n[w, 1] * N[idx, 1]) < 0:
            ob.data.flip_normals()
    ob["col"], ob["paint"], ob["grp"] = col, paint, GROUP[-1]
    ROCKS.append(ob)
    return ob


def mesa(name, loop, y0, y1, seed, *a, **k):
    k.setdefault("jag", 0.10)
    return band(name, loop, y0, y1, seed, *a, **k)


def boulder(name, c, size, seed, sub=3, col=True, paint="sand"):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    r = np.random.default_rng(seed)
    planes = [(Vector(v).normalized(), r.uniform(0.62, 0.95)) for v in r.standard_normal((13, 3))]
    for v in bm.verts:  # chisel a sphere with random planes
        for n, d in planes:
            e = v.co.dot(n) - d
            if e > 0:
                v.co -= n * e
    me = bpy.data.meshes.new(name)
    a = r.uniform(0, 6)
    for v in bm.verts:
        x, z, y = v.co
        x, z = x * math.cos(a) - z * math.sin(a), x * math.sin(a) + z * math.cos(a)
        v.co = (c[0] + x * size[0], -(c[2] + z * size[2]), c[1] + y * size[1])
    bmesh.ops.dissolve_limit(bm, angle_limit=0.06, verts=bm.verts, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob["col"], ob["paint"], ob["grp"] = col, paint, GROUP[-1]
    ROCKS.append(ob)


# ---------------------------------------------------------------- finish
def to_object(name, b, recalc=True):
    v = np.concatenate(b.v)
    me = bpy.data.meshes.new(name)
    me.from_pydata([(x, -z, y) for x, y, z in v], [], b.f)
    tint = np.concatenate(b.tint)
    uv = np.concatenate(b.uv)
    at = me.attributes.new("tint", "FLOAT_VECTOR", "POINT")
    at.data.foreach_set("vector", tint.astype("f").ravel())
    lay = me.uv_layers.new(name="UVMap")
    li = np.zeros(len(me.loops), int)
    me.loops.foreach_get("vertex_index", li)
    lay.data.foreach_set("uv", uv[li].astype("f").ravel())
    if recalc:
        weld = name.endswith("plaster") and "_in_" not in name  # the walls of a room face inwards on purpose
        bm = bmesh.new()
        bm.from_mesh(me)
        if weld:  # gridbox sides are separate sheets until welded
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        # the sides of a gridbox are open sheets that face the right way already; recalculating would turn some inside out
        bmesh.ops.recalc_face_normals(bm, faces=[f for i, f in enumerate(bm.faces) if i not in b.sheets or weld])
        bm.to_mesh(me)
        bm.free()
        me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    objs[0].name = objs[0].data.name = name
    return objs[0]


def mesh_arrays(ob):
    me = ob.data
    v = np.zeros(len(me.vertices) * 3)
    me.vertices.foreach_get("co", v)
    v = v.reshape(-1, 3)
    n = np.zeros_like(v)  # summed from the faces: cached vertex normals go stale after a bmesh recalc
    for p in me.polygons:
        i = list(p.vertices)
        a, b, c = v[i[0]], v[i[1]], v[i[2]]
        n[i] += np.cross(b - a, c - a)
    return v, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


PAINTS = {  # light band, dark band, dusty ledge
    "sand": ((0.80, 0.47, 0.31), (0.65, 0.33, 0.23), (0.87, 0.64, 0.45)),
    "crimson": ((0.74, 0.36, 0.25), (0.56, 0.24, 0.19), (0.82, 0.54, 0.39)),
    "basalt": ((0.36, 0.34, 0.37), (0.25, 0.24, 0.27), (0.48, 0.45, 0.45)),
    "pale": ((0.80, 0.62, 0.48), (0.70, 0.50, 0.38), (0.88, 0.72, 0.55)),
    "bone": ((0.86, 0.79, 0.66), (0.78, 0.69, 0.56), (0.92, 0.86, 0.74)),
}


def rock_paint(v, n, kind):
    """Painted sandstone: strata tones, pale dusty ledges, deeper red below. Blender-space input."""
    A, C, U = (np.array(c) for c in PAINTS[kind])
    y = v[:, 2]
    yy = y + np.sin(v[:, 0] * 0.07 + 1.3) * 0.9 + np.sin(v[:, 1] * 0.09) * 0.9
    bands = 0.5 + 0.5 * np.sin(yy * 0.55 + 1.7 * np.sin(yy * 0.17))
    fine = 0.5 + 0.5 * np.sin(yy * 1.9 + 2.2 * np.sin(yy * 0.41))
    c = A * bands[:, None] + C * (1 - bands[:, None])
    c = c * (0.92 + 0.14 * fine[:, None]) * (1 - 0.10 * np.clip(-y / 40, 0, 1))[:, None]
    up = np.clip((n[:, 2] - 0.45) / 0.4, 0, 1)[:, None]
    return c * (1 - up * 0.8) + U * up * 0.8


def bake(objs, bvh, rays=26):
    """Vertex colour: paint tint (rgb) + ambient occlusion (a). Rocks also get the baked sun shadow in UV.x."""
    dirs = []
    for i in range(rays):  # cosine-weighted hemisphere
        r = math.sqrt((i + 0.5) / rays)
        a = i * 2.399963
        dirs.append((r * math.cos(a), r * math.sin(a), math.sqrt(1 - r * r)))
    sun = Vector((SUN.x, -SUN.z, SUN.y))
    for ob in objs:
        rock = "paint" in ob
        v, n = mesh_arrays(ob)
        reach = 26.0 if rock else 5.0
        ao, lit = np.ones(len(v)), np.ones(len(v))
        for i in range(len(v)):
            nn = Vector(n[i])
            if nn.length < 0.5:
                continue
            t = nn.orthogonal().normalized()
            b = nn.cross(t)
            o = Vector(v[i]) + nn * (0.15 if rock else 0.04)
            occ = 0.0
            for x, y, z in dirs:
                hit = bvh.ray_cast(o, t * x + b * y + nn * z, reach)
                if hit[0] is not None:
                    occ += 1 - hit[3] / reach * 0.8
            ao[i] = 1 - occ / rays
            if rock and (nn.dot(sun) < 0 or bvh.ray_cast(o + sun * 0.8, sun, 260)[0] is not None):
                lit[i] = 0.0
        if rock:
            tint = rock_paint(v, n, ob["paint"])
            uv = ob.data.uv_layers.get("UVMap") or ob.data.uv_layers.new(name="UVMap")
            li = np.zeros(len(ob.data.loops), int)
            ob.data.loops.foreach_get("vertex_index", li)
            uv.data.foreach_set("uv", np.stack([lit[li], np.zeros(len(li))], 1).astype("f").ravel())
        else:
            tint = np.zeros(len(v) * 3)
            ob.data.attributes["tint"].data.foreach_get("vector", tint)
            tint = tint.reshape(-1, 3)
            ob.data.attributes.remove(ob.data.attributes["tint"])
        rgba = np.concatenate([np.clip(tint, 0, 1), np.clip(ao, 0, 1)[:, None]], 1)
        c = ob.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        c.data.foreach_set("color", rgba.astype("f").ravel())
        ob.data.color_attributes.active_color = c


def bvh_of(objs, extra=None):
    vs, fs, k = [], [], 0
    for o in objs:
        v, _ = mesh_arrays(o)
        vs += [tuple(x) for x in v]
        fs += [tuple(i + k for i in p.vertices) for p in o.data.polygons]
        k += len(v)
    if extra:
        vs += extra[0]
        fs += [tuple(i + k for i in f) for f in extra[1]]
    return BVHTree.FromPolygons(vs, fs)


def finish(filename, extra=None, rays=26, alone=False):
    """alone: groups stand in the same place and must not shade each other. Turn buckets and rocks into baked objects named <group>__<material> and write one GLB."""
    for o in ROCKS:
        if o["col"]:
            v, _ = mesh_arrays(o)
            COLS.setdefault(o["grp"], Bucket()).add(np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1), [tuple(p.vertices) for p in o.data.polygons], (1, 1, 1))
    objs = [to_object("%s__%s" % (g, m), b, m not in ("flag", "leaf", "grass") and not m.startswith("cloth")) for (g, m), b in B.items()]
    if alone:
        for g in sorted({o.name.split("__")[0] for o in objs}):
            mine = [o for o in objs if o.name.split("__")[0] == g] + [o for o in ROCKS if o["grp"] == g]
            bake(mine, bvh_of(mine), rays)
    else:
        bake(ROCKS + objs, bvh_of(ROCKS + objs, extra), rays)
    rocks = {}
    for o in ROCKS:
        rocks.setdefault(o["grp"], []).append(o)
    for g, mine in sorted(rocks.items()):
        for o in mine:
            for q in ("col", "paint", "grp"):
                del o[q]
        objs.append(join(mine, g + "__rock"))
    total = 0
    for o in objs:
        me = o.data
        me.materials.clear()
        me.materials.append(bpy.data.materials.get(o.name.split("__")[1]) or bpy.data.materials.new(o.name.split("__")[1]))
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(38))
        bad = sum(1 for p in me.polygons if Vector(me.corner_normals[p.loop_start].vector).dot(p.normal) < 0)
        assert bad <= len(me.polygons) * 0.002, "%s: %d inverted normals" % (o.name, bad)
        n = sum(len(p.vertices) - 2 for p in me.polygons)
        total += n
        print("PART", o.name, n, "tris")
    for i, p in enumerate(LANTERNS):
        e = bpy.data.objects.new("light_%d" % i, None)
        e.location = (p.x, -p.z, p.y)
        bpy.context.scene.collection.objects.link(e)
    for g, b in COLS.items():
        c = to_object("%s_col-colonly" % g, b)
        print("PART", c.name, len(c.data.polygons), "polys")
    print("PART total", total, "tris", len(LANTERNS), "lights")
    export(filename)


def export(filename):
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, filename), export_format="GLB", export_yup=True,
                              export_vertex_color="ACTIVE", export_materials="EXPORT", export_tangents=False)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
