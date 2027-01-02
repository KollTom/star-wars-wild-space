"""Sculpting kit for the heroes, their armour, helmets and hair: distance fields -> mesh -> painted atlas -> GLB.

Shapes are written in model space (x = the hero's right, y = up, f = forward, metres); f is glTF -z.
A part is one garment or body piece: a distance field for its shape, an optional fine "detail" height that is
baked into the normal map and the paint, a material, and a skin-weight function.
Needs: pip install numpy scipy scikit-image fast-simplification xatlas pillow
"""
import io
import json
import struct

import fast_simplification
import numpy as np
import xatlas
from PIL import Image
from scipy import ndimage
from skimage import measure

F32 = np.float32
DETAIL = 0.42  # scales every part's triangle budget; the normal map carries the fine shapes


# ---------------------------------------------------------------- fields

def V(*a):
    return np.array(a, F32)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def union(*ds, k=0.0):
    out = ds[0]
    for d in ds[1:]:
        out = np.minimum(out, d) if k is None or np.isscalar(k) and k <= 0 else _smin(out, d, k)
    return out


def _smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def cut(a, b, k=0.0):
    """a minus b."""
    return np.maximum(a, -b) if k <= 0 else -_smin(-a, b, k)


def both(a, b, k=0.0):
    return np.maximum(a, b) if k <= 0 else -_smin(-a, -b, k)


def rot(rx=0, ry=0, rz=0):
    """Rotation matrix, degrees, about x (nose down +), y, z(f)."""
    a, b, c = np.radians([rx, ry, rz])
    X = np.array([[1, 0, 0], [0, np.cos(a), np.sin(a)], [0, -np.sin(a), np.cos(a)]])
    Y = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    Z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return (Z @ Y @ X).astype(F32)


def _local(p, c, r):
    q = p - V(*c)
    return q if r is None else q @ (r if isinstance(r, np.ndarray) else rot(*r))


def ball(p, c, r):
    return np.linalg.norm(p - V(*c), axis=1) - r


def egg(p, c, r, turn=None):
    q = _local(p, c, turn)
    r = V(*r)
    k0 = np.linalg.norm(q / r, axis=1)
    k1 = np.linalg.norm(q / (r * r), axis=1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)


def box(p, c, half, turn=None, r=0.004):
    q = np.abs(_local(p, c, turn)) - (V(*half) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r


def cone(p, a, b, ra, rb):
    """Limb segment from a (radius ra) to b (radius rb)."""
    a, b = V(*a), V(*b)
    ab = b - a
    t = np.clip((p - a) @ ab / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)


def rod(p, a, b, r, bevel=0.002):
    """Flat-ended cylinder."""
    a, b = V(*a), V(*b)
    ab = b - a
    L = float(np.linalg.norm(ab))
    ab /= L
    t = (p - a) @ ab
    rad = np.linalg.norm(p - a - t[:, None] * ab, axis=1)
    dx, dy = rad - r + bevel, np.abs(t - L / 2) - L / 2 + bevel
    return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - bevel


def path(p, pts, radii, flat=1.0, k=0.0, up=None):
    """Round tube along points with changing radius; flat < 1 squashes it along `up`."""
    if flat != 1.0:
        u = V(*up)
        u = u / np.linalg.norm(u)
    out = None
    for i in range(len(pts) - 1):
        a, b = V(*pts[i]), V(*pts[i + 1])
        ab = b - a
        t = np.clip((p - a) @ ab / max(ab @ ab, 1e-9), 0, 1)
        q = p - a - t[:, None] * ab
        if flat != 1.0:
            h = q @ u
            q = q + (h * (1 / flat - 1))[:, None] * u
        d = np.linalg.norm(q, axis=1) - (radii[i] + (radii[i + 1] - radii[i]) * t)
        if flat != 1.0:
            d = d * (flat if flat > 0.5 else 0.5)
        out = d if out is None else (np.minimum(out, d) if k <= 0 else _smin(out, d, k))
    return out


def curve(pts, n):
    """Smooth resample of control points."""
    pts = np.array(pts, float)
    s = np.linspace(0, len(pts) - 1, n)
    from scipy.interpolate import CubicSpline
    return CubicSpline(np.arange(len(pts)), pts, bc_type='natural')(s)


def tube_y(p, rows, power=2.0):
    """Upright tube from (y, half_width, half_front, half_back, centre_f) rows, smoothly joined."""
    from scipy.interpolate import PchipInterpolator
    rows = np.array(sorted(rows), float)
    y = p[:, 1]
    yc = np.clip(y, rows[0, 0], rows[-1, 0])
    w, hf, hb, cf = PchipInterpolator(rows[:, 0], rows[:, 1:])(yc).T.astype(F32)
    x, f = p[:, 0], p[:, 2] - cf
    h = np.where(f > 0, hf, hb)
    if power == 2.0:
        k0 = np.sqrt((x / w) ** 2 + (f / h) ** 2)
    else:
        k0 = (np.abs(x / w) ** power + np.abs(f / h) ** power) ** (1 / power)
    k1 = np.sqrt((x / w ** 2) ** 2 + (f / h ** 2) ** 2)
    d = np.minimum((k0 - 1) * k0 / np.maximum(k1, 1e-5), 1.0)
    d = np.where(k0 < 0.35, -np.minimum(w, h) * (1 - k0), d) * 0.92
    over = np.maximum(y - rows[-1, 0], rows[0, 0] - y)
    return np.where(over > 0, np.hypot(np.maximum(d, 0), over), np.maximum(d, over))


def shell(d, t):
    """Cloth or plate of thickness 2t whose outer face is d = 2t."""
    return np.abs(d - t) - t


# ---------------------------------------------------------------- noise

_vol = ndimage.gaussian_filter(np.random.default_rng(7).standard_normal((64, 64, 64)), 1.0, mode='wrap').astype(F32)
_vol /= _vol.std()


def noise(p, scale):
    """Smooth noise, about -2..2; scale = cells per metre (one value or per axis)."""
    q = (p * np.asarray(scale, F32)).T
    return ndimage.map_coordinates(_vol, q % 64, order=1, mode='grid-wrap')


def ridges(p, scale, warp=0.5):
    n = noise(p, scale) + warp * noise(p + 3.1, np.asarray(scale) * 2.1)
    return np.exp(-(n * 1.5) ** 2)


# ---------------------------------------------------------------- parts

class Part:
    def __init__(self, mat, field, lo, hi, weights, cell=0.004, tris=2000, detail=None, paint=None, density=1.0):
        self.mat, self.field, self.weights = mat, field, weights
        self.lo, self.hi, self.cell, self.tris = V(*lo), V(*hi), cell, max(int(tris * DETAIL), 120)
        self.detail, self.paint, self.density = detail, paint, density

    def height(self, p):
        return self.detail(p) if self.detail else np.zeros(len(p), F32)

    def mesh(self):
        n = np.ceil((self.hi - self.lo) / self.cell).astype(int) + 1
        ax = [self.lo[i] + np.arange(n[i], dtype=F32) * self.cell for i in range(3)]
        # Coarse pass first, so the fine grid is only evaluated near the surface.
        step = 4
        cg = [np.arange(0, m + step, step) for m in n]
        pts = np.stack(np.meshgrid(*[self.lo[i] + cg[i] * self.cell for i in range(3)], indexing='ij'), -1).reshape(-1, 3).astype(F32)
        coarse = self.field(pts).reshape([len(c) for c in cg])
        near = np.abs(coarse) < self.cell * step * 2.2
        block = np.zeros([len(c) - 1 for c in cg], bool)
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    block |= near[dx:near.shape[0] - 1 + dx, dy:near.shape[1] - 1 + dy, dz:near.shape[2] - 1 + dz]
        block = ndimage.binary_dilation(block)
        fine = np.repeat(np.repeat(np.repeat(block, step, 0), step, 1), step, 2)[:n[0], :n[1], :n[2]]
        sign = np.repeat(np.repeat(np.repeat(coarse[:-1, :-1, :-1], step, 0), step, 1), step, 2)[:n[0], :n[1], :n[2]]
        vol = np.where(sign > 0, 1.0, -1.0).astype(F32) * self.cell * 8
        idx = np.argwhere(fine)
        vol[fine] = self.field(np.stack([ax[i][idx[:, i]] for i in range(3)], -1))
        # Close the surface at the box walls.
        for a in range(3):
            for e in (0, -1):
                s = [slice(None)] * 3
                s[a] = e
                vol[tuple(s)] = np.maximum(vol[tuple(s)], self.cell * 0.5)
        v, t, _, _ = measure.marching_cubes(vol, 0.0)
        v = (v * self.cell + self.lo).astype(F32)
        t = t[:, ::-1]
        if len(t) > self.tris:
            v, t = fast_simplification.simplify(v, t.astype(np.int32), target_count=self.tris, agg=3)
        # Outward winding check via the field gradient.
        fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        g = self.normal(v[t].mean(1))
        if (fn * g).sum() < 0:
            t = t[:, ::-1]
        return v.astype(F32), t.astype(np.int64)

    def normal(self, p, detail=False, e=0.0012):
        g = np.zeros_like(p)
        for i in range(3):
            o = np.zeros(3, F32)
            o[i] = e
            hi, lo = self.field(p + o), self.field(p - o)
            if detail and self.detail:
                hi, lo = hi - self.height(p + o), lo - self.height(p - o)
            g[:, i] = hi - lo
        return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


# ---------------------------------------------------------------- building and baking

def build(parts, size=2048, ao_cell=0.009, occluders=None):
    """Mesh, unwrap and paint the parts. Returns primitives by material plus albedo and normal images."""
    meshes = [pt.mesh() for pt in parts]
    atlas = xatlas.Atlas()
    for pt, (v, t) in zip(parts, meshes):
        atlas.add_mesh(v * pt.density, t.astype(np.uint32))
    co, po = xatlas.ChartOptions(), xatlas.PackOptions()
    co.max_iterations = 1
    co.max_cost = 3.0
    po.resolution = size
    po.padding = 4
    po.bruteForce = False
    atlas.generate(co, po)
    W, H = atlas.width, atlas.height
    n_pages = atlas.atlas_count
    out = []
    for i, pt in enumerate(parts):
        vmap, tri, uv = atlas[i]
        out.append((pt, meshes[i][0][vmap], tri.astype(np.int64), uv.astype(F32)))
    if n_pages > 1 or max(W, H) > size:  # pack looser: let xatlas pick the density
        return _retry(parts, meshes, size, ao_cell, occluders)
    return _bake(out, size, size, W, H, parts, ao_cell, occluders)


def _retry(parts, meshes, size, ao_cell, occluders):
    area = sum(np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1).sum() / 2 * pt.density ** 2
               for pt, (v, t) in zip(parts, meshes))
    texels = (size * size * 0.66 / area) ** 0.5
    for _ in range(12):
        atlas = xatlas.Atlas()
        for pt, (v, t) in zip(parts, meshes):
            atlas.add_mesh(v * pt.density, t.astype(np.uint32))
        co, po = xatlas.ChartOptions(), xatlas.PackOptions()
        co.max_iterations = 1
        co.max_cost = 3.0
        po.resolution = size
        po.texels_per_unit = texels
        po.padding = 4
        atlas.generate(co, po)
        if atlas.atlas_count == 1:
            break
        texels *= 0.94
    out = []
    for i, pt in enumerate(parts):
        vmap, tri, uv = atlas[i]
        out.append((pt, meshes[i][0][vmap], tri.astype(np.int64), uv.astype(F32)))
    return _bake(out, size, size, atlas.width, atlas.height, parts, ao_cell, occluders)


def _raster(uv_px, tri, size):
    """Texel -> triangle and barycentrics, for every triangle in pixel space (vectorised by box size)."""
    a, b, c = uv_px[tri[:, 0]], uv_px[tri[:, 1]], uv_px[tri[:, 2]]
    lo = np.floor(np.minimum(np.minimum(a, b), c) - 0.5).astype(int)
    hi = np.ceil(np.maximum(np.maximum(a, b), c) + 0.5).astype(int)
    det = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1])
    ok = np.abs(det) > 1e-9
    wh = hi - lo + 1
    n = wh[:, 0] * wh[:, 1]
    ids = np.repeat(np.arange(len(tri))[ok], n[ok])
    start = np.repeat(np.cumsum(n[ok]) - n[ok], n[ok])
    k = np.arange(len(ids)) - start
    px = lo[ids, 0] + k % wh[ids, 0]
    py = lo[ids, 1] + k // wh[ids, 0]
    qx, qy = px + 0.5 - a[ids, 0], py + 0.5 - a[ids, 1]
    e1, e2 = b[ids] - a[ids], c[ids] - a[ids]
    u = (qx * e2[:, 1] - e2[:, 0] * qy) / det[ids]
    v = (e1[:, 0] * qy - qx * e1[:, 1]) / det[ids]
    m = (u >= -0.02) & (v >= -0.02) & (u + v <= 1.02) & (px >= 0) & (py >= 0) & (px < size) & (py < size)
    return ids[m], px[m], py[m], np.stack([1 - u[m] - v[m], u[m], v[m]], 1).astype(F32)


def _bake(items, W, H, aw, ah, parts, ao_cell, occluders):
    size = W
    alb = np.zeros((size, size, 3), F32)
    nrm = np.zeros((size, size, 3), F32)
    nrm[..., 2] = 1
    hit = np.zeros((size, size), bool)
    lo = np.min([p.lo for p in parts], 0) - 0.06
    hi = np.max([p.hi for p in parts], 0) + 0.06
    g = [np.arange(lo[i], hi[i] + ao_cell, ao_cell, dtype=F32) for i in range(3)]
    gp = np.stack(np.meshgrid(*g, indexing='ij'), -1).reshape(-1, 3)
    occ = np.full(len(gp), 1.0, F32)
    for pt in (occluders or parts):
        m = np.all((gp > pt.lo - 0.1) & (gp < pt.hi + 0.1), 1)
        if m.any():
            inside = np.all((gp[m] > pt.lo) & (gp[m] < pt.hi), 1)
            d = pt.field(gp[m])
            occ[m] = np.minimum(occ[m], np.where(inside, d, np.maximum(d, 0.0)))
    occ = occ.reshape([len(a) for a in g])

    def ao(p, n):
        tot = np.zeros(len(p), F32)
        for s, w in ((0.012, 0.9), (0.03, 0.8), (0.06, 0.55), (0.11, 0.35)):
            d = ndimage.map_coordinates(occ, ((p + n * s - lo) / ao_cell).T, order=1, mode='nearest')
            tot += w * np.clip((s - d) / s, 0, 1)
        return np.clip(1 - tot * 0.42, 0, 1)

    prims = {}
    for pt, v, tri, uv in items:
        n = pt.normal(v)
        e1, e2 = v[tri[:, 1]] - v[tri[:, 0]], v[tri[:, 2]] - v[tri[:, 0]]
        d1, d2 = uv[tri[:, 1]] - uv[tri[:, 0]], uv[tri[:, 2]] - uv[tri[:, 0]]
        den = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
        # Tangents in glTF space (z = -f), with v pointing down in the image.
        T = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * np.sign(den)[:, None]
        B = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) * np.sign(den)[:, None]
        tan, bit = np.zeros_like(v), np.zeros_like(v)
        for k in range(3):
            np.add.at(tan, tri[:, k], T)
            np.add.at(bit, tri[:, k], B)
        tan -= n * (tan * n).sum(1, keepdims=True)
        tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-9)
        flip = V(1, 1, -1)
        gn, gt, gb = n * flip, tan * flip, bit * flip
        hand = np.where((np.cross(gn, gt) * gb).sum(1) < 0, 1.0, -1.0).astype(F32)  # +green = up the image
        px = uv * V(aw, ah)
        ids, x, y, bc = _raster(px, tri, size)
        w = tri[ids]
        P = (v[w] * bc[..., None]).sum(1)
        N0 = (gn[w] * bc[..., None]).sum(1)
        N0 /= np.maximum(np.linalg.norm(N0, axis=1, keepdims=True), 1e-9)
        T0 = (gt[w] * bc[..., None]).sum(1)
        T0 -= N0 * (T0 * N0).sum(1, keepdims=True)
        T0 /= np.maximum(np.linalg.norm(T0, axis=1, keepdims=True), 1e-9)
        B0 = np.cross(N0, T0) * hand[w[:, 0]][:, None]
        ns = pt.normal(P)
        P = P - ns * np.clip(pt.field(P), -0.004, 0.004)[:, None]
        nd = pt.normal(P, detail=True)
        G = nd * flip
        tn = np.stack([(G * T0).sum(1), (G * B0).sum(1), np.maximum((G * N0).sum(1), 0.15)], 1)
        tn /= np.linalg.norm(tn, axis=1, keepdims=True)
        # Convexity: edges catch light, creases hold grime.
        s = 0.005
        bend = np.clip((pt.field(P + ns * 0 + _perp(ns) * s) + pt.field(P - _perp(ns) * s)
                        + pt.field(P + _perp2(ns) * s) + pt.field(P - _perp2(ns) * s)) / (4 * s) * 2.2, -1, 1)
        c = pt.paint(P, ns, ao(P, ns), bend, pt.height(P)) if pt.paint else np.ones((len(P), 3), F32)
        alb[y, x], nrm[y, x], hit[y, x] = c, tn, True
        z = v * flip
        joints = pt.weights(v)
        prims.setdefault(pt.mat, []).append(
            dict(pos=z, nrm=gn, tan=np.concatenate([gt, hand[:, None]], 1), uv=px / size, tri=tri[:, ::-1], w=joints))
    fill = ndimage.distance_transform_edt(~hit, return_distances=False, return_indices=True)
    alb, nrm = alb[tuple(fill)], nrm[tuple(fill)]
    alb = (np.clip(alb, 0, 1) * 255 + 0.5).astype(np.uint8)
    nrm = (np.clip(nrm * 0.5 + 0.5, 0, 1) * 255 + 0.5).astype(np.uint8)
    return prims, Image.fromarray(alb), Image.fromarray(nrm)


def _perp(n):
    a = np.where(np.abs(n[:, 1:2]) < 0.9, V(0, 1, 0), V(1, 0, 0))
    t = np.cross(n, a)
    return t / np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)


def _perp2(n):
    return np.cross(n, _perp(n))


# ---------------------------------------------------------------- paint

def paint(base=(0.86, 0.86, 0.86), stroke=0.05, edge=0.10, cavity=0.30, shade=0.35, warm=0.05, mottle=0.04, extra=None):
    """Hand-painted look: brush strokes, cool grime in creases, light edges, soft top-down shading."""
    base = V(*base)

    def fn(p, n, ao, bend, h):
        streak = noise(p + noise(p, 9)[:, None] * 0.012, (90, 22, 90)) * 0.6 + noise(p + 5, (34, 60, 34)) * 0.4
        lum = 1 + stroke * np.round(streak * 2.2) / 2.2 + mottle * noise(p, 14)
        lum *= 1 - shade * (1 - ao) * 1.15
        lum *= 1 + 0.05 * n[:, 1]
        lum *= 1 + edge * smooth(0.12, 0.55, bend) - cavity * smooth(0.10, 0.6, -bend)
        lum *= 1 + np.clip(h * 60, -0.22, 0.08)
        c = base * lum[:, None]
        dark = np.clip(1 - lum, 0, 1)[:, None]
        c = c * (1 + dark * V(warm, 0, -warm * 0.4) * 2)
        return extra(p, n, c) if extra else c
    return fn


def metal_paint(base=(.86, .86, .86), wear=.24):
    turn = rot(31, 17, 42)

    def extra(p, n, c):
        return c * (1 + .10 * smooth(1.5, 2.1, noise(p @ turn, (30, 260, 90)))[:, None])
    return paint(base, stroke=.045, edge=wear, cavity=.40, shade=.40, warm=.08, extra=extra)


# ---------------------------------------------------------------- GLB

class Glb:
    """Minimal glTF writer. Start from an existing file's JSON to keep its skeleton and animations untouched."""

    def __init__(self, source=None):
        if source is None:
            self.j, self.b = {'asset': {'version': '2.0', 'generator': 'character_sculpt'}, 'scene': 0,
                              'scenes': [{'nodes': []}], 'nodes': []}, bytearray()
            self.j.update(accessors=[], bufferViews=[])
        else:
            raw = open(source, 'rb').read()
            n = struct.unpack('<I', raw[12:16])[0]
            j, blob = json.loads(raw[20:20 + n]), raw[28 + n:]
            keep = sorted({s['inverseBindMatrices'] for s in j['skins']}
                          | {s[k] for a in j['animations'] for s in a['samplers'] for k in ('input', 'output')})
            self.j, self.b = j, bytearray()
            olda, oldv = j['accessors'], j['bufferViews']
            j['accessors'], j['bufferViews'], remap = [], [], {}
            for i in keep:
                a, bv = dict(olda[i]), dict(oldv[olda[i]['bufferView']])
                size = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}[a['type']] * a['count'] * 4
                assert a['componentType'] == 5126 and 'byteStride' not in bv
                o = bv.get('byteOffset', 0) + a.pop('byteOffset', 0)
                a['bufferView'] = self._view(blob[o:o + size])
                remap[i] = len(j['accessors'])
                j['accessors'].append(a)
            for s in j['skins']:
                s['inverseBindMatrices'] = remap[s['inverseBindMatrices']]
            for a in j['animations']:
                for s in a['samplers']:
                    s['input'], s['output'] = remap[s['input']], remap[s['output']]
        for k in ('materials', 'textures', 'images', 'samplers', 'meshes'):
            self.j[k] = []

    def _view(self, data, target=None):
        while len(self.b) % 4:
            self.b.append(0)
        v = {'buffer': 0, 'byteOffset': len(self.b), 'byteLength': len(data)}
        if target:
            v['target'] = target
        self.b += data
        self.j['bufferViews'].append(v)
        return len(self.j['bufferViews']) - 1

    def _acc(self, a, kind, ctype, target=34962):
        d = {'bufferView': self._view(a.tobytes(), target), 'componentType': ctype, 'count': len(a), 'type': kind}
        if kind == 'VEC3':
            d['min'], d['max'] = a.min(0).tolist(), a.max(0).tolist()
        self.j['accessors'].append(d)
        return len(self.j['accessors']) - 1

    def texture(self, img, name, quality=90):
        buf = io.BytesIO()
        img.save(buf, 'WEBP', quality=quality, method=4)
        self.j['images'].append({'name': name, 'mimeType': 'image/webp', 'bufferView': self._view(buf.getvalue())})
        if not self.j['samplers']:
            self.j['samplers'].append({'magFilter': 9729, 'minFilter': 9987})
        self.j['textures'].append({'sampler': 0, 'extensions': {'EXT_texture_webp': {'source': len(self.j['images']) - 1}}})
        for k in ('extensionsUsed', 'extensionsRequired'):
            self.j[k] = sorted(set(self.j.get(k, [])) | {'EXT_texture_webp'})
        return len(self.j['textures']) - 1

    def mesh(self, name, prims, mats, albedo, normal, joints=None):
        """prims from build(); mats: name -> dict(color, rough, metal, glow)."""
        ta, tn = self.texture(albedo, 'paint'), self.texture(normal, 'normal', 88)
        out = []
        for m, chunks in sorted(prims.items(), key=lambda kv: list(mats).index(kv[0])):
            s = mats[m]
            mat = {'name': m, 'pbrMetallicRoughness': {
                'baseColorTexture': {'index': ta}, 'baseColorFactor': [float(c) ** 2.2 for c in s['color']] + [1.0],
                'metallicFactor': s.get('metal', 0.0), 'roughnessFactor': s.get('rough', 0.8)},
                'normalTexture': {'index': tn}}
            if s.get('glow'):
                mat['emissiveFactor'] = [float(c) ** 2.2 for c in s['color']]
            self.j['materials'].append(mat)
            base, tri = 0, []
            for c in chunks:
                tri.append(c['tri'] + base)
                base += len(c['pos'])
            cat = {k: np.concatenate([c[k] for c in chunks]).astype(F32) for k in ('pos', 'nrm', 'tan', 'uv')}
            attr = {'POSITION': self._acc(cat['pos'], 'VEC3', 5126), 'NORMAL': self._acc(cat['nrm'], 'VEC3', 5126),
                    'TANGENT': self._acc(cat['tan'], 'VEC4', 5126), 'TEXCOORD_0': self._acc(cat['uv'], 'VEC2', 5126)}
            if joints:
                w = np.concatenate([_dense(c['w'], len(c['pos']), joints) for c in chunks])
                top = np.argsort(-w, 1)[:, :4]
                ww = np.take_along_axis(w, top, 1)
                ww /= ww.sum(1, keepdims=True)
                attr['JOINTS_0'] = self._acc(np.where(ww > 0, top, 0).astype(np.uint8), 'VEC4', 5121)
                attr['WEIGHTS_0'] = self._acc(ww.astype(F32), 'VEC4', 5126)
            idx = np.concatenate(tri).reshape(-1)
            out.append({'attributes': attr, 'material': len(self.j['materials']) - 1,
                        'indices': self._acc(idx.astype(np.uint32), 'SCALAR', 5125, 34963)})
        self.j['meshes'].append({'name': name, 'primitives': out})
        return len(self.j['meshes']) - 1

    def save(self, path):
        while len(self.b) % 4:
            self.b.append(0)
        self.j['buffers'] = [{'byteLength': len(self.b)}]
        js = json.dumps({k: v for k, v in self.j.items() if v != []}, separators=(',', ':')).encode()
        js += b' ' * (-len(js) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(js) + len(self.b)))
            f.write(struct.pack('<II', len(js), 0x4E4F534A) + js + struct.pack('<II', len(self.b), 0x004E4942) + self.b)


def _dense(w, n, joints):
    out = np.zeros((n, len(joints)), F32)
    for name, val in w.items():
        out[:, joints.index(name)] = val
    return np.maximum(out, 0)


def triangles(prims):
    return sum(len(c['tri']) for ch in prims.values() for c in ch)
