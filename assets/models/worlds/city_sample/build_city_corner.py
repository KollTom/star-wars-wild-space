# Builds city_corner.glb and its painted textures for the Mos Vespera sample corner.
# Run: blender --background --factory-startup --python build_city_corner.py [-- notex | texonly]
# All coordinates below are Godot space: x right, y up, z toward the reference camera.
import math
import os
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt

HERE = os.path.dirname(os.path.abspath(__file__))
SUN = Vector((0.74, 0.44, 0.50)).normalized()  # direction to the sun, same as city_corner.gd
rng = random.Random(7)
nrng = np.random.default_rng(7)


# ---------------------------------------------------------------- textures
def save_png(name, rgb):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    px = np.ones((h, w, 4), "f")
    px[..., :3] = np.clip(rgb, 0, 1)
    img.pixels.foreach_set(px.ravel())
    img.filepath_raw = os.path.join(HERE, name)
    img.file_format = "PNG"
    img.save()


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


def make_textures():
    n = 1024
    # Rock: chiselled facets (one tilt per cell), brush strokes, thin cracks. Grey tone, coloured per vertex.
    idx, edge, cnt = worley(n, 7, 11, 0.10, 1.4)
    idx2, edge2, cnt2 = worley(n, 17, 23, 0.06, 1.4)
    tilt, tilt2 = nrng.uniform(-1, 1, (cnt, 2)), nrng.uniform(-1, 1, (cnt2, 2))
    crack = 1 - np.clip(edge / 0.008, 0, 1)
    broken = np.clip((fft_noise(n, 1.8, seed=36) - 0.62) / 0.12, 0, 1)  # cracks show only in patches
    crack = crack * broken
    fine = fft_noise(n, 1.35, (2.2, 0.55), 31)
    relief = fft_noise(n, 1.9, (1.5, 0.8), 37)
    big = fft_noise(n, 2.2, seed=33)
    nrm = height_to_normal(relief * 1.6 + fine * 0.18 - crack * 0.22, 6.0) * 2 - 1
    nrm[..., 0] += tilt[idx, 0] * 0.26 + tilt2[idx2, 0] * 0.15
    nrm[..., 1] += tilt[idx, 1] * 0.26 + tilt2[idx2, 1] * 0.15
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    save_png("rock_normal.png", nrm * 0.5 + 0.5)
    cell_tone = nrng.uniform(-1, 1, cnt)[idx] * 0.05 + nrng.uniform(-1, 1, cnt2)[idx2] * 0.045
    tone = 0.80 + cell_tone + (np.floor(fine * 6) / 6 - 0.5) * 0.17 + (big - 0.5) * 0.16 - crack * 0.12
    # R tone, G large soft noise (used as wear mask), B crack mask
    save_png("rock_paint.png", np.dstack([tone, fft_noise(n, 1.75, seed=35), 1 - crack]))

    # Large worn flagstones, 8 m per tile.
    idx, edge, cnt = worley(n, 8, 41, 0.055)
    fine = fft_noise(n, 1.35, seed=43)
    big = fft_noise(n, 2.1, seed=44)
    joint = 0.8 * (1 - np.clip((edge - 0.002) / 0.007, 0, 1))
    dome = np.clip(edge / 0.045, 0, 1) ** 0.45
    save_png("flagstone_normal.png", height_to_normal(dome * 3.0 + fine * 0.22 + nrng.uniform(0, 0.5, cnt)[idx], 2.4))
    pal = np.array([[0.77, 0.63, 0.51], [0.72, 0.58, 0.47], [0.81, 0.69, 0.56], [0.67, 0.56, 0.50], [0.75, 0.59, 0.46], [0.69, 0.60, 0.55]])
    col = pal[nrng.integers(0, len(pal), cnt)][idx] * nrng.uniform(0.92, 1.06, cnt)[idx][..., None]
    col = col * (0.90 + 0.10 * dome + (np.floor(fine * 5) / 5 - 0.5) * 0.13)[..., None]
    sand = np.array([0.74, 0.52, 0.35])
    col = col * (1 - joint[..., None]) + sand * 0.62 * joint[..., None]
    drift = np.clip((big - 0.60) / 0.25, 0, 1)[..., None] * 0.60
    save_png("flagstone_paint.png", col * (1 - drift) + sand * 1.12 * drift)


# ---------------------------------------------------------------- mesh buckets
class Bucket:
    def __init__(self):
        self.v, self.f, self.uv, self.tint, self.n = [], [], [], [], 0

    def add(self, verts, faces, tint, uv=None):
        verts = np.asarray(verts, float).reshape(-1, 3)
        self.v.append(verts)
        self.f += [tuple(i + self.n for i in f) for f in faces]
        self.uv.append(np.zeros((len(verts), 2)) if uv is None else np.asarray(uv, float))
        t = np.asarray(tint, float)
        self.tint.append(np.broadcast_to(t, (len(verts), 3)).copy())
        self.n += len(verts)


B = {}
COL = Bucket()  # collision only


def bk(mat):
    return B.setdefault(mat, Bucket())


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
    if mat:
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
            bk(mat).add(vs, fs, tint, np.array(vs)[:, [j, k]])
    if col:
        COL.add([shape((lo, hi)[x][0:1].tolist() + (lo, hi)[y][1:2].tolist() + (lo, hi)[z][2:3].tolist())
                 for x in (0, 1) for y in (0, 1) for z in (0, 1)], BOX_F, (1, 1, 1))


def floor(mat, poly, y, step=1.2, tint=(1, 1, 1), thick=1.0):
    """Paved polygon with interior vertices; also adds a collision slab."""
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
        h = min(course * rng.uniform(0.85, 1.15), y1 - y)
        if y1 - (y + h) < 0.25:
            h = y1 - y
        x = -rng.uniform(0, 0.6)
        while x < L:
            w = rng.uniform(0.8, 1.9) * (1.15 if y < y0 + 1 else 1.0)
            x0, x1 = max(x, 0), min(x + w, L)
            if L - x1 < 0.35:
                x1, w = L, L - x
            if x1 - x0 > 0.12:
                p = Vector((a[0], y + h / 2, a[1])) + d * ((x0 + x1) / 2) + out * rng.uniform(-0.05, 0.05)
                t = jit(tint if rng.random() > 0.22 else STONE_D, 0.09)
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
    bk("wood" if kind == "door" else "dark").add(v, fs, (0.62, 0.46, 0.36) if kind == "door" else (1, 1, 1),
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
    if kind == "window":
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


def barrel(x, y, z, s=1.0):
    lathe("wood", (x, y, z), [(0.28 * s, 0), (0.35 * s, 0.25 * s), (0.37 * s, 0.48 * s), (0.35 * s, 0.70 * s), (0.28 * s, 0.95 * s), (0.25 * s, 0.90 * s)], 12, jit(WOOD, 0.1))
    for h, r in ((0.17, 0.345), (0.78, 0.345)):
        lathe("metal", (x, y + h * s, z), [(r * s, -0.03 * s), (r * s + 0.012, 0), (r * s, 0.05 * s)], 12, IRON)
    block(None, (x, y + 0.45 * s, z), (0.6 * s, 0.9 * s, 0.6 * s), col=True)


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
        fs += [(n, n + 1, n + 2), (n + 2, n + 1, n)]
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
    from mathutils import noise
    o = Vector((seed * 13.7, seed * 3.1, seed * 7.9))
    return np.array([noise.fractal(Vector(q) + o, 0.9, 2.1, 4) for q in p])


def mesa(name, loop, y0, y1, seed, res=0.8, butt=2.2, blk=0.7, layer=(2.0, 5.5), ledge=0.9, taper=0.10,
         flare=0.0, ratio=0.25, col=False, jag=0.10, smooth=2, group=18.0, round_top=1.6):
    """One cliff mass: stacked strata, big fractured columns, smaller blocks, rounded top edge."""
    r = np.random.default_rng(seed)
    p = smooth_loop(loop, smooth)
    if np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1]) < 0:
        p = p[::-1]
    d = np.linalg.norm(np.roll(p, -1, 0) - p, axis=1)
    cum = np.concatenate([[0], np.cumsum(d)])
    L = cum[-1]
    M = max(12, int(L / res))
    s = np.arange(M) * L / M
    cl = np.vstack([p, p[:1]])
    P = np.stack([np.interp(s, cum, cl[:, k]) for k in (0, 1)], 1)
    tg = np.roll(P, -2, 0) - np.roll(P, 2, 0)
    tg /= np.linalg.norm(tg, axis=1, keepdims=True)
    N = np.stack([tg[:, 1], -tg[:, 0]], 1)
    H = y1 - y0
    R = max(4, int(H / res))
    y = np.linspace(y0, y1, R + 1)
    bounds, off = [y0], []
    while bounds[-1] < y1:
        bounds.append(bounds[-1] + r.uniform(*layer))
        off.append(r.uniform(-1, 1))
    k = np.clip(np.searchsorted(bounds, y, "right") - 1, 0, len(off) - 1)
    D = np.zeros((R + 1, M))
    gph = r.uniform(0, group)
    for j in range(R + 1):
        g = int((y[j] + 500 + gph) // group)
        b1, v1, _ = crack_cols(s, L, butt * 4.2, seed * 97 + g)
        b2, v2, _ = crack_cols(s, L, butt * 1.7, seed * 131 + int(k[j]))
        soft = 1 - math.exp(-(y[j] - bounds[k[j]]) / 0.35)  # undercut at the foot of every layer
        D[j] = butt * (b1 * 0.9 + v1 * 0.55) + blk * (b2 * 0.8 + v2 * 0.6) + ledge * (off[k[j]] * 1.0 + soft * 0.7)
        D[j] += -taper * (y[j] - y0) + flare * math.exp(-(y[j] - y0) / (H * 0.25))
        t = np.clip((y[j] - (y1 - round_top)) / round_top, 0, 1)
        D[j] -= round_top * 1.3 * (1 - math.sqrt(max(0.0, 1 - t * t)))
    b1, v1, _ = crack_cols(s, L, butt * 4.2, seed * 97 + int((y1 + 500 + gph) // group))
    top = 1 + jag * v1 * 0.6
    V = np.zeros((R + 1, M, 3))
    V[..., 0] = P[None, :, 0] + N[None, :, 0] * D
    V[..., 2] = P[None, :, 1] + N[None, :, 1] * D
    V[..., 1] = y0 + (y[:, None] - y0) * (top[None, :] if y1 > 6 else 1.0)
    V = V.reshape(-1, 3)
    nz = value_noise3(V / (butt * 2.4), seed)
    nm = np.tile(N, (R + 1, 1))
    V[:, 0] += nm[:, 0] * nz * butt * 0.30
    V[:, 2] += nm[:, 1] * nz * butt * 0.30
    V[:, 1] += value_noise3(V / (butt * 3.0), seed + 5) * ledge * 0.45 * (np.repeat(np.arange(R + 1), M) > 0) * (y1 > 6)
    F = []
    for j in range(R):
        for i in range(M):
            q = (i + 1) % M
            F.append((j * M + i, (j + 1) * M + i, (j + 1) * M + q, j * M + q))
    F.append(tuple(R * M + i for i in range(M)))
    me = bpy.data.meshes.new(name)
    me.from_pydata([(a, -c, b) for a, b, c in V], [], F)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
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
    ob["col"] = col
    ROCKS.append(ob)
    return ob


def boulder(name, c, size, seed, sub=3, col=True):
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
    ob["col"] = col
    ROCKS.append(ob)


def rocks():
    # Plateau under the city, and the lower shelf that carries the overlook.
    mesa("rn_plateau", [(-46, -44), (12, -40), (11, -24), (9.5, -8), (12.2, -4), (12.6, 5), (9, 10.5), (3, 12), (0.5, 15), (-0.8, 19), (-1, 30), (-46, 34)],
         -72, -0.75, 3, 0.75, 2.0, 0.8, (2.4, 6), 1.0, 0.02, 9, 0.16, True)
    mesa("rn_shelf", [(-8, 8), (3, 9), (9, 12.5), (14, 17.5), (21, 19.5), (24, 26), (23, 40), (-8, 44)],
         -72, -3.3, 5, 0.75, 1.8, 0.8, (2.2, 5), 0.9, 0.02, 9, 0.18, True)
    # The wall the city leans against.
    mesa("rn_back", [(-62, -20), (-36, -27), (-24, -31), (-13, -30), (-9, -40), (-12, -70), (-62, -80)],
         -4, 46, 8, 1.0, 3.2, 1.0, (4, 9), 1.1, 0.10, 0, 0.22, True)
    mesa("rn_back2", [(-14, -42), (0, -38), (9, -42), (10, -58), (4, -82), (-16, -80)],
         -72, 21, 12, 1.1, 2.8, 0.9, (3.5, 8), 1.0, 0.05, 6, 0.17, True)
    mesa("rn_left", [(-46, -10), (-29, -8), (-27.5, 4), (-24, 13), (-19.5, 18), (-18, 27), (-22, 44), (-50, 44)],
         -4, 13, 17, 0.8, 2.0, 0.8, (2.5, 5), 0.9, 0.16, 0, 0.22, True)
    # Foreground frame on the right of the overlook, and the near side of the far gorge wall.
    mesa("rn_front", [(23.5, 22), (29, 20), (38, 24), (42, 44), (24, 44), (21.5, 31)],
         -72, 3.4, 21, 0.8, 1.9, 0.8, (2.4, 5), 0.9, 0.03, 6, 0.18, True)
    mesa("rm_east", [(62, -34), (76, -46), (110, -40), (120, 40), (70, 46), (54, 22), (56, -8)],
         -72, 15, 25, 1.6, 4.0, 1.4, (5, 11), 1.8, 0.10, 12, 0.22)
    mesa("rm_east_low", [(48, -22), (60, -40), (72, -30), (66, 10), (50, 14), (45, -4)],
         -72, -9, 27, 1.5, 3.4, 1.3, (4, 9), 1.6, 0.06, 10, 0.22)
    # Hero butte and spire across the gorge.
    mesa("rm_butte", [(96, -196), (116, -206), (140, -198), (146, -176), (126, -162), (102, -168)],
         -72, 44, 31, 1.9, 5.0, 1.6, (6, 14), 1.8, 0.05, 46, 0.24)
    mesa("rm_spire", [(74, -236), (83, -241), (91, -234), (87, -225), (76, -226)],
         -72, 27, 35, 1.8, 3.0, 1.2, (5, 10), 1.4, 0.03, 36, 0.3, group=26)
    mesa("rm_west1", [(6, -92), (24, -96), (30, -112), (26, -150), (-20, -150), (-20, -92)],
         -72, 23, 37, 1.9, 4.6, 1.5, (6, 12), 1.7, 0.07, 16, 0.22)
    mesa("rm_west2", [(18, -176), (44, -182), (48, -214), (10, -240), (-40, -220), (-20, -176)],
         -72, 27, 41, 2.6, 5.5, 1.8, (7, 14), 2.0, 0.08, 20, 0.22)
    far = [((150, -330), 40, 40), ((20, -350), 46, 36), ((215, -240), 44, 42), ((-40, -400), 60, 60), ((140, -430), 70, 44),
           ((250, -330), 60, 62), ((60, -540), 80, 52), ((240, -90), 46, 40), ((290, -190), 50, 54), ((230, 60), 60, 36),
           ((-160, -120), 60, 58), ((-170, 60), 60, 44), ((-60, 190), 70, 36), ((70, 200), 60, 30), ((190, 190), 70, 44)]
    for i, ((cx, cz), rad, h) in enumerate(far):
        r = np.random.default_rng(300 + i)
        a = np.sort(r.uniform(0, math.tau, 9))
        lp = [(cx + math.cos(t) * rad * q, cz + math.sin(t) * rad * q * 0.8) for t, q in zip(a, r.uniform(0.7, 1.15, 9))]
        mesa("rf_%02d" % i, lp, -72, h, 60 + i, 5.0, 8.0, 2.4, (9, 18), 3.0, 0.10, 44, 0.45, group=40, round_top=4)
    # Fallen blocks between plaza and overlook, below the pad and at wall feet.
    for i, (c, sz) in enumerate([((3.4, -2.2, 14.4), (2.3, 1.7, 1.8)), ((6.6, -2.7, 15.2), (2.2, 1.4, 1.7)), ((9.6, -3.0, 16.6), (1.9, 1.2, 1.5)),
                                 ((1.8, -2.3, 16.7), (1.4, 1.1, 1.2)), ((5.4, -3.0, 17.3), (1.3, 0.8, 1.1)), ((12.2, -3.1, 18.3), (1.3, 0.9, 1.0)),
                                 ((-18.6, 0.2, 13.6), (1.5, 1.2, 1.4)), ((-17.9, 0.1, 16.0), (1.0, 0.8, 1.1)), ((-2.6, 0.0, 22.7), (0.8, 0.5, 0.7)),
                                 ((21.9, -2.6, 28.6), (1.3, 1.3, 1.6)), ((21.3, -2.7, 24.0), (0.8, 0.7, 0.9)), ((-23, 5.1, -19), (2.2, 1.8, 2.0)),
                                 ((4.5, 5.0, -24.5), (1.8, 1.3, 1.5)), ((-1.0, 4.9, -26), (1.5, 1.0, 1.2))]):
        boulder("rn_b%02d" % i, c, sz, 500 + i)


# ---------------------------------------------------------------- city
def city():
    T = 5.0  # terrace height
    plaza = [(-17.2, 13), (-15, 4), (-10, -4), (-7, -4), (-1, -4), (7, -4), (10.6, -4), (11.4, -1), (11.4, 5), (8.6, 8.8), (2.6, 10.4),
             (0.2, 13.4), (-1.2, 18), (-1.2, 23.5), (-3.5, 25.5), (-19, 25.5)]
    floor("flag", plaza, 0.0)
    floor("flag", [(3.6, 18.0), (9, 18.6), (15, 19.4), (21, 21.6), (21.8, 32), (3.6, 34)], -2.6)
    terrace = [(-29, -30), (9, -30), (7.4, -4.4), (-0.6, -4.4), (-0.6, -13), (-7.4, -13), (-7.4, -4.4), (-10.2, -4.4), (-15.4, 4), (-17.6, 14), (-29, 14)]
    floor("flag", terrace, T)

    # Retaining walls. The stone face is on the right-hand side of travel.
    for a, b in (((7.2, -4.2), (-0.8, -4.2)), ((-0.8, -4.2), (-0.8, -13.2)), ((-7.2, -13.2), (-7.2, -4.2)), ((-7.2, -4.2), (-10.2, -4.2)),
                 ((-10.2, -4.2), (-15.2, 4)), ((-15.2, 4), (-17.4, 14.5)), ((8.8, -28), (7.2, -4.2))):
        a, b = b, a
        stone_wall(a, b, -0.4 if a[1] > -27 else -1, T)
        coping(a, b, T - 0.02)
    for p in ((-0.8, -4.2), (-7.2, -4.2), (7.2, -4.2), (-15.2, 4), (-10.2, -4.2)):  # corner piers
        block("stone", (p[0], T / 2 + 0.5, p[1]), (1.5, T + 1.3, 1.5), yaw_axes(0 if abs(p[0]) < 8 else 28), 0.12, jit(STONE), 0.03, True)
        block("stone", (p[0], T + 1.25, p[1]), (1.75, 0.28, 1.75), yaw_axes(0 if abs(p[0]) < 8 else 28), 0.09, (0.86, 0.69, 0.51), 0.02)

    stairs((-4, -3.6), (-4, -13), 0, T, 5.6, 26)
    railing([(-0.2, -5.4), (6.4, -5.0)], T)
    railing([(-10.8, -4.4), (-15.4, 3.2)], T)
    railing([(-15.9, 4.8), (-17.6, 13.6)], T)
    railing([(7.3, -5.4), (8.2, -20)], T)
    railing([(8.2, -20), (8.5, -27)], T)
    railing([(-0.8, -5.3), (-0.8, -12.8)], T)
    railing([(-7.2, -5.3), (-7.2, -12.8)], T)

    # Lantern arch at the foot of the wide stairs.
    for sx in (-1, 1):
        x = -4 + sx * 3.3
        block("stone", (x, 1.1, -2.9), (0.95, 2.3, 0.95), None, 0.10, jit(STONE), 0.03, True)
        block("stone", (x, 2.35, -2.9), (1.15, 0.24, 1.15), None, 0.07, (0.86, 0.69, 0.51), 0.02)
        lantern((x, 2.9 + 0.55, -2.55), 1.0)
        beam("metal", (x, 2.4, -2.9), (x, 3.45, -2.9), 0.07, tint=IRON)
        beam("metal", (x, 3.42, -2.95), (x, 3.42, -2.5), 0.05, tint=IRON)
    for i in range(13):
        t0, t1 = math.pi * i / 13, math.pi * (i + 1) / 13
        for rr, w in ((3.3, 0.13), (2.95, 0.08)):
            beam("metal", (-4 + rr * math.cos(t0), 2.4 + rr * 0.62 * math.sin(t0), -2.9), (-4 + rr * math.cos(t1), 2.4 + rr * 0.62 * math.sin(t1), -2.9), w, 0.22, IRON)
    lantern((-4, 4.2, -2.9), 1.7, True)

    tower(T)
    gatehouse(T)
    gate_arch(T)
    pad()
    overlook()
    stalls(T)

    # Cistern in the plaza.
    for i in range(14):
        a = math.tau * i / 14
        o = Vector((math.cos(a), 0, math.sin(a)))
        for y, h, w in ((0.28, 0.56, 0.50), (0.66, 0.20, 0.66)):
            block("stone", Vector((1.2, y, 4.6)) + o * 1.45, (2 * math.pi * 1.45 / 14 - 0.03, h, w), [(-o.z, 0, o.x), (0, 1, 0), o], 0.06, jit(STONE, 0.09), 0.02)
    lathe("dark", (1.2, 0, 4.6), [(1.25, 0.1), (1.25, 0.42)], 14)
    lathe(None, (1.2, 0, 4.6), [(1.75, 0), (1.75, 0.76)], 14, col=True)
    pot(3.1, 0, 5.2, 1.0, kind=2)
    pot(3.4, 0, 4.5, 0.8, (0.62, 0.40, 0.32))
    tuft(-0.6, 0, 5.2, 1.0)

    # String lanterns, tower to gatehouse and on to a mast.
    def string(a, b, sag, n):
        a, b = Vector(a), Vector(b)
        prev = a
        for i in range(1, n * 2 + 1):
            t = i / (n * 2)
            p = a.lerp(b, t) - Vector((0, sag * 4 * t * (1 - t), 0))
            beam("metal", prev, p, 0.03, tint=(0.25, 0.2, 0.2), bevel=0)
            if i % 2:
                lantern(p, 0.72)
            prev = p
    string((-10.1, 12.2, -10.0), (0.6, 12.4, -14.2), 1.5, 7)
    string((5.9, 11.4, -14.0), (9.2, 7.2, -5.2), 0.8, 4)
    beam("wood", (9.0, -0.4, -5.1), (9.2, 7.8, -5.2), 0.2, tint=(0.5, 0.42, 0.38))
    string((-11.4, 9.6, -8.2), (-16.4, 8.4, 9.5), 1.3, 7)
    beam("wood", (-16.4, T - 0.2, 9.5), (-16.4, 8.6, 9.5), 0.18, tint=(0.5, 0.42, 0.38))

    lamp_post(-9.2, 0, 12.5, 150)
    lamp_post(8.6, 0, 6.6, 160)
    lamp_post(0.1, T, -6.6, 200, False)

    # Plaza parapet toward the drop, open at the bridge and at the stairs down.
    parapet([(11.6, 4.9), (8.8, 9.0), (2.8, 10.7), (0.4, 13.6), (-0.9, 17.8)], 0)
    parapet([(-0.9, 22.4), (-3.3, 25.6), (-9, 26.0), (-18.4, 25.8)], 0)
    parapet([(10.8, -4.1), (11.6, -0.9)], 0)
    for x, z, s in ((-2.0, 13.9, 1.2), (-1.8, 17.2, 0.9), (1.6, 11.3, 1.0), (7.7, 8.7, 0.9), (-14.6, 5.2, 1.0), (-16.7, 12.2, 1.2), (-9.8, -3.3, 1.0),
                    (6.6, -3.4, 0.9), (-3.8, 24.6, 1.1), (-17.4, 24.4, 1.3)):
        tuft(x, 0, z, s)
    for x, z, s in ((4.2, 18.6, 1.3), (20.6, 23.0, 1.2), (4.4, 32.4, 1.4), (20.9, 30.4, 1.2)):
        tuft(x, -2.6, z, s)
    for x, y, z, s in ((3.0, -0.6, 13.3, 1.6), (6.3, -1.4, 14.1, 1.4), (8.9, -1.9, 16.2, 1.3), (1.4, -1.3, 15.8, 1.3)):
        tuft(x, y, z, s)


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


def gate_arch(T):
    """Wall with a wide arched passage between tower and gatehouse."""
    z0, z1, xl, xr = -18.4, -16.5, -12.4, 0.7
    cx, r, spring, top = -4.4, 2.7, 2.7, 7.0
    gridbox("plaster", (xl, T - 0.2, z0), (cx - r, T + top, z1), 0.9, PLASTER, 0, True)
    gridbox("plaster", (cx + r, T - 0.2, z0), (xr, T + top, z1), 0.9, PLASTER, 0, True)
    N, K = 16, 5
    vs, fs = [], []
    for z in (z0, z1):
        for i in range(N + 1):
            t = math.pi - math.pi * i / N
            x, y = cx + r * math.cos(t), T + spring + r * math.sin(t)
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
    crate(-0.5, T, -15.6, 0.8, 12)
    for q in ((-10.6, 0, 11.2), (-9.9, 0, 10.5)):
        crate(*q, rng.uniform(0.65, 0.9), rng.uniform(0, 60))
    barrel(-10.9, 0, 12.6)
    pot(-9.8, 0, 11.5, 1.2)
    barrel(-8.4, T, -15.7)
    barrel(-9.1, T, -15.4, 0.85)


def pad():
    cx, cz, R = 27.0, 1.5, 10.0
    # Deck: octagon with a raised worn rim, plus the grating ring and lights.
    def ring(r, y, k=8, ph=0.5):
        return [(cx + r * math.cos(math.tau * (i + ph) / k), y, cz + r * math.sin(math.tau * (i + ph) / k)) for i in range(k)]

    floor("metal", [(p[0], p[2]) for p in ring(R, 0)], 0.0, 1.6, (0.92, 0.88, 0.84), 1.0)
    lathe("metal", (cx, 0, cz), [(R - 0.1, -0.95), (R - 0.1, -0.05)], 8, (0.52, 0.44, 0.40))
    lathe("metal", (cx, 0, cz), [(4.6, 0.0), (4.6, 0.035), (4.3, 0.035)], 40, (0.95, 0.62, 0.30))
    lathe("metal", (cx, 0, cz), [(4.2, 0.0), (4.2, 0.04)], 40, (0.86, 0.83, 0.80))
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
    lathe("metal", (cx, 0, cz), [(1.0, -4.0), (1.7, -3.4), (1.9, -1.0)], 12, (0.5, 0.42, 0.38))
    for a, b in zip(ring(R * 0.62, -1.05), ring(R * 0.62, -1.05)[1:] + ring(R * 0.62, -1.05)[:1]):
        beam("metal", a, b, 0.26, 0.5, (0.46, 0.38, 0.35))

    # Two trusses carry the deck back to anchors in the cliff.
    for z in (cz - 4.6, cz + 4.6):
        root_hi, root_lo = Vector((10.5, -3.2, z)), Vector((10.8, -15.0, z))
        tip = Vector((cx + 4.0, -1.5, z))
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
        beam("metal", (root_lo.x + 5, -11.0, cz - 4.6), (root_lo.x + 5, -11.0, cz + 4.6), 0.22, tint=(0.44, 0.36, 0.33))
    beam("metal", (15.8, -11.0, cz - 4.6), (20.6, -7.6, cz + 4.6), 0.16, tint=(0.44, 0.36, 0.33))
    beam("metal", (15.8, -11.0, cz + 4.6), (20.6, -7.6, cz - 4.6), 0.16, tint=(0.44, 0.36, 0.33))

    # Bridge from the plaza.
    x0, x1 = 10.9, 18.1
    n = 18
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
    block("metal", (bx, h + 0.35, bz), (2.0, 0.8, 1.8), None, 0.08, (0.55, 0.45, 0.40))
    block("metal", (bx - 1.9, h + 0.55, bz), (1.4, 1.0, 1.2), None, 0.08, (0.48, 0.42, 0.40))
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
    block(None, (bx, 2.5, bz), (1.7, 5, 1.7), col=True)
    crate(bx + 1.5, 0, bz + 1.4, 0.8, 20, "metal")
    crate(20.4, 0.0, -3.4, 0.9, 28)
    crate(21.5, 0.0, -4.4, 0.7, 5, "metal")
    crate(20.5, 0.9, -3.5, 0.55, 50)
    barrel(19.6, 0, 5.6)
    barrel(20.3, 0, 6.2, 0.9)


def overlook():
    y = -2.6
    stairs((3.9, 20.1), (-1.4, 20.1), y, 0, 3.8, 15)
    for z in (18.0, 22.2):  # stair cheeks
        a, b = Vector((4.1, y - 0.1, z)), Vector((-1.2, -0.1, z))
        d = (b - a).normalized()
        s = Vector((0, 0, 1))
        block("stone", (a + b) / 2 - Vector((0, 0.15, 0)), ((b - a).length, 1.0, 0.5), [d, s.cross(d), s], 0.08, STONE, 0.02, True)
        railing([(4.0, z), (-0.6, z)], [y + 0.35, -0.02])
    parapet([(5.6, 18.2), (9.2, 18.8), (15, 19.6), (20.8, 21.7)], y, 0.55)
    railing([(9.6, 18.9), (14.6, 19.5)], y + 0.75, 0.75)
    railing([(15.4, 19.7), (20.4, 21.5)], y + 0.75, 0.75)
    lamp_post(19.8, y, 23.0, 170)
    lamp_post(4.6, y, 24.2, 20, False)
    stone_wall((3.7, 22.6), (3.7, 34), y - 0.4, 0.4, 0.8)
    coping((3.7, 22.6), (3.7, 34), 0.38, 1.0)
    barrel(4.9, y, 26.0)
    pot(5.0, y, 26.9, 1.1)
    pot(4.8, y, 27.6, 0.9, (0.6, 0.4, 0.33), 1)
    crate(5.1, y, 29.0, 0.85, 10)


def stalls(T):
    # 1. Greengrocer under a big striped awning along the angled left wall.
    ax = yaw_axes(58.6)  # local x along the wall, local z out into the plaza
    o = np.array([-12.2, 0, 0.6])
    W = lambda x, y, z: o + np.array([x, y, z]) @ ax
    awning([W(-3.4, 3.7, 0.1), W(3.2, 3.9, 0.1), W(-3.7, 2.55, 3.4), W(3.5, 2.7, 3.2)], "cloth_rust", 0.42)
    for x, y, z in ((-3.55, 2.7, 3.35), (3.35, 2.85, 3.15)):
        beam("wood", W(x, -0.1, z), W(x, y + 0.35, z), 0.15, tint=WOOD, warp=0.02, col=True)
    beam("wood", W(-3.6, 2.62, 3.3), W(3.5, 2.75, 3.12), 0.10, tint=WOOD)
    block("wood", W(-0.5, 0.45, 2.3), (4.6, 0.9, 0.9), ax, 0.03, (0.72, 0.56, 0.44), col=True)
    for i in range(5):
        block("wood", W(-2.55 + i * 1.03, 0.45, 2.78), (0.12, 0.92, 0.07), ax, 0.02, (0.55, 0.42, 0.34))
    block("wood", W(-0.5, 0.95, 2.35), (4.9, 0.09, 1.15), ax, 0.02, (0.92, 0.72, 0.54))
    for i in range(4):
        goods(-2.75 + i * 1.15, -1.7 + i * 1.15, 1.08, 2.4, ax, o, [FRUIT[i]])
    for x, z, s, k in ((2.6, 2.6, 1.1, 1), (2.9, 1.8, 1.0, 1), (-3.1, 1.0, 1.0, 0)):
        pot(*W(x, 0, z), s, kind=k)
    crate(*W(2.5, 0, 0.9), 0.8, 30)
    lantern(W(-1.6, 2.36, 2.2), 1.0, True)

    # 2. Potter: ochre lean-to against the right retaining wall, open shelves, no counter.
    awning([(1.0, 3.75, -3.7), (4.6, 3.9, -3.7), (0.7, 2.6, -0.9), (4.9, 2.75, -0.7)], "cloth_ochre", 0.30)
    for x, z in ((0.8, -0.95), (4.8, -0.75)):
        beam("wood", (x, -0.1, z), (x + 0.05, 3.1, z), 0.14, tint=WOOD, warp=0.02, col=True)
    for i, yy in enumerate((0.5, 1.15, 1.8)):
        block("wood", (2.9, yy, -3.2 + 0.0 * i), (3.2, 0.08, 0.6), None, 0.02, (0.80, 0.62, 0.48))
        for k in range(6):
            if (i + k) % 5 != 4:
                pot(1.6 + k * 0.52, yy + 0.04, -3.15, 0.52, [(0.80, 0.46, 0.30), (0.62, 0.36, 0.28), (0.86, 0.66, 0.46), (0.42, 0.46, 0.46)][(i * 2 + k) % 4], (i + k) % 3)
    for x in (1.35, 4.45):
        beam("wood", (x, 0, -3.2), (x, 2.1, -3.2), 0.12, tint=WOOD)
    block(None, (2.9, 1, -3.2), (3.3, 2, 0.7), col=True)
    for x, z, s, k in ((1.2, -1.9, 1.35, 2), (1.75, -1.5, 1.1, 0), (4.3, -1.7, 1.3, 1), (3.9, -1.2, 0.9, 0), (1.1, -1.2, 0.8, 1)):
        pot(x, 0, z, s, kind=k)
    lantern((2.8, 2.46, -1.6), 0.9, True)

    # 3. Salvage dealer: patched teal-grey tent on crossed poles, scrap on a metal bench.
    c = Vector((7.9, 0, -2.0))
    ridge0, ridge1 = c + Vector((-1.9, 3.3, -0.9)), c + Vector((1.9, 3.3, -0.7))
    awning([ridge0, ridge1, c + Vector((-2.1, 2.0, 1.5)), c + Vector((2.2, 2.05, 1.6))], "cloth_teal", 0.20, 8, 5, 0.18)
    awning([ridge0, ridge1, c + Vector((-2.1, 2.1, -1.9)), c + Vector((2.1, 2.1, -1.8))], "cloth_teal", 0.12, 8, 4, 0.12)
    for x, z in ((-2.1, 1.5), (2.2, 1.6)):
        beam("wood", c + Vector((x, -0.1, z)), c + Vector((x * 0.97, 2.3, z)), 0.12, tint=WOOD, col=True)
    for x, z in ((-1.9, -0.9), (1.9, -0.7)):
        beam("wood", c + Vector((x, -0.1, z)), c + Vector((x, 3.6, z)), 0.14, tint=WOOD, col=True)
    block("metal", c + Vector((0, 0.42, 0.55)), (3.0, 0.84, 0.85), None, 0.06, (0.60, 0.50, 0.45), col=True)
    block("metal", c + Vector((0, 0.88, 0.55)), (3.2, 0.08, 1.0), None, 0.02, (0.80, 0.74, 0.70))
    lathe("metal", c + Vector((-1.0, 0.92, 0.5)), [(0.26, 0), (0.30, 0.10), (0.30, 0.28), (0.14, 0.40)], 10, (0.80, 0.78, 0.76))
    lathe("copper", c + Vector((-0.2, 0.92, 0.6)), [(0.16, 0), (0.16, 0.42), (0.08, 0.50)], 10)
    block("metal", c + Vector((0.55, 1.05, 0.5)), (0.55, 0.26, 0.38), yaw_axes(24), 0.05, (0.75, 0.45, 0.30))
    lathe("metal", c + Vector((1.2, 0.92, 0.6)), [(0.05, 0), (0.05, 0.3), (0.2, 0.34), (0.2, 0.42), (0.05, 0.46)], 10, (0.7, 0.66, 0.62))
    crate(c.x - 1.1, 0, c.z - 0.9, 0.75, 8, "metal")
    crate(c.x + 1.3, 0, c.z - 0.5, 0.6, 40)
    lantern(c + Vector((0, 2.36, 0.1)), 0.85)

    # Small rust awning on the gatehouse wall, upstairs.
    awning([(3.2, T + 4.1, -14.7), (6.0, T + 4.1, -14.7), (3.0, T + 3.0, -12.4), (6.2, T + 3.05, -12.3)], "cloth_rust", 0.22, 8, 5)
    for x in (3.05, 6.15):
        beam("wood", (x, T, -12.4), (x, T + 3.2, -12.4), 0.12, tint=WOOD, col=True)
    crate(4.2, T, -13.7, 0.85, 4)
    crate(5.3, T, -13.8, 0.7, 20)
    pot(3.5, T, -13.4, 1.1)
    lantern((4.6, T + 3.2, -13.2), 0.9)
    barrel(-5.9 + 7.0, T, -7.0)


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
        bm = bmesh.new()
        bm.from_mesh(me)
        if name == "m_plaster":  # gridbox sides are separate sheets until welded
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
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


def rock_paint(v, n):
    """Calm painted sandstone: soft strata tones, pale dusty ledges, deeper red below. Blender-space input."""
    y = v[:, 2]
    wob = np.array([math.sin(a * 0.07 + 1.3) * 0.9 + math.sin(b * 0.09) * 0.9 for a, b in v[:, :2]])
    yy = y + wob
    bands = 0.5 + 0.5 * np.sin(yy * 0.55 + 1.7 * np.sin(yy * 0.17))
    fine = 0.5 + 0.5 * np.sin(yy * 1.9 + 2.2 * np.sin(yy * 0.41))
    a, b = np.array([0.78, 0.47, 0.34]), np.array([0.68, 0.37, 0.28])
    c = a * bands[:, None] + b * (1 - bands[:, None])
    c = c * (0.95 + 0.09 * fine[:, None])
    c = c * (1 - 0.10 * np.clip(-y / 40, 0, 1))[:, None]
    up = np.clip((n[:, 2] - 0.45) / 0.4, 0, 1)[:, None]
    return c * (1 - up * 0.75) + np.array([0.86, 0.63, 0.47]) * up * 0.75


def bake(objs, bvh):
    dirs = []
    k = 26
    for i in range(k):  # cosine-weighted hemisphere
        r = math.sqrt((i + 0.5) / k)
        a = i * 2.399963
        dirs.append((r * math.cos(a), r * math.sin(a), math.sqrt(1 - r * r)))
    sun = Vector((SUN.x, -SUN.z, SUN.y))
    for ob in objs:
        rock, far = ob.name.startswith("rock"), ob.name in ("rock_mid", "rock_far")
        v, n = mesh_arrays(ob)
        reach = 26.0 if rock else 5.0
        eps = 0.25 if far else 0.04
        ao = np.ones(len(v))
        lit = np.ones(len(v))
        for i in range(len(v)):
            nn = Vector(n[i])
            if nn.length < 0.5:
                continue
            t = nn.orthogonal().normalized()
            b = nn.cross(t)
            o = Vector(v[i]) + nn * eps
            occ = 0.0
            for x, y, z in dirs:
                hit = bvh.ray_cast(o, t * x + b * y + nn * z, reach)
                if hit[0] is not None:
                    occ += 1 - hit[3] / reach * 0.8
            ao[i] = 1 - occ / k
            if far and bvh.ray_cast(o + sun * 0.5, sun, 400)[0] is not None:
                lit[i] = 0.0
        if rock:
            tint = rock_paint(v, n)
            if far:  # beyond real-time shadow range: paint the sun shadow in, cool and soft
                tint = tint * (lit[:, None] + (1 - lit[:, None]) * np.array([0.80, 0.75, 0.84]))
        else:
            tint = np.zeros(len(v) * 3)
            ob.data.attributes["tint"].data.foreach_get("vector", tint)
            tint = tint.reshape(-1, 3)
            ob.data.attributes.remove(ob.data.attributes["tint"])
        rgba = np.concatenate([np.clip(tint, 0, 1), np.clip(ao, 0, 1)[:, None]], 1)
        c = ob.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        c.data.foreach_set("color", rgba.astype("f").ravel())
        ob.data.color_attributes.active_color = c


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if "texonly" in sys.argv:
        return make_textures()
    if "notex" not in sys.argv:
        make_textures()
    rocks()
    city()
    col_src = []
    for o in ROCKS:
        if o["col"]:
            v, _ = mesh_arrays(o)
            COL.add(np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1), [tuple(p.vertices) for p in o.data.polygons], (1, 1, 1))
    groups = [([o for o in ROCKS if o.name.startswith(pre)], nm) for pre, nm in (("rn_", "rock_near"), ("rm_", "rock_mid"), ("rf_", "rock_far"))]
    objs = [join(g, nm) for g, nm in groups]
    objs += [to_object("m_" + m, b, m != "flag") for m, b in B.items()]
    vs, fs, k = [], [], 0
    for o in objs:
        v, _ = mesh_arrays(o)
        vs += [tuple(x) for x in v]
        fs += [tuple(i + k for i in p.vertices) for p in o.data.polygons]
        k += len(v)
    bake(objs, BVHTree.FromPolygons(vs, fs))
    for o in objs:
        me = o.data
        me.materials.clear()
        me.materials.append(bpy.data.materials.new(o.name))
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(38))
        bad = sum(1 for p in me.polygons if Vector(me.corner_normals[p.loop_start].vector).dot(p.normal) < 0)
        assert bad == 0, "%s: %d inverted normals" % (o.name, bad)
        print("PART", o.name, sum(len(p.vertices) - 2 for p in me.polygons), "tris")
    for i, p in enumerate(LANTERNS):
        e = bpy.data.objects.new("light_%d" % i, None)
        e.location = (p.x, -p.z, p.y)
        bpy.context.scene.collection.objects.link(e)
    c = to_object("collision-colonly", COL)
    print("PART collision", sum(len(p.vertices) - 2 for p in c.data.polygons), "tris;", len(LANTERNS), "lights")
    bpy.ops.export_scene.gltf(filepath=os.path.join(HERE, "city_corner.glb"), export_format="GLB", export_yup=True,
                              export_vertex_color="ACTIVE", export_materials="EXPORT", export_tangents=False)


main()
