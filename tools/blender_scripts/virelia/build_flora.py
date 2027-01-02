# Trees and plants of Virelia: virelia_flora.glb. Objects are named <kind>_<near|far>__<leaf|bark>, plants of the ground
# field <kind>__field. Leaves are cards of the atlas painted by paint_leaves.py, with normals of the whole crown, so the
# light falls on soft round clumps. Vertex colour: tint (rgb), own shade (a).
# Run: python build_flora.py   (needs the module bpy)
import math
import os

import bpy
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT = os.path.join(ROOT, "assets", "models", "worlds", "virelia", "virelia_flora.glb")
r = np.random.default_rng(5)
UP = np.array((0.0, 1.0, 0.0))
TILE = {"clump": (0, 0, 2), "leaves": (2, 0, 1), "leaves2": (3, 0, 1), "spray": (2, 1, 1), "broad": (3, 1, 1), "frond": (0, 2, 1), "reeds": (1, 2, 1), "vine": (2, 2, 1),
        "moss": (3, 2, 1), "grass": (0, 3, 1), "white": (1, 3, .5), "violet": (1.5, 3, .5), "yellow": (1, 3.5, .5), "blue": (1.5, 3.5, .5), "pine": (2, 3, 1), "bark": (3, 3, 1)}


PLAIN = (-1.0, -1.0)  # no picture: the shaders take the vertex colour, and let blue green glow


def unit(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def quv(name, u, v):
    x, y, s = TILE[name]
    m = 0.015
    return ((x + s * (m + u * (1 - 2 * m))) / 4, (y + s * (m + v * (1 - 2 * m))) / 4)


class Mesh:
    def __init__(self):
        self.v, self.f, self.uv, self.c, self.n = [], [], [], [], []

    def add(self, v, f, uv, c, n):
        o = len(self.v)
        self.v += [tuple(p) for p in v]
        self.f += [tuple(i + o for i in q) for q in f]
        self.uv += [tuple(q) for q in uv]
        self.c += [tuple(q) for q in c]
        self.n += [tuple(unit(q)) for q in n]

    def tube(self, pts, rad, sides=8, tile=2.6, col=(1, 1, 1), shade=1.0, lobe=None, atlas=False):
        """Round limb along pts. rad(t) or list; lobe(angle, t) stretches it. Bark uv: once round per `tile` metres."""
        pts = np.asarray(pts, float)
        n = len(pts)
        ts = np.linspace(0, 1, n)
        rad = [rad(t) for t in ts] if callable(rad) else rad
        tan = np.gradient(pts, axis=0)
        u = unit(np.cross(unit(tan[0]), (0.3, 0.1, 1.0)))
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        around = max(1, round(math.tau * max(rad) * 0.8 / tile))
        v, uv, c, nn = [], [], [], []
        for i in range(n):
            t = unit(tan[i])
            u = unit(u - t * np.dot(u, t))
            w = np.cross(t, u)
            for k in range(sides + 1):
                a = math.tau * k / sides
                R = rad[i] * (lobe(a, ts[i]) if lobe else 1)
                d = u * math.cos(a) + w * math.sin(a)
                v.append(pts[i] + d * R)
                nn.append(d)
                uv.append(quv("bark", (k / sides * 2) % 1.0001 if atlas else 0, min(L[i] / 14, 1)) if atlas else (k / sides * around, L[i] / tile))
                s = shade[i] if isinstance(shade, (list, np.ndarray)) else shade
                c.append((*col, s))
        m = sides + 1
        f = [(i * m + k, i * m + k + 1, (i + 1) * m + k + 1, (i + 1) * m + k) for i in range(n - 1) for k in range(sides)]
        o = len(self.v)
        self.add(v, f, uv, c, nn)
        if lobe:  # real normals where the shape is not round
            V = np.array(v).reshape(n, m, 3)
            du = np.roll(V[:, :-1], -1, 1) - np.roll(V[:, :-1], 1, 1)
            dv = np.gradient(V[:, :-1], axis=0)
            q = np.cross(dv, du)
            q /= np.maximum(np.linalg.norm(q, axis=2, keepdims=True), 1e-9)
            d = np.array(nn).reshape(n, m, 3)[:, :-1]
            q *= np.sign(np.sum(q * d, 2, keepdims=True))
            q = np.concatenate([q, q[:, :1]], 1).reshape(-1, 3)
            self.n[o:] = [tuple(e) for e in q]

    def card(self, c, x, y, tile, nrm, tint=(1, 1, 1), shade=(1, 1), foot=False):
        """Flat picture: middle (or middle of the lower edge) c, half width vector x, half height vector y."""
        c, x, y = (np.asarray(q, float) for q in (c, x, y))
        if foot:
            c = c + y
        v = [c - x - y, c + x - y, c + x + y, c - x + y]
        uv = [quv(tile, *q) for q in ((0, 1), (1, 1), (1, 0), (0, 0))]
        col = [(*tint, shade[0])] * 2 + [(*tint, shade[1])] * 2
        self.add(v, [(0, 1, 2, 3)], uv, col, nrm if isinstance(nrm, list) else [nrm] * 4)

    def ribbon(self, pts, half, side, tile, nrm, tint=(1, 1, 1), shade=1.0, root=0.0):
        """Picture bent along pts (from the foot of the tile to its top)."""
        n = len(pts)
        v, uv, c = [], [], []
        for i, p in enumerate(pts):
            t = i / (n - 1)
            v += [np.asarray(p) - np.asarray(side) * half, np.asarray(p) + np.asarray(side) * half]
            uv += [quv(tile, 0, 1 - t), quv(tile, 1, 1 - t)]
            s = shade * (root + (1 - root) * t) if root else shade
            c += [(*tint, s)] * 2
        self.add(v, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n - 1)], uv, c, [nrm] * len(v) if not isinstance(nrm, list) else nrm)

    def write(self, name):
        me = bpy.data.meshes.new(name)
        co = [(x, -z, y) for x, y, z in self.v]
        me.from_pydata(co, [], self.f)
        me.update()
        li = np.zeros(len(me.loops), int)
        me.loops.foreach_get("vertex_index", li)
        uv = np.array(self.uv, "f")[li]
        uv[:, 1] = 1 - uv[:, 1]
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.ravel())
        c = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        c.data.foreach_set("color", np.clip(np.array(self.c, "f"), 0, 1).ravel())
        me.color_attributes.active_color = c
        me.shade_smooth()
        nn = np.array(self.n)[:, [0, 2, 1]] * (1, -1, 1)
        me.normals_split_custom_set(nn[li].tolist())
        me.materials.append(bpy.data.materials.get(name.split("__")[1]) or bpy.data.materials.new(name.split("__")[1]))
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me))
        print("PART", name, sum(len(f) - 2 for f in self.f), "tris")


# ---------------------------------------------------------------- crowns
def crown_tint(y, lo, hi, n_up):
    """Sunlit yellow green on top of a clump, blue green deep below."""
    k = np.clip(0.30 + 0.45 * n_up + 0.38 * ((y - lo) / max(hi - lo, 1) - 0.5) + r.normal(0, 0.06), 0, 1)
    a, b = np.array((0.38, 0.54, 0.50)), np.array((1.12, 1.08, 0.86))
    return tuple(np.clip(a + (b - a) * k, 0, 1)), float(np.clip(0.35 + 0.75 * k, 0, 1))


def cushion(m, c, R, n, lo, hi, size, flat=0.72, tiles=("leaves", "leaves2")):
    """Round clump of leaf cards on an ellipsoid; its normals point outwards."""
    c = np.asarray(c, float)
    for i in range(n):
        y = 1 - 2 * (i + 0.5) / n
        a = i * 2.399963 + r.uniform(-0.3, 0.3)
        q = math.sqrt(max(0, 1 - y * y))
        d = np.array((q * math.cos(a), y, q * math.sin(a)))
        if d[1] < -0.55 and r.random() < 0.4:
            continue
        p = c + d * (R, R * flat, R) * r.uniform(0.74, 0.98) * (1 + 0.20 * math.sin(a * 3 + c[0]) * q)
        nrm = unit(d * (1, 1.25, 1))
        face = unit(d + r.normal(0, 0.42, 3))  # the card looks outwards, but not exactly
        x = unit(np.cross(UP + r.normal(0, 0.25, 3), face))
        yv = unit(np.cross(face, x))
        s = size * r.uniform(0.8, 1.25)
        t, sh = crown_tint(p[1], lo, hi, nrm[1])
        cor = [unit(nrm + 0.45 * unit(q)) for q in (-x - yv, x - yv, x + yv, -x + yv)]
        m.card(p, x * s, yv * s * 0.92, tiles[int(r.integers(len(tiles)))], cor, t, (sh * 0.80, min(1, sh * 1.12)))


def limb(a, b, bend, n=6):
    """Curved branch from a to b, lifted in the middle by bend."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = np.linspace(0, 1, n)[:, None]
    side = np.cross(unit(b - a), UP)
    return a + (b - a) * t + np.sin(t * math.pi) * (np.asarray(bend) if np.ndim(bend) else UP * bend) + side * np.sin(t * math.tau) * 0.05 * np.linalg.norm(b - a)


def vines(m, p, L, n=1, tile="vine"):
    for _ in range(n):
        a = r.uniform(0, math.pi)
        s = np.array((math.cos(a), 0, math.sin(a)))
        L2 = L * r.uniform(0.6, 1.2)
        m.card(np.asarray(p) + r.normal(0, 0.3, 3) * (1, 0, 1) - UP * L2 / 2, s * L2 * 0.30, UP * L2 / 2, tile, UP * 0.6 + np.cross(s, UP), (0.80, 0.90, 0.78), (0.5, 0.8))


def wander(p, d, L, n, curl, lift=0.0):
    """Gnarled branch: starts at p towards d, turns a little at every joint; lift pulls it up (or down)."""
    p, d = np.asarray(p, float), unit(d)
    pts = [p]
    for i in range(n):
        d = unit(d + r.normal(0, curl, 3) * (1, 0.7, 1) + UP * lift)
        p = p + d * L / n
        pts.append(p)
    return pts


def taper(w, e, n):
    """Radii from w to e, with swellings where the wood is knotty."""
    return [(w + (e - w) * t ** 0.8) * (1 + r.uniform(-0.07, 0.11) * (0 < t < 1)) for t in np.linspace(0, 1, n)]


def crooked(top, sway, seed, n):
    """Middle line of a trunk that leans one way, swings back and forks at the height top."""
    a = seed * 2.4
    d, e = np.array((math.cos(a), 0, math.sin(a))), np.array((-math.sin(a), 0, math.cos(a)))
    return [(d * sway * (1.25 * math.sin(t * 3.6) - 0.35 * t) + e * sway * 0.75 * math.sin(t * 5.2) * t) * min(1, t * 2.6) ** 1.2 + UP * (top * t) for t in np.linspace(0, 1, n)]


def far_crown(far, clumps, lo, hi, small, side=4):
    """A clump from afar: a few tilted pictures, wider than high, so that the layers of the crown stay apart."""
    for i, (c, q) in enumerate(clumps):
        if q < small:
            continue
        ph = r.uniform(0, 6)
        for j in range(side):
            a = math.tau * j / side + ph
            d = unit(np.array((math.cos(a), 0.30 * (j % 2), math.sin(a))))
            x = unit(np.cross(UP, d) + UP * r.uniform(-0.22, 0.22))
            yv = unit(np.cross(d, x))
            t, sh = crown_tint(c[1] + q * 0.1, lo, hi, 0.25)
            cor = [unit(d * 0.6 + 0.9 * u + 0.15 * UP) for u in (-x - yv, x - yv, x + yv, -x + yv)]
            far.card(c + d * q * 0.38, x * q * r.uniform(1.0, 1.25), yv * q * r.uniform(0.66, 0.84), ("clump", "clump", "leaves")[int(r.integers(3))], cor, t, (sh * 0.55, min(1, sh * 1.18)))
        far.card(c + UP * q * 0.30, (q * 1.10, 0, 0), (0, 0, -q * 1.10), "clump", UP, crown_tint(c[1] + q, lo, hi, 1)[0], (0.9, 1))


def giant(kind, H, R, seed, sway=2.2, fork=0.40, arms=5, leaves=1.0):
    """Old forest giant: twisted fluted trunk on high roots, heavy winding arms from a low fork, a crown in separate clouds."""
    global r
    r = np.random.default_rng(seed)
    bark, leaf, far = Mesh(), Mesh(), Mesh()
    roots = 8
    ph = r.uniform(0, 1)
    ang = [ph + math.tau * (i + r.uniform(-0.22, 0.22)) / roots for i in range(roots)]
    top = H * fork
    n = 14
    trunk = crooked(top, sway, seed, n)
    trunk[0] = trunk[0] - UP * 0.3
    tt = np.linspace(0, 1, n)
    rad = [R * (0.60 + 0.34 * math.exp(-top * t / 6.0) + 0.50 * math.exp(-top * t / 1.9) + 0.16 * max(0, t - 0.72) / 0.28) for t in tt]

    def lobe(a, t):  # deep flutes wind round the trunk and run out into the roots
        b = a + t * 1.9
        f = math.exp(-top * t / 4)
        return 1 + 0.10 * math.cos(b * 5 + 1.3) + 0.06 * math.cos(b * 8 - t * 5) + 0.05 * math.sin(a * 3 + t * 11) + 0.12 * math.cos(a * roots) * f
    shade = [0.55, 0.64, 0.76, 0.9] + [1.0] * (n - 7) + [0.92, 0.84, 0.74]
    bark.tube(trunk, rad, 18, 2.6, (1, 1, 1), shade, lobe)
    for i in range(4):  # knots and the collars of lost branches
        k = 3 + int(r.integers(n - 6))
        a = r.uniform(0, math.tau)
        d = np.array((math.cos(a), 0.25, math.sin(a)))
        o = trunk[k] + d * rad[k] * 0.72
        w = R * r.uniform(0.17, 0.27)
        bark.tube([o, o + d * R * 0.30, o + d * R * 0.42, o + d * R * 0.34], [w * 1.7, w * 1.15, w * 0.95, w * 0.35], 8, 1.5, (0.92, 0.90, 0.86), [0.75, 0.95, 0.9, 0.12])
    for i, a in enumerate(ang):  # roots: high on the trunk, winding over the ground, forking
        d = np.array((math.cos(a), 0, math.sin(a)))
        s = np.cross(d, UP)
        L = R * r.uniform(2.8, 4.6)
        y0 = R * r.uniform(1.0, 2.1)
        k = r.uniform(-0.6, 0.6)
        q = np.linspace(0, 1, 9)
        heart = trunk[min(n - 1, int(round(y0 / top * (n - 1))))] * (1, 0, 1)  # the trunk leans: start inside it
        pts = [heart * (1 - t) ** 2 + d * (R * (0.28 + 0.22 * min(1, t * 4)) + L * t) + s * (k * L * 0.45 * t * t + 0.34 * R * math.sin(t * 7 + i) * t) + UP * (y0 * (1 - t) ** 2.3 + 0.30 * (1 - t) - 0.40 * t + 0.14 * R * math.sin(t * 9 + i) * (t > 0.2) * (1 - t)) for t in q]
        w = R * r.uniform(0.25, 0.36)
        bark.tube(pts, [w * (1.30 - 1.08 * t ** 0.8) for t in q], 6, 1.6, (0.95, 1, 0.95), 0.86)
        for sg, at in ((-1, 3), (1, 5))[:1 + i % 2]:
            e = pts[-1] + s * L * (-0.42 * sg) - d * L * r.uniform(0.0, 0.25) - UP * 0.1
            bark.tube(limb(pts[at], e, 0.12 * R, 5), [w * 0.60 * (1 - 0.8 * t) for t in np.linspace(0, 1, 5)], 5, 1.6, (0.95, 1, 0.95), 0.84)
        if i % 3 == 1:  # stilt root that leaves an opening
            f = d * R * 2.5 + s * R * 0.9 - UP * 0.3
            bark.tube(limb(heart + d * R * 0.35 + UP * y0 * 1.3, f, d * R * 0.5 + UP * R * 0.3, 7), [w * 0.6 * (1 - 0.45 * t) for t in np.linspace(0, 1, 7)], 7, 1.6, (0.95, 1, 0.95), 0.86)
        if i % 2 == 0:
            far.tube([pts[0] + UP * 0.2, pts[3], pts[6], pts[8]], [w * 1.25, w * 1.0, w * 0.6, w * 0.15], 3, col=(0.80, 0.98, 0.72), shade=0.9, atlas=True)
    lo, hi = H * 0.40, H
    clumps = []
    for i in range(arms):  # heavy arms out of the fork, the first ones lower and flatter
        a = ph * 3 + math.tau * i / arms + r.uniform(-0.28, 0.28)
        d = np.array((math.cos(a), 0, math.sin(a)))
        rise = (0.35, 0.95, 0.55, 1.25, 0.75, 0.45)[i % 6]
        base = trunk[-1 - (i % 3)] + d * rad[-1] * 0.25
        L = H * r.uniform(0.40, 0.50)
        pts = wander(base, d + UP * rise, L, 9, 0.20, 0.045)
        w = R * r.uniform(0.36, 0.46)
        ws = taper(w, w * 0.16, 10)
        ws[0] *= 1.25
        bark.tube(pts, ws, 7, 2.0, (0.95, 0.95, 0.92), [0.72, 0.85, 0.9, 0.85, 0.8, 0.74, 0.68, 0.62, 0.58, 0.55], lambda b, t: 1 + 0.08 * math.cos(b * 3 + t * 9))
        far.tube([pts[k] for k in (0, 2, 4, 6, 9)], [ws[k] * 1.05 for k in (0, 2, 4, 6, 9)], 4, col=(0.80, 0.82, 0.78), shade=0.78, atlas=True)
        clumps.append((pts[-1] + UP * H * 0.02, H * r.uniform(0.125, 0.160)))
        clumps.append((pts[6] + UP * H * r.uniform(0.05, 0.09), H * r.uniform(0.095, 0.125)))
        for j, sg in ((3, 1), (5, -1), (6, 1)):  # side branches, each bent its own way
            a2 = a + sg * r.uniform(0.6, 1.15)
            b = wander(pts[j], np.array((math.cos(a2), r.uniform(0.05, 0.75), math.sin(a2))), H * r.uniform(0.17, 0.25), 5, 0.26, 0.03)
            v = ws[j] * 0.58
            bark.tube(b, taper(v, v * 0.15, 6), 5, 2.0, (0.95, 0.95, 0.92), 0.68)
            clumps.append((b[-1] + UP * 0.4, H * r.uniform(0.080, 0.115)))
            if j == 3:
                far.tube([b[0], b[2], b[5]], [v, v * 0.7, v * 0.2], 3, col=(0.80, 0.82, 0.78), shade=0.7, atlas=True)
            if j != 5:
                t = wander(b[2], unit(b[3] - b[2]) + np.array((math.cos(a2 - sg), 0.5, math.sin(a2 - sg))) * 0.8, H * 0.10, 3, 0.25)
                bark.tube(t, [v * 0.38, v * 0.26, v * 0.16, 0.02], 4, 2.0, (0.95, 0.95, 0.92), 0.64)
        vines(leaf, pts[4] - UP * ws[4] * 0.6, H * 0.16, 1)
        vines(leaf, pts[7], H * 0.13, 1, "moss")
    a = ph * 3 + 0.7  # the crooked leader fills the middle
    lead = wander(trunk[-1], np.array((math.cos(a) * 0.4, 1, math.sin(a) * 0.4)), H * (0.90 - fork) * 0.86, 6, 0.20, 0.05)
    w = rad[-1] * 0.55
    bark.tube(lead, taper(w, w * 0.2, 7), 8, 2.0, (0.95, 0.95, 0.92), 0.68)
    far.tube([lead[0], lead[3], lead[6]], [w, w * 0.6, w * 0.2], 4, col=(0.80, 0.82, 0.78), shade=0.65, atlas=True)
    clumps += [(lead[6], H * 0.145), (lead[4] + np.array((math.cos(a + 2), 0.2, math.sin(a + 2))) * H * 0.13, H * 0.115), (lead[4] + np.array((math.cos(a - 2), 0.1, math.sin(a - 2))) * H * 0.13, H * 0.115)]
    if kind != "giantv":  # one low old branch on the trunk, and skirts so that the wood closes above the hero
        b = ph * 3 + 2.6
        k = n // 2 + 1
        p = wander(trunk[k], np.array((math.cos(b), 0.22, math.sin(b))), H * 0.26, 6, 0.26, 0.05)
        bark.tube(p, taper(R * 0.22, R * 0.04, 7), 7, 1.8, (0.95, 0.97, 0.92), 0.8)
        far.tube([p[0], p[3], p[6]], [R * 0.22, R * 0.15, R * 0.05], 3, col=(0.80, 0.82, 0.78), shade=0.78, atlas=True)
        clumps.append((p[-1] + UP * 0.3, H * 0.085))
        vines(leaf, p[3], H * 0.10, 2, "moss")
    for c, q in clumps:
        cushion(leaf, c, q, int(leaves * (14 + 24 * (q / (H * 0.15)))), lo, hi, q * 0.50, 0.56, ("leaves", "leaves2", "leaves", "spray"))
    far.tube([trunk[k] for k in (0, 2, 4, 6, 8, 10, 13)], [rad[k] * (1.1 if k else 1.25) for k in (0, 2, 4, 6, 8, 10, 13)], 8, col=(0.80, 0.82, 0.78), shade=[0.62, 0.9, 1, 1, 1, 0.9, 0.72], atlas=True)
    far_crown(far, clumps, lo, hi, H * 0.088)
    bark.write(kind + "_near__bark")
    leaf.write(kind + "_near__leaf")
    far.write(kind + "_far__leaf")


def broad_tree(kind, H, R, seed):
    """Ordinary tree between the giants: crooked, forked low, leaves in clouds."""
    global r
    r = np.random.default_rng(seed)
    bark, leaf, far = Mesh(), Mesh(), Mesh()
    top = H * 0.42
    trunk = crooked(top, H * 0.038, seed, 8)
    trunk[0] = trunk[0] - UP * 0.3
    rad = [R * (0.72 + 0.95 * math.exp(-top * t / 0.9) + 0.18 * (1 - t)) for t in np.linspace(0, 1, 8)]
    bark.tube(trunk, rad, 10, 1.7, (1, 1, 1), [0.6, 0.85, 1, 1, 1, 0.95, 0.85, 0.75], lambda a, t: 1 + 0.11 * math.cos(a * 4 + t * 4) + 0.05 * math.cos(a * 7 - t * 9))
    for i in range(6):
        a = math.tau * i / 6 + r.uniform(-.3, .3)
        d = np.array((math.cos(a), 0, math.sin(a)))
        s = np.cross(d, UP) * r.uniform(-1.2, 1.2) * R
        bark.tube([d * R * 0.7 + UP * R * 1.7, d * R * 1.7 + UP * R * 0.65, d * R * 2.9 + UP * R * 0.12 + s * 0.5, d * R * 4.4 - UP * 0.25 + s], [R * 0.45, R * 0.36, R * 0.24, R * 0.06], 5, 1.4, (0.95, 1, 0.95), 0.85)
    clumps = []
    for i in range(4):
        a = math.tau * i / 4 + r.uniform(-.35, .35)
        d = np.array((math.cos(a), 0, math.sin(a)))
        pts = wander(trunk[-1 - i % 2], d + UP * (0.7, 1.5, 0.9, 2.2)[i], H * r.uniform(0.38, 0.47), 7, 0.24, 0.05)
        w = R * 0.56
        bark.tube(pts, taper(w, w * 0.15, 8), 6, 1.6, (0.95, 0.96, 0.92), 0.76)
        far.tube([pts[0], pts[3], pts[7]], [w, w * 0.65, w * 0.2], 3, col=(0.80, 0.82, 0.78), shade=0.78, atlas=True)
        clumps += [(pts[-1], H * r.uniform(0.135, 0.17)), (pts[4] + d * H * 0.03 + UP * H * 0.07, H * 0.115)]
        a2 = a + (0.9 if i % 2 else -0.9)
        b = wander(pts[3], np.array((math.cos(a2), 0.35, math.sin(a2))), H * 0.21, 4, 0.26)
        bark.tube(b, taper(w * 0.55, w * 0.1, 5), 5, 1.6, (0.95, 0.96, 0.92), 0.7)
        clumps.append((b[-1], H * r.uniform(0.10, 0.125)))
    clumps.append((trunk[-1] + UP * H * 0.34, H * 0.15))
    for c, q in clumps:
        cushion(leaf, c, q, int(9 + 12 * q / (H * 0.15)), H * 0.45, H, q * 0.55, 0.60, ("leaves", "leaves2", "spray"))
    vines(leaf, clumps[2][0] - UP * H * 0.04, H * 0.14, 2, "moss")
    far.tube([trunk[k] for k in (0, 1, 3, 5, 7)], [rad[k] * 1.08 for k in (0, 1, 3, 5, 7)], 5, col=(0.80, 0.82, 0.78), shade=[0.7, 0.9, 1, 1, 0.75], atlas=True)
    far_crown(far, clumps, H * 0.45, H, 0, 3)
    bark.write(kind + "_near__bark")
    leaf.write(kind + "_near__leaf")
    far.write(kind + "_far__leaf")


def pine(kind, H, seed):
    """Tall conifer of the southern heights."""
    global r
    r = np.random.default_rng(seed)
    bark, leaf, far = Mesh(), Mesh(), Mesh()
    bark.tube([(0, -0.4, 0), (0.1, H * 0.3, 0), (0, H * 0.65, 0.1), (0, H * 0.98, 0)], [H * 0.030, H * 0.022, H * 0.014, 0.03], 8, 1.6, (0.92, 0.88, 0.86), [0.7, 0.95, 0.7, 0.5])
    n = 13
    for i in range(n):
        k = i / (n - 1)
        y = H * (0.16 + 0.80 * k)
        L = H * 0.215 * (1 - k) ** 0.85 + 0.45
        for j in range(7 if k < 0.6 else 5):
            a = j * math.tau / (7 if k < 0.6 else 5) + i * 1.1 + r.uniform(-.2, .2)
            d = np.array((math.cos(a), 0, math.sin(a)))
            s = np.cross(d, UP)
            pts = [np.array((0, y, 0)) + d * L * q + UP * L * (0.10 * math.sin(q * 3) - 0.36 * q * q) for q in (0, 0.5, 1)]
            c = 0.55 + 0.45 * k
            leaf.ribbon(pts, L * 0.36, s, "pine", [unit(UP * 0.8 + d * 0.8 + s * z) for q in range(3) for z in (-0.4, 0.4)], (c * 0.86, c * 0.98, c * 0.90), 0.95, 0.45)
    for j in range(3):
        a = j * math.pi / 3
        x = np.array((math.cos(a), 0, math.sin(a)))
        far.card((0, H * 0.10, 0), x * H * 0.215, UP * H * 0.46, "pine", [unit(UP * 0.5 + q) for q in (-x, x, x * 0.4 + UP, -x * 0.4 + UP)], (0.80, 0.92, 0.84), (0.55, 1.0), True)
    far.tube([(0, -0.4, 0), (0, H * 0.3, 0)], [H * 0.03, H * 0.02], 4, col=(0.7, 0.68, 0.66), shade=0.8, atlas=True)
    bark.write(kind + "_near__bark")
    leaf.write(kind + "_near__leaf")
    far.write(kind + "_far__leaf")


# ---------------------------------------------------------------- plants of the ground field (origin at the foot)
def field():
    global r
    r = np.random.default_rng(77)
    m = Mesh()  # grass: single blades, bent, darker at the foot
    for i in range(7):
        a, q = r.uniform(0, math.tau), 0.26 * math.sqrt(r.uniform(0, 1))
        p = np.array((math.cos(a) * q, 0, math.sin(a) * q))
        b = r.uniform(0, math.tau)
        d, s = np.array((math.cos(b), 0, math.sin(b))), np.array((-math.sin(b), 0, math.cos(b)))
        h, w, l = r.uniform(0.22, 0.46), r.uniform(0.018, 0.028), r.uniform(0.05, 0.22)
        v = [p - s * w - UP * 0.05, p + s * w - UP * 0.05, p + s * w * 0.75 + UP * h * 0.55 + d * l * 0.3, p - s * w * 0.75 + UP * h * 0.55 + d * l * 0.3, p + UP * h + d * l]
        t = r.uniform(0.85, 1.12)
        m.add(v, [(0, 1, 2, 3), (3, 2, 4)], [quv("grass", 0.5, 0.95)] * 5, [(t * .9, t * .9, t * .85, 0.42)] * 2 + [(t * .9, t * .9, t * .85, 0.85)] * 2 + [(t * .9, t * .9, t * .8, 1.0)], [UP + d * 0.25] * 5)
    m.write("grass__field")
    m = Mesh()
    for i in range(3):  # tall tuft seen from further away
        a = i * math.pi / 3
        x = np.array((math.cos(a), 0, math.sin(a)))
        m.card((0, -0.06, 0), x * 0.62, UP * 0.36, "grass", UP, (1, 1, 1), (0.45, 1.0), True)
    m.write("tuft__field")
    m = Mesh()  # wide groups that keep the ground full far away
    for i in range(7):
        a, q = i * 2.4, 1.5 * math.sqrt(i / 6)
        x = np.array((math.cos(a * 1.7), 0, math.sin(a * 1.7)))
        s = r.uniform(0.75, 1.25)
        m.card((math.cos(a) * q, -0.08, math.sin(a) * q), x * 0.80 * s, UP * 0.40 * s, "grass", UP, (1, 1, 1), (0.40, 1.0), True)
    for i, k in enumerate(("white", "yellow", "violet")):
        a = i * 2.1 + 1
        m.card((math.cos(a) * 1.2, 0.10, math.sin(a) * 1.2), np.array((math.cos(a), 0, math.sin(a))) * 0.36, UP * 0.36, k, UP, (1, 1, 1), (0.6, 1), True)
    m.write("sward__field")
    m = Mesh()
    for i in range(6):
        a, q = i * 2.4, 1.3 * math.sqrt(i / 5)
        x = np.array((math.cos(a * 1.7), 0, math.sin(a * 1.7)))
        s = r.uniform(0.8, 1.3)
        m.card((math.cos(a) * q, -0.08, math.sin(a) * q), x * 0.72 * s, UP * 0.46 * s, ("broad", "spray", "spray")[i % 3], UP, (0.86, 0.92, 0.86), (0.35, 1.0), True)
    for i in range(6):
        a = i * math.tau / 6
        d = np.array((math.cos(a), 0, math.sin(a)))
        m.ribbon([d * 1.3 * q + UP * 0.9 * math.sin(q * 2.35) for q in (0.05, 0.5, 1.0)], 0.40, np.cross(d, UP), "frond", UP + d * 0.3, (0.9, 0.95, 0.88), 1.0, 0.35)
    m.write("thicket__field")
    m = Mesh()
    for i in range(8):
        a = i * math.tau / 8 + r.uniform(-.2, .2)
        d, s = np.array((math.cos(a), 0, math.sin(a))), np.array((-math.sin(a), 0, math.cos(a)))
        L, e = r.uniform(0.75, 1.15), r.uniform(0.35, 0.62)
        pts = [d * L * q + UP * (e * math.sin(q * 2.35) * 1.25) for q in (0.02, 0.35, 0.68, 1.0)]
        t = r.uniform(0.85, 1.05)
        m.ribbon(pts, 0.27 * L, s, "frond", UP + d * 0.3, (t, t, t * 0.95), 1.0, 0.35)
    m.write("fern__field")
    m.write("potfern__leaf")  # the same plants for pots and edges, placed by hand
    m = Mesh()
    for i in range(4):
        a = i * math.pi / 4
        x = np.array((math.cos(a), 0, math.sin(a)))
        m.card((r.uniform(-.1, .1), -0.05, r.uniform(-.1, .1)), x * 0.5, unit(UP + np.cross(x, UP) * 0.3) * 0.42, "broad", UP, (1, 1, 1), (0.4, 1), True)
    m.write("broad__field")
    m = Mesh()
    for i, k in enumerate(("white", "white", "yellow")):
        a = i * 1.05
        m.card((r.uniform(-.25, .25), -0.03, r.uniform(-.25, .25)), np.array((math.cos(a), 0, math.sin(a))) * 0.24, UP * 0.24, k, UP, (1, 1, 1), (0.5, 1), True)
    m.write("meadow__field")
    m = Mesh()
    for i, k in enumerate(("violet", "blue", "violet")):
        a = i * 1.05
        m.card((r.uniform(-.25, .25), -0.03, r.uniform(-.25, .25)), np.array((math.cos(a), 0, math.sin(a))) * 0.27, UP * 0.27, k, UP, (1, 1, 1), (0.5, 1), True)
    m.write("bells__field")
    m.write("potbells__leaf")
    m = Mesh()
    lo, hi = 0, 2.4
    for c, q, n in (((0, 0.75, 0), 0.95, 22), ((0.75, 0.5, 0.3), 0.62, 12), ((-0.5, 0.45, 0.6), 0.6, 12)):
        cushion(m, c, q, n, lo, hi, q * 0.55, 0.85)
    m.write("bush__field")
    m.write("shrub__leaf")
    m = Mesh()
    for i in range(3):
        a = i * math.pi / 3
        x = np.array((math.cos(a), 0, math.sin(a)))
        m.card((0, -0.04, 0), x * 0.36, UP * 0.30, ("broad", "spray", "broad")[i], UP, (0.95, 1.0, 0.85), (0.5, 1), True)
    m.write("crop__leaf")
    m = Mesh()  # sapling
    m.tube([(0, -0.1, 0), (0.08, 1.2, 0), (0, 2.5, 0.08)], [0.07, 0.05, 0.02], 4, col=(0.7, 0.68, 0.6), shade=0.8, atlas=True)
    for c, q, n in (((0.1, 2.9, 0), 0.85, 15), ((0.5, 2.1, 0.3), 0.5, 8), ((-0.45, 2.3, -0.2), 0.5, 8)):
        cushion(m, c, q, n, 1.6, 3.8, q * 0.6)
    m.write("sapling__field")
    # Mushrooms: colour in the vertices, the shader lets bright caps glow (blue is above red there)
    m = Mesh()
    for x, z, h, R in ((0, 0, 0.42, 0.24), (0.27, 0.12, 0.26, 0.15), (-0.2, 0.2, 0.2, 0.12), (0.08, -0.26, 0.3, 0.17), (-0.26, -0.12, 0.13, 0.08)):
        mushroom(m, x, z, h, R, PLAIN, 6)
    m.write("shroom__field")
    m = Mesh()  # stones
    for x, z, s in ((0, 0, 0.30), (0.45, 0.2, 0.17), (-0.3, 0.38, 0.13)):
        pebble(m, x, z, s, PLAIN)
    m.write("stones__field")
    m = Mesh()  # fallen twigs
    for i in range(3):
        a = r.uniform(0, math.tau)
        d = np.array((math.cos(a), 0, math.sin(a)))
        p = r.uniform(-0.4, 0.4, 3) * (1, 0, 1)
        m.tube([p - d * 0.6 + UP * 0.02, p + UP * 0.07, p + d * 0.7 + UP * 0.03], [0.03, 0.035, 0.012], 4, col=(0.62, 0.52, 0.42), shade=0.85, atlas=True)
    m.write("twigs__field")


def mushroom(m, x, z, h, R, uv, sides=8):
    base = np.array((x, -0.04, z))
    m.tube([base, base + UP * h * 0.6 + r.normal(0, 0.02, 3), base + UP * h], [R * 0.24, R * 0.17, R * 0.2], 5, col=(0.60, 0.74, 0.70), shade=[0.45, 0.8, 1])
    m.uv[-18:] = [uv] * 18
    prof = [(0.05, 0.55), (0.55, 0.42), (0.92, 0.12), (1.0, -0.12), (0.55, -0.02), (0.15, 0.0)]
    v, c, nn = [], [], []
    for i, (q, y) in enumerate(prof):
        for k in range(sides):
            a = math.tau * k / sides
            v.append(base + np.array((math.cos(a) * q * R, h + y * R, math.sin(a) * q * R)))
            spot = 0.22 * (i == 1 and k % 2) + 0.10 * (i == 0)
            c.append((0.16 + spot, 0.50 + spot, 0.56 + spot, 1.0) if i < 3 else ((0.42, 0.88, 0.84, 1.0) if i == 3 else (0.26, 0.62, 0.62, 0.8)))
            nn.append((math.cos(a) * q, 1.2 - q if i < 4 else -1, math.sin(a) * q))
    f = [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k) for i in range(len(prof) - 1) for k in range(sides)] + [tuple(range(sides))[::-1]]
    m.add(v, f, [uv] * len(v), c, nn)


def pebble(m, x, z, s, uv):
    v, nn = [], []
    for i in range(4):
        for k in range(6):
            a = math.tau * (k + 0.5 * (i % 2)) / 6
            q = (1.0, 0.98, 0.62, 0.12)[i] * r.uniform(0.85, 1.12)
            d = np.array((math.cos(a) * q, (-0.25, 0.22, 0.52, 0.62)[i], math.sin(a) * q))
            v.append(np.array((x, 0, z)) + d * s)
            nn.append(d + UP * 0.2)
    f = [(i * 6 + k, i * 6 + (k + 1) % 6, (i + 1) * 6 + (k + 1) % 6, (i + 1) * 6 + k) for i in range(3) for k in range(6)] + [tuple(range(18, 24))[::-1]]
    c = [(0.50, 0.49, 0.44, (0.5, 0.85, 1, 1)[i]) if i < 3 else (0.50, 0.55, 0.36, 1) for i in range(4) for _ in range(6)]
    m.add(v, f, [uv] * 24, c, nn)


# ---------------------------------------------------------------- roots, trunks, mushrooms of the open land
def shelf(m, p, d, R):
    """Bracket fungus on a trunk, growing towards d."""
    s = np.cross(d, UP)
    n = 7
    a = np.linspace(-math.pi / 2, math.pi / 2, n)
    rim = [np.asarray(p) + (d * math.cos(q) + s * math.sin(q)) * R for q in a]
    v = [np.asarray(p) - d * 0.05 + UP * R * 0.12] + [q + UP * 0.02 for q in rim] + [np.asarray(p) - d * 0.05 - UP * R * 0.16]
    f = [(0, i + 1, i + 2) for i in range(n - 1)] + [(n + 1, i + 2, i + 1) for i in range(n - 1)]
    m.add(v, f, [PLAIN] * len(v), [(0.95, 0.66, 0.36, 1)] + [(1.0, 0.90, 0.68, 1)] * n + [(0.8, 0.62, 0.42, 0.7)], [UP] * len(v))


def ferns(m, p, n, size, k=0.0):
    for i in range(n):
        a = i * math.tau / n + k
        d, s = np.array((math.cos(a), 0, math.sin(a))), np.array((-math.sin(a), 0, math.cos(a)))
        L = size * r.uniform(0.8, 1.2)
        m.ribbon([np.asarray(p) + d * L * q + UP * L * 0.62 * math.sin(q * 2.35) for q in (0.02, 0.35, 0.68, 1.0)], 0.27 * L, s, "frond", UP + d * 0.3, (0.92, 0.95, 0.9), 1.0, 0.4)


def drape(m, a, b, L, n):
    """Moss and creepers hanging from a limb between a and b."""
    for i in range(n):
        p = np.asarray(a) + (np.asarray(b) - np.asarray(a)) * (i + r.uniform(0.2, 0.8)) / n
        s = unit((np.asarray(b) - np.asarray(a)) * (1, 0, 1))
        h = L * r.uniform(0.55, 1.1)
        m.card(p - UP * h * 0.5, s * h * 0.42, UP * h * 0.5, ("moss", "vine")[i % 2], np.cross(s, UP) + UP * 0.5, (0.9, 0.95, 0.85), (0.6, 0.9))


def log(kind, L, R, seed, lift):
    """Fallen giant: hollow broken end, root plate or stubs, moss, shelves of fungus, ferns."""
    global r
    r = np.random.default_rng(seed)
    b, l = Mesh(), Mesh()
    n = 9
    pts = [np.array((L * (q - 0.5), R * 0.62 + lift * q + 0.12 * math.sin(q * 7), 0.35 * math.sin(q * 4 + seed))) for q in np.linspace(0, 1, n)]
    lobe = lambda a, t: 1 + 0.07 * math.cos(a * 4 + t * 3) + 0.05 * math.cos(a * 7)  # noqa: E731
    b.tube(pts, [R * (1.05 - 0.22 * q) for q in np.linspace(0, 1, n)], 14, 1.9, (0.98, 0.96, 0.92), 0.92, lobe)
    d = unit(pts[0] - pts[1])  # hollow end
    b.tube([pts[0], pts[0] - d * 0.02, pts[0] - d * R * 1.6], [R * 1.04, R * 0.74, R * 0.5], 14, 1.9, (0.95, 0.72, 0.50), [0.9, 0.55, 0.05])
    for i in range(9):  # splinters round it
        a = i * math.tau / 9 + r.uniform(-.2, .2)
        o = np.array((0, math.cos(a), math.sin(a))) * R * 0.92
        b.tube([pts[0] + o - d * 0.3, pts[0] + o * 1.02 + d * r.uniform(0.25, 0.8)], [R * 0.17, 0.02], 4, 1.2, (1.0, 0.84, 0.62), 0.95)
    e = pts[-1]
    for i in range(8):  # torn roots at the other end
        a = i * math.tau / 8 + r.uniform(-.25, .25)
        o = np.array((0.35, math.cos(a), math.sin(a)))
        q = R * r.uniform(1.5, 2.6)
        f = e + o * q
        f[1] = max(f[1], -0.25)
        b.tube(limb(e - unit(pts[-1] - pts[-2]) * 0.4 + o * (0, 1, 1) * R * 0.45, f, R * 0.18, 5), [R * 0.26, R * 0.21, R * 0.15, R * 0.09, 0.02], 6, 1.3, (0.95, 0.94, 0.9), 0.85)
    for i in range(3):  # stubs of limbs
        p = pts[2 + 2 * i]
        a = r.uniform(-0.9, 0.9)
        o = unit(np.array((r.uniform(-.4, .4), math.cos(a), math.sin(a))))
        b.tube([p + o * R * 0.6, p + o * R * 1.5, p + o * R * r.uniform(1.8, 2.8) + UP * 0.2], [R * 0.24, R * 0.17, R * 0.05], 6, 1.2, (1, 0.98, 0.94), 0.95)
    for i in range(7):
        p = pts[1 + i % 7] + np.array((r.uniform(-.4, .4), 0, 0))
        sg = 1 if i % 3 else -1
        shelf(l, p + np.array((0, R * r.uniform(-0.1, 0.4), sg * R * 0.92)), np.array((0, 0, sg)), r.uniform(0.18, 0.42))
    for i in (1, 3, 5, 6):
        ferns(l, pts[i] + UP * R * 0.93 + (0, 0, r.uniform(-.3, .3)), 6, r.uniform(0.5, 0.85), i)
    drape(l, pts[2] + (0, 0, R * 0.95), pts[6] + (0, 0, R * 0.85), R * 1.1, 4)
    drape(l, pts[2] - (0, 0, R * 0.95), pts[6] - (0, 0, R * 0.85), R * 1.1, 4)
    for i in range(3):
        x = r.uniform(-L * 0.4, L * 0.4)
        mushroom(l, x, R * 1.35 * (1 if i % 2 else -1), r.uniform(0.3, 0.55), r.uniform(0.15, 0.28), PLAIN)
    b.write(kind + "__bark")
    l.write(kind + "__leaf")


def arch(kind):
    """Huge old root that leaps over the ground; a hero and a speeder pass beneath."""
    global r
    r = np.random.default_rng(3)
    b, l = Mesh(), Mesh()
    main_ = [np.array((-9.5 + 19 * q, -1.2 + 7.4 * math.sin(math.pi * q) ** 0.75, 1.6 * math.sin(q * 5))) for q in np.linspace(0, 1, 13)]
    lobe = lambda a, t: 1 + 0.09 * math.cos(a * 3 + t * 6) + 0.05 * math.cos(a * 7 - t * 4)  # noqa: E731
    b.tube(main_, [1.45 - 0.75 * q for q in np.linspace(0, 1, 13)], 12, 2.1, (1, 0.98, 0.94), 0.92, lobe)
    for q, z, w in ((3, 5.0, 0.62), (4, -5.5, 0.55), (7, 4.4, 0.5), (8, -4.0, 0.42), (10, 3.4, 0.36)):  # side roots run down to the ground
        p = main_[q]
        e = np.array((p[0] + r.uniform(-1.5, 2.5), -0.5, p[2] + z))
        b.tube(limb(p, e, UP * 1.3 + np.array((0, 0, z * 0.22)), 8), [w * (1 - 0.55 * t) for t in np.linspace(0, 1, 8)], 8, 1.6, (0.98, 0.98, 0.94), 0.88)
    drape(l, main_[3] - UP * 0.9, main_[9] - UP * 0.6, 2.2, 7)
    for i in (2, 4, 6, 9):
        ferns(l, main_[i] + UP * (1.2 - 0.05 * i), 6, 0.8, i)
    for x, z in ((-7.6, 1.8), (-7.2, 2.6), (6.8, -1.6), (7.4, 1.2)):
        mushroom(l, x, z, r.uniform(0.5, 0.95), r.uniform(0.28, 0.5), PLAIN)
    b.write(kind + "__bark")
    l.write(kind + "__leaf")


def stump(kind):
    global r
    r = np.random.default_rng(8)
    b, l = Mesh(), Mesh()
    b.tube([(0, -0.3, 0), (0, 0.5, 0), (0.05, 1.1, 0), (0.08, 1.7, 0)], [1.25, 0.95, 0.85, 0.88], 13, 1.8, (1, 0.97, 0.92), [0.7, 0.9, 1, 1], lambda a, t: 1 + 0.10 * math.cos(a * 5) * (1.2 - t) + 0.05 * math.cos(a * 9))
    b.tube([(0.08, 1.7, 0), (0.08, 1.62, 0), (0.08, 0.9, 0)], [0.87, 0.6, 0.35], 13, 1.8, (1.0, 0.76, 0.52), [0.95, 0.6, 0.1])
    for i in range(8):
        a = i * math.tau / 8 + 0.2
        o = np.array((math.cos(a), 0, math.sin(a)))
        b.tube([o * 0.8 + UP * 1.4 + UP * 0.2, o * 0.86 + UP * r.uniform(1.8, 2.5)], [0.17, 0.02], 4, 1.2, (1.0, 0.86, 0.64), 0.95)
        if i % 2:
            q = r.uniform(2.1, 3.2)
            b.tube([o * 0.7 + UP * 0.75, o * 1.4 + UP * 0.30, o * q - UP * 0.25], [0.30, 0.22, 0.05], 6, 1.3, (0.96, 0.98, 0.93), 0.86)
    ferns(l, (0.1, 1.45, 0), 7, 0.8)
    for a in (0.4, 1.3, 2.4, 4.4):
        o = np.array((math.cos(a), 0, math.sin(a)))
        shelf(l, o * 0.9 + UP * r.uniform(0.5, 1.2), o, r.uniform(0.2, 0.36))
    mushroom(l, 1.3, 0.5, 0.5, 0.3, PLAIN)
    mushroom(l, 1.6, 0.1, 0.3, 0.18, PLAIN)
    b.write(kind + "__bark")
    l.write(kind + "__leaf")


def shrooms(kind):
    """Group of tall glowing mushrooms."""
    global r
    r = np.random.default_rng(14)
    l = Mesh()
    for x, z, h, R in ((0, 0, 2.3, 1.05), (1.25, 0.5, 1.45, 0.72), (-0.95, 0.9, 1.1, 0.55), (0.35, -1.2, 1.7, 0.80), (-1.1, -0.7, 0.7, 0.36), (1.7, -0.7, 0.6, 0.3), (0.5, 1.5, 0.5, 0.26), (-1.8, 0.2, 0.4, 0.2)):
        mushroom(l, x, z, h, R, PLAIN, 11)
    ferns(l, (-0.4, 0, -1.9), 6, 0.9)
    ferns(l, (1.0, 0, 1.6), 5, 0.7)
    l.write(kind + "__leaf")


def reedbed(kind):
    global r
    r = np.random.default_rng(15)
    m = Mesh()
    for i in range(7):
        a = r.uniform(0, math.pi)
        x = np.array((math.cos(a), 0, math.sin(a)))
        m.card((r.normal(0, 0.8), -0.9, r.normal(0, 0.8)), x * 0.85, UP * r.uniform(0.95, 1.3), "reeds", UP, (1, 1, 0.95), (0.5, 1), True)
    m.write(kind + "__leaf")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    giant("gianta", 34.0, 2.3, 21, 1.9, 0.38)
    giant("giantb", 28.0, 1.8, 34, 1.9, 0.43)
    giant("giantv", 44.0, 3.5, 52, 0.7, 0.52, 6)  # carries the decks of the tree village
    broad_tree("tree", 17.0, 0.55, 5)
    broad_tree("treeb", 13.0, 0.40, 8)
    pine("pine", 21.0, 3)
    log("log_a", 11.0, 0.85, 4, 0.5)
    log("log_b", 7.5, 0.55, 9, 0.2)
    arch("arch")
    stump("stump")
    shrooms("shrooms")
    reedbed("reeds")
    field()
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_vertex_color="ACTIVE", export_materials="EXPORT", export_tangents=False)


if __name__ == "__main__":
    main()
