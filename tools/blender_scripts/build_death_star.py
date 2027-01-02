"""
Star Wars: Wild Space - the Death Star (hull, hull for a planet's sky, walkable inside, reactor regulator).
Run:  blender --background --python tools/blender_scripts/build_death_star.py -- [exterior] [far] [interior] [regulator] [--textures]
Exports to assets/models/missions/. `far` is baked from the exterior, so it builds that first. --textures repaints
assets/textures/ships/death_star_{hull,city}_*.png.

Everything here is written in GODOT coordinates (metres, +Y up), Geo.build() turns them into Blender's.
Exterior: origin in the centre of the station. Interior: y=0 is the deck of docking bay 327, in the game it sits at
(0, -8.5, 551) inside the hull. Objects called Detail* get no collision. check_rooms() proves with rays that no room has a hole.
"""
import math
import os
import random
import sys
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import aaa_ship_lib as lib

OUT_DIR = os.path.join(lib.PROJECT_ROOT, "assets", "models", "missions")
TAU = math.tau
V = Vector

# Interior materials
PANEL, DARK, PALE, CONSOLE, GLOSS, STEEL, WHITE, RED, CYAN, AMBER, GLASS, CORE, HAZE = range(13)
# Exterior materials
HULL, CITY, METAL, LAMP, GREEN, BEACON = range(6)

YELLOW = (0.80, 0.50, 0.06)
RUBBER = (0.035, 0.037, 0.042)
IRON = (0.16, 0.17, 0.19)
CHROME = (0.42, 0.44, 0.47)
BLACK = (0.012, 0.013, 0.016)
OXIDE = (0.38, 0.07, 0.045)


# ------------------------------------------------------------------ materials

def tinted(mat):
    """Multiplies the vertex colour into the base colour: it carries the tint of every plate and the baked shade."""
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Color"
    base = bsdf.inputs["Base Color"]
    if base.is_linked:
        src = base.links[0].from_socket
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type = 'RGBA', 'MULTIPLY'
        mix.inputs["Factor"].default_value = 1.0
        nt.links.new(src, mix.inputs[6])
        nt.links.new(vc.outputs["Color"], mix.inputs[7])
        nt.links.new(mix.outputs[2], base)
    else:
        nt.links.new(vc.outputs["Color"], base)
    return mat


def glow(name, col, strength):
    return lib.make_pbr_mat(name, None, tint=(*[c * 0.25 for c in col], 1), roughness=0.3, metallic=0.0, emission=((*col, 1), strength))


def interior_mats():
    glass = lib.make_pbr_mat("DsGlass", None, tint=(0.55, 0.70, 0.80, 1), metallic=0.0, roughness=0.05, alpha=0.07, double_sided=True)
    return [
        tinted(lib.make_pbr_mat("DsPanel", "hull_imperial_slate")),
        tinted(lib.make_pbr_mat("DsDark", "hull_gunmetal_ribbed")),
        tinted(lib.make_pbr_mat("DsPale", "capital_hull_greeble")),
        tinted(lib.make_pbr_mat("DsConsole", "cockpit_console_panel", use_emission_map=True, em_strength=2.4)),
        tinted(lib.make_pbr_mat("DsGloss", None, metallic=0.25, roughness=0.16)),
        tinted(lib.make_pbr_mat("DsSteel", None, metallic=0.35, roughness=0.48)),
        glow("DsLightWhite", (0.86, 0.94, 1.0), 2.6),
        glow("DsLightRed", (1.0, 0.13, 0.07), 2.8),
        glow("DsLightCyan", (0.22, 0.72, 1.0), 2.2),
        glow("DsLightAmber", (1.0, 0.60, 0.22), 2.4),
        glass,
        glow("DsCore", (0.30, 0.74, 1.0), 2.8),
        glow("DsHaze", (0.10, 0.22, 0.32), 0.55),
    ]


def exterior_mats():
    return [
        tinted(lib.make_pbr_mat("DsHull", "death_star_hull", use_emission_map=True, em_strength=4.0)),
        tinted(lib.make_pbr_mat("DsCity", "death_star_city", use_emission_map=True, em_strength=4.0)),
        tinted(lib.make_pbr_mat("DsMetal", None, metallic=0.35, roughness=0.55)),
        glow("DsLamp", (1.0, 0.86, 0.62), 3.2),
        glow("DsEmitter", (0.25, 1.0, 0.42), 3.6),
        glow("DsBeacon", (1.0, 0.14, 0.08), 3.4),
    ]


# The shared ship textures are darker than an Imperial wall: brighten their tints (the result stays below 1)
GAIN = {PANEL: 1.75, DARK: 1.5, PALE: 1.7}
# uv per metre of the box projection
UV = {PANEL: 0.17, DARK: 0.24, PALE: 0.075, CONSOLE: 0.5, GLOSS: 0.3, STEEL: 0.3}
# Regions (u0, v0, u1, v1) of cockpit_console_panel
KEYS, GAUGES, SLOTS, SCREEN, BLANK = (0.03, 0.55, 0.325, 0.97), (0.675, 0.55, 0.97, 0.97), (0.03, 0.03, 0.48, 0.50), (0.535, 0.215, 0.945, 0.47), (0.36, 0.55, 0.64, 0.97)


# ------------------------------------------------------------------ geometry

class Geo:
    """Collects the faces of one mesh object in Godot coordinates."""

    def __init__(self, seed=1, uv=None):
        self.v, self.f, self.m, self.c, self.u = [], [], [], [], []
        self.index, self.piece, self.off = {}, 0, (0.0, 0.0)
        self.rng, self.uvs = random.Random(seed), uv or UV

    def start(self):
        """New piece: its vertices are not shared with others and its texture starts somewhere else."""
        self.piece += 1
        self.off = (self.rng.random(), self.rng.random())

    def face(self, pts, mat, tint=(1, 1, 1), uv=None):
        ids = []
        for p in pts:
            key = (self.piece, round(p[0], 4), round(p[1], 4), round(p[2], 4))
            i = self.index.get(key)
            if i is None:
                i = self.index[key] = len(self.v)
                self.v.append(V(p))
            if i not in ids:
                ids.append(i)
            elif uv is not None:
                uv = None
        if len(ids) < 3:
            return
        if uv is None:
            q = [self.v[i] for i in ids]
            n = (q[1] - q[0]).cross(q[2] - q[0])
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            s, (ou, ov) = self.uvs.get(mat, 0.2), self.off
            if ay >= ax and ay >= az:
                uv = [(p.x * s + ou, p.z * s + ov) for p in q]
            elif ax >= az:
                uv = [(p.z * s + ou, p.y * s + ov) for p in q]
            else:
                uv = [(p.x * s + ou, p.y * s + ov) for p in q]
        self.f.append(ids)
        self.m.append(mat)
        self.c.append(tint)
        self.u.append(uv)

    def tris(self):
        return sum(len(f) - 2 for f in self.f)

    def clip(self, d, c):
        """Cuts away everything with p.d > c; only for geometry with explicit uv and no boxes."""
        f2, m2, c2, u2 = [], [], [], []
        h = [p.dot(d) - c for p in self.v]
        for ids, m, col, uv in zip(self.f, self.m, self.c, self.u):
            if all(h[i] <= 0 for i in ids):
                f2.append(ids); m2.append(m); c2.append(col); u2.append(uv)
                continue
            if all(h[i] > 0 for i in ids):
                continue
            out, ouv = [], []
            for k in range(len(ids)):
                a, b = ids[k], ids[(k + 1) % len(ids)]
                if h[a] <= 0:
                    out.append(a); ouv.append(uv[k])
                if (h[a] <= 0) != (h[b] <= 0):
                    t = h[a] / (h[a] - h[b])
                    self.v.append(self.v[a].lerp(self.v[b], t))
                    h.append(0.0)
                    out.append(len(self.v) - 1)
                    ub = uv[(k + 1) % len(ids)]
                    ouv.append((uv[k][0] + (ub[0] - uv[k][0]) * t, uv[k][1] + (ub[1] - uv[k][1]) * t))
            if len(out) > 2:
                f2.append(out); m2.append(m); c2.append(col); u2.append(ouv)
        self.f, self.m, self.c, self.u = f2, m2, c2, u2

    def build(self, name, mats, loc=(0, 0, 0), angle=35.0):
        """Mesh object with its origin at loc (Godot)."""
        me = bpy.data.meshes.new(name)
        o = V(loc)
        used_v = sorted({i for f in self.f for i in f})
        remap = {i: k for k, i in enumerate(used_v)}
        me.from_pydata([(p.x - o.x, -(p.z - o.z), p.y - o.y) for p in (self.v[i] for i in used_v)], [], [[remap[i] for i in f] for f in self.f])
        used = sorted(set(self.m))
        for m in used:
            me.materials.append(mats[m])
        slot = {m: k for k, m in enumerate(used)}
        me.polygons.foreach_set("material_index", [slot[m] for m in self.m])
        me.polygons.foreach_set("use_smooth", [True] * len(self.f))
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", [x for uv in self.u for p in uv for x in p])
        col = me.color_attributes.new("Color", 'FLOAT_COLOR', 'CORNER')
        gain = GAIN if self.uvs is not EXT_UV else {}
        col.data.foreach_set("color", [x for f, c, m in zip(self.f, self.c, self.m) for _ in f for x in (*[min(1.0, q * gain.get(m, 1.0)) for q in c[:3]], 1.0)])
        me.set_sharp_from_angle(angle=math.radians(angle))
        me.update()
        ob = bpy.data.objects.new(name, me)
        ob.location = (o.x, -o.z, o.y)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def shade(k, c=(1.0, 1.0, 1.0)):
    return (c[0] * k, c[1] * k, c[2] * k)


def tint_of(t):
    return (t, t, t) if isinstance(t, (int, float)) else t


class Frame:
    """Local space of a wall, floor or prop. Seen from inside the room: x = to the right, y = up, z = out of the wall."""

    def __init__(self, geo, m=None):
        self.g, self.m = geo, m or Matrix.Identity(4)

    def sub(self, loc=(0, 0, 0), rx=0.0, ry=0.0, rz=0.0):
        m = self.m @ Matrix.Translation(V(loc))
        for a, ax in ((ry, 'Y'), (rx, 'X'), (rz, 'Z')):
            if a:
                m = m @ Matrix.Rotation(math.radians(a), 4, ax)
        return Frame(self.g, m)

    def on(self, geo):
        return Frame(geo, self.m)

    def face(self, pts, mat, tint=1.0, uv=None):
        self.g.face([self.m @ V(p) for p in pts], mat, tint_of(tint), uv)

    def box(self, x0, x1, y0, y1, z0, z1, mat, bev=0.0, tint=1.0, skip=""):
        """skip: letters of faces nobody can see: l r d u b f (b = towards the wall, f = towards the room)."""
        g = self.g
        g.start()
        t = tint_of(tint)
        if isinstance(tint, (int, float)):
            t = shade(t[0] * g.rng.uniform(0.94, 1.05))
        b = min(bev, (x1 - x0) * 0.45, (y1 - y0) * 0.45, (z1 - z0) * 0.45)
        X, Y, Z = (x0, x1), (y0, y1), (z0, z1)
        sides = (("l", 0, 0), ("r", 0, 1), ("d", 1, 0), ("u", 1, 1), ("b", 2, 0), ("f", 2, 1))
        lim = (X, Y, Z)
        names = {(0, 0): "l", (0, 1): "r", (1, 0): "d", (1, 1): "u", (2, 0): "b", (2, 1): "f"}

        def corner(s, axis):   # the corner s of the box as it lies on the face `axis`
            p = []
            for k in range(3):      # towards a skipped face the box simply runs on, without a chamfer
                inset = b if k != axis and names[(k, s[k])] not in skip else 0.0
                p.append(lim[k][s[k]] + (inset if s[k] == 0 else -inset))
            return p
        for name, ax, hi in sides:
            if name in skip:
                continue
            a1, a2 = (ax + 1) % 3, (ax + 2) % 3
            pts = []
            for e1, e2 in ((0, 0), (1, 0), (1, 1), (0, 1)):
                s = [0, 0, 0]
                s[ax], s[a1], s[a2] = hi, e1, e2
                pts.append(corner(s, ax))
            self.face(pts if hi else pts[::-1], mat, t)
        if b <= 0.0:
            return
        lt = shade(1.12, t)
        for ax in range(3):      # edges parallel to ax
            a1, a2 = (ax + 1) % 3, (ax + 2) % 3
            for e1 in (0, 1):
                for e2 in (0, 1):
                    if names[(a1, e1)] in skip or names[(a2, e2)] in skip:
                        continue
                    s0, s1 = [0, 0, 0], [0, 0, 0]
                    s0[a1] = s1[a1] = e1
                    s0[a2] = s1[a2] = e2
                    s1[ax] = 1
                    pts = [corner(s0, a1), corner(s1, a1), corner(s1, a2), corner(s0, a2)]
                    self.face(pts if e1 != e2 else pts[::-1], mat, lt)
        for s in ((i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)):
            if any(names[(i, s[i])] in skip for i in range(3)):
                continue
            pts = [corner(s, 0), corner(s, 1), corner(s, 2)]
            self.face(pts if sum(s) % 2 else pts[::-1], mat, lt)

    def panel(self, x0, x1, y0, y1, d, mat, ch=None, tint=1.0, z=0.0, uv=None):
        """Raised plate on the wall: front face and four sloping sides."""
        self.g.start()
        ch = d * 0.8 if ch is None else ch
        ch = min(ch, (x1 - x0) * 0.4, (y1 - y0) * 0.4)
        t = tint_of(tint)
        if isinstance(tint, (int, float)):
            t = shade(t[0] * self.g.rng.uniform(0.93, 1.06))
        lo = [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]
        hi = [(x0 + ch, y0 + ch, z + d), (x1 - ch, y0 + ch, z + d), (x1 - ch, y1 - ch, z + d), (x0 + ch, y1 - ch, z + d)]
        self.face(hi, mat, t, None if uv is None else [(uv[0], uv[1]), (uv[2], uv[1]), (uv[2], uv[3]), (uv[0], uv[3])])
        if d <= 0.031:          # thinner than a hand: the sides would only cost triangles
            return
        for k in range(4):
            j = (k + 1) % 4
            self.face((lo[k], lo[j], hi[j], hi[k]), mat, shade(0.9, t), None if uv is None else [(0.35, 0.6)] * 4)

    def rim(self, x0, x1, y0, y1, w, d, mat, tint=1.0, z=0.0, deep=None, ch=0.03):
        """Picture frame around an opening: w wide, d proud of the wall, its inside reaching `deep` into it."""
        self.g.start()
        t = tint_of(tint)
        deep = z if deep is None else deep
        rings = [(w, z), (w, z + d - ch), (w - ch, z + d), (ch, z + d), (0.0, z + d - ch), (0.0, deep)]
        loops = [[(x0 - o, y0 - o, q), (x1 + o, y0 - o, q), (x1 + o, y1 + o, q), (x0 - o, y1 + o, q)] for o, q in rings]
        for i, (a, b) in enumerate(zip(loops, loops[1:])):
            for k in range(4):
                j = (k + 1) % 4
                self.face((a[k], a[j], b[j], b[k]), mat, shade(1.12, t) if i in (1, 3) else t)

    def lamp(self, x0, x1, y0, y1, mat=WHITE, d=0.05, edge=0.05, tint=0.5, z=0.0):
        """Light strip in a dark bezel."""
        self.panel(x0 - edge, x1 + edge, y0 - edge, y1 + edge, d, DARK, 0.02, tint, z)
        self.panel(x0, x1, y0, y1, 0.025, mat, 0.01, 1.0, z + d)

    def sheet(self, x0, x1, y0, y1, mat, tint=1.0, holes=(), step=2.0, z=0.0, vary=0.0):
        """Wall surface with rectangular holes (x0, x1, y0, y1, depth of the reveal)."""
        self.g.start()

        def cuts(lo, hi, extra):
            es = sorted({lo, hi, *[e for e in extra if lo < e < hi]})
            out = [es[0]]
            for a, b in zip(es, es[1:]):
                n = max(1, math.ceil((b - a) / step - 1e-6))
                out += [a + (b - a) * (k + 1) / n for k in range(n)]
            return out
        xs = cuts(x0, x1, [e for h in holes for e in h[:2]])
        ys = cuts(y0, y1, [e for h in holes for e in h[2:4]])
        for a0, a1 in zip(xs, xs[1:]):
            for b0, b1 in zip(ys, ys[1:]):
                cx, cy = (a0 + a1) / 2, (b0 + b1) / 2
                if any(h[0] < cx < h[1] and h[2] < cy < h[3] for h in holes):
                    continue
                t = tint_of(tint)
                if vary:
                    t = shade(1 + self.g.rng.uniform(-vary, vary), t)
                self.face(((a0, b0, z), (a1, b0, z), (a1, b1, z), (a0, b1, z)), mat, t)
        for a0, a1, b0, b1, deep in holes:
            if deep <= 0:
                continue
            c = [(a0, b0), (a1, b0), (a1, b1), (a0, b1)]
            for k in range(4):
                (p, q), (r, s) = c[k], c[(k + 1) % 4]
                if k == 0 and abs(b0 - y0) < 1e-4:
                    continue   # the floor goes through
                self.face(((p, q, z), (r, s, z), (r, s, z - deep), (p, q, z - deep)), mat, tint)

    def cyl(self, p0, p1, r, mat, r1=None, n=10, tint=1.0, caps=True, arc=(0.0, 1.0)):
        g = self.g
        g.start()
        p0, p1 = V(p0), V(p1)
        r1 = r if r1 is None else r1
        ax = (p1 - p0).normalized()
        e1 = ax.orthogonal().normalized() if abs(ax.y) < 0.99 else V((1, 0, 0))
        e2 = ax.cross(e1)
        full = arc == (0.0, 1.0)
        ring = [[p + (e1 * math.cos(a) + e2 * math.sin(a)) * q for a in (TAU * (arc[0] + (arc[1] - arc[0]) * k / n) for k in range(n if full else n + 1))]
                for p, q in ((p0, r), (p1, r1))]
        m = len(ring[0])
        for k in range(m if full else m - 1):
            j = (k + 1) % m
            self.face((ring[0][k], ring[0][j], ring[1][j], ring[1][k]), mat, tint)
        if caps:
            if r > 0.001:
                self.face(ring[0][::-1], mat, tint)
            if r1 > 0.001:
                self.face(ring[1], mat, tint)

    def pipe(self, pts, r, mat=STEEL, tint=IRON, n=8):
        for a, b in zip(pts, pts[1:]):
            self.cyl(a, b, r, mat, n=n, tint=tint, caps=True)

    def lathe(self, prof, mat, c=(0, 0, 0), n=24, tint=1.0, arc=(0.0, 1.0), close=False):
        """Profile [(radius, height)] turned around the local y axis; seen from outside when it runs upwards."""
        g = self.g
        g.start()
        full = arc == (0.0, 1.0)
        angs = [TAU * (arc[0] + (arc[1] - arc[0]) * k / n) for k in range(n + 1)]
        prof = list(prof) + ([prof[0]] if close else [])
        for i, ((r0, h0), (r1, h1)) in enumerate(zip(prof, prof[1:])):
            mm = mat[i % len(mat)] if isinstance(mat, (list, tuple)) else mat
            tt = tint[i % len(tint)] if isinstance(tint, list) else tint
            for a, b in zip(angs, angs[1:]):
                pt = lambda r, h, q: (c[0] + r * math.sin(q), c[1] + h, c[2] + r * math.cos(q))
                self.face((pt(r0, h0, a), pt(r0, h0, b), pt(r1, h1, b), pt(r1, h1, a)), mm, tt)
        return full

    def torus(self, c, R, r, mat, n=24, k=6, tint=1.0, rx=0.0):
        f = self.sub(c, rx=rx)
        f.lathe([(R + r * math.cos(a), r * math.sin(a)) for a in (TAU * i / k for i in range(k))], mat, n=n, tint=tint, close=True)

    def prism(self, poly, z0, z1, mat, tint=1.0, caps=True):
        """Counter-clockwise polygon [(x, y)] pulled from z0 to z1."""
        self.g.start()
        for k in range(len(poly)):
            (a, b), (c, d) = poly[k], poly[(k + 1) % len(poly)]
            self.face(((a, b, z0), (c, d, z0), (c, d, z1), (a, b, z1)), mat, tint)
        if caps:
            self.face([(x, y, z1) for x, y in poly], mat, tint)
            self.face([(x, y, z0) for x, y in reversed(poly)], mat, tint)

    def screen(self, x0, x1, y0, y1, region, z=0.0, tint=1.0):
        self.g.start()
        u0, v0, u1, v1 = region
        self.face(((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)), CONSOLE, tint, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])

    def text(self, s, x, y, size, mat, tint=1.0, z=0.02):
        cu = bpy.data.curves.new("t", 'FONT')
        cu.body, cu.size, cu.align_x, cu.align_y, cu.resolution_u = s, size, 'CENTER', 'CENTER', 1
        ob = bpy.data.objects.new("t", cu)
        bpy.context.scene.collection.objects.link(ob)
        me = bpy.data.meshes.new_from_object(ob)
        self.g.start()
        for p in me.polygons:
            pts = [(me.vertices[i].co.x + x, me.vertices[i].co.y + y, z) for i in p.vertices]
            self.face(pts if p.normal.z > 0 else pts[::-1], mat, tint)
        bpy.data.objects.remove(ob)
        bpy.data.meshes.remove(me)
        bpy.data.curves.remove(cu)

    def emblem(self, x, y, r, mat=STEEL, tint=(0.62, 0.64, 0.68), z=0.008, n=36):
        """Imperial cog: a broad ring, six spokes that widen outwards, and the hub."""
        self.g.start()
        arc = lambda q, a: (x + q * r * math.cos(a), y + q * r * math.sin(a), z)
        for k in range(n):
            a, b = TAU * k / n, TAU * (k + 1) / n
            self.face((arc(0.86, a), arc(1.0, a), arc(1.0, b), arc(0.86, b)), mat, tint)
            self.face((arc(0.0, a), arc(0.15, a), arc(0.15, b)), mat, tint)
        for k in range(6):
            a = TAU * k / 6 + TAU / 12
            w0, w1 = 0.10, 0.34
            self.face((arc(0.24, a - w0), arc(0.52, a - 0.13), arc(0.52, a + 0.13), arc(0.24, a + w0)), mat, tint)
            self.face((arc(0.52, a - 0.13), arc(0.60, a - w1), arc(0.88, a - w1), arc(0.88, a), arc(0.88, a + w1), arc(0.60, a + w1), arc(0.52, a + 0.13)), mat, tint)


def wall(geo, side, at, y=0.0):
    """side: direction the wall looks to. x of the frame is -z for '+x', z for '-x', x for '+z', -x for '-z'."""
    u, o = {"+x": ((0, 0, -1), (at, y, 0)), "-x": ((0, 0, 1), (at, y, 0)), "+z": ((1, 0, 0), (0, y, at)), "-z": ((-1, 0, 0), (0, y, at))}[side]
    u, v = V(u), V((0, 1, 0))
    return frame_of(geo, o, u, v)


def frame_of(geo, o, u, v):
    u, v = V(u).normalized(), V(v).normalized()
    n = u.cross(v)
    return Frame(geo, Matrix(((u.x, v.x, n.x, o[0]), (u.y, v.y, n.y, o[1]), (u.z, v.z, n.z, o[2]), (0, 0, 0, 1))))


def ceiling(geo, y):
    """x = x, y = z, looking down."""
    return frame_of(geo, (0, y, 0), (1, 0, 0), (0, 0, 1))


def deck(geo, y=0.0):
    """x = x, y = -z, looking up."""
    return frame_of(geo, (0, y, 0), (1, 0, 0), (0, 0, -1))


def floor_grid(geo, x0, x1, z0, z1, y, cell, mat, tint, seam=0.035, vary=0.18, holes=(), seam_tint=0.25):
    """Floor plates with dark inlaid seams in one plane, so nothing flickers and nobody stumbles."""
    f = deck(geo, y)
    nx, nz = max(1, round((x1 - x0) / cell)), max(1, round((z1 - z0) / cell))
    dx, dz = (x1 - x0) / nx, (z1 - z0) / nz
    t = tint_of(tint)
    for i in range(nx):
        for j in range(nz):
            a0, b0 = x0 + i * dx, z0 + j * dz
            a1, b1 = a0 + dx, b0 + dz
            if any(h[0] - 0.01 < (a0 + a1) / 2 < h[1] + 0.01 and h[2] - 0.01 < (b0 + b1) / 2 < h[3] + 0.01 for h in holes):
                continue
            geo.start()
            k = geo.rng.uniform(1 - vary, 1 + vary * 0.6)
            p = lambda a, b: (a, -b, 0)
            s = seam * 2
            f.face((p(a0, b1 - s), p(a1 - s, b1 - s), p(a1 - s, b0), p(a0, b0)), mat, shade(k, t))
            f.face((p(a1 - s, b1), p(a1, b1), p(a1, b0), p(a1 - s, b0)), mat, shade(seam_tint, t))
            f.face((p(a0, b1), p(a1 - s, b1), p(a1 - s, b1 - s), p(a0, b1 - s)), mat, shade(seam_tint, t))


# ------------------------------------------------------------------ baked shade

def bake_shade(objects, dist, rays=16, floor=0.30, power=1.0):
    """Ambient occlusion into the vertex colours."""
    verts, polys = [], []
    for o in objects:
        base, me, m = len(verts), o.data, o.matrix_world
        verts += [m @ v.co for v in me.vertices]
        polys += [[base + i for i in p.vertices] for p in me.polygons]
    tree = BVHTree.FromPolygons(verts, polys)
    rng = random.Random(4)
    dirs = []
    for i in range(rays):   # cosine weighted around +Z
        u, a = (i + 0.5) / rays, TAU * i * 0.618034
        dirs.append((math.sqrt(u) * math.cos(a), math.sqrt(u) * math.sin(a), math.sqrt(1 - u)))
    for o in objects:
        me, m = o.data, o.matrix_world
        skip = {i for i, s in enumerate(me.materials) if s and not any(n.type == 'VERTEX_COLOR' for n in s.node_tree.nodes)}
        col = np.empty(len(me.loops) * 4, np.float32)
        layer = me.color_attributes["Color"].data
        layer.foreach_get("color", col)
        col = col.reshape(-1, 4)
        cache = {}
        normals = me.corner_normals
        for p in me.polygons:
            if p.material_index in skip:
                continue
            mid = m @ p.center
            for li in p.loop_indices:
                vi = me.loops[li].vertex_index
                n = normals[li].vector
                key = (vi, round(n.x, 1), round(n.y, 1), round(n.z, 1))
                a = cache.get(key)
                if a is None:
                    w = m @ me.vertices[vi].co
                    d = mid - w
                    ln = d.length
                    w = w + p.normal * (0.004 * dist) + d * min(0.25, 0.02 * dist / max(ln, 1e-6))
                    t1 = n.orthogonal().normalized()
                    t2 = n.cross(t1)
                    hit = 0.0
                    for x, y, z in dirs:
                        h = tree.ray_cast(w, t1 * x + t2 * y + n * z, dist)
                        if h[0] is not None:
                            hit += 1.0 - 0.6 * h[3] / dist
                    a = cache[key] = max(floor, 1.0 - (hit / rays) ** power)
                col[li, :3] *= a
        layer.foreach_set("color", col.reshape(-1))
        me.update()


# ------------------------------------------------------------------ painted hull textures

def paint(key, n, seed, lo, hi, base, windows, relief):
    """Tileable plate texture (albedo, normal, orm, emission), painted from nested rectangles."""
    from PIL import Image
    rng = random.Random(seed)
    nrng = np.random.default_rng(seed)
    H = np.zeros((n, n), np.float32)
    A = np.full((n, n), base, np.float32)
    E = np.zeros((n, n, 3), np.float32)
    k = n / 2048.0
    px = lambda v: max(1, int(round(v * k)))
    fx = np.fft.rfftfreq(n)[None, :]
    fy = np.fft.fftfreq(n)[:, None]

    def blur(a, sx, sy):
        g = np.exp(-2 * (math.pi ** 2) * ((fx * sx) ** 2 + (fy * sy) ** 2))
        return np.fft.irfft2(np.fft.rfft2(a) * g, s=a.shape).astype(np.float32)

    def at(x0, x1, y0, y1):
        return np.ix_(np.arange(int(y0), max(int(y0) + 1, int(y1))) % n, np.arange(int(x0), max(int(x0) + 1, int(x1))) % n)

    def rect(x0, x1, y0, y1, h, mul, line=3):
        """A plate with a painted bright upper left and dark lower right edge."""
        if x1 - x0 < 4 or y1 - y0 < 4:
            return
        q = at(x0, x1, y0, y1)
        H[q] += h
        A[q] *= mul
        w = px(line)
        up = 1.0 if h > 0 else -0.8
        A[at(x0, x1, y0, y0 + w)] *= 1 + 0.30 * up
        A[at(x0, x0 + w, y0, y1)] *= 1 + 0.16 * up
        A[at(x0, x1, y1 - w, y1)] *= 1 - 0.30 * up
        A[at(x1 - w, x1, y0, y1)] *= 1 - 0.20 * up

    def lit(x0, x1, y0, y1):
        """A field of crew windows: rows with long gaps, as if whole rooms were dark."""
        w, h = px(20), px(11)
        y = y0 + px(18)
        while y + h < y1 - px(14):
            x, on = x0 + px(18), rng.random() < 0.5
            row = rng.random() < 0.8
            while row and x + w < x1 - px(14):
                if rng.random() < 0.3:
                    on = not on
                if on and rng.random() < 0.75:
                    c = rng.choice(((1.0, 0.86, 0.55), (1.0, 0.92, 0.72), (1.0, 0.78, 0.42), (0.86, 0.92, 1.0)))
                    b = rng.uniform(0.55, 1.0)
                    E[at(x, x + w, y, y + h)] = [b * q for q in c]
                    A[at(x - 2, x + w + 2, y - 2, y + h + 2)] *= 0.55
                elif rng.random() < 0.3:
                    A[at(x, x + w, y, y + h)] *= 0.55
                x += px(rng.choice((30, 30, 44)))
            y += px(rng.choice((34, 34, 52)))

    def fill(x0, x1, y0, y1):
        w, h = x1 - x0, y1 - y0
        g = px(3)
        rect(x0 + g, x1 - g, y0 + g, y1 - g, rng.uniform(0.3, 1.0) * relief, rng.uniform(0.78, 1.18))
        r = rng.random()
        if r < windows and min(w, h) > px(90):
            lit(x0, x1, y0, y1)
        elif r < windows + 0.20:       # nested plate
            m = rng.uniform(0.10, 0.28)
            rect(x0 + w * m, x1 - w * m * rng.uniform(0.4, 1), y0 + h * m, y1 - h * m * rng.uniform(0.4, 1), rng.choice((0.7, -0.9)) * relief, rng.uniform(0.75, 1.1))
        elif r < windows + 0.32:       # louvres
            a, b = x0 + w * 0.15, x1 - w * 0.15
            y = y0 + h * 0.18
            while y < y1 - h * 0.18:
                rect(a, b, y, y + px(9), -0.9 * relief, 0.62, 2)
                y += px(18)
        elif r < windows + 0.52:       # hatches and boxes
            for _ in range(rng.randint(2, 6)):
                a, b = rng.uniform(0.08, 0.7), rng.uniform(0.08, 0.7)
                rect(x0 + w * a, x0 + w * min(0.94, a + rng.uniform(0.06, 0.28)), y0 + h * b, y0 + h * min(0.94, b + rng.uniform(0.06, 0.28)),
                     rng.choice((1.1, 0.6, -1.0)) * relief, rng.uniform(0.7, 1.15), 2)
        elif r < windows + 0.64:       # conduit
            c = x0 + w * rng.uniform(0.25, 0.7)
            rect(c, c + px(10), y0 + g, y1 - g, 1.2 * relief, 0.85, 2)
            rect(c + px(16), c + px(22), y0 + g, y1 - g, 0.8 * relief, 0.75, 2)

    def split(x0, x1, y0, y1):
        w, h = x1 - x0, y1 - y0
        if (w < hi * k and h < hi * k and rng.random() < 0.5) or (w < 2 * lo * k and h < 2 * lo * k):
            fill(x0, x1, y0, y1)
            return
        t = rng.choice((0.33, 0.5, 0.5, 0.62))
        if (w > h * rng.uniform(0.7, 1.5) and w >= 2 * lo * k) or h < 2 * lo * k:
            split(x0, x0 + w * t, y0, y1)
            split(x0 + w * t, x1, y0, y1)
        else:
            split(x0, x1, y0, y0 + h * t)
            split(x0, x1, y0 + h * t, y1)
    A *= 0.50                     # the joints stay dark
    H -= 0.9 * relief
    A_joint = A.copy()
    A[:] = base
    split(0, n, 0, n)
    joint = H < -0.5 * relief
    A[joint & (H <= -0.88 * relief)] = A_joint[joint & (H <= -0.88 * relief)]
    noise = lambda sx, sy: (lambda a: a / a.std())(blur(nrng.standard_normal((n, n)).astype(np.float32), sx * k, sy * k))
    # brush work: broad cloudy strokes, rain-like streaks along the meridians, chipped edges
    A *= 1 + 0.050 * noise(70, 110) + 0.045 * noise(5, 130) + 0.030 * noise(14, 30) + 0.018 * noise(2, 9)
    shadow = blur(H, 9 * k, 9 * k) - H
    A *= np.clip(1 - 0.16 * np.maximum(shadow, 0) + 0.05 * np.maximum(-shadow, 0), 0.5, 1.2)
    edge = np.abs(H - np.roll(H, 1, 0)) + np.abs(H - np.roll(H, 1, 1))
    chips = (blur(edge, 2, 2) > 0.10 * relief) & (noise(6, 6) > 1.3)
    A[chips] *= 1.22
    A = np.clip(A, 0.02, 1)
    rgb = np.stack([A * 0.955, A * 0.985, A * 1.05], -1)
    warm = np.clip(noise(40, 90) * 0.5, 0, 1)[..., None]
    rgb = np.clip(rgb * (1 - warm * np.array([0.0, 0.03, 0.09])), 0, 1)
    hs = blur(H, 1.0, 1.0)
    dx, dy = (np.roll(hs, -1, 1) - np.roll(hs, 1, 1)) * 0.9, (np.roll(hs, -1, 0) - np.roll(hs, 1, 0)) * 0.9
    nz = 1 / np.sqrt(dx ** 2 + dy ** 2 + 1)
    nor = np.stack([-dx * nz, dy * nz, nz], -1) * 0.5 + 0.5
    ao = np.clip(1 - 0.30 * np.maximum(shadow, 0), 0.4, 1)
    rough = np.clip(0.60 + 0.05 * noise(20, 60) + 0.10 * (A < base * 0.6), 0.35, 0.95)
    orm = np.stack([ao, rough, np.full_like(ao, 0.18)], -1)
    for kind, a in (("albedo", rgb), ("normal", nor), ("orm", orm), ("emission", E)):
        im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
        im.save(os.path.join(lib.TEX_SHIPS, "%s_%s.png" % (key, kind)), optimize=True)


def paint_textures():
    paint("death_star_hull", 2048, 11, 100, 520, 0.50, 0.17, 1.6)
    paint("death_star_city", 1024, 23, 60, 200, 0.40, 0.20, 1.5)


# ------------------------------------------------------------------ exterior

R = 600.0
DISH = V((0, 0.40, -0.92)).normalized()
DISH_R = 190.0
HOLE = (-24.0, 24.0, -10.0, 10.5)          # bay mouth in the trench floor
TRENCH = [(593.5, 37.2), (600.6, 37.0), (601.6, 35.6), (601.6, 30.6), (600.6, 30.0), (590.2, 29.8), (590.2, 27.4), (583.0, 27.0), (583.0, 24.4), (576.0, 24.0)]
EXT_UV = {HULL: 1 / 150.0, CITY: 1 / 62.0, METAL: 0.05}


def sph(lat, lon, r):
    """Degrees to a point; lon 0 is the bay side (+Z), lon 90 is +X."""
    a, o = math.radians(lat), math.radians(lon)
    return V((r * math.cos(a) * math.sin(o), r * math.sin(a), r * math.cos(a) * math.cos(o)))


def cyl_pt(r, lon, y):
    o = math.radians(lon)
    return V((r * math.sin(o), y, r * math.cos(o)))


def near_dish(p, margin=0.0):
    return p.normalized().dot(DISH) > math.cos(math.asin(DISH_R / R) + math.radians(1.3 + margin))


def patch(g, lat0, lat1, lon0, lon1, r, mat, tint, step=3.6, skirt=None, off=None):
    """Curved plate of the ball with a chamfered edge down to the radius `skirt`."""
    g.start()
    if off:
        g.off = off
    nu, nv = max(1, math.ceil((lon1 - lon0) * math.cos(math.radians(min(abs(lat0), abs(lat1)))) / step)), max(1, math.ceil(abs(lat1 - lat0) / step))
    s, cm, (ou, ov) = g.uvs[mat], math.cos(math.radians((lat0 + lat1) / 2)), g.off
    flip = g.rng.choice((1, -1))
    pt = lambda i, j, q=0.0: sph(lat0 + (lat1 - lat0) * j / nv, lon0 + (lon1 - lon0) * i / nu, r - q)
    uv = lambda i, j: (flip * math.radians(lon0 + (lon1 - lon0) * i / nu) * cm * R * s + ou, flip * math.radians(lat0 + (lat1 - lat0) * j / nv) * R * s + ov)
    for i in range(nu):
        for j in range(nv):
            c = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
            g.face([pt(*q) for q in c], mat, tint, [uv(*q) for q in c])
    if skirt is None:
        return
    d = r - skirt
    edge = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
    g.start()
    for a, b in zip(edge, edge[1:] + edge[:1]):
        g.face((pt(*a, d), pt(*b, d), pt(*b), pt(*a)), mat, shade(0.62, tint), [(0.1, 0.1), (0.12, 0.1), (0.12, 0.12), (0.1, 0.12)])


def block(g, lat, lon, r, w, l, h, mat, tint, top=0.86, sink=2.0, turn=0.0):
    """Box on the ball: w along the latitude, l along the meridian."""
    p = sph(lat, lon, r)
    up = p.normalized()
    east = V((0, 1, 0)).cross(up).normalized()
    f = frame_of(g, p, east, up.cross(east))
    if turn:
        f = f.sub(rz=turn)
    g.start()
    lo = [(-w / 2, -l / 2, -sink), (w / 2, -l / 2, -sink), (w / 2, l / 2, -sink), (-w / 2, l / 2, -sink)]
    hi = [(x * top, y * top, h) for x, y, _ in lo]
    f.face(hi, mat, shade(1.08, tint))
    for k in range(4):
        j = (k + 1) % 4
        f.face((lo[k], lo[j], hi[j], hi[k]), mat, shade(0.8, tint))


def trench_frame(g, lon, y=0.0, r=576.0):
    o = math.radians(lon)
    return frame_of(g, cyl_pt(r, lon, y), (math.cos(o), 0, -math.sin(o)), (0, 1, 0))


def revolve(g, prof, lons, mat, tints, flip=False, skip=None):
    """Profile [(r, y)] around the axis; uv in metres."""
    for (r0, y0), (r1, y1), t in zip(prof, prof[1:], tints):
        g.start()
        s, (ou, ov) = g.uvs[mat], g.off
        ln = math.hypot(r1 - r0, y1 - y0)
        for a, b in zip(lons, lons[1:]):
            if skip and skip(a, b, y0, y1):
                continue
            q = [cyl_pt(r0, a, y0), cyl_pt(r0, b, y0), cyl_pt(r1, b, y1), cyl_pt(r1, a, y1)]
            ua, ub = math.radians(a) * R * s + ou, math.radians(b) * R * s + ou
            uv = [(ua, ov), (ub, ov), (ub, ov + ln * s), (ua, ov + ln * s)]
            k = g.rng.uniform(0.88, 1.10)
            g.face(q[::-1] if flip else q, mat, shade(k * t), uv[::-1] if flip else uv)


def build_exterior():
    lib.clear_scene()
    mats = exterior_mats()
    rng = random.Random(77)
    ball, blocks, trench, dish = Geo(1, EXT_UV), Geo(2, EXT_UV), Geo(3, EXT_UV), Geo(4, EXT_UV)
    lat0 = math.degrees(math.asin(37.0 / R))

    # ---- the ball: a dark city floor, on it plates with joints between them
    for s in (1, -1):
        edges = [lat0 - 0.4, 12, 24, 36, 48, 60, 72, 82, 90]
        for a, b in zip(edges, edges[1:]):
            for i in range(18):
                lo = a - (0.5 if a > 5 else 0.0)          # bands overlap: their edges have different corners
                la, lb = (lo, b) if s > 0 else (-b, -lo)
                patch(ball, la, lb, i * 20, i * 20 + 20, 594.6, CITY, shade(rng.uniform(0.42, 0.58)), step=6.5)
        ring_of = {1: [lat0, 7.6, 13.2, 20.5, 28.0, 36.0, 44.5, 53.5, 63.0, 71.0, 73.2, 81.0, 88.6], -1: [lat0, 8.6, 15.5, 22.0, 30.5, 39.0, 47.0, 56.5, 66.0, 74.0, 76.2, 84.0, 88.6]}[s]
        side = [(24.0, 1.7), (71.0, 1.1), (118.0, 1.7), (152.0, 0.9), (205.0, 1.3), (248.0, 1.8), (292.0, 1.1), (335.0, 1.5)]   # side trenches: longitude, width
        for bi, (a, b) in enumerate(zip(ring_of, ring_of[1:])):
            if bi == 9:
                continue     # the polar trench
            cm = math.cos(math.radians((a + b) / 2))
            g_lat = 0.14
            cuts = [0.0]
            walls = [(lo, w) for lo, w in side if bi < 7]
            while cuts[-1] < 360:
                cuts.append(cuts[-1] + rng.choice((5.0, 6.5, 8.0, 10.0, 13.0)) / max(cm, 0.16))
            cuts[-1] = 360.0
            if cuts[-1] - cuts[-2] < 3.0 / max(cm, 0.16):
                cuts.pop(-2)
            parts = list(zip(cuts, cuts[1:]))
            for lo, w in walls:       # the trenches cut through the plates
                h = w / 2 / cm
                new = []
                for p, q in parts:
                    if q <= lo - h or p >= lo + h:
                        new.append((p, q))
                    else:
                        new += [(u, v) for u, v in ((p, lo - h), (lo + h, q)) if v - u > 1.0 / cm]
                parts = new
            band = rng.uniform(0.86, 1.08)
            for p, q in parts:
                leaves = [(a, b, p, q)]
                r = rng.random()
                if r < 0.38:
                    m = a + (b - a) * rng.choice((0.3, 0.5, 0.65))
                    leaves = [(a, m, p, q), (m, b, p, q)]
                elif r < 0.55 and (q - p) * cm > 6:
                    m = p + (q - p) * rng.choice((0.35, 0.5, 0.6))
                    leaves = [(a, b, p, m), (a, b, m, q)]
                sector = rng.uniform(0.64, 1.10)
                for l0, l1, o0, o1 in leaves:
                    gl = 0.15 / cm
                    hgt = rng.choice((597.6, 598.4, 599.2, 600.0, 601.0))
                    t = band * sector * rng.choice((0.62, 0.78, 0.9, 1.0, 1.0, 1.12)) * rng.uniform(0.94, 1.06)
                    tint = shade(t, rng.choice(((1, 1, 1), (0.97, 0.99, 1.0), (1.0, 0.98, 0.95))))
                    la, lb = (l0 + g_lat, l1 - g_lat) if s > 0 else (-l1 + g_lat, -l0 - g_lat)
                    patch(ball, la, lb, o0 + gl, o1 - gl, hgt, HULL, tint, skirt=591.5)
                    # second layer: plates standing on the plates
                    wm, hm = (o1 - o0 - 2 * gl) * cm * math.radians(1) * R, (lb - la) * math.radians(1) * R
                    if (la + lb) / 2 > 84 or (la + lb) / 2 < -84:
                        continue
                    for _ in range(rng.choice((0, 1, 1, 2, 3, 3))):
                        pw, ph = min(wm * 0.45, rng.uniform(8, 30)), min(hm * 0.6, rng.uniform(10, 46))
                        mx, my = (wm - pw) / 2 - 2.0, (hm - ph) / 2 - 2.0
                        if mx < 0 or my < 0:
                            continue
                        x, y = rng.uniform(-mx, mx), rng.uniform(-my, my)
                        la_, lo_ = (la + lb) / 2 + math.degrees(y / R), (o0 + o1) / 2 + math.degrees(x / R / cm)
                        if not near_dish(sph(la_, lo_, R), 2.6):
                            block(blocks, la_, lo_, hgt, pw, ph, rng.uniform(0.7, 1.9), HULL, shade(t * rng.uniform(0.72, 1.22)), top=0.95, sink=1.2)
        # the pole itself
        cap = Frame(ball).sub(rx=0 if s > 0 else 180)
        cap.lathe([(15.5, 593), (14.5, 602), (9.0, 602.5), (8.5, 600.5), (4.5, 600.5), (4.0, 604), (0.01, 604.5)], HULL, n=18, tint=[0.6, 1.0, 0.6, 0.4, 0.8, 1.0])

        # ---- cities: along the equator, the side trenches, and some lonely ones
        spots = []
        for _ in range(36):
            spots.append((rng.uniform(4.6, 10.5), rng.uniform(0, 360), 1.0))
        for lo, w in side:
            for k in range(8):
                spots.append((rng.uniform(4.6, 55), lo + rng.choice((-1, 1)) * rng.uniform(1.0, 2.4) / math.cos(math.radians(30)), 0.7))
        for _ in range(18):
            spots.append((rng.uniform(11, 72), rng.uniform(0, 360), 0.9))
        for la, lo, size in spots:
            for _ in range(rng.randint(3, 7)):
                cm = math.cos(math.radians(la))
                a, o = la + rng.gauss(0, 1.0) * size, lo + rng.gauss(0, 1.3) * size / cm
                if a < lat0 + 0.9 or near_dish(sph(s * a, o, R), 1.6):
                    continue
                w, l, h = rng.uniform(3, 15), rng.uniform(3, 18), rng.uniform(1.5, 7.5) * (1.0 if a < 20 else 0.7)
                t = rng.uniform(0.6, 1.25)
                m = rng.choice((HULL, CITY, CITY))
                block(blocks, s * a, o, 598.6, w, l, h, m, shade(t))
                if rng.random() < 0.35:
                    block(blocks, s * a, o, 598.6 + h, w * 0.5, l * 0.45, rng.uniform(1, 4), m, shade(t * 1.1), sink=0.5)
        for lo, w in side:        # machinery in the side trenches
            for k in range(30):
                a = rng.uniform(lat0 + 0.5, 62)
                if not near_dish(sph(s * a, lo, R), 0.8):
                    cm = math.cos(math.radians(a))
                    block(blocks, s * a, lo + rng.uniform(-0.3, 0.3) * w / cm, 594.6, rng.uniform(2, 6), rng.uniform(4, 16), rng.uniform(1.0, 4.0), CITY, shade(rng.uniform(0.5, 0.95)), sink=0.5)
        for k in range(40):       # and in the polar one
            a = (ring_of[9] + ring_of[10]) / 2
            block(blocks, s * a, k * 9 + rng.uniform(-3, 3), 594.6, rng.uniform(5, 14), rng.uniform(3, 9), rng.uniform(1.0, 4.0), CITY, shade(rng.uniform(0.5, 0.95)), sink=0.5)
        for k in range(18):       # navigation lamps, far apart
            a, o = rng.choice((36.0, 63.0, 72.0)), k * 20 + 7
            if not near_dish(sph(s * a, o, R), 1.5):
                block(blocks, s * a, o, 599.5, 2.4, 2.4, 3.2, BEACON, (1, 1, 1))
    rim_r = math.sqrt(R * R - DISH_R * DISH_R)
    ball.clip(DISH, R * math.cos(math.asin(DISH_R / R) + math.radians(0.7)))

    # ---- equatorial trench
    hole_lon = math.degrees(math.asin(HOLE[1] / 576.0))
    lons = sorted({*[k * 2.5 for k in range(145)], hole_lon, 360 - hole_lon} - {2.5, 357.5})
    revolve(trench, TRENCH[:5], lons, HULL, (0.5, 1.0, 1.25, 1.1), flip=True)
    revolve(trench, TRENCH[4:], lons, CITY, (0.55, 0.9, 0.55, 0.9, 0.6), flip=True)
    low = [(r, -y) for r, y in TRENCH]
    revolve(trench, low[:5], lons, HULL, (0.5, 1.0, 1.25, 1.1))
    revolve(trench, low[4:], lons, CITY, (0.55, 0.9, 0.55, 0.9, 0.6))
    in_hole = lambda a, b, y0, y1: y0 >= HOLE[2] - 0.01 and y1 <= HOLE[3] + 0.01 and (b <= hole_lon + 1e-3 or a >= 360 - hole_lon - 1e-3)
    revolve(trench, [(576.0, y) for y in (-24.0, HOLE[2], HOLE[3], 24.0)], lons, CITY, (0.72, 0.66, 0.72), skip=in_hole)
    free = lambda lon, m: abs((lon + 180) % 360 - 180) > m      # nothing tall in front of the bay
    for k in range(96):                         # wall buttresses on the terraces
        lon = k * 3.75 + 1.1
        if not free(lon, 4.2):
            continue
        for s in (1, -1):
            f = trench_frame(trench, lon, 0, 576)
            y0, y1 = sorted((s * 24.2, s * 27.2))
            f.panel(-1.6, 1.6, y0, y1, 4.1, CITY, 0.35, rng.uniform(0.7, 1.1), z=6.9)
            if k % 2:
                y0, y1 = sorted((s * 27.2, s * 29.9))
                f.panel(-5.0, 5.0, y0, y1, 4.5, HULL, 0.6, rng.uniform(0.6, 1.0), z=14.0)
    for y, r in ((14.5, 0.9), (16.8, 0.5), (-14.0, 0.9), (-16.6, 0.6), (-18.2, 0.4)):      # pipes along the floor, they stop before the bay
        for a in range(6, 354, 6):
            if rng.random() < 0.85:
                trench_frame(trench, 0).cyl(cyl_pt(577.0 + r, a, y) - V((0, 0, 576)), cyl_pt(577.0 + r, a + 6, y) - V((0, 0, 576)), r, METAL, n=6, tint=shade(rng.uniform(0.7, 1.2), IRON), caps=False)
    for k in range(300):                        # machine blocks
        lon = rng.uniform(0, 360)
        y = rng.choice((rng.gauss(0, 7.0), rng.uniform(-22, 22)))
        if abs(y) > 22 or not free(lon, 7.5):
            continue
        f = trench_frame(trench, lon, y)
        w, h, d = rng.uniform(2, 15), rng.uniform(1.5, 7), rng.uniform(0.6, 5.0)
        t = rng.uniform(0.55, 1.15)
        m = rng.choice((CITY, CITY, HULL))
        trench.start()
        f.panel(-w / 2, w / 2, -h / 2, h / 2, d, m, min(0.5, d * 0.3), t, z=-0.1)
        if w > 7 and rng.random() < 0.5:
            f.panel(-w / 4, w / 5, -h / 4, h / 4, rng.uniform(0.8, 2.5), m, 0.3, t * 1.15, z=d - 0.15)
    for k in range(22):                         # docking slots: framed, dark inside, a bar of light at the top
        lon = 9.5 + k * 16.0 + rng.uniform(-2, 2)
        if not free(lon, 9) or lon > 351:
            continue
        f = trench_frame(trench, lon, rng.choice((-6.0, 4.0, 8.0)))
        w, h = rng.choice((9, 13, 17)), rng.choice((4, 5.5))
        f.rim(-w, w, -h, h, 1.6, 3.4, HULL, 0.95, z=-0.2, deep=0.4, ch=0.4)
        f.panel(-w, w, -h, h, 0.35, CITY, 0.1, 0.16, z=0.0)
        f.panel(-w + 1, w - 1, h - 1.1, h - 0.4, 0.3, LAMP, 0.05, z=0.5)
        for x in (-w * 0.5, 0, w * 0.5):
            f.panel(x - 0.5, x + 0.5, -h, h - 1.4, 1.4, CITY, 0.3, 0.5, z=0.3)
        for x in (-w - 0.8, w + 0.8):
            f.panel(x - 0.4, x + 0.4, h + 0.3, h + 1.1, 0.6, BEACON, 0.1, z=3.1)
    for k in range(192):                        # rows of work lamps under the terraces
        lon = k * 1.875 + 0.9
        for s in (1, -1):
            if rng.random() < 0.55:
                f = trench_frame(trench, lon, s * 28.3, 590.2)
                f.panel(-rng.uniform(1, 2.6), rng.uniform(1, 2.6), -0.3, 0.3, 0.4, LAMP, 0.05)
            if rng.random() < 0.4 and free(lon, 4):
                f = trench_frame(trench, lon, s * 22.3, 576.2)
                f.panel(-1.2, 1.2, -0.25, 0.25, 0.35, LAMP, 0.05)
    build_mouth(trench)
    build_dish(dish, rim_r, rng)

    obs = [ball.build("Hull", mats), blocks.build("DetailCity", mats), trench.build("Trench", mats), dish.build("Dish", mats, angle=28)]
    bpy.context.view_layer.update()
    bake_shade(obs, 9.0, rays=14, floor=0.28)
    build_hull_collision(rim_r, hole_lon)
    return obs


def build_mouth(g):
    """The lit frame of bay 327: heavy jambs, a brow with a light bar, guide lamps on the trench floor."""
    f = Frame(g).sub((0, 0, 575.0))
    x0, x1, y0, y1 = HOLE
    f.rim(x0 + 0.01, x1 - 0.01, y0 + 0.01, y1 - 0.01, 1.3, 4.2, HULL, 1.2, z=-1.0, deep=-1.5, ch=0.35)
    f.rim(x0 - 1.3, x1 + 1.3, y0 - 1.3, y1 + 1.3, 2.6, 2.8, CITY, 1.0, z=-1.0, deep=0.4, ch=0.4)
    for a, b, c, d in ((x0 + 1.5, x1 - 1.5, y1 + 0.30, y1 + 0.95), (x0 + 1.5, x1 - 1.5, y0 - 0.95, y0 - 0.30), (x0 - 0.95, x0 - 0.30, y0 + 1, y1 - 1), (x1 + 0.30, x1 + 0.95, y0 + 1, y1 - 1)):
        f.panel(a, b, c, d, 0.30, LAMP, 0.08, z=3.15)
    for sx in (-1, 1):
        for sy, y in ((1, y1 + 2.6), (-1, y0 - 2.6)):       # clamps over the corners
            f.box(*sorted((sx * 21.5, sx * 28.2)), y - 1.9, y + 1.9, -1, 4.6, HULL, 0.5, 0.8, skip="b")
            f.panel(sx * 25 - 0.6, sx * 25 + 0.6, y - 0.6, y + 0.6, 0.5, BEACON, 0.1, z=4.5)
        for x in range(0, 20, 6):
            f.box(sx * x - 1.1, sx * x + 1.1, y1 + 1.1, y1 + 3.4, -1, 3.9, HULL, 0.3, 0.7, skip="b")
            f.box(sx * x - 1.1, sx * x + 1.1, y0 - 3.4, y0 - 1.1, -1, 3.9, HULL, 0.3, 0.7, skip="b")
        for k in range(6):                                   # lamps that lead to the mouth
            lon = sx * (3.6 + k * 0.85)
            for y in (y0 + 0.5, y1 - 0.5):
                q = trench_frame(g, lon, y)
                q.panel(-2.2, 2.2, -0.8, 0.8, 0.5, CITY, 0.15, 0.6, z=-0.05)
                q.panel(-1.5, 1.5, -0.35, 0.35, 0.3, LAMP, 0.05, z=0.44)
        for k in range(4):                                   # flat plates around the mouth, low enough to fly over
            q = trench_frame(g, sx * (4.0 + k * 1.1), 0)
            q.panel(-4.6, 4.6, -7.5, 8.0, 0.8, HULL, 0.3, 0.55 + 0.12 * (k % 2), z=-0.1)
    f.text("327", 0, y1 + 6.4, 5.0, LAMP, z=1.3)
    f.panel(-8.5, 8.5, y1 + 3.9, y1 + 9.0, 1.2, CITY, 0.3, 0.30, z=0.0)


def build_dish(g, rim_r, rng):
    """Superlaser dish, in its own frame: the local y axis looks out of the bowl, y=0 is the plane of the rim."""
    east = V((1, 0, 0))
    f = frame_of(g, DISH * rim_r, east, DISH)
    deep = 74.0
    bowl = lambda r: -deep * (1.0 - (r / DISH_R) ** 2) - 2.0
    # collar on the ball
    f.lathe([(209, -30), (207, 1.5), (202, 7.5), (196, 9.0), (191, 7.0), (190, 2.0), (190, -3)], HULL, n=96, tint=[0.6, 0.85, 1.15, 1.25, 0.9, 0.55])
    rings = [(190, 172), (170.5, 138), (136, 99), (97, 62), (60, 38)]
    for r1, r0 in rings:            # fields of plates between dark grooves
        n = {190: 48, 170.5: 48, 136: 48, 97: 24, 60: 24}[r1]
        k = 0
        while k < n:
            w = rng.choice((1, 1, 2, 2, 3))
            w = min(w, n - k)
            t = rng.choice((0.55, 0.68, 0.8, 0.9, 1.0, 1.1))
            g.start()
            off, s = g.off, g.uvs[HULL]
            lift = rng.choice((0.0, 0.5, 1.0))
            steps = 2 if r1 - r0 > 25 else 1
            pad = 0.5 / r1
            for q in range(w):
                for j in range(steps):
                    ra, rb = r0 + (r1 - r0) * j / steps, r0 + (r1 - r0) * (j + 1) / steps
                    a, b = TAU * (k + q) / n + (pad if q == 0 else 0), TAU * (k + q + 1) / n - (pad if q == w - 1 else 0)
                    pt = lambda r, o: (r * math.sin(o), bowl(r) + lift, r * math.cos(o))
                    uv = lambda r, o: (r1 * o * s + off[0], r * s + off[1])
                    f.face((pt(rb, a), pt(rb, b), pt(ra, b), pt(ra, a)), HULL, shade(t), [uv(rb, a), uv(rb, b), uv(ra, b), uv(ra, a)])
            k += w
    under = [(190, -2.5), (172, bowl(172) - 2.5), (138, bowl(138) - 2.5), (99, bowl(99) - 2.5), (62, bowl(62) - 2.5), (36, bowl(36) - 2.5)]
    f.lathe(under, CITY, n=48, tint=0.30)
    for r, w in ((171.2, 0.7), (137, 0.9), (98, 0.9), (61, 0.9)):     # bright rings on the grooves
        y = bowl(r)
        f.lathe([(r + w, y - 1.0), (r + w, y + 2.2), (r - w, y + 2.2), (r - w, y - 2.0)], METAL, n=72, tint=(0.20, 0.21, 0.23))
    for k in range(24):             # ribs
        a = 360 * k / 24
        q = f.sub(ry=a)
        big = k % 3 == 0
        for r0, r1 in ((62, 97), (99, 136), (138, 170)) if big else ((99, 136),):
            y0, y1 = bowl(r0), bowl(r1)
            h = math.hypot(r1 - r0, y1 - y0)
            e = q.sub((0, (y0 + y1) / 2, (r0 + r1) / 2), rx=-math.degrees(math.atan2(y1 - y0, r1 - r0)))
            e.box(-1.5 if big else -0.8, 1.5 if big else 0.8, -3, 2.6 if big else 1.6, -h / 2, h / 2, HULL, 0.5, 0.95 if big else 0.7, skip="d")
    for k in range(70):             # hatches and boxes on the plates
        r, a = rng.choice((115, 150, 155, 80, 180)) + rng.uniform(-9, 9), rng.uniform(0, 360)
        q = f.sub(ry=a).sub((0, bowl(r), r), rx=-math.degrees(math.atan(2 * deep * r / DISH_R ** 2)))
        w, l = rng.uniform(2, 7), rng.uniform(3, 11)
        q.box(-w / 2, w / 2, -1, rng.uniform(1.2, 2.6), -l / 2, l / 2, rng.choice((CITY, HULL)), 0.3, rng.uniform(0.5, 1.0), skip="d")
    # central emitter: a stepped collar, a dark throat and the lens
    y = bowl(38)
    f.lathe([(39, y - 4), (38.5, y + 5), (34, y + 8.5), (29, y + 8.5), (27.5, y + 4), (24, y + 3.5), (23, y + 9), (18.5, y + 10.5), (16.5, y + 9), (15.5, y - 6)], HULL, n=48,
            tint=[0.7, 1.15, 1.2, 0.6, 0.35, 1.0, 1.25, 0.9, 0.35])
    f.lathe([(15.6, y - 5.5), (11.5, y - 3.0), (11.0, y - 4.5)], METAL, n=32, tint=IRON)
    f.lathe([(11.2, y - 4.2), (8.0, y - 2.4), (4.0, y - 1.5), (0.01, y - 1.2)], GREEN, n=32)
    f.torus((0, y + 6.3, 0), 25.8, 0.5, GREEN, n=40, k=5)
    for k in range(16):
        q = f.sub(ry=360 * k / 16)
        q.box(-1.1, 1.1, y + 3, y + 9.6, 23, 33.5, CITY, 0.3, 0.8, skip="d")
    # eight tributary emitters below the rim
    for k in range(8):
        q = f.sub(ry=45 * k + 22.5).sub((0, 1.0, 182.0), rx=-52)
        q.lathe([(11, -6), (10.5, 5.5), (8.6, 7.5), (6.2, 7.5), (5.6, 3.0)], HULL, n=20, tint=[0.75, 1.1, 1.25, 0.4])
        q.lathe([(5.9, 3.4), (3.4, 4.6), (0.01, 5.0)], GREEN, n=16)
        for s in (-1, 1):
            q.box(s * 11 - 2.5, s * 11 + 2.5, -6, 3.6, -7, 7, CITY, 0.5, 0.8, skip="d")
            q.box(s * 15 - 1.2, s * 15 + 1.2, -6, 1.6, -4, 4, HULL, 0.3, 0.9, skip="d")


def build_hull_collision(rim_r, hole_lon):
    """Simple closed surface for the physics: ball, trench with the bay hole, dish."""
    g = Geo(5, EXT_UV)
    lons = sorted({*[k * 7.2 for k in range(51)], hole_lon, 360 - hole_lon})
    lats = [0, 10, 19, 28, 37, 46, 56, 67, 78, 90]
    first = math.degrees(math.asin(30 / 600.5))
    for s in (1, -1):
        ls = [first] + lats[1:]
        for a, b in zip(ls, ls[1:]):
            for p, q in zip(lons, lons[1:]):
                pts = [sph(s * a, p, 600.5), sph(s * a, q, 600.5), sph(s * b, q, 600.5), sph(s * b, p, 600.5)]
                g.start()
                g.face(pts if s > 0 else pts[::-1], HULL)
    g.clip(DISH, R * math.cos(math.asin(DISH_R / R) + math.radians(1.0)))
    prof = [(599.75, 30.0), (590.2, 30.0), (583.0, 27.2), (576.0, 24.0)]
    for p, q in zip(lons, lons[1:]):
        g.start()
        for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
            up = [cyl_pt(r0, p, y0), cyl_pt(r0, q, y0), cyl_pt(r1, q, y1), cyl_pt(r1, p, y1)]
            g.face(up[::-1], HULL)
            g.face([V((v.x, -v.y, v.z)) for v in up], HULL)
        ys = (-24.0, HOLE[2], HOLE[3], 24.0)
        for y0, y1 in zip(ys, ys[1:]):
            if y0 == HOLE[2] and (q <= hole_lon + 1e-3 or p >= 360 - hole_lon - 1e-3):
                continue
            g.face((cyl_pt(576, p, y0), cyl_pt(576, q, y0), cyl_pt(576, q, y1), cyl_pt(576, p, y1)), HULL)
    f = frame_of(g, DISH * rim_r, (1, 0, 0), DISH)
    f.lathe([(209, -30), (207, 1.5), (196, 9), (190, 2), (165, -20), (115, -49), (60, -68), (38, -66), (30, -60), (0.01, -62)], HULL, n=32)
    ob = g.build("HullCollision", exterior_mats())
    ob.data.materials.clear()
    while ob.data.color_attributes:
        ob.data.color_attributes.remove(ob.data.color_attributes[0])
    return ob


# ------------------------------------------------------------------ interior kit

LIGHTS = []


def light(name, x, y, z):
    LIGHTS.append((name, (x, y, z)))


def light_slots(w, d, x, y0, y1, n=5, gap=0.34, mat=WHITE, bar=0.15):
    """Group of upright light slots between dark fins, the trade mark of an Imperial wall."""
    half = n * gap / 2
    w.rim(x - half, x + half, y0, y1, 0.09, 0.07, STEEL, IRON, ch=0.02)
    w.panel(x - half, x + half, y0, y1, 0.015, STEEL, 0.005, BLACK)
    for i in range(n):
        c = x - half + gap * (i + 0.5)
        w.panel(c - bar / 2, c + bar / 2, y0 + 0.12, y1 - 0.12, 0.02, mat, 0.008, z=0.015)
    for i in range(n + 1):
        c = x - half + gap * i
        d.box(c - 0.03, c + 0.03, y0, y1, 0.0, 0.10, STEEL, 0.0, 0.10, skip="bdu")


def greeble_bay(w, d, x0, x1, y0, y1, rng, lamp=AMBER):
    """Framed machine panel: modules, louvres, conduits, one little lamp."""
    w.rim(x0, x1, y0, y1, 0.07, 0.09, STEEL, CHROME, ch=0.02)
    w.panel(x0, x1, y0, y1, 0.012, DARK, 0.004, 0.42)
    x = x0 + 0.06
    while x < x1 - 0.18:
        ww = min(rng.uniform(0.30, 0.80), x1 - 0.06 - x)
        y = y0 + 0.06
        while y < y1 - 0.14:
            hh = min(rng.uniform(0.24, 0.75), y1 - 0.06 - y)
            kind = rng.random()
            if kind < 0.45:
                w.panel(x + 0.02, x + ww - 0.02, y + 0.02, y + hh - 0.02, rng.uniform(0.03, 0.09), rng.choice((PALE, DARK, PANEL)), 0.02, rng.uniform(0.5, 1.0))
            elif kind < 0.65 and hh > 0.2:
                n = int(hh / 0.12)
                for i in range(n):
                    d.box(x + 0.03, x + ww - 0.03, y + 0.03 + i * 0.12, y + 0.09 + i * 0.12, 0.0, 0.06, STEEL, 0.0, 0.14, skip="blr")
            elif kind < 0.8:
                w.panel(x + 0.02, x + ww - 0.02, y + 0.02, y + hh - 0.02, 0.04, STEEL, 0.02, rng.choice((IRON, CHROME, (0.10, 0.11, 0.13))))
                d.cyl((x + ww / 2, y + hh / 2, 0.03), (x + ww / 2, y + hh / 2, 0.08), min(ww, hh) * 0.28, STEEL, n=8, tint=CHROME)
            elif kind < 0.9 and ww > 0.25 and hh > 0.2:
                w.panel(x + 0.02, x + ww - 0.02, y + 0.02, y + hh - 0.02, 0.05, CONSOLE, 0.02, 1.0, uv=rng.choice((KEYS, GAUGES, SLOTS)))
            else:
                d.panel(x + 0.04, x + 0.16, y + 0.04, y + 0.10, 0.03, rng.choice((lamp, RED, lamp)), 0.005, z=0.012)
            y += hh
        x += ww


def rich_wall(w, d, x0, x1, top, holes, rng, pitch=3.4, rows=(0.5, 3.1, 3.5, 5.3, 5.8), slot_mat=WHITE, tint=0.95, base_mat=DARK, pil=0.35):
    """Finished room wall: plinth, slotted and plated lower panels, machine belt, upper plates, pilasters.
    rows = plinth top, lower top, belt bottom, belt top, upper bottom. holes as in Frame.sheet."""
    w.sheet(x0, x1, 0, top, base_mat, 0.55, holes, 1.9)
    p0, l1, b0, b1, u0 = rows
    cols, x = [], x0                  # columns of panels, fitted between the openings
    for h in sorted(holes):
        edge = 0.75 if h[3] > 2 else 0.45
        cols += [(x, h[0] - edge, 0.0), (h[0] - edge, h[1] + edge, h[3] + edge)]
        x = h[1] + edge
    cols.append((x, x1, 0.0))
    parts = []
    for a, b, low in cols:
        n = max(1, round((b - a) / pitch))
        parts += [(a + (b - a) * i / n, a + (b - a) * (i + 1) / n, low) for i in range(n) if b - a > 0.3]
    for i, (a, b, low) in enumerate(parts):
        m, half = (a + b) / 2, (b - a) / 2 - pil / 2 - 0.05
        if low <= 0:
            w.box(a, b, 0, p0, 0, 0.22, DARK, 0.05, 0.50, skip="bdlr")
            d.panel(a + 0.45, b - 0.45, p0 * 0.34, p0 * 0.34 + 0.06, 0.02, slot_mat, 0.005, z=0.22)
            kind = (i + int(x0)) % 3
            if kind == 0 or b - a < 2.2:
                light_slots(w, d, m, p0 + 0.35, l1 - 0.25, max(2, int((half * 2 - 0.5) / 0.42)), 0.42, slot_mat)
                w.panel(m - half, m + half, l1 - 0.10, l1 + 0.06, 0.06, PANEL, tint=tint)
                w.panel(m - half, m + half, p0 + 0.04, p0 + 0.20, 0.06, PANEL, tint=tint * 0.8)
            elif kind == 1:
                c = m + rng.choice((-0.2, 0.2, 0.0))
                w.panel(m - half, c - 0.03, p0 + 0.08, l1, 0.07, PANEL, tint=tint)
                w.panel(c + 0.03, m + half, p0 + 0.08, p0 + (l1 - p0) * 0.58, 0.07, PALE, tint=tint * 0.62)
                greeble_bay(w, d, c + 0.12, m + half - 0.08, p0 + (l1 - p0) * 0.58 + 0.10, l1 - 0.08, rng)
            else:
                q = p0 + (l1 - p0) * 0.36
                w.panel(m - half, m + half, p0 + 0.08, q, 0.10, PALE, tint=tint * 0.5)
                w.panel(m - half, m + half, q + 0.06, l1, 0.06, PANEL, tint=tint)
                w.panel(m - half + 0.25, m + half - 0.25, q + 0.28, l1 - 0.22, 0.05, PALE, tint=tint * 0.78, z=0.06)
                for s in (-1, 1):
                    d.cyl((m + s * (half - 0.14), q + 0.18, 0.06), (m + s * (half - 0.14), q + 0.18, 0.10), 0.05, STEEL, n=8, tint=CHROME)
        elif l1 - low > 0.6:              # over a small opening
            w.panel(m - half, m + half, low, l1, 0.07, PANEL, tint=tint)
        if low < b0 + 0.01:
            if i % 2 == 0:
                greeble_bay(w, d, m - half + 0.08, m + half - 0.08, b0 + 0.05, b1 - 0.05, rng)
            else:
                w.panel(m - half, m + half, b0, b0 + (b1 - b0) * 0.42, 0.09, PALE, tint=tint * 0.55)
                w.lamp(m - half + 0.25, m + half - 0.25, b0 + (b1 - b0) * 0.62, b0 + (b1 - b0) * 0.78, slot_mat)
        u, h = max(u0, low), top - 0.25 - max(u0, low)
        if h > 2.4:
            w.panel(m - half, m + half, u, u + h * 0.62, 0.08, PANEL, tint=tint * 0.9)
            w.panel(m - half + 0.3, m + half - 0.3, u + 0.3, u + h * 0.62 - 0.3, 0.05, PALE, tint=tint * 0.6, z=0.08)
            w.panel(m - half, m + half, u + h * 0.62 + 0.08, u + h, 0.16, PANEL, tint=tint * 0.72)
        elif h > 0.5:
            w.panel(m - half, m + half, u, u + h, 0.08, PANEL, tint=tint * 0.8)
    ends = [(a, low) for a, b, low in parts] + [(x1, parts[-1][2])]
    for k, (c, low) in enumerate(ends):   # pilasters; over an opening they start above its frame
        low = max(low, parts[k - 1][2]) if k else low
        if any(h[3] < 2 and abs(h[3] + 0.45 - low) < 0.01 for h in holes):
            low = 0.0
        q0, q1 = max(x0, c - pil / 2), min(x1, c + pil / 2)
        w.box(q0, q1, low, top, 0, 0.30, PANEL, 0.05, tint * 0.62, skip="bu" if low else "bdu")
        if not low and q1 - q0 > pil * 0.9:
            d.panel(c - 0.03, c + 0.03, 1.2, min(top - 0.6, 3.0), 0.02, STEEL, 0.004, BLACK, z=0.30)
    w.box(x0, x1, top - 0.24, top, 0, 0.42, PANEL, 0.06, tint * 0.7, skip="bulr")


def portal(w, d, x0, x1, top, mat=PANEL, tint=0.9, depth=0.55, wide=0.55, lamp=RED):
    """Heavy door frame around an opening that starts on the floor."""
    for s, e in ((x0 - wide, x0), (x1, x1 + wide)):
        w.box(s, e, 0, top + wide, 0, depth, mat, 0.08, tint, skip="bd")
        c = (s + e) / 2
        w.panel(c - 0.13, c + 0.13, 0.5, top - 0.1, 0.03, STEEL, 0.01, BLACK, z=depth)
        for y in (0.9, 1.7, 2.5):
            d.panel(c - 0.05, c + 0.05, y, y + 0.5, 0.02, lamp, 0.005, z=depth + 0.03)
        w.box(s - 0.14, e + 0.14, 0, 0.42, 0, depth + 0.14, DARK, 0.06, 0.6, skip="bd")
    w.box(x0, x1, top, top + wide, 0, depth, mat, 0.08, tint * 0.85, skip="blr")
    w.panel(x0 + 0.4, x1 - 0.4, top + 0.16, top + wide - 0.16, 0.04, STEEL, 0.01, BLACK, z=depth)
    w.prism([(x0, top - 0.55), (x0 + 0.55, top), (x0, top)], 0.05, depth - 0.08, mat, 0.6)
    w.prism([(x1, top), (x1 - 0.55, top), (x1, top - 0.55)], 0.05, depth - 0.08, mat, 0.6)


def crate(w, d, x, z, size, turn=0.0, tint=0.8, lamp=CYAN, y=0.0):
    sx, sy, sz = size          # across, tall, deep
    f, q = w.sub((x, y, z), ry=turn), d.sub((x, y, z), ry=turn)
    a, c = sx / 2, sz / 2
    f.box(-a + 0.05, a - 0.05, 0, sy, -c + 0.05, c - 0.05, PANEL, 0.06, tint, skip="d")
    for s in (-1, 1):
        f.box(*sorted((s * a, s * (a - 0.16))), 0, sy + 0.03, -c, c, DARK, 0.04, 0.9, skip="d")
        e = sorted((s * sx * 0.24, s * sx * 0.17))
        f.box(e[0], e[1], 0, sy + 0.02, -c - 0.01, c + 0.01, STEEL, 0.015, IRON, skip="d")
    for ry, half, ex in ((0, c, a), (180, c, a)):
        g, h = f.sub(ry=ry), q.sub(ry=ry)
        g.panel(-sx * 0.15, sx * 0.15, sy * 0.30, sy * 0.78, 0.035, CONSOLE, 0.015, uv=SLOTS, z=half - 0.05)
        h.panel(-sx * 0.11, sx * 0.11, sy * 0.84, sy * 0.84 + 0.05, 0.03, lamp, 0.005, z=half - 0.05)
        for s in (-1, 1):
            g.panel(s * sx * 0.33 - sx * 0.07, s * sx * 0.33 + sx * 0.07, sy * 0.2, sy * 0.85, 0.025, PALE, 0.01, tint * 0.8, z=half - 0.05)


def drum(w, x, z, h=1.1, r=0.34, tint=(0.34, 0.36, 0.40), y=0.0):
    w.lathe([(r, 0), (r, h * 0.3), (r + 0.03, h * 0.33), (r, h * 0.36), (r, h * 0.64), (r + 0.03, h * 0.67), (r, h * 0.70), (r, h - 0.04), (r - 0.04, h), (r - 0.06, h - 0.04), (0.01, h - 0.04)],
            STEEL, (x, y, z), n=10, tint=tint)


def chair(f, seat=0.5, grand=False, tint=(0.05, 0.053, 0.06)):
    """Swivel chair looking along -z. `grand` = the captain's chair."""
    w = 0.34 if grand else 0.27
    f.lathe([(0.34, 0), (0.33, 0.03), (0.10, 0.06), (0.055, 0.09), (0.055, seat - 0.16)], STEEL, n=14 if grand else 8, tint=CHROME)
    f.box(-w, w, seat - 0.16, seat - 0.09, -0.26, 0.26, STEEL, 0.0, IRON)
    f.box(-w + 0.02, w - 0.02, seat - 0.09, seat, -0.28, 0.24, STEEL, 0.035, tint, skip="d")
    b = f.sub((0, seat, 0.27), rx=8 if grand else 6)
    h = 0.98 if grand else 0.58
    b.box(-w, w, -0.10, h, 0.0, 0.07, STEEL, 0.03 if grand else 0.0, (0.055, 0.058, 0.068) if grand else IRON)
    b.box(-w + 0.05, w - 0.05, 0.02, h * (0.62 if grand else 0.9), -0.07, 0.01, STEEL, 0.03, tint, skip="f")
    if grand:
        r = b.sub((0, 0, 0.07))
        r.panel(-0.24, 0.24, 0.04, h * 0.60, 0.035, DARK, 0.02, 0.9)
        r.panel(-0.24, 0.24, h * 0.64, h - 0.06, 0.035, DARK, 0.02, 0.7)
        r.box(-0.045, 0.045, -0.06, h - 0.02, 0.0, 0.065, STEEL, 0.012, CHROME, skip="b")
        for s in (-1, 1):
            r.panel(s * 0.285 - 0.02, s * 0.285 + 0.02, 0.0, h - 0.08, 0.02, STEEL, 0.005, OXIDE)
            for k in range(4):
                r.box(s * 0.145 - 0.07, s * 0.145 + 0.07, 0.12 + k * 0.10, 0.17 + k * 0.10, 0.03, 0.05, STEEL, 0.0, 0.03, skip="b")
        r.emblem(0, h * 0.64 + (h * 0.36 - 0.06) / 2, 0.10, STEEL, (0.5, 0.52, 0.55), z=0.068, n=24)
        b.box(-0.18, 0.18, h * 0.68, h - 0.04, -0.09, 0.01, STEEL, 0.035, tint)
        for s in (-1, 1):
            b.prism([(s * w, 0.0), (s * (w + 0.09), 0.10), (s * (w + 0.09), h * 0.62), (s * w, h * 0.78)][::s], -0.16, 0.05, STEEL, (0.09, 0.095, 0.11))
            f.box(s * (w + 0.07) - 0.07, s * (w + 0.07) + 0.07, seat + 0.16, seat + 0.24, -0.34, 0.24, STEEL, 0.02, IRON)
            f.box(s * (w + 0.07) - 0.045, s * (w + 0.07) + 0.045, seat - 0.12, seat + 0.16, -0.08, 0.12, STEEL, 0.01, CHROME)
            p = f.sub((s * (w + 0.07), seat + 0.24, -0.20), rx=-90)
            p.panel(-0.055, 0.055, -0.11, 0.13, 0.015, CONSOLE, 0.005, uv=KEYS)
    else:
        for s in (-1, 1):
            f.box(s * 0.31 - 0.03, s * 0.31 + 0.03, seat + 0.14, seat + 0.18, -0.16, 0.20, STEEL, 0.0, IRON)
            f.box(s * 0.31 - 0.02, s * 0.31 + 0.02, seat - 0.12, seat + 0.14, 0.02, 0.08, STEEL, 0.0, IRON, skip="du")


def desk(w, d, width, rng, hutch=True, screens=CYAN, high=1.5):
    """Console with its back at z=0, operator in front at +z. Sloped keys, upright displays."""
    a = width / 2
    prof = [(0.0, 0.0), (0.62, 0.0), (0.62, 0.12), (0.50, 0.20), (0.50, 0.66), (0.92, 0.74), (0.92, 0.80), (0.42, 1.02), (0.36, high if hutch else 1.06), (0.10, high if hutch else 1.06), (0.0, high - 0.08 if hutch else 1.0)]
    side = Frame(w.g, w.m @ Matrix(((0, 0, -1, 0), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1))))   # x of the profile = z of the desk
    side.prism(prof, -a, a, STEEL, (0.075, 0.08, 0.092))
    sl = frame_of(w.g, (0, 0, 0), (1, 0, 0), (0, 1, 0))
    sl = Frame(w.g, w.m @ frame_of(w.g, (0, 0.80, 0.92), (1, 0, 0), (0, 0.22, -0.50)).m)
    n = max(1, round(width / 0.8))
    for i in range(n):
        x0, x1 = -a + width * i / n, -a + width * (i + 1) / n
        sl.panel(x0 + 0.05, x1 - 0.05, 0.05, 0.49, 0.02, CONSOLE, 0.008, uv=(KEYS, SLOTS, GAUGES, KEYS)[rng.randrange(4)])
        if hutch:
            up = Frame(w.g, w.m @ frame_of(w.g, (0, 1.04, 0.418), (1, 0, 0), (0, 1, -0.125)).m)
            up.rim(x0 + 0.07, x1 - 0.07, 0.06, high - 1.10, 0.03, 0.03, STEEL, CHROME, ch=0.01)
            if rng.random() < 0.55:
                up.panel(x0 + 0.07, x1 - 0.07, 0.06, high - 1.10, 0.008, STEEL, 0.002, BLACK)
                e = Frame(d.g, up.m)
                for k in range(4):
                    y = 0.10 + k * (high - 1.24) / 4
                    e.panel(x0 + 0.11, x0 + 0.11 + rng.uniform(0.12, x1 - x0 - 0.24), y, y + 0.025, 0.006, rng.choice((screens, screens, screens, AMBER)), 0.001, z=0.008)
            else:
                up.screen(x0 + 0.07, x1 - 0.07, 0.06, high - 1.10, rng.choice((SCREEN, GAUGES, KEYS)), z=0.008)
    for s in (-1, 1):
        w.box(s * a - 0.035, s * a + 0.035, 0, (high if hutch else 1.06) + 0.03, 0.0, 0.66, PANEL, 0.0, 0.5, skip="d")
    w.panel(-a + 0.1, a - 0.1, 0.24, 0.62, 0.03, DARK, 0.01, 0.6, z=0.50)


def railing(w, d, pts, h=1.1, lamp=None, closed=False):
    """Solid railing along [(x, z), ...]: kick plate, infill, posts, hand rail. No gap to fall through."""
    segs = list(zip(pts, pts[1:] + pts[:1])) if closed else list(zip(pts, pts[1:]))
    for (x0, z0), (x1, z1) in segs:
        ln = math.hypot(x1 - x0, z1 - z0)
        f = frame_of(w.g, w.m @ V(((x0 + x1) / 2, 0, (z0 + z1) / 2)), w.m.to_3x3() @ V((x1 - x0, 0, z1 - z0)), (0, 1, 0))
        q = Frame(d.g, f.m)
        a = ln / 2
        f.box(-a, a, 0, 0.16, -0.05, 0.05, STEEL, 0.0, IRON, skip="dlr")
        f.box(-a, a, 0.16, h - 0.16, -0.02, 0.02, DARK, 0.0, 0.85, skip="dulr")
        f.box(-a - 0.02, a + 0.02, h - 0.10, h, -0.055, 0.055, STEEL, 0.03, CHROME, skip="" if len(segs) < 9 else "lr")
        f.box(-a, a, h - 0.20, h - 0.10, -0.03, 0.03, STEEL, 0.0, IRON, skip="lr")
        n = max(1, round(ln / 1.5))
        for i in range(n + (0 if closed else 1)):
            x = -a + ln * i / n
            f.box(x - 0.045, x + 0.045, 0, h - 0.08, -0.055, 0.055, STEEL, 0.0, (0.22, 0.23, 0.26), skip="du")
        if lamp is not None:
            for s in (0, 180):
                q.sub(ry=s).panel(-a + 0.1, a - 0.1, 0.06, 0.10, 0.012, lamp, 0.003, z=0.05)


# ------------------------------------------------------------------ bay 327

def room_bay(g, dt, rng):
    w, d = Frame(g), Frame(dt)
    H, Z0, Z1 = 17.0, -25.0, 25.0
    vent = (14.25, 15.75, 0.0, 1.4, 0.0)        # in the frame of the left wall x = -z
    # deck: polished plates with an inlaid light line, the lift outline and the landing ring
    floor_grid(g, -22, 22, Z0, Z1, 0.0, 2.0, GLOSS, (0.052, 0.056, 0.066), vary=0.30)
    f = deck(dt, 0.0)
    for r0, r1, mat, t, n in ((8.55, 8.75, AMBER, 1, 64), (6.0, 6.12, STEEL, (0.5, 0.52, 0.56), 64), (9.05, 9.5, STEEL, (0.17, 0.18, 0.20), 64)):
        for k in range(n):
            a, b = TAU * k / n, TAU * (k + 1) / n
            dt.start()
            f.face([(r * math.cos(q), r * math.sin(q) - 6, 0.008) for r, q in ((r0, a), (r1, a), (r1, b), (r0, b))], mat, t)
    for k in range(8):
        q = f.sub((0, -6, 0), rz=45 * k)
        q.face(((-0.18, 6.35, 0.009), (0.18, 6.35, 0.009), (0.18, 8.1, 0.009), (-0.18, 8.1, 0.009)), WHITE)
        q.face(((0, 4.4, 0.009), (0.55, 5.2, 0.009), (-0.55, 5.2, 0.009)), STEEL, (0.5, 0.52, 0.56))
    for s in (-1, 1):                               # taxi lines and the light edge along the walls
        for a, b, x, wd, mat, t in ((-24.0, 24.2, 14.0, 0.10, STEEL, YELLOW), (-24.4, 24.4, 20.75, 0.07, WHITE, 1)):
            if s > 0 and x > 15:
                a = 7.2 - 0.0
                a, b = -24.4, -7.2
                f.face(((s * x - wd, a, 0.007), (s * x + wd, a, 0.007), (s * x + wd, b, 0.007), (s * x - wd, b, 0.007)), mat, t)
                continue
            f.face(((s * x - wd, a, 0.007), (s * x + wd, a, 0.007), (s * x + wd, b, 0.007), (s * x - wd, b, 0.007)), mat, t)
    for k in range(22):                             # hazard stripe at the mouth
        x = -21.5 + k * 2
        f.face(((x, -24.3, 0.007), (x + 0.9, -24.3, 0.007), (x + 1.5, -23.6, 0.007), (x + 0.6, -23.6, 0.007)), STEEL, YELLOW)
    f.text("327", 0, 2.2 - 21.4, 2.6, STEEL, (0.45, 0.47, 0.52), z=0.008)
    # shell
    left, right = wall(g, "+x", -22), wall(g, "-x", 22)
    for side, s in ((left, -1), (right, 1)):
        q = side.on(dt)
        side.sheet(Z0, Z1, 0, 12.6, DARK, 0.5, [vent] if s < 0 else (), 2.4)
        posts = [-21 + 6 * i for i in range(8)]
        for c in posts:
            lo = 2.35 if s < 0 and c == 15 else 0.0
            if s > 0 and -6.4 < c < 21.6:
                lo = lo if c > 7 or c < -7 else 0.0
            if lo == 0.0:
                side.box(c - 0.85, c + 0.85, 0, 1.1, 0, 1.15, DARK, 0.12, 0.6, skip="bd")
                side.panel(c - 0.5, c + 0.5, 0.25, 0.85, 0.06, PALE, tint=0.55, z=1.15)
            side.box(c - 0.55, c + 0.55, lo, H - 4.0, 0, 0.85, PANEL, 0.10, 0.66, skip="bu" if lo else "bud")
            side.panel(c - 0.20, c + 0.20, max(lo + 0.3, 1.5), H - 5.0, 0.03, STEEL, 0.01, BLACK, z=0.85)
            for y in (3.0, 6.0, 9.0):
                q.panel(c - 0.07, c + 0.07, y, y + 1.5, 0.02, RED if y == 6.0 else WHITE, 0.005, z=0.88)
            side.box(c - 0.62, c + 0.62, 5.6, 5.95, 0, 0.95, STEEL, 0.05, IRON, skip="b")
            side.box(c - 0.62, c + 0.62, 10.9, 11.3, 0, 0.95, STEEL, 0.05, IRON, skip="b")
        spans = [(Z0, -21.9)] + [(c + 0.9, c + 5.1) for c in posts[:-1]] + [(21.9, Z1)]
        for i, (a, b) in enumerate(spans):
            m, wide = (a + b) / 2, b - a
            if wide < 3.5:
                side.panel(a + 0.1, b - 0.1, 0.1, 12.2, 0.10, PANEL, tint=0.6)
                continue
            side.box(a, b, 0, 0.55, 0, 0.35, DARK, 0.06, 0.5, skip="bdlr")
            side.panel(a + 0.05, m - 0.04, 0.7, 3.2, 0.12, PANEL, tint=0.86)
            if i % 2:
                side.panel(m + 0.04, b - 0.05, 0.7, 3.2, 0.12, PALE, tint=0.55)
                side.panel(m + 0.35, b - 0.35, 1.0, 2.9, 0.06, PANEL, tint=0.8, z=0.12)
            else:
                greeble_bay(side, q, m + 0.15, b - 0.15, 0.8, 3.1, rng)
            for y in (4.0, 7.0, 10.0):                 # the three light strips of the old bay, in bezels
                side.rim(a + 0.35, b - 0.35, y - 0.3, y + 0.3, 0.13, 0.20, STEEL, IRON, ch=0.04)
                side.panel(a + 0.35, b - 0.35, y - 0.3, y + 0.3, 0.05, WHITE, 0.01)
                for x in (a + 1.35, m, b - 1.35):
                    q.box(x - 0.04, x + 0.04, y - 0.3, y + 0.3, 0.05, 0.16, STEEL, 0, IRON, skip="bdu")
            side.panel(a + 0.05, b - 0.05, 4.55, 5.45, 0.16, PALE, tint=0.6)
            side.panel(a + 0.05, a + wide * 0.62, 5.6, 6.5, 0.10, PANEL, tint=0.8)
            side.panel(a + wide * 0.64, b - 0.05, 5.6, 6.5, 0.10, PALE, tint=0.5)
            greeble_bay(side, q, a + 0.2, a + wide * 0.55, 7.55, 9.45, rng, CYAN)
            side.panel(a + wide * 0.60, b - 0.05, 7.5, 9.5, 0.12, PANEL, tint=0.9)
            side.panel(a + 0.05, b - 0.05, 10.5, 12.3, 0.10, PANEL, tint=0.7)
        # leaning upper wall with the cable trunk
        up = frame_of(g, side.m @ V((0, 12.6, 0)), side.m.to_3x3() @ V((1, 0, 0)), side.m.to_3x3() @ V((0, 4.4, 2.2)))
        lean = math.hypot(4.4, 2.2)
        up.sheet(Z0, Z1, 0, lean, DARK, 0.6, (), 2.5)
        for i in range(16):
            a = Z0 + i * 3.125
            up.panel(a + 0.08, a + 3.04, 0.35, 2.5, 0.14, PANEL if i % 3 else PALE, tint=0.62 if i % 3 else 0.45)
            up.panel(a + 0.08, a + 3.04, 2.65, lean - 0.25, 0.14, PANEL, tint=0.55)
            if i % 2:
                up.on(dt).panel(a + 0.9, a + 2.2, 2.0, 2.2, 0.03, AMBER, 0.01, z=0.14)
        for y, r, t in ((12.9, 0.20, IRON), (12.45, 0.14, CHROME), (12.15, 0.10, OXIDE)):
            q.cyl((Z0, y, 0.55), (Z1, y, 0.55), r, STEEL, n=8, tint=t, caps=False)
        for c in posts:
            q.box(c - 0.15, c + 0.15, 11.95, 13.2, 0, 0.85, STEEL, 0.03, IRON, skip="b")
    # ceiling
    c, cd = ceiling(g, H), ceiling(dt, H)
    c.sheet(-19.8, 19.8, Z0, Z1, DARK, 0.45, (), 2.9)
    for i in range(8):
        z = 21 - 6 * i
        c.box(-20.0, 20.0, z - 0.45, z + 0.45, 0, 0.95, PANEL, 0.10, 0.60, skip="blr")
        for x in (-13, -5, 5, 13):
            c.box(x - 0.5, x + 0.5, z - 0.6, z + 0.6, 0, 1.1, STEEL, 0.08, IRON, skip="b")
        if i < 7:
            z -= 3
            c.rim(-4.5, 4.5, z - 0.5, z + 0.5, 0.25, 0.42, STEEL, IRON, ch=0.06)
            c.panel(-4.5, 4.5, z - 0.5, z + 0.5, 0.20, WHITE, 0.02)
            for x in (-3, -1.5, 0, 1.5, 3):
                cd.box(x - 0.05, x + 0.05, z - 0.5, z + 0.5, 0.2, 0.36, STEEL, 0, IRON, skip="b")
            for x0, x1 in ((-19, -14.5), (-12, -6.2), (6.2, 12), (14.5, 19)):
                c.panel(x0, x1, z - 2.2, z + 2.2, 0.18, rng.choice((PANEL, PALE)), tint=rng.uniform(0.35, 0.6))
                c.panel(x0 + 0.6, x1 - 0.6, z - 1.5, z + 1.5, 0.15, PALE, tint=rng.uniform(0.35, 0.6), z=0.18)
    for x in (-8.9, 8.9):                            # crane rails
        c.box(x - 0.22, x + 0.22, Z0, Z1, 1.0, 1.55, STEEL, 0.05, (0.20, 0.21, 0.24), skip="bdu")
        c.box(x - 0.42, x + 0.42, Z0, Z1, 1.55, 1.66, STEEL, 0.02, (0.26, 0.27, 0.30), skip="du")
    for x, r, t in ((-16, 0.24, IRON), (-16.6, 0.15, CHROME), (16.2, 0.24, IRON), (16.8, 0.13, OXIDE)):
        cd.cyl((x, Z0, 1.25), (x, Z1, 1.25), r, STEEL, n=8, tint=t, caps=False)
    c.box(-9.6, 9.6, -12.9, -11.5, 1.66, 2.15, STEEL, 0.08, YELLOW)          # travelling crane
    c.box(-1.2, 1.2, -13.1, -11.3, 2.15, 2.9, DARK, 0.12, 0.8, skip="b")
    for x in (-0.25, 0.25):
        cd.cyl((x, -12.2, 2.9), (x, -12.2, 4.6), 0.035, STEEL, n=6, tint=BLACK, caps=False)
    cd.box(-0.45, 0.45, -12.5, -11.9, 4.6, 5.1, STEEL, 0.08, YELLOW)
    # back wall with the two doors
    b, bd = wall(g, "+z", Z0), wall(dt, "+z", Z0)
    b.sheet(-22, 22, 0, H, DARK, 0.5, [(-16, -10, 0, 5, 0.1)], 2.4)
    for s in (-1, 1):
        x0, x1 = s * 13 - 3, s * 13 + 3
        portal(b, bd, x0, x1, 5.0, tint=0.95, depth=0.75, wide=0.95)
        b.box(x0 - 1.15, x1 + 1.15, 5.95, 6.5, 0, 0.95, DARK, 0.10, 0.7, skip="b")
        bd.panel(x0 + 0.5, x1 - 0.5, 5.25, 5.45, 0.02, RED, 0.005, z=0.79)
        bd.text("DETENTION BLOCK AA-23" if s > 0 else "COMMAND SECTOR", s * 13, 5.66, 0.34, STEEL, (0.75, 0.77, 0.8), z=0.80)
        for e in (x0 - 2.0, x1 + 2.0):               # columns and panels beside the doors
            if abs(e) < 21.5:
                b.box(e - 0.5, e + 0.5, 0, H - 1, 0, 0.6, PANEL, 0.08, 0.62, skip="bd")
                b.panel(e - 0.16, e + 0.16, 1.4, 11.5, 0.03, STEEL, 0.01, BLACK, z=0.6)
                for y in (2.2, 4.4, 8.0):
                    bd.panel(e - 0.06, e + 0.06, y, y + 1.3, 0.02, WHITE, 0.005, z=0.63)
        b.panel(s * 13 - 4.8, s * 13 + 4.8, 6.7, 8.6, 0.12, PANEL, tint=0.85)
        b.rim(s * 13 - 4.3, s * 13 + 4.3, 9.3, 11.6, 0.3, 0.5, PANEL, 0.7, deep=0.03)     # control booth windows
        b.panel(s * 13 - 4.3, s * 13 + 4.3, 9.3, 11.6, 0.03, CYAN, 0.01)
        for k in range(1, 5):
            x = s * 13 - 4.3 + k * 1.72
            b.box(x - 0.07, x + 0.07, 9.3, 11.6, 0.03, 0.36, STEEL, 0.02, IRON, skip="bdu")
        b.box(s * 13 - 4.3, s * 13 + 4.3, 9.3, 9.75, 0.03, 0.22, DARK, 0.02, 0.3, skip="bdlr")
        b.panel(s * 13 - 4.8, s * 13 + 4.8, 12.3, 15.8, 0.14, PANEL, tint=0.62)
        b.panel(s * 13 - 3.9, s * 13 + 3.9, 12.8, 15.3, 0.10, PALE, tint=0.5, z=0.14)
        b.panel(s * 5.9 - 1.1, s * 5.9 + 1.1, 0.3, 3.4, 0.12, PANEL, tint=0.8)
        greeble_bay(b, bd, s * 5.9 - 1.0, s * 5.9 + 1.0, 3.7, 6.8, rng, CYAN)
        b.panel(s * 5.9 - 1.1, s * 5.9 + 1.1, 7.1, 11.8, 0.12, PALE, tint=0.5)
        light_slots(b, bd, s * 5.9, 12.4, 15.6, 4, 0.45)
        q = b.sub((s * 8.95 - s * 0.0, 1.35, 0.6))        # door panel
        q.panel(-0.25, 0.25, -0.35, 0.35, 0.08, CONSOLE, 0.03, uv=KEYS)
    # door B, closed for ever
    f = b.sub((13, 0, 0.02))
    blast_door(f, f.on(dt), one_side=True)
    # pocket above and behind door A
    p = (-16.3, -9.7, -25.75, -25.1)
    wall(g, "-z", p[3]).sheet(-p[1], -p[0], 0, 10.6, STEEL, IRON, [(10, 16, 0, 5, 0)], 3)
    wall(g, "+z", p[2]).sheet(p[0], p[1], 0, 10.6, STEEL, IRON, [(-16, -10, 0, 5, 0)], 3)
    wall(g, "+x", p[0]).sheet(-p[3], -p[2], 0, 10.6, STEEL, IRON, (), 3)
    wall(g, "-x", p[1]).sheet(p[2], p[3], 0, 10.6, STEEL, IRON, (), 3)
    ceiling(g, 10.6).sheet(p[0], p[1], p[2], p[3], STEEL, IRON, (), 7)
    floor_grid(g, p[0], p[1], p[2], p[3], 0, 3.3, STEEL, (0.10, 0.105, 0.115))
    floor_grid(g, -16, -10, -25.1, -25.0, 0, 3, STEEL, (0.10, 0.105, 0.115), seam=0.01)
    # tractor beam shaft
    t, td = w.sub((0, 0, -23.4)), d.sub((0, 0, -23.4))
    arc = (-0.33, 0.33)
    t.lathe([(4.1, 0), (4.1, 0.5), (3.9, 0.7), (3.9, 1.1), (3.4, 1.35), (3.4, 11.9), (3.9, 12.2), (3.9, 12.9), (3.3, 13.3), (2.4, 14.2), (2.4, H)], [DARK, DARK, PALE, DARK, DARK, PANEL, PANEL, PANEL, DARK, DARK], n=32, arc=arc,
            tint=[0.55, 0.8, 0.6, 0.8, 0.5, 0.8, 0.8, 0.8, 0.6, 0.5])
    for y in (2.5, 5.0, 7.5, 10.0):
        t.lathe([(3.42, y - 0.42), (3.72, y - 0.34), (3.72, y - 0.13), (3.60, y - 0.13)], STEEL, n=32, arc=arc, tint=(0.22, 0.23, 0.26))
        t.lathe([(3.60, y + 0.13), (3.72, y + 0.13), (3.72, y + 0.34), (3.42, y + 0.42)], STEEL, n=32, arc=arc, tint=(0.22, 0.23, 0.26))
        t.lathe([(3.60, y - 0.13), (3.60, y + 0.13)], CYAN, n=32, arc=arc)
    for k in range(13):
        q = t.sub(ry=-102 + 17 * k)
        for y in (1.35, 3.0, 5.5, 8.0, 10.5):
            q.box(-0.16, 0.16, y if y < 2 else y - 0.05, {1.35: 2.1, 3.0: 4.55, 5.5: 7.05, 8.0: 9.55, 10.5: 11.9}[y], 3.35, 3.62, PANEL, 0.04, 0.7, skip="bdu")
    for s in (-1, 1):
        for k, r in enumerate((0.16, 0.11, 0.16)):
            x = s * (2.5 + 0.5 * k)
            td.pipe([(x, 13.0, 2.3 - 0.5 * k), (x, 15.2, 2.3 - 0.5 * k), (x, 15.2, -1.5)], r, tint=(IRON, OXIDE, CHROME)[k])
        t.sub(ry=s * 48).box(-0.7, 0.7, 0, 2.0, 3.8, 4.5, PANEL, 0.08, 0.7, skip="bd")
        t.sub(ry=s * 48).panel(-0.5, 0.5, 0.9, 1.7, 0.04, CONSOLE, 0.01, uv=GAUGES, z=4.5)
    # gallery on the right
    w.box(15.0, 22.0, 0, 3.5, -21.5, -3.5, DARK, 0.0, 0.45, skip="drub")
    w.box(14.85, 22.0, 3.5, 3.98, -21.6, -3.45, PANEL, 0.08, 0.8, skip="dru")
    wall(g, "+z", -21.5).sub((0, 0, 0), ry=180).sheet(-22, -15, 0, 3.5, DARK, 0.5, (), 2.4)
    w.box(14.8, 22.0, 3.3, 3.5, -21.65, -3.4, STEEL, 0.0, IRON, skip="ru")
    floor_grid(g, 14.9, 22.0, -21.55, -3.5, 4.0, 1.5, GLOSS, (0.06, 0.064, 0.074), vary=0.25)
    w.box(14.86, 14.96, 3.9, 4.0, -21.6, -3.45, STEEL, 0.0, YELLOW, skip="dr")
    w.box(14.9, 22.0, 3.9, 4.0, -21.62, -21.52, STEEL, 0.0, YELLOW, skip="dr")
    face = wall(g, "-x", 15.0)
    for i in range(6):
        a = -21.5 + i * 3
        face.box(a - 0.02, a + 0.4, 0, 3.3, 0, 0.35, PANEL, 0.06, 0.6, skip="bd")
        if i % 2:
            greeble_bay(face, face.on(dt), a + 0.55, a + 2.85, 0.5, 2.9, rng)
        else:
            face.panel(a + 0.5, a + 2.9, 0.35, 2.3, 0.10, PANEL, tint=0.75)
            face.lamp(a + 0.8, a + 2.6, 2.6, 2.75)
    ramp = [(6.6, 0.0), (-3.5, 4.0), (-3.5, 0.0)]
    sd = Frame(g, Matrix(((0, 0, 1, 0), (0, 1, 0, 0), (-1, 0, 0, 0), (0, 0, 0, 1))))     # x = -z, y = y, z = x
    sd.prism([(-6.6, 0.0), (3.5, 0.0), (3.5, 4.0)], 18.2, 21.4, PALE, 0.42)
    sl = frame_of(g, (0, 0, 6.6), (1, 0, 0), (0, 4.0, -10.1))
    for k in range(14):
        sl.on(dt).panel(18.35, 21.25, 0.5 + k * 0.75, 0.6 + k * 0.75, 0.012, STEEL, 0.004, (0.07, 0.075, 0.085))
    for x in (18.12, 21.48):
        sd.prism([(-6.9, 0.0), (3.5, 0.0), (3.5, 4.12), (-6.6, 0.14)], x - 0.1, x + 0.1, PANEL, 0.75)
        sl.on(dt).panel(x - 0.035, x + 0.035, 0.4, 10.6, 0.012, AMBER, 0.003, z=0.11)
    w.box(21.58, 22.0, 0, 4.0, -3.5, 5.0, DARK, 0.0, 0.5, skip="dbr")
    gal, gald = w.sub((0, 4.0, 0)), d.sub((0, 4.0, 0))
    railing(gal, gald, [(18.0, -3.62), (15.02, -3.62), (15.02, -21.4), (21.9, -21.4)], 1.1, AMBER)
    for z in (-8, -12, -16):
        q = w.sub((21.9, 4.0, z), ry=-90)
        desk(q, Frame(dt, q.m), 2.6, rng, high=1.45)
        s = right.sub((z, 6.35, 0.0))
        s.rim(-1.1, 1.1, -0.1, 1.1, 0.10, 0.5, PANEL, 0.7, deep=0.4)
        s.panel(-1.1, 1.1, -0.1, 1.1, 0.42, STEEL, 0.01, BLACK)
        for k in range(5):
            s.on(dt).panel(-0.95, -0.95 + rng.uniform(0.5, 1.8), 0.05 + k * 0.2, 0.11 + k * 0.2, 0.02, CYAN, 0.002, z=0.42)
        chair(w.sub((19.95, 4.0, z + 0.2), ry=-90 + rng.uniform(-25, 25)))
    # mouth: lit jambs as before, in a proper frame
    for s in (-1, 1):
        w.box(*sorted((s * 22.0, s * 25.0)), -2.5, 20, 23.6, 25.0, PANEL, 0.0, 0.7, skip="du")
        w.box(*sorted((s * 21.2, s * 22.05)), 0, 15.9, 23.9, 24.99, PANEL, 0.10, 0.7, skip="d")
        side = wall(g, "+x" if s < 0 else "-x", s * 21.2)
        side.panel(*((-24.7, -24.2) if s < 0 else (24.2, 24.7)), 0.15, 15.6, 0.04, WHITE, 0.01)
        w.box(*sorted((s * 21.55, s * 21.85)), 0.2, 16, 24.99, 25.03, WHITE, 0.01, 1, skip="b")
    w.box(-22, 22, 17.0, 20.0, 23.6, 25.0, PANEL, 0.0, 0.7, skip="lru")
    w.box(-21.9, 21.9, 15.85, 17.0, 23.9, 24.99, PANEL, 0.10, 0.75, skip="lr")
    ceiling(g, 15.85).panel(-21.0, 21.0, 24.2, 24.7, 0.04, WHITE, 0.01)
    w.box(-21.6, 21.6, 16.4, 16.7, 24.99, 25.03, WHITE, 0.01, 1, skip="b")
    w.box(-22, 22, -2.5, 0.0, 24.9, 25.0, PANEL, 0.0, 0.6, skip="bulr")
    wall(g, "+z", 25.0).panel(-21.5, 21.5, -0.55, -0.35, 0.03, WHITE, 0.01)
    # cover: crates and fuel carts where they always stood
    for i, (x, z, r) in enumerate(((-13, -4, 0), (-15.5, -4.5, 20), (13, -2, -14), (-6, -13, 8), (7, -12, -5), (15.5, 9, 30), (-16, 11, 5))):
        if i == 1:
            x, z = -15.9, -5.6
        crate(w, d, x, z, (2.4, 1.45, 1.7), r, 0.95 + 0.06 * (i % 3))
        if i in (0, 3, 6):
            crate(w, d, x + 0.3, z + 0.1, (1.5, 0.9, 1.1), r + 14, 0.95, AMBER, y=1.48)
    for x, z in ((-12.0, 12.5), (11.0, -9.0)):
        q = w.sub((x, 0, z))
        q.box(-0.85, 0.85, 0.22, 0.46, -1.75, 1.75, STEEL, 0.05, IRON)
        for s in (-1, 1):
            for k in (-1, 1):
                q.cyl((s * 0.62, 0.22, k * 1.15), (s * 0.88, 0.22, k * 1.15), 0.22, STEEL, n=12, tint=RUBBER)
            q.box(-0.6, 0.6, 0.4, 0.9, s * 1.0 - 0.12, s * 1.0 + 0.12, STEEL, 0.03, IRON)
        m = q.sub((0, 1.25, -1.5), rx=90)
        m.lathe([(0.01, -0.22), (0.45, -0.16), (0.72, 0.0), (0.8, 0.18), (0.8, 0.9), (0.84, 0.92), (0.84, 1.04), (0.8, 1.06), (0.8, 1.95), (0.84, 1.97), (0.84, 2.09), (0.8, 2.11), (0.8, 2.85), (0.72, 3.02), (0.45, 3.18), (0.01, 3.24)],
                [PANEL] * 4 + [STEEL] * 3 + [PANEL] + [STEEL] * 3 + [PANEL] * 4, n=14, tint=[0.9] * 4 + [YELLOW] * 3 + [0.9] + [YELLOW] * 3 + [0.9] * 4)
        q.box(-0.3, 0.3, 1.95, 2.2, -0.5, 0.3, STEEL, 0.05, CHROME)
        d.sub((x, 0, z)).pipe([(0.0, 2.1, 0.3), (0.0, 2.15, 1.0), (0.55, 1.6, 1.7), (0.7, 0.05, 2.1), (1.9, 0.05, 2.6)], 0.05, tint=RUBBER, n=6)
    for x, z in ((-20.3, -8.6), (-19.6, -8.0), (-20.4, -7.7), (-20.2, 18.0), (-19.5, 18.6), (20.2, 18.5), (19.6, 19.1), (20.4, 11.5)):
        drum(w, x, z, tint=rng.choice(((0.34, 0.36, 0.40), (0.20, 0.21, 0.24), OXIDE)))
    for i, (x, z) in enumerate(((-12, 15), (12, 15), (-12, -1), (11, -1), (-13, -17), (10.5, -17))):
        light("Light_Bay_%d" % (i + 1), x, 11.5, z)


def blast_door(f, d, one_side=False, h=5.0):
    """6 x 5 m slab: z=0 is its back, 0.45 thick. Ribs, an interlocking seam, a lamp."""
    for sgn, q, e in (((1, f, d),) if one_side else ((1, f, d), (-1, f.sub((0, 0, 0.45), ry=180), d.sub((0, 0, 0.45), ry=180)))):
        z = 0.30
        for k in range(5):
            y0, y1 = k * h / 5, (k + 1) * h / 5
            q.panel(-2.98, 2.98, y0 + 0.02, y1 - 0.02, 0.09, PANEL, 0.07, 0.62 if k % 2 else 0.78, z=z)
            for x in (-2.0, 2.0):
                q.panel(x - 0.55, x + 0.55, y0 + 0.2, y1 - 0.2, 0.05, PALE, 0.03, 0.5, z=z + 0.09)
        q.box(-0.32, 0.32, 0.0, h, z, z + 0.15, STEEL, 0.04, IRON, skip="b")
        q.cyl((0, 2.5, z + 0.1), (0, 2.5, z + 0.2), 0.95, PANEL, r1=0.86, n=24, tint=(0.8, 0.8, 0.8))
        e.emblem(0, 2.5, 0.72, STEEL, (0.035, 0.037, 0.042), z=z + 0.206)
        for s in (-1, 1):
            e.panel(s * 2.0 - 0.35, s * 2.0 + 0.35, 2.44, 2.56, 0.02, RED, 0.005, z=z + 0.14)
            q.panel(s * 2.72 - 0.14, s * 2.72 + 0.14, 0.15, h - 0.15, 0.06, STEEL, 0.02, YELLOW, z=z + 0.085)
    f.box(-3.0, 3.0, 0.0, h, 0.0 if one_side else 0.14, 0.31, DARK, 0.0, 0.4, skip="d" if not one_side else "db")


# ------------------------------------------------------------------ corridor

def room_corridor(g, dt, rng):
    cx, za, zb = -13.0, -25.75, -64.25
    floor_grid(g, -16, -10, -65, -25.75, 0, 1.5, GLOSS, (0.022, 0.024, 0.029), vary=0.25, seam=0.02)
    f = deck(dt)
    for s in (-1, 1):
        f.face(sorted_quad(cx + s * 2.62, cx + s * 2.70, 26.2, 64.8, 0.007), WHITE)
    mods = [za - 3.5 * k for k in range(12)]
    niches = (-38.0, -52.0)
    for side, x, sgn in (("+x", -16.0, -1), ("-x", -10.0, 1)):
        w = wall(g, side, x)
        d = w.on(dt)
        al = (lambda z: -z) if side == "+x" else (lambda z: z)      # z to the frame's x
        lo, hi = sorted((al(-25.75), al(-65.0)))
        holes = [(al(z) - 1.3, al(z) + 1.3, 0.0, 2.9, 1.0) for z in niches]
        w.sheet(lo, hi, 0, 2.95, DARK, 0.55, holes, 1.8)
        up = frame_of(g, w.m @ V((0, 2.95, 0)), w.m.to_3x3() @ V((1, 0, 0)), w.m.to_3x3() @ V((0, 1.8, 1.0)))
        lean = math.hypot(1.8, 1.0)
        up.sheet(lo, hi, 0, lean, DARK, 0.5, (), 1.8)
        w.sub((0, 0, 1.0)).sheet(lo, hi, 4.75, 5.0, DARK, 0.5, (), 3)
        for i, (z0, z1) in enumerate(zip(mods, mods[1:])):
            m = al((z0 + z1) / 2)
            niche = min(abs((z0 + z1) / 2 - n) for n in niches) < 0.1
            a, b = m - 1.48, m + 1.48
            if niche:
                n = w.sub((m, 0, -1.0))
                n.sheet(-1.3, 1.3, 0, 2.9, DARK, 0.5, (), 1.3)
                deck(g).sheet(*sorted((x, x + sgn * 1.0)), -((z0 + z1) / 2) - 1.3, -((z0 + z1) / 2) + 1.3, GLOSS, (0.022, 0.024, 0.029), (), 1.3)
                n.panel(-1.22, 1.22, 0.1, 0.9, 0.05, PALE, tint=0.45)
                greeble_bay(n, n.on(dt), -1.15, 1.15, 1.05, 2.1, rng)
                n.lamp(-0.9, 0.9, 2.42, 2.52, RED)
                w.rim(m - 1.3, m + 1.3, -0.3, 2.9, 0.16, 0.10, PANEL, 0.85, deep=-0.3, ch=0.03)
                for e in (-1, 1):
                    d.panel(m + e * 1.38 - 0.025, m + e * 1.38 + 0.025, 0.5, 2.5, 0.015, WHITE, 0.004, z=0.10)
            else:
                w.box(a - 0.02, b + 0.02, 0, 0.34, 0, 0.16, DARK, 0.04, 0.4, skip="bdlr")
                if i % 2 == 0:
                    light_slots(w, d, m, 0.62, 2.72, 7, 0.38)
                    for e in (-1, 1):
                        w.panel(m + e * 1.43 - 0.05, m + e * 1.43 + 0.05, 0.4, 2.88, 0.10, PANEL, 0.03, 0.85)
                else:
                    w.panel(a, m + 0.30, 0.42, 1.55, 0.09, PANEL, 0.05, 0.95)
                    w.panel(a, m + 0.30, 1.60, 2.88, 0.09, PANEL, 0.05, 0.9)
                    w.panel(a + 0.22, m + 0.08, 1.80, 2.68, 0.05, PALE, 0.03, 0.7, z=0.09)
                    w.panel(m + 0.36, b, 0.42, 1.0, 0.09, PALE, 0.05, 0.6)
                    greeble_bay(w, d, m + 0.45, b - 0.08, 1.12, 2.8, rng)
            up.panel(a, b, 0.10, lean - 0.55, 0.06, PANEL, 0.04, 0.85)
            up.panel(a + 0.3, b - 0.3, 0.30, 0.95, 0.05, PALE, 0.03, 0.6, z=0.06)
            for k in range(6):
                up.on(dt).box(a + 0.45 + k * 0.38, a + 0.60 + k * 0.38, 0.38, 0.86, 0.10, 0.15, STEEL, 0, 0.10, skip="b")
            up.lamp(a + 0.1, b - 0.1, lean - 0.38, lean - 0.26)
        for z in mods[1:-1] + [-64.6]:       # ribs
            c = al(z)
            w.box(c - 0.25, c + 0.25, 0, 2.95, 0, 0.34, PANEL, 0.05, 0.75, skip="bdu")
            d.panel(c - 0.05, c + 0.05, 0.6, 2.6, 0.02, STEEL, 0.005, BLACK, z=0.34)
            w.box(c - 0.30, c + 0.30, 0, 0.40, 0, 0.42, DARK, 0.05, 0.6, skip="bd")
            up.box(c - 0.25, c + 0.25, -0.05, lean, 0, 0.36, PANEL, 0.05, 0.7, skip="bu")
        # conduits under the ceiling
        for k, (y, q) in enumerate(((4.72, 1.20), (4.60, 1.13))):
            d.cyl((lo, y, q), (hi, y, q), 0.045, STEEL, n=6, tint=(CHROME, OXIDE)[k], caps=False)
    c, cd = ceiling(g, 5.0), ceiling(dt, 5.0)
    c.sheet(-15.0, -11.0, -65.0, -25.75, DARK, 0.5, (), 2)
    for z0, z1 in zip(mods, mods[1:]):
        m = (z0 + z1) / 2
        c.panel(-14.8, -13.75, m - 1.45, m + 1.45, 0.08, PANEL, 0.04, 0.6)
        c.panel(-12.25, -11.2, m - 1.45, m + 1.45, 0.08, PANEL, 0.04, 0.6)
        c.rim(-13.4, -12.6, m - 1.35, m + 1.35, 0.14, 0.14, STEEL, IRON, ch=0.03)
        c.panel(-13.4, -12.6, m - 1.35, m + 1.35, 0.05, WHITE, 0.01)
        for k in range(1, 6):
            cd.box(-13.4, -12.6, m - 1.35 + k * 0.45 - 0.025, m - 1.35 + k * 0.45 + 0.025, 0.05, 0.12, STEEL, 0, IRON, skip="blr")
    for z in mods[1:-1] + [-64.6]:
        c.box(-15.05, -10.95, z - 0.25, z + 0.25, 0, 0.36, PANEL, 0.05, 0.65, skip="blr")
    # corners between the corridor's profile and its rectangular ends
    for s in (1, -1):
        for side, z in (("+z", -25.76), ("-z", -64.99)):
            pts = [(cx + s * 3, 2.95, z), (cx + s * 3, 5, z), (cx + s * 2, 5, z), (cx + s * 2, 4.75, z)]
            n = (V(pts[1]) - V(pts[0])).cross(V(pts[2]) - V(pts[0]))
            g.start()
            g.face(pts if (n.z > 0) == (side == "+z") else pts[::-1], PANEL, shade(0.7))
    for i, z in enumerate((-31.5, -41.5, -48.5, -59.5)):
        light("Light_Corridor_%d" % (i + 1), cx, 4.2, z)


def sorted_quad(x0, x1, y0, y1, z):
    x0, x1, y0, y1 = *sorted((x0, x1)), *sorted((y0, y1))
    return ((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z))


# ------------------------------------------------------------------ hall and bridge ramp

def room_hall(g, dt, rng):
    X, Za, Zb, H = 20.0, -65.0, -85.0, 9.0
    w, d = Frame(g), Frame(dt)
    floor_grid(g, -X, X, Zb, Za, 0, 1.6667, GLOSS, (0.030, 0.032, 0.038), vary=0.28)
    # the great marking in the middle
    f = deck(dt).sub((0, 75.0, 0))
    for r0, r1, mat, t in ((4.75, 5.0, STEEL, (0.34, 0.03, 0.02)), (5.15, 5.21, WHITE, 1)):
        for k in range(64):
            a, b = TAU * k / 64, TAU * (k + 1) / 64
            dt.start()
            f.face([(r * math.cos(q), r * math.sin(q), 0.007) for r, q in ((r0, a), (r1, a), (r1, b), (r0, b))], mat, t)
    f.emblem(0, 0, 4.4, STEEL, (0.50, 0.52, 0.56), z=0.008, n=48)
    for a, b in (((-20, -5.6), 1), ((5.6, 20), 1)):
        f.face(sorted_quad(a[0] + 0.4, a[1], -0.05, 0.05, 0.007), WHITE)
    walls = [("-z", Za, -X, X, [(10, 16, 0, 5, 0)]), ("+z", Zb, -X, X, [(-4, 4, 0, 5.5, 0)]),
             ("+x", -X, 65, 85, []), ("-x", X, -85, -65, [(-78, -72, 0, 5, 0)])]
    for side, at, a, b, holes in walls:
        q = wall(g, side, at)
        rich_wall(q, q.on(dt), a, b, H, holes, rng, pitch=3.34)
        for h in holes:
            portal(q, q.on(dt), h[0], h[1], h[3], depth=0.6, wide=0.6, lamp=RED if side == "-x" else WHITE)
    q = wall(dt, "-x", X)
    q.text("REACTOR", -75, 5.32, 0.34, RED, z=0.66)
    q = wall(dt, "+z", Zb)
    q.text("OVERBRIDGE", 0, 5.82, 0.34, WHITE, z=0.66)
    # banners beside the way up
    bw, bd = wall(g, "+z", Zb), wall(dt, "+z", Zb)
    for x in (-7.6, 7.6):
        bw.box(x - 1.15, x + 1.15, 1.2, 8.3, 0.34, 0.42, STEEL, 0.01, (0.030, 0.032, 0.038), skip="b")
        bw.box(x - 1.3, x + 1.3, 8.2, 8.4, 0.0, 0.55, STEEL, 0.03, CHROME, skip="b")
        bw.box(x - 1.2, x + 1.2, 1.1, 1.25, 0.30, 0.48, STEEL, 0.03, CHROME)
        for e in (-0.95, 0.95):
            bd.panel(x + e - 0.05, x + e + 0.05, 1.3, 8.15, 0.01, STEEL, 0.002, (0.34, 0.03, 0.02), z=0.42)
        bd.g.start()
        bd.sub((x, 5.6, 0.428)).emblem(0, 0, 0.78, STEEL, (0.65, 0.67, 0.70), z=0.0)
    # ceiling: coffers, a light ring over the marking
    c, cd = ceiling(g, H), ceiling(dt, H)
    c.sheet(-X, X, Zb, Za, DARK, 0.42, (), 2.5)
    for z in (-70, -75, -80):
        c.box(-X, X, z - 0.35, z + 0.35, 0, 0.55, PANEL, 0.07, 0.55, skip="blr")
    for x in (-13.3, -6.7, 0, 6.7, 13.3):
        c.box(x - 0.3, x + 0.3, Zb, Za, 0, 0.45, PANEL, 0.06, 0.5, skip="bdu")
    for i, x in enumerate((-16.6, -10, -3.35, 3.35, 10, 16.6)):
        for j, z in enumerate((-82.5, -77.5, -72.5, -67.5)):
            if abs(x) < 5 and -79 < z < -71:
                continue
            if (i + j) % 2:
                c.rim(x - 1.9, x + 1.9, z - 0.45, z + 0.45, 0.18, 0.22, STEEL, IRON, ch=0.04)
                c.panel(x - 1.9, x + 1.9, z - 0.45, z + 0.45, 0.06, WHITE, 0.01)
                for k in (-1, 0, 1):
                    cd.box(x + k * 0.95 - 0.04, x + k * 0.95 + 0.04, z - 0.45, z + 0.45, 0.06, 0.18, STEEL, 0, IRON, skip="b")
            else:
                c.panel(x - 2.5, x + 2.5, z - 1.7, z + 1.7, 0.12, PANEL, tint=0.5)
                c.panel(x - 1.6, x + 1.6, z - 1.0, z + 1.0, 0.12, PALE, tint=0.45, z=0.12)
    r = w.sub((0, H, -75), rx=180)
    r.lathe([(4.2, 0.0), (4.2, 0.9), (3.9, 1.05), (3.5, 1.05), (3.2, 0.9), (3.2, 0.0)], PANEL, n=40, tint=[0.7, 1.0, 1.0, 1.0, 0.7])
    r.lathe([(3.84, 1.07), (3.56, 1.07)], WHITE, n=40)
    r.lathe([(2.0, 0.0), (1.9, 0.7), (0.01, 0.8)], DARK, n=24, tint=0.7)
    r.lathe([(1.5, 0.74), (0.01, 0.84)], CYAN, n=24)
    # pillars
    for i, (x, z) in enumerate(((-8.2, -69.6), (8.2, -69.6), (-8.2, -80.4), (8.2, -80.4), (-15.2, -75.0), (14.0, -69.6))):
        if i == 5:
            continue
        p, pd = w.sub((x, 0, z)), d.sub((x, 0, z))
        oct_ = lambda r: [(r * math.cos(TAU * (k + 0.5) / 8), r * math.sin(TAU * (k + 0.5) / 8)) for k in range(8)]
        p.lathe([(1.25, 0), (1.25, 0.35), (1.1, 0.5), (1.1, 0.95), (0.92, 1.1), (0.92, 6.6), (1.15, 7.0), (1.15, 7.5), (1.45, 8.2), (1.45, H)], [DARK, DARK, PALE, DARK, PANEL, PANEL, PANEL, PANEL, PANEL], n=8,
                tint=[0.5, 0.8, 0.6, 0.8, 0.72, 0.9, 0.9, 0.8, 0.7])
        for k in range(8):
            q = p.sub(ry=45 * k + 22.5)
            e = pd.sub(ry=45 * k + 22.5)
            ap = 0.92 * math.cos(math.pi / 8)
            if k % 2 == 0:
                q.panel(-0.20, 0.20, 1.5, 6.2, 0.05, STEEL, 0.015, BLACK, z=ap)
                e.panel(-0.06, 0.06, 1.7, 3.6, 0.02, WHITE, 0.005, z=ap + 0.05)
                e.panel(-0.06, 0.06, 4.0, 5.9, 0.02, WHITE, 0.005, z=ap + 0.05)
            else:
                q.panel(-0.28, 0.28, 1.3, 2.9, 0.06, PALE, 0.02, 0.75, z=ap)
                q.panel(-0.28, 0.28, 3.0, 6.3, 0.06, PANEL, 0.02, 0.95, z=ap)
    # consoles at the sides, low cover, crates
    for x, z, turn, wd in ((-19.55, -69.5, 90, 3.0), (-19.55, -80.5, 90, 3.0), (-2.0, -65.45, 180, 3.0), (2.4, -65.45, 180, 3.0), (-14.0, -84.55, 0, 3.0), (14.0, -84.55, 0, 3.0)):
        q = w.sub((x, 0, z), ry=turn)
        desk(q, Frame(dt, q.m), wd, rng, high=1.55)
        for e in (-0.75, 0.75):
            chair(q.sub((e, 0, 1.35), ry=rng.uniform(-30, 30)))
    for x, z, t in ((17.6, -67.6, 12), (-17.8, -75.0, 90)):
        crate(w, d, x, z, (2.0, 1.25, 1.3), t, 0.8)
    crate(w, d, 17.7, -67.6, (1.2, 0.8, 0.9), 30, 0.95, AMBER, y=1.28)
    for i, (x, z) in enumerate(((-13, -70), (0, -69), (13, -70), (-13, -80.5), (0, -81.5), (13, -80.5))):
        light("Light_Hall_%d" % (i + 1), x, 7.2, z)


def room_ramp(g, dt, rng):
    L = math.hypot(12, 5)
    up = V((0, 5, -12)).normalized()
    f = frame_of(g, (0, 0, -85), (1, 0, 0), up)
    fd = f.on(dt)
    # walkway: plates with seams
    for i in range(4):
        for j in range(8):
            g.start()
            a, b = -4 + 2 * i, L * j / 8
            k = g.rng.uniform(0.75, 1.1)
            s, h = 0.02, L / 8
            f.face(sorted_quad(a + s, a + 2 - s, b + s, b + h - s, 0), GLOSS, shade(k, (0.045, 0.048, 0.056)))
            o, q = sorted_quad(a, a + 2, b, b + h, 0), sorted_quad(a + s, a + 2 - s, b + s, b + h - s, 0)
            for e in range(4):
                f.face((o[e], o[(e + 1) % 4], q[(e + 1) % 4], q[e]), GLOSS, (0.012, 0.013, 0.015))
    for k in range(17):
        fd.panel(-2.9, 2.9, 0.35 + k * 0.75, 0.43 + k * 0.75, 0.01, STEEL, 0.003, (0.10, 0.105, 0.12))
    for s in (-1, 1):
        f.box(*sorted((s * 3.62, s * 4.0)), 0, L, 0, 0.30, DARK, 0.05, 0.6, skip="bdulr"[:1])
        fd.panel(s * 3.8 - 0.05, s * 3.8 + 0.05, 0.3, L - 0.3, 0.015, WHITE, 0.004, z=0.30)
        # side walls, parallel to the ramp
        q = frame_of(g, (s * 4.0, 0, -85), up * (1 if s < 0 else -1), (0, 1, 0))
        n = V((-s, 0, 0))
        pt = lambda t, h, out=0.0: V((s * 4.0, 5 * t + h, -85 - 12 * t)) + n * out
        for i in range(4):
            t0, t1 = i / 4, (i + 1) / 4
            for h0, h1 in ((0, 1.4), (1.4, 2.8), (2.8, 4.2), (4.2, 5.5)):
                g.start()
                c = [pt(t0, h0), pt(t1, h0), pt(t1, h1), pt(t0, h1)]
                g.face(c if s < 0 else c[::-1], DARK, shade(0.5))

            def plate(a0, a1, h0, h1, dep, mat, tint, z=0.0, gg=g):
                gg.start()
                m = min(0.02, (a1 - a0) * 0.2)
                lo = [pt(a, h, z) for a, h in ((a0, h0), (a1, h0), (a1, h1), (a0, h1))]
                hi = [pt(a, h, z + dep) for a, h in ((a0 + m, h0 + 0.05), (a1 - m, h0 + 0.05), (a1 - m, h1 - 0.05), (a0 + m, h1 - 0.05))]
                fs = [hi] + [(lo[k], lo[(k + 1) % 4], hi[(k + 1) % 4], hi[k]) for k in range(4)]
                for c in fs:
                    gg.face(c if s < 0 else list(c)[::-1], mat, tint_of(tint))
            plate(t0 + 0.02, t1 - 0.02, 0.5, 1.5, 0.08, PANEL, 0.9)
            for k in range(6):
                a = t0 + 0.035 + k * 0.032
                plate(a, a + 0.018, 1.75, 3.3, 0.06, STEEL, BLACK)
                plate(a + 0.003, a + 0.015, 1.85, 3.2, 0.03, WHITE, 1.0, 0.06, dt)
            plate(t0 + 0.02, t1 - 0.02, 3.55, 5.2, 0.10, PANEL, 0.7)
            g.start()
        for i in range(5):
            t = i / 4
            z = -85 - 12 * t
            zz = (z - 0.25, z + 0.25) if 0 < i < 4 else ((z - 0.3, z) if i == 0 else (z, z + 0.3))
            Frame(g).box(*sorted((s * 3.72, s * 4.0)), 5 * t - 0.4, 5 * t + 5.9, *zz, PANEL, 0.05, 0.75, skip="l" if s < 0 else "r")
    top = frame_of(g, (0, 5.5, -85), (1, 0, 0), -up)          # ceiling, 5.5 m above the ramp, looking down
    top.sheet(-4, 4, -L, 0, DARK, 0.45, (), 2)
    for i in range(4):
        a, b = -L * (i + 1) / 4, -L * i / 4
        for s in (-1, 1):
            top.panel(*sorted((s * 1.3, s * 3.6)), a + 0.3, b - 0.3, 0.12, PANEL, tint=0.6)
        top.rim(-0.9, 0.9, a + 0.5, b - 0.5, 0.15, 0.2, STEEL, IRON, ch=0.04)
        top.panel(-0.9, 0.9, a + 0.5, b - 0.5, 0.06, WHITE, 0.01)
    light("Light_Hall_Ramp", 0, 6.6, -91)


# ------------------------------------------------------------------ overbridge

def room_bridge(g, dt, rng):
    X, Za, Zb, F, H = 18.0, -97.0, -125.0, 5.0, 10.0
    w, d = Frame(g).sub((0, F, 0)), Frame(dt).sub((0, F, 0))
    dais = (-3, 3, -119, -113)
    # floors: bright walkway, black crew pits
    pits = [(5.2, 12.4, -112.4, -101.4), (-12.4, -5.2, -112.4, -101.4)]
    cuts_x, cuts_z = [-18, -12.4, -5.2, -3, 3, 5.2, 12.4, 18], [-125, -119, -113, -112, -101.4, -97]
    for x0, x1 in zip(cuts_x, cuts_x[1:]):
        for z0, z1 in zip(cuts_z, cuts_z[1:]):
            if x0 == -3 and z0 in (-119, -113):
                continue
            pit = 5 < abs((x0 + x1) / 2) < 12.4 and z0 == -112
            floor_grid(g, x0, x1, z0, z1, F, 1.4, GLOSS, (0.014, 0.015, 0.018) if pit else (0.055, 0.059, 0.068), vary=0.22, seam=0.025)
    f = deck(dt, F)
    for s in (-1, 1):                                # light edges of the central walkway
        f.face(sorted_quad(s * 4.72 - 0.05, s * 4.72 + 0.05, 97.6, 112.3, 0.007), WHITE)
        f.face(sorted_quad(s * 3.35 - 0.04, s * 3.35 + 0.04, 113.0, 124.2, 0.007), WHITE)
    for k in range(48):
        a, b = TAU * k / 48, TAU * (k + 1) / 48
        f.face([(r * math.cos(q), 106 + r * math.sin(q), 0.007) for r, q in ((2.1, a), (2.22, a), (2.22, b), (2.1, b))], STEEL, (0.45, 0.47, 0.5))
    # walls
    vent = (104.25, 105.75, 0.0, 1.4, 0.0)
    rows = (0.5, 3.1, 3.4, 4.6, 5.0)
    for side, at, a, b, holes in (("+x", -X, 97, 125, [vent]), ("-x", X, -125, -97, []), ("-z", Za, -X, X, [(-4, 4, 0, 5.5, 0)])):
        q = wall(g, side, at, F)
        rich_wall(q, q.on(dt), a, b, H, holes, rng, pitch=3.5, rows=rows, tint=0.85)
        if side != "-z":                            # large situation displays over the consoles
            for k, c in enumerate((-121.25, -114.25, -110.75, -100.25) if side == "-x" else (100.25, 110.75, 114.25, 121.25)):
                s = q.sub((c, 5.3, 0.1))
                s.rim(-1.45, 1.45, 0, 2.2, 0.14, 0.42, PANEL, 0.6, deep=0.1, ch=0.05)
                s.panel(-1.45, 1.45, 0, 2.2, 0.15, STEEL, 0.01, BLACK)
                display(s.on(dt).sub((0, 0, 0.155)), 2.7, 2.0, k + (4 if side == "-x" else 0), rng)
    portal(wall(g, "-z", Za, F), wall(dt, "-z", Za, F), -4, 4, 5.5, depth=0.6, wide=0.6, lamp=WHITE)
    # end wall: the great window
    q = wall(g, "+z", Zb, F)
    e = q.on(dt)
    q.sheet(-X, X, 0, H, DARK, 0.45, [(-15, 15, 1.2, 9.0, 0.55)], 2)
    q.rim(-15, 15, 1.2, 9.0, 0.55, 0.55, PANEL, 0.75, deep=-0.55, ch=0.10)
    q.rim(-14.75, 14.75, 1.42, 8.78, 0.25, 0.22, DARK, 0.55, z=-0.2, deep=-0.5, ch=0.05)
    for x in (-9.0, -3.0 - 1.2, 4.2, 9.0):
        q.prism([(x - 0.16, 1.2), (x + 0.16, 1.2), (x + 0.16, 9.0), (x - 0.16, 9.0)], -0.5, 0.30, PANEL, 0.6)
        e.panel(x - 0.04, x + 0.04, 1.7, 8.5, 0.015, STEEL, 0.004, BLACK, z=0.30)
        for y in (1.2, 8.35):
            q.box(x - 0.42, x + 0.42, y, y + 0.65, -0.5, 0.42, DARK, 0.08, 0.8, skip="b")
    for sx in (-1, 1):                               # braced corners
        for sy, y in ((1, 1.2), (-1, 9.0)):
            tri = [(sx * 15, y), (sx * 15, y + sy * 1.5), (sx * 13.2, y)]
            q.prism(tri if sx * sy > 0 else tri[::-1], -0.45, 0.25, PANEL, 0.65)
        q.box(*sorted((sx * 15.7, sx * 17.9)), 0, H, 0, 0.35, PANEL, 0.08, 0.6, skip="bd")
        for k in range(5):
            greeble_bay(q.sub((0, 0, 0.35)), e.sub((0, 0, 0.35)), *sorted((sx * 15.95, sx * 17.6)), 0.5 + k * 1.85, 2.1 + k * 1.85, rng, CYAN)
    q.box(-15.5, 15.5, 0, 0.62, 0, 0.62, DARK, 0.08, 0.6, skip="bd")          # sill bench with switches
    q.prism([(-15.5, 0.62), (15.5, 0.62), (15.5, 0.70), (-15.5, 0.70)], 0.0, 0.60, STEEL, IRON)
    sl = Frame(g, q.m @ frame_of(g, (0, 0.70, 0.60), (1, 0, 0), (0, 0.42, -0.50)).m)
    for k in range(20):
        sl.panel(-15.0 + k * 1.5, -13.6 + k * 1.5, 0.02, 0.60, 0.04, CONSOLE if k % 2 else STEEL, 0.01, 1.0 if k % 2 else (0.10, 0.105, 0.12), uv=(SLOTS, KEYS)[k % 4 // 2] if k % 2 else None)
    e.panel(-15, 15, 0.36, 0.42, 0.015, WHITE, 0.004, z=0.62)
    # ceiling: stepped, with a ring of light and beams running to the window
    c, cd = ceiling(g, F + H), ceiling(dt, F + H)
    c.sheet(-X, X, Zb, Za, DARK, 0.38, (), 2.6)
    for s in (-1, 1):
        c.box(*sorted((s * 14.2, s * X)), Zb, Za, 0, 1.0, PANEL, 0.12, 0.55, skip="bduu")
        c.sub((0, 0, 1.0)).panel(*sorted((s * 14.7, s * 17.3)), Zb + 0.5, Za - 0.5, 0.06, PALE, 0.03, 0.45)
        side = wall(g, "-x" if s < 0 else "+x", s * 14.2, F + H)
        q2 = side.sub((0, 0, 0))
        q2.panel(*((-124.5, -97.5) if s < 0 else (97.5, 124.5)), -0.72, -0.56, 0.03, WHITE, 0.005)
        for x in (4.6, 9.4):
            c.box(s * x - 0.35, s * x + 0.35, Zb, Za, 0, 0.75, PANEL, 0.08, 0.6, skip="bdu")
            cd.panel(s * x - 0.05, s * x + 0.05, Zb + 0.5, Za - 0.5, 0.015, STEEL, 0.004, BLACK, z=0.75)
    for z in (-121.5, -114.5, -97.9):
        c.box(-14.2, 14.2, z - 0.35, z + 0.35, 0, 0.6, PANEL, 0.08, 0.5, skip="blr")
    for x0, x1 in ((-13.6, -10.2), (-8.6, -5.4), (-3.6, 3.6), (5.4, 8.6), (10.2, 13.6)):
        for z0, z1 in ((-120.8, -115.2), (-113.8, -107.0), (-105.0, -98.6)):
            m = (z0 + z1) / 2
            if x0 == -3.6 and z0 != -120.8:
                continue
            if x0 in (-8.6, 5.4):
                c.rim(x0 + 0.5, x1 - 0.5, z0 + 0.5, z1 - 0.5, 0.2, 0.25, STEEL, IRON, ch=0.05)
                c.panel(x0 + 0.5, x1 - 0.5, z0 + 0.5, z1 - 0.5, 0.06, WHITE, 0.01)
                for k in range(1, 6):
                    zz = z0 + 0.5 + (z1 - z0 - 1) * k / 6
                    cd.box(x0 + 0.5, x1 - 0.5, zz - 0.06, zz + 0.06, 0.06, 0.2, STEEL, 0, IRON, skip="b")
            else:
                c.panel(x0, x1, z0, z1, 0.14, PANEL, tint=0.5)
                c.panel(x0 + 0.5, x1 - 0.5, z0 + 0.8, z1 - 0.8, 0.12, PALE, tint=0.42, z=0.14)
    r = w.sub((0, H, -106), rx=180)                   # crown over the holo table
    r.lathe([(4.1, 0), (4.1, 0.9), (3.8, 1.15), (3.2, 1.15), (2.9, 0.95), (2.9, 0)], PANEL, n=40, tint=[0.6, 0.9, 1.0, 0.9, 0.6])
    r.lathe([(3.72, 1.17), (3.30, 1.17)], WHITE, n=40)
    r.lathe([(1.3, 0), (1.2, 1.3), (0.7, 1.6), (0.01, 1.6)], DARK, n=20, tint=0.8)
    r.lathe([(0.62, 1.62), (0.01, 1.66)], CYAN, n=20)
    # crew pits: low walls with gaps, two rows of desks each, chairs between
    for x0, x1, z0, z1 in pits:
        m = (x0 + x1) / 2
        for xx in (x0, x1):
            lowwall(w, d, (xx, z0), (xx, z1))
        for zz in (z0, z1):
            lowwall(w, d, (x0, zz), (m - 1.1, zz))
            lowwall(w, d, (m + 1.1, zz), (x1, zz))
        for k in range(3):
            z = -103.6 - 3.3 * k
            for xx, turn in ((x0 + 0.12, 90), (x1 - 0.12, -90)):
                q = w.sub((xx, 0, z), ry=turn)
                desk(q, Frame(dt, q.m), 2.9, rng, hutch=False)
                for t in (-0.7, 0.7):
                    if rng.random() < 0.8:
                        chair(q.sub((t, 0, 1.42), ry=rng.uniform(-25, 25)))
        f.emblem(m, 106.9, 0.8, STEEL, (0.10, 0.105, 0.12), z=0.007)
    # desks along the side walls; gaps of at least 1.6 m, and the air vent stays free
    for s, zs in ((-1, (-99.9, -109.6, -113.0, -117.6)), (1, (-99.9, -103.3, -108.6, -112.0, -117.2))):
        for z in zs:
            q = w.sub((s * 17.68, 0, z), ry=-90 * s)
            desk(q, Frame(dt, q.m), 3.0, rng, high=1.6)
            for t in (-0.75, 0.75):
                chair(q.sub((t, 0, 1.42), ry=rng.uniform(-20, 20)))
    # holo table
    t, td = w.sub((0, 0, -106)), d.sub((0, 0, -106))
    t.lathe([(1.05, 0), (1.05, 0.10), (0.82, 0.18), (0.72, 0.62), (1.25, 0.80), (1.32, 0.84), (1.32, 0.95), (1.22, 0.99), (1.12, 0.99), (1.08, 0.94)], [DARK, DARK, PALE, DARK, STEEL, STEEL, STEEL, STEEL, STEEL], n=24,
            tint=[0.5, 0.7, 0.6, 0.7, CHROME, CHROME, CHROME, CHROME, IRON])
    t.lathe([(1.08, 0.94), (0.01, 0.94)], CYAN, n=24)
    for k in range(8):
        q = t.sub(ry=45 * k)
        q.box(-0.06, 0.06, 0.1, 0.8, 0.7, 0.95, STEEL, 0.02, IRON, skip="d")
        q.sub((0, 0.885, 1.30)).panel(-0.22, 0.22, -0.09, 0.05, 0.02, CONSOLE, 0.005, uv=KEYS)
    h = td.sub((0, 1.95, 0))
    for k in range(4):                                # hologram of a planet with a moon that is no moon
        h.sub(ry=45 * k).torus((0, 0, 0), 0.62, 0.006, CYAN, n=32, k=3, rx=90)
    for y in (-0.36, 0.0, 0.36):
        h.torus((0, y, 0), math.sqrt(0.62 ** 2 - y * y), 0.006, CYAN, n=32, k=3)
    h.torus((0, 0, 0), 0.95, 0.005, AMBER, n=36, k=3, rx=14)
    h.lathe([(0.01, 0.17), (0.07, 0.22), (0.10, 0.29), (0.07, 0.36), (0.01, 0.41)], AMBER, (0.9, -0.1, 0.25), n=10)
    # helm dais with the slope at its back
    x0, x1, z0, z1 = dais
    dk = deck(g, F + 0.5)
    floor_grid(g, x0, x1, z0, z1, F + 0.5, 1.5, GLOSS, (0.07, 0.074, 0.085), vary=0.2)
    sl = frame_of(g, (0, F, z1 + 1.0), (1, 0, 0), (0, 0.5, -1.0))
    sl.sheet(x0, x1, 0, math.hypot(1, 0.5), GLOSS, (0.05, 0.054, 0.062), (), 1.5)
    for s in (-1, 1):
        q = wall(g, "+x" if s > 0 else "-x", s * 3.0, F)
        a, b = (113, 119) if s > 0 else (-119, -113)
        q.sheet(a, b, 0, 0.5, DARK, 0.6, (), 1.5)
        q.on(dt).panel(a + 0.1, b - 0.1, 0.36, 0.42, 0.015, WHITE, 0.004)
        g.start()
        tri = [(s * 3.0, F, z1 + 1.0), (s * 3.0, F, z1), (s * 3.0, F + 0.5, z1)]
        g.face(tri if s > 0 else tri[::-1], DARK, shade(0.6))
    wall(g, "-z", z0, F).sheet(-3, 3, 0, 0.5, DARK, 0.6, (), 1.5)
    wall(dt, "-z", z0, F).panel(-2.9, 2.9, 0.36, 0.42, 0.015, WHITE, 0.004)
    for k in range(4):
        sl.on(dt).panel(-2.8, 2.8, 0.18 + k * 0.25, 0.23 + k * 0.25, 0.008, STEEL, 0.002, YELLOW if k == 3 else (0.16, 0.17, 0.19))
    helm_console(w.sub((0, 0.5, -118.0)), d.sub((0, 0.5, -118.0)), rng)
    for i, (x, y, z) in enumerate(((-11, 11.5, -102), (11, 11.5, -102), (0, 11.0, -106), (-11, 11.5, -112), (11, 11.5, -112), (0, 11.5, -118.5))):
        light("Light_Bridge_%d" % (i + 1), x, y, z)


def display(f, w, h, kind, rng):
    """Situation picture of thin light lines: station plan, star chart or read-outs."""
    a = w / 2
    line = lambda x0, x1, y0, y1, m=CYAN: f.panel(x0, x1, y0, y1, 0.006, m, 0.001)
    if kind % 4 == 0:
        for r in (0.34, 0.62, 0.88):
            f.sub((-0.3, h / 2, 0.0), rx=90).torus((0, 0, 0), r * h / 2, 0.008, CYAN if r > 0.4 else RED, n=28, k=3)
        line(-0.3 - h * 0.44, -0.3 + h * 0.44, h / 2 - 0.02, h / 2 + 0.02)
        for k in range(8):
            line(a - 0.65, a - 0.65 + rng.uniform(0.15, 0.55), 0.2 + k * 0.21, 0.25 + k * 0.21, rng.choice((CYAN, CYAN, AMBER)))
    elif kind % 4 == 1:
        for k in range(18):
            x = -a + 0.12 + k * (w - 0.24) / 18
            line(x, x + 0.08, 0.12, 0.2 + rng.random() * (h - 0.7), rng.choice((CYAN, CYAN, CYAN, AMBER, RED)))
        line(-a + 0.1, a - 0.1, h - 0.22, h - 0.17, WHITE)
    elif kind % 4 == 2:
        for k in range(6):
            line(-a + 0.1, a - 0.1, 0.12 + k * 0.34, 0.13 + k * 0.34)
            line(-a + 0.1 + k * 0.5, -a + 0.11 + k * 0.5, 0.12, h - 0.18)
        for k in range(7):
            x, y = rng.uniform(-a + 0.3, a - 0.3), rng.uniform(0.3, h - 0.4)
            line(x - 0.05, x + 0.05, y - 0.05, y + 0.05, rng.choice((RED, AMBER, WHITE)))
    else:
        for c in range(3):
            for k in range(9):
                x = -a + 0.15 + c * (w - 0.2) / 3
                line(x, x + rng.uniform(0.15, 0.7), 0.15 + k * 0.2, 0.21 + k * 0.2, rng.choice((CYAN, CYAN, CYAN, WHITE, AMBER)))


def lowwall(w, d, p, q, h=0.95):
    ln = math.hypot(q[0] - p[0], q[1] - p[1])
    f = frame_of(w.g, w.m @ V(((p[0] + q[0]) / 2, 0, (p[1] + q[1]) / 2)), V((q[0] - p[0], 0, q[1] - p[1])), (0, 1, 0))
    e = Frame(d.g, f.m)
    a = ln / 2
    f.box(-a, a, 0, h - 0.1, -0.10, 0.10, DARK, 0.0, 0.55, skip="du")
    f.box(-a - 0.14, a + 0.14, h - 0.12, h, -0.17, 0.17, PANEL, 0.04, 0.95)
    f.box(-a - 0.12, a + 0.12, 0, 0.16, -0.15, 0.15, STEEL, 0.03, IRON, skip="d")
    n = max(1, round(ln / 1.9))
    for s in (0, 180):
        g, k = f.sub(ry=s), e.sub(ry=s)
        k.panel(-a + 0.05, a - 0.05, h - 0.20, h - 0.16, 0.02, WHITE, 0.003, z=0.10)
        for i in range(n):
            x0, x1 = -a + ln * i / n, -a + ln * (i + 1) / n
            g.panel(x0 + 0.06, x1 - 0.06, 0.22, h - 0.26, 0.04, PANEL if i % 2 else PALE, 0.02, 0.75 if i % 2 else 0.5, z=0.10)


def helm_console(w, d, rng):
    """Crescent shaped helm, 1.0 m high: the pilot sits behind it (+z) and looks over it at the window."""
    for s, x, turn in ((0, 0.0, 0), (-1, -1.35, 24), (1, 1.35, -24)):
        q = w.sub((x, 0, 0.16 if s else -0.05), ry=turn)
        e = Frame(d.g, q.m)
        a = 0.72 if s else 0.78
        q.box(-a, a, 0, 0.14, -0.42, 0.30, STEEL, 0.03, IRON, skip="d")
        q.box(-a + 0.06, a - 0.06, 0.14, 0.72, -0.34, 0.16, DARK, 0.05, 0.75, skip="d")
        q.panel(-a + 0.2, a - 0.2, 0.24, 0.62, 0.03, PALE, 0.01, 0.6, z=0.16)
        b = q.sub(ry=180)
        b.panel(-a + 0.15, a - 0.15, 0.22, 0.66, 0.04, PANEL, 0.02, 0.8, z=0.34)
        Frame(d.g, b.m).panel(-a + 0.3, a - 0.3, 0.42, 0.47, 0.015, WHITE, 0.003, z=0.38)
        side = Frame(w.g, q.m @ Matrix(((0, 0, -1, 0), (0, 1, 0, 0), (1, 0, 0, 0), (0, 0, 0, 1))))
        side.prism([(-0.48, 0.70), (0.44, 0.70), (0.46, 0.76), (-0.30, 1.00), (-0.48, 1.00)], -a, a, STEEL, (0.085, 0.09, 0.105))
        sl = Frame(w.g, q.m @ frame_of(w.g, (0, 0.76, 0.46), (1, 0, 0), (0, 0.24, -0.76)).m)
        regs = (SCREEN, KEYS, GAUGES) if s == 0 else (KEYS, SLOTS)
        for i, r in enumerate(regs):
            x0, x1 = -a + 2 * a * i / len(regs), -a + 2 * a * (i + 1) / len(regs)
            sl.panel(x0 + 0.04, x1 - 0.04, 0.24, 0.74, 0.015, CONSOLE, 0.005, uv=r)
            for k in range(4):
                sl.on(d.g).panel(x0 + 0.08 + k * 0.10, x0 + 0.14 + k * 0.10, 0.10, 0.16, 0.03, rng.choice((RED, AMBER, WHITE, CYAN)), 0.008)
    for s in (-1, 1):                                # control yokes
        w.cyl((s * 0.28, 0.82, 0.34), (s * 0.28, 0.98, 0.46), 0.022, STEEL, n=8, tint=CHROME)
        w.cyl((s * 0.28 - 0.07, 0.99, 0.465), (s * 0.28 + 0.07, 0.99, 0.465), 0.026, STEEL, n=8, tint=RUBBER)


# ------------------------------------------------------------------ reactor

def room_reactor_corridor(g, dt, rng):
    X0, X1, Zn, Zf = 20.0, 44.2, -78.0, -72.0
    w, d = Frame(g), Frame(dt)
    floor_grid(g, X0, X1, Zn, Zf, 0, 1.5, GLOSS, (0.020, 0.020, 0.023), vary=0.25, seam=0.02)
    f = deck(dt)
    for z in (74.99 - 2.55, 74.99 + 2.57):
        f.face(sorted_quad(20.3, 44.0, z - 0.035, z + 0.035, 0.007), RED)
    xs = [X0 + (X1 - X0) * k / 7 for k in range(8)]
    for side, at in (("+z", Zn), ("-z", Zf)):
        q = wall(g, side, at)
        e = q.on(dt)
        sg = 1 if side == "+z" else -1
        q.sheet(*sorted((sg * X0, sg * X1)), 0, 5, DARK, 0.40, (), 1.8)
        for i, (a, b) in enumerate(zip(xs, xs[1:])):
            m, hw = sg * (a + b) / 2, (b - a) / 2 - 0.30
            q.box(m - hw - 0.1, m + hw + 0.1, 0, 0.4, 0, 0.18, DARK, 0.04, 0.35, skip="bdlr")
            if i % 2 == 0:
                light_slots(q, e, m, 0.7, 2.9, 6, 0.38, RED, 0.10)
            else:
                q.panel(m - hw, m + 0.1, 0.5, 3.0, 0.09, PANEL, 0.05, 0.55)
                greeble_bay(q, e, m + 0.25, m + hw - 0.05, 0.6, 2.95, rng, RED)
            q.panel(m - hw, m + hw, 3.15, 3.55, 0.14, DARK, 0.06, 0.6)
            q.panel(m - hw, m + hw, 3.65, 4.7, 0.09, PALE, 0.05, 0.38)
            for k, (y, z, r, t) in enumerate(((4.15, 0.24, 0.12, OXIDE), (3.85, 0.20, 0.07, CHROME), (4.45, 0.18, 0.06, IRON))):
                e.cyl((m - hw - 0.3, y, z), (m + hw + 0.3, y, z), r, STEEL, n=8, tint=t, caps=False)
        for x in xs[1:-1]:
            c = sg * x
            q.box(c - 0.24, c + 0.24, 0, 5, 0, 0.40, PANEL, 0.06, 0.45, skip="bdu")
            e.panel(c - 0.04, c + 0.04, 1.0, 3.6, 0.02, RED, 0.005, z=0.40)
            q.box(c - 0.30, c + 0.30, 0, 0.5, 0, 0.50, STEEL, 0.05, IRON, skip="bd")
    c, cd = ceiling(g, 5), ceiling(dt, 5)
    c.sheet(X0, X1, Zn, Zf, DARK, 0.35, (), 1.8)
    for i, (a, b) in enumerate(zip(xs, xs[1:])):
        m = (a + b) / 2
        c.panel(a + 0.4, b - 0.4, Zn + 0.5, -75.6, 0.10, PANEL, 0.05, 0.4)
        c.panel(a + 0.4, b - 0.4, -74.4, Zf - 0.5, 0.10, PALE, 0.05, 0.32)
        c.lamp(m - 0.9, m + 0.9, -75.12, -74.88, RED if i % 2 else AMBER, 0.08, 0.08)
        if 0 < i:
            c.box(a - 0.24, a + 0.24, Zn, Zf, 0, 0.40, PANEL, 0.06, 0.40, skip="bdu")
    q = wall(g, "-x", 44.16)
    for i, x in enumerate((26.0, 34.0, 41.0)):
        light("Light_ReactorCorridor_%d" % (i + 1), x, 4.0, -75)


def room_reactor(g, dt, core, rng):
    C, R0, Y0, Y1 = (72.0, 0.0, -75.0), 28.0, -45.0, 45.0
    w, d = Frame(g).sub(C), Frame(dt).sub(C)
    half = math.degrees(math.asin(3.0 / R0))
    # the opening lies at 270 degrees (towards -x); the wall is a ring of flat segments, seen from inside
    n = 30
    first, last = -90 + half, 270 - half
    angs = [first + (last - first) * k / n for k in range(n + 1)]
    ys = [Y0 + 5 * k for k in range(19)]
    P = lambda a, y, r=R0: (r * math.sin(math.radians(a)), y, r * math.cos(math.radians(a)))

    def fog(y):                        # deep below, everything drowns in blue haze
        k = min(1.0, max(0.0, (y - Y0) / 40.0))
        return (0.10 + 0.45 * k, 0.20 + 0.36 * k, 0.28 + 0.30 * k)
    g.start()
    for a, b in list(zip(angs, angs[1:])) + [(270 - half, 270 + half)]:
        door = a == 270 - half
        for y0, y1 in zip(ys, ys[1:]):
            if door and y0 == 0:
                continue
            m = (y0 + y1) / 2
            w.face((P(b, y0), P(a, y0), P(a, y1), P(b, y1)), DARK, fog(m))
    seg = (last - first) / n
    wide = 2 * R0 * math.sin(math.radians(seg / 2))
    apo = R0 * math.cos(math.radians(seg / 2))
    for k in range(n):
        a = first + seg * (k + 0.5)
        q = w.sub(P(a, 0, apo), ry=a + 180)
        e = Frame(dt, q.m)
        for i, (y0, y1) in enumerate(zip(ys, ys[1:])):
            near = -15 <= y0 < 15
            t = fog((y0 + y1) / 2)
            band = i in (2, 5, 8, 11, 14, 17)
            if not near and not band:
                if i % 3 == 0:
                    q.panel(-wide / 2 + 0.55, wide / 2 - 0.55, y0 + 0.25, y1 + 4.75, 0.35, (PANEL, DARK, PALE)[(k + i // 3) % 3], 0.14, shade((1.0, 1.2, 0.75)[(k + i // 3) % 3], t))
                continue
            if band:                                                     # rings of light
                q.panel(-wide / 2 + 0.3, wide / 2 - 0.3, y0 + 0.5, y0 + 1.3, 0.5, STEEL, 0.15, shade(0.35, t))
                q.panel(-wide / 2 + 0.3, wide / 2 - 0.3, y1 - 1.3, y1 - 0.5, 0.5, STEEL, 0.15, shade(0.35, t))
                q.panel(-wide / 2 + 0.55, wide / 2 - 0.55, y0 + 1.7, y1 - 1.7, 0.12, AMBER if i in (5, 11, 17) else WHITE, 0.03)
            elif (k + i) % 3 == 0 and near:
                q.panel(-wide / 2 + 0.55, wide / 2 - 0.55, y0 + 0.25, y1 - 0.25, 0.25, PALE, 0.1, shade(0.75, t))
                q.panel(-wide / 2 + 0.9, 0.2, y0 + 0.8, y1 - 0.9, 0.18, PANEL, 0.06, t, z=0.25)
                q.panel(0.4, wide / 2 - 0.9, y0 + 1.4, y1 - 2.0, 0.30, DARK, 0.06, t, z=0.25)
                e.panel(0.5, 0.9, y1 - 1.7, y1 - 1.3, 0.04, RED, 0.01, z=0.25)
            elif (k + i) % 3 == 1:
                q.panel(-wide / 2 + 0.55, wide / 2 - 0.55, y0 + 0.25, y1 - 0.25, 0.35, PANEL, 0.14, t)
                if near:
                    for j in range(4):
                        e.box(-wide / 2 + 1.0, wide / 2 - 1.0, y0 + 1.0 + j * 0.8, y0 + 1.35 + j * 0.8, 0.3, 0.5, STEEL, 0, shade(0.25, t), skip="blr")
            else:
                q.panel(-wide / 2 + 0.55, wide / 2 - 0.55, y0 + 0.25, y0 + 2.7, 0.2, DARK, 0.08, shade(1.2, t))
                q.panel(-wide / 2 + 0.55, wide / 2 - 0.55, y0 + 2.95, y1 - 0.25, 0.35, PALE, 0.14, shade(0.7, t))
    for k in range(n + 1):                                               # ribs
        a = first + seg * k
        big = k % 3 == 0
        q = w.sub(P(a, 0), ry=a + 180)
        hw, dep = (0.55, 1.5) if big else (0.28, 0.75)
        if k in (0, n):
            hw, dep = 0.55, 0.9
            q = q.sub((0.56 if k else -0.56, 0, 0))      # jambs beside the opening, not in it
        for y0, y1 in ((Y0, -30), (-30, -15), (-15, 0), (0, 15), (15, 30), (30, Y1)):
            q.box(-hw, hw, y0, y1, -0.3, dep, PANEL if big else DARK, 0.08, shade(0.85, fog((y0 + y1) / 2)), skip="bdu")
    for y, r in ((-27.5, 0.55), (-12.5, 0.4), (10.0, 0.5), (25.0, 0.6), (38.0, 0.5)):     # coolant mains round the shaft
        t = fog(y)
        d.lathe([(26.0 + r * math.cos(u), y + r * math.sin(u)) for u in (TAU * i / 6 for i in range(6))][::1], STEEL, n=36, tint=shade(0.45, t), close=True)
    # closed ends: haze below, machinery above
    w.lathe([(28.5, Y0), (20, Y0), (9, Y0), (0.01, Y0)], HAZE, n=36)
    w.lathe([(0.01, Y1), (8, Y1), (18, Y1), (28.5, Y1)], DARK, n=36, tint=0.4)
    for r0, r1, dep in ((26, 22, 2.0), (17, 13, 3.0), (10, 7.0, 2.5)):
        w.lathe([(r1, Y1), (r1, Y1 - dep), (r0, Y1 - dep), (r0, Y1)], PANEL, n=36, tint=0.45)
        w.lathe([((r0 + r1) / 2 - 0.3, Y1 - dep - 0.03), ((r0 + r1) / 2 + 0.3, Y1 - dep - 0.03)], WHITE, n=36)
    # core cage: eight masts and rings
    for k in range(8):
        q = w.sub(ry=45 * k + 22.5)
        for y0, y1 in ((Y0, -15), (-15, 15), (15, Y1)):
            q.box(-0.22, 0.22, y0, y1, 4.75, 5.35, STEEL, 0.05, shade(0.5, fog((y0 + y1) / 2)), skip="du")
    for y in range(-39, 45, 6):
        t = shade(0.55, fog(y))
        w.lathe([(5.5, y - 0.35), (5.5, y + 0.35), (4.6, y + 0.35), (4.6, y - 0.35)], STEEL, n=16, tint=t, close=True)
        if y % 4 == 1 or y in (-3, 3):
            for k in range(8):
                e = d.sub(ry=45 * k + 22.5)
                e.box(-0.3, 0.3, y - 0.5, y + 0.5, 5.3, 5.7, DARK, 0.06, 0.8, skip="b")
                e.panel(-0.08, 0.08, y - 0.25, y + 0.25, 0.02, RED, 0.005, z=5.7)
    # core
    cf = Frame(core).sub(C)
    hs = [Y0]
    while hs[-1] < Y1:
        hs.append(min(Y1, hs[-1] + 5.0))
    cf.lathe([(4.0 if i % 2 == 0 else 3.75, y) for i, y in enumerate(hs)], CORE, n=24)
    # ring platform and catwalk
    zc = 2.5
    a_in = math.degrees(math.asin(zc / 13.0))
    ra = [270 + a_in + (360 - 2 * a_in) * k / 46 for k in range(47)]
    near_x = 13.0 * math.cos(math.radians(a_in))
    for i, (a, b) in enumerate(list(zip(ra, ra[1:])) + [(270 - a_in, 270 + a_in)]):
        for r0, r1, t, m in ((7.0, 7.35, (0.30, 0.19, 0.02), STEEL), (7.35, 10.0, (0.050, 0.054, 0.062), GLOSS), (10.0, 12.65, (0.042, 0.045, 0.052), GLOSS), (12.65, 13.0, (0.10, 0.105, 0.12), STEEL)):
            g.start()
            k = g.rng.uniform(0.8, 1.15)
            w.face((P(a, 0, r1), P(b, 0, r1), P(b, 0, r0), P(a, 0, r0)), m, shade(k, t))
            w.face((P(a, -0.5, r0), P(b, -0.5, r0), P(b, -0.5, r1), P(a, -0.5, r1)), DARK, shade(0.45))
        w.face((P(a, -0.5, 13.0), P(b, -0.5, 13.0), P(b, 0, 13.0), P(a, 0, 13.0)), PANEL, shade(0.7))
        w.face((P(b, -0.5, 7.0), P(a, -0.5, 7.0), P(a, 0, 7.0), P(b, 0, 7.0)), PANEL, shade(0.7))
        if i % 2 == 0 and i < 46:
            d.face((P(a + 1, 0.008, 9.95), P(b - 1, 0.008, 9.95), P(b - 1, 0.008, 9.85), P(a + 1, 0.008, 9.85)), AMBER)
    flat = lambda a, r: (r * math.sin(math.radians(a)), r * math.cos(math.radians(a)))
    railing(w, d, [flat(a, 12.93) for a in ra[::2]], 1.1, AMBER)
    railing(w, d, [flat(360 * k / 20, 7.07) for k in range(20)], 1.1, RED, closed=True)
    xe = C[0] - near_x                                                    # the catwalk ends on the ring's edge
    o, od = Frame(g), Frame(dt)
    floor_grid(g, 44.16, xe, -77.5, -72.5, 0, 1.25, GLOSS, (0.050, 0.054, 0.062), vary=0.25, seam=0.03)
    g.start()
    o.box(44.0, xe, -0.5, -0.002, -77.5, -72.5, PANEL, 0.0, 0.6, skip="ulr")
    for z in (-77.45, -72.55):
        railing(o, od, [(44.35, z), (xe + 0.03, z)], 1.1, AMBER)
        od.cyl((44.2, -0.75, z), (xe + 0.3, -0.75, z), 0.14, STEEL, n=8, tint=OXIDE)
    for z0, z1 in ((-78.0, -77.5), (-72.5, -72.0)):                        # sills beside the catwalk
        o.box(43.9, 44.75, -0.5, 0.0, z0 - 0.2 if z0 == -78 else z0, z1 if z0 == -78 else z1 + 0.2, PANEL, 0.0, 0.6, skip="l")
        o.box(44.1, 44.45, 0.0, 1.1, z0 - 0.2 if z0 == -78 else z0 - 0.02, z1 + 0.02 if z0 == -78 else z1 + 0.2, STEEL, 0.03, IRON, skip="d")
    # truss under the catwalk, arms under the ring
    for z in (-76.9, -73.1):
        o.box(44.2, xe + 1, -2.7, -2.4, z - 0.12, z + 0.12, STEEL, 0.03, IRON, skip="lr")
        for k in range(6):
            x = 44.6 + k * 2.5
            o.box(x - 0.1, x + 0.1, -2.5, -0.5, z - 0.1, z + 0.1, STEEL, 0.02, IRON, skip="du")
            o.cyl((x, -2.5, z), (x + 2.5, -0.5, z), 0.09, STEEL, n=6, tint=IRON, caps=False)
    for k in range(8):
        q = w.sub(ry=45 * k + 22.5)
        q.box(-0.25, 0.25, -1.1, -0.5, 5.2, 12.9, STEEL, 0.06, (0.20, 0.21, 0.24))
        y0, r0, y1, r1 = -9.0, 27.2, -1.0, 12.5
        e = q.sub((0, (y0 + y1) / 2, (r0 + r1) / 2), rx=-math.degrees(math.atan2(y1 - y0, r1 - r0)))
        h = math.hypot(y1 - y0, r1 - r0) / 2
        e.box(-0.35, 0.35, -0.45, 0.45, -h, h, STEEL, 0.08, (0.15, 0.16, 0.18))
        q.box(-1.0, 1.0, -10.4, -8.0, 26.0, 28.3, PANEL, 0.15, 0.6)
    # control posts on the ring, back against the outer rail; the regulators of the game stand elsewhere
    for a in (0, 180):
        q = w.sub((*[flat(a, 12.75)[0], 0, flat(a, 12.75)[1]],), ry=a + 180)
        desk(q, Frame(dt, q.m), 1.8, rng, high=1.45)
    for i, a in enumerate((30, 150, 90)):
        x, z = flat(a, 11.0)
        light("Light_Reactor_%d" % (i + 1), C[0] + x, 5.0, C[2] + z)
    light("Light_Reactor_4", 52.0, 5.0, -75.0)
    light("Light_Reactor_5", 72.0 - 12, -18.0, -75.0)


# ------------------------------------------------------------------ air pipe

def pipe_stations():
    """(left, right, floor) of the duct, from the bay to the bridge; outer corners are mitred."""
    L, out = lambda z: 0.0 if z > -68 else min(5.0, 5.0 * (-68 - z) / 30.0), []
    for x in (-22.0, -23.5, -25.0):
        out.append(((x, -14.25), (x, -15.75), 0.0))
    out += [((-26.25, -14.25), (-26.25, -15.75), 0.0), ((-27.1, -14.25), (-26.25, -15.75), 0.0), ((-27.75, -14.9), (-26.25, -15.75), 0.0)]
    z = -15.75
    while z > -104.25:
        out.append(((-27.75, z), (-26.25, z), L(z)))
        nxt = z - 1.5
        for stop in (-49.85, -50.15, -68.0, -98.0, -104.25):
            if z > stop > nxt - 0.4:
                nxt = stop
                break
        z = nxt
    out += [((-27.75, -105.1), (-26.25, -104.25), 5.0), ((-27.1, -105.75), (-26.25, -104.25), 5.0)]
    for x in (-26.25, -25.0, -23.5, -22.0, -20.5, -19.25, -18.0):
        out.append(((x, -105.75), (x, -104.25), 5.0))
    return out


def room_pipe(g, dt, rng):
    H = 1.4
    st = pipe_stations()
    steel = (0.78, 0.80, 0.84)
    for i, ((l0, r0, y0), (l1, r1, y1)) in enumerate(zip(st, st[1:])):
        g.start()
        p = lambda q, y: (q[0], y, q[1])
        dust = rng.uniform(0.75, 1.1)
        t = shade(dust, steel)
        low = shade(dust * 0.72, (0.72, 0.64, 0.54))
        mid = 0.45
        g.face((p(l0, y0), p(r0, y0), p(r1, y1), p(l1, y1)), DARK, low)                                    # floor
        g.face((p(l1, y1 + H), p(r1, y1 + H), p(r0, y0 + H), p(l0, y0 + H)), PANEL, shade(0.7, t))           # roof
        for a, b, flip in ((l0, l1, False), (r0, r1, True)):
            if (V(a) - V(b)).length < 1e-4:
                continue
            for h0, h1, c in ((0, mid, shade(0.85, t)), (mid, H, t)):
                f = [p(a, y0 + h0), p(b, y1 + h0), p(b, y1 + h1), p(a, y0 + h1)]
                g.face(f[::-1] if flip else f, DARK if h0 == 0 else PANEL, c if h0 == 0 else shade(0.85, c))
    # seams with rivets, at most 4 cm proud; the floor only gets a flat strip
    for k, ((l, r, y), nxt) in enumerate(zip(st[1:-1], st[2:])):
        ln = (V(l) - V(r)).length
        if abs(ln - 1.5) > 0.02 or abs(l[1] + 50) < 0.5 and l[0] < -27:
            continue
        if min(abs(l[1] + 14.25), abs(l[1] + 105.75)) < 0.01 and abs(l[0] + 26.25) < 0.3 or abs(r[0] + 26.25) < 0.01 and min(abs(r[1] + 15.75), abs(r[1] + 104.25)) < 0.3:
            continue
        along = V((l[1] - r[1], 0, r[0] - l[0])).normalized() * -1
        u = V((r[0] - l[0], 0, r[1] - l[1])).normalized()
        f = frame_of(g, ((l[0] + r[0]) / 2, y, (l[1] + r[1]) / 2), u, (0, 1, 0))
        d = f.on(dt)
        if k % 2 == 0:
            for s in (-1, 1):
                f.box(*sorted((s * 0.71, s * 0.75)), 0, H, -0.05, 0.05, STEEL, 0.012, CHROME, skip="du" + ("r" if s > 0 else "l"))
                for h in (0.2, 0.55, 0.9, 1.25):
                    for z in (-0.13, 0.13):
                        d.box(*sorted((s * 0.735, s * 0.75)), h - 0.016, h + 0.016, z - 0.016, z + 0.016, STEEL, 0, CHROME, skip="du" + ("r" if s > 0 else "l"))
            f.box(-0.71, 0.71, H - 0.04, H + 0.02, -0.05, 0.05, STEEL, 0.012, CHROME, skip="lr")
            d.face(((-0.75, 0.004, 0.05), (0.75, 0.004, 0.05), (0.75, 0.004, -0.05), (-0.75, 0.004, -0.05)), STEEL, (0.09, 0.09, 0.095))
    # slits towards the corridor, cables and drifts of dust
    w = wall(g, "-x", -26.25)
    d = w.on(dt)
    for z in [-28.5 - 3 * k for k in range(13)]:
        if abs(z + 50) < 1.2:
            continue
        w.rim(z - 0.42, z + 0.42, 0.50, 0.86, 0.03, 0.02, STEEL, IRON, ch=0.006)
        for k in range(3):
            d.panel(z - 0.38, z + 0.38, 0.53 + k * 0.12, 0.56 + k * 0.12, 0.006, WHITE, 0.001)
            d.box(z - 0.40, z + 0.40, 0.575 + k * 0.12, 0.60 + k * 0.12, 0, 0.03, STEEL, 0, IRON, skip="blr")
    for z in [-19.5 - 6 * k for k in range(8)]:          # work lamps in flat cages under the roof
        c = ceiling(dt, H)
        c.panel(-27.14, -26.86, z - 0.20, z + 0.20, 0.035, STEEL, 0.01, IRON)
        c.panel(-27.07, -26.93, z - 0.14, z + 0.14, 0.005, AMBER, 0.001, z=0.036)
        for k in (-0.06, 0.06):
            c.box(-27.09, -26.91, z + k - 0.008, z + k + 0.008, 0.036, 0.048, STEEL, 0, IRON, skip="b")
    for y, x, r, t in ((1.30, -27.70, 0.026, OXIDE), (1.24, -27.715, 0.020, IRON), (1.33, -26.30, 0.022, (0.30, 0.22, 0.05))):
        for a, b in ((-16.2, -49.8), (-50.2, -68.0), (-68.0, -98.0), (-98.0, -104.0)):
            h = lambda z: 0.0 if z > -68 else min(5.0, (-68 - z) / 6.0)
            Frame(dt).cyl((x, h(a) + y, a), (x, h(b) + y, b), r, STEEL, n=6, tint=t, caps=False)
    for k in range(70):
        i = rng.randrange(1, len(st) - 2)
        (l, r, y), (l1, r1, y1) = st[i], st[i + 1]
        if abs(y - y1) > 0.001 or (V(l) - V(r)).length > 1.55:
            continue
        s = rng.choice((0.12, 0.88))
        c = V(l).lerp(V(r), s + rng.uniform(-0.08, 0.08))
        q, rad = rng.uniform(0.1, 0.28), rng.uniform(0, 6)
        dt.start()
        dt.face([(c[0] + q * 0.5 * math.sin(rad - a) * rng.uniform(0.7, 1), y + 0.005, c[1] + q * 0.5 * math.cos(rad - a) * rng.uniform(0.7, 1)) for a in (-TAU * j / 7 for j in range(7))], STEEL, (0.15, 0.13, 0.105))
    # round fan frame: a square plate with a hole of radius 0.68
    f = Frame(g).sub((-27, 0.7, -50))
    n = 32
    for s, z in ((1, 0.15), (-1, -0.15)):
        g.start()
        for k in range(n):
            a, b = TAU * k / n, TAU * (k + 1) / n

            def sq(q):
                c, e = math.cos(q), math.sin(q)
                m = 1 / max(abs(c) / 0.75, abs(e) / 0.7)
                return (c * m, e * m, z)
            pts = [(0.68 * math.cos(a), 0.68 * math.sin(a), z), sq(a), sq(b), (0.68 * math.cos(b), 0.68 * math.sin(b), z)]
            f.face(pts if s > 0 else pts[::-1], STEEL, (0.13, 0.135, 0.15) if k % 4 else YELLOW)
    g.start()
    for k in range(n):
        a, b = TAU * k / n, TAU * (k + 1) / n
        c = lambda q, z: (0.68 * math.cos(q), 0.68 * math.sin(q), z)
        f.face((c(a, 0.15), c(b, 0.15), c(b, -0.15), c(a, -0.15)), STEEL, IRON)
    for i, (y, z) in enumerate(((1.15, -19.5), (1.15, -31.5), (1.15, -43.5), (1.15, -61.5), (4.4, -88), (6.1, -103))):
        light("Light_Pipe_%d" % (i + 1), -27, y, z)


def pipe_fan():
    g = Geo(41)
    f = Frame(g).sub((-27, 0.7, -50))
    f.cyl((0, 0, -0.09), (0, 0, 0.09), 0.075, STEEL, n=14, tint=CHROME)
    f.cyl((0, 0, 0.09), (0, 0, 0.13), 0.05, STEEL, r1=0.02, n=10, tint=YELLOW)
    f.cyl((0, 0, -0.09), (0, 0, -0.13), 0.05, STEEL, r1=0.02, n=10, tint=YELLOW)
    for s in (0, 180):
        q = f.sub(rz=s)
        prof = [(0.06, 0.05, 30), (0.25, 0.115, 26), (0.45, 0.13, 20), (0.60, 0.12, 16), (0.66, 0.07, 14)]
        g.start()
        rings = []
        for r, hw, tw in prof:
            c, e = math.cos(math.radians(tw)), math.sin(math.radians(tw))
            rings.append([(r, x * c - z * e, x * e + z * c) for x, z in ((-hw, 0), (0, 0.014), (hw, 0), (0, -0.014))])
        for i, (a, b) in enumerate(zip(rings, rings[1:])):
            for k in range(4):
                j = (k + 1) % 4
                q.face((a[k], b[k], b[j], a[j]), STEEL, YELLOW if i == 3 else (0.24, 0.25, 0.28))
        q.face(rings[-1][::-1], STEEL, YELLOW)
    return g


def vent_grate(loc, ry, bent):
    """Louvred cover for the pipe mouths, yellow marking. `bent`: its upper corner hangs out of the wall."""
    g = Geo(42)
    f = Frame(g).sub(loc, ry=ry)
    a, b0, b1 = 0.86, -0.695, 0.80
    for x0, x1, y0, y1 in ((-a, -a + 0.17, b0, b1), (a - 0.17, a, b0, b1), (-a + 0.17, a - 0.17, b0, b0 + 0.13), (-a + 0.17, a - 0.17, b1 - 0.17, b1)):
        n = 6 if y1 - y0 > 1 else 1          # the long bars are cut up so that they can bend
        for k in range(n):
            f.box(x0, x1, y0 + (y1 - y0) * k / n, y0 + (y1 - y0) * (k + 1) / n, 0.10, 0.17, STEEL, 0.02, (0.19, 0.20, 0.225),
                  skip=("" if k == 0 else "d") + ("" if k == n - 1 else "u"))
    for k in range(9):
        y = b0 + 0.20 + k * 0.125
        q = f.sub((0, y, 0.13), rx=-38)
        q.box(-a + 0.17, a - 0.17, -0.055, 0.055, -0.010, 0.010, STEEL, 0.0, (0.15, 0.16, 0.18))
    f.box(-0.03, 0.03, b0 + 0.13, b1 - 0.17, 0.09, 0.155, STEEL, 0.01, (0.19, 0.20, 0.225))
    for s in (-1, 1):                                # hazard marks and an arrow that reads: pull here
        for k in range(8):
            y = b0 + 0.18 + k * 0.15
            f.g.start()
            x = s * (a - 0.085)
            f.face(((x - 0.06, y, 0.177), (x + 0.06, y + 0.06, 0.177), (x + 0.06, y + 0.12, 0.177), (x - 0.06, y + 0.06, 0.177)), STEEL, YELLOW)
    f.box(-0.24, 0.24, b0 + 0.02, b0 + 0.11, 0.17, 0.20, STEEL, 0.01, YELLOW)
    f.pipe([(-0.17, b1 - 0.085, 0.17), (-0.17, b1 - 0.085, 0.235), (0.17, b1 - 0.085, 0.235), (0.17, b1 - 0.085, 0.17)], 0.018, tint=YELLOW)
    for x, y in ((-a + 0.085, b0 + 0.08), (a - 0.085, b0 + 0.08), (-a + 0.085, b1 - 0.08)) + (() if bent else ((a - 0.085, b1 - 0.08),)):
        f.cyl((x, y, 0.17), (x, y, 0.195), 0.032, STEEL, n=6, tint=CHROME)
    if bent:
        inv = f.m.inverted()
        for i, p in enumerate(g.v):
            q = inv @ p
            k = max(0.0, (q.x + 0.15) / 1.0 + (q.y + 0.1) / 0.9 - 0.9)
            q.z += 0.24 * k * k
            q.y -= 0.05 * k * k
            g.v[i] = f.m @ q
    return g


def grate_frame(g, f):
    """Fixed yellow-black surround on the wall behind a grate."""
    f.rim(-0.75, 0.75, -0.7, 0.7, 0.16, 0.085, STEEL, (0.10, 0.105, 0.12), ch=0.02)
    for k in range(9):
        for y in (0.78,):
            x = -0.80 + k * 0.18
            f.g.start()
            f.face(((x, y - 0.055, 0.088), (x + 0.07, y - 0.055, 0.088), (x + 0.13, y + 0.055, 0.088), (x + 0.06, y + 0.055, 0.088)), STEEL, YELLOW)


# ------------------------------------------------------------------ interior assembly and proof

def build_interior():
    lib.clear_scene()
    LIGHTS.clear()
    mats = interior_mats()
    solid, detail = {}, {}
    for i, (name, fn) in enumerate((("Bay", room_bay), ("Corridor", room_corridor), ("Hall", room_hall), ("BridgeRamp", room_ramp), ("Overbridge", room_bridge),
                                    ("ReactorCorridor", room_reactor_corridor), ("ReactorChamber", room_reactor), ("AirPipe", room_pipe))):
        g, d = Geo(100 + i), Geo(200 + i)
        solid[name], detail[name] = g, d
        rng = random.Random(300 + i)
        if name == "ReactorChamber":
            core = Geo(400)
            fn(g, d, core, rng)
        else:
            fn(g, d, rng)
    grate_frame(solid["Bay"], Frame(detail["Bay"]).sub((-22, 0.7, -15), ry=90))
    grate_frame(solid["Overbridge"], Frame(detail["Overbridge"]).sub((-18, 5.7, -105), ry=90))
    obs = []
    for name in solid:
        obs += [solid[name].build(name, mats), detail[name].build("Detail" + name, mats)]
    core_ob = core.build("ReactorCore", mats, (72, 0, -75))
    door = Geo(401)
    f = Frame(door).sub((-13, 0, -25.625))
    blast_door(f, f, h=5.0)
    f.box(-3.15, 3.15, 0.0, 5.06, 0.16, 0.29, DARK, 0.0, 0.5)
    loose = [door.build("DoorA", mats, (-13, 0, -25)),
             vent_grate((-22, 0.7, -15), 90, True).build("VentGrateIn", mats, (-22, 0.7, -15)),
             vent_grate((-18, 5.7, -105), 90, False).build("VentGrateOut", mats, (-18, 5.7, -105)),
             pipe_fan().build("PipeFan", mats, (-27, 0.7, -50))]
    hc = Geo(402)
    chair(Frame(hc).sub((0, 5.5, -115.6)), 0.5, grand=True)
    loose.append(hc.build("HelmChair", mats, (0, 5.5, -115.6)))
    gl = Geo(403)
    Frame(gl).box(-15, 15, 6.2, 14.0, -125.36, -125.32, GLASS)
    glass = gl.build("BridgeGlass", mats)
    for name, p in LIGHTS:
        e = bpy.data.objects.new(name, None)
        e.location = (p[0], -p[2], p[1])
        bpy.context.scene.collection.objects.link(e)
    bpy.context.view_layer.update()
    return obs, core_ob, loose, glass


def check_rooms(strict=True):
    """Shoots rays from standing places in every room, once against everything and once against the solid meshes only.
    A ray has to end on the front of a surface or leave through the bay mouth or the bridge window."""
    objs = [o for o in bpy.context.scene.objects if o.type == 'MESH' and o.name not in ("BridgeGlass", "PipeFan", "HelmChair")]
    rng = random.Random(9)
    dirs = [V((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized() for _ in range(1400)]
    spots = {
        "bay": [(rng.uniform(-11, 11), rng.uniform(0.3, 9), rng.uniform(-18, 22)) for _ in range(40)] + [(-19, 1, -15), (17, 5.5, -18), (17, 5.2, -6), (-13, 1.6, -24), (13, 1.6, -23.5)],
        "corridor": [(rng.uniform(-14.8, -11.2), rng.uniform(0.3, 3.9), rng.uniform(-64, -27)) for _ in range(40)] + [(-16.6, 1.4, -38), (-9.4, 1.4, -52)],
        "hall": [(rng.uniform(-18, 18), rng.uniform(0.4, 7), rng.uniform(-83.5, -67)) for _ in range(50)],
        "ramp": [(rng.uniform(-3, 3), 5 * t + rng.uniform(0.5, 4), -85 - 12 * t) for t in (0.05, 0.2, 0.4, 0.6, 0.8, 0.95) for _ in range(4)],
        "bridge": [(rng.uniform(-14, 14), rng.uniform(5.7, 12.5), rng.uniform(-123, -99)) for _ in range(60)],
        "reactor corridor": [(rng.uniform(21, 43.5), rng.uniform(0.4, 4), rng.uniform(-77, -73)) for _ in range(20)],
        "reactor": [(72 + r * math.sin(a), y, -75 + r * math.cos(a)) for r, a, y in ((rng.uniform(7.6, 24), rng.uniform(0, TAU), rng.uniform(-20, 30)) for _ in range(50))] + [(x, 1.6, -75) for x in (46, 50, 55, 60)],
        "pipe": [((l[0] + r[0]) / 2, y + h, (l[1] + r[1]) / 2) for l, r, y in pipe_stations()[1:-1] for h in (0.4, 1.0)],
    }
    bad = {}
    total = 0
    for what, chosen in (("all", objs), ("solid", [o for o in objs if not o.name.startswith("Detail")])):
        verts, tris, owner = [], [], []
        for o in chosen:
            base = len(verts)
            verts += [o.matrix_world @ v.co for v in o.data.vertices]
            o.data.calc_loop_triangles()
            tris += [tuple(base + i for i in t.vertices) for t in o.data.loop_triangles]
            owner += [o.name] * len(o.data.loop_triangles)
        tree = BVHTree.FromPolygons(verts, tris)
        for room, ps in spots.items():
            for p in ps:
                o = V((p[0], -p[2], p[1]))
                hits = [tree.ray_cast(o, q) for q in dirs[:60]]
                if sum(1 for h, q in zip(hits, dirs) if h[0] is not None and h[1].dot(q) > 0) > 20:
                    continue                       # inside a piece of furniture
                for q in dirs:
                    h, n, i, _ = tree.ray_cast(o, q)
                    total += 1
                    if h is None:
                        end = o + q * 400
                        ok = False
                        if q.y < 0:                # towards the mouth, Godot +z
                            e = o + q * ((-25 - o.y) / q.y)
                            ok |= abs(e.x) < 22.1 and -0.1 < e.z < 17.1
                        if q.y > 0 and o.y < 125.2:
                            e = o + q * ((125.1 - o.y) / q.y)
                            ok |= abs(e.x) < 15.1 and 6.1 < e.z < 14.1
                        if not ok:
                            bad.setdefault((what, room, "escapes", ""), []).append((p, tuple(round(c, 2) for c in (q.x, q.z, -q.y))))
                    elif n.dot(q) > 0.002:
                        bad.setdefault((what, room, "back face", owner[i]), []).append(tuple(round(c, 2) for c in (h.x, h.z, -h.y)))
    # a few rays in a million graze the open end of a small part; nothing may ever escape
    holes = any(k[2] == "escapes" or len(v) > 12 for k, v in bad.items())
    print("LEAKS" if holes else "SEALED", "rays", total, "grazing", sum(len(v) for v in bad.values()))
    for k, v in sorted(bad.items(), key=lambda kv: -len(kv[1])):
        print("  ", k, len(v), v[:4])
    if strict and holes:
        raise SystemExit("holes in the interior")


# ------------------------------------------------------------------ regulator

def build_regulator():
    lib.clear_scene()
    mats = interior_mats()
    g = Geo(51, {**UV, PANEL: 0.5, DARK: 0.5, PALE: 0.5})
    f = Frame(g)
    f.lathe([(0.62, 0), (0.62, 0.06), (0.56, 0.12), (0.50, 0.14), (0.50, 0.22)], STEEL, n=8, tint=[IRON, YELLOW, CHROME, IRON])
    f.face([(0.50 * math.sin(TAU * k / 8), 0.22, 0.50 * math.cos(TAU * k / 8)) for k in range(8)], STEEL, IRON)
    # coil behind: glowing flux between two collars
    b = f.sub((0, 0, -0.12))
    b.lathe([(0.30, 0.20), (0.30, 0.34), (0.24, 0.40), (0.15, 0.42)], STEEL, n=16, tint=[IRON, CHROME, IRON])
    b.lathe([(0.15, 0.40), (0.15, 1.52)], CORE, n=16)
    b.lathe([(0.15, 1.50), (0.24, 1.52), (0.32, 1.60), (0.32, 1.74), (0.22, 1.84), (0.10, 1.90), (0.01, 1.90)], STEEL, n=16, tint=[IRON, CHROME, (0.22, 0.23, 0.26), IRON, CHROME, CHROME])
    for y in (0.58, 0.80, 1.02, 1.24, 1.42):
        b.torus((0, y, 0), 0.20, 0.035, STEEL, n=20, k=6, tint=CHROME if y != 1.02 else OXIDE)
    for k in range(5):
        q = b.sub(ry=90 + 45 * k)
        q.box(-0.035, 0.035, 0.22, 1.66, 0.26, 0.33, STEEL, 0.012, (0.20, 0.21, 0.24))
    for s in (-1, 1):
        b.pipe([(s * 0.30, 0.16, 0.10), (s * 0.43, 0.30, 0.02), (s * 0.43, 1.45, 0.02), (s * 0.28, 1.66, 0.0)], 0.030, tint=OXIDE if s > 0 else CHROME)
    # front cabinet with the lever
    f.box(-0.34, 0.34, 0.14, 1.26, 0.10, 0.40, PANEL, 0.04, 0.9)
    q = f.sub((0, 0, 0.40))
    q.rim(-0.25, 0.25, 0.42, 1.16, 0.035, 0.03, STEEL, CHROME, ch=0.01)
    q.panel(-0.25, 0.25, 0.42, 1.16, 0.006, STEEL, 0.002, BLACK)
    for k in range(7):                                # hazard plate
        x = -0.245 + k * 0.07
        g.start()
        q.face(((x, 0.24, 0.006), (x + 0.035, 0.24, 0.006), (x + 0.07, 0.34, 0.006), (x + 0.035, 0.34, 0.006)), STEEL, YELLOW)
    q.panel(-0.055, 0.055, 0.50, 1.02, 0.02, STEEL, 0.006, IRON)
    q.panel(-0.018, 0.018, 0.53, 0.99, 0.004, STEEL, 0.001, BLACK, z=0.02)
    for y, m in ((0.56, RED), (0.96, CYAN)):
        for s in (-1, 1):
            q.panel(s * 0.10 - 0.02, s * 0.10 + 0.02, y - 0.02, y + 0.02, 0.012, m, 0.004)
    for s, r in ((-1, GAUGES), (1, KEYS)):
        q.panel(s * 0.185 - 0.05, s * 0.185 + 0.05, 0.66, 0.84, 0.012, CONSOLE, 0.004, uv=r)
    q.panel(-0.22, 0.22, 1.05, 1.13, 0.012, AMBER, 0.004)
    q.box(-0.075, -0.045, 0.60, 0.72, 0, 0.09, STEEL, 0.008, IRON)
    q.box(0.045, 0.075, 0.60, 0.72, 0, 0.09, STEEL, 0.008, IRON)
    q.cyl((-0.085, 0.66, 0.055), (0.085, 0.66, 0.055), 0.022, STEEL, n=10, tint=CHROME)
    q.cyl((0, 0.66, 0.055), (0, 0.93, 0.20), 0.016, STEEL, n=8, tint=CHROME)
    q.cyl((-0.10, 0.93, 0.20), (0.10, 0.93, 0.20), 0.028, STEEL, n=12, tint=(0.62, 0.035, 0.02))
    top = Frame(g, f.m @ frame_of(g, (0, 1.26, 0.38), (1, 0, 0), (0, 0.10, -0.26)).m)
    top.panel(-0.30, 0.30, 0.0, 0.24, 0.05, STEEL, 0.02, IRON)
    top.panel(-0.24, 0.24, 0.04, 0.20, 0.01, CONSOLE, 0.003, uv=SLOTS, z=0.05)
    for s in (-1, 1):
        f.cyl((s * 0.26, 1.24, 0.24), (s * 0.26, 1.42, 0.24), 0.045, STEEL, n=10, tint=IRON)
        f.lathe([(0.04, 1.42), (0.04, 1.50), (0.02, 1.53), (0.01, 1.53)], RED, (s * 0.26, 0, 0.24), n=10)
        side = f.sub(ry=90 * s).sub((-0.25 * s, 0, 0.34))
        side.panel(-0.11, 0.11, 0.28, 0.72, 0.02, DARK, 0.01, 0.8)
        for k in range(5):
            side.box(-0.09, 0.09, 0.82 + k * 0.07, 0.855 + k * 0.07, 0, 0.02, STEEL, 0, IRON, skip="b")
    ob = g.build("Regulator", mats)
    bpy.context.view_layer.update()
    bake_shade([ob], 0.5, rays=24, floor=0.35)
    return [ob]


# ------------------------------------------------------------------ small version for a planet's sky

def build_far():
    """Low-poly station of radius 1 with the look of the exterior baked into one texture."""
    high = [o for o in build_exterior()]
    bpy.data.objects.remove(bpy.data.objects["HullCollision"], do_unlink=True)
    g = Geo(61)
    nu, half = 64, 64
    lons = [360 * k / nu for k in range(nu + 1)]
    uv_of = lambda p, lon: (lon / 360.0, math.degrees(math.asin(max(-1, min(1, p.normalized().y)))) / 180.0 * 0.69 + 0.346)
    lats = [3.55, 9, 15, 21, 27, 33, 40, 48, 57, 67, 78, 90]
    f = Geo(62)
    for s in (1, -1):
        for a, b in zip(lats, lats[1:]):
            for p, q in zip(lons, lons[1:]):
                pts = [(sph(s * a, p, 599.5), p), (sph(s * a, q, 599.5), q), (sph(s * b, q, 599.5), q), (sph(s * b, p, 599.5), p)]
                if b == 90:
                    pts = pts[:2] + [(pts[2][0], (p + q) / 2)]
                pts = pts if s > 0 else pts[::-1]
                f.face([v for v, _ in pts], 0, uv=[uv_of(v, o) for v, o in pts])
    f.clip(DISH, R * math.cos(math.asin(DISH_R / R) + math.radians(1.1)))
    prof = [(599.5, 37.1), (600, 30.3), (590.0, 29.6), (583.0, 26.5), (576.0, 24.0), (576.0, -24.0), (583.0, -26.5), (590.0, -29.6), (600, -30.3), (599.5, -37.1)]
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        for p, q in zip(lons, lons[1:]):
            pts = [(cyl_pt(r1, p, y1), p), (cyl_pt(r1, q, y1), q), (cyl_pt(r0, q, y0), q), (cyl_pt(r0, p, y0), p)]
            f.face([v for v, _ in pts], 0, uv=[uv_of(v, o) for v, o in pts])
    rim_r = math.sqrt(R * R - DISH_R * DISH_R)
    fr = frame_of(f, DISH * rim_r, (1, 0, 0), DISH)
    disc = lambda r, o: (0.155 + 0.15 * r / 212.0 * math.sin(o), 0.848 + 0.15 * r / 212.0 * math.cos(o))
    bowl = lambda r: -74.0 * (1.0 - (r / DISH_R) ** 2) - 2.0
    prof = [(210, -18), (203, 7), (196, 9), (190, 2)] + [(r, bowl(r) + 0.5) for r in (186, 160, 137, 110, 85, 62, 42)] + [(37, bowl(38) + 6), (22, bowl(38) + 9), (15, bowl(38) + 2), (0.5, bowl(38) - 1)]
    m = 40
    for (r0, h0), (r1, h1) in zip(prof, prof[1:]):
        for k in range(m):
            a, b = TAU * k / m, TAU * (k + 1) / m
            pts = [(r0, h0, a), (r0, h0, b), (r1, h1, b), (r1, h1, a)]
            f.face([fr.m @ V((r * math.sin(o), h, r * math.cos(o))) for r, h, o in pts], 0, uv=[disc(r, o) for r, h, o in pts])
    im = {k: bpy.data.images.new("ds_far_" + k, 1024, 1024, alpha=False) for k in ("albedo", "emission")}
    mat = bpy.data.materials.new("DsFar")
    mat.use_nodes = True
    mat.use_backface_culling = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = {}
    for k in im:
        tex[k] = nt.nodes.new("ShaderNodeTexImage")
        tex[k].image = im[k]
    low = f.build("DeathStarFar", [mat], angle=32)
    while low.data.color_attributes:
        low.data.color_attributes.remove(low.data.color_attributes[0])
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = 12
    sc.cycles.use_denoising = False
    bpy.ops.object.select_all(action='DESELECT')
    for o in high:
        o.select_set(True)
        for s in o.data.materials:
            n = s.node_tree.nodes["Principled BSDF"]
            n.inputs["Metallic"].default_value = 0.0
            for lk in list(n.inputs["Metallic"].links):
                s.node_tree.links.remove(lk)
    low.select_set(True)
    bpy.context.view_layer.objects.active = low
    for k, kind, kw in (("albedo", 'DIFFUSE', {"pass_filter": {'COLOR'}}), ("emission", 'EMIT', {})):
        nt.nodes.active = tex[k]
        bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=9.0, max_ray_distance=40.0, margin=8, use_clear=True, **kw)
    # the emission pass carries strengths above 1: bring it back to 0..1, the material multiplies again
    px = np.empty(1024 * 1024 * 4, np.float32)
    im["emission"].pixels.foreach_get(px)
    a = px.reshape(-1, 4)
    a[:, :3] = np.clip(a[:, :3] * 0.8, 0, 1)
    im["emission"].pixels.foreach_set(a.reshape(-1))
    for k in im:
        im[k].update()
        im[k].pack()
    nt.links.new(tex["albedo"].outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex["emission"].outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 2.5
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.8
    for o in high:
        bpy.data.objects.remove(o, do_unlink=True)
    for v in low.data.vertices:
        v.co /= R
    low.data.update()
    return [low]


# ------------------------------------------------------------------ main

def save(name):
    bpy.context.view_layer.update()
    total, used = 0, set()
    for o in sorted(bpy.data.objects, key=lambda o: o.name):
        if o.type == 'MESH':
            n = sum(len(p.vertices) - 2 for p in o.data.polygons)
            total += n
            used |= {m.name for m in o.data.materials}
            print("   %-24s %6d" % (o.name, n))
    print("TRIS", name, total, "materials", len(used), sorted(used))
    lib.export_glb(os.path.join(OUT_DIR, name + ".glb"))


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--textures" in args or not os.path.isfile(os.path.join(lib.TEX_SHIPS, "death_star_city_emission.png")):
        paint_textures()
    names = [a for a in args if not a.startswith("--")] or ["exterior", "far", "interior", "regulator"]
    if "interior" in names:
        obs, core, loose, glass = build_interior()
        check_rooms(strict="--loose" not in args)
        if "--draft" not in args:
            bake_shade([o for o in obs + loose if "AirPipe" not in o.name], 1.7, floor=0.48)
            bake_shade([o for o in obs if "AirPipe" in o.name], 0.5, floor=0.5)
        save("death_star_interior")
    if "exterior" in names:
        build_exterior()
        save("death_star_exterior")
    if "far" in names:
        build_far()
        save("death_star_far")
    if "regulator" in names:
        build_regulator()
        save("death_star_regulator")


if __name__ == "__main__":
    main()
